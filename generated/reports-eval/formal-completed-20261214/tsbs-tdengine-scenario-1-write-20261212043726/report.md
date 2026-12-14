# Habench TSBS 时序负载报告：tsbs-tdengine-scenario-1-write

- **测试时间**：2026-12-12 12:39:04 +0800 ~ 2026-12-12 12:44:52 +0800
- **生成时间**：2026-12-12 12:44:57 +0800
- **UI**：[http://127.0.0.1:8080/#/experiment](http://127.0.0.1:8080/#/experiment)
- **实验 ID**：`tsbs-tdengine-scenario-1-write-20261212043726`
- **压测场景**：TSBS 时序写入（cpu-only）· 压力
- **run_id**：`tsbs-tdengine-scenario-1-write-20261212043726`
- **source_ref**：`/data/fyx/habench/generated/compare/tsbs-scenarios/tsbs-tdengine-scenario-1-write.yaml`
- **报告模板**：时序负载（TSBS · rows/s）
- **阶段**：已完成 (`COMPLETED`)
- **结论**：**通过（峰值 rows/s 181300.0，平均 rows/s 173497.6）**
- **说明**：主指标为 **TSBS 行吞吐（rows/s）**，不是 OLTP 事务 TPS；批量写时 SQL ops 常 ≪ rows/s。结论须写明 rows/s，勿与 Sysbench/TPC-C TPS 横比。本实验未启用一致性校验。

## 测试场景说明

本报告为 **TSBS 时序负载测试**（场景：TSBS 时序写入（cpu-only）· 压力）。useCase=cpu-only，本轮以 **写（load）** 为主。主指标是 **行吞吐 rows/s**（数据行/秒），**不是** OLTP 事务 TPS；批量写入时 SQL ops 常远小于 rows/s，不宜与 Sysbench/TPC-C 横比。

| 项 | 值 |
| --- | --- |
| 测试是什么 | 时序负载（TSBS；主指标 rows/s，非 OLTP 事务 TPS） |
| 场景标签 | TSBS 时序写入（cpu-only）· 压力 |
| 主要看什么 | TSBS 行吞吐 rows/s；附 JDBC SQL ops（常因批量写而 ≪ rows/s） |
| 测试时间 | 2026-12-12 12:39:04 +0800 ~ 2026-12-12 12:44:52 +0800 |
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
| PREPARING 阶段耗时 | 37.8 s（跳过灌数） |
| 初始化数据量 | scale=100 · 时间窗 2016-01-01T00:00:00Z → 2016-02-01T00:00:00Z · generate_data=True |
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
| server75 | 36.8 / 97.0 | 8 核 | 9.4 / 11.1 | 3.00 GB / 3.56 GB | 32.00 GB | 未超过 | 4.5 / 11.6 | 1.6 / 1.6 | 0 B/s · peak 0 B/s | 7.65 MB/s · peak 26.73 MB/s |
| server76 | 0.2 / 0.3 | 8 核 | 0.1 / 0.1 | 24.02 MB / 27.84 MB | 32.00 GB | 未超过 | 0.0 / 0.1 | 1.3 / 1.4 | 0 B/s · peak 0 B/s | 0 B/s · peak 0 B/s |
| worker77 | 0.1 / 0.1 | 8 核 | 0.1 / 0.1 | 18.62 MB / 20.38 MB | 32.00 GB | 未超过 | 0.0 / 0.1 | 1.2 / 1.2 | 0 B/s · peak 0 B/s | 0 B/s · peak 0 B/s |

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
| 平均 rows/s（窗口 · TSBS 行吞吐） | 173497.6 |
| 峰值 rows/s（窗口 max） | 181300.0 |
| 最低 rows/s（窗口 min） | 169000.0 |
| 采样点数 | 70 |
| 驱动 Total Ops | 26784000 |
| 驱动 Total errors | 0 |
| 驱动末次 rows/s（快照） | 173922.1 |

## 7. 发压端 SQL 指标

来源：Console **监控**页发压端统计（`driver.sql.*`），含客户端与网络时延；与库内 Console 监控互补，不替代服务端指标。

### 7.1 SQL ops / s

JDBC 成功执行的语句速率（次/秒）。**与 TSBS rows/s 不同**：批量写时常远小于 rows/s（一条 INSERT 可含多行）；勿把 SQL ops 当作行吞吐，也勿与 OLTP 事务 TPS 混淆。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| SQL ops / s（合计） | 1438.1 | 1790.4 | 1079.2 |
| SELECT ops / s | 0.0 | 0.0 | 0.0 |
| INSERT ops / s | 1438.1 | 1790.4 | 1079.2 |
| UPDATE ops / s | 0.0 | 0.0 | 0.0 |
| DELETE ops / s | 0.0 | 0.0 | 0.0 |

![SQL ops / s](./sql_ops.png)

### 7.2 SQL Byte Traffic

客户端估算流量速率（Bytes In ≈ SQL 文本，Bytes Out ≈ 结果集读取），单位按峰值自动换算。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| Bytes In | 6.38 MB/s | 7.94 MB/s | 4.79 MB/s |
| Bytes Out | 0 B/s | 0 B/s | 0 B/s |

![SQL Byte Traffic](./sql_bytes.png)

### 7.3 客户端延迟：SQL Max

采样窗口内发压端观测的 SQL 最大时延（ms），含 JDBC 与网络，非数据库服务端 P99。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| 客户端延迟 SQL Max (ms) | 86.6 | 129.1 | 46.0 |

![客户端延迟 SQL Max](./sql_latency.png)

### 7.4 语句统计（Top by 平均延迟）

| 类型 | 成功次数 | 失败 | 平均延迟 ms | 平均行数 | SQL |
| --- | --- | --- | --- | --- | --- |
| OTHER | 1 | 0 | 115.4 | 0.0 | `CREATE DATABASE IF NOT EXISTS benchmark KEEP ? PRECISION ?` |
| OTHER | 1 | 0 | 100.1 | 0.0 | `CREATE TABLE IF NOT EXISTS host_90 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 60.0 | 0.0 | `CREATE TABLE IF NOT EXISTS host_74 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 34.0 | 0.0 | `CREATE TABLE IF NOT EXISTS host_81 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 6.8 | 0.0 | `CREATE TABLE IF NOT EXISTS host_82 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 6.2 | 0.0 | `CREATE TABLE IF NOT EXISTS host_0 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 5.9 | 0.0 | `CREATE TABLE IF NOT EXISTS host_2 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 5.8 | 0.0 | `CREATE TABLE IF NOT EXISTS host_1 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 5.7 | 0.0 | `CREATE TABLE IF NOT EXISTS host_7 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 5.6 | 0.0 | `CREATE TABLE IF NOT EXISTS host_4 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 5.5 | 0.0 | `CREATE TABLE IF NOT EXISTS host_3 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 5.5 | 0.0 | `CREATE TABLE IF NOT EXISTS host_8 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 5.4 | 0.0 | `CREATE TABLE IF NOT EXISTS host_70 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 5.4 | 0.0 | `CREATE TABLE IF NOT EXISTS host_50 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 5.4 | 0.0 | `CREATE TABLE IF NOT EXISTS host_6 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 5.3 | 0.0 | `CREATE TABLE IF NOT EXISTS host_99 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 5.3 | 0.0 | `CREATE TABLE IF NOT EXISTS host_5 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 5.2 | 0.0 | `CREATE TABLE IF NOT EXISTS host_9 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,ser...` |
| OTHER | 1 | 0 | 5.2 | 0.0 | `CREATE TABLE IF NOT EXISTS host_80 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 5.1 | 0.0 | `CREATE TABLE IF NOT EXISTS host_10 USING cpu (hostname,region,datacenter,rack,os,arch,team,service,service_version,se...` |
| OTHER | 1 | 0 | 4.7 | 0.0 | `CREATE STABLE IF NOT EXISTS cpu (ts TIMESTAMP,usage_user BIGINT,usage_system BIGINT,usage_idle BIGINT,usage_nice BIGI...` |
| INSERT | 2679 | 0 | 4.6 | 100.0 | `INSERT INTO host_68 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,...` |
| INSERT | 2679 | 0 | 4.6 | 100.0 | `INSERT INTO host_45 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,...` |
| INSERT | 2679 | 0 | 4.6 | 100.0 | `INSERT INTO host_48 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,...` |
| INSERT | 2679 | 0 | 4.6 | 100.0 | `INSERT INTO host_32 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,...` |
| INSERT | 2679 | 0 | 4.6 | 100.0 | `INSERT INTO host_60 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,...` |
| INSERT | 2679 | 0 | 4.6 | 100.0 | `INSERT INTO host_43 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,...` |
| INSERT | 2678 | 0 | 4.6 | 100.0 | `INSERT INTO host_75 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,...` |
| INSERT | 2679 | 0 | 4.6 | 100.0 | `INSERT INTO host_50 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,...` |
| INSERT | 2679 | 0 | 4.6 | 100.0 | `INSERT INTO host_11 VALUES (?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,?)(?,?,?,?,?,?,?,?,?,?,...` |

共 200 条归一化语句；上表展示延迟最高的 30 条。

## 8. 实验时间线

压力测试**未注入真实故障**（无 Chaos / `noop` 合成路径）；下表已过滤 inject/degrade/recover/校验等 HA 合成阶段。

| 时间 (UTC+8) | 阶段 | 消息 |
| --- | --- | --- |
| 2026-12-12 12:37:26 +0800 | 已创建 | experiment created |
| 2026-12-12 12:37:26 +0800 | 准备中 | driver.prepare() |
| 2026-12-12 12:38:04 +0800 | 准备中 | host metrics collector started on 3 node(s) |
| 2026-12-12 12:38:04 +0800 | 预热 | starting load + governor |
| 2026-12-12 12:39:04 +0800 | 发压运行 | baseline window |
| 2026-12-12 12:44:22 +0800 | 发压运行 | chaos disabled, skipping fault phases |
| 2026-12-12 12:44:52 +0800 | 已完成 | experiment completed |

## 9. 附录

- 输入 URL：`http://127.0.0.1:8080/#/experiment`
- API 基址：`http://127.0.0.1:8080`
- 报告模板：`stress`
- UI build：`0.1.0-SNAPSHOT built 2026-09-18T06:00:41Z`
- standalone_ui：`True`

---

*由 habench-ha-report / generate_ha_report.py 自动生成。*
