# 问题记录：IoTDB TSBS-HA — 故障后 RPO 丢点

| 字段 | 内容 |
| --- | --- |
| ID | `IOTDB-TSBS-HA-RPO` |
| 状态 | **accepted**（报告声明最终一致；不改 Ratis） |
| 分类 | 内核 / HA 数据一致性（非 harness） |
| 故障类型 | `node-process`（`iotdb-inject.sh`） |
| 实验 | `tsbs-iotdb-ha-1h` |
| 关联 | [A1-A8-FORMAL-FAILURE-ANALYSIS](../A1-A8-FORMAL-FAILURE-ANALYSIS-20261209.md) §1 |

## 结论

IoTDB 在单节点进程故障注入后 **业务 RTO 可恢复**（~50–56s），但 **per-fault RPO 校验持续失败**（写入计数 vs 库内 accounted 有 missing）。已在正式战役与 2026-12-14 gap 重跑中两次命中同一失败门禁。

## 证据对比

| 批次 | cycle1 missing | cycle2 missing | RTO |
| --- | ---: | ---: | --- |
| Formal 2026-12-12 | 4000 | 46110 | ~50s |
| Gap 2026-12-14 | **52460** | **6000** | 50s / 56s |

Gap 实验 ID：`tsbs-iotdb-ha-1h-20261214012739`  
日志：`generated/batch/formal-gap-rerun-20261214-003949/gap-rerun.log`

失败原文：
`Per-fault RPO verify failed: cycle 1 ... missing=52460; cycle 2 ... missing=6000`

## 非原因

- 非 isolate / preflight / cgroup
- 非 RTO 超时（两轮均 recovered）
- 非报告门禁（实验在 VERIFY 阶段即 FAILED）

## 默认一致性结论

实验室：`data_replication_factor=2`，**未改** `data_region_consensus_protocol_class` → 产品默认 **IoTConsensus（异步复制 / 最终一致）**。  
`read_consistency_level=strong` 仅约束读 leader，**不**提供强写一致。  
因此节点 kill 后 RPO missing **符合该模型预期**。详见完整记录文：[IOTDB-TSBS-HA-RPO-RECORD.md](IOTDB-TSBS-HA-RPO-RECORD.md)。

## 处置（2026-12-14）

**在报告中声明不一致即可**，不切换 Ratis、不放宽为「假装通过」。

- HA 报告抬头 / 场景说明 / RPO 节写入 **一致性模型声明**（`generate_ha_report.iotdb_eventual_consistency_note`）
- `tsbs-iotdb-ha-1h.yaml`：`report.onFailed: true`，失败也出报告并归档声明
- 测评结论：**不声明强写一致 / 零 RPO**；以 RTO 与吞吐恢复为主，RPO 仅观测披露
