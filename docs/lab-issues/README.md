# Lab issue tracker (habench formal / 75-77)

| ID | Title | Status |
| --- | --- | --- |
| [TIDB-WH100-CGROUP-OOM](TIDB-WH100-CGROUP-OOM.md) | TiDB TPC-C wh100 LoadData killed by medium-8c32g memcg | open → retest @ `medium-8c48g` |
| [IOTDB-TSBS-HA-RPO](IOTDB-TSBS-HA-RPO.md) | IoTDB TSBS-HA RPO missing after node-process | **accepted**（报告声明不一致） |
| [KAIWU-TSBS-HA-RTO](KAIWU-TSBS-HA-RTO.md) | Kaiwu TSBS-HA RTO; write-driver treated breaker as fatal | **retest-queued** |
| [IOTDB-TSBS-HA-RPO-RECORD](IOTDB-TSBS-HA-RPO-RECORD.md) | 记录文：IoTConsensus=最终一致；报告声明即可 | archived |

Campaign-wide write-up: [A1-A8-FORMAL-FAILURE-ANALYSIS-20261209.md](../A1-A8-FORMAL-FAILURE-ANALYSIS-20261209.md).  
Missing-matrix + TiDB 48G backfill: `scripts/lab/run-formal-missing-backfill.sh`.
