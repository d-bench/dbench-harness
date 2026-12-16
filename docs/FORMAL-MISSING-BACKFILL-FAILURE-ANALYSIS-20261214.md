# Formal missing-backfill failure analysis

Batch: `formal-missing-backfill-20261214-053157`  
Runner: `scripts/lab/run-formal-missing-backfill.sh`  
Window: 2026-12-14 05:31 → 2026-12-15 06:39 UTC  
Profile default: `medium-8c32g`；TiDB wh100: `medium-8c48g`  
Outcome: **fails=3** / 14 jobs（OK=11）；`a8-kaiwu-retry` 未实际开跑（见下）

Local OK reports: `generated/reports-eval/formal-missing-backfill-20261214/`  
Fail logs: 同目录 `logs/`

## Summary

| Label | Job | Phase | Class | Verdict |
| --- | --- | --- | --- | --- |
| TiDB-wh100-a3/a4 | `tpcc-tidb-wh100-stress-1h` @48G | full | was kernel@32G | **OK**（OOM 缓解验证） |
| OceanBase-wh10 | `tpcc-oceanbase-wh10-stress-1h` | LoadData | **kernel/config** | FAIL — tenant memory |
| OceanBase-wh100 | `tpcc-oceanbase-wh100-stress-1h` | LoadData | **harness+pressure** | FAIL — `ob_query_timeout=10s` |
| Yugabyte-wh100 | `tpcc-yugabyte-wh100-stress-1h` | ensureIndexes | **kernel** | FAIL — admin terminate connection |
| A2/A4 other | Kaiwu/CRDB/YB wh10；Kaiwu/CRDB wh100 | full | — | **OK** |
| A5 ×4 | sysbench-*-stress-64-1h | full | — | **OK**（含 OceanBase） |
| a8-kaiwu-retry | `tsbs-kaiwudb-ha-1h` | — | ops | **未跑**（进程启动时 JOBS 无该项；waiter 抢锁失败） |

---

## Failures (detail)

### 1. OceanBase TPC-C wh10 — tenant memory limit

- **证据**: `logs/OceanBase-wh10.log`
- **时间线**: isolate+reinstall+bootstrap OK；cgroup `mem=32G` OK；JDBC preflight 3/3 OK  
  → LoadData `warehouses=10` `loadWorkers=8` 启动约 **2s** 后：
  - `No memory or reach tenant memory limit`
  - LoadData aborted；`report.onFailed=false` → 无正式报告
- **分类**: **内核/租户配置**（32G cgroup 下租户 memory_size 不够并行灌数）
- **对照**: 同批 A5 `sysbench-oceanbase-stress-64-1h` **OK** → 集群可用，卡在 TPC-C 装数峰值
- **问题单**: [lab-issues/OCEANBASE-TPCC-LOADDATA.md](lab-issues/OCEANBASE-TPCC-LOADDATA.md)

### 2. OceanBase TPC-C wh100 — `ob_query_timeout` 10s

- **证据**: `logs/OceanBase-wh100.log`
- **时间线**: 同样 isolate/preflight OK；LoadData ~18s 后多 worker：
  - `Timeout, query has reached the maximum query timeout: 10000000(us)`
- **分类**: **偏 harness**（DDL 路径已 `SET SESSION ob_query_timeout`，**LoadData 连接未同等抬超时**）+ 冷启动后可能偏慢
- **问题单**: 同上 OB 单（wh100 小节）

### 3. Yugabyte TPC-C wh100 — ensureIndexes 被管理员中断

- **证据**: `logs/Yugabyte-wh100.log`
- **时间线**:
  - 仓 100 + Orders 装完（~01:59 UTC）
  - `TPC-C DDL session timeouts applied (PostgreSQL family)` ×2
  - ~02:00–02:36（约 **36 min**）卡在 `TpccSchemaBootstrap.ensureIndexes`
  - 失败：`致命错误: 由于管理员命令中断联接`（`PSQLException`，栈在 `ensureIndexes`）
- **分类**: **内核/集群运维侧**（服务端终止会话；非 JDBC 鉴权、非 isolate 失败）
- **对照**: 同批 YB wh10 TPC-C **OK**；A5 YB sysbench **OK**
- **问题单**: [lab-issues/YUGABYTE-WH100-ENSUREINDEX.md](lab-issues/YUGABYTE-WH100-ENSUREINDEX.md)

---

## Resolved / validated this batch

### TiDB wh100 @ `medium-8c48g`

- A3/A4 均 **OK**，报告：
  - `tpcc-tidb-wh100-stress-1h-20261214053502`
  - `tpcc-tidb-wh100-stress-1h-20261214080112`
- 压测中 cgroup peak 曾顶到 48G，未再 OOM kill。
- 更新 [TIDB-WH100-CGROUP-OOM](lab-issues/TIDB-WH100-CGROUP-OOM.md) → **verified@48G**。

---

## Not run: Kaiwu TSBS-HA retry

- 补测脚本 JOBS 含 `a8-kaiwu-retry`，但 **05:31 启动的 bash 进程未加载后续追加的条目**（或未执行到）。
- `start-a8-kaiwu-retry-when-idle.sh` 于 06:40 UTC 检测到 idle 后启动，因 **`/tmp/dbench-harness-lab.lock` busy**（残留 `yugabyted` 占 flock）失败。
- 驱动修复仍有效；需清锁后单独：  
  `./scripts/lab/run-formal-missing-backfill.sh --only a8-kaiwu-retry`

---

## Results matrix (this batch)

```text
OK   TiDB-wh100-a3/a4 @48G
OK   Kaiwu/CRDB/YB wh10；Kaiwu/CRDB wh100；A5×4
FAIL OceanBase wh10 / wh100；Yugabyte wh100
SKIP a8-kaiwu-retry
```
