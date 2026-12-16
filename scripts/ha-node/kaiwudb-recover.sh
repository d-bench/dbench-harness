#!/usr/bin/env bash
# Restart kwbase using flags from node.env (no lab paths in experiment YAML).
# Must return promptly and fully detach from SSH (no leftover start helper).
#
# Required node.env:
#   DBENCH_HOST DBENCH_SQL_PORT DBENCH_HTTP_PORT DBENCH_BRPC_PORT
#   DBENCH_KWBASE_HOME DBENCH_STORE DBENCH_LOCALITY DBENCH_JOIN
# Optional: DBENCH_RECOVER_WAIT_SEC (default 90)
# Optional: DBENCH_KW_START — override lab-start script path
#
set -euo pipefail
# shellcheck source=_common.sh
. "$(cd "$(dirname "$0")" && pwd)/_common.sh"
dbench_load_node_env "$(cd "$(dirname "$0")" && pwd)" "$(basename "$0")"
dbench_require DBENCH_HOST DBENCH_SQL_PORT DBENCH_HTTP_PORT DBENCH_BRPC_PORT \
  DBENCH_KWBASE_HOME DBENCH_STORE DBENCH_LOCALITY DBENCH_JOIN

WAIT_SEC="${DBENCH_RECOVER_WAIT_SEC:-90}"

cd "$DBENCH_KWBASE_HOME"
if [[ ! -x ./kwbase ]]; then
  echo "recover_failed: missing executable ${DBENCH_KWBASE_HOME}/kwbase" >&2
  exit 1
fi

already_up() {
  (pidof kwbase >/dev/null 2>&1 || pgrep -x kwbase >/dev/null 2>&1) \
    && dbench_port_listening "$DBENCH_SQL_PORT"
}

if already_up; then
  dbench_cgroup_reattach kaiwudb
  echo "recover_ok: kwbase already running on ${DBENCH_HOST}:${DBENCH_SQL_PORT}"
  exit 0
fi

LOG="${DBENCH_KWBASE_HOME}/kwbase-recover-${DBENCH_SQL_PORT}.log"
START=""
START="$(dbench_lab_start_script kaiwudb)" || true

if [[ -n "$START" ]]; then
  export DBENCH_NODE_ENV="${DBENCH_NODE_ENV:-$(dbench_resolve_node_env "$(cd "$(dirname "$0")" && pwd)" "$(basename "$0")")}"
  setsid bash "$START" >>"$LOG" 2>&1 </dev/null &
else
  CG="$(dbench_cgroup_dir)" || true
  if [[ -n "${CG:-}" && -x "$CG/db-start.sh" ]]; then
    setsid "$CG/db-start.sh" kaiwudb -- ./kwbase start --insecure \
      --listen-addr="${DBENCH_HOST}:${DBENCH_SQL_PORT}" \
      --http-addr="${DBENCH_HOST}:${DBENCH_HTTP_PORT}" \
      --store="${DBENCH_STORE}" \
      --join="${DBENCH_JOIN}" \
      --locality="${DBENCH_LOCALITY}" \
      --brpc-addr="${DBENCH_HOST}:${DBENCH_BRPC_PORT}" \
      --background \
      >>"$LOG" 2>&1 </dev/null &
  else
    setsid ./kwbase start --insecure \
      --listen-addr="${DBENCH_HOST}:${DBENCH_SQL_PORT}" \
      --http-addr="${DBENCH_HOST}:${DBENCH_HTTP_PORT}" \
      --store="${DBENCH_STORE}" \
      --join="${DBENCH_JOIN}" \
      --locality="${DBENCH_LOCALITY}" \
      --brpc-addr="${DBENCH_HOST}:${DBENCH_BRPC_PORT}" \
      --background \
      >>"$LOG" 2>&1 </dev/null &
  fi
fi

for _ in $(seq 1 "$WAIT_SEC"); do
  if already_up; then
    dbench_cgroup_reattach kaiwudb
    echo "recover_ok: kwbase up on ${DBENCH_HOST}:${DBENCH_SQL_PORT}"
    exit 0
  fi
  sleep 1
done

echo "recover_failed: kwbase not up within ${WAIT_SEC}s; see ${LOG}" >&2
tail -n 80 "$LOG" >&2 || true
pgrep -a kwbase >&2 || true
exit 1
