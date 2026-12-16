#!/usr/bin/env bash
# Backfill TiDB formal jobs skipped/failed during A1–A8 campaign
# (PD stores 2/3 preflight + CONTINUE_ON_ERROR abort).
#
# Usage (lab 75, after campaign lock released OR with --wait-campaign):
#   ./scripts/lab/run-tidb-formal-backfill.sh
#   ./scripts/lab/run-tidb-formal-backfill.sh --wait-campaign
#   ./scripts/lab/run-tidb-formal-backfill.sh --from a5
#
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
# shellcheck source=lib/bench-flow-common.sh
. "${ROOT}/scripts/lab/lib/bench-flow-common.sh"
export DBENCH_FLOW_ROOT="${ROOT}"

export DBENCH_SSH_PORT="${DBENCH_SSH_PORT:-2233}"
export DBENCH_CGROUP_PROFILE_FORCE="${DBENCH_CGROUP_PROFILE_FORCE:-medium-8c32g}"
export DBENCH_CGROUP_PROFILE="${DBENCH_CGROUP_PROFILE_FORCE}"
export DBENCH_REINSTALL_DB="${DBENCH_REINSTALL_DB:-1}"
export DBENCH_ISOLATE_DB=1
export CONTINUE_ON_ERROR="${CONTINUE_ON_ERROR:-1}"
export DBENCH_JAVA_OPTS="${DBENCH_JAVA_OPTS:--Xms1g -Xmx8g}"
export DBENCH_REPORT_FAIL_ON_ERROR="${DBENCH_REPORT_FAIL_ON_ERROR:-1}"
export DBENCH_REPORT_COLLECT_HOST_METRICS="${DBENCH_REPORT_COLLECT_HOST_METRICS:-1}"
export JAVA_HOME="${JAVA_HOME:-/usr/lib/jvm/java-17-openjdk-amd64}"
export PATH="${JAVA_HOME}/bin:${PATH}"

WAIT_CAMPAIGN=0
FROM=""
DRY_RUN=0

# label|rel|name|suite_tag
JOBS=(
  "TiDB|tpcc|tpcc-tidb-wh10-stress-1h|a2"
  "TiDB-wh50|tpcc|tpcc-tidb-wh50-stress-1h|a3"
  "TiDB-wh100|tpcc|tpcc-tidb-wh100-stress-1h|a3"
  "TiDB|tpcc|tpcc-tidb-wh100-stress-1h|a4"
  "TiDB|sysbench-stress|sysbench-tidb-stress-64-1h|a5"
  "TiDB|sysbench-stress|sysbench-tidb-stress-64-8h|a6"
  "TiDB-sb|a8-ha-1h|sysbench-tidb-ha-1h-q500|a8"
)

usage() {
  sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
  exit 0
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage ;;
    --wait-campaign) WAIT_CAMPAIGN=1; shift ;;
    --from)
      FROM="${2:-}"
      shift 2
      ;;
    --dry-run) DRY_RUN=1; shift ;;
    *)
      echo "Unknown arg: $1" >&2
      exit 2
      ;;
  esac
done

STAMP="$(date +%Y%m%d-%H%M%S)"
OUT="${ROOT}/generated/batch/tidb-formal-backfill-${STAMP}"
mkdir -p "${OUT}"
LOG="${OUT}/backfill.log"
echo "${OUT}" >"${ROOT}/generated/batch/tidb-formal-backfill.latest"

stamp() { date '+%Y-%m-%d %H:%M:%S %z'; }
log() { printf '[%s] %s\n' "$(stamp)" "$*" | tee -a "${LOG}"; }

wait_campaign_idle() {
  log "waiting for a1-a8-formal / DbenchHarness to finish…"
  local i
  for ((i = 0; i < 200000; i++)); do
    if ! pgrep -af 'run-a1-a8-formal|DbenchHarness --experiment' | grep -v pgrep >/dev/null; then
      # stale lock?
      if [[ -f /tmp/dbench-harness-lab.lock ]]; then
        local pid
        pid="$(awk -F= '/^pid=/{print $2}' /tmp/dbench-harness-lab.lock | head -1 || true)"
        if [[ -n "${pid}" ]] && ! kill -0 "${pid}" 2>/dev/null; then
          rm -f /tmp/dbench-harness-lab.lock
          log "cleared stale lab lock pid=${pid}"
        elif [[ -n "${pid}" ]] && kill -0 "${pid}" 2>/dev/null; then
          sleep 30
          continue
        else
          rm -f /tmp/dbench-harness-lab.lock
        fi
      fi
      log "campaign idle after ${i} polls"
      return 0
    fi
    sleep 30
  done
  log "ERROR: timed out waiting for campaign"
  return 1
}

if [[ "${WAIT_CAMPAIGN}" -eq 1 ]]; then
  wait_campaign_idle
fi

if pgrep -af 'DbenchHarness --experiment|run-a1-a8-formal' | grep -v pgrep >/dev/null; then
  log "ERROR: lab busy — re-run with --wait-campaign or after formal ends"
  exit 1
fi

dbench_lab_lock_acquire "tidb-formal-backfill:$$" || exit 1
trap 'dbench_lab_lock_release' EXIT

log "TiDB formal backfill start profile=${DBENCH_CGROUP_PROFILE} out=${OUT}"

# Apply medium cgroup leaf for tidb family hosts (best-effort).
set +e
bash "${ROOT}/scripts/lab/run-a-matrix-all.sh" --suite a2 --apply-cgroup 2>&1 | tee -a "${LOG}"
set -e

fails=0
started=0
for entry in "${JOBS[@]}"; do
  IFS='|' read -r label rel name suite_tag <<<"${entry}"
  if [[ -n "${FROM}" && "${started}" -eq 0 && "${suite_tag}" != "${FROM}" ]]; then
    continue
  fi
  started=1
  yaml="${ROOT}/generated/compare/${rel}/${name}.yaml"
  log "======== backfill ${suite_tag} ${label} (${name}) ========"
  if [[ ! -f "${yaml}" ]]; then
    log "ERROR: missing ${yaml}"
    echo "${suite_tag}|${label}|${name}|FAIL|missing-yaml" >>"${OUT}/results.tsv"
    fails=$((fails + 1))
    continue
  fi
  if [[ "${DRY_RUN}" -eq 1 ]]; then
    log "DRY: isolate tidb + preflight + ${yaml}"
    echo "${suite_tag}|${label}|${name}|DRY" >>"${OUT}/results.tsv"
    continue
  fi

  set +e
  bash "${ROOT}/scripts/lab/isolate-round-db.sh" --db tidb --reinstall 2>&1 | tee -a "${LOG}" | tee "${OUT}/isolate-${suite_tag}-${name}.log"
  iso_rc=${PIPESTATUS[0]}
  set -e
  if [[ "${iso_rc}" -ne 0 ]]; then
    log "ERROR: isolate tidb failed rc=${iso_rc}"
    echo "${suite_tag}|${label}|${name}|FAIL|isolate=${iso_rc}" >>"${OUT}/results.tsv"
    fails=$((fails + 1))
    continue
  fi

  set +e
  dbench_bench_preflight --base --profile "${DBENCH_CGROUP_PROFILE}" --db tidb 2>&1 | tee -a "${LOG}"
  pf_rc=${PIPESTATUS[0]}
  set -e
  if [[ "${pf_rc}" -ne 0 ]]; then
    log "ERROR: preflight tidb failed rc=${pf_rc}"
    echo "${suite_tag}|${label}|${name}|FAIL|preflight" >>"${OUT}/results.tsv"
    fails=$((fails + 1))
    continue
  fi

  marker="${OUT}/.marker-${name}-$(date +%s)"
  touch "${marker}"
  set +e
  ( cd "${ROOT}/target/run" && bash ./runExperiment.sh "${yaml}" ) 2>&1 | tee -a "${LOG}" | tee "${OUT}/${suite_tag}-${name}.log"
  rc=${PIPESTATUS[0]}
  set -e

  report=""
  shopt -s nullglob
  for d in "${ROOT}/generated/reports/${name}-"*; do
    [[ -d "$d" && -f "$d/report.md" ]] || continue
    if [[ "$d" -ot "${marker}" ]]; then
      continue
    fi
    report="$d"
  done
  shopt -u nullglob

  if [[ "${rc}" -ne 0 ]]; then
    log "ERROR: experiment rc=${rc}"
    echo "${suite_tag}|${label}|${name}|FAIL|rc=${rc}|${report}" >>"${OUT}/results.tsv"
    fails=$((fails + 1))
    continue
  fi
  if [[ -n "${report}" ]]; then
    set +e
    dbench_report_l2_lite "${report}" "${name}" 1
    gate_rc=$?
    set -e
    if [[ "${gate_rc}" -ne 0 ]]; then
      log "ERROR: report gate fail ${report}"
      echo "${suite_tag}|${label}|${name}|FAIL|gate|${report}" >>"${OUT}/results.tsv"
      fails=$((fails + 1))
      continue
    fi
  fi
  log "OK ${suite_tag} ${name} report=${report:-none}"
  echo "${suite_tag}|${label}|${name}|OK|rc=0|${report}" >>"${OUT}/results.tsv"
done

log "TiDB formal backfill done fails=${fails} out=${OUT}"
echo "done fails=${fails}" >"${OUT}/done.txt"
echo "done fails=${fails}" >"${ROOT}/generated/batch/tidb-formal-backfill.done"
[[ "${fails}" -eq 0 ]]
exit $?
