#!/usr/bin/env bash
# KaiwuDB node start (cgroup entry). Uses node.env.kaiwudb when present.
#
# Deploy: /data/fyx/kaiwudb/start.sh
# Or: bash /data/fyx/dbench-harness/lab-start/kaiwudb-start.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_common.sh
. "$ROOT/_common.sh"

ENV_FILE="${DBENCH_NODE_ENV:-}"
if [[ -z "$ENV_FILE" ]]; then
  for cand in /data/fyx/dbench-harness/node.env.kaiwudb "$ROOT/../ha-node/node.env.kaiwudb"; do
    if [[ -f "$cand" ]]; then
      ENV_FILE="$cand"
      break
    fi
  done
fi

if [[ -n "$ENV_FILE" && -f "$ENV_FILE" ]]; then
  set -a
  # shellcheck disable=SC1090
  . "$ENV_FILE"
  set +a
fi

: "${DBENCH_HOST:?DBENCH_HOST required (from node.env.kaiwudb)}"
: "${DBENCH_SQL_PORT:?DBENCH_SQL_PORT required}"
: "${DBENCH_HTTP_PORT:?DBENCH_HTTP_PORT required}"
: "${DBENCH_BRPC_PORT:?DBENCH_BRPC_PORT required}"
: "${DBENCH_KWBASE_HOME:?DBENCH_KWBASE_HOME required}"
: "${DBENCH_STORE:?DBENCH_STORE required}"
: "${DBENCH_LOCALITY:?DBENCH_LOCALITY required}"
: "${DBENCH_JOIN:?DBENCH_JOIN required}"

cd "$DBENCH_KWBASE_HOME"
[[ -x ./kwbase ]] || { echo "missing $DBENCH_KWBASE_HOME/kwbase" >&2; exit 1; }

LOG="${DBENCH_KWBASE_START_LOG:-${DBENCH_KWBASE_HOME}/kwbase-start-${DBENCH_SQL_PORT}.log}"

lab_start_db_start kaiwudb -- \
  setsid ./kwbase start --insecure \
  --listen-addr="${DBENCH_HOST}:${DBENCH_SQL_PORT}" \
  --http-addr="${DBENCH_HOST}:${DBENCH_HTTP_PORT}" \
  --store="${DBENCH_STORE}" \
  --join="${DBENCH_JOIN}" \
  --locality="${DBENCH_LOCALITY}" \
  --brpc-addr="${DBENCH_HOST}:${DBENCH_BRPC_PORT}" \
  --background \
  >>"$LOG" 2>&1 </dev/null

lab_start_db_reattach kaiwudb
