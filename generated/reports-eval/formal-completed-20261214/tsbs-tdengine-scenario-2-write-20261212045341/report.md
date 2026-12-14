# Habench TSBS 时序负载报告：tsbs-tdengine-scenario-2-write

- **测试时间**：2026-12-12 12:56:27 +0800 ~ 2026-12-12 13:02:15 +0800
- **生成时间**：2026-12-12 13:02:21 +0800
- **UI**：[http://127.0.0.1:8080/#/experiment](http://127.0.0.1:8080/#/experiment)
- **实验 ID**：`tsbs-tdengine-scenario-2-write-20261212045341`
- **压测场景**：TSBS 时序写入（cpu-only）· 压力
- **run_id**：`tsbs-tdengine-scenario-2-write-20261212045341`
- **source_ref**：`/data/fyx/habench/generated/compare/tsbs-scenarios/tsbs-tdengine-scenario-2-write.yaml`
- **报告模板**：时序负载（TSBS · rows/s）
- **阶段**：已完成 (`COMPLETED`)
- **结论**：**通过（峰值 rows/s 176219.2，平均 rows/s 170327.8）**
- **说明**：主指标为 **TSBS 行吞吐（rows/s）**，不是 OLTP 事务 TPS；批量写时 SQL ops 常 ≪ rows/s。结论须写明 rows/s，勿与 Sysbench/TPC-C TPS 横比。本实验未启用一致性校验。

## 测试场景说明

本报告为 **TSBS 时序负载测试**（场景：TSBS 时序写入（cpu-only）· 压力）。useCase=cpu-only，本轮以 **写（load）** 为主。主指标是 **行吞吐 rows/s**（数据行/秒），**不是** OLTP 事务 TPS；批量写入时 SQL ops 常远小于 rows/s，不宜与 Sysbench/TPC-C 横比。

| 项 | 值 |
| --- | --- |
| 测试是什么 | 时序负载（TSBS；主指标 rows/s，非 OLTP 事务 TPS） |
| 场景标签 | TSBS 时序写入（cpu-only）· 压力 |
| 主要看什么 | TSBS 行吞吐 rows/s；附 JDBC SQL ops（常因批量写而 ≪ rows/s） |
| 测试时间 | 2026-12-12 12:56:27 +0800 ~ 2026-12-12 13:02:15 +0800 |
| 限速 | 关闭（满速） |
| 规模 / 时长 | tsbs workers=10 · warmup=60s · run=300s |
| 故障注入 | 无 |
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
| 发压并发 | 10 |
| 连接分配说明 | 发压并发合计 10，下表按节点均分。 |

| # | 名称 | 用户 | 主机:端口 | 连接数 |
| --- | --- | --- | --- | --- |
| 1 | db-n1 | root | — | 4 |
| 2 | db-n2 | root | — | 3 |
| 3 | db-n3 | root | — | 3 |

### 2.2 测试场景与发压配置

| 项 | 值 |
| --- | --- |
| 压测场景 | TSBS 时序写入（cpu-only）· 压力 |
| 测试类型 | 时序负载（TSBS；主指标 rows/s，非 OLTP 事务 TPS） |
| 限速 | 关闭（无限流 / 满速发压） |
| 发压 workers | 10 |
| TSBS target | TDengine |
| useCase | cpu-only |
| runQueries | 否 |
| 阶段时长 | load=0s · warmup=60s · run=300s |

### 2.3 初始化

| 项 | 值 |
| --- | --- |
| PREPARING 阶段耗时 | 1.77 min（跳过灌数） |
| 初始化数据量 | scale=4000 · 时间窗 2016-01-01T00:00:00Z → 2016-01-05T00:00:00Z · generate_data=True |
| 是否建表/灌数 | 否 / 跳过（已有数据） |

## 3. 数据库节点硬件配置

未采集节点硬件信息。

## 4. 主机资源使用（压测过程）

![CPU](./host_cpu.png)

![Memory](./host_mem.png)

![Cgroup memory](./host_cgroup_mem.png)

![Disk IO](./host_disk_io.png)

| 主机 | CPU avg/max % | CPU 配额 | 内存 avg/max % | 内存用量 avg/max | 内存上限 | 相对上限 | 整机 CPU avg/max % | 整机内存 avg/max % | 磁盘读 | 磁盘写 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| server75 | 94.0 / 95.9 | 8 核 | 14.6 / 26.0 | 4.66 GB / 8.31 GB | 32.00 GB | 未超过 | 11.3 / 11.5 | 1.6 / 1.6 | 0 B/s · peak 0 B/s | 19.43 MB/s · peak 27.48 MB/s |
| server76 | 0.2 / 0.3 | 8 核 | 0.1 / 0.1 | 25.36 MB / 27.93 MB | 32.00 GB | 未超过 | 0.0 / 0.1 | 1.3 / 1.4 | 0 B/s · peak 0 B/s | 0 B/s · peak 0 B/s |
| worker77 | 0.1 / 0.1 | 8 核 | 0.1 / 0.1 | 17.68 MB / 19.86 MB | 32.00 GB | 未超过 | 0.1 / 0.2 | 1.2 / 1.3 | 0 B/s · peak 0 B/s | 0 B/s · peak 0 B/s |

CPU 的 100% 是该节点 cgroup `cpu.max`（配额打满）。内存的 100% 是 `memory.max`，用量是本轮数据库叶子的 `memory.current`（含该组页缓存）。只有 `memory.current` 大于数字上限才记为超过。整机列仍是 `/proc/stat` 与 `/proc/meminfo`，不作为这两项目的总量。

## 5. 数据目录占用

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

## 6. 性能结果

> **指标口径**：主指标为 **TSBS 行吞吐（rows/s）**：写入/加载的数据行每秒，**不是** Sysbench/TPC-C 的事务 TPS。批量写入时 JDBC「SQL ops/s」常远小于 rows/s（一条 SQL 可带多行），二者不可直接等价。不宜与 OLTP 报告的 TPS 横比。

| 指标 | 值 |
| --- | --- |
| 平均 rows/s（窗口 · TSBS 行吞吐） | 170327.8 |
| 峰值 rows/s（窗口 max） | 176219.2 |
| 最低 rows/s（窗口 min） | 159984.0 |
| 采样点数 | 69 |
| 驱动 Total Ops | 68217000 |
| 驱动 Total errors | 0 |
| 驱动末次 rows/s（快照） | 170648.8 |

## 7. 发压端 SQL 指标

来源：Console **监控**页发压端统计（`driver.sql.*`），含客户端与网络时延；与库内 Console 监控互补，不替代服务端指标。

### 7.1 SQL ops / s

JDBC 成功执行的语句速率（次/秒）。**与 TSBS rows/s 不同**：批量写时常远小于 rows/s（一条 INSERT 可含多行）；勿把 SQL ops 当作行吞吐，也勿与 OLTP 事务 TPS 混淆。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| SQL ops / s（合计） | 1416.3 | 1777.0 | 906.2 |
| SELECT ops / s | 0.0 | 0.0 | 0.0 |
| INSERT ops / s | 1416.3 | 1777.0 | 906.2 |
| UPDATE ops / s | 0.0 | 0.0 | 0.0 |
| DELETE ops / s | 0.0 | 0.0 | 0.0 |

![SQL ops / s](./sql_ops.png)

### 7.2 SQL Byte Traffic

客户端估算流量速率（Bytes In ≈ SQL 文本，Bytes Out ≈ 结果集读取），单位按峰值自动换算。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| Bytes In | 6.48 MB/s | 8.02 MB/s | 4.63 MB/s |
| Bytes Out | 0 B/s | 0 B/s | 0 B/s |

![SQL Byte Traffic](./sql_bytes.png)

### 7.3 客户端延迟：SQL Max

采样窗口内发压端观测的 SQL 最大时延（ms），含 JDBC 与网络，非数据库服务端 P99。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| 客户端延迟 SQL Max (ms) | 100.6 | 235.3 | 48.6 |

![客户端延迟 SQL Max](./sql_latency.png)

### 7.4 语句统计（Top by 平均延迟）

| 类型 | 成功次数 | 失败 | 平均延迟 ms | 平均行数 | SQL |
| --- | --- | --- | --- | --- | --- |
| OTHER | 1 | 0 | 119.9 | 0.0 | `CREATE DATABASE IF NOT EXISTS benchmark KEEP ? PRECISION ?` |
| OTHER | 1 | 0 | 89.1 | 0.0 | `CREATE TABLE IF NOT EXISTS host_530 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,s...` |
| OTHER | 1 | 0 | 77.9 | 0.0 | `CREATE TABLE IF NOT EXISTS host_592 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,s...` |
| OTHER | 1 | 0 | 72.8 | 0.0 | `CREATE TABLE IF NOT EXISTS host_520 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,s...` |
| OTHER | 1 | 0 | 62.5 | 0.0 | `CREATE TABLE IF NOT EXISTS host_64 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 26.8 | 0.0 | `CREATE TABLE IF NOT EXISTS host_692 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,s...` |
| OTHER | 1 | 0 | 16.2 | 0.0 | `CREATE TABLE IF NOT EXISTS host_795 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,s...` |
| OTHER | 1 | 0 | 15.5 | 0.0 | `CREATE TABLE IF NOT EXISTS host_95 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 7.5 | 0.0 | `CREATE TABLE IF NOT EXISTS host_443 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,s...` |
| INSERT | 346 | 0 | 7.4 | 99.9 | `INSERT INTO host_599 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?...` |
| OTHER | 1 | 0 | 7.4 | 0.0 | `CREATE TABLE IF NOT EXISTS host_61 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| INSERT | 346 | 0 | 7.4 | 99.9 | `INSERT INTO host_592 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?...` |
| INSERT | 346 | 0 | 7.3 | 99.9 | `INSERT INTO host_593 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?...` |
| INSERT | 346 | 0 | 7.2 | 99.8 | `INSERT INTO host_589 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?...` |
| OTHER | 1 | 0 | 7.0 | 0.0 | `CREATE TABLE IF NOT EXISTS host_60 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| INSERT | 346 | 0 | 7.0 | 99.8 | `INSERT INTO host_583 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?...` |
| INSERT | 346 | 0 | 7.0 | 99.8 | `INSERT INTO host_580 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?...` |
| INSERT | 346 | 0 | 7.0 | 99.8 | `INSERT INTO host_584 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?...` |
| INSERT | 346 | 0 | 6.8 | 99.8 | `INSERT INTO host_569 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?...` |
| OTHER | 1 | 0 | 6.8 | 0.0 | `CREATE TABLE IF NOT EXISTS host_0 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| INSERT | 346 | 0 | 6.5 | 99.8 | `INSERT INTO host_586 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?...` |
| OTHER | 1 | 0 | 6.5 | 0.0 | `CREATE TABLE IF NOT EXISTS host_442 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,s...` |
| OTHER | 1 | 0 | 6.2 | 0.0 | `CREATE TABLE IF NOT EXISTS host_593 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,s...` |
| INSERT | 346 | 0 | 6.1 | 99.9 | `INSERT INTO host_73 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,...` |
| OTHER | 1 | 0 | 6.0 | 0.0 | `CREATE TABLE IF NOT EXISTS host_1 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| INSERT | 346 | 0 | 6.0 | 99.9 | `INSERT INTO host_452 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?...` |
| OTHER | 1 | 0 | 6.0 | 0.0 | `CREATE TABLE IF NOT EXISTS host_591 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,s...` |
| INSERT | 346 | 0 | 5.9 | 99.9 | `INSERT INTO host_458 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?...` |
| INSERT | 346 | 0 | 5.9 | 99.9 | `INSERT INTO host_595 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?...` |
| INSERT | 346 | 0 | 5.9 | 99.9 | `INSERT INTO host_296 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?...` |

共 200 条归一化语句；上表展示延迟最高的 30 条。

## 8. 实验时间线

压力测试**未注入真实故障**（无 Chaos / `noop` 合成路径）；下表已过滤 inject/degrade/recover/校验等 HA 合成阶段。

| 时间 (UTC+8) | 阶段 | 消息 |
| --- | --- | --- |
| 2026-12-12 12:53:41 +0800 | 已创建 | experiment created |
| 2026-12-12 12:53:41 +0800 | 准备中 | driver.prepare() |
| 2026-12-12 12:55:27 +0800 | 准备中 | host metrics collector started on 3 node(s) |
| 2026-12-12 12:55:27 +0800 | 预热 | starting load + governor |
| 2026-12-12 12:56:27 +0800 | 发压运行 | baseline window |
| 2026-12-12 13:01:45 +0800 | 发压运行 | chaos disabled, skipping fault phases |
| 2026-12-12 13:02:15 +0800 | 已完成 | experiment completed |

## 9. 附录

- 输入 URL：`http://127.0.0.1:8080/#/experiment`
- API 基址：`http://127.0.0.1:8080`
- 报告模板：`stress`
- UI build：`0.1.0-SNAPSHOT built 2026-09-18T06:00:41Z`
- standalone_ui：`True`

---

*由 habench-ha-report / generate_ha_report.py 自动生成。*
