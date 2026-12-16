#!/usr/bin/env bash
# Restart YugabyteDB via yugabyted after ChaosBlade kill of yb-tserver.
# Must return promptly (do not hang SSH like a foreground yugabyted supervisor).
#
# Required node.env: DBENCH_ADVERTISE, DBENCH_BASE_DIR
# Optional: DBENCH_JOIN, DBENCH_YB_HOME, DBENCH_SQL_PORT (default 5433), DBENCH_RECOVER_WAIT_SEC
#
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_common.sh
. "$ROOT/_common.sh"
dbench_load_node_env "$ROOT" "$(basename "$0")"

: "${DBENCH_ADVERTISE:?DBENCH_ADVERTISE required}"
: "${DBENCH_BASE_DIR:?DBENCH_BASE_DIR required}"
YB_HOME="${DBENCH_YB_HOME:-/data/fyx/yugabyte/yugabyte-2026.1.0.0}"
SQL_PORT="${DBENCH_SQL_PORT:-5433}"
WAIT_SEC="${DBENCH_RECOVER_WAIT_SEC:-120}"
# Data dirs are owned by this user; starting as root breaks YSQL (pg_data owner check).
YB_USER="${DBENCH_YB_USER:-fengyouxu}"
START_LOG="${DBENCH_YB_START_LOG:-${DBENCH_BASE_DIR}/hab-yugabyte-start.log}"

already_up() {
  pgrep -f 'yb-tserver' >/dev/null 2>&1 || return 1
  # Ignore unrelated local postgres on 127.0.0.1:5433
  ss -lnt 2>/dev/null | grep -E ":${SQL_PORT}( |$)" | grep -qvE '127\.0\.0\.1|\[::1\]' || return 1
  # Port listen alone is not enough: after partial kill / lost /dev/shm/yb_shm-*,
  # postmaster still accepts then aborts backends (YSQL Status: Not Ready).
  if ! ls /dev/shm/yb_shm-* >/dev/null 2>&1; then
    return 1
  fi
  if command -v psql >/dev/null 2>&1; then
    if ! PGPASSWORD="${DBENCH_YB_PASSWORD:-yugabyte}" PGCONNECT_TIMEOUT=3 \
      psql -h "${DBENCH_ADVERTISE}" -p "${SQL_PORT}" -U yugabyte -d yugabyte \
      -v ON_ERROR_STOP=1 -c 'SELECT 1' >/dev/null 2>&1; then
      return 1
    fi
  fi
  return 0
}

force_restart_needed() {
  # Called when processes look alive but YSQL is broken.
  if already_up; then
    return 1
  fi
  pgrep -f 'yb-tserver' >/dev/null 2>&1 && return 0
  pgrep -f 'yugabyted' >/dev/null 2>&1 && return 0
  # Orphan YSQL postmaster (no yb-tserver) still holds :5433 after partial kill.
  pgrep -f "${DBENCH_BASE_DIR}/data/pg_data" >/dev/null 2>&1 && return 0
  ss -lnt 2>/dev/null | grep -E ":${SQL_PORT}( |$)" | grep -qvE '127\.0\.0\.1|\[::1\]' && return 0
  return 1
}

sql_port_busy() {
  # True if non-loopback listener holds YSQL port (advertise or wildcard).
  ss -lnt 2>/dev/null | grep -E ":${SQL_PORT}( |$)" | grep -qvE '127\.0\.0\.1|\[::1\]'
}

free_local_yb_ports() {
  # Free this node's ports only (do not touch other cluster members).
  # Prefer advertise-bound kill only — bare :5433/tcp can hit unrelated 127.0.0.1 postgres.
  fuser -k "${DBENCH_ADVERTISE}:${SQL_PORT}/tcp" 2>/dev/null || true
  fuser -k "${DBENCH_ADVERTISE}:7100/tcp" 2>/dev/null || true

  fuser -k "${DBENCH_ADVERTISE}:9100/tcp" 2>/dev/null || true
  fuser -k "${DBENCH_ADVERTISE}:7000/tcp" 2>/dev/null || true
  fuser -k "${DBENCH_ADVERTISE}:9000/tcp" 2>/dev/null || true
  pkill -f "pgsql_proxy_bind_address=${DBENCH_ADVERTISE}:${SQL_PORT}" 2>/dev/null || true
  # Orphan postgres under this base_dir survives yugabyted stop + fuser misses.
  pkill -9 -f "${DBENCH_BASE_DIR}/data/pg_data" 2>/dev/null || true
  # Wait until SQL port is free (avoid "5433 already in use" false start).
  local _
  for _ in $(seq 1 20); do
    if sql_port_busy; then
      sleep 1
    else
      return 0
    fi
  done
  echo "warn: :${SQL_PORT} still busy after free_local_yb_ports" >&2
  ss -lntp 2>/dev/null | grep -E ":${SQL_PORT}\\b" >&2 || true
}

if already_up; then
  dbench_cgroup_reattach yugabyte
  echo "yugabyte already running (ysql :${SQL_PORT} accepting)"
  exit 0
fi

if force_restart_needed; then
  echo "yugabyte listeners/processes present but YSQL not healthy — stopping for clean restart"
  cd "$YB_HOME"
  runuser -u "$YB_USER" -- python3 ./bin/yugabyted stop --base_dir="$DBENCH_BASE_DIR" \
    >/dev/null 2>&1 || true
  free_local_yb_ports
fi

# Prior root starts leave root-owned shm + tablet-meta; fengyouxu then fails with Permission denied.
rm -f /dev/shm/yb_shm-* 2>/dev/null || true
if [[ -d "$DBENCH_BASE_DIR" ]]; then
  chown -R "${YB_USER}:" "$DBENCH_BASE_DIR" 2>/dev/null || true
fi

cd "$YB_HOME"
args=(start --advertise_address="$DBENCH_ADVERTISE" --base_dir="$DBENCH_BASE_DIR")
if [[ -n "${DBENCH_JOIN:-}" ]]; then
  args+=(--join="$DBENCH_JOIN")
else
  args+=(--master_flags=replication_factor=3 --tserver_flags=ysql_num_shards_per_tserver=1)
fi

touch "$START_LOG" 2>/dev/null || START_LOG="${DBENCH_BASE_DIR}/hab-yugabyte-start.log"
# Ensure data-dir owner can append (root-created /tmp logs often deny runuser).
chown "$YB_USER:" "$START_LOG" 2>/dev/null || true
chmod 666 "$START_LOG" 2>/dev/null || true
# Prefer log under base_dir if /tmp still not writable by YB_USER.
if ! runuser -u "$YB_USER" -- test -w "$START_LOG" 2>/dev/null; then
  START_LOG="${DBENCH_BASE_DIR}/hab-yugabyte-start.log"
  touch "$START_LOG" 2>/dev/null || true
  chown "$YB_USER:" "$START_LOG" 2>/dev/null || true
fi

YB_START=""
YB_START="$(dbench_lab_start_script yugabyte)" || true
if [[ -n "$YB_START" ]]; then
  export DBENCH_NODE_ENV="${DBENCH_NODE_ENV:-$(dbench_resolve_node_env "$ROOT" "$(basename "$0")")}"
  setsid bash "$YB_START" >>"$START_LOG" 2>&1 </dev/null &
else
  CG="$(dbench_cgroup_dir)" || true
  if [[ -n "${CG:-}" && -x "$CG/db-start.sh" ]]; then
    setsid "$CG/db-start.sh" yugabyte -- \
      runuser -u "$YB_USER" -- nohup python3 ./bin/yugabyted "${args[@]}" \
      >>"$START_LOG" 2>&1 </dev/null &
  else
    # yugabyted stays attached as supervisor — new session so SSH does not wait.
    setsid runuser -u "$YB_USER" -- nohup python3 ./bin/yugabyted "${args[@]}" \
      >>"$START_LOG" 2>&1 </dev/null &
  fi
fi

deadline=$((SECONDS + WAIT_SEC))
while (( SECONDS < deadline )); do
  if already_up; then
    dbench_cgroup_reattach yugabyte
    echo "yugabyte recover ok"
    exit 0
  fi
  sleep 2
done

echo "yugabyte recover timeout ${WAIT_SEC}s; log:" >&2
tail -80 "$START_LOG" >&2 || true
pgrep -af 'yb-tserver|yugabyted' >&2 || true
exit 1
