# A1–A8 formal failure analysis (batch `a1-a8-formal-20261209-081630`)

Campaign + TiDB backfill (`tidb-formal-backfill-20261210-032455`).  
Classification: **harness** (runner/config) vs **kernel** (DB under fault or load).

## Summary

| Class | Jobs | Verdict |
| --- | --- | --- |
| harness | A2–A5 early TiDB (PD 2/3 + CONTINUE abort) | Fixed in isolate/preflight; most TiDB backfilled OK |
| harness | A7 InfluxDB ×4 | Missing formal `password` token fill after wipe → HTTP 401 |
| **kernel** | A8 IoTDB-tsbs | HA verify **RPO** miss after `node-process` cycles |
| **kernel** | A8 TDengine-tsbs | HA cycle2 **RTO** recovery timeout (TPS≈0) |
| **kernel** | A8 KaiwuDB-tsbs | HA cycle2 **RTO** timeout (replica RPC / breaker open) |
| **kernel** (resource) | TiDB wh100 ×2 (A3/A4) | **cgroup OOM** kill tidb-server under medium-8c32g — see [lab-issues/TIDB-WH100-CGROUP-OOM.md](lab-issues/TIDB-WH100-CGROUP-OOM.md) |

Fault type for A8 HA jobs: **`node-process`** (inject kill DB processes + recover), not power-off.

---

## Kernel-caused failures (record)

### 1. IoTDB — TSBS HA RPO (`tsbs-iotdb-ha-1h`) — **已复现确认**

- **Suite**: A8 · fault_type=`node-process`
- **What worked**: isolate OK; cycle1/2 inject+recover completed; failover RTO measured (~50–56s).
- **Fail gate**: VERIFY **RPO** accounting（业务 RTO 已恢复，数据账对不上）
- **Formal (2026-12-12)**:
  - cycle1 missing=**4000**；cycle2 missing=**46110**
- **Gap re-run confirm (2026-12-14 `tsbs-iotdb-ha-1h-20261214012739`)**:
  - cycle1: expected=19972000 actual=19919540 **missing=52460**；RTO≈50s（inject 77）
  - cycle2: expected=35787000 actual=35781000 **missing=6000**；RTO≈56s（inject 75）
  - cycle2 注入后短暂 `TSBS JDBC writer connection lost ... Cannot get id for statement after reconnecting`，随后 TPS 回稳
- **Kernel read**: `node-process` 后集群能恢复吞吐（RTO 过），但 **per-fault RPO 持续丢点**（两次战役均 VERIFY FAIL）。属 IoTDB 在故障窗口内写入耐久/副本一致问题，非 harness。
- **Not harness**: preflight/isolate/report path OK；失败点固定在 RPO verify。

### 2. TDengine — TSBS HA RTO (`tsbs-tdengine-ha-1h`)

- **Suite**: A8 · fault_type=`node-process`
- **Fail gate**: cycle2 RTO detection — recovery timeout  
  - last smoothed TPS≈**2.9** (need ≥0.70×steady ≈6959; steady≈9942)
- **Symptoms**: many `http://10.110.105.75:6042` **Read timed out** during/after fault window.
- **Kernel read**: After peer inject, remaining service did not restore write throughput to steady band within RTO window (REST path stalled).
- **Contrast**: same suite relational insert-HA jobs OK.

### 3. KaiwuDB — TSBS HA RTO (`tsbs-kaiwudb-ha-1h`)

- **Suite**: A8 · fault_type=`node-process`
- **Formal**: cycle1 OK；cycle2 RTO timeout（breaker open / replicas failed）。
- **Gap 2026-12-14**：cycle1 即 RTO timeout；写驱动约 +25s 将 `breaker open` 误判为 non-connection 自杀。
- **Harness 修复**：`JdbcConnectionErrors` + `TsbsJdbcWritePool` 将 replica/breaker 视为 HA 瞬时错误，stop 前持续重试；补测组 `a8-kaiwu-retry`（见 [KAIWU-TSBS-HA-RTO](lab-issues/KAIWU-TSBS-HA-RTO.md)）。
- **内核读**：若驱动修好后仍 600s 回不到 0.70×steady，则仍为写路径切换不足（对照 sysbench-HA / TDengine TSBS-HA）。

### 4. TiDB — TPC-C wh100 LoadData (A3/A4) — **cgroup OOM**

- **Jobs**: `tpcc-tidb-wh100-stress-1h` ×2 (backfill + gap re-run 2026-12-14 both FAIL)
- **Fail phase**: PREPARING / LoadData (~2–5 min into warehouses=100; 24 load workers)
- **Client errors**: `Communications link failure` → `No operations allowed after statement closed` (JDBC after server death)
- **Root cause (kernel/host resource)**: `/dbench/tidb` **memory.max=32G** (`medium-8c32g`); PD+TiKV+tidb-server share one cgroup. During LoadData, **tidb-server anon-rss ≈31GB** → **Memory cgroup OOM kill tidb-server**.
  - Evidence `dmesg` (75): `2026-12-12 17:10/17:17` (backfill) and `2026-12-14 01:19:54` / `01:25:04` (gap re-run a3/a4) — `oom-kill ... task=tidb-server` under `oom_memcg=/dbench/tidb`.
  - `memory.events`: `oom_kill` incremented.
- **Why wh10/wh50 OK**: lower load footprint stays under 32G; wh100 LoadData peaks over the cap.
- **Not**: PD 2/3, auth, or JDBC socketTimeout=300s (fail at ~4 min, well under timeout).
- **Mitigation**: profile **`medium-8c48g`** via `run-formal-missing-backfill.sh` / `TIDB_WH100_PROFILE`.
- **Retest 2026-12-14/15**: A3+A4 wh100 @48G **OK**（peak mem 曾顶满 48G，未 OOM）。详见 [FORMAL-MISSING-BACKFILL-FAILURE-ANALYSIS-20261214.md](FORMAL-MISSING-BACKFILL-FAILURE-ANALYSIS-20261214.md)。

---

## Harness failures (for re-run after fix; not kernel)

### A7 InfluxDB ×4 — HTTP 401

- Wipe rotates `/data/fyx/ssd/influxdb-data/admin-token.txt`.
- Smoke calls `fill_influx_token`; formal `run-a-suite` did not → YAML `password: ""` → Java preflight 401.
- **Fix**: `dbench_fill_influx_yaml_token` after isolate in `run-a-suite` (shared in `bench-flow-common.sh`).

### Early A2–A5 TiDB — PD Up=2/3

- Fixed: wait PD stores 3/3; CONTINUE_ON_ERROR no longer aborted by `set -e` on preflight return.
- Backfill recovered wh10/wh50/A5/A6/A8; wh100 remains kernel/load above.

---

## Optimized gap re-run plan

Order (cheapest validation first, then kernel confirms):

1. **A7 Influx ×4** — harness fix validation (expect OK if token fill works).
2. **TiDB wh100 ×2** — kernel/load confirm (same YAML; isolate+reinstall).
3. **A8 TSBS-HA ×3** (IoTDB → TDengine → Kaiwu) — kernel confirm under `node-process`.

Runner: `scripts/lab/run-formal-gap-rerun.sh`  
Env: `DBENCH_CGROUP_PROFILE_FORCE=medium-8c32g`, `DBENCH_REINSTALL_DB=1`, `DBENCH_ISOLATE_DB=1`, per-job preflight, report gate.

Evidence pointers:

- Formal log: `generated/batch/a1-a8-formal-20261209-081630/formal.log`
- A7 results: `generated/batch/a-a7-20261212-040105/results.tsv`
- A8 results: `generated/batch/a-a8-20261212-055020/results.tsv`
- TiDB backfill: `generated/batch/tidb-formal-backfill-20261210-032455/backfill.log`
- Gap re-run: `generated/batch/formal-gap-rerun-20261214-003949/`
- **Tracked issue**: [lab-issues/TIDB-WH100-CGROUP-OOM.md](lab-issues/TIDB-WH100-CGROUP-OOM.md)
