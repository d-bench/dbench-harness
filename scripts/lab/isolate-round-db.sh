#!/usr/bin/env bash
# Before one lab round, stop every other database on 75/76/77 and make sure
# the database under test is up.
#
# Co-resident databases are stopped so the cgroup cap is the database under test.
# A numeric profile is stamped on the node and kept by limit-keeper.sh.
#
# Default: also wipe the target database data directories and re-bootstrap so the
# round is not polluted by prior warehouse / sbtest / TSBS data.
# Opt out: --no-reinstall or DBENCH_REINSTALL_DB=0|false|no
#
# Usage:
#   ./scripts/lab/isolate-round-db.sh --db kaiwudb
#   ./scripts/lab/isolate-round-db.sh --db postgresql --dry-run
#   ./scripts/lab/isolate-round-db.sh --db mysql --no-reinstall
#
# Single-node databases (postgresql, mysql, influxdb) are started only on the
# first lab host. Distributed databases are started on every host.
# Other databases are stopped on every host either way.
#
# Env:
#   DBENCH_LAB_HOSTS       space-separated, default 10.110.105.75 76 77
#   DBENCH_SSH_USER        default root
#   DBENCH_SSH_PORT        default 2233
#   DBENCH_CGROUP_PROFILE  forwarded so a start/reattach keeps the suite cap
#   DBENCH_REINSTALL_DB    default 1 — wipe data dirs + reinit before ensure-up
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
NODE_SCRIPT="${ROOT}/scripts/lab/lib/isolate-node.sh"
# shellcheck source=../cgroup/lab-host-exec.sh
. "${ROOT}/scripts/cgroup/lab-host-exec.sh"

DB=""
DRY_RUN=0
case "${DBENCH_REINSTALL_DB:-1}" in
  0|false|FALSE|no|NO) REINSTALL=0 ;;
  *) REINSTALL=1 ;;
esac

usage() {
  sed -n '2,28p' "$0" | sed 's/^# \{0,1\}//'
  exit "${1:-0}"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage 0 ;;
    --db)
      DB="${2:-}"
      shift 2
      ;;
    --dry-run) DRY_RUN=1; shift ;;
    --reinstall) REINSTALL=1; shift ;;
    --no-reinstall) REINSTALL=0; shift ;;
    *)
      echo "Unknown arg: $1" >&2
      usage 2
      ;;
  esac
done

[[ -n "${DB}" ]] || { echo "ERROR: --db required" >&2; usage 2; }
[[ -f "${NODE_SCRIPT}" ]] || { echo "ERROR: missing ${NODE_SCRIPT}" >&2; exit 1; }

if [[ -n "${DBENCH_LAB_HOSTS:-}" ]]; then
  # shellcheck disable=SC2206
  HOSTS=(${DBENCH_LAB_HOSTS})
else
  HOSTS=(10.110.105.75 10.110.105.76 10.110.105.67)
fi

case "${DB}" in
  postgresql|mysql|influxdb) PRIMARY=("${HOSTS[0]}") ;;
  kaiwudb|tidb|oceanbase|tdengine|cockroachdb|yugabyte|iotdb)
    PRIMARY=("${HOSTS[@]}")
    ;;
  *)
    echo "ERROR: unknown database '${DB}'" >&2
    exit 2
    ;;
esac

log() { printf '[isolate] %s\n' "$*"; }

run_node() {
  local host="$1" action="$2" db="$3" role="${4:-}"
  local env_prefix="export DBENCH_CGROUP_PROFILE=$(printf '%q' "${DBENCH_CGROUP_PROFILE:-}");"
  env_prefix+=" export DBENCH_YB_SEED=$(printf '%q' "${DBENCH_YB_SEED:-0}");"
  env_prefix+=" export DBENCH_IOTDB_STAGE=$(printf '%q' "${DBENCH_IOTDB_STAGE:-}");"
  env_prefix+=" export DBENCH_TIDB_STAGE=$(printf '%q' "${DBENCH_TIDB_STAGE:-}");"
  if [[ -n "${DBENCH_JOIN_OVERRIDE:-}" ]]; then
    env_prefix+=" export DBENCH_JOIN_OVERRIDE=$(printf '%q' "${DBENCH_JOIN_OVERRIDE}");"
  fi
  if [[ "${DRY_RUN}" -eq 1 ]]; then
    log "DRY-RUN: ${host} ${action} ${db} ${role} seed=${DBENCH_YB_SEED:-0} join_override=${DBENCH_JOIN_OVERRIDE:-} iotdb_stage=${DBENCH_IOTDB_STAGE:-} tidb_stage=${DBENCH_TIDB_STAGE:-}"
    return 0
  fi
  log "${host} ${action} ${db} ${role} seed=${DBENCH_YB_SEED:-0} join_override=${DBENCH_JOIN_OVERRIDE:-} iotdb_stage=${DBENCH_IOTDB_STAGE:-} tidb_stage=${DBENCH_TIDB_STAGE:-}"
  if is_local_lab_host "${host}"; then
    # shellcheck disable=SC2086
    env DBENCH_CGROUP_PROFILE="${DBENCH_CGROUP_PROFILE:-}" \
      DBENCH_YB_SEED="${DBENCH_YB_SEED:-0}" \
      DBENCH_JOIN_OVERRIDE="${DBENCH_JOIN_OVERRIDE:-}" \
      DBENCH_IOTDB_STAGE="${DBENCH_IOTDB_STAGE:-}" \
      DBENCH_TIDB_STAGE="${DBENCH_TIDB_STAGE:-}" \
      bash "${NODE_SCRIPT}" "${action}" "${db}" ${role:+"$role"} || return $?
    return 0
  fi
  # stdin is the node script; remote bash -s does not see the orchestrator's files.
  lab_ssh "${host}" "${env_prefix} bash -s -- $(printf '%q ' "${action}" "${db}" ${role:+"$role"})" \
    <"${NODE_SCRIPT}" || return $?
}

is_primary() {
  local host="$1" h
  for h in "${PRIMARY[@]}"; do
    [[ "$h" == "$host" ]] && return 0
  done
  return 1
}

# Poll PD until all TiKV stores are Up (default 3). Bounce lagging tikv units.
wait_tidb_pd_stores() {
  local pd_host="${PRIMARY[0]:-${HOSTS[0]}}"
  local pd_url="http://${pd_host}:2379/pd/api/v1/stores"
  local wait_sec="${DBENCH_ISOLATE_TIDB_STORE_WAIT_SEC:-180}"
  local want="${DBENCH_ISOLATE_TIDB_STORE_WANT:-3}"
  local i up n state_blob host
  log "tidb wait PD stores Up=${want}/${want} via ${pd_url} (up to ${wait_sec}s)"
  for ((i = 0; i < wait_sec; i++)); do
    state_blob="$(curl -sf --max-time 3 "${pd_url}" 2>/dev/null || true)"
    if [[ -n "${state_blob}" ]]; then
      up="$(python3 -c '
import json,sys
d=json.load(sys.stdin)
stores=d.get("stores") or []
up=sum(1 for s in stores if (s.get("store") or {}).get("state_name")=="Up")
print(f"{up}/{len(stores)}")
' <<<"${state_blob}" 2>/dev/null || echo "?")"
      n="${up%%/*}"
      if [[ "${n}" =~ ^[0-9]+$ && "${n}" -ge "${want}" && "${up}" == "${want}/${want}" ]]; then
        log "tidb PD stores Up=${up} after ${i}s"
        return 0
      fi
      if (( i > 0 && i % 30 == 0 )); then
        log "tidb PD stores still ${up:-?} at ${i}s — bounce tikv on primaries"
        for host in "${PRIMARY[@]}"; do
          lab_ssh "${host}" \
            'systemctl restart tikv-20160 2>/dev/null || systemctl restart $(systemctl list-units --type=service --no-legend "tikv-*" 2>/dev/null | awk "{print \$1}" | head -1) 2>/dev/null || true' \
            || true
        done
      fi
    fi
    sleep 1
  done
  log "ERROR: tidb PD stores still ${up:-unreachable} after ${wait_sec}s (want ${want}/${want})"
  return 1
}

# After a wipe, some engines need a one-shot cluster bootstrap on the first host.
cluster_init() {
  local h0="${HOSTS[0]}"
  case "${DB}" in
    kaiwudb)
      log "cluster-init kaiwudb on ${h0}"
      [[ "${DRY_RUN}" -eq 1 ]] && return 0
      local _ki _kready=0
      for ((_ki = 0; _ki < 90; _ki++)); do
        if lab_exec_sh "${h0}" \
          'pgrep -x kwbase >/dev/null && ss -lntp 2>/dev/null | grep -q ":26267"'; then
          _kready=1
          break
        fi
        sleep 1
      done
      if [[ "${_kready}" -ne 1 ]]; then
        log "ERROR: kaiwudb listen :26267 not ready for init on ${h0}"
        return 1
      fi
      lab_exec_sh "${h0}" \
        'cd /data/fyx/kaiwudb && ./kwbase init --insecure --host=10.110.105.75:26267' \
        || log "WARN: kaiwudb init returned non-zero (may already be initialized)"
      ;;
    cockroachdb)
      log "cluster-init cockroachdb on ${h0}"
      [[ "${DRY_RUN}" -eq 1 ]] && return 0
      # After wipe every node is waiting for init; SQL is not up until init succeeds.
      local _i _ready=0
      for ((_i = 0; _i < 90; _i++)); do
        if lab_exec_sh "${h0}" \
          'pgrep -x cockroach >/dev/null && ss -lntp 2>/dev/null | grep -q ":26367"'; then
          _ready=1
          break
        fi
        sleep 1
      done
      if [[ "${_ready}" -ne 1 ]]; then
        log "ERROR: cockroachdb listen :26367 not ready for init on ${h0}"
        return 1
      fi
      if ! lab_exec_sh "${h0}" \
        'cd /data/fyx/cockroachdb && ./cockroach init --insecure --host=10.110.105.75:26367'; then
        log "WARN: cockroach init returned non-zero (may already be initialized)"
      fi
      sleep 3
      lab_exec_sh "${h0}" \
        'cd /data/fyx/cockroachdb && ./cockroach sql --insecure --host=10.110.105.75:26367 -e "
CREATE USER IF NOT EXISTS dbench-harness;
GRANT admin TO dbench-harness;
"' || log "WARN: cockroach dbench-harness user setup failed"
      ;;
    tdengine)
      log "cluster-init tdengine dnodes on ${h0}"
      [[ "${DRY_RUN}" -eq 1 ]] && return 0
      lab_exec_sh "${h0}" \
        "taos -h ${h0} -s \"CREATE DNODE '10.110.105.76:6030';\" || true; taos -h ${h0} -s \"CREATE DNODE '10.110.105.67:6030';\" || true" \
        || true
      # Wait until REST SQL answers on every primary (JDBC isValid races adapter).
      local _th _ti
      for _th in "${PRIMARY[@]}"; do
        for ((_ti = 0; _ti < 60; _ti++)); do
          # Capture curl output first: curl|grep -q under pipefail → SIGPIPE (141).
          if lab_exec_sh "${_th}" \
            "_o=\$(curl -fsS -m 2 -u 'root:taosdata' http://127.0.0.1:6042/rest/sql -d 'select server_version()' 2>/dev/null || true); grep -q '\"code\"[[:space:]]*:[[:space:]]*0' <<<\"\$_o\""; then
            break
          fi
          sleep 1
        done
      done
      ;;
    oceanbase)
      log "cluster-init oceanbase CREATE DATABASE test on ${h0}"
      [[ "${DRY_RUN}" -eq 1 ]] && return 0
      if ! run_node "${h0}" cluster-init "${DB}"; then
        log "ERROR: cluster-init oceanbase failed on ${h0}"
        return 1
      fi
      ;;
    influxdb)
      log "cluster-init influxdb CREATE DATABASE benchmark on ${h0}"
      [[ "${DRY_RUN}" -eq 1 ]] && return 0
      if ! run_node "${h0}" cluster-init "${DB}"; then
        log "ERROR: cluster-init influxdb failed on ${h0}"
        return 1
      fi
      ;;
    mysql)
      log "cluster-init mysql root/test on ${h0}"
      [[ "${DRY_RUN}" -eq 1 ]] && return 0
      # Wipe uses --initialize-insecure (empty root@localhost). DbenchHarness JDBC needs root@'%'.
      # Fail loud — previous || true left isolate OK but preflight Host-not-allowed.
      if ! run_node "${h0}" cluster-init "${DB}"; then
        log "ERROR: cluster-init mysql failed on ${h0}"
        return 1
      fi
      ;;
    postgresql)
      log "cluster-init postgresql role check on ${h0}"
      [[ "${DRY_RUN}" -eq 1 ]] && return 0
      lab_exec_sh "${h0}" \
        "su -s /bin/bash postgres -c \"psql -c \\\"ALTER USER postgres PASSWORD 'postgres';\\\"\" 2>/dev/null || true"
      ;;
    *)
      log "cluster-init: none required for ${DB}"
      ;;
  esac
}

log "round db=${DB} hosts=${HOSTS[*]} primary=${PRIMARY[*]} profile=${DBENCH_CGROUP_PROFILE:-<unset>} reinstall=${REINSTALL}"

fails=0
for host in "${HOSTS[@]}"; do
  if ! run_node "${host}" stop-others "${DB}"; then
    log "ERROR: stop-others failed on ${host}"
    fails=$((fails + 1))
  fi
done
if [[ "${fails}" -ne 0 ]]; then
  log "ERROR: refused to start ${DB} while other databases are still up"
  exit 1
fi

if [[ "${REINSTALL}" -eq 1 ]]; then
  log "reinstall: wipe data dirs for ${DB} on ${PRIMARY[*]}"
  for host in "${PRIMARY[@]}"; do
    if ! run_node "${host}" wipe "${DB}"; then
      log "ERROR: wipe ${DB} failed on ${host}"
      fails=$((fails + 1))
    fi
  done
  if [[ "${fails}" -ne 0 ]]; then
    exit 1
  fi
else
  log "reinstall skipped (DBENCH_REINSTALL_DB=0 / --no-reinstall)"
fi

# Yugabyte after wipe: bootstrap seed (no --join), then peers join the seed.
if [[ "${DB}" == "yugabyte" ]]; then
  local_seed="${PRIMARY[0]}"
  log "yugabyte bootstrap: seed=${local_seed} then peers join"
  DBENCH_YB_SEED=1 DBENCH_JOIN_OVERRIDE="" \
    run_node "${local_seed}" ensure-up "${DB}" || {
    log "ERROR: ensure-up yugabyte seed failed on ${local_seed}"
    exit 1
  }
  DBENCH_YB_SEED=0
  for peer in "${PRIMARY[@]}"; do
    [[ "${peer}" == "${local_seed}" ]] && continue
    DBENCH_YB_SEED=0 DBENCH_JOIN_OVERRIDE="${local_seed}" \
      run_node "${peer}" ensure-up "${DB}" || {
      log "ERROR: ensure-up yugabyte peer failed on ${peer} (join ${local_seed})"
      fails=$((fails + 1))
    }
  done
  DBENCH_JOIN_OVERRIDE=""
  if [[ "${fails}" -ne 0 ]]; then
    exit 1
  fi
elif [[ "${DB}" == "iotdb" ]]; then
  # Existing cluster Raft peers are 75+76+77 ConfigNodes. Starting only the seed
  # never elects a leader (PRE_VOTE REJECTED) → :10710 never opens → DataNode dies.
  log "iotdb bootstrap: ConfigNode quorum on all primaries, then DataNodes"
  DBENCH_IOTDB_STAGE=confignode
  for host in "${PRIMARY[@]}"; do
    if ! run_node "${host}" ensure-up "${DB}"; then
      log "ERROR: ensure-up iotdb confignode failed on ${host}"
      fails=$((fails + 1))
    fi
  done
  DBENCH_IOTDB_STAGE=datanode
  if [[ "${fails}" -eq 0 ]]; then
    for host in "${PRIMARY[@]}"; do
      if ! run_node "${host}" ensure-up "${DB}"; then
        log "ERROR: ensure-up iotdb datanode failed on ${host}"
        fails=$((fails + 1))
      fi
    done
  fi
  DBENCH_IOTDB_STAGE=
  if [[ "${fails}" -ne 0 ]]; then
    exit 1
  fi
elif [[ "${DB}" == "tidb" ]]; then
  # PD --initial-cluster lists all three members. After wipe, start every PD before
  # TiKV/tidb or the first node never gets TSO (recover_failed / verify not ready).
  log "tidb bootstrap: PD quorum on all primaries, then TiKV+tidb"
  DBENCH_TIDB_STAGE=pd
  for host in "${PRIMARY[@]}"; do
    if ! run_node "${host}" ensure-up "${DB}"; then
      log "ERROR: ensure-up tidb pd failed on ${host}"
      fails=$((fails + 1))
    fi
  done
  DBENCH_TIDB_STAGE=kv
  if [[ "${fails}" -eq 0 ]]; then
    for host in "${PRIMARY[@]}"; do
      if ! run_node "${host}" ensure-up "${DB}"; then
        log "ERROR: ensure-up tidb kv failed on ${host}"
        fails=$((fails + 1))
      fi
    done
  fi
  DBENCH_TIDB_STAGE=
  if [[ "${fails}" -ne 0 ]]; then
    exit 1
  fi
  # Process/port ready ≠ PD store Up. Preflight wants 3/3 stores; after wipe a
  # TiKV can lag or need a bounce before it registers.
  if [[ "${DRY_RUN}" -ne 1 ]]; then
    wait_tidb_pd_stores || {
      log "ERROR: tidb PD stores not 3/3 after bootstrap"
      exit 1
    }
  fi
else
  for host in "${PRIMARY[@]}"; do
    if ! run_node "${host}" ensure-up "${DB}"; then
      log "ERROR: ensure-up ${DB} failed on ${host}"
      fails=$((fails + 1))
    fi
  done
  if [[ "${fails}" -ne 0 ]]; then
    exit 1
  fi
fi

if [[ "${REINSTALL}" -eq 1 ]]; then
  cluster_init
fi

# Suite-level cgroup verify runs before isolation, while every database is still up.
# Recheck the database that will actually serve this round.
if [[ -n "${DBENCH_CGROUP_PROFILE:-}" && "${DBENCH_CGROUP_PROFILE}" != "unlimited" ]]; then
  for host in "${PRIMARY[@]}"; do
    if ! run_node "${host}" verify-cgroup "${DB}"; then
      log "ERROR: cgroup verify failed on ${host} for ${DB} profile=${DBENCH_CGROUP_PROFILE}"
      fails=$((fails + 1))
    fi
  done
  if [[ "${fails}" -ne 0 ]]; then
    exit 1
  fi
else
  log "skip cgroup recheck (DBENCH_CGROUP_PROFILE unset or unlimited)"
fi

for host in "${HOSTS[@]}"; do
  role="peer"
  if is_primary "${host}"; then
    role="primary"
  fi
  if ! run_node "${host}" verify "${DB}" "${role}"; then
    log "ERROR: verify failed on ${host} (${role})"
    fails=$((fails + 1))
  fi
done

if [[ "${fails}" -ne 0 ]]; then
  exit 1
fi
if [[ "${DRY_RUN}" -eq 1 ]]; then
  log "DRY-RUN OK: would leave only ${DB} up for this round (reinstall=${REINSTALL})"
else
  log "OK: only ${DB} is up for this round (reinstall=${REINSTALL})"
fi
