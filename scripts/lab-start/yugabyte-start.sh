#!/usr/bin/env bash
# YugabyteDB node start (cgroup entry). Must run as data-dir owner (fengyouxu).
#
# Required: HAB_ADVERTISE, HAB_BASE_DIR
# Optional: HAB_JOIN, HAB_YB_HOME, HAB_YB_USER
#   HAB_YB_SEED=1       — bootstrap this node (ignore HAB_JOIN); required after wipe
#   HAB_JOIN_OVERRIDE   — force --join host (peers joining a fresh seed)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_common.sh
. "$ROOT/_common.sh"

ENV_FILE="${HAB_NODE_ENV:-}"
if [[ -z "$ENV_FILE" ]]; then
  for cand in \
    /data/fyx/habenchmark/node.env.yugabyte \
    /data/fyx/habench/node.env.yugabyte \
    /data/fyx/habench/scripts/lab-start/node.env.yugabyte
  do
    [[ -f "$cand" ]] && ENV_FILE="$cand" && break
  done
fi
if [[ -n "$ENV_FILE" && -f "$ENV_FILE" ]]; then
  set -a
  # shellcheck disable=SC1090
  . "$ENV_FILE"
  set +a
fi

: "${HAB_ADVERTISE:?HAB_ADVERTISE required}"
: "${HAB_BASE_DIR:?HAB_BASE_DIR required}"

YB_HOME="${HAB_YB_HOME:-/data/fyx/yugabyte/yugabyte-2026.1.0.0}"
YB_USER="${HAB_YB_USER:-fengyouxu}"
START_LOG="${HAB_YB_START_LOG:-${HAB_BASE_DIR}/hab-yugabyte-start.log}"

# Fresh / wiped base_dir has no master tablet data — must bootstrap without --join.
yb_base_is_fresh() {
  local base="$1"
  [[ -d "$base" ]] || return 0
  if [[ -d "$base/data/yb-data/master" || -d "$base/data/master" ]]; then
    return 1
  fi
  # Failed prior start may leave empty conf/data/logs only.
  return 0
}

if [[ "${HAB_YB_SEED:-0}" == "1" ]]; then
  HAB_JOIN=""
elif [[ -n "${HAB_JOIN_OVERRIDE:-}" ]]; then
  HAB_JOIN="${HAB_JOIN_OVERRIDE}"
elif yb_base_is_fresh "${HAB_BASE_DIR}"; then
  # After wipe, node.env still has HAB_JOIN pointing at a peer that is also empty.
  echo "yugabyte-start: fresh base_dir ${HAB_BASE_DIR}; bootstrapping without --join" >&2
  HAB_JOIN=""
fi

rm -f /dev/shm/yb_shm-* 2>/dev/null || true
if [[ -d "$HAB_BASE_DIR" ]]; then
  chown -R "${YB_USER}:" "$HAB_BASE_DIR" 2>/dev/null || true
fi

args=(start --advertise_address="$HAB_ADVERTISE" --base_dir="$HAB_BASE_DIR")
if [[ -n "${HAB_JOIN:-}" ]]; then
  args+=(--join="$HAB_JOIN")
else
  args+=(--master_flags=replication_factor=3 --tserver_flags=ysql_num_shards_per_tserver=1)
fi

touch "$START_LOG" 2>/dev/null || START_LOG="${HAB_BASE_DIR}/hab-yugabyte-start.log"
chown "$YB_USER:" "$START_LOG" 2>/dev/null || true

cd "$YB_HOME"

lab_start_db_start yugabyte -- \
  setsid runuser -u "$YB_USER" -- nohup python3 ./bin/yugabyted "${args[@]}" \
  >>"$START_LOG" 2>&1 </dev/null

lab_start_db_reattach yugabyte
