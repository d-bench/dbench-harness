#!/usr/bin/env bash
# Start local observer using flags from node.env (no base64 in experiment YAML).
#
# Required node.env:
#   DBENCH_HOST DBENCH_SQL_PORT DBENCH_RPC_PORT DBENCH_ZONE DBENCH_CLUSTER DBENCH_CLUSTER_ID
#   DBENCH_OB_HOME DBENCH_OB_USER DBENCH_ROOTS DBENCH_OB_OPTS
#
set -euo pipefail
# shellcheck source=_common.sh
. "$(cd "$(dirname "$0")" && pwd)/_common.sh"
dbench_load_node_env "$(cd "$(dirname "$0")" && pwd)" "$(basename "$0")"
dbench_require DBENCH_HOST DBENCH_SQL_PORT DBENCH_RPC_PORT DBENCH_ZONE DBENCH_CLUSTER DBENCH_CLUSTER_ID \
  DBENCH_OB_HOME DBENCH_OB_USER DBENCH_ROOTS DBENCH_OB_OPTS

if pgrep -x observer >/dev/null 2>&1; then
  dbench_cgroup_reattach oceanbase
  exit 0
fi

BIN="${DBENCH_OB_HOME}/observer/bin/observer"
if [[ ! -x "$BIN" ]]; then
  echo "recover_failed missing_observer_bin path=$BIN" >&2
  exit 1
fi

# /tmp is often noexec; keep starter under OB home.
START_SH="${DBENCH_OB_HOME}/dbench-harness-start-observer.sh"
LOG="${DBENCH_OB_HOME}/observer-dbench-harness-recover.log"

cat >"$START_SH" <<EOS
#!/bin/bash
cd ${DBENCH_OB_HOME} || exit 1
export LD_LIBRARY_PATH=${DBENCH_OB_HOME}/observer/lib\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}
nohup ./observer/bin/observer \\
  -r '${DBENCH_ROOTS}' \\
  -p ${DBENCH_SQL_PORT} -P ${DBENCH_RPC_PORT} \\
  -z ${DBENCH_ZONE} -n ${DBENCH_CLUSTER} -c ${DBENCH_CLUSTER_ID} \\
  -d ${DBENCH_OB_HOME}/data \\
  -o '${DBENCH_OB_OPTS}' \\
  >>${LOG} 2>&1 &
EOS
chown "${DBENCH_OB_USER}:${DBENCH_OB_USER}" "$START_SH"
chmod +x "$START_SH"
# Observer must start as DBENCH_OB_USER (fengyouxu). Never as root — OceanBase
# refuses uid mismatch vs the original bootstrap user.
# db-start applies cgroup limits; those files are root-owned, so non-root
# db-start may fail. Fall back to a plain user start, then reattach as root.
CG="$(dbench_cgroup_dir)" || true
set +e
if [[ "$(id -u)" -eq 0 ]]; then
  # Always start observer as DBENCH_OB_USER. db-start only wraps cgroup; never exec
  # START_SH directly as root (uid cookie check fails with uid=0 vs 1001).
  if [[ -n "${CG:-}" && -x "$CG/db-start.sh" ]]; then
    DBENCH_CGROUP_PROFILE="${DBENCH_CGROUP_PROFILE:-}" \
      "$CG/db-start.sh" oceanbase -- \
      runuser -u "$DBENCH_OB_USER" -- "$START_SH" \
      || runuser -u "$DBENCH_OB_USER" -- "$START_SH"
  else
    runuser -u "$DBENCH_OB_USER" -- "$START_SH"
  fi
else
  if [[ -n "${CG:-}" && -x "$CG/db-start.sh" ]]; then
    "$CG/db-start.sh" oceanbase -- "$START_SH" || "$START_SH"
  else
    "$START_SH"
  fi
fi
set -e

for _ in $(seq 1 "${DBENCH_RECOVER_WAIT_SEC:-180}"); do
  ok=1
  pgrep -x observer >/dev/null 2>&1 || ok=0
  dbench_port_listening "$DBENCH_SQL_PORT" || ok=0
  if [[ "$ok" -eq 1 ]]; then
    dbench_cgroup_reattach oceanbase
    exit 0
  fi
  sleep 1
done

echo "recover_failed observer host=${DBENCH_HOST} port=${DBENCH_SQL_PORT} see $LOG" >&2
pgrep -a observer >&2 || true
exit 1
