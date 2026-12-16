# 问题记录：OceanBase TPC-C LoadData 失败（wh10 内存 / wh100 超时）

| 字段 | 内容 |
| --- | --- |
| ID | `OCEANBASE-TPCC-LOADDATA` |
| 状态 | **open** |
| 分类 | wh10：租户/配置；wh100：harness（LoadData 未抬 `ob_query_timeout`）+ 压力 |
| 严重度 | 阻塞 A2/A4 OceanBase TPC-C 正式交付 |
| 记录日期 | 2026-12-15 |
| 关联批次 | `formal-missing-backfill-20261214-053157` |
| 完整分析 | [FORMAL-MISSING-BACKFILL-FAILURE-ANALYSIS-20261214.md](../FORMAL-MISSING-BACKFILL-FAILURE-ANALYSIS-20261214.md) |

## 现象

| Job | 阶段 | 报错 |
| --- | --- | --- |
| `tpcc-oceanbase-wh10-stress-1h` | LoadData ~2s | `No memory or reach tenant memory limit` |
| `tpcc-oceanbase-wh100-stress-1h` | LoadData ~18s | `Timeout … maximum query timeout: 10000000(us)` |

两侧均：isolate wipe+bootstrap OK，cgroup `medium-8c32g` OK，JDBC preflight 3/3 OK；`report.onFailed=false` → **无正式报告**。

## 根因

### wh10 — 租户内存

- `loadWorkers=8` 并行灌仓，在 32G cgroup / 默认租户 memory 下立刻打到 tenant limit。
- 同批 A5 OceanBase sysbench **OK** → 非整集群宕机。

### wh100 — 默认 10s query timeout

- 日志有 `TPC-C DDL session timeouts applied`，但失败发生在 **LoadData worker** 连接。
- OB 默认 `ob_query_timeout≈10s`（10000000 us）杀掉大批量 INSERT。
- DDL 路径的超时抬升 **未覆盖装数会话**（harness 缺口）。

## 建议

1. LoadData 连接同步 `SET SESSION ob_query_timeout` / `ob_trx_timeout`（对齐 `JdbcDdlSessionTimeouts`）。
2. 核对/调大租户 `memory_size`；或降低 `loadWorkers`；必要时升档（类比 TiDB 48G）。
3. 修复后仅补跑 OB wh10 + wh100。

## 证据路径（实验室）

- `generated/batch/formal-missing-backfill-20261214-053157/OceanBase-wh{10,100}.log`
- 本地拷贝：`generated/reports-eval/formal-missing-backfill-20261214/logs/`
