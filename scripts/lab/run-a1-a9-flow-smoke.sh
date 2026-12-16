#!/usr/bin/env bash
# A1–A9 flow smoke (not formal numbers).
# 1) Static: suite dry-run + YAML exists + databaseId/dataPaths for upload gate
# 2) Optional --load: a-mock ~1m TPC-C A1 (PG+MySQL) to prove runExperiment pipeline
# A9 is expected missing until suite is registered.
#
# Usage:
#   ./scripts/lab/run-a1-a9-flow-smoke.sh
#   ./scripts/lab/run-a1-a9-flow-smoke.sh --load
#   ./scripts/lab/run-a1-a9-flow-smoke.sh --dry-run
#
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

export DBENCH_SSH_PORT="${DBENCH_SSH_PORT:-2233}"
export CONTINUE_ON_ERROR=1

STAMP="$(date +%Y%m%d-%H%M%S)"
OUT="$ROOT/generated/batch/a1-a9-flow-smoke-$STAMP"
export OUT
mkdir -p "$OUT"
LOG="$OUT/flow-smoke.log"
DO_LOAD=0
DRY=0
FAILS=0
WARNS=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --load) DO_LOAD=1; shift ;;
    --dry-run) DRY=1; shift ;;
    -h|--help)
      sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *) echo "Unknown: $1" >&2; exit 2 ;;
  esac
done

stamp() { date '+%Y-%m-%d %H:%M:%S %z'; }
log() { printf '[%s] %s\n' "$(stamp)" "$*" | tee -a "$LOG"; }
fail() { FAILS=$((FAILS + 1)); log "FAIL $*" ; }
warn() { WARNS=$((WARNS + 1)); log "WARN $*" ; }
ok() { log "OK   $*" ; }

log "A1–A9 flow smoke start out=$OUT load=$DO_LOAD"

# --- 1. suite registration ---
for s in a1 a2 a3 a4 a5 a6 a7 a8; do
  if [[ "$DRY" -eq 1 ]]; then
    ok "skip dry-run suite $s (--dry-run of this wrapper)"
    continue
  fi
  if bash "$ROOT/scripts/lab/run-a-suite.sh" --suite "$s" --dry-run --no-ui >/tmp/a-suite-dry-$s.txt 2>&1; then
    jobs=$(grep -cE 'would run|DRY|BEGIN ' /tmp/a-suite-dry-$s.txt 2>/dev/null || echo 0)
    ok "run-a-suite --suite $s --dry-run (see /tmp/a-suite-dry-$s.txt)"
  else
    fail "run-a-suite --suite $s --dry-run rc=$?"
  fi
done
if bash "$ROOT/scripts/lab/run-a-suite.sh" --suite a9 --dry-run --no-ui >/tmp/a-suite-dry-a9.txt 2>&1; then
  warn "a9 unexpectedly registered — confirm JOBS before formal"
else
  ok "a9 not registered (expected until suite lands)"
fi
test -f "$ROOT/scripts/lab/run-a9.sh" && warn "run-a9.sh exists but suite may still be incomplete" \
  || ok "run-a9.sh absent (expected)"

# --- 2. YAML inventory + databaseId ---
check_yaml() {
  local rel="$1" name="$2" suite="$3"
  local p="$ROOT/generated/compare/$rel/${name}.yaml"
  if [[ ! -f "$p" ]]; then
    fail "$suite missing YAML $p"
    return
  fi
  if grep -qE '^[[:space:]]*databaseId:[[:space:]]*[[:alnum:]_-]+' "$p" \
    || grep -qE '^[[:space:]]*dataPaths:' "$p"; then
    ok "$suite $name has databaseId or dataPaths"
  else
    fail "$suite $name missing databaseId/dataPaths (upload gate will FAIL)"
  fi
}

# Parse JOBS from run-a-suite by sourcing load_jobs via dry-run file list
python3 - "$ROOT" <<'PY' | tee -a "$LOG" | tee "$OUT/yaml-gate.tsv"
import os, re, sys
root = sys.argv[1]
text = open(os.path.join(root, "scripts/lab/run-a-suite.sh"), encoding="utf-8").read()
# extract JOBS arrays per suite
suites = {}
for m in re.finditer(r'\n    (a[0-9]+(?:s34)?):\n      JOBS=\(\n(.*?)\n      \)', text, re.S):
    name, body = m.group(1), m.group(2)
    jobs = re.findall(r'"([^"|]+)\|([^"|]+)\|([^"|]+)"', body)
    suites[name] = jobs
print("# suite\tlabel\tyaml\tdatabaseId_or_dataPaths")
fails = 0
for suite, jobs in suites.items():
    for label, rel, yname in jobs:
        p = os.path.join(root, "generated/compare", rel, yname + ".yaml")
        if not os.path.isfile(p):
            print(f"{suite}\t{label}\t{yname}\tMISSING_YAML")
            fails += 1
            continue
        t = open(p, encoding="utf-8").read()
        has = bool(re.search(r'(?m)^\s*databaseId:\s*\S+', t) or re.search(r'(?m)^\s*dataPaths:\s*', t))
        print(f"{suite}\t{label}\t{yname}\t{'YES' if has else 'NO'}")
        if not has:
            fails += 1
print(f"# yaml_gate_fails={fails}")
PY

YAML_FAILS=$(grep -c $'\tNO$' "$OUT/yaml-gate.tsv" || true)
YAML_MISS=$(grep -c $'\tMISSING_YAML$' "$OUT/yaml-gate.tsv" || true)
FAILS=$((FAILS + YAML_FAILS + YAML_MISS))
log "YAML gate: missing_id=$YAML_FAILS missing_file=$YAML_MISS"

# --- 3. A8 IoTDB inject ---
if [[ -f "$ROOT/scripts/ha-node/iotdb-inject.sh" && -f "$ROOT/scripts/ha-node/iotdb-recover.sh" ]]; then
  ok "iotdb-inject.sh + iotdb-recover.sh in repo"
else
  fail "IoTDB inject/recover missing in repo"
fi
if grep -q 'iotdb-inject' "$ROOT/generated/compare/a8-ha-1h/tsbs-iotdb-ha-1h.yaml" 2>/dev/null; then
  ok "A8 IoTDB YAML references inject"
else
  warn "A8 IoTDB YAML inject wiring not found"
fi
if grep -q 'KaiwuDB-tsbs' "$ROOT/scripts/lab/run-a-suite.sh" && grep -q 'KaiwuDB-sb' "$ROOT/scripts/lab/run-a-suite.sh"; then
  warn "A8 still lists KaiwuDB TSBS and sysbench (plan: pick one primary)"
fi

# --- 4. mock YAML have databaseId (A1–A5 smoke path) ---
if grep -q 'databaseId:' "$ROOT/generated/compare/a-mock/tpcc-postgresql-wh1-mock-1m.yaml"; then
  ok "a-mock TPC-C YAMLs include databaseId (sample PG)"
else
  fail "a-mock PG yaml missing databaseId"
fi

# --- 5. optional 1m load (A1 only) ---
if [[ "$DO_LOAD" -eq 1 && "$DRY" -eq 0 ]]; then
  log "==== mock load A1 (PG+MySQL ~1m each) ===="
  set +e
  bash "$ROOT/scripts/lab/run-a-suite-mock.sh" --suite a1 --mode load --no-ui 2>&1 | tee -a "$LOG" | tee "$OUT/mock-a1-load.log"
  rc=${PIPESTATUS[0]}
  set -e
  if [[ "$rc" -eq 0 ]]; then
    ok "mock A1 load rc=0"
  else
    fail "mock A1 load rc=$rc"
  fi
fi

{
  echo "fails=$FAILS"
  echo "warns=$WARNS"
  echo "a9_registered=0"
  echo "formal_yaml_need_databaseId=$YAML_FAILS"
} | tee "$OUT/SUMMARY.txt"

log "flow smoke done fails=$FAILS warns=$WARNS summary=$OUT/SUMMARY.txt"
if [[ "$FAILS" -gt 0 ]]; then
  exit 1
fi
exit 0
