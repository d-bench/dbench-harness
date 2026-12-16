# Habench 压力性能测试报告：tpcc-tidb-wh100-stress-1h

- **测试时间**：2026-12-14 17:24:15 +0800 ~ 2026-12-14 18:22:33 +0800
- **生成时间**：2026-12-14 18:22:43 +0800
- **UI**：[http://127.0.0.1:8080/#/experiment](http://127.0.0.1:8080/#/experiment)
- **实验 ID**：`tpcc-tidb-wh100-stress-1h-20261214080112`
- **压测场景**：TPC-C · 压力 · wh=100
- **run_id**：`tpcc-tidb-wh100-stress-1h-20261214080112`
- **source_ref**：`/data/fyx/habench/generated/compare/tpcc/tpcc-tidb-wh100-stress-1h.yaml`
- **报告模板**：压力测试（stress）
- **阶段**：已完成 (`COMPLETED`)
- **结论**：**通过（平均 TPS 315.8，tpmC 8302）**
- **说明**：不限速满速发压；结论须写明 TPS。本实验未启用一致性校验。

## 测试场景说明

本报告为 **TPC-C 类订单混合负载压力测试**（场景：TPC-C · 压力 · wh=100）。在 warehouses=100 规模下不限速满速发压，主要观察 **仅成功事务吞吐（TPS）与 New-Order tpmC**，并统计失败事务数/失败率；非 TPC 官方审计成绩。

| 项 | 值 |
| --- | --- |
| 测试是什么 | 压力测试（不限速，测极限吞吐） |
| 场景标签 | TPC-C · 压力 · wh=100 |
| 主要看什么 | 仅成功 TPS（及 TPC-C 时的仅成功 tpmC）；附失败数/失败率 |
| 测试时间 | 2026-12-14 17:24:15 +0800 ~ 2026-12-14 18:22:33 +0800 |
| 限速 | 关闭（满速） |
| 规模 / 时长 | sutThreads=80 · warehouses=100 · warmup=120s · run=3450s |
| 故障注入 | 无 |
| 报告模板 | 压力测试（stress） |

> 详细发压参数见下文「2.2 测试场景与发压配置」。**测试时间**为实验实际起止，不是报告生成时间。

## 1. 发压时序图

![TPS 时序](./report_tps.png)

![tpmC 时序](./report_tpmc.png)

## 2. 测试数据库

| 项 | 值 |
| --- | --- |
| 数据库名称 | TiDB |
| 数据库版本 | TiDB-v8.5.0 |
| 版本来源 | SSH/探针采集 |
| 连接策略 | round-robin |
| JDBC / 连接 URL | `jdbc:mysql://10.110.105.75:4000/test?useSSL=false&allowPublicKeyRetrieval=true&useServerPrepStmts=true&cachePrepStmts=true&prepStmtCacheSize=256&prepStmtCacheSqlLimit=2048&rewriteBatchedStatements=true&tcpKeepAlive=true&connectTimeout=2000&socketTimeout=120000` |
| JDBC 驱动（Maven） | `mysql:mysql-connector-java:8.0.23` |
| JDBC 驱动类 | `com.mysql.cj.jdbc.Driver` |
| 协议 | jdbc:mysql |

### 2.1 测试连接

| 项 | 值 |
| --- | --- |
| JDBC 节点数 | 3 |
| 连接地址（主机:端口） | 10.110.105.75:4000, 10.110.105.76:4000, 10.110.105.77:4000 |
| 发压并发 | sutThreads=80 |
| 连接分配说明 | 发压并发合计 80，下表按节点均分。 |

| # | 名称 | 用户 | 主机:端口 | 连接数 |
| --- | --- | --- | --- | --- |
| 1 | db-n1 | root | 10.110.105.75:4000 | 27 |
| 2 | db-n2 | root | 10.110.105.76:4000 | 27 |
| 3 | db-n3 | root | 10.110.105.77:4000 | 26 |

### 2.2 测试场景与发压配置

| 项 | 值 |
| --- | --- |
| 压测场景 | TPC-C · 压力 · wh=100 |
| 测试类型 | 压力测试（不限速，测极限吞吐） |
| 限速 | 关闭（无限流 / 满速发压） |
| propertiesFile | ../../generated/compare/tpcc/props.tidb.wh100.stress |
| prepareSchema | 是 |
| warehouses | 100 |
| 发压并发 | sutThreads=80=80 |
| 阶段时长 | load=0s · warmup=120s · run=3450s |

### 2.3 初始化

| 项 | 值 |
| --- | --- |
| PREPARING 阶段耗时 | 82.02 min（含建表/灌数） |
| 初始化数据量 | **100** 仓（TPC-C warehouses） |
| 是否建表/灌数 | prepareSchema=true |

## 3. 数据库节点硬件配置

| 主机 | CPU | 内存 | 磁盘 | 内核 |
| --- | --- | --- | --- | --- |
| 10.110.105.75 | 96C Intel(R) Xeon(R) Gold 5318Y CPU @ 2.10GHz | 755Gi total / 41Gi used | sda 447.1G rota=0 SAMSUNG; sdb 447.1G rota=0 SAMSUNG; sdc 894.3G rota=0 Micron_5300_MTFD; sdd 7.3T rota=1 HGST; sde 3.6T rota=1 TOSHIBA; sdf 7.3T rota=1 HGST; sdg 7.3T rota=1 HGST; sdh 7.3T rota=1 HGST; | Linux 6.8.0-86-generic x86_64 |
| 10.110.105.76 | 96C Intel(R) Xeon(R) Gold 5318Y CPU @ 2.10GHz | 755Gi total / 33Gi used | sda 894.3G rota=0 INTEL; sdb 894.3G rota=0 Micron_5300_MTFD; sdc 3.6T rota=1 ST4000NM000A-2HZ; sdd 447.1G rota=0 LOGICAL; | Linux 6.8.0-107-generic x86_64 |
| 10.110.105.77 | 64C Intel(R) Xeon(R) Gold 5218 CPU @ 2.30GHz | 754Gi total / 44Gi used | sda 1.7T rota=0 INTEL; sdb 3.6T rota=1 ST4000NM000A-2HZ; sdc 447.1G rota=0 LOGICAL; | Linux 6.8.0-100-generic x86_64 |

<details><summary>采集原文</summary>

**10.110.105.75**

```
CPU_COUNT=96
MODEL=Intel(R) Xeon(R) Gold 5318Y CPU @ 2.10GHz
MEM=755Gi total / 41Gi used
DISK=sda 447.1G rota=0 SAMSUNG; sdb 447.1G rota=0 SAMSUNG; sdc 894.3G rota=0 Micron_5300_MTFD; sdd 7.3T rota=1 HGST; sde 3.6T rota=1 TOSHIBA; sdf 7.3T rota=1 HGST; sdg 7.3T rota=1 HGST; sdh 7.3T rota=1 HGST;
UNAME=Linux 6.8.0-86-generic x86_64
```

**10.110.105.76**

```
CPU_COUNT=96
MODEL=Intel(R) Xeon(R) Gold 5318Y CPU @ 2.10GHz
MEM=755Gi total / 33Gi used
DISK=sda 894.3G rota=0 INTEL; sdb 894.3G rota=0 Micron_5300_MTFD; sdc 3.6T rota=1 ST4000NM000A-2HZ; sdd 447.1G rota=0 LOGICAL;
UNAME=Linux 6.8.0-107-generic x86_64
```

**10.110.105.77**

```
CPU_COUNT=64
MODEL=Intel(R) Xeon(R) Gold 5218 CPU @ 2.30GHz
MEM=754Gi total / 44Gi used
DISK=sda 1.7T rota=0 INTEL; sdb 3.6T rota=1 ST4000NM000A-2HZ; sdc 447.1G rota=0 LOGICAL;
UNAME=Linux 6.8.0-100-generic x86_64
```

</details>

## 4. 主机资源使用（压测过程）

![CPU](./host_cpu.png)

![Memory](./host_mem.png)

![Cgroup memory](./host_cgroup_mem.png)

![Disk IO](./host_disk_io.png)

| 主机 | CPU avg/max % | CPU 配额 | 内存 avg/max % | 内存用量 avg/max | 内存上限 | 相对上限 | 整机 CPU avg/max % | 整机内存 avg/max % | 磁盘读 | 磁盘写 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| server75 | 99.8 / 100.6 | 8 核 | 79.7 / 95.9 | 38.26 GB / 46.05 GB | 48.00 GB | 未超过 | 9.3 / 9.6 | 4.6 / 5.5 | 5 B/s · peak 408 B/s | 14.38 MB/s · peak 39.02 MB/s |
| server76 | 87.2 / 100.5 | 8 核 | 69.3 / 82.7 | 33.27 GB / 39.72 GB | 48.00 GB | 未超过 | 7.2 / 8.3 | 3.7 / 4.4 | 0 B/s · peak 0 B/s | 13.64 MB/s · peak 42.90 MB/s |
| worker77 | 43.8 / 61.2 | 8 核 | 84.5 / 100.0 | 40.55 GB / 48.00 GB | 48.00 GB | 未超过 | 5.4 / 7.5 | 4.5 / 5.9 | 115.68 KB/s · peak 1.18 MB/s | 13.43 MB/s · peak 43.38 MB/s |

CPU 的 100% 是该节点 cgroup `cpu.max`（配额打满）。内存的 100% 是 `memory.max`，用量是本轮数据库叶子的 `memory.current`（含该组页缓存）。只有 `memory.current` 大于数字上限才记为超过。整机列仍是 `/proc/stat` 与 `/proc/meminfo`，不作为这两项目的总量。

## 5. 数据目录占用

- **数据路径**：`/data/fyx/ssd/tidb_data`
- **压缩算法（注册表）**：lz4, zstd, snappy
- **初始目录大小**（prepare/drop 之后）：76.57 GB
- **结束目录大小**：81.66 GB
- **目录增长**（结束 − 初始）：5.09 GB
- **压缩比**：不适用（当前负载为 `non-insert`；非纯 insert 场景不计算压缩比，仅给出目录使用情况）

| 主机 | 初始目录 | 结束目录 | 目录增长 | 数据盘 |
| --- | --- | --- | --- | --- |
| server75 | 24.78 GB | 24.73 GB | -45.90 MB | sdc |
| server76 | 22.38 GB | 24.59 GB | 2.21 GB | dm-0 |
| worker77 | 29.42 GB | 32.34 GB | 2.92 GB | dm-1 |

## 6. 性能结果

| 指标 | 值 |
| --- | --- |
| 平均 TPS（窗口 · 驱动计数，含失败） | 311.3 |
| 峰值 TPS（窗口 max · 含失败） | 358.5 |
| 最低 TPS（窗口 min · 含失败） | 214.6 |
| 采样点数 | 699 |
| **平均 TPS（窗口 · 仅成功）** | 315.8 |
| **平均 tpmC（窗口 · 仅成功 New-Order）** | 8301.9 |
| 失败事务数（全程驱动） | 1822 |
| 失败率（全程驱动） | 0.17% |
| 成功事务数（全程 post_success） | 1089396 |
| 驱动 Total Ops | 1091218 |
| 驱动末次 TPS（快照） | 297.8 |

## 7. Transaction Latency (seconds, EWMA)

与 Console「TPC-C」页同名表一致：各事务类型的 **实际执行次数 / 错误数**、EWMA 时延（秒）与 TPC-C 建议上限。

| Type | Count | Errors | Mix % | EWMA Latency | TPC-C Limit | Status |
| --- | --- | --- | --- | --- | --- | --- |
| NEW_ORDER | 478,159 | 0 | — | 3.400 | 5s | OK |
| PAYMENT | 466,068 | 0 | — | 3.200 | 5s | OK |
| ORDER_STATUS | 45,565 | 0 | — | 3.300 | 5s | OK |
| STOCK_LEVEL | 45,441 | 0 | — | 3.300 | 20s | OK |
| DELIVERY | 45,430 | 0 | — | 3.100 | 5s | OK |
| DELIVERY_BG | 10,555 | 0 | — | 2689.400 | 85s | BREACH |

## 8. 发压端 SQL 指标

来源：Console **监控**页发压端统计（`driver.sql.*`），含客户端与网络时延；与库内 Console 监控互补，不替代服务端指标。

### 8.1 SQL ops / s

JDBC 成功执行的 SELECT / INSERT / UPDATE / DELETE 速率（次/秒），与 TPS 同单位；mixed OLTP 时常大于 TPS（一事务多语句）。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| SQL ops / s（合计） | 3203.5 | 4355.1 | 1774.3 |
| SELECT ops / s | 2063.2 | 2815.8 | 1135.6 |
| INSERT ops / s | 463.4 | 641.4 | 248.7 |
| UPDATE ops / s | 651.3 | 869.3 | 370.1 |
| DELETE ops / s | 25.7 | 35.1 | 13.8 |

![SQL ops / s](./sql_ops.png)

### 8.2 SQL Byte Traffic

客户端估算流量速率（Bytes In ≈ SQL 文本，Bytes Out ≈ 结果集读取），单位按峰值自动换算。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| Bytes In | 320.0 KB/s | 432.1 KB/s | 176.7 KB/s |
| Bytes Out | 141.5 KB/s | 191.8 KB/s | 77.2 KB/s |

![SQL Byte Traffic](./sql_bytes.png)

### 8.3 客户端延迟：SQL Max

采样窗口内发压端观测的 SQL 最大时延（ms），含 JDBC 与网络，非数据库服务端 P99。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| 客户端延迟 SQL Max (ms) | 556.8 | 2368.1 | 271.4 |

![客户端延迟 SQL Max](./sql_latency.png)

### 8.4 语句统计（Top by 平均延迟）

| 类型 | 成功次数 | 失败 | 平均延迟 ms | 平均行数 | SQL |
| --- | --- | --- | --- | --- | --- |
| SELECT | 46152 | 0 | 238.9 | 1.0 | `SELECT o_id, o_entry_d, o_carrier_id FROM bmsql_oorder WHERE o_w_id = ? AND o_d_id = ? AND o_c_id = ? ORDER BY o_id D...` |
| SELECT | 45998 | 0 | 200.0 | 1.0 | `SELECT count(*) AS low_stock FROM (SELECT s_w_id, s_i_id, s_quantity FROM bmsql_stock WHERE s_w_id = ? AND s_quantity...` |
| UPDATE | 108622 | 0 | 48.1 | 1.0 | `UPDATE bmsql_oorder SET o_carrier_id = ? WHERE o_w_id = ? AND o_d_id = ? AND o_id = ?` |
| UPDATE | 483906 | 0 | 42.0 | 10.0 | `UPDATE bmsql_stock SET s_quantity = ?, s_ytd = s_ytd + ?, s_order_cnt = s_order_cnt + ?, s_remote_cnt = s_remote_cnt ...` |
| SELECT | 108622 | 0 | 28.0 | 1.0 | `SELECT no_o_id FROM bmsql_new_order WHERE no_w_id = ? AND no_d_id = ? ORDER BY no_o_id ASC` |
| UPDATE | 471825 | 0 | 26.1 | 1.0 | `UPDATE bmsql_warehouse SET w_ytd = w_ytd + ? WHERE w_id = ?` |
| SELECT | 483946 | 0 | 24.5 | 1.0 | `SELECT c_discount, c_last, c_credit, w_tax FROM bmsql_customer JOIN bmsql_warehouse ON (w_id = c_w_id) WHERE c_w_id =...` |
| UPDATE | 471827 | 0 | 23.6 | 1.0 | `UPDATE bmsql_district SET d_ytd = d_ytd + ? WHERE d_w_id = ? AND d_id = ?` |
| SELECT | 483947 | 0 | 23.1 | 1.0 | `SELECT d_tax, d_next_o_id FROM bmsql_district WHERE d_w_id = ? AND d_id = ? FOR UPDATE` |
| UPDATE | 108619 | 0 | 18.1 | 10.0 | `UPDATE bmsql_order_line SET ol_delivery_d = ? WHERE ol_w_id = ? AND ol_d_id = ? AND ol_o_id = ?` |
| SELECT | 479173 | 0 | 17.0 | 1.0 | `SELECT s_quantity, s_data, s_dist_01, s_dist_02, s_dist_03, s_dist_04, s_dist_05, s_dist_06, s_dist_07, s_dist_08, s_...` |
| SELECT | 310818 | 0 | 16.8 | 2.5 | `SELECT c_id FROM bmsql_customer WHERE c_w_id = ? AND c_d_id = ? AND c_last = ? ORDER BY c_first` |
| INSERT | 483904 | 0 | 16.3 | 0.0 | `INSERT INTO bmsql_order_line (ol_o_id, ol_d_id, ol_w_id, ol_number, ol_i_id, ol_supply_w_id, ol_quantity, ol_amount, ...` |
| SELECT | 46152 | 0 | 13.1 | 10.0 | `SELECT ol_i_id, ol_supply_w_id, ol_quantity, ol_amount, ol_delivery_d FROM bmsql_order_line WHERE ol_w_id = ? AND ol_...` |
| INSERT | 483944 | 0 | 12.5 | 1.0 | `INSERT INTO bmsql_oorder (o_id, o_d_id, o_w_id, o_c_id, o_entry_d, o_ol_cnt, o_all_local) VALUES (?, ?, ?, ?, ?, ?, ?)` |
| UPDATE | 108618 | 0 | 11.3 | 1.0 | `UPDATE bmsql_customer SET c_balance = c_balance + ?, c_delivery_cnt = c_delivery_cnt + ? WHERE c_w_id = ? AND c_d_id ...` |
| SELECT | 46155 | 0 | 10.4 | 1.0 | `SELECT c_first, c_middle, c_last, c_balance FROM bmsql_customer WHERE c_w_id = ? AND c_d_id = ? AND c_id = ?` |
| SELECT | 471823 | 0 | 9.5 | 1.0 | `SELECT c_first, c_middle, c_last, c_street_1, c_street_2, c_city, c_state, c_zip, c_phone, c_since, c_credit, c_credi...` |
| SELECT | 108618 | 0 | 9.1 | 1.0 | `SELECT sum(ol_amount) AS sum_ol_amount FROM bmsql_order_line WHERE ol_w_id = ? AND ol_d_id = ? AND ol_o_id = ?` |
| DELETE | 108622 | 0 | 8.6 | 1.0 | `DELETE FROM bmsql_new_order WHERE no_w_id = ? AND no_d_id = ? AND no_o_id = ?` |
| SELECT | 46907 | 0 | 8.5 | 1.0 | `SELECT c_data FROM bmsql_customer WHERE c_w_id = ? AND c_d_id = ? AND c_id = ?` |
| SELECT | 4839689 | 0 | 5.3 | 1.0 | `SELECT i_price, i_name, i_data FROM bmsql_item WHERE i_id = ?` |
| INSERT | 483944 | 0 | 5.0 | 1.0 | `INSERT INTO bmsql_new_order (no_o_id, no_d_id, no_w_id) VALUES (?, ?, ?)` |
| INSERT | 471822 | 0 | 3.2 | 1.0 | `INSERT INTO bmsql_history (h_c_id, h_c_d_id, h_c_w_id, h_d_id, h_w_id, h_date, h_amount, h_data) VALUES (?, ?, ?, ?, ...` |
| UPDATE | 424916 | 0 | 1.9 | 1.0 | `UPDATE bmsql_customer SET c_balance = c_balance - ?, c_ytd_payment = c_ytd_payment + ?, c_payment_cnt = c_payment_cnt...` |
| UPDATE | 46907 | 0 | 1.8 | 1.0 | `UPDATE bmsql_customer SET c_balance = c_balance - ?, c_ytd_payment = c_ytd_payment + ?, c_payment_cnt = c_payment_cnt...` |
| UPDATE | 483946 | 0 | 1.4 | 1.0 | `UPDATE bmsql_district SET d_next_o_id = d_next_o_id + ? WHERE d_w_id = ? AND d_id = ?` |
| SELECT | 471826 | 0 | 1.2 | 1.0 | `SELECT d_name, d_street_1, d_street_2, d_city, d_state, d_zip FROM bmsql_district WHERE d_w_id = ? AND d_id = ?` |
| SELECT | 471825 | 0 | 0.9 | 1.0 | `SELECT w_name, w_street_1, w_street_2, w_city, w_state, w_zip FROM bmsql_warehouse WHERE w_id = ?` |
| SELECT | 108622 | 0 | 0.9 | 1.0 | `SELECT o_c_id FROM bmsql_oorder WHERE o_w_id = ? AND o_d_id = ? AND o_id = ?` |

共 30 条归一化语句；上表展示延迟最高的 30 条。

## 9. 实验时间线

压力测试**未注入真实故障**（无 Chaos / `noop` 合成路径）；下表已过滤 inject/degrade/recover/校验等 HA 合成阶段。

| 时间 (UTC+8) | 阶段 | 消息 |
| --- | --- | --- |
| 2026-12-14 16:01:12 +0800 | 已创建 | experiment created |
| 2026-12-14 16:01:12 +0800 | 准备中 | driver.prepare() |
| 2026-12-14 17:23:13 +0800 | 准备中 | host metrics collector started on 3 node(s) |
| 2026-12-14 17:23:13 +0800 | 预热 | starting load + governor |
| 2026-12-14 17:24:15 +0800 | 发压运行 | baseline window |
| 2026-12-14 18:22:03 +0800 | 发压运行 | chaos disabled, skipping fault phases |
| 2026-12-14 18:22:33 +0800 | 已完成 | experiment completed |

## 10. 附录

- 输入 URL：`http://127.0.0.1:8080/#/experiment`
- API 基址：`http://127.0.0.1:8080`
- 报告模板：`stress`
- UI build：`0.1.0-SNAPSHOT built 2026-09-18T06:00:41Z`
- standalone_ui：`True`

---

*由 habench-ha-report / generate_ha_report.py 自动生成。*
