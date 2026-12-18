#!/usr/bin/env bash
# Run on a lab DB node. Stop every known database except the round under test,
# or start/check that database.
#
# Usage:
#   isolate-node.sh stop-others <keep-db>
#   isolate-node.sh ensure-up <db>
#   isolate-node.sh wipe <db>          # stop + clear lab data dirs (+ local init when needed)
#   isolate-node.sh verify <db> <primary|peer>
#   isolate-node.sh verify-cgroup <db>
#
# primary: kept DB must be up, every other DB must be down.
# peer:    every other DB must be down (kept DB is not hosted here).
# wipe:    used by isolate-round when DBENCH_REINSTALL_DB=1 (default).
set -uo pipefail

ACTION="${1:-}"
DB="${2:-}"
ROLE="${3:-primary}"
# Graceful stop window before SIGKILL. Large engines need far more than a couple of seconds.
STOP_WAIT="${DBENCH_ISOLATE_STOP_WAIT_SEC:-60}"

ALL_DBS=(
  kaiwudb tidb postgresql mysql oceanbase tdengine
  cockroachdb yugabyte iotdb influxdb
)

log() { printf 'isolate-node: %s\n' "$*" >&2; }

# Lab PostgreSQL on :5432 (/data/fyx/postgres + /data/fyx/ssd/postgres).
lab_postgres_pids() {
  local pid exe cmdline
  for pid in $(pgrep -x postgres 2>/dev/null || true); do
    [[ -d "/proc/${pid}" ]] || continue
    exe="$(readlink -f "/proc/${pid}/exe" 2>/dev/null || true)"
    cmdline=""
    if [[ -r "/proc/${pid}/cmdline" ]]; then
      cmdline="$(tr '\0' ' ' <"/proc/${pid}/cmdline" 2>/dev/null || true)"
    fi
    if [[ "$exe" == /data/fyx/postgres/bin/postgres \
       || "$cmdline" == *"/data/fyx/ssd/postgres"* \
       || "$cmdline" == *"/data/fyx/postgres/"* ]]; then
      printf '%s\n' "$pid"
    fi
  done
}

tidb_units() {
  systemctl list-unit-files --type=service --no-legend 2>/dev/null \
    | awk '{print $1}' | sed 's/\.service$//' | grep -E '^(tidb|tikv|pd)-[0-9]+$' || true
}

db_alive() {
  case "$1" in
    kaiwudb) pgrep -x kwbase >/dev/null 2>&1 ;;
    # Any leftover component counts as not stopped (PD included).
    tidb)
      pgrep -x tidb-server >/dev/null 2>&1 \
        || pgrep -x tikv-server >/dev/null 2>&1 \
        || pgrep -x pd-server >/dev/null 2>&1
      ;;
    # Avoid `... | grep -q` under pipefail: grep exits early → SIGPIPE → false negative.
    postgresql) [[ -n "$(lab_postgres_pids | head -n 1)" ]] ;;
    mysql) pgrep -x mysqld >/dev/null 2>&1 ;;
    oceanbase) pgrep -x observer >/dev/null 2>&1 ;;
    tdengine) pgrep -x taosd >/dev/null 2>&1 ;;
    cockroachdb) pgrep -x cockroach >/dev/null 2>&1 ;;
    yugabyte) pgrep -x yb-tserver >/dev/null 2>&1 || pgrep -x yb-master >/dev/null 2>&1 || pgrep -x yugabyted >/dev/null 2>&1 ;;
    # Bracket so pgrep does not match its own argv. ConfigNode alone still counts as up.
    iotdb)
      pgrep -f '[o]rg.apache.iotdb.db.service.DataNode' >/dev/null 2>&1 \
        || pgrep -f '[o]rg.apache.iotdb.confignode.service.ConfigNode' >/dev/null 2>&1
      ;;
    influxdb) pgrep -f '[i]nfluxdb3' >/dev/null 2>&1 ;;
    *) return 1 ;;
  esac
}

mysql_client_bin() {
  local kind="${1:-mysql}" cand
  for cand in \
    "/data/fyx/mysql/mysql/bin/${kind}" \
    "/usr/bin/${kind}" \
    "/usr/local/bin/${kind}"
  do
    if [[ -x "$cand" ]]; then
      printf '%s\n' "$cand"
      return 0
    fi
  done
  command -v "$kind" 2>/dev/null || return 1
}

# Lab mysqld socket is not /tmp/mysql.sock — always pass my.cnf (see socket= under datadir).
mysql_defaults() {
  local myc="${DBENCH_MYSQL_DEFAULTS:-/data/fyx/mysql/my.cnf}"
  if [[ -f "$myc" ]]; then
    printf '%s\n' "$myc"
    return 0
  fi
  return 1
}

mysql_cli() {
  # usage: mysql_cli mysql|mysqladmin [args...]
  local kind="$1" bin defaults
  shift
  bin="$(mysql_client_bin "$kind")" || return 1
  if defaults="$(mysql_defaults)"; then
    "$bin" --defaults-file="$defaults" "$@"
  else
    "$bin" "$@"
  fi
}

# Post-wipe initialize-insecure: empty root via socket; after cluster-init: root/root.
# Prefer socket (defaults-file). TCP may fail until root@'%' exists.
mysql_ping_ready() {
  mysql_cli mysqladmin ping -uroot --silent >/dev/null 2>&1 \
    || mysql_cli mysqladmin ping -uroot -proot --silent >/dev/null 2>&1 \
    || mysql_cli mysqladmin ping -uroot -h127.0.0.1 -P3306 --silent >/dev/null 2>&1 \
    || mysql_cli mysqladmin ping -uroot -proot -h127.0.0.1 -P3306 --silent >/dev/null 2>&1
}

# Ready to serve. TiDB needs PD as well as TiKV and tidb-server.
# IoTDB SQL is the DataNode; a leftover ConfigNode is alive but not ready.
# MySQL needs mysqld + accepting connections (process alone is not enough after wipe).
# TDengine TSBS/JDBC uses taosadapter (:6041/:6042); taosd alone is not enough.
db_ready() {
  case "$1" in
    tidb)
      case "${DBENCH_TIDB_STAGE:-}" in
        pd)
          # PD client URL; process alone is not enough while etcd quorum forms.
          pgrep -x pd-server >/dev/null 2>&1 \
            && ss -lntp 2>/dev/null | grep -qE ':(2379)\b'
          ;;
        *)
          pgrep -x pd-server >/dev/null 2>&1 \
            && pgrep -x tikv-server >/dev/null 2>&1 \
            && pgrep -x tidb-server >/dev/null 2>&1 \
            && ss -lntp 2>/dev/null | grep -qE ':(2379)\b' \
            && ss -lntp 2>/dev/null | grep -qE ':(4000)\b'
          ;;
      esac
      ;;
    kaiwudb)
      # Lab listen ports differ by node: 75→26267, 76→26268, 77→26269.
      pgrep -x kwbase >/dev/null 2>&1 \
        && ss -lntp 2>/dev/null | grep -qE ':(26267|26268|26269)\b'
      ;;
    iotdb)
      case "${DBENCH_IOTDB_STAGE:-}" in
        confignode)
          # Consensus port binds before internal RPC :10710 (needs Raft leader).
          pgrep -f '[o]rg.apache.iotdb.confignode.service.ConfigNode' >/dev/null 2>&1 \
            && ss -lntp 2>/dev/null | grep -qE ':(10720)\b'
          ;;
        *)
          pgrep -f '[o]rg.apache.iotdb.db.service.DataNode' >/dev/null 2>&1 \
            && ss -lntp 2>/dev/null | grep -qE ':(6667)\b'
          ;;
      esac
      ;;
    tdengine)
      # TSBS JDBC uses jdbc:TAOS-RS://host:6042/ (adapter). Port listen alone is not
      # enough: smoke saw 75 :6042 up while Connection.isValid still failed.
      # Under pipefail, `cmd | grep -q` → SIGPIPE (141) when grep exits early.
      # Capture outputs first, then match with <<< (no pipe).
      local _td_ss="" _td_rest=""
      pgrep -x taosd >/dev/null 2>&1 \
        && pgrep -x taosadapter >/dev/null 2>&1 \
        && _td_ss="$(ss -lntp 2>/dev/null || true)" \
        && grep -qE ':(6030)\b' <<<"${_td_ss}" \
        && grep -qE ':(6042)\b' <<<"${_td_ss}" \
        && _td_rest="$(curl -fsS -m 2 -u 'root:taosdata' \
             "http://127.0.0.1:6042/rest/sql" \
             -d 'select server_version()' 2>/dev/null || true)" \
        && grep -qE '"code"[[:space:]]*:[[:space:]]*0' <<<"${_td_rest}"
      ;;
    influxdb)
      pgrep -f '[i]nfluxdb3' >/dev/null 2>&1 \
        && ss -lntp 2>/dev/null | grep -qE ':(8181|8086)\b'
      ;;
    mysql)
      db_alive mysql && mysql_ping_ready
      ;;
    *) db_alive "$1" ;;
  esac
}

wait_until_dead() {
  local db="$1" sec="$2" i
  for ((i = 0; i < sec; i++)); do
    db_alive "$db" || return 0
    sleep 1
  done
  return 1
}

known_db() {
  local d
  for d in "${ALL_DBS[@]}"; do
    [[ "$d" == "$1" ]] && return 0
  done
  return 1
}

systemctl_stop() {
  local u
  for u in "$@"; do
    systemctl stop "$u" >/dev/null 2>&1 || true
  done
}

force_kill_x() {
  local name
  for name in "$@"; do
    pkill -9 -x "$name" >/dev/null 2>&1 || true
  done
}

request_stop() {
  local db="$1"
  case "$db" in
    kaiwudb)
      pkill -TERM -x kwbase >/dev/null 2>&1 || true
      ;;
    tidb)
      local units=()
      mapfile -t units < <(tidb_units)
      if [[ "${#units[@]}" -gt 0 ]]; then
        systemctl stop "${units[@]}" >/dev/null 2>&1 || true
      else
        systemctl_stop tidb-4000 tikv-20160 pd-2379
      fi
      pkill -TERM -x tidb-server >/dev/null 2>&1 || true
      pkill -TERM -x tikv-server >/dev/null 2>&1 || true
      pkill -TERM -x pd-server >/dev/null 2>&1 || true
      ;;
    postgresql)
      systemctl_stop postgresql
      if [[ -x /data/fyx/postgres/bin/pg_ctl && -d /data/fyx/ssd/postgres ]]; then
        su -s /bin/bash postgres -c \
          "/data/fyx/postgres/bin/pg_ctl -D /data/fyx/ssd/postgres stop -m fast" \
          >/dev/null 2>&1 || true
      fi
      ;;
    mysql)
      systemctl_stop mysql mysqld
      ;;
    oceanbase)
      pkill -TERM -x observer >/dev/null 2>&1 || true
      ;;
    tdengine)
      systemctl_stop taosd taosadapter taoskeeper taos-explorer
      ;;
    cockroachdb)
      pkill -TERM -x cockroach >/dev/null 2>&1 || true
      ;;
    yugabyte)
      local yb_bin="/data/fyx/yugabyte/yugabyte-2026.1.0.0/bin/yugabyted"
      local base
      if [[ -x "$yb_bin" ]]; then
        for base in /data/fyx/ssd/yugabyte/node*; do
          [[ -d "$base" ]] || continue
          runuser -u fengyouxu -- "$yb_bin" stop --base_dir="$base" >/dev/null 2>&1 || true
        done
      fi
      pkill -TERM -x yugabyted >/dev/null 2>&1 || true
      pkill -TERM -x yb-tserver >/dev/null 2>&1 || true
      pkill -TERM -x yb-master >/dev/null 2>&1 || true
      ;;
    iotdb)
      pkill -TERM -f '[o]rg.apache.iotdb.db.service.DataNode' >/dev/null 2>&1 || true
      pkill -TERM -f '[o]rg.apache.iotdb.confignode.service.ConfigNode' >/dev/null 2>&1 || true
      ;;
    influxdb)
      if [[ -x /data/fyx/influxdb/stop.sh ]]; then
        bash /data/fyx/influxdb/stop.sh >/dev/null 2>&1 || true
      fi
      systemctl_stop influxdb influxdb3
      pkill -TERM -f '[i]nfluxdb3' >/dev/null 2>&1 || true
      ;;
    *)
      log "no stop handler for ${db}"
      return 1
      ;;
  esac
}

force_stop() {
  local db="$1" pid
  case "$db" in
    kaiwudb) force_kill_x kwbase ;;
    tidb) force_kill_x tidb-server tikv-server pd-server ;;
    postgresql)
      while read -r pid; do
        [[ -n "$pid" ]] && kill -9 "$pid" >/dev/null 2>&1 || true
      done < <(lab_postgres_pids)
      ;;
    mysql) force_kill_x mysqld ;;
    oceanbase) force_kill_x observer ;;
    tdengine)
      force_kill_x taosd taosadapter taoskeeper
      pkill -9 -x taosexplorer >/dev/null 2>&1 || true
      ;;
    cockroachdb) force_kill_x cockroach ;;
    yugabyte) force_kill_x yugabyted yb-tserver yb-master ;;
    iotdb)
      pkill -9 -f '[o]rg.apache.iotdb.db.service.DataNode' >/dev/null 2>&1 || true
      pkill -9 -f '[o]rg.apache.iotdb.confignode.service.ConfigNode' >/dev/null 2>&1 || true
      ;;
    influxdb) pkill -9 -f '[i]nfluxdb3' >/dev/null 2>&1 || true ;;
    *) return 1 ;;
  esac
}

stop_one() {
  local db="$1"
  db_alive "$db" || return 0
  log "stopping ${db} (grace ${STOP_WAIT}s, then SIGKILL)"
  request_stop "$db" || return 1
  if wait_until_dead "$db" "$STOP_WAIT"; then
    log "stopped ${db}"
    return 0
  fi
  log "SIGKILL ${db} after ${STOP_WAIT}s"
  force_stop "$db" || true
  if wait_until_dead "$db" 15; then
    log "stopped ${db} after SIGKILL"
    return 0
  fi
  log "stop failed: ${db} still running"
  pgrep -a -x kwbase tidb-server tikv-server pd-server mysqld observer taosd cockroach yb-tserver yugabyted 2>/dev/null || true
  lab_postgres_pids | sed 's/^/lab-postgres pid /' >&2 || true
  return 1
}

reattach() {
  local db="$1"
  local cg="${DBENCH_CGROUP_DIR:-/data/fyx/dbench-harness/cgroup}/db-reattach.sh"
  [[ -x "$cg" ]] || return 0
  if [[ -n "${DBENCH_CGROUP_PROFILE:-}" ]]; then
    "$cg" "$db" --profile "${DBENCH_CGROUP_PROFILE}" >/dev/null 2>&1 || true
  else
    "$cg" "$db" >/dev/null 2>&1 || true
  fi
}

# Repo layout is scripts/lab-start and scripts/ha-node. A flat
# /data/fyx/dbench-harness/lab-start copy is optional and often absent.
find_start_script() {
  local db="$1" cand
  # Prefer the lab-owned /data/fyx/<db>/start.sh (already has host/ports).
  # lab-start wrappers need node.env.*; recover is a fallback for HA bundles.
  for cand in \
    "/data/fyx/${db}/start.sh" \
    "/data/fyx/dbench-harness/scripts/lab-start/${db}-start.sh" \
    "/data/fyx/dbench-harness/lab-start/${db}-start.sh"
  do
    if [[ -f "$cand" ]]; then
      printf '%s\n' "$cand"
      return 0
    fi
  done
  return 1
}

find_recover_script() {
  local db="$1" cand
  for cand in \
    "/data/fyx/dbench-harness/${db}-recover.sh" \
    "/data/fyx/dbench-harness/scripts/ha-node/${db}-recover.sh" \
    "/data/fyx/dbench-harness/${db}-recover.sh"
  do
    if [[ -f "$cand" ]]; then
      printf '%s\n' "$cand"
      return 0
    fi
  done
  return 1
}

# recover/lab-start read node.env.<db> beside the script or under /data/fyx/dbench-harness.
ensure_node_env_links() {
  local db="$1" src dest
  src="/data/fyx/dbench-harness/node.env.${db}"
  # Broken self-symlink (e.g. after habench→dbench-harness rename) looks like
  # "exists" as a link but [[ -f ]] is false — surface it; do not silently skip.
  if [[ -L "$src" && ! -e "$src" ]]; then
    log "ensure-up: ERROR broken node.env symlink ${src} -> $(readlink "$src" 2>/dev/null || echo '?')"
    log "ensure-up: restore a real file with DBENCH_* keys (see scripts/lab/check-bench-preflight.sh node.env)"
    return 1
  fi
  if [[ ! -f "$src" ]]; then
    log "ensure-up: WARN missing ${src} (recover/lab-start may fail for ${db})"
    return 0
  fi
  for dest in \
    "/data/fyx/dbench-harness/scripts/ha-node/node.env.${db}" \
    "/data/fyx/dbench-harness/scripts/lab-start/node.env.${db}"
  do
    mkdir -p "$(dirname "$dest")" 2>/dev/null || true
    # Replace broken dest links; keep a good existing file.
    if [[ -L "$dest" && ! -e "$dest" ]]; then
      rm -f "$dest" 2>/dev/null || true
    fi
    if [[ ! -e "$dest" ]]; then
      ln -sfn "$src" "$dest" 2>/dev/null || cp -n "$src" "$dest" 2>/dev/null || true
    fi
  done
}

ensure_up() {
  local db="$1"
  local lab="" rec=""
  if ! ensure_node_env_links "$db"; then
    log "ensure-up: refusing ${db} — fix node.env.${db} first"
    return 1
  fi
  lab="$(find_start_script "$db" || true)"
  rec="$(find_recover_script "$db" || true)"
  if db_ready "$db"; then
    reattach "$db"
    log "ensure-up: ${db} already running"
    return 0
  fi
  log "ensure-up: starting ${db} start=${lab:-<none>} recover=${rec:-<none>}"
  case "$db" in
    postgresql)
      if [[ -n "$lab" ]]; then
        bash "$lab" || true
      else
        systemctl start postgresql >/dev/null 2>&1 || true
      fi
      # Lab postgres is /data/fyx/postgres, not the distro unit.
      if ! db_ready "$db" && [[ -x /data/fyx/postgres/bin/pg_ctl && -d /data/fyx/ssd/postgres ]]; then
        su -s /bin/bash postgres -c \
          "/data/fyx/postgres/bin/pg_ctl -D /data/fyx/ssd/postgres -l /data/fyx/ssd/postgres/logfile start" \
          >/dev/null 2>&1 || true
      fi
      ;;
    mysql)
      if [[ -n "$lab" ]]; then
        bash "$lab" || true
      else
        systemctl start mysql >/dev/null 2>&1 || true
      fi
      ;;
    influxdb)
      if [[ -x /data/fyx/influxdb/start.sh ]]; then
        bash /data/fyx/influxdb/start.sh || true
      elif [[ -n "$lab" ]]; then
        bash "$lab" || true
      else
        log "ensure-up: missing /data/fyx/influxdb/start.sh"
        return 1
      fi
      # Fresh data dir has no operator token; create one for JDBC/TSBS YAML fill.
      local tok="/data/fyx/ssd/influxdb-data/admin-token.txt" bin="/data/fyx/influxdb/influxdb3"
      local _inf_i _tok_out=""
      if [[ -x "$bin" ]]; then
        for ((_inf_i = 0; _inf_i < 30; _inf_i++)); do
          ss -lntp 2>/dev/null | grep -qE ':(8181)\b' && break
          sleep 1
        done
        if [[ ! -s "$tok" ]]; then
          _tok_out="$("$bin" create token --admin --host http://127.0.0.1:8181 --format text 2>/dev/null || true)"
          if [[ -z "$_tok_out" ]]; then
            _tok_out="$("$bin" create token --admin --regenerate --host http://127.0.0.1:8181 --format text 2>/dev/null || true)"
          fi
          if [[ -n "$_tok_out" ]]; then
            printf '%s\n' "$_tok_out" >"$tok"
            log "ensure-up: influxdb admin token written to ${tok}"
          else
            log "ensure-up: WARN influxdb admin token create failed"
          fi
        fi
      fi
      ;;
    tidb)
      local units=() u stage="${DBENCH_TIDB_STAGE:-full}"
      mapfile -t units < <(tidb_units)
      # run_pd.sh uses --initial-cluster of 3 PDs. After wipe, all three must
      # start before quorum/:2379 is stable; TiKV/tidb before that get no TSO.
      log "ensure-up: tidb stage=${stage}"
      if [[ "$stage" != "kv" ]]; then
        for u in "${units[@]}"; do
          [[ "$u" == pd-* ]] || continue
          systemctl start --no-block "$u" >/dev/null 2>&1 || systemctl start "$u" >/dev/null 2>&1 || true
        done
        local _pd_i
        for ((_pd_i = 0; _pd_i < "${DBENCH_ISOLATE_TIDB_PD_WAIT_SEC:-90}"; _pd_i++)); do
          if pgrep -x pd-server >/dev/null 2>&1 \
            && ss -lntp 2>/dev/null | grep -qE ':(2379)\b'; then
            break
          fi
          sleep 1
        done
      fi
      if [[ "$stage" == "pd" ]]; then
        :
      else
        # Start TiKV/tidb only after PD stage (or full single-node ensure-up).
        for u in "${units[@]}"; do
          [[ "$u" == pd-* ]] && continue
          systemctl start --no-block "$u" >/dev/null 2>&1 || systemctl start "$u" >/dev/null 2>&1 || true
        done
        # tidb-recover.sh starts TiKV + tidb-server and waits for ports (not PD).
        if [[ -n "$rec" ]]; then
          DBENCH_RECOVER_WAIT_SEC="${DBENCH_ISOLATE_TIDB_RECOVER_WAIT_SEC:-180}" \
            bash "$rec" || true
        elif [[ -n "$lab" ]]; then
          # Prefer not "node" here: it would restart PD again. Start kv units only.
          bash "$lab" node || true
        fi
      fi
      ;;
    tdengine)
      # Prefer "all" so taosadapter (:6042) is up for TSBS/JDBC.
      if [[ -n "$lab" ]]; then
        bash "$lab" all || true
      fi
      systemctl start --no-block taosd 2>/dev/null || systemctl start taosd 2>/dev/null || true
      # recover returns early when taosd is already up and used to skip adapter.
      if [[ -n "$rec" ]]; then
        DBENCH_START_ADAPTER=1 bash "$rec" || true
      fi
      systemctl start --no-block taosadapter 2>/dev/null || systemctl start taosadapter 2>/dev/null || true
      # Port up is not enough: smoke saw :6042 listen while JDBC isValid(75) was
      # still false (76/77 OK). Wait for REST SQL with the same creds as YAML.
      local _ta_i _ta_host
      _ta_host="$(hostname -I 2>/dev/null | awk '{print $1}')"
      [[ -n "$_ta_host" ]] || _ta_host=127.0.0.1
      for ((_ta_i = 0; _ta_i < "${DBENCH_ISOLATE_TD_JDBC_WAIT_SEC:-60}"; _ta_i++)); do
        local _td_wait="" _td_ss=""
        _td_ss="$(ss -lntp 2>/dev/null || true)"
        _td_wait="$(curl -fsS -m 2 -u 'root:taosdata' \
          "http://${_ta_host}:6042/rest/sql" \
          -d 'select server_version()' 2>/dev/null || true)"
        if grep -qE ':(6042)\b' <<<"${_td_ss}" \
          && grep -qE '"code"[[:space:]]*:[[:space:]]*0|server_version|version' <<<"${_td_wait}"; then
          break
        fi
        sleep 1
      done
      ;;
    oceanbase)
      # Prefer recover (rewrites dbench-harness-start-observer.sh from node.env). Wipe leaves
      # empty datadir — observer often exits if ownership is wrong (see wipe chown).
      # Apply cgroup leaf as root first (cpu.max is root-owned). recover then starts
      # observer as fengyouxu inside/after the leaf; never start observer as root.
      if [[ -x /data/fyx/dbench-harness/cgroup/db-start.sh && -n "${DBENCH_CGROUP_PROFILE:-}" \
            && "${DBENCH_CGROUP_PROFILE}" != "unlimited" ]]; then
        /data/fyx/dbench-harness/cgroup/db-start.sh oceanbase -- true 2>/dev/null || true
      fi
      if [[ -n "$rec" ]]; then
        bash "$rec" || true
      elif [[ -n "$lab" ]]; then
        # lab-start observer path also hits db-start; recover is preferred.
        bash "$lab" observer || true
      elif [[ -x /data/fyx/oceanbase/dbench-harness-start-observer.sh || -f /data/fyx/oceanbase/dbench-harness-start-observer.sh ]]; then
        # Last resort: still must be fengyouxu, never root (uid check).
        runuser -u fengyouxu -- bash /data/fyx/oceanbase/dbench-harness-start-observer.sh || true
      else
        log "ensure-up: no start script for oceanbase"
        return 1
      fi
      ;;
    cockroachdb)
      # cockroach start --background can keep SSH/run_node attached for hours.
      # Always detach: prefer recover (timeout+bg), else setsid+timeout on start.sh.
      if [[ -n "$rec" ]]; then
        timeout "${DBENCH_ISOLATE_CRDB_START_TIMEOUT:-60}" bash "$rec" \
          >/tmp/hab-crdb-ensure.log 2>&1 || true
      elif [[ -n "$lab" ]]; then
        timeout "${DBENCH_ISOLATE_CRDB_START_TIMEOUT:-60}" \
          setsid bash "$lab" </dev/null >/tmp/hab-crdb-ensure.log 2>&1 || true
      else
        log "ensure-up: no start script for cockroachdb"
        return 1
      fi
      ;;
    kaiwudb)
      # Same SSH-attach hazard as CRDB (kwbase start --background).
      if [[ -n "$rec" ]]; then
        timeout "${DBENCH_ISOLATE_KW_START_TIMEOUT:-90}" bash "$rec" \
          >/tmp/hab-kw-ensure.log 2>&1 || true
      elif [[ -n "$lab" ]]; then
        timeout "${DBENCH_ISOLATE_KW_START_TIMEOUT:-90}" \
          setsid bash "$lab" </dev/null >/tmp/hab-kw-ensure.log 2>&1 || true
      else
        log "ensure-up: no start script for kaiwudb"
        return 1
      fi
      ;;
    iotdb)
      local iot_home="" iot_mem="" iot_envf=""
      for cand in /data/fyx/iotdb/iotdb /data/fyx/iotdb; do
        if [[ -x "$cand/sbin/start-datanode.sh" ]]; then
          iot_home="$cand"
          break
        fi
      done
      # datanode-env.sh sets MEMORY_SIZE= (empty) then sources itself — that CLEARS
      # any exported MEMORY_SIZE and falls back to ~1/2 host RAM (~370G here).
      # Under medium-8c32g the JVM never becomes ready / gets memcg-OOM.
      # Persist the cap into conf/*-env.sh before start/recover.
      # MEMORY_SIZE is per-JVM. ConfigNode + DataNode share one cgroup on the node,
      # so medium-8c32g must stay well under 32G combined (12G → ~10.5G Xmx each).
      iot_mem="${DBENCH_IOTDB_MEMORY_SIZE:-}"
      if [[ -z "$iot_mem" ]]; then
        case "${DBENCH_CGROUP_PROFILE:-}" in
          small-*) iot_mem="6G" ;;
          large-*) iot_mem="24G" ;;
          medium-*|*) iot_mem="12G" ;;
        esac
      fi
      if [[ -n "$iot_home" ]]; then
        for iot_envf in "$iot_home/conf/datanode-env.sh" "$iot_home/conf/confignode-env.sh"; do
          if [[ -f "$iot_envf" ]] && grep -qE '^MEMORY_SIZE=' "$iot_envf"; then
            sed -i.bak-hab -E "s/^MEMORY_SIZE=.*/MEMORY_SIZE=${iot_mem}/" "$iot_envf" || true
          fi
        done
      fi
      log "ensure-up: iotdb MEMORY_SIZE=${iot_mem} profile=${DBENCH_CGROUP_PROFILE:-<unset>} home=${iot_home:-<none>} stage=${DBENCH_IOTDB_STAGE:-full}"
      # Raft peers are 75/76/77. isolate-round starts stage=confignode on all hosts
      # first (quorum), then stage=datanode. Single-host ensure-up still does both.
      # Do NOT rely on DBENCH_START_CONFIGNODE via recover: node.env.iotdb sets it to 0.
      local stage="${DBENCH_IOTDB_STAGE:-full}"
      if [[ "$stage" != "datanode" ]]; then
        if [[ -n "$iot_home" ]] \
          && ! pgrep -f '[o]rg.apache.iotdb.confignode.service.ConfigNode' >/dev/null 2>&1; then
          log "ensure-up: starting iotdb ConfigNode"
          setsid bash -c "cd '$iot_home' && ./sbin/start-confignode.sh -d" \
            </dev/null >>/tmp/hab-iotdb-confignode-ensure.log 2>&1 || true
        fi
        # Consensus :10720 binds before internal :10710 (needs quorum leader).
        if [[ "$stage" == "confignode" ]]; then
          local _cn_i
          for ((_cn_i = 0; _cn_i < "${DBENCH_ISOLATE_IOTDB_CN_WAIT_SEC:-120}"; _cn_i++)); do
            if ss -lntp 2>/dev/null | grep -qE ':(10720)\b'; then
              break
            fi
            sleep 1
          done
        fi
      fi
      if [[ "$stage" != "confignode" ]]; then
        if [[ -n "$rec" ]]; then
          timeout "${DBENCH_ISOLATE_IOTDB_START_TIMEOUT:-360}" \
            env MEMORY_SIZE="$iot_mem" DBENCH_RECOVER_WAIT_SEC="${DBENCH_ISOLATE_IOTDB_WAIT_SEC:-300}" \
            bash "$rec" >/tmp/hab-iotdb-ensure.log 2>&1 || true
        elif [[ -n "$iot_home" ]]; then
          setsid bash -c "cd '$iot_home' && ./sbin/start-datanode.sh -d" \
            </dev/null >>/tmp/hab-iotdb-ensure.log 2>&1 || true
        else
          log "ensure-up: no start script for iotdb"
          return 1
        fi
      fi
      ;;
    *)
      if [[ -n "$lab" ]]; then
        bash "$lab" || true
      elif [[ -n "$rec" ]]; then
        bash "$rec" || true
      else
        log "ensure-up: no start script for ${db}"
        return 1
      fi
      ;;
  esac
  local wait_sec="${DBENCH_ISOLATE_START_WAIT_SEC:-90}" i
  # Fresh Yugabyte seed (post-wipe) often needs >90s before yb-master/tserver are up.
  if [[ "$db" == "yugabyte" && "${DBENCH_YB_SEED:-0}" == "1" ]]; then
    wait_sec="${DBENCH_ISOLATE_YB_SEED_WAIT_SEC:-180}"
  elif [[ "$db" == "yugabyte" ]]; then
    wait_sec="${DBENCH_ISOLATE_YB_PEER_WAIT_SEC:-120}"
  elif [[ "$db" == "mysql" ]]; then
    # initialize-insecure + first mysqld start can lag past process appearance.
    wait_sec="${DBENCH_ISOLATE_MYSQL_WAIT_SEC:-120}"
  elif [[ "$db" == "tidb" ]]; then
    wait_sec="${DBENCH_ISOLATE_TIDB_WAIT_SEC:-180}"
  elif [[ "$db" == "oceanbase" ]]; then
    # Fresh bootstrap allocates log_disk (e.g. 24G) before :2881 listens.
    wait_sec="${DBENCH_ISOLATE_OB_WAIT_SEC:-300}"
  elif [[ "$db" == "cockroachdb" ]]; then
    # Process-only ready; SQL accepts after cluster-init on the orchestrator.
    wait_sec="${DBENCH_ISOLATE_CRDB_WAIT_SEC:-60}"
  elif [[ "$db" == "kaiwudb" ]]; then
    wait_sec="${DBENCH_ISOLATE_KW_WAIT_SEC:-90}"
  elif [[ "$db" == "iotdb" ]]; then
    # Large-heap DataNode cold start commonly exceeds 90s.
    wait_sec="${DBENCH_ISOLATE_IOTDB_WAIT_SEC:-300}"
  elif [[ "$db" == "tdengine" ]]; then
    wait_sec="${DBENCH_ISOLATE_TD_WAIT_SEC:-120}"
  elif [[ "$db" == "influxdb" ]]; then
    wait_sec="${DBENCH_ISOLATE_INFLUX_WAIT_SEC:-90}"
  fi
  for ((i = 0; i < wait_sec; i++)); do
    if db_ready "$db"; then
      reattach "$db"
      # OceanBase: require process to still be alive after reattach (crash-loop → procs=0).
      if [[ "$db" == "oceanbase" ]]; then
        sleep 2
        if ! db_ready "$db"; then
          log "ensure-up: oceanbase exited after start (see observer log)"
          continue
        fi
        reattach "$db"
      fi
      log "ensure-up: ${db} up after ${i}s"
      return 0
    fi
    sleep 1
  done
  log "ensure-up: ${db} still down after ${wait_sec}s"
  return 1
}

stop_others() {
  local keep="$1" d rc=0
  for d in "${ALL_DBS[@]}"; do
    [[ "$d" == "$keep" ]] && continue
    stop_one "$d" || rc=1
  done
  return "$rc"
}

verify() {
  local keep="$1" role="$2" d rc=0
  for d in "${ALL_DBS[@]}"; do
    [[ "$d" == "$keep" ]] && continue
    if db_alive "$d"; then
      log "verify FAIL: ${d} still running"
      rc=1
    fi
  done
  if [[ "$role" == "primary" ]]; then
    if db_ready "$keep"; then
      log "verify OK: ${keep} up, others down"
    else
      log "verify FAIL: ${keep} is not ready"
      rc=1
    fi
  elif [[ "$rc" -eq 0 ]]; then
    log "verify OK: other databases down (peer)"
  fi
  return "$rc"
}

norm_cpu() {
  local q p
  read -r q p <<<"$1"
  if [[ -z "${q}" || "${q}" == "?" ]]; then
    printf '?'
    return 0
  fi
  if [[ "${q}" == "max" ]]; then
    printf 'max'
    return 0
  fi
  printf '%s %s' "${q}" "${p:-100000}"
}

# After the round database is up: leaf exists, procs>0, and cpu/memory match the profile.
verify_cgroup() {
  local db="$1"
  local leaf="/sys/fs/cgroup/dbench/${db}"
  local procs cpu mem profile resolver got line k v exp_cpu="" exp_mem=""
  if [[ ! -d "$leaf" ]]; then
    log "cgroup FAIL: leaf missing ${leaf}"
    return 1
  fi
  procs="$(wc -l <"$leaf/cgroup.procs" | tr -d ' ')"
  cpu="$(cat "$leaf/cpu.max" 2>/dev/null || echo '?')"
  mem="$(cat "$leaf/memory.max" 2>/dev/null || echo '?')"
  if [[ "${procs:-0}" -eq 0 ]]; then
    log "cgroup FAIL: ${db} procs=0 cpu=${cpu} mem=${mem}"
    return 1
  fi
  profile="${DBENCH_CGROUP_PROFILE:-}"
  if [[ -z "$profile" || "$profile" == "unlimited" ]]; then
    log "cgroup OK: ${db} procs=${procs} cpu=${cpu} mem=${mem} (no numeric profile)"
    return 0
  fi
  resolver="${DBENCH_CGROUP_DIR:-/data/fyx/dbench-harness/cgroup}/resolve_profile.py"
  if [[ ! -f "$resolver" ]]; then
    log "cgroup FAIL: resolver missing ${resolver}"
    return 1
  fi
  got="$(python3 "$resolver" --db "$db" --profile "$profile")" || {
    log "cgroup FAIL: cannot resolve profile ${profile}"
    return 1
  }
  while IFS= read -r line; do
    k="${line%%=*}"
    v="${line#*=}"
    case "$k" in
      DBENCH_CG_CPU_MAX) exp_cpu="$v" ;;
      DBENCH_CG_MEMORY_MAX) exp_mem="$v" ;;
    esac
  done <<<"$got"
  if [[ "$(norm_cpu "$cpu")" != "$(norm_cpu "$exp_cpu")" || "$mem" != "$exp_mem" ]]; then
    log "cgroup FAIL: ${db} cpu=${cpu} (want ${exp_cpu}) mem=${mem} (want ${exp_mem})"
    return 1
  fi
  local cgdir kpid pidfile
  cgdir="${DBENCH_CGROUP_DIR:-/data/fyx/dbench-harness/cgroup}"
  if [[ -f "${cgdir}/limit-keeper.sh" ]]; then
    kpid=""
    for pidfile in \
      "/var/lib/dbench/cgroup-active/${db}.keeper.pid" \
      "${cgdir}/active/${db}.keeper.pid"; do
      if [[ -f "$pidfile" ]]; then
        kpid="$(tr -d '[:space:]' <"$pidfile" 2>/dev/null || true)"
        break
      fi
    done
    if [[ -z "$kpid" ]] || ! kill -0 "$kpid" 2>/dev/null; then
      log "cgroup FAIL: limit keeper not running for ${db}"
      return 1
    fi
    log "cgroup keeper pid=${kpid}"
  fi
  log "cgroup OK: ${db} profile=${profile} procs=${procs} cpu=${cpu} mem=${mem}"
  return 0
}

# Clear lab data directories for one database on this node, then local re-init
# when the engine can bootstrap without a cluster coordinator.
wipe_paths() {
  local p
  for p in "$@"; do
    [[ -n "$p" ]] || continue
    if [[ -e "$p" || -L "$p" ]]; then
      log "wipe path ${p}"
      rm -rf "${p:?}"/* "${p:?}"/.[!.]* "${p:?}"/..?* 2>/dev/null || true
      mkdir -p "$p"
    else
      log "wipe mkdir ${p}"
      mkdir -p "$p"
    fi
  done
}

wipe_db() {
  local db="$1"
  log "wipe: stopping ${db}"
  request_stop "$db" || true
  force_stop "$db" || true
  wait_until_dead "$db" 20 || force_stop "$db" || true

  case "$db" in
    postgresql)
      wipe_paths /data/fyx/ssd/postgres
      if [[ -x /data/fyx/postgres/bin/initdb ]]; then
        chown -R postgres:postgres /data/fyx/ssd/postgres 2>/dev/null || true
        su -s /bin/bash postgres -c \
          "/data/fyx/postgres/bin/initdb -D /data/fyx/ssd/postgres" \
          >/tmp/hab-pg-initdb.log 2>&1 || {
          log "wipe: initdb failed; see /tmp/hab-pg-initdb.log"
          return 1
        }
        {
          echo "listen_addresses = '*'"
          echo "port = 5432"
        } >>/data/fyx/ssd/postgres/postgresql.conf
        echo "host all all 10.0.0.0/8 trust" >>/data/fyx/ssd/postgres/pg_hba.conf
        echo "host all all 127.0.0.1/32 trust" >>/data/fyx/ssd/postgres/pg_hba.conf
        chown -R postgres:postgres /data/fyx/ssd/postgres
      fi
      ;;
    mysql)
      wipe_paths /data/fyx/ssd/mysql-data
      local myc="/data/fyx/mysql/my.cnf"
      local mysqld_bin=""
      for cand in /data/fyx/mysql/mysql/bin/mysqld /usr/sbin/mysqld; do
        [[ -x "$cand" ]] && mysqld_bin="$cand" && break
      done
      if [[ -n "$mysqld_bin" && -f "$myc" ]]; then
        "$mysqld_bin" --defaults-file="$myc" --initialize-insecure --user=mysql \
          >/tmp/hab-mysql-init.log 2>&1 || {
          log "wipe: mysql initialize failed; see /tmp/hab-mysql-init.log"
          return 1
        }
      else
        log "wipe: mysql initialize skipped (missing mysqld/my.cnf)"
      fi
      ;;
    kaiwudb)
      local d
      for d in /data/fyx/ssd/kaiwudb/kwbase-data*; do
        [[ -d "$d" ]] && wipe_paths "$d"
      done
      ;;
    tidb)
      wipe_paths /data/fyx/ssd/tidb_data/pd-2379 /data/fyx/ssd/tidb_data/tikv-20160
      for d in /data/fyx/ssd/tidb_data/pd-* /data/fyx/ssd/tidb_data/tikv-*; do
        [[ -d "$d" ]] && wipe_paths "$d"
      done
      # Empty store dirs so systemd units can start after wipe.
      mkdir -p /data/fyx/ssd/tidb_data/pd-2379 /data/fyx/ssd/tidb_data/tikv-20160
      for d in /data/fyx/ssd/tidb_data/pd-* /data/fyx/ssd/tidb_data/tikv-*; do
        [[ -d "$d" ]] || mkdir -p "$d"
      done
      # Units run as fengyouxu; root-owned empty dirs → PD/TiKV fail to bootstrap.
      chown -R fengyouxu:fengyouxu /data/fyx/ssd/tidb_data 2>/dev/null || true
      ;;
    oceanbase)
      # Data wipe alone is not enough: etc/etc2/etc3 keep the old cluster+uid
      # cookie, while empty data lacks clog → observer init fails with
      # OB_NO_SUCH_FILE_OR_DIRECTORY on data/clog/log_pool. Clear conf bins so
      # the next start is a true bootstrap as fengyouxu.
      wipe_paths /data/fyx/ssd/oceanbase/data /data/fyx/ssd/oceanbase/logs \
        /data/fyx/ssd/oceanbase/data/sstable /data/fyx/ssd/oceanbase/data/slog
      # OB creates clog/log_pool.tmp then renames → log_pool. Parent clog/ must
      # exist; do NOT pre-create log_pool (empty dir breaks openat on meta).
      mkdir -p /data/fyx/ssd/oceanbase/data/sstable \
        /data/fyx/ssd/oceanbase/data/slog \
        /data/fyx/ssd/oceanbase/data/clog \
        /data/fyx/ssd/oceanbase/logs
      for _ob_etc in /data/fyx/oceanbase/etc /data/fyx/oceanbase/etc2 /data/fyx/oceanbase/etc3; do
        [[ -d "$_ob_etc" ]] || continue
        rm -f "$_ob_etc"/observer.config.bin "$_ob_etc"/observer.config.bin.history \
          "$_ob_etc"/observer.conf.bin "$_ob_etc"/observer.conf.bin.history \
          "$_ob_etc"/observer.data_version.bin 2>/dev/null || true
      done
      # observer runs as fengyouxu; root-owned empty dirs → instant exit → cgroup procs=0.
      chown -R fengyouxu:fengyouxu /data/fyx/ssd/oceanbase /data/fyx/oceanbase/data \
        /data/fyx/oceanbase/logs /data/fyx/oceanbase/etc /data/fyx/oceanbase/etc2 \
        /data/fyx/oceanbase/etc3 /data/fyx/oceanbase/run /data/fyx/oceanbase/audit \
        2>/dev/null || true
      ;;
    cockroachdb)
      for d in /data/fyx/ssd/cockroachdb/cockroachdb-data*; do
        [[ -d "$d" ]] && wipe_paths "$d"
      done
      wipe_paths /data/fyx/ssd/cockroachdb
      for d in /data/fyx/ssd/cockroachdb/cockroachdb-data1 \
               /data/fyx/ssd/cockroachdb/cockroachdb-data2 \
               /data/fyx/ssd/cockroachdb/cockroachdb-data3; do
        mkdir -p "$d"
      done
      chown -R "$(stat -c '%U:%G' /data/fyx/cockroachdb 2>/dev/null || echo root:root)" \
        /data/fyx/ssd/cockroachdb 2>/dev/null || true
      ;;
    yugabyte)
      # Prefer node.env base dir; else wipe every local node* tree.
      if [[ -f /data/fyx/dbench-harness/node.env.yugabyte ]]; then
        # shellcheck disable=SC1091
        set -a
        # shellcheck source=/dev/null
        . /data/fyx/dbench-harness/node.env.yugabyte
        set +a
      fi
      if [[ -n "${DBENCH_BASE_DIR:-}" && -d "${DBENCH_BASE_DIR}" ]]; then
        wipe_paths "${DBENCH_BASE_DIR}"
        mkdir -p "${DBENCH_BASE_DIR}"
        chown -R "${DBENCH_YB_USER:-fengyouxu}:" "${DBENCH_BASE_DIR}" 2>/dev/null || true
      else
        for d in /data/fyx/ssd/yugabyte/node*; do
          [[ -d "$d" ]] || continue
          wipe_paths "$d"
          chown -R fengyouxu: "$d" 2>/dev/null || true
        done
      fi
      rm -f /dev/shm/yb_shm-* 2>/dev/null || true
      ;;
    tdengine)
      wipe_paths /data/fyx/ssd/tdengine-data /data/fyx/ssd/tdengine
      mkdir -p /data/fyx/ssd/tdengine-data
      ;;
    influxdb)
      # Do NOT preserve admin-token.txt across wipe: a fresh object-store rejects the
      # old bearer (HTTP 401). ensure-up recreates the operator token after start.
      wipe_paths /data/fyx/ssd/influxdb-data
      mkdir -p /data/fyx/ssd/influxdb-data
      ;;
    iotdb)
      wipe_paths /data/fyx/ssd/iotdb-data
      for d in /data/fyx/iotdb/iotdb/data /data/fyx/iotdb/data; do
        [[ -d "$d" ]] && wipe_paths "$d"
      done
      ;;
    *)
      log "wipe: no data-dir recipe for ${db}"
      return 1
      ;;
  esac
  log "wipe: ${db} data cleared on $(hostname -s 2>/dev/null || hostname)"
  return 0
}

# After wipe+ensure-up: grant TCP root so JDBC from the lab host can connect.
# Must not swallow failures — silent || true left root@'%' missing and preflight failed with
# "Host '10.110.105.75' is not allowed to connect to this MySQL server".
cluster_init_db() {
  local db="$1"
  case "$db" in
    oceanbase)
      # Fresh wipe clears etc+data: observers listen but RS catalogs are empty until
      # ALTER SYSTEM BOOTSTRAP. DbenchHarness JDBC uses root@sys / jdbc:.../test.
      local i ready=0 mysqlbin="" mypass=() out=""
      for mysqlbin in mysql obclient; do
        command -v "$mysqlbin" >/dev/null 2>&1 && break
        mysqlbin=""
      done
      if [[ -z "$mysqlbin" ]]; then
        log "cluster-init oceanbase: mysql/obclient not found"
        return 1
      fi
      # Prefer empty password (a-mock YAML); fall back to DBENCH_OB_OPTS admin_password.
      ob_mysql_try() {
        local pass="$1"; shift
        if [[ -n "$pass" ]]; then
          "$mysqlbin" -h127.0.0.1 -P2881 -uroot@sys -p"${pass}" "$@"
        else
          "$mysqlbin" -h127.0.0.1 -P2881 -uroot@sys "$@"
        fi
      }
      ob_mysql() {
        ob_mysql_try "" "$@" 2>/dev/null || ob_mysql_try "your_strong_password" "$@" 2>/dev/null
      }
      # Capture stderr (needed to detect unbootstrapped catalogs).
      ob_mysql_cap() {
        local out1 out2
        out1="$(ob_mysql_try "" "$@" 2>&1)" && { printf '%s\n' "$out1"; return 0; }
        out2="$(ob_mysql_try "your_strong_password" "$@" 2>&1)" && { printf '%s\n' "$out2"; return 0; }
        printf '%s\n' "${out1}${out2}"
        return 1
      }
      log "cluster-init oceanbase: waiting for :2881 SQL accept"
      for ((i = 0; i < 180; i++)); do
        if ob_mysql -e "SELECT 1" >/dev/null 2>&1; then
          ready=1
          break
        fi
        sleep 1
      done
      if [[ "$ready" -ne 1 ]]; then
        log "cluster-init oceanbase: SQL not accepting after 180s"
        return 1
      fi
      # Detect unbootstrapped cluster (__all_database missing).
      out="$(ob_mysql_cap -e "SHOW DATABASES;" || true)"
      if echo "$out" | grep -qiE "__all_database|not bootstrap|OB_NOT_INIT|doesn't exist"; then
        log "cluster-init oceanbase: running ALTER SYSTEM BOOTSTRAP (zone1/2/3)"
        if ! ob_mysql -e "ALTER SYSTEM BOOTSTRAP ZONE 'zone1' SERVER '10.110.105.75:2882', ZONE 'zone2' SERVER '10.110.105.76:2882', ZONE 'zone3' SERVER '10.110.105.67:2882';"; then
          log "cluster-init oceanbase: BOOTSTRAP failed"
          return 1
        fi
        ready=0
        for ((i = 0; i < 180; i++)); do
          out="$(ob_mysql_cap -e "SHOW DATABASES;" || true)"
          if echo "$out" | grep -qiE 'oceanbase|information_schema' \
            && ! echo "$out" | grep -qiE "__all_database|doesn't exist"; then
            ready=1
            break
          fi
          sleep 2
        done
        if [[ "$ready" -ne 1 ]]; then
          log "cluster-init oceanbase: catalogs not ready after BOOTSTRAP (${out})"
          return 1
        fi
        log "cluster-init oceanbase: BOOTSTRAP OK"
      fi
      if ob_mysql -e "CREATE DATABASE IF NOT EXISTS test;"; then
        log "cluster-init oceanbase: database test OK"
      else
        out="$(ob_mysql_cap -e "CREATE DATABASE IF NOT EXISTS test;" || true)"
        log "cluster-init oceanbase: CREATE DATABASE test failed (${out})"
        return 1
      fi
      ;;
    influxdb)
      # Preflight runs SHOW TABLES against dbName=benchmark; wipe leaves no DB.
      local tok="/data/fyx/ssd/influxdb-data/admin-token.txt" bin="/data/fyx/influxdb/influxdb3"
      local token="" i
      if [[ ! -x "$bin" ]]; then
        log "cluster-init influxdb: missing ${bin}"
        return 1
      fi
      for ((i = 0; i < 30; i++)); do
        [[ -s "$tok" ]] && break
        sleep 1
      done
      if [[ ! -s "$tok" ]]; then
        log "cluster-init influxdb: missing admin token ${tok}"
        return 1
      fi
      token="$(python3 - "$tok" <<'PY'
import re, sys
from pathlib import Path
raw = re.sub(r"\x1b\[[0-9;]*m", "", Path(sys.argv[1]).read_text(errors="replace"))
token = ""
for line in raw.splitlines():
    line = line.strip()
    if line.startswith("Token:"):
        token = line.split(":", 1)[1].strip()
        break
if not token:
    for line in raw.splitlines():
        line = line.strip()
        if line.startswith("apiv3_") or (line and not line.startswith("#")):
            token = line.split(":", 1)[-1].strip() if line.startswith("Token:") else line
            break
print(token)
PY
)"
      if [[ -z "$token" ]]; then
        log "cluster-init influxdb: could not parse token"
        return 1
      fi
      local _cdb_out=""
      _cdb_out="$("$bin" create database benchmark --host http://127.0.0.1:8181 --token "$token" 2>&1)" || true
      if [[ -z "$_cdb_out" ]] || echo "$_cdb_out" | grep -qiE 'already exists|conflict|created|success|OK'; then
        # Empty stdout often means success for influxdb3 create database.
        log "cluster-init influxdb: database benchmark OK"
      elif "$bin" create database benchmark --host http://127.0.0.1:8181 --token "$token" >/dev/null 2>&1; then
        log "cluster-init influxdb: database benchmark OK"
      else
        # Probe: SHOW TABLES / query may 404 until created; treat "exists" as OK.
        if echo "$_cdb_out" | grep -qiE 'exists|duplicate'; then
          log "cluster-init influxdb: database benchmark already present"
        else
          log "cluster-init influxdb: CREATE DATABASE benchmark failed (${_cdb_out})"
          return 1
        fi
      fi
      ;;
    mysql)
      local sql i ready=0 empty_ok=0
      if ! mysql_client_bin mysql >/dev/null || ! mysql_client_bin mysqladmin >/dev/null; then
        log "cluster-init mysql: mysql/mysqladmin client not found"
        return 1
      fi
      log "cluster-init mysql: waiting for mysqld accept (socket via my.cnf)"
      for ((i = 0; i < 90; i++)); do
        if mysql_cli mysqladmin ping -uroot --silent >/dev/null 2>&1; then
          ready=1
          empty_ok=1
          break
        fi
        if mysql_cli mysqladmin ping -uroot -proot --silent >/dev/null 2>&1; then
          ready=1
          empty_ok=0
          break
        fi
        sleep 1
      done
      if [[ "$ready" -ne 1 ]]; then
        log "cluster-init mysql: not accepting connections after 90s (check socket in my.cnf)"
        return 1
      fi
      sql="CREATE USER IF NOT EXISTS 'root'@'%' IDENTIFIED BY 'root';
CREATE USER IF NOT EXISTS 'root'@'127.0.0.1' IDENTIFIED BY 'root';
CREATE USER IF NOT EXISTS 'root'@'10.110.105.75' IDENTIFIED BY 'root';
ALTER USER 'root'@'localhost' IDENTIFIED BY 'root';
ALTER USER 'root'@'%' IDENTIFIED BY 'root';
ALTER USER 'root'@'127.0.0.1' IDENTIFIED BY 'root';
ALTER USER 'root'@'10.110.105.75' IDENTIFIED BY 'root';
GRANT ALL PRIVILEGES ON *.* TO 'root'@'localhost' WITH GRANT OPTION;
GRANT ALL PRIVILEGES ON *.* TO 'root'@'%' WITH GRANT OPTION;
GRANT ALL PRIVILEGES ON *.* TO 'root'@'127.0.0.1' WITH GRANT OPTION;
GRANT ALL PRIVILEGES ON *.* TO 'root'@'10.110.105.75' WITH GRANT OPTION;
CREATE DATABASE IF NOT EXISTS test;
FLUSH PRIVILEGES;"
      if [[ "$empty_ok" -eq 1 ]]; then
        # Fresh initialize-insecure: empty password on unix_socket.
        if ! mysql_cli mysql -uroot -e "$sql"; then
          log "cluster-init mysql: grant via empty-password socket failed"
          return 1
        fi
      else
        if ! mysql_cli mysql -uroot -proot -e "$sql"; then
          log "cluster-init mysql: grant via root/root socket failed"
          return 1
        fi
      fi
      # Prove TCP auth (what DbenchHarness JDBC uses), not only unix_socket.
      if ! mysql_cli mysql -uroot -proot -h127.0.0.1 -P3306 -e "SELECT 1" >/dev/null; then
        log "cluster-init mysql: TCP 127.0.0.1 root/root failed"
        return 1
      fi
      if ! mysql_cli mysql -uroot -proot -h10.110.105.75 -P3306 -e "SELECT 1" >/dev/null; then
        log "cluster-init mysql: TCP 10.110.105.75 root/root failed (host ACL)"
        return 1
      fi
      log "cluster-init mysql: root@'%'/test OK (TCP verified)"
      ;;
    *)
      log "cluster-init: noop for ${db}"
      ;;
  esac
  return 0
}

known_db "$DB" || { log "unknown db '${DB}'"; exit 2; }

case "$ACTION" in
  stop-others) stop_others "$DB" ;;
  ensure-up) ensure_up "$DB" ;;
  wipe) wipe_db "$DB" ;;
  cluster-init) cluster_init_db "$DB" ;;
  verify) verify "$DB" "$ROLE" ;;
  verify-cgroup) verify_cgroup "$DB" ;;
  *)
    log "usage: $0 stop-others|ensure-up|wipe|cluster-init|verify|verify-cgroup <db> [primary|peer]"
    exit 2
    ;;
esac
