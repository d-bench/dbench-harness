# Habench 稳态/HA 实验报告：sysbench-oceanbase-ha-1h-q500

- **测试时间**：2026-12-12 18:01:41 +0800 ~ 2026-12-12 18:59:59 +0800
- **生成时间**：2026-12-12 19:00:08 +0800
- **UI**：[http://127.0.0.1:8080/#/experiment](http://127.0.0.1:8080/#/experiment)
- **实验 ID**：`sysbench-oceanbase-ha-1h-q500-20261212095933`
- **压测场景**：Sysbench OLTP（insert-only） · 稳态/HA
- **run_id**：`sysbench-oceanbase-ha-1h-q500-20261212095933`
- **source_ref**：`/data/fyx/habench/generated/compare/a8-ha-1h/sysbench-oceanbase-ha-1h-q500.yaml`
- **报告模板**：稳态测试+高可用（steady/HA）
- **阶段**：已完成 (`COMPLETED`)
- **结论**：**通过（平均 TPS 499.1，业务 RTO 0 ms）**
- **说明**：稳态限速发压 + 节点故障注入；结论须写明 TPS 与业务 RTO。 一致性校验通过。

## 测试场景说明

本报告为 **Sysbench OLTP 高可用实验**（场景：Sysbench OLTP（insert-only） · 稳态/HA）。线程=32，表=4×10000 行；注入节点故障后测量业务 RTO/RPO、校验与恢复后吞吐。

| 项 | 值 |
| --- | --- |
| 测试是什么 | 稳态 + 高可用（故障注入） |
| 场景标签 | Sysbench OLTP（insert-only） · 稳态/HA |
| 主要看什么 | 业务 RTO / RPO / 校验；恢复后吞吐 |
| 测试时间 | 2026-12-12 18:01:41 +0800 ~ 2026-12-12 18:59:59 +0800 |
| 限速 | 开启 · targetTps=500 |
| 规模 / 时长 | sysbench threads=32 · 表 4×10000 行 · warmup=120s · run=0s |
| 故障注入 | 已启用 |
| 报告模板 | 稳态测试+高可用（steady/HA） |

> 详细发压参数见下文「2.2 测试场景与发压配置」。**测试时间**为实验实际起止，不是报告生成时间。

## 1. 发压时序图

![TPS 时序](./report_tps.png)

## 2. 测试数据库

| 项 | 值 |
| --- | --- |
| 数据库名称 | OceanBase |
| 数据库版本 | OceanBase 4.5.0.0 |
| 版本来源 | SSH/探针采集 |
| 连接策略 | round-robin |
| JDBC / 连接 URL | `jdbc:mysql://10.110.105.75:2881/test?useSSL=false&allowPublicKeyRetrieval=true&useServerPrepStmts=true&rewriteBatchedStatements=true&useUnicode=true&characterEncoding=utf-8&connectTimeout=2000&socketTimeout=120000` |
| JDBC 驱动（Maven） | `mysql:mysql-connector-java:8.0.23` |
| JDBC 驱动类 | `com.mysql.cj.jdbc.Driver` |
| 协议 | jdbc:mysql |

### 2.1 测试连接

| 项 | 值 |
| --- | --- |
| JDBC 节点数 | 3 |
| 连接地址（主机:端口） | 10.110.105.75:2881, 10.110.105.76:2881, 10.110.105.77:2881 |
| 发压并发 | 32 |
| 连接分配说明 | 发压并发合计 32，下表按节点均分。 |

| # | 名称 | 用户 | 主机:端口 | 连接数 |
| --- | --- | --- | --- | --- |
| 1 | db-n1 | root@sys | 10.110.105.75:2881 | 11 |
| 2 | db-n2 | root@sys | 10.110.105.76:2881 | 11 |
| 3 | db-n3 | root@sys | 10.110.105.77:2881 | 10 |

### 2.2 测试场景与发压配置

| 项 | 值 |
| --- | --- |
| 压测场景 | Sysbench OLTP（insert-only） · 稳态/HA |
| 测试类型 | 稳态测试（限速）· steady |
| Chaos / HA | 启用 |
| Insert HA 对账 | 是 |
| 限制 TPS（governor） | 500.0 |
| 发压线程数（连接数） | 32 |
| 表数 / 表前缀 | 4 / sbtest |
| 每表初始行数 | 10000 |
| recreateSchema | 是 |
| 负载混合 | insert-only |
| mix 权重 | insert=100 |
| 阶段时长 | load=3600s · warmup=120s · run=0s |

### 2.3 初始化

| 项 | 值 |
| --- | --- |
| PREPARING 阶段耗时 | 7.2 s（含建表/灌数） |
| 初始化数据量 | 4 表 × 10000 行/表 ≈ **40,000** 行（schema 灌数） |
| 是否建表/灌数 | recreateSchema=true |

## 3. 启动 / 重启命令

### 节点 `10.110.105.75`

**重启 / recoverCommand**：

```bash
bash /data/fyx/habenchmark/oceanbase-recover.sh
```

### 节点 `10.110.105.76`

**重启 / recoverCommand**：

```bash
bash /data/fyx/habenchmark/oceanbase-recover.sh
```

### 节点 `10.110.105.77`

**重启 / recoverCommand**：

```bash
bash /data/fyx/habenchmark/oceanbase-recover.sh
```

## 4. 数据库节点硬件配置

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

## 5. 主机资源使用（压测过程）

![CPU](./host_cpu.png)

![Memory](./host_mem.png)

![Cgroup memory](./host_cgroup_mem.png)

![Disk IO](./host_disk_io.png)

| 主机 | CPU avg/max % | CPU 配额 | 内存 avg/max % | 内存用量 avg/max | 内存上限 | 相对上限 | 整机 CPU avg/max % | 整机内存 avg/max % | 磁盘读 | 磁盘写 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| server75 | 8.6 / 20.8 | 8 核 | 29.6 / 32.2 | 9.46 GB / 10.31 GB | 32.00 GB | 未超过 | 0.8 / 4.0 | 1.7 / 1.9 | 269.43 KB/s · peak 41.48 MB/s | 5.35 MB/s · peak 23.08 MB/s |
| server76 | 8.3 / 18.8 | 8 核 | 73.5 / 76.6 | 23.53 GB / 24.50 GB | 32.00 GB | 未超过 | 0.7 / 1.5 | 1.5 / 1.6 | 111.10 KB/s · peak 2.41 MB/s | 6.38 MB/s · peak 10.98 MB/s |
| worker77 | 1.0 / 5.8 | 8 核 | 45.7 / 47.5 | 14.62 GB / 15.20 GB | 32.00 GB | 未超过 | 0.4 / 5.6 | 1.3 / 1.4 | 363.24 KB/s · peak 62.76 MB/s | 4.93 MB/s · peak 34.86 MB/s |

CPU 的 100% 是该节点 cgroup `cpu.max`（配额打满）。内存的 100% 是 `memory.max`，用量是本轮数据库叶子的 `memory.current`（含该组页缓存）。只有 `memory.current` 大于数字上限才记为超过。整机列仍是 `/proc/stat` 与 `/proc/meminfo`，不作为这两项目的总量。

## 6. 数据目录占用与压缩比

- **数据路径**：`/data/fyx/ssd/oceanbase/data/sstable`, `/data/fyx/ssd/oceanbase/data/slog`
- **压缩算法（注册表）**：lz4, zstd
- **初始目录大小**（prepare/drop 之后）：60.00 GB
- **结束目录大小**：60.00 GB
- **目录增长**（结束 − 初始）：560.00 KB
- **原始数据**（压测窗口磁盘写入 IO）：58.51 GB
- **压缩比**（原始数据 ÷ 目录增长）：**109549.607**

| 主机 | 初始目录 | 结束目录 | 目录增长 | 写入 IO（原始） | 压缩比 | 数据盘 |
| --- | --- | --- | --- | --- | --- | --- |
| server75 | 20.00 GB | 20.00 GB | 172.00 KB | 18.80 GB | 114629.047 | sdc |
| server76 | 20.00 GB | 20.00 GB | 216.00 KB | 22.42 GB | 108857.797 | dm-0 |
| worker77 | 20.00 GB | 20.00 GB | 172.00 KB | 17.28 GB | 105338.954 | dm-1 |

> **OceanBase clog**：redo 预分配日志（非业务数据）；整树 `du` 会虚高。正式对比只看 `data/sstable` + `data/slog`。

## 7. 关键指标

### 7.1 业务 RTO vs 节点重启

- **业务 RTO**：inject → 发压端 TPS 回到稳态带（最差一轮）。当前实现**不会**在 inject 后主动 soft-reconnect，需等 sticky 连接报错（可接近 `socketTimeout`），因此可能偏大、偏抖；**RTO=0 不代表没杀过机**（无 TPS 跌落或发压已挂时会出现）。
- **节点重启耗时**：`recoverCommand` 开始 → 进程/端口存活检查通过。与业务 RTO 独立；杀过机但业务 RTO=0 时仍应看此项。

| 指标 | 值 |
| --- | --- |
| 稳态 TPS（RTO 基线） | 495.4 |
| 业务 RTO（最差） | 0 ms |
| 节点重启耗时（最差） | 2.5 s |
| 故障注入时刻 | 2026-12-12 18:47:18 +0800 |
| 业务恢复时刻 | 2026-12-12 18:47:18 +0800 |
| 各轮业务 RTO (ms) | 0, 0 |
| 各轮节点重启 (ms) | 2251, 2456 |
| 注意 | 业务 RTO=0 但时间线/标记显示有故障注入：请结合节点重启耗时与 TPS 图判断，勿解读为「未发生切换」。 |

### 7.2 RPO / 对账

Insert/Accounting HA（**per-fault 窗口**）：每轮 inject 前开短窗口（baseline + 记账清零），节点恢复并 settle 后关窗对账；**RPO（缺失行）** = 各轮 `max(0, baseline+accounted − post)` 的**最差**；**accounted inserts** = 各轮短窗口记账之和（非整场发压）。避免整场数小时相对时间漂移。

| 指标 | 值 |
| --- | --- |
| RPO 窗口策略 | per-fault |
| RPO（缺失行 / 请求落差） | 0 |
| 行差绝对值 | 0 |
| Accounted inserts（客户端记账） | 840432 |
| 各轮 RPO 缺失行 | 0, 0 |
| 一致性校验 | 通过 |
| Insert HA 对账 | 是 |
| Chaos | 启用 |

各轮 per-fault 对账明细：

| 轮次 | baseline | accounted | post | missing | absΔ |
| --- | --- | --- | --- | --- | --- |
| 1 | 554195 | 458116 | 1012311 | 0 | 0 |
| 2 | 1462818 | 382316 | 1845134 | 0 | 0 |

### 7.3 发压侧快照

| 指标 | 值 |
| --- | --- |
| 驱动 Total Ops（快照） | 1807903 |
| 驱动 Total errors（快照） | 0 |
| 驱动末次 TPS（快照） | 460.6 |
| 窗口 TPS 时序 | avg=499.1 min=371.0 max=506.7 (n=699) |

## 8. 发压端 SQL 指标

来源：Console **监控**页发压端统计（`driver.sql.*`），含客户端与网络时延；与库内 Console 监控互补，不替代服务端指标。

### 8.1 SQL ops / s

JDBC 成功执行的 SELECT / INSERT / UPDATE / DELETE 速率（次/秒），与 TPS 同单位；mixed OLTP 时常大于 TPS（一事务多语句）。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| SQL ops / s（合计） | 424.4 | 506.3 | 197.6 |
| SELECT ops / s | 0.0 | 0.0 | 0.0 |
| INSERT ops / s | 424.4 | 506.3 | 197.6 |
| UPDATE ops / s | 0.0 | 0.0 | 0.0 |
| DELETE ops / s | 0.0 | 0.0 | 0.0 |

![SQL ops / s](./sql_ops.png)

### 8.2 SQL Byte Traffic

客户端估算流量速率（Bytes In ≈ SQL 文本，Bytes Out ≈ 结果集读取），单位按峰值自动换算。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| Bytes In | 23.3 KB/s | 27.8 KB/s | 10.9 KB/s |
| Bytes Out | 3.4 KB/s | 4.1 KB/s | 1.6 KB/s |

![SQL Byte Traffic](./sql_bytes.png)

### 8.3 客户端延迟：SQL Max

采样窗口内发压端观测的 SQL 最大时延（ms），含 JDBC 与网络，非数据库服务端 P99。

| 指标 | 平均 | 峰值 | 最低 |
| --- | --- | --- | --- |
| 客户端延迟 SQL Max (ms) | 4.8 | 1242.9 | 1.5 |

![客户端延迟 SQL Max](./sql_latency.png)

### 8.4 语句统计（Top by 平均延迟）

| 类型 | 成功次数 | 失败 | 平均延迟 ms | 平均行数 | SQL |
| --- | --- | --- | --- | --- | --- |
| INSERT | 1808973 | 21 | 1.6 | 1.0 | `INSERT INTO sbtest? (id, k, c, pad) VALUES (?, ?, ?, ?)` |

共 1 条归一化语句；上表展示延迟最高的 1 条。

## 9. Chaos

| 项 | 值 |
| --- | --- |
| 模式 | chaosblade |
| 场景 | kill-db-process |
| 目标主机 | — |
| UID | ssh-inject-1a269dd501a |
| 已销毁 | 是 |
| 命令 | `[root@10.110.105.75] ssh-inject: bash /data/fyx/habenchmark/oceanbase-inject.sh` |
| 注入消息 | chaosblade uid=ssh-inject-1a269dd501a |
| 周期间隔 (s) | 900 |

## 10. Insert HA 对账

期望行数 = baseline + accounted_inserts；delta = actual − expected。

| 表 | Baseline | 记账 INSERT | 期望 | 实际 Post | Δ |
| --- | --- | --- | --- | --- | --- |
| fault-cycle-1 | 554195 | 458116 | 1012311 | 1012311 | 0 |
| fault-cycle-2 | 1462818 | 382316 | 1845134 | 1845134 | 0 |

**校验消息**：per-fault RPO verify passed (2 cycle(s))

## 11. 实验时间线

| 时间 (UTC+8) | 阶段 | 消息 |
| --- | --- | --- |
| 2026-12-12 17:59:33 +0800 | 已创建 | experiment created |
| 2026-12-12 17:59:33 +0800 | 准备中 | driver.prepare() |
| 2026-12-12 17:59:41 +0800 | 准备中 | host metrics collector started on 3 node(s) |
| 2026-12-12 17:59:41 +0800 | 预热 | starting load + governor |
| 2026-12-12 18:01:41 +0800 | 稳态基线 | timed load steady window |
| 2026-12-12 18:01:41 +0800 | 稳态基线 | insert HA per-fault RPO (short window at each inject; skip full-run accounting) |
| 2026-12-12 18:01:59 +0800 | 稳态基线 | steady TPS baseline=495.4 |
| 2026-12-12 18:16:59 +0800 | 故障注入 | cycle 1: insert HA continuous load during fault (no pre-fault quiesce) |
| 2026-12-12 18:16:59 +0800 | 故障注入 | cycle 1: per-fault RPO window opened |
| 2026-12-12 18:16:59 +0800 | 故障注入 | cycle 1: wait 900s, injecting |
| 2026-12-12 18:17:02 +0800 | 故障注入 | cycle 1 fault injected scenario=kill-db-process chaosblade uid=ssh-inject-1a269c18d60 uid=ssh-inject-1a269c18d60 host=root@10.110.105.77 |
| 2026-12-12 18:17:02 +0800 | 恢复中 | cycle 1: measuring failover RTO (TPS recovery) |
| 2026-12-12 18:19:00 +0800 | 恢复中 | cycle 1 failover RTO=0ms (no TPS degradation within degradeDetectTimeoutSec) |
| 2026-12-12 18:19:00 +0800 | 恢复中 | cycle 1: holding fault 780s more (total 900s down) before recover |
| 2026-12-12 18:31:59 +0800 | 恢复中 | cycle 1: recovering node after fault hold |
| 2026-12-12 18:32:01 +0800 | 恢复中 | cycle 1 node restart duration=2251ms (recover→live) |
| 2026-12-12 18:32:17 +0800 | 恢复中 | cycle 1 per-fault RPO missing=0 absDelta=0 accounted=458116 |
| 2026-12-12 18:47:17 +0800 | 故障注入 | cycle 2: insert HA continuous load during fault (no pre-fault quiesce) |
| 2026-12-12 18:47:18 +0800 | 故障注入 | cycle 2: per-fault RPO window opened |
| 2026-12-12 18:47:18 +0800 | 故障注入 | cycle 2: wait 900s, injecting |
| 2026-12-12 18:47:21 +0800 | 故障注入 | cycle 2 fault injected scenario=kill-db-process chaosblade uid=ssh-inject-1a269dd501a uid=ssh-inject-1a269dd501a host=root@10.110.105.75 |
| 2026-12-12 18:47:21 +0800 | 恢复中 | cycle 2: measuring failover RTO (TPS recovery) |
| 2026-12-12 18:49:19 +0800 | 恢复中 | cycle 2 failover RTO=0ms (no TPS degradation within degradeDetectTimeoutSec) |
| 2026-12-12 18:49:19 +0800 | 恢复中 | cycle 2: holding fault 622s more (total 900s down) before recover |
| 2026-12-12 18:59:41 +0800 | 恢复中 | cycle 2: recovering node after fault hold (deadline reached) |
| 2026-12-12 18:59:43 +0800 | 恢复中 | cycle 2 node restart duration=2456ms (recover→live) |
| 2026-12-12 18:59:59 +0800 | 恢复中 | cycle 2 per-fault RPO missing=0 absDelta=0 accounted=382316 |
| 2026-12-12 18:59:59 +0800 | 恢复后稳态 | chaos cycles complete (2 round(s)) |
| 2026-12-12 18:59:59 +0800 | 恢复后稳态 | per-fault RPO captured per cycle; skip full-run post snapshot |
| 2026-12-12 18:59:59 +0800 | 一致性验证（RPO 会计） | consistency + RPO/RTO |
| 2026-12-12 18:59:59 +0800 | 已完成 | experiment completed |

## 12. 附录

- 输入 URL：`http://127.0.0.1:8080/#/experiment`
- API 基址：`http://127.0.0.1:8080`
- 报告模板：`steady/ha`
- UI build：`0.1.0-SNAPSHOT built 2026-09-18T06:00:41Z`
- standalone_ui：`True`

---

*由 habench-ha-report / generate_ha_report.py 自动生成。*
