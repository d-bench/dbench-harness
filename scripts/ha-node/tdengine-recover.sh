#!/usr/bin/env bash
# Restart taosd (+ taosadapter) after ChaosBlade / pkill.
# Must return promptly (systemctl --no-block when possible).
#
# Optional node.env.tdengine:
#   DBENCH_RECOVER_WAIT_SEC (default 120)
#   DBENCH_NATIVE_PORT (default 6030)
#   DBENCH_START_ADAPTER (default 1)
#
set -euo pipefail
# shellcheck source=_common.sh
. "$(cd "$(dirname "$0")" && pwd)/_common.sh"
dbench_load_node_env "$(cd "$(dirname "$0")" && pwd)" "$(basename "$0")"

WAIT_SEC="${DBENCH_RECOVER_WAIT_SEC:-120}"
NATIVE_PORT="${DBENCH_NATIVE_PORT:-6030}"
START_ADAPTER="${DBENCH_START_ADAPTER:-1}"

already_up() {
  pgrep -x taosd >/dev/null 2>&1 && dbench_port_listening "$NATIVE_PORT"
}

start_adapter_if_needed() {
  if [[ "$START_ADAPTER" != "1" ]]; then
    return 0
  fi
  if pgrep -x taosadapter >/dev/null 2>&1 && dbench_port_listening 6042; then
    return 0
  fi
  systemctl start --no-block taosadapter 2>/dev/null || systemctl start taosadapter || true
}

if already_up; then
  start_adapter_if_needed
  dbench_cgroup_reattach tdengine 2>/dev/null || true
  echo "recover_ok: taosd already up on :${NATIVE_PORT}"
  exit 0
fi

systemctl start --no-block taosd 2>/dev/null || systemctl start taosd || true
start_adapter_if_needed

for _ in $(seq 1 "$WAIT_SEC"); do
  if already_up; then
    start_adapter_if_needed
    dbench_cgroup_reattach tdengine 2>/dev/null || true
    echo "recover_ok: taosd up on :${NATIVE_PORT}"
    exit 0
  fi
  sleep 1
done

echo "recover_failed: taosd not up within ${WAIT_SEC}s" >&2
systemctl status taosd --no-pager >&2 || true
pgrep -a taosd >&2 || true
exit 1
