# A1–A9 重跑计划（2026-12-07）

新批次追加，旧批次保留。dbench-harness 的 **A1 = TPC-C wh10 · 仅 PostgreSQL / MySQL**。站点上叫 A1 的 2026-07 Sysbench 64·1h **不是**这一套，禁止写进同一个对照。

实验室独占 75/76/77。A6 / A9 的 8h 不与其它重负载并行。

## 开跑前锁死

| 项 | 本轮 |
|----|------|
| 规格 | **8C32G · `DBENCH_CGROUP_PROFILE=medium-8c32g`** |
| 节点 | PostgreSQL / MySQL **×1**；其余 **×3**。这是规格差，报告里写明，不做同资源归一 |
| 例外 | 代码默认 A1=`small-4c16g`、A4=`large-16c64g`。本轮 **显式覆盖为 medium**。若 A9 真用 `large-16c64g`，**单独成批**，不与 A5/A6 横比 |
| 套件内 | 线程、混合比、仓数、预热、稳态时长不变。A5（1h）不代替 A6（8h）。参数或版本一变 → 新 `run_id` |
| 跑法 | 先 3–5 分钟冒烟，再正式。每库开跑前**默认 wipe 数据目录并重装**（`DBENCH_REINSTALL_DB=1`）；保留历史数据时显式 `--no-reinstall`。`--resume`；失败留原因。不要留下只有 `datadir_size`、没有 `report.md` 的空目录 |
| 对照 | 套件内该进的库都 COMPLETE 且过上传门禁后才生成。缺库不出「七库对照」 |

## 上架门禁（2026-12-15 后 `check-public` 不再豁免）

拷进 dbench.cn 之前：`pnpm reports:check-upload`。失败不得拷贝，不得写入 allowlist。

这轮已经因此卡住的，**生成器 / 正式 YAML 先补上再开跑**：

1. **`experiment.databaseId` 或 `report.dataPaths`**（对齐 `config/db-capabilities.yaml` 的 `data_paths_hint`）。`collectHostMetrics: true` 不够。按实验名推断只填 cgroup，不填目录。否则 `data_paths: []`，`cluster_bytes_before/after=0`，严门禁 FAIL。磁盘写 IO 有数不算目录增长。
2. **`statements.json`**：凡 `count>0`，`serviceLatMs > 0`。本轮 TiDB / YugabyteDB 的高计数 SELECT 仍是 0（`JdbcStatementMetrics` 会写出 0）。冒烟必须抽查；仍为 0 则先修计时，再开正式批。
3. **`tps_stats` 的 min/avg/max** 由 `tps_series` 计算。TPC-C 用「仅成功」口径，并带 tpmC（本轮曾见 PostgreSQL A2、MySQL A4 缺 tpmC）。
4. **对照页按 A5 模板**：硬件限制项/值表、各库 TPS 或 rows/s 图（`/reports/<id>/assets/…`）、主机资源、数据目录、语句统计。`report_dir` 写成 `/reports/<run_id>`，不要留 `/data/fyx/...` 或 `10.110.105.*`。
5. 最低 TPS 低于均值约 20% 的样本（本轮 OceanBase 8h、CockroachDB wh100）以及 YugabyteDB 均值掉到几百的样本，报告里直接标**抖动或显著偏离**。
6. 实验室打包当前仓库 jar 后再跑。Phase2 曾用 `runExperiment.sh -f`，脚本只认第一个参数为 YAML，会得到 `-f: no such file`。正式入口一律 `runExperiment.sh <yaml>`。
7. 冒烟不过门禁（空 `data_paths`、`serviceLatMs=0`、无 tpmC）→ **禁止**开 1h/8h。

## 各套件不要跑串

| 套件 | 锁住的负载 | 不要做成 |
|------|------------|----------|
| **A1** | TPC-C wh10，仅 PostgreSQL、MySQL | 扩成七库后仍叫 A1（七库是 A2） |
| **A2 / A4** | wh10 七库 / wh100 七库，仅成功 | 缺一库就出「七库对照」 |
| **A3** | PostgreSQL、MySQL、TiDB × wh50 和 wh100 | 与 A4 的 wh100 合成一张排名；把「补了两库」标成完整 A3 |
| **A5 / A6** | Sysbench 64 线程，1h / 8h，七库，无 HA | 用短跑代表长稳 |
| **A7** | IoTDB、KaiwuDB、InfluxDB、TDengine；场景 1–2 写+读分开；cpu-only | 与关系库 TPS 混排；场景 3/4 降规模仍叫 A7（用 `a7s34`） |
| **A8** | 仅分布式，约 1h，`node-process` + 插入会计对账 | 单机库进入；会计 RPO 写成 Jepsen；RTO 和吞吐混成一个结论 |
| **A9** | 8h 长稳 + 周期故障 + 对账 | 当成 A6 的替代；InfluxDB 标成有 HA |

A8：故障类型固定 **`node-process`**（该机该库全部进程，不是断电，也不是只停 SQL）。开跑前确认 IoTDB inject/recover 可用。KaiwuDB 在时序和关系里**只固定一种主场景**。

A8 关系侧本轮固定 **sysbench insert-only + accountingHa**（与现有 A8 YAML 一致），不在同一矩阵里再跑一套 TPC-C HA。

## 开跑顺序

```text
0  生成器补 databaseId/dataPaths → 实验室打包 jar
   冒烟 3–5 min（1 个 TPC-C + 1 个 sysbench + 1 个 TSBS）
   check-upload 抽查通过
1  A1 → A2 → A3 → A4     TPC-C；每套 --resume；齐套才 compare
2  A5 → A6               Sysbench；A6 单独占窗
3  A7（场景 1–2）         时序，不与 OLTP 混排
4  A8                    分布式 HA；IoTDB 脚本先冒烟
5  A9                    仅在 suite 落地且 A8 冒烟通过之后；与 A6 错峰
```

环境动作（沿用已验证流程，写在对应套件前，不改负载定义）：

- 默认每轮 `isolate-round --reinstall`：清目标库数据目录再拉起（见 `docs/lab-bench-preflight.md` §4）。不再依赖「手 DROP bmsql_*」来避开脏表；需要沿用旧仓时才 `--no-reinstall`。
- CockroachDB wipe 后会 `init` + `CREATE USER dbench-harness` / `GRANT admin`。驱动堆 `-Xms1g -Xmx8g`（4g 曾在 wh100 OOM；8g 本轮已跑完）。
- 预检 `check-bench-preflight.sh --base --profile medium-8c32g`。TiDB `max_connections=0` 本轮被 `CONTINUE_ON_ERROR` 放过；正式批要修到 ≥ 线程数，或显式记录豁免。cgroup 未装齐时不要假装已限额。

对照生成后、拷站前：

```bash
pnpm reports:check-upload --run <id>
pnpm reports:check-upload --compare <id>
```

通过才进 `dbench.cn/public/reports/`。旧 run 留在原目录，新 run 用新时间戳。

## 能否做完

**能做完 A1–A8 的负载本身**，前提是第 0 步先补上 `databaseId`/`dataPaths`，冒烟证明 `serviceLatMs` 和 tpmC，并且实验室按上面串行独占。不先改生成器就重跑，会再次 COMPLETE 后被门禁打成 FAIL，对照也不能上站。

**按现在仓库不能直接开 A9。** `run-a-suite.sh` 没有 `a9`（`all` 只到 A6；A7/A8 需显式 `--suite`）。A9 仍是计划：8h + 周期 `node-process` + 对账，Influx 只长稳。要排进本战役，先注册 suite 和 YAML，再单独占 3–4 天。

墙钟（串行、含装数，粗估）：

| 套件 | 墙钟 | 备注 |
|------|------|------|
| 冒烟 + 修生成器 | 0.5–1 天 | 不过则后面不算数 |
| A1 | ~3 h | 2 库 |
| A2 | ~0.5–1 天 | 7×wh10；YB 装数偏长 |
| A3 | ~0.5–1 天 | 6 个实验（3 库 × 2 仓） |
| A4 | ~1.5–2.5 天 | 7×wh100；KaiwuDB 装数曾到 ~1 h |
| A5 | ~8–12 h | 7×1h |
| A6 | ~2.5–3.5 天 | 7×8h，单独占窗 |
| A7 | ~0.5–1 天 | 4 库 × 场景 1–2 × 写+读 |
| A8 | ~1–2 天 | 分布式；不含 PG/MySQL/Influx |
| A9 | ~3–4 天 | **suite 未落地，不含在「现在就能跑完」里** |

A1–A8 独占大约 **8–12 天**。加上 A9 大约 **两周**。中间 CRDB license、YB 旧表、IoTDB 冷启动（大堆，recover 可到数分钟）会吃掉余量；用 `--resume` 续，不要整套推倒。

本轮 followup（2026-12-04～07）的 A2/A4/A6 **不作为本计划的合格批次**：实验多已 COMPLETED，但 `data_paths` 为空，部分 `serviceLatMs=0`，新 compare 缺 A5 模板章节。保留作旧批次，不覆盖、不标成七库已上架。
