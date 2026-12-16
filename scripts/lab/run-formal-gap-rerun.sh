#!/usr/bin/env bash
# Re-run A1–A8 formal gaps after harness fixes + kernel-failure confirmation.
#
# Order (optimized):
#   1) A7 Influx ×4          — harness fix (token fill); expect OK
#   2) TiDB wh100 ×2         — kernel/load confirm (LoadData)
#   3) A8 TSBS-HA ×3         — kernel confirm (RPO/RTO under node-process)
#
# Analysis: docs/A1-A8-FORMAL-FAILURE-ANALYSIS-20261209.md
#
# Usage (lab 75):
#   ./scripts/lab/run-formal-gap-rerun.sh
#   ./scripts/lab/run-formal-gap-rerun.sh --from tidb-wh100
#   ./scripts/lab/run-formal-gap-rerun.sh --only influx
#   ./scripts/lab/run-formal-gap-rerun.sh --dry-run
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

FROM=""
ONLY=""
DRY_RUN=0

# group|class|label|dbid|rel|name|profile(optional; default DBENCH_CGROUP_PROFILE_FORCE)
# class: harness-fix | kernel-confirm
# TiDB wh100: use medium-8c48g (32G OOM). Prefer run-formal-missing-backfill.sh for
# full matrix gaps; this script keeps the original kernel-confirm path.
TIDB_WH100_PROFILE="${TIDB_WH100_PROFILE:-medium-8c48g}"
JOBS=(
  "influx|harness-fix|InfluxDB-s1-w|influxdb|tsbs-scenarios|tsbs-influxdb-scenario-1-write|"
  "influx|harness-fix|InfluxDB-s1-r|influxdb|tsbs-scenarios|tsbs-influxdb-scenario-1-read|"
  "influx|harness-fix|InfluxDB-s2-w|influxdb|tsbs-scenarios|tsbs-influxdb-scenario-2-write|"
  "influx|harness-fix|InfluxDB-s2-r|influxdb|tsbs-scenarios|tsbs-influxdb-scenario-2-read|"
  "tidb-wh100|kernel-confirm|TiDB-wh100-a3|tidb|tpcc|tpcc-tidb-wh100-stress-1h|${TIDB_WH100_PROFILE}"
  "tidb-wh100|kernel-confirm|TiDB-wh100-a4|tidb|tpcc|tpcc-tidb-wh100-stress-1h|${TIDB_WH100_PROFILE}"
  "a8-tsbs|kernel-confirm|IoTDB-tsbs|iotdb|a8-ha-1h|tsbs-iotdb-ha-1h|"
  "a8-tsbs|kernel-confirm|TDengine-tsbs|tdengine|a8-ha-1h|tsbs-tdengine-ha-1h|"
  "a8-tsbs|kernel-confirm|KaiwuDB-tsbs|kaiwudb|a8-ha-1h|tsbs-kaiwudb-ha-1h|"
)

usage() {
  sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'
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
    --dry-run) DRY_RUN=1; shift ;;
    *)
      echo "Unknown arg: $1" >&2
      exit 2
      ;;
  esac
done

STAMP="$(date +%Y%m%d-%H%M%S)"
OUT="${ROOT}/generated/batch/formal-gap-rerun-${STAMP}"
mkdir -p "${OUT}"
LOG="${OUT}/gap-rerun.log"
ANALYSIS_SRC="${ROOT}/docs/A1-A8-FORMAL-FAILURE-ANALYSIS-20261209.md"
echo "${OUT}" >"${ROOT}/generated/batch/formal-gap-rerun.latest"
cp -f "${ANALYSIS_SRC}" "${OUT}/KERNEL-FAILURE-ANALYSIS.md" 2>/dev/null || true

stamp() { date '+%Y-%m-%d %H:%M:%S %z'; }
log() { printf '[%s] %s\n' "$(stamp)" "$*" | tee -a "${LOG}"; }

# Ignore this process and its nohup parent; only block other campaign runners.
if pgrep -af 'DbenchHarness --experiment|run-a1-a8-formal|run-tidb-formal|run-a-suite.sh' \
  | grep -v pgrep | grep -v "run-formal-gap-rerun" >/dev/null; then
  log "ERROR: lab busy — stop other runners first"
  pgrep -af 'DbenchHarness --experiment|run-a1-a8-formal|run-tidb-formal|run-a-suite.sh' | grep -v pgrep || true
  exit 1
fi

dbench_lab_lock_acquire "formal-gap-rerun:$$" || exit 1
trap 'dbench_lab_lock_release' EXIT

log "formal gap re-run start profile=${DBENCH_CGROUP_PROFILE} out=${OUT}"
log "analysis=${ANALYSIS_SRC}"
log "order: influx(harness-fix) → tidb-wh100(kernel) → a8-tsbs(kernel)"

: >"${OUT}/results.tsv"
fails=0
started=0

for entry in "${JOBS[@]}"; do
  IFS='|' read -r group class label dbid rel name profile <<<"${entry}"
  profile="${profile:-${DBENCH_CGROUP_PROFILE_FORCE}}"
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
    log "DRY: isolate ${dbid} profile=${profile} + token-fill(if influx) + preflight + ${yaml}"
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

  if [[ "${dbid}" == "influxdb" ]]; then
    fill_msg="$(dbench_fill_influx_yaml_token "${yaml}" 2>&1 || true)"
    [[ -n "${fill_msg}" ]] && log "${fill_msg}"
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
    log "ERROR: experiment rc=${rc} class=${class} profile=${profile}"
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

  log "OK ${label} class=${class} profile=${profile} report=${report:-none}"
  echo "${group}|${class}|${label}|${name}|${profile}|OK|rc=0|${report}" >>"${OUT}/results.tsv"
done

{
  echo "formal-gap-rerun done fails=${fails}"
  echo "out=${OUT}"
  echo "analysis=${OUT}/KERNEL-FAILURE-ANALYSIS.md"
  echo "results=${OUT}/results.tsv"
} | tee "${OUT}/done.txt" | tee -a "${LOG}"
echo "done fails=${fails}" >"${ROOT}/generated/batch/formal-gap-rerun.done"
[[ "${fails}" -eq 0 ]]
exit $?
