# formal-missing-backfill-20261214-053157 — local copy

- Source batch: `/data/fyx/habench/generated/batch/formal-missing-backfill-20261214-053157`
- Copied: **11 OK** report dirs + `logs/` (3 FAIL job logs) + `results.tsv` / `done.txt`
- Failure analysis: `docs/FORMAL-MISSING-BACKFILL-FAILURE-ANALYSIS-20261214.md`

## OK reports

| label | report dir |
| --- | --- |
| TiDB-wh100-a3 | `tpcc-tidb-wh100-stress-1h-20261214053502` |
| TiDB-wh100-a4 | `tpcc-tidb-wh100-stress-1h-20261214080112` |
| KaiwuDB-wh10 | `tpcc-kaiwudb-wh10-stress-1h-20261214102628` |
| CockroachDB-wh10 | `tpcc-cockroachdb-wh10-stress-1h-20261214114604` |
| Yugabyte-wh10 | `tpcc-yugabyte-wh10-stress-1h-20261214125956` |
| KaiwuDB-wh100 | `tpcc-kaiwudb-wh100-stress-1h-20261214141704` |
| CockroachDB-wh100 | `tpcc-cockroachdb-wh100-stress-1h-20261214174837` |
| KaiwuDB-sb1h | `sysbench-kaiwudb-stress-64-1h-20261215023647` |
| OceanBase-sb1h | `sysbench-oceanbase-stress-64-1h-20261215033836` |
| CockroachDB-sb1h | `sysbench-cockroachdb-stress-64-1h-20261215043820` |
| Yugabyte-sb1h | `sysbench-yugabyte-stress-64-1h-20261215053949` |

## FAIL (logs only)

| label | reason |
| --- | --- |
| OceanBase-wh10 | tenant memory limit |
| OceanBase-wh100 | ob_query_timeout 10s |
| Yugabyte-wh100 | ensureIndexes admin terminate |
