#!/usr/bin/env bash
# CockroachDB node start (cgroup entry).
#
# Inner start logic: set DBENCH_CRDB_INNER or place start-inner.sh beside this script.
# Required env (or node.env.cockroachdb):
#   DBENCH_CRDB_HOME, DBENCH_LISTEN_ADDR, DBENCH_HTTP_ADDR, DBENCH_STORE, DBENCH_JOIN, DBENCH_LOCALITY
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_common.sh
. "$ROOT/_common.sh"

ENV_FILE="${DBENCH_NODE_ENV:-}"
if [[ -z "$ENV_FILE" ]]; then
  for cand in /data/fyx/dbench-harness/node.env.cockroachdb; do
    [[ -f "$cand" ]] && ENV_FILE="$cand" && break
  done
fi
if [[ -n "$ENV_FILE" && -f "$ENV_FILE" ]]; then
  set -a
  # shellcheck disable=SC1090
  . "$ENV_FILE"
  set +a
fi

HOME_DIR="${DBENCH_CRDB_HOME:-/data/fyx/cockroachdb}"
INNER="${DBENCH_CRDB_INNER:-$HOME_DIR/start-inner.sh}"

if [[ -f "$INNER" ]]; then
  lab_start_db_start cockroachdb -- bash "$INNER"
  lab_start_db_reattach cockroachdb
  exit 0
fi

: "${DBENCH_LISTEN_ADDR:?set DBENCH_LISTEN_ADDR or provide start-inner.sh}"
: "${DBENCH_STORE:?DBENCH_STORE required}"
: "${DBENCH_JOIN:?DBENCH_JOIN required}"
: "${DBENCH_LOCALITY:?DBENCH_LOCALITY required}"

HTTP_ADDR="${DBENCH_HTTP_ADDR:-${DBENCH_LISTEN_ADDR%:*}:8080}"
cd "$HOME_DIR"
[[ -x ./cockroach ]] || { echo "missing $HOME_DIR/cockroach" >&2; exit 1; }

lab_start_db_start cockroachdb -- \
  ./cockroach start --insecure \
  --listen-addr="$DBENCH_LISTEN_ADDR" \
  --http-addr="$HTTP_ADDR" \
  --store="$DBENCH_STORE" \
  --join="$DBENCH_JOIN" \
  --locality="$DBENCH_LOCALITY" \
  --background

lab_start_db_reattach cockroachdb
