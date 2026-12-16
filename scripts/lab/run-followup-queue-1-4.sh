#!/usr/bin/env bash
# Follow-up queue (latest bench norms):
#   1) A2 Yugabyte wh10 resume → refresh compare-a-a2 (7 OK)
#   2) A4 CockroachDB wh100 resume (wipe+dbench-harness, -Xmx8g) → 7/7 then compare/gate
#   3) Phase2 durability short-window · IoTDB + TDengine · node-process · 1 inject each
#   4) A6 sysbench 64×8h · 7 DBs
#
# Norms: DBENCH_SSH_PORT=2233 · check-bench-preflight --base · --require-report-gate ·
#        data_paths/host via suite · CONTINUE_ON_ERROR · no parallel suites ·
#        A4 incomplete → do NOT publish as full seven-DB shelf · fault_type: node-process
#
# BEFORE RERUN (or the quality gate fails again): docs/lab-bench-preflight.md
#   「注意事项（重跑必读 · 2026-12-07）」
#   1) Suite YAML must set experiment.databaseId or report.dataPaths, then
#      package the current jar on the lab. Empty data_paths + --require-report-gate
#      marks COMPLETED jobs FAIL (soft→strict datadir_size.data_paths).
#   2) Phase2 must call: bash ./runExperiment.sh "$yaml"   (no -f; $1 is the file).
#
# Usage (on lab 75):
#   ./scripts/lab/run-followup-queue-1-4.sh
#   ./scripts/lab/run-followup-queue-1-4.sh --from 2
#   ./scripts/lab/run-followup-queue-1-4.sh --from 3 --skip-a6
#   ./scripts/lab/run-followup-queue-1-4.sh --dry-run
#
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

export DBENCH_SSH_PORT="${DBENCH_SSH_PORT:-2233}"
export CONTINUE_ON_ERROR="${CONTINUE_ON_ERROR:-1}"
export JAVA_HOME="${JAVA_HOME:-/usr/lib/jvm/java-17-openjdk-amd64}"
export PATH="${JAVA_HOME}/bin:${PATH}"
export START_UI="${START_UI:-1}"
# Driver heap: A4 CRDB previously OOM'd at 4g
export DBENCH_JAVA_OPTS="${DBENCH_JAVA_OPTS:--Xms1g -Xmx8g}"

A2_RESUME_BATCH="${DBENCH_A2_RESUME_BATCH:-$ROOT/generated/batch/a-a2-20261203-093758}"
A4_RESUME_BATCH="${DBENCH_A4_RESUME_BATCH:-$ROOT/generated/batch/a-a4-20261202-095707}"
# Prefer newer incomplete A4 resume batch if present
if [[ -f "$ROOT/generated/batch/a-a4-20261203-002842/results.tsv" ]]; then
  A4_RESUME_BATCH="${DBENCH_A4_RESUME_BATCH:-$ROOT/generated/batch/a-a4-20261203-002842}"
fi

STAMP="$(date +%Y%m%d-%H%M%S)"
LOG_DIR="$ROOT/generated/batch"
STATE_DIR="$LOG_DIR/followup-1-4-$STAMP"
MASTER_LOG="$LOG_DIR/followup-1-4-$STAMP.log"
mkdir -p "$STATE_DIR" "$LOG_DIR"

FROM=1
SKIP_A6=0
DRY_RUN=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help)
      sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    --from)
      FROM="${2:-1}"
      shift 2
      ;;
    --skip-a6) SKIP_A6=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    --a2-batch) A2_RESUME_BATCH="${2:-}"; shift 2 ;;
    --a4-batch) A4_RESUME_BATCH="${2:-}"; shift 2 ;;
    *)
      echo "Unknown arg: $1" >&2
      exit 2
      ;;
  esac
done

stamp() { date '+%Y-%m-%d %H:%M:%S %z'; }
log() { printf '[%s] %s\n' "$(stamp)" "$*" | tee -a "$MASTER_LOG"; }

echo "$MASTER_LOG" >"$LOG_DIR/followup-1-4.latest-log"
echo "$$" >"$LOG_DIR/followup-1-4.pid"
log "followup-1-4 start from=$FROM skip_a6=$SKIP_A6 dry_run=$DRY_RUN java_opts=$DBENCH_JAVA_OPTS"
log "a2_resume=$A2_RESUME_BATCH a4_resume=$A4_RESUME_BATCH state=$STATE_DIR"

suite_extra_args() {
  # Newer run-a-suite supports --preflight / --require-report-gate; older lab trees may not.
  local -n _out=$1
  _out=()
  if bash "$ROOT/scripts/lab/run-a-suite.sh" --help 2>&1 | grep -q -- '--preflight'; then
    _out+=(--preflight)
  fi
  if bash "$ROOT/scripts/lab/run-a-suite.sh" --help 2>&1 | grep -q -- '--require-report-gate'; then
    _out+=(--require-report-gate)
  fi
}

run_bench_preflight() {
  local profile="$1"
  shift
  local dbs=("$@")
  if [[ ! -x "$ROOT/scripts/lab/check-bench-preflight.sh" ]]; then
    log "WARN: check-bench-preflight.sh missing — skip standalone preflight"
    return 0
  fi
  local args=(--base --profile "$profile")
  if [[ ${#dbs[@]} -gt 0 ]]; then
    local joined
    joined="$(IFS=,; echo "${dbs[*]}")"
    args+=(--db "$joined")
  fi
  log "bench-preflight: ${args[*]}"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "DRY: check-bench-preflight ${args[*]}"
    return 0
  fi
  set +e
  bash "$ROOT/scripts/lab/check-bench-preflight.sh" "${args[@]}" 2>&1 | tee -a "$MASTER_LOG" | tee "$STATE_DIR/preflight-${profile}.log"
  local rc=${PIPESTATUS[0]}
  set -e
  if [[ "$rc" -ne 0 ]]; then
    log "WARN: preflight rc=$rc (continue; formal gate soft unless DBENCH_PREFLIGHT_HARD=1)"
    if [[ "${DBENCH_PREFLIGHT_HARD:-0}" == "1" ]]; then
      return "$rc"
    fi
  fi
  return 0
}

drop_yb_bmsql() {
  log "==== drop Yugabyte bmsql_* ===="
  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "DRY: drop YB bmsql"
    return 0
  fi
  PGPASSWORD=yugabyte psql -h 10.110.105.75 -p 5433 -U yugabyte -d yugabyte -v ON_ERROR_STOP=0 \
    -c "DROP TABLE IF EXISTS bmsql_order_line CASCADE;" \
    -c "DROP TABLE IF EXISTS bmsql_new_order CASCADE;" \
    -c "DROP TABLE IF EXISTS bmsql_oorder CASCADE;" \
    -c "DROP TABLE IF EXISTS bmsql_history CASCADE;" \
    -c "DROP TABLE IF EXISTS bmsql_customer CASCADE;" \
    -c "DROP TABLE IF EXISTS bmsql_stock CASCADE;" \
    -c "DROP TABLE IF EXISTS bmsql_item CASCADE;" \
    -c "DROP TABLE IF EXISTS bmsql_district CASCADE;" \
    -c "DROP TABLE IF EXISTS bmsql_warehouse CASCADE;" \
    -c "DROP TABLE IF EXISTS bmsql_config CASCADE;" \
    -c "\\dt bmsql*" \
    2>&1 | tee -a "$MASTER_LOG" | tee "$STATE_DIR/yb-drop.log"
}

step1_a2_yb() {
  log "==== STEP1 A2 Yugabyte wh10 resume ===="
  export DBENCH_CGROUP_PROFILE=medium-8c32g
  run_bench_preflight medium-8c32g yugabyte
  drop_yb_bmsql
  local extra=()
  suite_extra_args extra
  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "DRY: run-a2 --resume $A2_RESUME_BATCH ${extra[*]}"
    return 0
  fi
  set +e
  bash "$ROOT/scripts/lab/run-a2.sh" \
    --resume "$A2_RESUME_BATCH" \
    "${extra[@]}" \
    2>&1 | tee -a "$MASTER_LOG" | tee "$STATE_DIR/a2-resume.log"
  local rc=${PIPESTATUS[0]}
  set -e
  local batch
  batch="$(ls -dt "$ROOT"/generated/batch/a-a2-* 2>/dev/null | head -1 || true)"
  echo "batch=$batch rc=$rc" | tee "$STATE_DIR/a2-outcome.txt"
  if [[ -n "$batch" && -f "$batch/results.tsv" ]]; then
    cp -f "$batch/results.tsv" "$STATE_DIR/a2-results.tsv"
    local yb
    yb="$(grep -E '^Yugabyte\|' "$batch/results.tsv" || true)"
    log "A2 Yugabyte row: $yb"
  fi
  log "STEP1 done rc=$rc"
  return 0
}

crdb_wipe_reinit() {
  log "==== CRDB wipe+init (license + dbench-harness) ===="
  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "DRY: wipe CRDB"
    return 0
  fi
  local h
  for h in 75 76 77; do
    ssh -o BatchMode=yes -o ConnectTimeout=20 -p "$DBENCH_SSH_PORT" "root@10.110.105.$h" \
      'pkill -9 -x cockroach || true; sleep 1; pgrep -a cockroach || echo cockroach-down' \
      | tee -a "$MASTER_LOG" || true
  done
  ssh -o BatchMode=yes -p "$DBENCH_SSH_PORT" root@10.110.105.75 \
    'rm -rf /data/fyx/ssd/cockroachdb/cockroachdb-data1; mkdir -p /data/fyx/ssd/cockroachdb/cockroachdb-data1; chown -R root:root /data/fyx/ssd/cockroachdb/cockroachdb-data1'
  ssh -o BatchMode=yes -p "$DBENCH_SSH_PORT" root@10.110.105.76 \
    'rm -rf /data/fyx/ssd/cockroachdb/cockroachdb-data2; mkdir -p /data/fyx/ssd/cockroachdb/cockroachdb-data2; chown -R root:root /data/fyx/ssd/cockroachdb/cockroachdb-data2'
  ssh -o BatchMode=yes -p "$DBENCH_SSH_PORT" root@10.110.105.67 \
    'rm -rf /data/fyx/ssd/cockroachdb/cockroachdb-data3; mkdir -p /data/fyx/ssd/cockroachdb/cockroachdb-data3; chown -R root:root /data/fyx/ssd/cockroachdb/cockroachdb-data3'
  for h in 75 76 77; do
    ssh -o BatchMode=yes -p "$DBENCH_SSH_PORT" "root@10.110.105.$h" \
      'timeout 45 bash /data/fyx/cockroachdb/start.sh >/tmp/crdb-start-followup.log 2>&1; echo rc=$?; pgrep -a cockroach | head -1' \
      | tee -a "$MASTER_LOG"
  done
  local i ok
  for i in $(seq 1 40); do
    ok=0
    timeout 1 bash -c 'echo >/dev/tcp/10.110.105.75/26367' 2>/dev/null && ok=$((ok + 1)) || true
    timeout 1 bash -c 'echo >/dev/tcp/10.110.105.76/26368' 2>/dev/null && ok=$((ok + 1)) || true
    timeout 1 bash -c 'echo >/dev/tcp/10.110.105.67/26369' 2>/dev/null && ok=$((ok + 1)) || true
    log "CRDB ports up: $ok/3 (try $i)"
    [[ "$ok" -eq 3 ]] && break
    sleep 2
  done
  ssh -o BatchMode=yes -p "$DBENCH_SSH_PORT" root@10.110.105.75 \
    'cd /data/fyx/cockroachdb && ./cockroach init --insecure --host=10.110.105.75:26367' \
    | tee -a "$MASTER_LOG" || true
  sleep 4
  ssh -o BatchMode=yes -p "$DBENCH_SSH_PORT" root@10.110.105.75 \
    'cd /data/fyx/cockroachdb && ./cockroach sql --insecure --host=10.110.105.75:26367 -e "
CREATE USER IF NOT EXISTS dbench-harness;
GRANT admin TO dbench-harness;
SHOW USERS;
"' | tee -a "$MASTER_LOG" | tee "$STATE_DIR/crdb-dbench-harness.txt"
  ssh -o BatchMode=yes -p "$DBENCH_SSH_PORT" root@10.110.105.75 \
    'cd /data/fyx/cockroachdb && ./cockroach sql --insecure --host=10.110.105.75:26367 --user=dbench-harness -e "SELECT 1 AS dbench-harness_ok;"' \
    | tee -a "$MASTER_LOG"
  log "CRDB wipe+init done"
}

step2_a4_crdb() {
  log "==== STEP2 A4 CockroachDB wh100 resume ===="
  export DBENCH_CGROUP_PROFILE=large-16c64g
  export DBENCH_RESUME_SKIP_FAILED=0
  crdb_wipe_reinit
  run_bench_preflight large-16c64g cockroachdb
  local extra=()
  suite_extra_args extra
  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "DRY: run-a4 --resume $A4_RESUME_BATCH ${extra[*]}"
    return 0
  fi
  set +e
  bash "$ROOT/scripts/lab/run-a4.sh" \
    --resume "$A4_RESUME_BATCH" \
    "${extra[@]}" \
    2>&1 | tee -a "$MASTER_LOG" | tee "$STATE_DIR/a4-resume.log"
  local rc=${PIPESTATUS[0]}
  set -e
  local batch
  batch="$(ls -dt "$ROOT"/generated/batch/a-a4-* 2>/dev/null | head -1 || true)"
  local ok=0 n=0
  if [[ -n "$batch" && -f "$batch/results.tsv" ]]; then
    cp -f "$batch/results.tsv" "$STATE_DIR/a4-results.tsv"
    ok="$(grep -cE '\|OK\|' "$batch/results.tsv" 2>/dev/null || echo 0)"
    n="$(grep -cE '.' "$batch/results.tsv" 2>/dev/null || echo 0)"
  fi
  {
    echo "a4_batch=$batch"
    echo "ok_rows=$ok"
    echo "total_rows=$n"
    echo "rc=$rc"
    echo "generated_at=$(stamp)"
    if [[ "$ok" -ge 7 ]]; then
      echo "gate=A4_COMPLETE_OK"
      echo "allow_a5=1"
    else
      echo "gate=A4_INCOMPLETE"
      echo "allow_a5=0"
      echo "reason=ok_rows=$ok need 7 — do not shelf as full seven-DB compare"
    fi
  } | tee "$STATE_DIR/a4-gate.txt" | tee "$LOG_DIR/a4-completion-gate.latest"
  log "STEP2 A4 gate: $(tr '\n' ' ' <"$STATE_DIR/a4-gate.txt")"
  return 0
}

gen_phase2_yaml() {
  local src="$1" dst="$2" name="$3"
  python3 - "$src" "$dst" "$name" <<'PY'
import sys, re
src, dst, name = sys.argv[1:4]
text = open(src, encoding="utf-8").read()
# Rename experiment
text = re.sub(r"(?m)^(\s*name:\s*).*$", rf"\1{name}", text, count=1)
# Short window: ~15–20 min load, one inject cycle
text = re.sub(r"(?m)^(\s*loadDurationSec:\s*)\d+", r"\g<1>900", text)
text = re.sub(r"(?m)^(\s*cycleIntervalSec:\s*)\d+", r"\g<1>300", text)
text = re.sub(r"(?m)^(\s*cycleCount:\s*)\d+", r"\g<1>1", text)
# Ensure fault_type comment present
if "fault_type:" not in text.split("\n", 3)[0] + text[:400]:
    text = "# fault_type: node-process · Phase2 durability short-window\n" + text
open(dst, "w", encoding="utf-8").write(text)
print(dst)
PY
}

run_one_phase2() {
  local db="$1" src="$2"
  local name="tsbs-${db}-ha-durability-short"
  local dir="$ROOT/generated/compare/phase2-durability-short"
  mkdir -p "$dir"
  local yaml="$dir/${name}.yaml"
  gen_phase2_yaml "$src" "$yaml" "$name"
  # Copy props next to yaml if referenced relatively — suite uses abs under compare roots;
  # runExperiment from RUN_DIR with -f abs path. Props live beside a8 yaml.
  local props_src props_base
  props_base="$(dirname "$src")"
  shopt -s nullglob
  for props_src in "$props_base"/props.*; do
    cp -n "$props_src" "$dir/" 2>/dev/null || true
  done
  shopt -u nullglob
  log "==== Phase2 $db · fault_type=node-process · short 1-cycle ===="
  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "DRY: runExperiment $yaml"
    return 0
  fi
  local out_log="$STATE_DIR/phase2-${db}.log"
  set +e
  (
    cd "$ROOT/target/run"
    # shellcheck disable=SC2086
    bash ./runExperiment.sh -f "$yaml"
  ) 2>&1 | tee -a "$MASTER_LOG" | tee "$out_log"
  local rc=${PIPESTATUS[0]}
  set -e
  # Find newest report for this experiment name
  local rep
  rep="$(ls -dt "$ROOT"/generated/reports/${name}-* 2>/dev/null | head -1 || true)"
  mkdir -p "${rep:-$STATE_DIR}/failure-analysis" 2>/dev/null || mkdir -p "$STATE_DIR/failure-analysis"
  local note="${rep}/failure-analysis/DURABILITY-NOTE.md"
  if [[ -z "$rep" || ! -d "$rep" ]]; then
    note="$STATE_DIR/failure-analysis/DURABILITY-NOTE-${db}.md"
    mkdir -p "$(dirname "$note")"
  fi
  {
    echo "# DURABILITY-NOTE · ${db} · Phase2 short"
    echo
    echo "- generated_at: $(stamp)"
    echo "- fault_type: **node-process** (1 inject cycle)"
    echo "- yaml: \`$yaml\`"
    echo "- experiment_rc: $rc"
    echo "- report: \`${rep:-none}\`"
    echo
    echo "## Intent"
    echo "Compare JDBC ACK growth vs durable COUNT(*) visibility across fault window (consistency / quorum)."
    echo
    echo "## Log excerpts"
    echo '```'
    grep -E 'failover RTO|fault-window RPO|accounting|COMPLETED|FAILED|missing|absΔ|Steady|inject|recover' "$out_log" 2>/dev/null | grep -v INSERT | tail -60 || echo "(no key lines)"
    echo '```'
  } >"$note"
  log "wrote $note"
  echo "${db}|rc=${rc}|report=${rep:-none}|note=$note" >>"$STATE_DIR/phase2-results.tsv"
  return 0
}

step3_phase2() {
  log "==== STEP3 Phase2 durability short (IoTDB + TDengine) ===="
  export DBENCH_CGROUP_PROFILE=medium-8c32g
  : >"$STATE_DIR/phase2-results.tsv"
  run_one_phase2 iotdb "$ROOT/generated/compare/a8-ha-1h/tsbs-iotdb-ha-1h.yaml"
  run_one_phase2 tdengine "$ROOT/generated/compare/a8-ha-1h/tsbs-tdengine-ha-1h.yaml"
  log "STEP3 done"
}

step4_a6() {
  if [[ "$SKIP_A6" -eq 1 ]]; then
    log "==== STEP4 A6 SKIPPED (--skip-a6) ===="
    return 0
  fi
  log "==== STEP4 A6 sysbench 64×8h · 7 DBs ===="
  export DBENCH_CGROUP_PROFILE=medium-8c32g
  run_bench_preflight medium-8c32g postgresql mysql tidb kaiwudb oceanbase cockroachdb yugabyte
  local extra=()
  suite_extra_args extra
  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "DRY: run-a6 ${extra[*]}"
    return 0
  fi
  set +e
  bash "$ROOT/scripts/lab/run-a6.sh" \
    "${extra[@]}" \
    2>&1 | tee -a "$MASTER_LOG" | tee "$STATE_DIR/a6.log"
  local rc=${PIPESTATUS[0]}
  set -e
  log "STEP4 A6 done rc=$rc"
  return 0
}

# --- dispatch ---
case "$FROM" in
  1)
    step1_a2_yb
    step2_a4_crdb
    step3_phase2
    step4_a6
    ;;
  2)
    step2_a4_crdb
    step3_phase2
    step4_a6
    ;;
  3)
    step3_phase2
    step4_a6
    ;;
  4)
    step4_a6
    ;;
  *)
    echo "ERROR: --from must be 1|2|3|4" >&2
    exit 2
    ;;
esac

log "followup-1-4 ALL DONE"
echo "done" >"$LOG_DIR/followup-1-4.done"
exit 0
