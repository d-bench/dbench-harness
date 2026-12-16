#!/usr/bin/env bash
# Formal A1–A8 campaign (exclusive lab 75/76/77).
# Order: A1 → A2 → A3 → A4 → A5 → A6 → A7 → A8 (serial, no suite mixing).
# Spec (2026-12-07 plan): DBENCH_CGROUP_PROFILE_FORCE=medium-8c32g for all suites,
# wipe+reinstall each round, L2-lite report gate + require-complete.
# A9 is not registered — stop after A8.
#
# Holds one lab lock for the whole campaign; each suite uses run-a-suite.sh
# (not nested run-a-matrix-all --formal, which would re-acquire the lock).
#
# Prereq: clean mock smoke (serviceLatMs / data_paths / tps).
# Usage (lab 75):
#   ./scripts/lab/run-a1-a8-formal.sh
#   ./scripts/lab/run-a1-a8-formal.sh --from a5
#   ./scripts/lab/run-a1-a8-formal.sh --from a2 --fail-fast
#
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
# shellcheck source=lib/bench-flow-common.sh
. "${ROOT}/scripts/lab/lib/bench-flow-common.sh"
export DBENCH_FLOW_ROOT="${ROOT}"

export DBENCH_SSH_PORT="${DBENCH_SSH_PORT:-2233}"
# This campaign: uniform medium for A1–A8 (overrides A1 small / A4 large defaults).
export DBENCH_CGROUP_PROFILE_FORCE="${DBENCH_CGROUP_PROFILE_FORCE:-medium-8c32g}"
export DBENCH_CGROUP_PROFILE="${DBENCH_CGROUP_PROFILE_FORCE}"
export DBENCH_REINSTALL_DB="${DBENCH_REINSTALL_DB:-1}"
export DBENCH_ISOLATE_DB="${DBENCH_ISOLATE_DB:-1}"
export CONTINUE_ON_ERROR="${CONTINUE_ON_ERROR:-1}"
export DBENCH_JAVA_OPTS="${DBENCH_JAVA_OPTS:--Xms1g -Xmx8g}"
export DBENCH_REPORT_FAIL_ON_ERROR="${DBENCH_REPORT_FAIL_ON_ERROR:-1}"
export DBENCH_REPORT_COLLECT_HOST_METRICS="${DBENCH_REPORT_COLLECT_HOST_METRICS:-1}"
export JAVA_HOME="${JAVA_HOME:-/usr/lib/jvm/java-17-openjdk-amd64}"
export PATH="${JAVA_HOME}/bin:${PATH}"

SUITES=(a1 a2 a3 a4 a5 a6 a7 a8)
FROM=""
FAIL_FAST=0
DRY_RUN=0

usage() {
  sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'
  exit 0
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage ;;
    --from)
      FROM="${2:-}"
      [[ -n "${FROM}" ]] || { echo "ERROR: --from needs a1|…|a8" >&2; exit 2; }
      shift 2
      ;;
    --fail-fast) FAIL_FAST=1; export CONTINUE_ON_ERROR=0; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    *)
      echo "Unknown arg: $1" >&2
      exit 2
      ;;
  esac
done

if [[ -n "${FROM}" ]]; then
  start=0
  filtered=()
  for s in "${SUITES[@]}"; do
    [[ "${start}" -eq 1 || "${s}" == "${FROM}" ]] && start=1 && filtered+=("${s}")
  done
  [[ "${#filtered[@]}" -gt 0 ]] || { echo "ERROR: --from ${FROM} not in a1..a8" >&2; exit 2; }
  SUITES=("${filtered[@]}")
fi

STAMP="$(date +%Y%m%d-%H%M%S)"
OUT="${ROOT}/generated/batch/a1-a8-formal-${STAMP}"
mkdir -p "${OUT}"
date +%s >"${OUT}/started.epoch"
LOG="${OUT}/formal.log"
echo "${OUT}" >"${ROOT}/generated/batch/a1-a8-formal.latest"
echo "$$" >"${ROOT}/generated/batch/a1-a8-formal.pid"

stamp() { date '+%Y-%m-%d %H:%M:%S %z'; }
log() { printf '[%s] %s\n' "$(stamp)" "$*" | tee -a "${LOG}"; }

# Map suite → matrix --apply-cgroup target (A7/A8 use nearest OLTP set; isolate
# still attaches TS DBs under DBENCH_CGROUP_PROFILE).
cgroup_apply_suite() {
  case "$1" in
    a1|a2|a3|a4|a5|a6) printf '%s\n' "$1" ;;
    a7) printf '%s\n' a5 ;;
    a8) printf '%s\n' a2 ;;
    *) printf '%s\n' a2 ;;
  esac
}

run_suite() {
  local s="$1"
  local cg_suite
  cg_suite="$(cgroup_apply_suite "${s}")"
  export DBENCH_CGROUP_PROFILE="${DBENCH_CGROUP_PROFILE_FORCE}"
  log "======== formal suite=${s} profile=${DBENCH_CGROUP_PROFILE} cgroup_apply=${cg_suite} ========"

  if [[ "${DRY_RUN}" -eq 1 ]]; then
    log "DRY: apply-cgroup ${cg_suite}; run-a-suite --suite ${s} --preflight --require-report-gate --require-complete"
    echo "${s}|DRY" >>"${OUT}/results.tsv"
    return 0
  fi

  set +e
  bash "${ROOT}/scripts/lab/run-a-matrix-all.sh" --suite "${cg_suite}" --apply-cgroup 2>&1 | tee -a "${LOG}"
  bash "${ROOT}/scripts/lab/run-a-matrix-all.sh" --suite "${cg_suite}" --verify-cgroup 2>&1 | tee -a "${LOG}"
  local vrc=${PIPESTATUS[0]}
  set -e
  if [[ "${vrc}" -ne 0 ]]; then
    log "WARN: cgroup verify rc=${vrc} for ${cg_suite} (continue; isolate may still attach)"
  fi

  set +e
  bash "${ROOT}/scripts/lab/run-a-suite.sh" \
    --suite "${s}" \
    --preflight \
    --require-report-gate \
    --require-complete \
    --no-ui \
    2>&1 | tee -a "${LOG}" | tee "${OUT}/suite-${s}.log"
  local rc=${PIPESTATUS[0]}
  set -e

  # Best-effort rollback OS caps between suites (do NOT pass --dry-run —
  # that can leak DRY_RUN into the environment for nested suite shells).
  set +e
  for host in 10.110.105.75 10.110.105.76 10.110.105.67; do
    ssh -o BatchMode=yes -o ConnectTimeout=8 -p "${DBENCH_SSH_PORT}" "root@${host}" \
      'CG=/data/fyx/dbench-harness/cgroup; for db in postgresql mysql tidb kaiwudb oceanbase cockroachdb yugabyte tdengine iotdb influxdb; do
         [[ -x $CG/db-reattach.sh ]] && bash $CG/db-reattach.sh "$db" --profile unlimited 2>/dev/null || true
       done' 2>/dev/null || true
  done
  set -e

  echo "${s}|rc=${rc}" >>"${OUT}/results.tsv"
  # Record latest suite batch pointer if present
  if [[ -f "${ROOT}/generated/batch/a-${s}.latest" ]]; then
    cp -a "${ROOT}/generated/batch/a-${s}.latest" "${OUT}/a-${s}.latest" 2>/dev/null || true
  fi
  ls -td "${ROOT}/generated/batch/a-${s}-"* 2>/dev/null | head -1 | tee "${OUT}/a-${s}.batch" >/dev/null || true
  return "${rc}"
}

if pgrep -af 'DbenchHarness --experiment' | grep -v pgrep >/dev/null; then
  log "ERROR: lab not exclusive — DbenchHarness experiment already running"
  exit 1
fi
dbench_lab_lock_acquire "a1-a8-formal:$$" || exit 1
trap 'dbench_lab_lock_release' EXIT

log "A1–A8 formal start suites=${SUITES[*]} force_profile=${DBENCH_CGROUP_PROFILE_FORCE} reinstall=${DBENCH_REINSTALL_DB} out=${OUT}"

total_fails=0
for s in "${SUITES[@]}"; do
  rc=0
  run_suite "${s}" || rc=$?
  if [[ "${rc}" -ne 0 ]]; then
    total_fails=$((total_fails + 1))
    log "ERROR: suite ${s} failed rc=${rc} (fails=${total_fails})"
    if [[ "${FAIL_FAST}" -eq 1 ]]; then
      log "fail-fast: stopping campaign"
      break
    fi
    log "CONTINUE_ON_ERROR: proceeding to next suite"
  else
    log "suite ${s} OK"
  fi
done

log "A1–A8 formal done fails=${total_fails} summary=${OUT}"
echo "done fails=${total_fails}" >"${ROOT}/generated/batch/a1-a8-formal.done"
echo "done fails=${total_fails}" >"${OUT}/done.txt"
[[ "${total_fails}" -eq 0 ]]
exit $?
