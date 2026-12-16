# Lab issue tracker (dbench-harness formal / 75-77)

| ID | Title | Status |
| --- | --- | --- |
| [TIDB-WH100-CGROUP-OOM](TIDB-WH100-CGROUP-OOM.md) | TiDB TPC-C wh100 LoadData killed by medium-8c32g memcg | **verified@48G**（missing-backfill A3/A4 OK） |
| [OCEANBASE-TPCC-LOADDATA](OCEANBASE-TPCC-LOADDATA.md) | OB TPC-C LoadData：tenant memory / ob_query_timeout | **open** |
| [YUGABYTE-WH100-ENSUREINDEX](YUGABYTE-WH100-ENSUREINDEX.md) | YB wh100 ensureIndexes 被管理员中断联接 | **open** |
| [IOTDB-TSBS-HA-RPO](IOTDB-TSBS-HA-RPO.md) | IoTDB TSBS-HA RPO missing after node-process | **accepted**（报告声明不一致） |
| [KAIWU-TSBS-HA-RTO](KAIWU-TSBS-HA-RTO.md) | Kaiwu TSBS-HA RTO; write-driver treated breaker as fatal | **retest-blocked**（lab lock；需 `--only a8-kaiwu-retry`） |
| [IOTDB-TSBS-HA-RPO-RECORD](IOTDB-TSBS-HA-RPO-RECORD.md) | 记录文：IoTConsensus=最终一致；报告声明即可 | archived |

Campaign-wide: [A1-A8-FORMAL-FAILURE-ANALYSIS-20261209.md](../A1-A8-FORMAL-FAILURE-ANALYSIS-20261209.md).  
Missing-backfill failures: [FORMAL-MISSING-BACKFILL-FAILURE-ANALYSIS-20261214.md](../FORMAL-MISSING-BACKFILL-FAILURE-ANALYSIS-20261214.md).
