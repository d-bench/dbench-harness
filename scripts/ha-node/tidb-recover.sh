#!/usr/bin/env bash
# Start co-located tidb + tikv units; wait until SQL and TiKV ports listen.
# Must return promptly (systemctl without --no-block can hang SSH forever).
#
# Required node.env: DBENCH_SQL_PORT DBENCH_TIKV_PORT
# Optional: DBENCH_RECOVER_WAIT_SEC (default 120)
#
set -euo pipefail
# shellcheck source=_common.sh
. "$(cd "$(dirname "$0")" && pwd)/_common.sh"
dbench_load_node_env "$(cd "$(dirname "$0")" && pwd)" "$(basename "$0")"
dbench_require DBENCH_SQL_PORT DBENCH_TIKV_PORT

if [[ "${DBENCH_DB:-}" != "" && "${DBENCH_DB}" != "tidb" ]]; then
  echo "recover_failed: node.env DBENCH_DB=${DBENCH_DB} (need tidb); reinstall tidb bundle" >&2
  exit 1
fi

TIDB_UNIT="${DBENCH_TIDB_UNIT:-tidb-${DBENCH_SQL_PORT}}"
TIKV_UNIT="${DBENCH_TIKV_UNIT:-tikv-${DBENCH_TIKV_PORT}}"
WAIT_SEC="${DBENCH_RECOVER_WAIT_SEC:-120}"

already_up() {
  dbench_port_listening "$DBENCH_TIKV_PORT" \
    && dbench_port_listening "$DBENCH_SQL_PORT" \
    && pgrep -x tikv-server >/dev/null 2>&1 \
    && pgrep -x tidb-server >/dev/null 2>&1
}

if already_up; then
  dbench_cgroup_reattach tidb
  echo "recover_ok: tidb+tikv already up on :${DBENCH_SQL_PORT}/:${DBENCH_TIKV_PORT}"
  exit 0
fi

# --no-block: do not wait for Type=notify (avoids SSH hang).
systemctl start --no-block "$TIKV_UNIT" 2>/dev/null || systemctl start --no-block "$TIKV_UNIT" || true
systemctl start --no-block "$TIDB_UNIT" 2>/dev/null || systemctl start --no-block "$TIDB_UNIT" || true

for _ in $(seq 1 "$WAIT_SEC"); do
  if already_up; then
    dbench_cgroup_reattach tidb
    echo "recover_ok: units=${TIDB_UNIT},${TIKV_UNIT}"
    exit 0
  fi
  sleep 1
done

echo "recover_failed units=${TIDB_UNIT},${TIKV_UNIT} after ${WAIT_SEC}s" >&2
systemctl status "$TIDB_UNIT" "$TIKV_UNIT" --no-pager >&2 || true
pgrep -a tidb-server >&2 || true
pgrep -a tikv-server >&2 || true
exit 1
