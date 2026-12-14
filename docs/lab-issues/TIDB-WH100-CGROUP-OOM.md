# 问题记录：TiDB TPC-C wh100 LoadData — cgroup OOM

| 字段 | 内容 |
| --- | --- |
| ID | `TIDB-WH100-CGROUP-OOM` |
| 状态 | **open**（32G 已复现；补跑改用 `medium-8c48g`） |
| 分类 | 资源/内核侧（非 harness 鉴权/PD） |
| 严重度 | 阻塞 A3/A4 TiDB wh100 正式交付 |
| 记录日期 | 2026-12-14 |
| 关联战役 | `a1-a8-formal-20261209-081630` |
| 关联补跑 | `tidb-formal-backfill-20261210-032455`、`formal-gap-rerun-20261214-003949` |
| 完整分析 | [A1-A8-FORMAL-FAILURE-ANALYSIS-20261209.md](../A1-A8-FORMAL-FAILURE-ANALYSIS-20261209.md) §4 |

## 现象

- 实验：`tpcc-tidb-wh100-stress-1h`（`props.tidb.wh100.stress`：`warehouses=100`，`loadWorkers=24`）
- 阶段：PREPARING / TPC-C LoadData（未进入 steady）
- 客户端：约 2–5 分钟后多 worker `Communications link failure`，随后 `No operations allowed after statement closed`
- 同配置下 **wh10 / wh50 LoadData 成功**

## 根因

强制 profile **`medium-8c32g`**：`/habench/tidb` **memory.max=32GiB**，**PD + TiKV + tidb-server 共用同一 cgroup**。

LoadData 期间 `tidb-server` anon-rss 冲到约 **31GiB**，触发 **Memory cgroup OOM kill `tidb-server`**；JDBC 断连为连带表现。

### 证据（75 `dmesg`）

| 时间 (本地) | 批次 | 事件 |
| --- | --- | --- |
| 2026-12-12 17:10 / 17:17 | TiDB formal backfill wh100×2 | `oom-kill ... task=tidb-server`，`oom_memcg=/habench/tidb` |
| 2026-12-14 01:19:54 | gap-rerun TiDB-wh100-a3 | 同上，anon-rss≈31GB |
| 2026-12-14 01:25:04 | gap-rerun TiDB-wh100-a4 | 同上 |

`/sys/fs/cgroup/habench/tidb/memory.events` 可见 `oom` / `oom_kill` 累计。

Preflight 时 PD Up=3/3、SQL OK；失败点远早于 JDBC `socketTimeout=300000`。

## 复现条件

1. `HAB_CGROUP_PROFILE_FORCE=medium-8c32g`（或等价 32G tidb cgroup）
2. `HAB_REINSTALL_DB=1` 后跑 `tpcc-tidb-wh100-stress-1h`
3. LoadData `loadWorkers=24`

## 排除项

- 非 PD stores 2/3（已等齐 3/3）
- 非鉴权 / YAML 缺字段
- 非单纯 JDBC 超时配置错误

## 建议处置

1. **进行中**：补跑使用 profile **`medium-8c48g`**（8c + **48GiB**）  
   - 脚本：`scripts/lab/run-formal-missing-backfill.sh`（`--only tidb-wh100` 或默认队列首位）  
   - 环境：`TIDB_WH100_PROFILE=medium-8c48g`（默认）  
   - `run-formal-gap-rerun.sh` 中 TiDB wh100 同样默认 48G  
2. 备选：降低 `loadWorkers` / 分阶段装数，或 TiDB 与 TiKV 拆分内存配额

## 对比基线

| props | warehouses | loadWorkers | medium-8c32g 结果 |
| --- | --- | --- | --- |
| `props.tidb.wh10.stress` | 10 | 8 | OK |
| `props.tidb.wh50.stress` | 50 | 16 | OK |
| `props.tidb.wh100.stress` | 100 | 24 | **OOM FAIL** |
