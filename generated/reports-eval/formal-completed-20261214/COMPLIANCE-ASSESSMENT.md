# Formal completed reports — compliance assessment

- Local copy: `/home/blackhole/project/go/src/github.com/habench/generated/reports-eval/formal-completed-20261214` (**44** OK report dirs from formal + TiDB backfill + gap-rerun)
- Formal L2-lite strict: **44 PASS / 0 FAIL**
- Artifact basics (md/html/tps): **44/44**

## Verdict

**L2 门禁全部通过**（md/html/tps、`tps_series`↔`tps_stats`、`data_paths`、host_metrics、`serviceLatMs`）。

上架（`check-upload`）仍有软问题：几乎全部报告含实验室路径/IP（`/data/fyx`、`10.110.105.*`），拷站前需清洗或发布流水线改写 `report_dir`。

硬件章节：HA 报告为「## 4. 数据库节点硬件配置」；压力/TSBS 多为「## 3.…」——内容在，编号不同，不按缺失计。

## Soft / upload tallies

- `upload:lab_path_or_ip_in_md`: 44（全部）

## Hard / strict tallies

- (none)

## By batch source

### formal-a-a1 (2/2 L2 PASS)

| label | report | L2 | notes |
|---|---|---|---|
| MySQL | `tpcc-mysql-wh10-stress-1h-20261209092033` | **PASS** | avgTPS≈536.7 · tpmC✓ |
| PostgreSQL | `tpcc-postgresql-wh10-stress-1h-20261209081959` | **PASS** | avgTPS≈1047.0 · tpmC✓ |

### formal-a-a2 (2/2 L2 PASS)

| label | report | L2 | notes |
|---|---|---|---|
| MySQL | `tpcc-mysql-wh10-stress-1h-20261209112432` | **PASS** | avgTPS≈533.2 · tpmC✓ |
| PostgreSQL | `tpcc-postgresql-wh10-stress-1h-20261209102351` | **PASS** | avgTPS≈1058.6 · tpmC✓ |

### formal-a-a3 (2/2 L2 PASS)

| label | report | L2 | notes |
|---|---|---|---|
| MySQL-wh50 | `tpcc-mysql-wh50-stress-1h-20261209133358` | **PASS** | avgTPS≈495.1 · tpmC✓ |
| PostgreSQL-wh50 | `tpcc-postgresql-wh50-stress-1h-20261209123119` | **PASS** | avgTPS≈1480.5 · tpmC✓ |

### formal-a-a4 (2/2 L2 PASS)

| label | report | L2 | notes |
|---|---|---|---|
| MySQL | `tpcc-mysql-wh100-stress-1h-20261209155802` | **PASS** | avgTPS≈493.7 · tpmC✓ |
| PostgreSQL | `tpcc-postgresql-wh100-stress-1h-20261209145106` | **PASS** | avgTPS≈1311.7 · tpmC✓ |

### formal-a-a5 (2/2 L2 PASS)

| label | report | L2 | notes |
|---|---|---|---|
| MySQL | `sysbench-mysql-stress-64-1h-20261209183340` | **PASS** | avgTPS≈21315.0 |
| PostgreSQL | `sysbench-postgresql-stress-64-1h-20261209173430` | **PASS** | avgTPS≈33873.3 |

### formal-a-a6 (7/7 L2 PASS)

| label | report | L2 | notes |
|---|---|---|---|
| CockroachDB | `sysbench-cockroachdb-stress-64-8h-20261211115411` | **PASS** | avgTPS≈9077.8 |
| KaiwuDB | `sysbench-kaiwudb-stress-64-8h-20261210194705` | **PASS** | avgTPS≈7525.7 |
| MySQL | `sysbench-mysql-stress-64-8h-20261210033903` | **PASS** | avgTPS≈19656.7 |
| OceanBase | `sysbench-oceanbase-stress-64-8h-20261211035144` | **PASS** | avgTPS≈10353.4 |
| PostgreSQL | `sysbench-postgresql-stress-64-8h-20261209193652` | **PASS** | avgTPS≈27970.3 |
| TiDB | `sysbench-tidb-stress-64-8h-20261210114138` | **PASS** | avgTPS≈7069.9 |
| Yugabyte | `sysbench-yugabyte-stress-64-8h-20261211195822` | **PASS** | avgTPS≈185.9 |

### formal-a-a7 (12/12 L2 PASS)

| label | report | L2 | notes |
|---|---|---|---|
| IoTDB-s1-r | `tsbs-iotdb-scenario-1-read-20261212052033` | **PASS** | avgTPS≈56294.9 |
| IoTDB-s1-w | `tsbs-iotdb-scenario-1-write-20261212051232` | **PASS** | avgTPS≈46566.3 |
| IoTDB-s2-r | `tsbs-iotdb-scenario-2-read-20261212053758` | **PASS** | avgTPS≈51218.3 |
| IoTDB-s2-w | `tsbs-iotdb-scenario-2-write-20261212052833` | **PASS** | avgTPS≈51160.0 |
| KaiwuDB-s1-r | `tsbs-kaiwudb-scenario-1-read-20261212040920` | **PASS** | avgTPS≈65731.7 |
| KaiwuDB-s1-w | `tsbs-kaiwudb-scenario-1-write-20261212040133` | **PASS** | avgTPS≈66344.9 |
| KaiwuDB-s2-r | `tsbs-kaiwudb-scenario-2-read-20261212042624` | **PASS** | avgTPS≈87777.6 |
| KaiwuDB-s2-w | `tsbs-kaiwudb-scenario-2-write-20261212041713` | **PASS** | avgTPS≈52923.8 |
| TDengine-s1-r | `tsbs-tdengine-scenario-1-read-20261212044535` | **PASS** | avgTPS≈173766.6 |
| TDengine-s1-w | `tsbs-tdengine-scenario-1-write-20261212043726` | **PASS** | avgTPS≈173497.6 |
| TDengine-s2-r | `tsbs-tdengine-scenario-2-read-20261212050259` | **PASS** | avgTPS≈172706.5 |
| TDengine-s2-w | `tsbs-tdengine-scenario-2-write-20261212045341` | **PASS** | avgTPS≈170327.8 |

### formal-a-a8 (5/5 L2 PASS)

| label | report | L2 | notes |
|---|---|---|---|
| CockroachDB-sb | `sysbench-cockroachdb-ha-1h-q500-20261212120517` | **PASS** | avgTPS≈498.4 · RTO=0 ms |
| KaiwuDB-sb | `sysbench-kaiwudb-ha-1h-q500-20261212085425` | **PASS** | avgTPS≈496.6 · RTO=1.34 min |
| OceanBase-sb | `sysbench-oceanbase-ha-1h-q500-20261212095933` | **PASS** | avgTPS≈499.1 · RTO=0 ms |
| TiDB-sb | `sysbench-tidb-ha-1h-q500-20261212110110` | **PASS** | avgTPS≈496.5 · RTO=1.11 min |
| Yugabyte-sb | `sysbench-yugabyte-ha-1h-q500-20261212130824` | **PASS** | avgTPS≈498.8 · RTO=0 ms |

### gap-rerun (5/5 L2 PASS)

| label | report | L2 | notes |
|---|---|---|---|
| InfluxDB-s1-r | `tsbs-influxdb-scenario-1-read-20261214004903` | **PASS** | avgTPS≈9996.3 |
| InfluxDB-s1-w | `tsbs-influxdb-scenario-1-write-20261214004137` | **PASS** | avgTPS≈9998.2 |
| InfluxDB-s2-r | `tsbs-influxdb-scenario-2-read-20261214010619` | **PASS** | avgTPS≈10003.1 |
| InfluxDB-s2-w | `tsbs-influxdb-scenario-2-write-20261214005631` | **PASS** | avgTPS≈9997.6 |
| TDengine-tsbs | `tsbs-tdengine-ha-1h-20261214023059` | **PASS** | avgTPS≈9950.9 |

### tidb-backfill (5/5 L2 PASS)

| label | report | L2 | notes |
|---|---|---|---|
| a8|TiDB-sb | `sysbench-tidb-ha-1h-q500-20261213022927` | **PASS** | avgTPS≈496.8 · RTO=1.09 min |
| a5|TiDB | `sysbench-tidb-stress-64-1h-20261212172038` | **PASS** | avgTPS≈8855.0 |
| a6|TiDB | `sysbench-tidb-stress-64-8h-20261212182330` | **PASS** | avgTPS≈7017.5 |
| a2|TiDB | `tpcc-tidb-wh10-stress-1h-20261212141052` | **PASS** | avgTPS≈267.7 · tpmC✓ |
| a3|TiDB-wh50 | `tpcc-tidb-wh50-stress-1h-20261212152513` | **PASS** | avgTPS≈324.9 · tpmC✓ |

## Suite completeness (not L2)

| Suite | Status | Notes |
|---|---|---|
| A1 | complete | PG+MySQL OK |
| A2 | partial | PG/MySQL OK; TiDB wh10 backfill OK; other DBs not in this formal cut |
| A3 | partial | PG/MySQL wh50 OK; TiDB wh50 backfill OK; wh100 pending@48G |
| A4 | partial | PG/MySQL wh100 OK; TiDB wh100 FAIL/pending |
| A5 | partial | PG/MySQL + TiDB backfill OK; others missing in formal |
| A6 | complete | 7/7 OK |
| A7 | complete* | Kaiwu/TDengine/IoTDB formal OK; Influx gap-rerun OK |
| A8 sb-HA | complete | 5/5 OK |
| A8 tsbs-HA | partial | TDengine OK; IoTDB FAIL(RPO); Kaiwu FAIL(retest queued) |

## Recommendation

1. **可归档**：已拷贝的 OK 报告满足 formal L2 证据链，可作战役成果底稿。
2. **不可直接上站**：统一去掉 `source_ref`/`JDBC` 中的实验室绝对路径与内网 IP，或发布时改写。
3. **对照页**：A2–A5/A8-tsbs 未齐套，禁止出「七库对照」；A6 / A7(场景1–2)/A8-sysbench 可进入对照生成。
4. **补测中**：TiDB wh100@48G、Kaiwu TSBS-HA retry 完成后追加拷贝与复评。
