# Habench 压力性能测试报告：tpcc-cockroachdb-wh10-stress-1h

- **测试时间**：2026-12-14 19:59:18 +0800 ~ 2026-12-14 20:57:36 +0800
- **生成时间**：2026-12-14 20:57:51 +0800
- **UI**：[http://127.0.0.1:8080/#/experiment](http://127.0.0.1:8080/#/experiment)
- **实验 ID**：`tpcc-cockroachdb-wh10-stress-1h-20261214114604`
- **压测场景**：TPC-C · 压力 · wh=10
- **run_id**：`tpcc-cockroachdb-wh10-stress-1h-20261214114604`
- **source_ref**：`/data/fyx/habench/generated/compare/tpcc/tpcc-cockroachdb-wh10-stress-1h.yaml`
- **报告模板**：压力测试（stress）
- **阶段**：已完成 (`COMPLETED`)
- **结论**：**通过（平均 TPS 359.0，tpmC 9348）**
- **说明**：不限速满速发压；结论须写明 TPS。本实验未启用一致性校验。

## 测试场景说明

本报告为 **TPC-C 类订单混合负载压力测试**（场景：TPC-C · 压力 · wh=10）。在 warehouses=10 规模下不限速满速发压，主要观察 **仅成功事务吞吐（TPS）与 New-Order tpmC**，并统计失败事务数/失败率；非 TPC 官方审计成绩。

| 项 | 值 |
| --- | --- |
| 测试是什么 | 压力测试（不限速，测极限吞吐） |
| 场景标签 | TPC-C · 压力 · wh=10 |
| 主要看什么 | 仅成功 TPS（及 TPC-C 时的仅成功 tpmC）；附失败数/失败率 |
| 测试时间 | 2026-12-14 19:59:18 +0800 ~ 2026-12-14 20:57:36 +0800 |
| 限速 | 关闭（满速） |
| 规模 / 时长 | sutThreads=40 · warehouses=10 · warmup=120s · run=3450s |
| 故障注入 | 无 |
| 报告模板 | 压力测试（stress） |

> 详细发压参数见下文「2.2 测试场景与发压配置」。**测试时间**为实验实际起止，不是报告生成时间。

## 1. 发压时序图

![TPS 时序](./report_tps.png)

![tpmC 时序](./report_tpmc.png)

## 2. 测试数据库

| 项 | 值 |
| --- | --- |
| 数据库名称 | CockroachDB |
| 数据库版本 | v25.4.3 |
| 版本来源 | 实验室矩阵默认（本次未采集到 SSH 版本；见 DB-VERSIONS-AND-CONFIG.md） |
| 连接策略 | multi-host |
| JDBC / 连接 URL | `jdbc:postgresql://10.110.105.75:26367,10.110.105.76:26368,10.110.105.77:26369/defaultdb?sslmode=disable&loadBalanceHosts=true&targetServerType=any&connectTimeout=2&loginTimeout=2&socketTimeout=300` |
| JDBC 驱动（Maven） | `org.postgresql:postgresql:42.7.1` |
| JDBC 驱动类 | `org.postgresql.Driver` |
| 协议 | jdbc:postgresql |

### 2.1 测试连接

| 项 | 值 |
| --- | --- |
| JDBC 节点数 | 3 |
| 连接地址（主机:端口） | 10.110.105.75:26367, 10.110.105.76:26368, 10.110.105.77:26369 |
| 发压并发 | sutThreads=40 |
| 连接分配说明 | multi-host 负载均衡；发压并发合计 40，下表按节点均分（≈）。 |

| # | 名称 | 用户 | 主机:端口 | 连接数 |
| --- | --- | --- | --- | --- |
| 1 | cluster-n1 | habench | 10.110.105.75:26367 | ≈14 |
| 2 | cluster-n2 | habench | 10.110.105.76:26368 | ≈13 |
| 3 | cluster-n3 | habench | 10.110.105.77:26369 | ≈13 |

### 2.2 测试场景与发压配置

| 项 | 值 |
| --- | --- |
| 压测场景 | TPC-C · 压力 · wh=10 |
| 测试类型 | 压力测试（不限速，测极限吞吐） |
| 限速 | 关闭（无限流 / 满速发压） |
| propertiesFile | ../../generated/compare/tpcc/props.cockroachdb.wh10.stress |
| prepareSchema | 是 |
| warehouses | 10 |
| 发压并发 | sutThreads=40=40 |
| 阶段时长 | load=0s · warmup=120s · run=3450s |

### 2.3 初始化

| 项 | 值 |
| --- | --- |
| PREPARING 阶段耗时 | 12.20 min（含建表/灌数） |
| 初始化数据量 | **10** 仓（TPC-C warehouses） |
| 是否建表/灌数 | prepareSchema=true |

## 3. 数据库节点硬件配置

| 主机 | CPU | 内存 | 磁盘 | 内核 |
| --- | --- | --- | --- | --- |
| 10.110.105.75 | 96C Intel(R) Xeon(R) Gold 5318Y CPU @ 2.10GHz | 755Gi total / 15Gi used | sda 447.1G rota=0 SAMSUNG; sdb 447.1G rota=0 SAMSUNG; sdc 894.3G rota=0 Micron_5300_MTFD; sdd 7.3T rota=1 HGST; sde 3.6T rota=1 TOSHIBA; sdf 7.3T rota=1 HGST; sdg 7.3T rota=1 HGST; sdh 7.3T rota=1 HGST; | Linux 6.8.0-86-generic x86_64 |
| 10.110.105.76 | 96C Intel(R) Xeon(R) Gold 5318Y CPU @ 2.10GHz | 755Gi total / 12Gi used | sda 894.3G rota=0 INTEL; sdb 894.3G rota=0 Micron_5300_MTFD; sdc 3.6T rota=1 ST4000NM000A-2HZ; sdd 447.1G rota=0 LOGICAL; | Linux 6.8.0-107-generic x86_64 |
| 10.110.105.77 | 64C Intel(R) Xeon(R) Gold 5218 CPU @ 2.30GHz | 754Gi total / 11Gi used | sda 1.7T rota=0 INTEL; sdb 3.6T rota=1 ST4000NM000A-2HZ; sdc 447.1G rota=0 LOGICAL; | Linux 6.8.0-100-generic x86_64 |

<details><summary>采集原文</summary>

**10.110.105.75**

```
CPU_COUNT=96
MODEL=Intel(R) Xeon(R) Gold 5318Y CPU @ 2.10GHz
MEM=755Gi total / 15Gi used
DISK=sda 447.1G rota=0 SAMSUNG; sdb 447.1G rota=0 SAMSUNG; sdc 894.3G rota=0 Micron_5300_MTFD; sdd 7.3T rota=1 HGST; sde 3.6T rota=1 TOSHIBA; sdf 7.3T rota=1 HGST; sdg 7.3T rota=1 HGST; sdh 7.3T rota=1 HGST;
UNAME=Linux 6.8.0-86-generic x86_64
```

**10.110.105.76**

```
CPU_COUNT=96
MODEL=Intel(R) Xeon(R) Gold 5318Y CPU @ 2.10GHz
MEM=755Gi total / 12Gi used
DISK=sda 894.3G rota=0 INTEL; sdb 894.3G rota=0 Micron_5300_MTFD; sdc 3.6T rota=1 ST4000NM000A-2HZ; sdd 447.1G rota=0 LOGICAL;
UNAME=Linux 6.8.0-107-generic x86_64
```

**10.110.105.77**

```
CPU_COUNT=64
MODEL=Intel(R) Xeon(R) Gold 5218 CPU @ 2.30GHz
MEM=754Gi total / 11Gi used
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
| server75 | 97.0 / 100.2 | 8 核 | 12.7 / 14.9 | 4.06 GB / 4.77 GB | 32.00 GB | 未超过 | 9.6 / 10.5 | 1.8 / 2.0 | 0 B/s · peak 0 B/s | 33.47 MB/s · peak 47.59 MB/s |
| server76 | 98.8 / 100.5 | 8 核 | 12.1 / 14.3 | 3.86 GB / 4.56 GB | 32.00 GB | 未超过 | 8.3 / 8.5 | 1.6 / 1.6 | 0 B/s · peak 0 B/s | 25.23 MB/s · peak 35.33 MB/s |
| worker77 | 82.4 / 94.1 | 8 核 | 11.8 / 14.6 | 3.79 GB / 4.66 GB | 32.00 GB | 未超过 | 10.2 / 11.7 | 1.4 / 1.5 | 0 B/s · peak 0 B/s | 29.21 MB/s · peak 60.66 MB/s |

CPU 的 100% 是该节点 cgroup `cpu.max`（配额打满）。内存的 100% 是 `memory.max`，用量是本轮数据库叶子的 `memory.current`（含该组页缓存）。只有 `memory.current` 大于数字上限才记为超过。整机列仍是 `/proc/stat` 与 `/proc/meminfo`，不作为这两项目的总量。

## 5. 数据目录占用

- **数据路径**：`/data/fyx/ssd/cockroachdb`
- **压缩算法（注册表）**：snappy, lz4, zstd
- **初始目录大小**（prepare/drop 之后）：8.07 GB
- **结束目录大小**：11.10 GB
- **目录增长**（结束 − 初始）：3.03 GB
- **压缩比**：不适用（当前负载为 `non-insert`；非纯 insert 场景不计算压缩比，仅给出目录使用情况）

| 主机 | 初始目录 | 结束目录 | 目录增长 | 数据盘 |
| --- | --- | --- | --- | --- |
| server75 | 2.70 GB | 3.77 GB | 1.07 GB | sdc |
| server76 | 2.66 GB | 3.65 GB | 1016.42 MB | dm-0 |
| worker77 | 2.71 GB | 3.68 GB | 989.92 MB | dm-1 |

## 6. 性能结果

| 指标 | 值 |
| --- | --- |
| 平均 TPS（窗口 · 驱动计数，含失败） | 353.9 |
| 峰值 TPS（窗口 max · 含失败） | 397.8 |
| 最低 TPS（窗口 min · 含失败） | 225.3 |
| 采样点数 | 700 |
| **平均 TPS（窗口 · 仅成功）** | 359.0 |
| **平均 tpmC（窗口 · 仅成功 New-Order）** | 9348.4 |
| 失败事务数（全程驱动） | 176 |
| 失败率（全程驱动） | 0.01% |
| 成功事务数（全程 post_success） | 1238497 |
| 驱动 Total Ops | 1240377 |
| 驱动末次 TPS（快照） | 333.8 |

## 7. Transaction Latency (seconds, EWMA)

与 Console「TPC-C」页同名表一致：各事务类型的 **实际执行次数 / 错误数**、EWMA 时延（秒）与 TPC-C 建议上限。

| Type | Count | Errors | Mix % | EWMA Latency | TPC-C Limit | Status |
| --- | --- | --- | --- | --- | --- | --- |
| NEW_ORDER | 538,349 | 0 | — | 0.400 | 5s | OK |
| PAYMENT | 525,855 | 0 | — | 0.200 | 5s | OK |
| ORDER_STATUS | 51,113 | 0 | — | 0.200 | 5s | OK |
| STOCK_LEVEL | 51,329 | 0 | — | 0.500 | 20s | OK |
| DELIVERY | 50,930 | 0 | — | 0.200 | 5s | OK |
| DELIVERY_BG | 22,804 | 0 | — | 1964.200 | 85s | BREACH |

## 8. 发压端 SQL 指标

来源：Console **监控**页发压端统计（`driver.sql.*`），含客户端与网络时延；与库内 Console 监控互补，不替代服务端指标。

### 8.1 SQL ops / s

JDBC 成功执行的 SELECT / INSERT / UPDATE / DELETE 速率（次/秒），与 TPS 同单位；mixed OLTP 时常大于 TPS（一事务多语句）。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| SQL ops / s（合计） | 4002.2 | 5264.0 | 2055.6 |
| SELECT ops / s | 2497.3 | 3290.7 | 1268.8 |
| INSERT ops / s | 524.4 | 678.9 | 259.6 |
| UPDATE ops / s | 897.7 | 1219.7 | 477.2 |
| DELETE ops / s | 82.9 | 130.6 | 45.1 |

![SQL ops / s](./sql_ops.png)

### 8.2 SQL Byte Traffic

客户端估算流量速率（Bytes In ≈ SQL 文本，Bytes Out ≈ 结果集读取），单位按峰值自动换算。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| Bytes In | 397.9 KB/s | 524.3 KB/s | 204.1 KB/s |
| Bytes Out | 173.0 KB/s | 227.6 KB/s | 86.4 KB/s |

![SQL Byte Traffic](./sql_bytes.png)

### 8.3 客户端延迟：SQL Max

采样窗口内发压端观测的 SQL 最大时延（ms），含 JDBC 与网络，非数据库服务端 P99。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| 客户端延迟 SQL Max (ms) | 735.1 | 1262.7 | 276.1 |

![客户端延迟 SQL Max](./sql_latency.png)

### 8.4 语句统计（Top by 平均延迟）

| 类型 | 成功次数 | 失败 | 平均延迟 ms | 平均行数 | SQL |
| --- | --- | --- | --- | --- | --- |
| SELECT | 51842 | 0 | 277.5 | 1.0 | `SELECT count(*) AS low_stock FROM (SELECT s_w_id, s_i_id, s_quantity FROM bmsql_stock WHERE s_w_id = ? AND s_quantity...` |
| SELECT | 51642 | 138 | 56.0 | 1.0 | `SELECT o_id, o_entry_d, o_carrier_id FROM bmsql_oorder WHERE o_w_id = ? AND o_d_id = ? AND o_c_id = ? ORDER BY o_id D...` |
| UPDATE | 545867 | 1 | 28.0 | 10.0 | `UPDATE bmsql_stock SET s_quantity = ?, s_ytd = s_ytd + ?, s_order_cnt = s_order_cnt + ?, s_remote_cnt = s_remote_cnt ...` |
| UPDATE | 531746 | 0 | 22.2 | 1.0 | `UPDATE bmsql_district SET d_ytd = d_ytd + ? WHERE d_w_id = ? AND d_id = ?` |
| SELECT | 546663 | 0 | 20.9 | 1.0 | `SELECT d_tax, d_next_o_id FROM bmsql_district WHERE d_w_id = ? AND d_id = ? FOR UPDATE` |
| UPDATE | 531101 | 644 | 19.5 | 1.0 | `UPDATE bmsql_warehouse SET w_ytd = w_ytd + ? WHERE w_id = ?` |
| SELECT | 345332 | 136 | 15.4 | 1.0 | `SELECT no_o_id FROM bmsql_new_order WHERE no_w_id = ? AND no_d_id = ? ORDER BY no_o_id ASC` |
| INSERT | 545866 | 0 | 15.0 | 10.0 | `INSERT INTO bmsql_order_line (ol_o_id, ol_d_id, ol_w_id, ol_number, ol_i_id, ol_supply_w_id, ol_quantity, ol_amount, ...` |
| SELECT | 546659 | 1 | 12.9 | 1.0 | `SELECT c_discount, c_last, c_credit, w_tax FROM bmsql_customer JOIN bmsql_warehouse ON (w_id = c_w_id) WHERE c_w_id =...` |
| UPDATE | 345332 | 0 | 5.9 | 1.0 | `UPDATE bmsql_oorder SET o_carrier_id = ? WHERE o_w_id = ? AND o_d_id = ? AND o_id = ?` |
| DELETE | 345332 | 0 | 4.4 | 1.0 | `DELETE FROM bmsql_new_order WHERE no_w_id = ? AND no_d_id = ? AND no_o_id = ?` |
| UPDATE | 345330 | 0 | 4.0 | 10.0 | `UPDATE bmsql_order_line SET ol_delivery_d = ? WHERE ol_w_id = ? AND ol_d_id = ? AND ol_o_id = ?` |
| SELECT | 51642 | 0 | 3.9 | 10.0 | `SELECT ol_i_id, ol_supply_w_id, ol_quantity, ol_amount, ol_delivery_d FROM bmsql_order_line WHERE ol_w_id = ? AND ol_...` |
| INSERT | 546659 | 0 | 3.6 | 1.0 | `INSERT INTO bmsql_oorder (o_id, o_d_id, o_w_id, o_c_id, o_entry_d, o_ol_cnt, o_all_local) VALUES (?, ?, ?, ?, ?, ?, ?)` |
| UPDATE | 546659 | 0 | 3.4 | 1.0 | `UPDATE bmsql_district SET d_next_o_id = d_next_o_id + ? WHERE d_w_id = ? AND d_id = ?` |
| SELECT | 349448 | 0 | 3.4 | 2.2 | `SELECT c_id FROM bmsql_customer WHERE c_w_id = ? AND c_d_id = ? AND c_last = ? ORDER BY c_first` |
| UPDATE | 345249 | 81 | 3.3 | 1.0 | `UPDATE bmsql_customer SET c_balance = c_balance + ?, c_delivery_cnt = c_delivery_cnt + ? WHERE c_w_id = ? AND c_d_id ...` |
| SELECT | 345330 | 0 | 3.2 | 1.0 | `SELECT sum(ol_amount) AS sum_ol_amount FROM bmsql_order_line WHERE ol_w_id = ? AND ol_d_id = ? AND ol_o_id = ?` |
| UPDATE | 54355 | 0 | 3.1 | 1.0 | `UPDATE bmsql_customer SET c_balance = c_balance - ?, c_ytd_payment = c_ytd_payment + ?, c_payment_cnt = c_payment_cnt...` |
| UPDATE | 476744 | 0 | 2.9 | 1.0 | `UPDATE bmsql_customer SET c_balance = c_balance - ?, c_ytd_payment = c_ytd_payment + ?, c_payment_cnt = c_payment_cnt...` |
| SELECT | 531101 | 0 | 2.8 | 1.0 | `SELECT w_name, w_street_1, w_street_2, w_city, w_state, w_zip FROM bmsql_warehouse WHERE w_id = ?` |
| SELECT | 345331 | 0 | 2.7 | 1.0 | `SELECT o_c_id FROM bmsql_oorder WHERE o_w_id = ? AND o_d_id = ? AND o_id = ?` |
| SELECT | 531746 | 0 | 2.6 | 1.0 | `SELECT d_name, d_street_1, d_street_2, d_city, d_state, d_zip FROM bmsql_district WHERE d_w_id = ? AND d_id = ?` |
| SELECT | 51781 | 0 | 2.2 | 1.0 | `SELECT c_first, c_middle, c_last, c_balance FROM bmsql_customer WHERE c_w_id = ? AND c_d_id = ? AND c_id = ?` |
| SELECT | 540345 | 778 | 2.2 | 1.0 | `SELECT s_quantity, s_data, s_dist_01, s_dist_02, s_dist_03, s_dist_04, s_dist_05, s_dist_06, s_dist_07, s_dist_08, s_...` |
| SELECT | 531100 | 0 | 2.1 | 1.0 | `SELECT c_first, c_middle, c_last, c_street_1, c_street_2, c_city, c_state, c_zip, c_phone, c_since, c_credit, c_credi...` |
| INSERT | 546659 | 0 | 2.1 | 1.0 | `INSERT INTO bmsql_new_order (no_o_id, no_d_id, no_w_id) VALUES (?, ?, ?)` |
| INSERT | 531099 | 0 | 1.8 | 1.0 | `INSERT INTO bmsql_history (h_c_id, h_c_d_id, h_c_w_id, h_d_id, h_w_id, h_date, h_amount, h_data) VALUES (?, ?, ?, ?, ...` |
| SELECT | 54355 | 0 | 1.6 | 1.0 | `SELECT c_data FROM bmsql_customer WHERE c_w_id = ? AND c_d_id = ? AND c_id = ?` |
| SELECT | 5468267 | 0 | 1.6 | 1.0 | `SELECT i_price, i_name, i_data FROM bmsql_item WHERE i_id = ?` |

共 30 条归一化语句；上表展示延迟最高的 30 条。

## 9. 实验时间线

压力测试**未注入真实故障**（无 Chaos / `noop` 合成路径）；下表已过滤 inject/degrade/recover/校验等 HA 合成阶段。

| 时间 (UTC+8) | 阶段 | 消息 |
| --- | --- | --- |
| 2026-12-14 19:46:04 +0800 | 已创建 | experiment created |
| 2026-12-14 19:46:04 +0800 | 准备中 | driver.prepare() |
| 2026-12-14 19:58:16 +0800 | 准备中 | host metrics collector started on 3 node(s) |
| 2026-12-14 19:58:16 +0800 | 预热 | starting load + governor |
| 2026-12-14 19:59:18 +0800 | 发压运行 | baseline window |
| 2026-12-14 20:57:06 +0800 | 发压运行 | chaos disabled, skipping fault phases |
| 2026-12-14 20:57:36 +0800 | 已完成 | experiment completed |

## 10. 附录

- 输入 URL：`http://127.0.0.1:8080/#/experiment`
- API 基址：`http://127.0.0.1:8080`
- 报告模板：`stress`
- UI build：`0.1.0-SNAPSHOT built 2026-09-18T06:00:41Z`
- standalone_ui：`True`

---

*由 habench-ha-report / generate_ha_report.py 自动生成。*
