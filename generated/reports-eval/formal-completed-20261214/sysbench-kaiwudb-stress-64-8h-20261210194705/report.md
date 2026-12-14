# Habench 压力性能测试报告：sysbench-kaiwudb-stress-64-8h

- **测试时间**：2026-12-11 03:48:02 +0800 ~ 2026-12-11 11:49:20 +0800
- **生成时间**：2026-12-11 11:49:29 +0800
- **UI**：[http://127.0.0.1:8080/#/experiment](http://127.0.0.1:8080/#/experiment)
- **实验 ID**：`sysbench-kaiwudb-stress-64-8h-20261210194705`
- **压测场景**：Sysbench OLTP（mixed OLTP） · 压力
- **run_id**：`sysbench-kaiwudb-stress-64-8h-20261210194705`
- **source_ref**：`/data/fyx/habench/generated/compare/sysbench-stress/sysbench-kaiwudb-stress-64-8h.yaml`
- **报告模板**：压力测试（stress）
- **阶段**：已完成 (`COMPLETED`)
- **结论**：**通过（峰值 TPS 8802.0，平均 TPS 7525.7）**
- **说明**：不限速满速发压；结论须写明 TPS。本实验未启用一致性校验。

## 测试场景说明

本报告为 **Sysbench OLTP 压力测试**（场景：Sysbench OLTP（mixed OLTP） · 压力）。线程=64，表=4×10000 行；不限速测极限吞吐，主要观察 **仅成功 TPS** 与发压端 SQL ops/延迟。

| 项 | 值 |
| --- | --- |
| 测试是什么 | 压力测试（不限速，测极限吞吐） |
| 场景标签 | Sysbench OLTP（mixed OLTP） · 压力 |
| 主要看什么 | 仅成功 TPS（及 TPC-C 时的仅成功 tpmC）；附失败数/失败率 |
| 测试时间 | 2026-12-11 03:48:02 +0800 ~ 2026-12-11 11:49:20 +0800 |
| 限速 | 关闭（满速） |
| 规模 / 时长 | sysbench threads=64 · 表 4×10000 行 · warmup=300s · run=28800s |
| 故障注入 | 无 |
| 报告模板 | 压力测试（stress） |

> 详细发压参数见下文「2.2 测试场景与发压配置」。**测试时间**为实验实际起止，不是报告生成时间。

## 1. 发压时序图

![TPS 时序](./report_tps.png)

## 2. 测试数据库

| 项 | 值 |
| --- | --- |
| 数据库名称 | KaiwuDB |
| 数据库版本 | KaiwuDB CCLV3.2.2_BETA1-325-ga9bf6d7a4f |
| 版本来源 | 实验室矩阵默认（本次未采集到 SSH 版本；见 DB-VERSIONS-AND-CONFIG.md） |
| 连接策略 | multi-host |
| JDBC / 连接 URL | `jdbc:postgresql://10.110.105.75:26267,10.110.105.76:26268,10.110.105.77:26269/defaultdb?sslmode=disable&loadBalanceHosts=true&targetServerType=any&connectTimeout=2&loginTimeout=2&socketTimeout=30` |
| JDBC 驱动（Maven） | `org.postgresql:postgresql:42.7.1` |
| JDBC 驱动类 | `org.postgresql.Driver` |
| 协议 | jdbc:postgresql |

### 2.1 测试连接

| 项 | 值 |
| --- | --- |
| JDBC 节点数 | 3 |
| 连接地址（主机:端口） | 10.110.105.75:26267, 10.110.105.76:26268, 10.110.105.77:26269 |
| 发压并发 | 64 |
| 连接分配说明 | multi-host 负载均衡；发压并发合计 64，下表按节点均分（≈）。 |

| # | 名称 | 用户 | 主机:端口 | 连接数 |
| --- | --- | --- | --- | --- |
| 1 | cluster-n1 | root | 10.110.105.75:26267 | ≈22 |
| 2 | cluster-n2 | root | 10.110.105.76:26268 | ≈21 |
| 3 | cluster-n3 | root | 10.110.105.77:26269 | ≈21 |

### 2.2 测试场景与发压配置

| 项 | 值 |
| --- | --- |
| 压测场景 | Sysbench OLTP（mixed OLTP） · 压力 |
| 测试类型 | 压力测试（不限速，测极限吞吐） |
| 限速 | 关闭（无限流 / 满速发压） |
| 发压线程数（连接数） | 64 |
| 表数 / 表前缀 | 4 / sbtest |
| 每表初始行数 | 10000 |
| recreateSchema | 是 |
| 负载混合 | mixed OLTP |
| mix 权重 | point_select=10, simple_range=15, sum_range=5, order_range=5, distinct_range=5, index_update=15, non_index_update=15, delete=15, insert=15 |
| 阶段时长 | load=0s · warmup=300s · run=28800s |

### 2.3 初始化

| 项 | 值 |
| --- | --- |
| PREPARING 阶段耗时 | 36.3 s（含建表/灌数） |
| 初始化数据量 | 4 表 × 10000 行/表 ≈ **40,000** 行（schema 灌数） |
| 是否建表/灌数 | recreateSchema=true |

## 3. 数据库节点硬件配置

| 主机 | CPU | 内存 | 磁盘 | 内核 |
| --- | --- | --- | --- | --- |
| 10.110.105.75 | 96C Intel(R) Xeon(R) Gold 5318Y CPU @ 2.10GHz | 755Gi total / 12Gi used | sda 447.1G rota=0 SAMSUNG; sdb 447.1G rota=0 SAMSUNG; sdc 894.3G rota=0 Micron_5300_MTFD; sdd 7.3T rota=1 HGST; sde 3.6T rota=1 TOSHIBA; sdf 7.3T rota=1 HGST; sdg 7.3T rota=1 HGST; sdh 7.3T rota=1 HGST; | Linux 6.8.0-86-generic x86_64 |
| 10.110.105.76 | 96C Intel(R) Xeon(R) Gold 5318Y CPU @ 2.10GHz | 755Gi total / 11Gi used | sda 894.3G rota=0 INTEL; sdb 894.3G rota=0 Micron_5300_MTFD; sdc 3.6T rota=1 ST4000NM000A-2HZ; sdd 447.1G rota=0 LOGICAL; | Linux 6.8.0-107-generic x86_64 |
| 10.110.105.77 | 64C Intel(R) Xeon(R) Gold 5218 CPU @ 2.30GHz | 754Gi total / 10Gi used | sda 1.7T rota=0 INTEL; sdb 3.6T rota=1 ST4000NM000A-2HZ; sdc 447.1G rota=0 LOGICAL; | Linux 6.8.0-100-generic x86_64 |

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
MEM=755Gi total / 11Gi used
DISK=sda 894.3G rota=0 INTEL; sdb 894.3G rota=0 Micron_5300_MTFD; sdc 3.6T rota=1 ST4000NM000A-2HZ; sdd 447.1G rota=0 LOGICAL;
UNAME=Linux 6.8.0-107-generic x86_64
```

**10.110.105.77**

```
CPU_COUNT=64
MODEL=Intel(R) Xeon(R) Gold 5218 CPU @ 2.30GHz
MEM=754Gi total / 10Gi used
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
| server75 | 98.3 / 100.2 | 8 核 | 9.5 / 15.9 | 3.06 GB / 5.08 GB | 32.00 GB | 未超过 | 9.2 / 9.5 | 1.6 / 1.7 | 0 B/s · peak 0 B/s | 14.94 MB/s · peak 20.49 MB/s |
| server76 | 96.8 / 100.1 | 8 核 | 9.6 / 16.1 | 3.08 GB / 5.14 GB | 32.00 GB | 未超过 | 8.0 / 8.5 | 1.5 / 1.5 | 0 B/s · peak 546 B/s | 13.83 MB/s · peak 19.78 MB/s |
| worker77 | 63.3 / 76.4 | 8 核 | 9.1 / 15.4 | 2.91 GB / 4.92 GB | 32.00 GB | 未超过 | 7.8 / 9.5 | 1.4 / 1.5 | 0 B/s · peak 0 B/s | 15.19 MB/s · peak 21.53 MB/s |

CPU 的 100% 是该节点 cgroup `cpu.max`（配额打满）。内存的 100% 是 `memory.max`，用量是本轮数据库叶子的 `memory.current`（含该组页缓存）。只有 `memory.current` 大于数字上限才记为超过。整机列仍是 `/proc/stat` 与 `/proc/meminfo`，不作为这两项目的总量。

## 5. 数据目录占用

- **数据路径**：`/data/fyx/ssd/kaiwudb`
- **压缩算法（注册表）**：snappy, zstd
- **初始目录大小**（prepare/drop 之后）：94.15 MB
- **结束目录大小**：11.47 GB
- **目录增长**（结束 − 初始）：11.37 GB
- **压缩比**：不适用（当前负载为 `mixed OLTP`；非纯 insert 场景不计算压缩比，仅给出目录使用情况）

| 主机 | 初始目录 | 结束目录 | 目录增长 | 数据盘 |
| --- | --- | --- | --- | --- |
| server75 | 74.15 MB | 3.82 GB | 3.75 GB | sdc |
| server76 | 10.05 MB | 3.80 GB | 3.79 GB | dm-0 |
| worker77 | 9.95 MB | 3.84 GB | 3.83 GB | dm-1 |

## 6. 性能结果

| 指标 | 值 |
| --- | --- |
| 平均 TPS（窗口 · 驱动计数，含失败） | 7525.7 |
| 峰值 TPS（窗口 max · 含失败） | 8802.0 |
| 最低 TPS（窗口 min · 含失败） | 4021.7 |
| 采样点数 | 5775 |
| 驱动 Total Ops | 217460942 |
| 驱动 Total errors | 0 |
| 驱动末次 TPS（快照） | 7409.4 |

## 7. 发压端 SQL 指标

来源：Console **监控**页发压端统计（`driver.sql.*`），含客户端与网络时延；与库内 Console 监控互补，不替代服务端指标。

### 7.1 SQL ops / s

JDBC 成功执行的 SELECT / INSERT / UPDATE / DELETE 速率（次/秒），与 TPS 同单位；mixed OLTP 时常大于 TPS（一事务多语句）。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| SQL ops / s（合计） | 7401.8 | 10105.0 | 3037.3 |
| SELECT ops / s | 2574.9 | 3501.4 | 1067.8 |
| INSERT ops / s | 1930.4 | 2656.1 | 659.5 |
| UPDATE ops / s | 1930.9 | 2626.8 | 799.2 |
| DELETE ops / s | 965.5 | 1343.2 | 395.9 |

![SQL ops / s](./sql_ops.png)

### 7.2 SQL Byte Traffic

客户端估算流量速率（Bytes In ≈ SQL 文本，Bytes Out ≈ 结果集读取），单位按峰值自动换算。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| Bytes In | 330.7 KB/s | 451.6 KB/s | 135.5 KB/s |
| Bytes Out | 55.0 KB/s | 8.57 MB/s | 16.8 KB/s |

![SQL Byte Traffic](./sql_bytes.png)

### 7.3 客户端延迟：SQL Max

采样窗口内发压端观测的 SQL 最大时延（ms），含 JDBC 与网络，非数据库服务端 P99。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| 客户端延迟 SQL Max (ms) | 91.6 | 407.6 | 55.3 |

![客户端延迟 SQL Max](./sql_latency.png)

### 7.4 语句统计（Top by 平均延迟）

| 类型 | 成功次数 | 失败 | 平均延迟 ms | 平均行数 | SQL |
| --- | --- | --- | --- | --- | --- |
| INSERT | 65265185 | 0 | 12.1 | 1.0 | `INSERT INTO sbtest? (id, k, c, pad) VALUES (?, ?, ?, ?)` |
| SELECT | 10884477 | 0 | 7.2 | 1.0 | `SELECT SUM(k) FROM sbtest? WHERE id BETWEEN ? AND ?` |
| SELECT | 10885780 | 0 | 7.0 | 0.1 | `SELECT c FROM sbtest? WHERE id BETWEEN ? AND ? ORDER BY c` |
| UPDATE | 32635789 | 0 | 6.5 | 0.0 | `UPDATE sbtest? SET k = k + ? WHERE id = ?` |
| UPDATE | 32649288 | 0 | 6.5 | 0.0 | `UPDATE sbtest? SET c = ? WHERE id = ?` |
| SELECT | 10882676 | 0 | 5.3 | 0.0 | `SELECT DISTINCT c FROM sbtest? WHERE id BETWEEN ? AND ?` |
| SELECT | 32642511 | 0 | 5.3 | 0.1 | `SELECT c FROM sbtest? WHERE id BETWEEN ? AND ?` |
| DELETE | 32649114 | 0 | 4.6 | 0.0 | `DELETE FROM sbtest? WHERE id = ?` |
| SELECT | 21770768 | 0 | 4.4 | 0.0 | `SELECT c FROM sbtest? WHERE id = ?` |

共 9 条归一化语句；上表展示延迟最高的 9 条。

## 8. 实验时间线

压力测试**未注入真实故障**（无 Chaos / `noop` 合成路径）；下表已过滤 inject/degrade/recover/校验等 HA 合成阶段。

| 时间 (UTC+8) | 阶段 | 消息 |
| --- | --- | --- |
| 2026-12-11 03:47:05 +0800 | 已创建 | experiment created |
| 2026-12-11 03:47:05 +0800 | 准备中 | driver.prepare() |
| 2026-12-11 03:47:42 +0800 | 准备中 | host metrics collector started on 3 node(s) |
| 2026-12-11 03:47:42 +0800 | 预热 | starting load + governor |
| 2026-12-11 03:48:02 +0800 | 发压运行 | baseline window |
| 2026-12-11 11:48:20 +0800 | 发压运行 | chaos disabled, skipping fault phases |
| 2026-12-11 11:49:20 +0800 | 已完成 | experiment completed |

## 9. 附录

- 输入 URL：`http://127.0.0.1:8080/#/experiment`
- API 基址：`http://127.0.0.1:8080`
- 报告模板：`stress`
- UI build：`0.1.0-SNAPSHOT built 2026-09-18T06:00:41Z`
- standalone_ui：`True`

---

*由 habench-ha-report / generate_ha_report.py 自动生成。*
