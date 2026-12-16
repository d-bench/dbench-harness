#!/usr/bin/env bash
# Bring lab databases back after a failed isolate round.
set +e
export DBENCH_CGROUP_PROFILE="${DBENCH_CGROUP_PROFILE:-medium-8c32g}"
HOST="$(hostname -I 2>/dev/null | awk '{print $1}')"
echo "=== restore $HOST ==="

link_env() {
  local db="$1" src="/data/fyx/dbench-harness/node.env.${db}"
  [[ -f "$src" ]] || return 0
  mkdir -p /data/fyx/dbench-harness/scripts/ha-node /data/fyx/dbench-harness/scripts/lab-start
  ln -sfn "$src" "/data/fyx/dbench-harness/node.env.${db}"
  ln -sfn "$src" "/data/fyx/dbench-harness/scripts/ha-node/node.env.${db}"
  ln -sfn "$src" "/data/fyx/dbench-harness/scripts/lab-start/node.env.${db}"
}

for db in kaiwudb tidb oceanbase cockroachdb yugabyte tdengine iotdb; do
  link_env "$db"
done

# TiDB systemd units
systemctl start pd-2379 2>/dev/null || systemctl start pd-2379.service 2>/dev/null || true
systemctl start tikv-20160 2>/dev/null || true
systemctl start tidb-4000 2>/dev/null || true

# Native start scripts when present
[[ -x /data/fyx/kaiwudb/start.sh ]] && bash /data/fyx/kaiwudb/start.sh >/tmp/kw-start.log 2>&1
[[ -x /data/fyx/cockroachdb/start.sh ]] && bash /data/fyx/cockroachdb/start.sh >/tmp/crdb-start.log 2>&1

# TDengine
systemctl start taosd 2>/dev/null || true
systemctl start taosadapter 2>/dev/null || true

# OceanBase observer
if [[ -f /data/fyx/oceanbase/dbench-harness-start-observer.sh ]]; then
  bash /data/fyx/oceanbase/dbench-harness-start-observer.sh >/tmp/ob-start.log 2>&1 || \
    bash /data/fyx/dbench-harness/oceanbase-recover.sh >/tmp/ob-rec.log 2>&1 || true
fi

# Yugabyte via lab-start if masters down
if ! pgrep -x yb-master >/dev/null 2>&1; then
  if [[ -f /data/fyx/dbench-harness/scripts/lab-start/yugabyte-start.sh ]]; then
    bash /data/fyx/dbench-harness/scripts/lab-start/yugabyte-start.sh >/tmp/yb-start.log 2>&1 || true
  elif [[ -f /data/fyx/dbench-harness/yugabyte-recover.sh ]]; then
    bash /data/fyx/dbench-harness/yugabyte-recover.sh >/tmp/yb-rec.log 2>&1 || true
  fi
fi

# IoTDB
IOTDB_HOME=""
for cand in /data/fyx/iotdb/iotdb /data/fyx/iotdb; do
  if [[ -x "$cand/sbin/start-datanode.sh" ]]; then
    IOTDB_HOME="$cand"
    break
  fi
done
if [[ -n "$IOTDB_HOME" ]]; then
  if ! pgrep -f 'org.apache.iotdb.confignode.service.ConfigNode' >/dev/null 2>&1; then
    bash "$IOTDB_HOME/sbin/start-confignode.sh" -d >/tmp/iotdb-cn.log 2>&1 || true
    sleep 5
  fi
  if ! pgrep -f 'org.apache.iotdb.db.service.DataNode' >/dev/null 2>&1; then
    bash "$IOTDB_HOME/sbin/start-datanode.sh" -d >/tmp/iotdb-dn.log 2>&1 || true
  fi
fi

# Single-node on .75
if [[ "$HOST" == "10.110.105.75" ]]; then
  systemctl start postgresql 2>/dev/null || true
  systemctl start mysql 2>/dev/null || true
  [[ -x /data/fyx/influxdb/start.sh ]] && bash /data/fyx/influxdb/start.sh >/tmp/influx-start.log 2>&1 || true
fi

sleep 3
echo "-- listeners --"
ss -lntp 2>/dev/null | grep -E ':(5432|3306|4000|2626|2636|2881|5433|6667|6041|8181|2379)\b' | head -40
echo "-- procs --"
pgrep -a -x kwbase cockroach tidb-server tikv-server pd-server observer taosd mysqld yb-master yb-tserver 2>/dev/null | head -40
pgrep -af 'iotdb|influxdb3|postgres' 2>/dev/null | grep -v pgrep | head -20
