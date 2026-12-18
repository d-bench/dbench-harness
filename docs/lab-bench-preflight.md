# 数据库测评前置检查（Bench Preflight）

对齐单次正式测试流程（`docs/single-run-automation-flow.excalidraw`）步骤 **1 / 4**。  
**不含** 2a 进程重装 / 清空重建本身（那是单独运维动作）。

## 脚本

```bash
# 推荐：基础 7 库连通/进程/集群 + 测评门禁
./scripts/lab/check-bench-preflight.sh --base

./scripts/lab/check-bench-preflight.sh --base --profile medium-8c32g
./scripts/lab/check-bench-preflight.sh --base --profile large-16c64g --strict-cgroup   # A4
./scripts/lab/check-bench-preflight.sh --db oceanbase,cockroachdb --min-disk-gb 100
```


| 退出 | 含义 |
|------|------|
| `0` | 无 `FAIL`（可有 `WARN`） |
| `1` | 存在 `FAIL` → **禁止进入 Ax** |

须在**宿主机网络**执行（非 Cursor sandbox）。

## 检查项 ↔ 流程需求

| 类别 | 检查 | 失败策略 |
|------|------|----------|
| 连通/进程/集群 | `--base` → `check-7db-lab --process --cluster` | FAIL |
| SSH 采集通道 | 三节点 `:2233` + `/tmp` 可写探针 | FAIL |
| 磁盘余量 | `/data/fyx/ssd` avail ≥ `MIN_DISK_GB`（默认 80） | FAIL |
| **node.env** | 各节点 `/data/fyx/dbench-harness/node.env.<db>` 可读、非坏自指软链、含 `DBENCH_*`（Kaiwu/OB/CRDB/YB 等 isolate 依赖） | FAIL |
| data_paths | 各库 hint 路径存在且可 `du`（L2 目录增长） | FAIL if missing |
| cgroup | leaf 存在；`procs>0`；可选 profile | 默认 WARN；`--strict-cgroup` → FAIL |
| 版本 | SQL `version()` 可读 | WARN if empty |
| 连接数 | `max_connections` ≥ `SUT_THREADS_HINT`（默认 80） | FAIL if below |
| OB 内存 | 尽力读 `memory_limit` | WARN |
| CRDB license | 尽力读 enterprise.license | WARN if unset |
| 驱动 JVM | 本机 Java 17 优先 | WARN |

### node.env（isolate / recover）

`ensure-up` 对 KaiwuDB / OceanBase / CockroachDB / Yugabyte 等会优先跑 `*-recover.sh`，必须能 `source` 带 **`DBENCH_*`** 的 `node.env.<db>`。  
曾出现改名后 **自指坏链**（`node.env.x -> node.env.x`）或只剩旧 **`HAB_*`**，导致正式轮次 wipe 后永远起不来。开跑前看 preflight 的 `node.env` 段；修复写真实文件并链到 `scripts/ha-node/`、`scripts/lab-start/`。

## 注意事项（重跑必读 · 2026-12-07）

`followup-1-4`（2026-12-04 起）里，A2 Yugabyte wh10、A4 CockroachDB wh100、A6 前 6 库实验都已 **COMPLETED** 且有 `report.md`，仍被 `--require-report-gate` 记 **FAIL rc=2**。Phase2 IoTDB/TDengine 根本没启动。原样重跑当前 suite YAML **过不了**质量门禁。重跑前先改下面两项，再打包部署到实验室。

### 1. 数据目录必须写进实验，否则 `data_paths` 为空

`HostMetricsRemoteCollector.resolveDataPaths` 只在下面二者至少有一个时，才用 `config/db-capabilities.yaml` 的 `data_paths_hint` 调 `host_metrics_collector.sh --paths`：

- `experiment.databaseId`（如 `yugabyte` / `cockroachdb` / `postgresql`）
- 或 `report.dataPaths`

按实验名推断（`inferCgroupDb`）**只用于 cgroup**，不填数据目录。

A2 / A4 / A6 正式 YAML（`generated/compare/tpcc/tpcc-*-wh{10,100}-stress-1h.yaml`、`generated/compare/sysbench-stress/sysbench-*-stress-64-8h.yaml`）目前只有 `collectHostMetrics: true`，没有 `databaseId` / `dataPaths`。结果是 `datadir_size.json` 里 `data_paths: []`，节点 `bytes_before/after=0`。磁盘写 IO 有数，不等于目录增长证据。

门禁行为（`scripts/lab/lib/bench-flow-common.sh`）：`data_paths` 为空默认只是 **WARN**；`--require-report-gate` / `DBENCH_REQUIRE_REPORT_GATE=1` 会把该 WARN **升成 FAIL**（日志：`REPORT GATE FAIL … soft→strict datadir_size.data_paths`）。有 `report.md` 也不算 OK。

重跑前：

1. 给每个正式 YAML 补上对应 `databaseId`（或显式 `report.dataPaths`，路径与 capabilities hint 一致）。
2. 在实验室用**当前仓库** `mvn -Dskip.ui=true -DskipTests package`，确认跑的是含 `resolveDataPaths` 的 jar，而不是旧包。
3. 抽查新报告 `datadir_size.json`：`data_paths` 非空，且 `bytes_before/after` 来自该次窗口的 `du`。事后手改 JSON 不算厚证据。
4. 再开 `--require-report-gate`。未改 YAML 就开严门禁，会再次把已完成实验打成 FAIL。

### 2. `runExperiment.sh` 不要加 `-f`

`src/main/resources/runExperiment.sh` 把 **第一个参数**当作 YAML 路径。`scripts/lab/run-followup-queue-1-4.sh` 的 Phase2 现为：

```bash
bash ./runExperiment.sh -f "$yaml"
```

实验室日志是 `-f: no such file`，`experiment_rc=1`，没有报告。重跑 Phase2 前改成：

```bash
bash ./runExperiment.sh "$yaml"
```

短窗 YAML 仍须带 `# fault_type: node-process`，以及 `databaseId`（IoTDB/TDengine 的 hint 以 capabilities 为准；hint 为空的库要单独写 `report.dataPaths`，否则同样过不了严门禁）。

### 3. 这次不必当成「库跑崩了」再全量重砸

| 项 | 实况 | 重跑时 |
|----|------|--------|
| A4 CRDB wh100 | `-Xmx8g` 下已 COMPLETED，平均 TPS ~1416，无 OOM | 只为补 `data_paths` 时才重跑；不要按旧 OOM 结论清库重砸 |
| A2 YB / A6 前 6 库 | 负载已完成，FAIL 仅门禁 | 先改 YAML + 新 jar，再重跑需要厚证据的库 |
| Phase2 | 调用参数错误，未注入 | 去掉 `-f` 后重跑短窗 |
| TiDB `max_connections=0` | preflight FAIL，被 `CONTINUE_ON_ERROR=1` 放过 | 要硬预检时修连接数并设 `DBENCH_PREFLIGHT_HARD=1` |

### 4. 每轮默认清数据目录并重装（正式 + 冒烟）

正式 `run-a-suite.sh` 与冒烟 `run-a-suite-mock.sh` / `run-a1-a8-full-smoke.sh` **默认**在每个库开跑前：

1. 轮次隔离（停其它库）
2. **wipe** 目标库实验室数据目录（见 `isolate-node.sh wipe`）
3. 再 `ensure-up` + 必要的集群 init（KaiwuDB / CockroachDB / TDengine dnode、MySQL root/test 等）

这样 TPC-C / sysbench / TSBS 不会吃到上一轮残留仓库或 sbtest 表。

显式关闭（保留历史数据）：

```bash
./scripts/lab/run-a-suite.sh --suite a2 --no-reinstall
DBENCH_REINSTALL_DB=0 ./scripts/lab/run-a-suite-mock.sh --suite a5 --mode load
```

`DBENCH_REINSTALL_DB` 默认 `1`。清库路径对齐 `docs/lab-db-ops-runbook.md`（如 PG `/data/fyx/ssd/postgres`、MySQL `/data/fyx/ssd/mysql-data`、CRDB `cockroachdb-data*`、YB `node*` base_dir）。OceanBase / TiDB 为数据目录级 wipe + 拉起；极复杂的 obd destroy/redeploy 仍可按 runbook 手工做。

冒烟 sysbench YAML 已改为 `recreateSchema: true`，以便空库后重建表。

Yugabyte wipe 后必须先在种子节点（默认 `.75`）**无 `--join` bootstrap**，再让 `.76/.77` 以 `DBENCH_JOIN_OVERRIDE=<seed>` 加入。`yugabyte-start.sh` 在 `DBENCH_YB_SEED=1` 或 base_dir 无 master 数据时会清掉 `DBENCH_JOIN`；`isolate-round-db.sh` 按 seed→peer 顺序 ensure-up。

MySQL wipe 后 `mysqld --initialize-insecure` 只有 socket 上的空密码 `root@localhost`。客户端必须带 `/data/fyx/mysql/my.cnf`（socket=`/data/fyx/ssd/mysql-data/mysql.sock`，不是 `/tmp/mysql.sock`）。`cluster-init` 等到 socket ping 成功后建 `root@'%'`（及 `127.0.0.1` / `.75`）、设密 `root`、建 `test`，并用 TCP `-h127.0.0.1` / `-h10.110.105.75` 校验；失败应中断 isolate（不可 `|| true`），否则 DbenchHarness preflight 会报 Host is not allowed to connect。

TiDB wipe 后 `run_pd.sh` 的 `--initial-cluster` 含 75/76/77：**必须先三节点 PD 齐（:2379）再起 TiKV/tidb**，否则首节点 `recover_failed` / `get TSO failed` / verify not ready。`isolate-round-db` 对 tidb 分 `DBENCH_TIDB_STAGE=pd` → `kv`；wipe 后 datadir `chown fengyouxu`。OceanBase wipe 后 datadir 须 `chown fengyouxu`（否则 observer 秒退 → cgroup `procs=0`）。CockroachDB ensure-up 必须 detach（`setsid`/`recover`+timeout），否则 SSH 会卡在 `cockroach start --background`；三节点进程起来后再 `cockroach init`。

A7 TSBS / A8 必须在 `runExperiment` 前走 `dbench_isolate_round`（与 A2/A5 相同）。OLTP isolate 的 `stop-others` 会停掉时序库；若不 isolate，TSBS preflight 全是 connection refused。TDengine 就绪需 `taosd:6030` + `taosadapter:6042`（YAML 直连 6042）；KaiwuDB 各节点监听端口不同（26267/26268/26269）。Influx wipe 后禁止复用旧 `admin-token.txt`（会 401），ensure-up 须 `influxdb3 create token --admin` 再回填 YAML。

IoTDB 两点坑：
1. `datanode-env.sh` / `confignode-env.sh` 里空的 `MEMORY_SIZE=` 会清掉环境变量，回退到整机一半堆（约 370G）。ensure-up 写入 conf：`medium-8c32g` 默认 **12G/JVM**（CN+DN 同 cgroup 共 32G；`DBENCH_IOTDB_MEMORY_SIZE` 可覆盖）。
2. `node.env.iotdb` 的 `DBENCH_START_CONFIGNODE=0` 会盖掉 recover 入参；且集群 Raft peers=75/76/77，**只起 seed ConfigNode 选不出 leader**（:10710 不开）。`isolate-round-db` 对 iotdb 分两阶段：先全节点 `DBENCH_IOTDB_STAGE=confignode`（等 :10720），再 `datanode`（等 :6667）。

### 5. 轮次隔离依赖 lab-start / recover 路径与 cgroup 解析器

`dbench_isolate_round` → `isolate-round-db.sh` → `isolate-node.sh`。`ensure-up` 必须能找到启动脚本；部署到 75/76/77 时至少同步：

- `scripts/lab/lib/bench-flow-common.sh`、`scripts/lab/lib/isolate-node.sh`、`scripts/lab/isolate-round-db.sh`
- `scripts/lab-start/*-start.sh`（或扁平 `/data/fyx/dbench-harness/lab-start/`）
- `scripts/ha-node/*-recover.sh`（或 `/data/fyx/dbench-harness/*-recover.sh`）
- `scripts/cgroup/resolve_profile.py` + 旁路 `resource-profiles.yaml`（部署目录下的解析器若只按 `parents[2]/config` 会落到不存在的 `/data/fyx/config/...`，报 `cannot resolve profile medium-8c32g`）

隔离会先停其它库。若 ensure-up 失败，实验室会留下大量 DOWN 端口；重跑前先把 7 库 + IoTDB/Influx 起齐，并清掉残留 `/tmp/dbench-harness-lab.lock`。

### 6. `benchmark.log` 体积与报告生成

`target/run/benchmark.log` 跨批次追加，可涨到数 GB。`generate_ha_report.py` 对大文件只扫末尾 `DBENCH_BENCHMARK_LOG_TAIL_BYTES`（默认 256MiB）并按时间窗提前结束；勿再对整文件线性扫。冒烟/正式前若已 >100MB，可 `: > target/run/benchmark.log` 原地截断（JVM `O_APPEND` 可继续写）。关闭优化：`DBENCH_BENCHMARK_LOG_SEEK=0`。

### 7. 主机指标脚本与 `databaseId` 必须同批上线

Java 上传并执行带 `--cgroup-db` 的 `scripts/ha-node/host_metrics_collector.sh`。三节点 `/data/fyx/dbench-harness/host_metrics_collector.sh` 或仓库同路径须是新版。IoTDB / InfluxDB 的 `data_paths_hint` 现为 `/data/fyx/ssd/iotdb-data`、`/data/fyx/ssd/influxdb-data`。A8 流程冒烟 YAML 可关 snapshot/verify；正式 1h A8 仍须 `accountingHa`。

## 仍不在本检查内（须另做）

- 2a 停库→清数据→init（见 `docs/lab-db-ops-runbook.md`）
- 2b `inspectLoad` PK/索引硬检（装数路径）
- 3 参数 apply/读回快照
- 7 L2 报告门禁（跑后 `check-upload`）
- cgroup **硬匹配** profile：用 `run-a-matrix-all.sh --verify-cgroup --suite aN`

## 接入正式跑批

```bash
# 单套件 + 门禁（推荐）
./scripts/lab/run-a-suite.sh --suite a2 --preflight --require-report-gate --require-complete

# 矩阵正式路径（锁 + 预检 + L2-lite + 齐套 + cgroup 回滚）
./scripts/lab/run-a-matrix-all.sh --suite a2 --formal

# 端到端封装（同上 --formal）
./scripts/lab/run-bench-flow.sh --suite a2
```

| 开关 | 作用 |
|------|------|
| `--preflight` | 开跑前执行本脚本 `--base` |
| `--require-report-gate` | 无 `tps_series` / 严模式下缺 host·datadir → 不计 OK |
| `--require-complete` | 声明库未全 OK → 跳过 compare，标 PARTIAL |
| `--formal`（matrix） | 上述门禁 + lab lock + cgroup rollback |

## Agent skill

`dbench-harness-lab-db-health`：测评 / preflight 场景优先跑本脚本（建议带 `--base`）。
