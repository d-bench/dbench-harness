#!/usr/bin/env bash
# Exclusive A1–A8 flow smoke with host-metrics ON (not formal 1h/8h numbers).
# Covers: A1/A3 ⊂ A2 mock TPC-C 7DB; A6 ⊂ A5 mock sysbench 7DB;
#         A7 4× TSBS 1m write; A8 TiDB HA yaml with chaos OFF ~90s.
# Gate: data_paths non-empty, statements serviceLatMs>0 when count>0, tps_stats present.
#
# Usage (lab 75):
#   DBENCH_CGROUP_PROFILE=medium-8c32g ./scripts/lab/run-a1-a8-full-smoke.sh
#
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
# shellcheck source=lib/bench-flow-common.sh
. "${ROOT}/scripts/lab/lib/bench-flow-common.sh"
export DBENCH_FLOW_ROOT="${ROOT}"
export DBENCH_SSH_PORT="${DBENCH_SSH_PORT:-2233}"
export DBENCH_CGROUP_PROFILE="${DBENCH_CGROUP_PROFILE:-medium-8c32g}"
export DBENCH_SMOKE_HOST_METRICS=1
export DBENCH_REPORT_COLLECT_HOST_METRICS=1
export DBENCH_JAVA_OPTS="${DBENCH_JAVA_OPTS:--Xms1g -Xmx8g}"
export CONTINUE_ON_ERROR=1
# Default wipe+reinstall each round (same as formal). Opt out: DBENCH_REINSTALL_DB=0.
export DBENCH_REINSTALL_DB="${DBENCH_REINSTALL_DB:-1}"
# Flow smoke still isolates each round; shorten stop/start waits vs formal 1h runs.
export DBENCH_ISOLATE_STOP_WAIT_SEC="${DBENCH_ISOLATE_STOP_WAIT_SEC:-15}"
export DBENCH_ISOLATE_START_WAIT_SEC="${DBENCH_ISOLATE_START_WAIT_SEC:-90}"
# Prefer dbench-harness recover scripts that already have per-host node.env.
export DBENCH_OB_START_SCRIPT="${DBENCH_OB_START_SCRIPT:-/data/fyx/dbench-harness/oceanbase-recover.sh}"
# Flow smoke still isolates each round; shorten stop/start waits vs formal 1h runs.
export DBENCH_ISOLATE_STOP_WAIT_SEC="${DBENCH_ISOLATE_STOP_WAIT_SEC:-15}"
export DBENCH_ISOLATE_START_WAIT_SEC="${DBENCH_ISOLATE_START_WAIT_SEC:-90}"
# Prefer dbench-harness recover scripts that already have per-host node.env.
export DBENCH_OB_START_SCRIPT="${DBENCH_OB_START_SCRIPT:-/data/fyx/dbench-harness/oceanbase-recover.sh}"
export JAVA_HOME="${JAVA_HOME:-/usr/lib/jvm/java-17-openjdk-amd64}"
export PATH="${JAVA_HOME}/bin:${PATH}"

STAMP="$(date +%Y%m%d-%H%M%S)"
OUT="$ROOT/generated/batch/a1-a8-full-smoke-$STAMP"
mkdir -p "$OUT"
# Freeze batch start once — OUT mtime advances as logs/results are written and
# must not be used to filter report dirs (that under-counted earlier smoke gates).
date +%s >"$OUT/started.epoch"
LOG="$OUT/full-smoke.log"
echo "$OUT" >"$ROOT/generated/batch/a1-a8-full-smoke.latest"
echo "$$" >"$ROOT/generated/batch/a1-a8-full-smoke.pid"

stamp() { date '+%Y-%m-%d %H:%M:%S %z'; }
log() { printf '[%s] %s\n' "$(stamp)" "$*" | tee -a "$LOG"; }

# Influx smoke YAML may hold a stale token. Always refresh from admin-token.txt after isolate.
fill_influx_token() {
  local yaml="$ROOT/generated/compare/tsbs-scenarios/tsbs-influxdb-smoke-1m-write.yaml"
  dbench_fill_influx_yaml_token "${yaml}"
}

run_yaml() {
  local yaml="$1"
  local base
  base="$(basename "$yaml")"
  log "==== runExperiment ${base} ===="
  if [[ ! -f "$yaml" ]]; then
    log "FAIL missing $yaml"
    echo "MISSING|$yaml" >>"$OUT/results.tsv"
    return 1
  fi
  # A7 TSBS / A8 previously skipped isolate → DBs left DOWN after A2/A5 stop-others,
  # so every TSBS preflight failed with connection refused / timeout.
  set +e
  # Isolate chatter belongs in the smoke log (was only in nohup launch log).
  dbench_isolate_round "${base%.yaml}" 0 2>&1 | tee -a "$LOG"
  local iso_rc=${PIPESTATUS[0]}
  set -e
  if [[ "${iso_rc}" -ne 0 ]]; then
    log "ERROR: isolate failed for ${base} rc=${iso_rc}"
    echo "$(basename "$yaml")|rc=1|isolate" >>"$OUT/results.tsv"
    return 1
  fi
  # Influx wipe recreates admin-token.txt; always refresh YAML after isolate.
  case "${base}" in
    *influx*) fill_influx_token || true ;;
  esac
  set +e
  (
    cd "$ROOT/target/run"
    bash ./runExperiment.sh "$yaml"
  ) 2>&1 | tee -a "$LOG" | tee "$OUT/$(basename "$yaml" .yaml).log"
  local rc=${PIPESTATUS[0]}
  set -e
  echo "$(basename "$yaml")|rc=$rc" >>"$OUT/results.tsv"
  return "${rc}"
}

if pgrep -af 'DbenchHarness --experiment' | grep -v pgrep >/dev/null; then
  log "ERROR: lab not exclusive — DbenchHarness experiment already running"
  exit 1
fi
dbench_lab_lock_acquire "a1-a8-full-smoke:$$" || exit 1
trap 'dbench_lab_lock_release' EXIT

log "full smoke start profile=$DBENCH_CGROUP_PROFILE host_metrics=1 out=$OUT"

set +e
bash "$ROOT/scripts/lab/run-a-matrix-smoke.sh" --no-ui
rc_oltp=${PIPESTATUS[0]}
set -e
log "OLTP mock a2+a5 rc=$rc_oltp"

for y in \
  "$ROOT/generated/compare/tsbs-scenarios/tsbs-kaiwudb-smoke-1m-write.yaml" \
  "$ROOT/generated/compare/tsbs-scenarios/tsbs-tdengine-smoke-1m-write.yaml" \
  "$ROOT/generated/compare/tsbs-scenarios/tsbs-iotdb-smoke-1m-write.yaml" \
  "$ROOT/generated/compare/tsbs-scenarios/tsbs-influxdb-smoke-1m-write.yaml" \
  "$ROOT/generated/compare/a8-ha-1h/sysbench-tidb-ha-smoke-1m.yaml"
do
  run_yaml "$y" || true
done

python3 - "$OUT" "$ROOT/generated/reports" "$ROOT/generated/batch" <<'PY' | tee -a "$LOG" | tee "$OUT/report-gate.txt"
import json, sys, time
from pathlib import Path
out, reports, batch_root = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
# Prefer frozen started.epoch (written once). Never use OUT mtime — it moves
# forward as the smoke writes logs and would drop early A2/A5 reports.
epoch_file = out / "started.epoch"
if epoch_file.is_file():
    try:
        batch_start = float(epoch_file.read_text().strip())
    except ValueError:
        batch_start = out.stat().st_ctime
else:
    batch_start = out.stat().st_ctime if out.exists() else time.time() - 3600

# Collect report dirs from this smoke's results + matrix mock batches started
# at/after this smoke (a-mock-a2/a5 share the same exclusive window).
dirs = set()
def add_report(p: Path):
    if p.is_dir():
        dirs.add(p.resolve())

for tsv in [out / "results.tsv"]:
    if not tsv.is_file():
        continue
    for line in tsv.read_text(errors="replace").splitlines():
        parts = line.split("|")
        for part in parts:
            if "/generated/reports/" in part:
                add_report(Path(part.strip()))

# Matrix mock batches created during this smoke window
for b in sorted(batch_root.glob("a-mock-a[25]-*")):
    if not b.is_dir():
        continue
    # batch dir name stamp or ctime within window
    try:
        b_ctime = b.stat().st_ctime
    except OSError:
        continue
    if b_ctime < batch_start - 60:
        continue
    for name in ("results.tsv", "report-dirs.txt"):
        f = b / name
        if not f.is_file():
            continue
        for line in f.read_text(errors="replace").splitlines():
            line = line.strip()
            if not line:
                continue
            if "/generated/reports/" in line:
                # results.tsv: ...|path
                for part in line.split("|"):
                    if "/generated/reports/" in part:
                        add_report(Path(part.strip()))
            elif line.startswith("/") and "reports" in line:
                add_report(Path(line))

# Always merge name+epoch scan — A7/A8 results.tsv only has basename|rc, no
# report path, and matrix batches alone miss TSBS/HA smoke dirs.
for d in reports.iterdir():
    if not d.is_dir():
        continue
    name = d.name
    if not any(x in name for x in ("mock-1m", "smoke-1m", "wh1-mock")):
        continue
    try:
        mt = d.stat().st_mtime
    except OSError:
        continue
    if mt < batch_start - 30:
        continue
    # Ignore reports finished long after this smoke (later latfix / formal).
    if mt > batch_start + 6 * 3600:
        continue
    add_report(d)

fails = 0
checked = 0
for d in sorted(dirs, key=lambda p: p.name):
    name = d.name
    if not any(x in name for x in ("mock-1m", "smoke-1m", "wh1-mock")):
        continue
    checked += 1
    problems = []
    dd = d / "datadir_size.json"
    if dd.is_file():
        paths = json.loads(dd.read_text()).get("data_paths") or []
        if not paths:
            problems.append("data_paths_empty")
    else:
        problems.append("no_datadir_size")
    st = d / "statements.json"
    if st.is_file():
        rows = json.loads(st.read_text())
        if isinstance(rows, dict):
            rows = rows.get("statements") or rows.get("rows") or []
        for i, r in enumerate(rows):
            if isinstance(r, dict) and (r.get("count") or 0) > 0 and not (r.get("serviceLatMs") or 0) > 0:
                problems.append(f"stmt[{i}]_lat0")
    else:
        problems.append("no_statements")
    ts = d / "tps_stats.json"
    if ts.is_file():
        s = json.loads(ts.read_text())
        if any(s.get(k) is None for k in ("min", "avg", "max")):
            problems.append("tps_stats_incomplete")
    else:
        problems.append("no_tps_stats")
    if not (d / "report.md").is_file():
        problems.append("no_report.md")
    status = "OK" if not problems else "FAIL"
    if problems:
        fails += 1
    print(f"{status}\t{name}\t{','.join(problems) or '-'}")
print(f"# smoke_report_checked={checked}")
print(f"# smoke_report_fails={fails}")
PY

log "full smoke done oltp_rc=$rc_oltp summary=$OUT"
echo "done" >"$ROOT/generated/batch/a1-a8-full-smoke.done"
exit 0
