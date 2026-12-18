#!/usr/bin/env bash
# Shared helpers for formal bench flow (database-bench + single-run automation).
# Source from lab runners: . "${ROOT}/scripts/lab/lib/bench-flow-common.sh"
#
# Provides:
#   - Lab lock / unlock (exclusive 75/76/77 runs)
#   - Bench preflight wrapper
#   - L2-lite report gate
#   - Suite completeness helpers
#
# Env:
#   DBENCH_LAB_LOCK_FILE   default /tmp/dbench-harness-lab.lock
#   DBENCH_LAB_LOCK_HOLDER optional label written into lock file

dbench_flow_stamp() { date '+%Y-%m-%d %H:%M:%S %z'; }
dbench_flow_log() { printf '[%s] %s\n' "$(dbench_flow_stamp)" "$*"; }

DBENCH_LAB_LOCK_FILE="${DBENCH_LAB_LOCK_FILE:-/tmp/dbench-harness-lab.lock}"

dbench_lab_lock_acquire() {
  local holder="${1:-dbench-harness-$$}"
  local fd=9
  eval "exec ${fd}>\"${DBENCH_LAB_LOCK_FILE}\""
  if ! flock -n "${fd}"; then
    local other
    other="$(head -1 "${DBENCH_LAB_LOCK_FILE}" 2>/dev/null || echo unknown)"
    dbench_flow_log "ERROR: lab lock busy (${DBENCH_LAB_LOCK_FILE}); holder=${other}"
    return 1
  fi
  printf '%s\npid=%s\nhost=%s\nstarted=%s\n' \
    "${holder}" "$$" "$(hostname 2>/dev/null || echo ?)" "$(dbench_flow_stamp)" \
    >"${DBENCH_LAB_LOCK_FILE}"
  dbench_flow_log "lab lock acquired: ${DBENCH_LAB_LOCK_FILE} (${holder})"
  # Keep fd open for duration of process; unlock on EXIT via trap in caller.
  export DBENCH_LAB_LOCK_FD="${fd}"
  return 0
}

dbench_lab_lock_release() {
  local fd="${DBENCH_LAB_LOCK_FD:-}"
  if [[ -n "${fd}" ]]; then
    eval "exec ${fd}>&-" || true
    unset DBENCH_LAB_LOCK_FD
  fi
  # Best-effort remove empty/stale content (flock released when fd closed).
  dbench_flow_log "lab lock released: ${DBENCH_LAB_LOCK_FILE}"
}

# Run check-bench-preflight.sh. Args passed through.
# Usage: dbench_bench_preflight [--base] [--profile NAME] ...
dbench_bench_preflight() {
  local root="${DBENCH_FLOW_ROOT:-}"
  local script
  if [[ -z "${root}" ]]; then
    root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
  fi
  script="${root}/scripts/lab/check-bench-preflight.sh"
  if [[ ! -x "${script}" ]]; then
    dbench_flow_log "ERROR: missing ${script}"
    return 1
  fi
  dbench_flow_log "preflight: ${script} $*"
  bash "${script}" "$@"
}

# L2-lite gate for a single report directory. Returns 0 if pass.
# Checks: report.md, tps_series.json non-empty, datadir_size.json present (soft unless STRICT).
dbench_report_l2_lite() {
  local report="$1"
  local name="${2:-}"
  local strict="${3:-${DBENCH_REQUIRE_REPORT_GATE:-0}}"
  local missing=()
  local soft=()

  [[ -d "${report}" ]] || {
    dbench_flow_log "REPORT GATE FAIL ${name}: missing dir ${report}"
    return 1
  }
  [[ -f "${report}/report.md" ]] || missing+=("report.md")
  if [[ ! -f "${report}/tps_series.json" ]]; then
    missing+=("tps_series.json")
  else
    # non-empty series; when tps_stats.json exists, extrema must match (rel_tol 0.5%)
    python3 - "${report}/tps_series.json" "${report}/tps_stats.json" <<'PY' 2>/dev/null
import json, sys
from pathlib import Path

series_path = Path(sys.argv[1])
stats_path = Path(sys.argv[2]) if len(sys.argv) > 2 else None
with series_path.open() as f:
    d = json.load(f)
points = []
if isinstance(d, list):
    points = d
elif isinstance(d, dict):
    for k in ("series", "points", "data", "samples"):
        v = d.get(k)
        if isinstance(v, list) and v:
            points = v
            break
    if not points:
        for v in d.values():
            if isinstance(v, list) and v:
                points = v
                break
if not points:
    sys.exit(1)

vals = []
for row in points:
    try:
        if isinstance(row, (list, tuple)) and len(row) >= 2:
            v = float(row[1])
        elif isinstance(row, dict):
            v = float(row.get("tps") or row.get("v"))
        else:
            continue
        if v > 0:
            vals.append(v)
    except (TypeError, ValueError):
        continue
if not vals:
    sys.exit(0)

# Formal honesty: a non-empty positive series requires aligned tps_stats.
if stats_path is None or not stats_path.is_file():
    sys.exit(6)

try:
    stats = json.loads(stats_path.read_text(encoding="utf-8"))
except (OSError, json.JSONDecodeError):
    sys.exit(2)

rel_tol = 0.005
exp = {
    "min": float(min(vals)),
    "max": float(max(vals)),
    "avg": float(sum(vals) / len(vals)),
}
for key in ("min", "max", "avg"):
    if stats.get(key) is None:
        sys.exit(3)
    got = float(stats[key])
    want = exp[key]
    if abs(got - want) / max(abs(want), 1e-9) > rel_tol:
        sys.exit(4)
n = stats.get("n")
if n is not None and int(float(n)) <= 1 and len(points) > 10:
    sys.exit(5)
sys.exit(0)
PY
    local tps_rc=$?
    if [[ "${tps_rc}" -eq 1 ]]; then
      missing+=("tps_series.json(empty)")
    elif [[ "${tps_rc}" -eq 2 ]]; then
      missing+=("tps_stats.json(unreadable)")
    elif [[ "${tps_rc}" -eq 3 ]]; then
      missing+=("tps_stats.min/max/avg(missing)")
    elif [[ "${tps_rc}" -eq 4 ]]; then
      missing+=("tps_stats≠series")
    elif [[ "${tps_rc}" -eq 5 ]]; then
      missing+=("tps_stats.n_stub")
    elif [[ "${tps_rc}" -eq 6 ]]; then
      missing+=("tps_stats.json(missing-with-series)")
    elif [[ "${tps_rc}" -ne 0 ]]; then
      missing+=("tps_series/stats(check-failed)")
    fi
  fi

  if [[ ! -f "${report}/datadir_size.json" ]]; then
    soft+=("datadir_size.json")
  else
    if ! python3 - "${report}/datadir_size.json" <<'PY' 2>/dev/null
import json,sys
d=json.load(open(sys.argv[1]))
paths=d.get("data_paths") or d.get("paths") or []
if isinstance(paths,str): paths=[paths]
sys.exit(0 if paths else 1)
PY
    then
      soft+=("datadir_size.data_paths")
    fi
  fi

  if [[ ! -d "${report}/host_metrics" ]] && ! compgen -G "${report}/host_metrics/*/metrics.csv" >/dev/null 2>&1; then
    soft+=("host_metrics")
  fi

  # statements.json: every success row with count>0 must have serviceLatMs>0
  if [[ -f "${report}/statements.json" ]]; then
    if ! python3 - "${report}/statements.json" <<'PY' 2>/dev/null
import json, sys
rows = json.load(open(sys.argv[1]))
if isinstance(rows, dict):
    rows = rows.get("statements") or rows.get("rows") or []
bad = 0
for r in rows if isinstance(rows, list) else []:
    if not isinstance(r, dict):
        continue
    c = r.get("count") or 0
    if float(c) <= 0:
        continue
    lat = r.get("serviceLatMs") or 0
    if float(lat) <= 0:
        bad += 1
sys.exit(1 if bad else 0)
PY
    then
      missing+=("statements.serviceLatMs=0")
    fi
  else
    soft+=("statements.json")
  fi

  if [[ "${#missing[@]}" -gt 0 ]]; then
    dbench_flow_log "REPORT GATE FAIL ${name}: missing ${missing[*]}"
    return 1
  fi
  if [[ "${#soft[@]}" -gt 0 ]]; then
    if [[ "${strict}" == "1" || "${strict}" == "true" ]]; then
      dbench_flow_log "REPORT GATE FAIL ${name}: soft→strict ${soft[*]}"
      return 1
    fi
    dbench_flow_log "REPORT GATE WARN ${name}: ${soft[*]}"
  else
    dbench_flow_log "REPORT GATE OK ${name}"
  fi
  return 0
}

# Count expected vs OK rows in results.tsv. Echoes: expected ok fail other
dbench_suite_results_stats() {
  local tsv="$1"
  local expected="$2"
  local ok=0 fail=0 other=0
  [[ -f "${tsv}" ]] || {
    echo "0 0 0"
    return 0
  }
  while IFS='|' read -r _l _n status _rest; do
    case "${status}" in
      OK) ok=$((ok + 1)) ;;
      FAIL|OK_NO_REPORT|MISSING) fail=$((fail + 1)) ;;
      DRY) other=$((other + 1)) ;;
      *) other=$((other + 1)) ;;
    esac
  done <"${tsv}"
  echo "${expected} ${ok} ${fail} ${other}"
}

# Map an experiment yaml basename to the lab database id.
dbench_job_db_id() {
  local name="$1"
  case "$name" in
    *postgresql*) printf '%s\n' postgresql ;;
    *influx*) printf '%s\n' influxdb ;;
    *mysql*) printf '%s\n' mysql ;;
    *tidb*) printf '%s\n' tidb ;;
    *kaiwudb*) printf '%s\n' kaiwudb ;;
    *oceanbase*) printf '%s\n' oceanbase ;;
    *cockroach*) printf '%s\n' cockroachdb ;;
    *yugabyte*) printf '%s\n' yugabyte ;;
    *tdengine*) printf '%s\n' tdengine ;;
    *iotdb*) printf '%s\n' iotdb ;;
    *) printf '\n' ;;
  esac
}

# After Influx wipe+ensure-up, admin-token.txt is rotated. Experiment YAML must
# carry the new bearer in password: "..." or Java preflight gets HTTP 401.
# Usage: dbench_fill_influx_yaml_token /path/to/experiment.yaml
dbench_fill_influx_yaml_token() {
  local yaml="${1:-}"
  local token_file="${INFLUX_TOKEN_FILE:-/data/fyx/ssd/influxdb-data/admin-token.txt}"
  [[ -n "${yaml}" && -f "${yaml}" && -f "${token_file}" ]] || return 0
  python3 - "$yaml" "$token_file" <<'PY'
import re, sys
from pathlib import Path
yaml, token_file = sys.argv[1], sys.argv[2]
text = Path(yaml).read_text(encoding="utf-8")
raw = re.sub(r"\x1b\[[0-9;]*m", "", Path(token_file).read_text(errors="replace"))
token = ""
for line in raw.splitlines():
    line = line.strip()
    if line.startswith("Token:"):
        token = line.split(":", 1)[1].strip()
        break
if not token:
    for line in raw.splitlines():
        line = line.strip()
        if line.startswith("apiv3_"):
            token = line
            break
        if line.startswith("Token:"):
            token = line.split(":", 1)[-1].strip()
            break
if not token:
    for line in raw.splitlines():
        line = line.strip()
        if line and not line.startswith("#") and "New token" not in line:
            token = line
            break
if not token:
    sys.exit(0)
esc = token.replace("\\", "\\\\").replace('"', '\\"')
# Quoted (canonical) or unquoted (lab hand-edits / prior fills) — always write quoted.
pat = re.compile(r'(?m)^(\s+password:\s*)(?:"[^"]*"|\'[^\']*\'|\S*)\s*$')
text2, n = pat.subn(r'\1"' + esc + '"', text, count=8)
if text2 != text:
    Path(yaml).write_text(text2, encoding="utf-8")
    print(f"influx yaml token filled ({yaml}; replacements={n})")
PY
}

# Stop other lab databases and start this round's database.
# dry=1 prints the plan and does not SSH.
# DBENCH_REINSTALL_DB default 1: wipe target data dirs + re-bootstrap before ensure-up.
dbench_isolate_round() {
  local name="$1"
  local dry="${2:-0}"
  case "${DBENCH_ISOLATE_DB:-1}" in
    0|false|FALSE|no|NO) return 0 ;;
  esac
  local root="${DBENCH_FLOW_ROOT:-}"
  if [[ -z "${root}" ]]; then
    root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
  fi
  local db
  local extra=()
  db="$(dbench_job_db_id "${name}")"
  if [[ -z "${db}" ]]; then
    dbench_flow_log "ERROR: cannot map ${name} to a database id for isolation"
    return 2
  fi
  case "${DBENCH_REINSTALL_DB:-1}" in
    0|false|FALSE|no|NO) extra+=(--no-reinstall) ;;
    *) extra+=(--reinstall) ;;
  esac
  dbench_flow_log "isolate round db=${db} reinstall=${DBENCH_REINSTALL_DB:-1}"
  if [[ "${dry}" == "1" ]]; then
    bash "${root}/scripts/lab/isolate-round-db.sh" --db "${db}" --dry-run "${extra[@]}"
  else
    bash "${root}/scripts/lab/isolate-round-db.sh" --db "${db}" "${extra[@]}"
  fi
}

# One suite → cgroup profile table. Per node, not summed across 75/76/77.
# A1–A6 are exported by run-a-matrix-all.sh. A7 / a7s34 / a8 are exported by
# run-a-suite.sh when DBENCH_CGROUP_PROFILE is unset.
# Override all suites (A1–A8 campaign): DBENCH_CGROUP_PROFILE_FORCE=medium-8c32g
dbench_suite_cgroup_profile() {
  if [[ -n "${DBENCH_CGROUP_PROFILE_FORCE:-}" ]]; then
    printf '%s' "${DBENCH_CGROUP_PROFILE_FORCE}"
    return 0
  fi
  case "$1" in
    a1) printf '%s' "small-4c16g" ;;
    a2|a3|a5|a6|a7|a7s34|a8) printf '%s' "medium-8c32g" ;;
    a4) printf '%s' "large-16c64g" ;;
    *)
      echo "ERROR: unknown suite '$1'" >&2
      return 2
      ;;
  esac
}

dbench_suite_is_complete() {
  local tsv="$1"
  local expected="$2"
  local stats e ok fail other
  stats="$(dbench_suite_results_stats "${tsv}" "${expected}")"
  read -r e ok fail other <<<"${stats}"
  [[ "${ok}" -eq "${expected}" && "${fail}" -eq 0 ]]
}
