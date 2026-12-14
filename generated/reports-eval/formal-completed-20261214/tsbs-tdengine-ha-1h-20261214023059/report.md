# Habench TSBS 时序负载报告：tsbs-tdengine-ha-1h

- **测试时间**：2026-12-14 10:33:02 +0800 ~ 2026-12-14 11:31:54 +0800
- **生成时间**：2026-12-14 11:32:01 +0800
- **UI**：[http://127.0.0.1:8080/#/experiment](http://127.0.0.1:8080/#/experiment)
- **实验 ID**：`tsbs-tdengine-ha-1h-20261214023059`
- **压测场景**：TSBS 时序写入（cpu-only）· 稳态/HA
- **run_id**：`tsbs-tdengine-ha-1h-20261214023059`
- **source_ref**：`/data/fyx/habench/generated/compare/a8-ha-1h/tsbs-tdengine-ha-1h.yaml`
- **报告模板**：时序负载（TSBS · rows/s）
- **阶段**：已完成 (`COMPLETED`)
- **结论**：**通过（峰值 rows/s 10597.9，平均 rows/s 9950.9）**
- **说明**：主指标为 **TSBS 行吞吐（rows/s）**，不是 OLTP 事务 TPS；批量写时 SQL ops 常 ≪ rows/s。结论须写明 rows/s，勿与 Sysbench/TPC-C TPS 横比。一致性/快照校验已启用，仅作参考。

## 测试场景说明

本报告为 **TSBS 时序负载测试**（场景：TSBS 时序写入（cpu-only）· 稳态/HA）。useCase=cpu-only，本轮以 **写（load）** 为主。主指标是 **行吞吐 rows/s**（数据行/秒），**不是** OLTP 事务 TPS；批量写入时 SQL ops 常远小于 rows/s，不宜与 Sysbench/TPC-C 横比。

| 项 | 值 |
| --- | --- |
| 测试是什么 | 时序负载（TSBS；主指标 rows/s，非 OLTP 事务 TPS） |
| 场景标签 | TSBS 时序写入（cpu-only）· 稳态/HA |
| 主要看什么 | TSBS 行吞吐 rows/s；附 JDBC SQL ops（常因批量写而 ≪ rows/s） |
| 测试时间 | 2026-12-14 10:33:02 +0800 ~ 2026-12-14 11:31:54 +0800 |
| 限速 | 开启 · targetTps=10000 |
| 规模 / 时长 | tsbs workers=8 · warmup=120s · run=0s |
| 故障注入 | 已启用 |
| 报告模板 | 时序负载（TSBS · rows/s） |

> 详细发压参数见下文「2.2 测试场景与发压配置」。**测试时间**为实验实际起止，不是报告生成时间。

## 1. 发压时序图

![行吞吐时序（rows/s）](./report_tps.png)

## 2. 测试数据库

| 项 | 值 |
| --- | --- |
| 数据库名称 | TDengine |
| 数据库版本 | TDengine 3.3.6.13 |
| 版本来源 | 实验室矩阵默认（本次未采集到 SSH 版本；见 DB-VERSIONS-AND-CONFIG.md） |
| 连接策略 | failover |
| JDBC / 连接 URL | `jdbc:TAOS-RS://10.110.105.75:6042/` |
| JDBC 驱动（Maven） | `com.taosdata.jdbc:taos-jdbcdriver:3.2.11` |
| JDBC 驱动类 | `com.taosdata.jdbc.rs.RestfulDriver` |
| 协议 | jdbc:TAOS-RS |

### 2.1 测试连接

| 项 | 值 |
| --- | --- |
| JDBC 节点数 | 3 |
| 连接地址（主机:端口） | — |
| 发压并发 | 8 |
| 连接分配说明 | 发压并发合计 8，下表按节点均分。 |

| # | 名称 | 用户 | 主机:端口 | 连接数 |
| --- | --- | --- | --- | --- |
| 1 | db-n1 | root | — | 3 |
| 2 | db-n2 | root | — | 3 |
| 3 | db-n3 | root | — | 2 |

### 2.2 测试场景与发压配置

| 项 | 值 |
| --- | --- |
| 压测场景 | TSBS 时序写入（cpu-only）· 稳态/HA |
| 测试类型 | 时序负载（TSBS；主指标 rows/s，非 OLTP 事务 TPS） |
| Chaos / HA | 启用 |
| Insert HA 对账 | 是 |
| 限制 TPS（governor） | 10000.0 |
| 发压 workers | 8 |
| TSBS target | TDengine |
| useCase | cpu-only |
| runQueries | 否 |
| 阶段时长 | load=3600s · warmup=120s · run=0s |

### 2.3 初始化

| 项 | 值 |
| --- | --- |
| PREPARING 阶段耗时 | 3.1 s（跳过灌数，仅检查已有 schema） |
| 初始化数据量 | scale=100 · 时间窗 2016-01-01T00:00:00Z → 2016-01-02T00:00:00Z · generate_data=True |
| 是否建表/灌数 | 否 / 跳过（已有数据） |

## 3. 启动 / 重启命令

### 节点 `10.110.105.75`

**重启 / recoverCommand**：

```bash
bash /data/fyx/habenchmark/tdengine-recover.sh
```

### 节点 `10.110.105.76`

**重启 / recoverCommand**：

```bash
bash /data/fyx/habenchmark/tdengine-recover.sh
```

### 节点 `10.110.105.77`

**重启 / recoverCommand**：

```bash
bash /data/fyx/habenchmark/tdengine-recover.sh
```

## 4. 数据库节点硬件配置

| 主机 | CPU | 内存 | 磁盘 | 内核 |
| --- | --- | --- | --- | --- |
| 10.110.105.75 | 96C Intel(R) Xeon(R) Gold 5318Y CPU @ 2.10GHz | 755Gi total / 12Gi used | sda 447.1G rota=0 SAMSUNG; sdb 447.1G rota=0 SAMSUNG; sdc 894.3G rota=0 Micron_5300_MTFD; sdd 7.3T rota=1 HGST; sde 3.6T rota=1 TOSHIBA; sdf 7.3T rota=1 HGST; sdg 7.3T rota=1 HGST; sdh 7.3T rota=1 HGST; | Linux 6.8.0-86-generic x86_64 |
| 10.110.105.76 | 96C Intel(R) Xeon(R) Gold 5318Y CPU @ 2.10GHz | 755Gi total / 10Gi used | sda 894.3G rota=0 INTEL; sdb 894.3G rota=0 Micron_5300_MTFD; sdc 3.6T rota=1 ST4000NM000A-2HZ; sdd 447.1G rota=0 LOGICAL; | Linux 6.8.0-107-generic x86_64 |
| 10.110.105.77 | 64C Intel(R) Xeon(R) Gold 5218 CPU @ 2.30GHz | 754Gi total / 9.1Gi used | sda 1.7T rota=0 INTEL; sdb 3.6T rota=1 ST4000NM000A-2HZ; sdc 447.1G rota=0 LOGICAL; | Linux 6.8.0-100-generic x86_64 |

<details><summary>采集原文</summary>

**10.110.105.75**

```
CPU_COUNT=96
MODEL=Intel(R) Xeon(R) Gold 5318Y CPU @ 2.10GHz
MEM=755Gi total / 12Gi used
DISK=sda 447.1G rota=0 SAMSUNG; sdb 447.1G rota=0 SAMSUNG; sdc 894.3G rota=0 Micron_5300_MTFD; sdd 7.3T rota=1 HGST; sde 3.6T rota=1 TOSHIBA; sdf 7.3T rota=1 HGST; sdg 7.3T rota=1 HGST; sdh 7.3T rota=1 HGST;
UNAME=Linux 6.8.0-86-generic x86_64
```

**10.110.105.76**

```
CPU_COUNT=96
MODEL=Intel(R) Xeon(R) Gold 5318Y CPU @ 2.10GHz
MEM=755Gi total / 10Gi used
DISK=sda 894.3G rota=0 INTEL; sdb 894.3G rota=0 Micron_5300_MTFD; sdc 3.6T rota=1 ST4000NM000A-2HZ; sdd 447.1G rota=0 LOGICAL;
UNAME=Linux 6.8.0-107-generic x86_64
```

**10.110.105.77**

```
CPU_COUNT=64
MODEL=Intel(R) Xeon(R) Gold 5218 CPU @ 2.30GHz
MEM=754Gi total / 9.1Gi used
DISK=sda 1.7T rota=0 INTEL; sdb 3.6T rota=1 ST4000NM000A-2HZ; sdc 447.1G rota=0 LOGICAL;
UNAME=Linux 6.8.0-100-generic x86_64
```

</details>

## 5. 主机资源使用（压测过程）

![CPU](./host_cpu.png)

![Memory](./host_mem.png)

![Cgroup memory](./host_cgroup_mem.png)

![Disk IO](./host_disk_io.png)

| 主机 | CPU avg/max % | CPU 配额 | 内存 avg/max % | 内存用量 avg/max | 内存上限 | 相对上限 | 整机 CPU avg/max % | 整机内存 avg/max % | 磁盘读 | 磁盘写 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| server75 | 5.1 / 6.8 | 8 核 | 11.0 / 17.0 | 3.52 GB / 5.44 GB | 32.00 GB | 未超过 | 0.7 / 1.1 | 1.6 / 1.6 | 3 B/s · peak 272 B/s | 1.12 MB/s · peak 2.89 MB/s |
| server76 | 0.1 / 0.3 | 8 核 | 0.1 / 0.1 | 31.84 MB / 36.06 MB | 32.00 GB | 未超过 | 0.0 / 0.2 | 1.4 / 1.4 | 0 B/s · peak 0 B/s | 46 B/s · peak 6.91 KB/s |
| worker77 | 0.0 / 0.1 | 8 核 | 0.1 / 0.1 | 23.59 MB / 26.88 MB | 32.00 GB | 未超过 | 0.0 / 0.4 | 1.2 / 1.3 | 0 B/s · peak 0 B/s | 49 B/s · peak 3.99 KB/s |

CPU 的 100% 是该节点 cgroup `cpu.max`（配额打满）。内存的 100% 是 `memory.max`，用量是本轮数据库叶子的 `memory.current`（含该组页缓存）。只有 `memory.current` 大于数字上限才记为超过。整机列仍是 `/proc/stat` 与 `/proc/meminfo`，不作为这两项目的总量。

## 6. 数据目录占用

- **数据路径**：`/data/fyx/ssd/tdengine`
- **压缩算法（注册表）**：lz4, zlib
- **初始目录大小**（prepare/drop 之后）：0 B
- **结束目录大小**：0 B
- **目录增长**（结束 − 初始）：0 B
- **压缩比**：不适用（当前负载为 `non-insert`；非纯 insert 场景不计算压缩比，仅给出目录使用情况）

| 主机 | 初始目录 | 结束目录 | 目录增长 | 数据盘 |
| --- | --- | --- | --- | --- |
| server75 | 0 B | 0 B | 0 B | sdc |
| server76 | 0 B | 0 B | 0 B | dm-0 |
| worker77 | 0 B | 0 B | 0 B | dm-1 |

## 7. 性能结果

> **指标口径**：主指标为 **TSBS 行吞吐（rows/s）**：写入/加载的数据行每秒，**不是** Sysbench/TPC-C 的事务 TPS。批量写入时 JDBC「SQL ops/s」常远小于 rows/s（一条 SQL 可带多行），二者不可直接等价。不宜与 OLTP 报告的 TPS 横比。

| 指标 | 值 |
| --- | --- |
| 平均 rows/s（窗口 · TSBS 行吞吐） | 9950.9 |
| 峰值 rows/s（窗口 max） | 10597.9 |
| 最低 rows/s（窗口 min） | 251.1 |
| 采样点数 | 706 |
| 驱动 Total Ops | 35224000 |
| 驱动 Total errors | 0 |
| 驱动末次 rows/s（快照） | 9647.8 |

## 8. 发压端 SQL 指标

来源：Console **监控**页发压端统计（`driver.sql.*`），含客户端与网络时延；与库内 Console 监控互补，不替代服务端指标。

### 8.1 SQL ops / s

JDBC 成功执行的语句速率（次/秒）。**与 TSBS rows/s 不同**：批量写时常远小于 rows/s（一条 INSERT 可含多行）；勿把 SQL ops 当作行吞吐，也勿与 OLTP 事务 TPS 混淆。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| SQL ops / s（合计） | 67.8 | 83.6 | 4.0 |
| SELECT ops / s | 0.0 | 0.0 | 0.0 |
| INSERT ops / s | 67.8 | 83.6 | 4.0 |
| UPDATE ops / s | 0.0 | 0.0 | 0.0 |
| DELETE ops / s | 0.0 | 0.0 | 0.0 |

![SQL ops / s](./sql_ops.png)

### 8.2 SQL Byte Traffic

客户端估算流量速率（Bytes In ≈ SQL 文本，Bytes Out ≈ 结果集读取），单位按峰值自动换算。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| Bytes In | 377.8 KB/s | 458.5 KB/s | 22.0 KB/s |
| Bytes Out | 0 B/s | 0 B/s | 0 B/s |

![SQL Byte Traffic](./sql_bytes.png)

### 8.3 客户端延迟：SQL Max

采样窗口内发压端观测的 SQL 最大时延（ms），含 JDBC 与网络，非数据库服务端 P99。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| 客户端延迟 SQL Max (ms) | 5.0 | 25.0 | 0.9 |

![客户端延迟 SQL Max](./sql_latency.png)

### 8.4 语句统计（Top by 平均延迟）

| 类型 | 成功次数 | 失败 | 平均延迟 ms | 平均行数 | SQL |
| --- | --- | --- | --- | --- | --- |
| OTHER | 1 | 0 | 119.0 | 0.0 | `CREATE DATABASE IF NOT EXISTS benchmark KEEP ? PRECISION ?` |
| OTHER | 1 | 0 | 7.6 | 0.0 | `CREATE TABLE IF NOT EXISTS host_32 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 5.6 | 0.0 | `CREATE TABLE IF NOT EXISTS host_6 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 5.6 | 0.0 | `CREATE TABLE IF NOT EXISTS host_0 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 5.3 | 0.0 | `CREATE TABLE IF NOT EXISTS host_16 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 5.3 | 0.0 | `CREATE TABLE IF NOT EXISTS host_5 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 5.2 | 0.0 | `CREATE TABLE IF NOT EXISTS host_4 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 5.1 | 0.0 | `CREATE TABLE IF NOT EXISTS host_96 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 5.0 | 0.0 | `CREATE TABLE IF NOT EXISTS host_7 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 4.8 | 0.0 | `CREATE TABLE IF NOT EXISTS host_1 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 4.7 | 0.0 | `CREATE TABLE IF NOT EXISTS host_2 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 4.6 | 0.0 | `CREATE TABLE IF NOT EXISTS host_3 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 4.6 | 0.0 | `CREATE TABLE IF NOT EXISTS host_48 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 4.5 | 0.0 | `CREATE TABLE IF NOT EXISTS host_8 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 4.4 | 0.0 | `CREATE STABLE IF NOT EXISTS cpu (ts TIMESTAMP,usage_user BIGINT,usage_system BIGINT,usage_idle BIGINT,usage_nice BIGI...` |
| INSERT | 1400 | 0 | 4.2 | 246.9 | `INSERT INTO host_98 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,...` |
| INSERT | 1400 | 0 | 4.2 | 246.9 | `INSERT INTO host_97 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,...` |
| INSERT | 1400 | 0 | 4.1 | 246.9 | `INSERT INTO host_99 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,...` |
| INSERT | 1400 | 0 | 4.1 | 246.9 | `INSERT INTO host_96 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,...` |
| OTHER | 1 | 0 | 4.0 | 0.0 | `CREATE TABLE IF NOT EXISTS host_24 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 4.0 | 0.0 | `CREATE TABLE IF NOT EXISTS host_88 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 4.0 | 0.0 | `CREATE TABLE IF NOT EXISTS host_9 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 3.9 | 0.0 | `CREATE TABLE IF NOT EXISTS host_18 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 3.9 | 0.0 | `CREATE TABLE IF NOT EXISTS host_33 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 3.9 | 0.0 | `CREATE TABLE IF NOT EXISTS host_40 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 3.8 | 0.0 | `CREATE TABLE IF NOT EXISTS host_34 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 3.8 | 0.0 | `CREATE TABLE IF NOT EXISTS host_25 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 3.8 | 0.0 | `CREATE TABLE IF NOT EXISTS host_17 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 3.7 | 0.0 | `CREATE TABLE IF NOT EXISTS host_85 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 3.7 | 0.0 | `CREATE TABLE IF NOT EXISTS host_10 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |

共 200 条归一化语句；上表展示延迟最高的 30 条。

## 9. Chaos

| 项 | 值 |
| --- | --- |
| 模式 | chaosblade |
| 场景 | kill-db-process |
| 目标主机 | — |
| UID | ssh-inject-1a27290d4ec |
| 已销毁 | 是 |
| 命令 | `[root@10.110.105.77] ssh-inject: bash /data/fyx/habenchmark/tdengine-inject.sh` |
| 注入消息 | chaosblade uid=ssh-inject-1a27290d4ec |
| 周期间隔 (s) | 900 |

## 10. Insert HA 对账

期望行数 = baseline + accounted_inserts；delta = actual − expected。

| 表 | Baseline | 记账 INSERT | 期望 | 实际 Post | Δ |
| --- | --- | --- | --- | --- | --- |
| fault-cycle-1 | 10323000 | 9241000 | 19564000 | 19564000 | 0 |
| fault-cycle-2 | 28655000 | 6564000 | 35219000 | 35219000 | 0 |

**校验消息**：per-fault RPO verify passed (2 cycle(s))

## 11. 实验时间线

| 时间 (UTC+8) | 阶段 | 消息 |
| --- | --- | --- |
| 2026-12-14 10:30:59 +0800 | 已创建 | experiment created |
| 2026-12-14 10:30:59 +0800 | 准备中 | driver.prepare() |
| 2026-12-14 10:31:02 +0800 | 准备中 | host metrics collector started on 3 node(s) |
| 2026-12-14 10:31:02 +0800 | 预热 | starting load + governor |
| 2026-12-14 10:33:02 +0800 | 稳态基线 | timed load steady window |
| 2026-12-14 10:33:02 +0800 | 稳态基线 | insert HA per-fault RPO (short window at each inject; skip full-run accounting) |
| 2026-12-14 10:33:20 +0800 | 稳态基线 | steady TPS baseline=9938.2 |
| 2026-12-14 10:48:20 +0800 | 故障注入 | cycle 1: insert HA continuous load during fault (no pre-fault quiesce) |
| 2026-12-14 10:48:55 +0800 | 故障注入 | cycle 1: per-fault RPO window opened |
| 2026-12-14 10:48:55 +0800 | 故障注入 | cycle 1: wait 900s, injecting |
| 2026-12-14 10:48:57 +0800 | 故障注入 | cycle 1 fault injected scenario=kill-db-process chaosblade uid=ssh-inject-1a272740cc1 uid=ssh-inject-1a272740cc1 host=root@10.110.105.76 |
| 2026-12-14 10:48:57 +0800 | 恢复中 | cycle 1: measuring failover RTO (TPS recovery) |
| 2026-12-14 10:49:45 +0800 | 恢复中 | cycle 1 failover RTO=50051ms (TPS recovered to steady band) |
| 2026-12-14 10:49:45 +0800 | 恢复中 | cycle 1: holding fault 850s more (total 900s down) before recover |
| 2026-12-14 11:03:55 +0800 | 恢复中 | cycle 1: recovering node after fault hold |
| 2026-12-14 11:03:57 +0800 | 恢复中 | cycle 1 node restart duration=1419ms (recover→live) |
| 2026-12-14 11:04:47 +0800 | 恢复中 | cycle 1 per-fault RPO missing=0 absDelta=0 accounted=9241000 |
| 2026-12-14 11:19:47 +0800 | 故障注入 | cycle 2: insert HA continuous load during fault (no pre-fault quiesce) |
| 2026-12-14 11:20:22 +0800 | 故障注入 | cycle 2: per-fault RPO window opened |
| 2026-12-14 11:20:22 +0800 | 故障注入 | cycle 2: wait 900s, injecting |
| 2026-12-14 11:20:24 +0800 | 故障注入 | cycle 2 fault injected scenario=kill-db-process chaosblade uid=ssh-inject-1a27290d4ec uid=ssh-inject-1a27290d4ec host=root@10.110.105.77 |
| 2026-12-14 11:20:24 +0800 | 恢复中 | cycle 2: measuring failover RTO (TPS recovery) |
| 2026-12-14 11:21:12 +0800 | 恢复中 | cycle 2 failover RTO=49656ms (TPS recovered to steady band) |
| 2026-12-14 11:21:12 +0800 | 恢复中 | cycle 2: holding fault 591s more (total 900s down) before recover |
| 2026-12-14 11:31:02 +0800 | 恢复中 | cycle 2: recovering node after fault hold (deadline reached) |
| 2026-12-14 11:31:03 +0800 | 恢复中 | cycle 2 node restart duration=1239ms (recover→live) |
| 2026-12-14 11:31:53 +0800 | 恢复中 | cycle 2 per-fault RPO missing=0 absDelta=0 accounted=6564000 |
| 2026-12-14 11:31:53 +0800 | 恢复后稳态 | chaos cycles complete (2 round(s)) |
| 2026-12-14 11:31:53 +0800 | 恢复后稳态 | per-fault RPO captured per cycle; skip full-run post snapshot |
| 2026-12-14 11:31:53 +0800 | 恢复后稳态 | stopping sustained TSBS load after timed window |
| 2026-12-14 11:31:53 +0800 | 一致性验证（RPO 会计） | consistency + RPO/RTO |
| 2026-12-14 11:31:54 +0800 | 已完成 | experiment completed |

## 12. 附录

- 输入 URL：`http://127.0.0.1:8080/#/experiment`
- API 基址：`http://127.0.0.1:8080`
- 报告模板：`steady/ha`
- UI build：`0.1.0-SNAPSHOT built 2026-09-18T06:00:41Z`
- standalone_ui：`True`

---

*由 habench-ha-report / generate_ha_report.py 自动生成。*
