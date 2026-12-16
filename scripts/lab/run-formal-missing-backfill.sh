#!/usr/bin/env bash
# Backfill A1–A8 formal matrix gaps + TiDB wh100 at 48GiB.
#
# Covers jobs skipped when CONTINUE_ON_ERROR aborted mid-suite (A2/A4/A5
# Kaiwu/OB/CRDB/YB) and TiDB wh100 retest under medium-8c48g (32G OOM).
#
# Default order:
#   1) TiDB wh100 ×2 @ medium-8c48g
#   2) A2 missing TPC-C wh10 ×4
#   3) A4 missing TPC-C wh100 ×4
#   4) A5 missing sysbench-64-1h ×4
#   5) A8 Kaiwu TSBS-HA retry (write-driver HA-transient retry fix)
#
# Usage (lab 75):
#   ./scripts/lab/run-formal-missing-backfill.sh
#   ./scripts/lab/run-formal-missing-backfill.sh --wait-idle
#   ./scripts/lab/run-formal-missing-backfill.sh --only tidb-wh100
#   ./scripts/lab/run-formal-missing-backfill.sh --from a2-miss
#   ./scripts/lab/run-formal-missing-backfill.sh --dry-run
#
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
# shellcheck source=lib/lab-env.sh
. "${ROOT}/scripts/lab/lib/lab-env.sh"
dbench_load_lab_env
# shellcheck source=lib/bench-flow-common.sh
. "${ROOT}/scripts/lab/lib/bench-flow-common.sh"
export DBENCH_FLOW_ROOT="${ROOT}"

export DBENCH_SSH_PORT="${DBENCH_SSH_PORT:-2233}"
export DBENCH_CGROUP_PROFILE_FORCE="${DBENCH_CGROUP_PROFILE_FORCE:-medium-8c32g}"
export DBENCH_CGROUP_PROFILE="${DBENCH_CGROUP_PROFILE_FORCE}"
# Prefer repo/lab deployed yaml (resolve_profile parents[] can miss on /data/fyx/dbench-harness/cgroup).
export DBENCH_CGROUP_CONFIG="${DBENCH_CGROUP_CONFIG:-${ROOT}/config/resource-profiles.yaml}"
export DBENCH_CGROUP_DIR="${DBENCH_CGROUP_DIR:-/data/fyx/dbench-harness/cgroup}"
export DBENCH_REINSTALL_DB="${DBENCH_REINSTALL_DB:-1}"
export DBENCH_ISOLATE_DB=1
export CONTINUE_ON_ERROR="${CONTINUE_ON_ERROR:-1}"
export DBENCH_JAVA_OPTS="${DBENCH_JAVA_OPTS:--Xms1g -Xmx8g}"
export DBENCH_REPORT_FAIL_ON_ERROR="${DBENCH_REPORT_FAIL_ON_ERROR:-1}"
export DBENCH_REPORT_COLLECT_HOST_METRICS="${DBENCH_REPORT_COLLECT_HOST_METRICS:-1}"
export JAVA_HOME="${JAVA_HOME:-/usr/lib/jvm/java-17-openjdk-amd64}"
export PATH="${JAVA_HOME}/bin:${PATH}"

# TiDB wh100 LoadData needs >32G; override via env if needed.
TIDB_WH100_PROFILE="${TIDB_WH100_PROFILE:-medium-8c48g}"
DEFAULT_PROFILE="${DBENCH_CGROUP_PROFILE_FORCE}"

FROM=""
ONLY=""
DRY_RUN=0
WAIT_IDLE=0

# group|class|label|dbid|rel|name|profile
JOBS=(
  "tidb-wh100|mem48g|TiDB-wh100-a3|tidb|tpcc|tpcc-tidb-wh100-stress-1h|${TIDB_WH100_PROFILE}"
  "tidb-wh100|mem48g|TiDB-wh100-a4|tidb|tpcc|tpcc-tidb-wh100-stress-1h|${TIDB_WH100_PROFILE}"
  "a2-miss|matrix|KaiwuDB-wh10|kaiwudb|tpcc|tpcc-kaiwudb-wh10-stress-1h|${DEFAULT_PROFILE}"
  "a2-miss|matrix|OceanBase-wh10|oceanbase|tpcc|tpcc-oceanbase-wh10-stress-1h|${DEFAULT_PROFILE}"
  "a2-miss|matrix|CockroachDB-wh10|cockroachdb|tpcc|tpcc-cockroachdb-wh10-stress-1h|${DEFAULT_PROFILE}"
  "a2-miss|matrix|Yugabyte-wh10|yugabyte|tpcc|tpcc-yugabyte-wh10-stress-1h|${DEFAULT_PROFILE}"
  "a4-miss|matrix|KaiwuDB-wh100|kaiwudb|tpcc|tpcc-kaiwudb-wh100-stress-1h|${DEFAULT_PROFILE}"
  "a4-miss|matrix|OceanBase-wh100|oceanbase|tpcc|tpcc-oceanbase-wh100-stress-1h|${DEFAULT_PROFILE}"
  "a4-miss|matrix|CockroachDB-wh100|cockroachdb|tpcc|tpcc-cockroachdb-wh100-stress-1h|${DEFAULT_PROFILE}"
  "a4-miss|matrix|Yugabyte-wh100|yugabyte|tpcc|tpcc-yugabyte-wh100-stress-1h|${DEFAULT_PROFILE}"
  "a5-miss|matrix|KaiwuDB-sb1h|kaiwudb|sysbench-stress|sysbench-kaiwudb-stress-64-1h|${DEFAULT_PROFILE}"
  "a5-miss|matrix|OceanBase-sb1h|oceanbase|sysbench-stress|sysbench-oceanbase-stress-64-1h|${DEFAULT_PROFILE}"
  "a5-miss|matrix|CockroachDB-sb1h|cockroachdb|sysbench-stress|sysbench-cockroachdb-stress-64-1h|${DEFAULT_PROFILE}"
  "a5-miss|matrix|Yugabyte-sb1h|yugabyte|sysbench-stress|sysbench-yugabyte-stress-64-1h|${DEFAULT_PROFILE}"
  # Write-driver: treat breaker-open / replica-RPC as HA-transient (retry until stop).
  "a8-kaiwu-retry|driver-fix|KaiwuDB-tsbs|kaiwudb|a8-ha-1h|tsbs-kaiwudb-ha-1h|${DEFAULT_PROFILE}"
)

usage() {
  sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'
  exit 0
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage ;;
    --from)
      FROM="${2:-}"
      shift 2
      ;;
    --only)
      ONLY="${2:-}"
      shift 2
      ;;
    --wait-idle) WAIT_IDLE=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    *)
      echo "Unknown arg: $1" >&2
      exit 2
      ;;
  esac
done

STAMP="$(date +%Y%m%d-%H%M%S)"
OUT="${ROOT}/generated/batch/formal-missing-backfill-${STAMP}"
mkdir -p "${OUT}"
LOG="${OUT}/backfill.log"
echo "${OUT}" >"${ROOT}/generated/batch/formal-missing-backfill.latest"
cp -f "${ROOT}/docs/lab-issues/TIDB-WH100-CGROUP-OOM.md" "${OUT}/TIDB-WH100-CGROUP-OOM.md" 2>/dev/null || true

stamp() { date '+%Y-%m-%d %H:%M:%S %z'; }
log() { printf '[%s] %s\n' "$(stamp)" "$*" | tee -a "${LOG}"; }

wait_lab_idle() {
  log "waiting for gap-rerun / formal / DbenchHarness to finish…"
  local i
  for ((i = 0; i < 200000; i++)); do
    if ! pgrep -af 'DbenchHarness --experiment|run-a1-a8-formal|run-formal-gap-rerun|run-tidb-formal|run-a-suite.sh' \
      | grep -v pgrep | grep -v "run-formal-missing-backfill" >/dev/null; then
      if [[ -f /tmp/dbench-harness-lab.lock ]]; then
        local pid
        pid="$(awk -F= '/^pid=/{print $2}' /tmp/dbench-harness-lab.lock | head -1 || true)"
        if [[ -n "${pid}" ]] && kill -0 "${pid}" 2>/dev/null; then
          sleep 30
          continue
        fi
        rm -f /tmp/dbench-harness-lab.lock
      fi
      log "lab idle after ${i} polls"
      return 0
    fi
    sleep 30
  done
  log "ERROR: timed out waiting for lab idle"
  return 1
}

if [[ "${WAIT_IDLE}" -eq 1 ]]; then
  wait_lab_idle
fi

if pgrep -af 'DbenchHarness --experiment|run-a1-a8-formal|run-formal-gap-rerun|run-tidb-formal|run-a-suite.sh' \
  | grep -v pgrep | grep -v "run-formal-missing-backfill" >/dev/null; then
  log "ERROR: lab busy — re-run with --wait-idle"
  pgrep -af 'DbenchHarness --experiment|run-a1-a8-formal|run-formal-gap-rerun|run-tidb-formal|run-a-suite.sh' | grep -v pgrep || true
  exit 1
fi

dbench_lab_lock_acquire "formal-missing-backfill:$$" || exit 1
trap 'dbench_lab_lock_release' EXIT

log "formal missing backfill start default_profile=${DEFAULT_PROFILE} tidb_wh100_profile=${TIDB_WH100_PROFILE} out=${OUT}"
log "order: tidb-wh100@48G → a2-miss → a4-miss → a5-miss → a8-kaiwu-retry"

: >"${OUT}/results.tsv"
fails=0
started=0

for entry in "${JOBS[@]}"; do
  IFS='|' read -r group class label dbid rel name profile <<<"${entry}"
  profile="${profile:-${DEFAULT_PROFILE}}"
  if [[ -n "${ONLY}" && "${group}" != "${ONLY}" ]]; then
    continue
  fi
  if [[ -n "${FROM}" && "${started}" -eq 0 && "${group}" != "${FROM}" ]]; then
    continue
  fi
  started=1

  yaml="${ROOT}/generated/compare/${rel}/${name}.yaml"
  export DBENCH_CGROUP_PROFILE="${profile}"
  log "======== ${group}/${class} ${label} (${name}) db=${dbid} profile=${profile} ========"
  if [[ ! -f "${yaml}" ]]; then
    log "ERROR: missing ${yaml}"
    echo "${group}|${class}|${label}|${name}|${profile}|FAIL|missing-yaml|" >>"${OUT}/results.tsv"
    fails=$((fails + 1))
    continue
  fi
  if [[ "${DRY_RUN}" -eq 1 ]]; then
    log "DRY: isolate ${dbid} profile=${profile} + preflight + ${yaml}"
    echo "${group}|${class}|${label}|${name}|${profile}|DRY|" >>"${OUT}/results.tsv"
    continue
  fi

  set +e
  bash "${ROOT}/scripts/lab/isolate-round-db.sh" --db "${dbid}" --reinstall 2>&1 | tee -a "${LOG}" | tee "${OUT}/isolate-${label}.log"
  iso_rc=${PIPESTATUS[0]}
  set -e
  if [[ "${iso_rc}" -ne 0 ]]; then
    log "ERROR: isolate ${dbid} failed rc=${iso_rc}"
    echo "${group}|${class}|${label}|${name}|${profile}|FAIL|isolate=${iso_rc}|" >>"${OUT}/results.tsv"
    fails=$((fails + 1))
    continue
  fi

  # Confirm cgroup memory.max matches profile (especially 48G for TiDB wh100).
  if [[ "${dbid}" == "tidb" ]]; then
    set +e
    mem_max="$(cat /sys/fs/cgroup/dbench/tidb/memory.max 2>/dev/null || echo '?')"
    set -e
    log "tidb cgroup memory.max=${mem_max} (want profile=${profile})"
  fi

  set +e
  pf_args=(--profile "${profile}" --db "${dbid}")
  case "${dbid}" in
    postgresql|mysql|tidb|kaiwudb|oceanbase|cockroachdb|yugabyte) pf_args+=(--base) ;;
  esac
  dbench_bench_preflight "${pf_args[@]}" 2>&1 | tee -a "${LOG}"
  pf_rc=${PIPESTATUS[0]}
  set -e
  if [[ "${pf_rc}" -ne 0 ]]; then
    log "ERROR: preflight ${dbid} failed"
    echo "${group}|${class}|${label}|${name}|${profile}|FAIL|preflight|" >>"${OUT}/results.tsv"
    fails=$((fails + 1))
    continue
  fi

  marker="${OUT}/.marker-${label}-$(date +%s)"
  touch "${marker}"
  set +e
  ( cd "${ROOT}/target/run" && bash ./runExperiment.sh "${yaml}" ) 2>&1 | tee -a "${LOG}" | tee "${OUT}/${label}.log"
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
    log "ERROR: experiment rc=${rc} profile=${profile}"
    echo "${group}|${class}|${label}|${name}|${profile}|FAIL|rc=${rc}|${report}" >>"${OUT}/results.tsv"
    fails=$((fails + 1))
    [[ "${CONTINUE_ON_ERROR}" == "1" ]] || break
    continue
  fi

  if [[ -n "${report}" ]]; then
    set +e
    dbench_report_l2_lite "${report}" "${name}" 1
    gate_rc=$?
    set -e
    if [[ "${gate_rc}" -ne 0 ]]; then
      log "ERROR: report gate fail ${report}"
      echo "${group}|${class}|${label}|${name}|${profile}|FAIL|gate|${report}" >>"${OUT}/results.tsv"
      fails=$((fails + 1))
      continue
    fi
  fi

  log "OK ${label} profile=${profile} report=${report:-none}"
  echo "${group}|${class}|${label}|${name}|${profile}|OK|rc=0|${report}" >>"${OUT}/results.tsv"
done

{
  echo "formal-missing-backfill done fails=${fails}"
  echo "out=${OUT}"
  echo "tidb_wh100_profile=${TIDB_WH100_PROFILE}"
  echo "results=${OUT}/results.tsv"
} | tee "${OUT}/done.txt" | tee -a "${LOG}"
echo "done fails=${fails}" >"${ROOT}/generated/batch/formal-missing-backfill.done"
[[ "${fails}" -eq 0 ]]
exit $?
