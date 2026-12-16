# 记录：IoTDB TSBS-HA RPO 失败与默认一致性模型确认

| 字段 | 内容 |
| --- | --- |
| 日期 | 2026-12-14 |
| 问题 ID | [IOTDB-TSBS-HA-RPO](IOTDB-TSBS-HA-RPO.md) |
| 实验 | `tsbs-iotdb-ha-1h` · fault=`node-process` |
| 版本 | IoTDB **2.0.10**（实验室 `/data/fyx/iotdb/iotdb`） |
| 结论摘要 | **默认数据面共识为 IoTConsensus（异步复制 / 最终一致）**；实验室虽把 `data_replication_factor` 调到 2，**并未改为强一致写路径**。因此单节点 kill 后出现 RPO missing **符合该默认一致性模型预期**，不是 harness 误判。 |

---

## 1. 现象（已复现）

A8 正式战役与 gap 重跑均在 **VERIFY / per-fault RPO** 失败；业务 RTO 可恢复（约 50–56s）。

| 批次 | cycle1 missing | cycle2 missing |
| --- | ---: | ---: |
| Formal 2026-12-12 | 4,000 | 46,110 |
| Gap 2026-12-14 | 52,460 | 6,000 |

实验要求：`verify.accountingHa=true`，`rpoWindow=per-fault`，`maxRpoRequests=-1`（不允许丢点）。

---

## 2. 实验室实际参数（三节点一致）

文件：`/data/fyx/iotdb/iotdb/conf/iotdb-system.properties`（75/76/77 内容同构，仅地址不同）：

```properties
cluster_name=defaultCluster
schema_replication_factor=3
data_replication_factor=2
# 未显式配置：
#   data_region_consensus_protocol_class
#   schema_region_consensus_protocol_class
#   config_node_consensus_protocol_class
#   read_consistency_level
```

对照发行包模板 `iotdb-system.properties.template` / 官方文档默认值：

| 参数 | 产品默认 | 实验室实际 | 含义 |
| --- | --- | --- | --- |
| `data_replication_factor` | **1** | **2** | 数据副本数（实验室已抬高） |
| `schema_replication_factor` | 1 | **3** | 元数据副本数（实验室已抬高） |
| `data_region_consensus_protocol_class` | **`IoTConsensus`** | **未改 → 仍为 IoTConsensus** | 数据面共识 |
| `schema_region_consensus_protocol_class` | `RatisConsensus` | 未改 → Ratis | 元数据强一致 Raft |
| `config_node_consensus_protocol_class` | `RatisConsensus` | 未改 → Ratis | ConfigNode 强一致 |
| `read_consistency_level` | **strong** | 未改 → strong | **读**走 leader；不改变写复制语义 |

要点：**「默认」在官方语义下数据副本数为 1；实验室不是裸默认部署，但数据面共识协议仍是产品默认的 IoTConsensus。**

---

## 3. IoTConsensus 是否保证强一致？

官方与社区文档（Config Manual / 架构说明）对数据面协议的定性：

| 协议 | 典型用途 | 写一致语义 |
| --- | --- | --- |
| **IoTConsensus**（数据区默认） | 高吞吐时序写入 | **异步复制 → 最终一致（弱一致）** |
| **RatisConsensus** | ConfigNode / Schema；可选用于 DataRegion | **Raft 多数派确认 → 强一致** |
| SimpleConsensus | 单副本 | 单机语义 |

Timecho / IoTDB 架构材料明确：IoTConsensus 面向 IoT 高可用（两副本即可），**通过异步复制换吞吐**，提供最终一致甚至会话一致，**不是**「写成功即多数副本持久化」的线性一致写。

因此：

- `read_consistency_level=strong` 只约束 **读从 leader**，**不能**把 IoTConsensus 的写变成强一致。
- `data_replication_factor=2` 提高副本冗余与可用性，但在 **IoTConsensus + kill -9** 下，仍可能存在：客户端已计成功、异步复制尚未落到幸存副本 → **RPO missing**。

**回答「是不是默认就不保证一致性」：**

- 更精确的说法：**默认数据面不保证强写一致（strong write / linearizability），保证的是最终一致。**
- 元数据 / ConfigNode 默认用 Ratis，是强一致的。
- 实验室当前配置 = **弱一致数据面（IoTConsensus）+ 2 数据副本 + 强一致读偏好**，与「节点进程被杀后允许短暂丢未同步写」兼容。

若要用 dbench-harness 的 `accountingHa` / `maxRpoRequests=-1` 做「零丢点」验收，数据面需改为 **`RatisConsensus`**（并按官方要求配置合适的 `data_replication_factor`，通常奇数多数派），或放宽 RPO 门禁并在报告中声明「最终一致模型」。

---

## 4. 与本次失败的因果链

```
TSBS 持续写入（quiesceBeforeFault=false）
    → IoTConsensus 异步复制到副本
    → node-process 对某 DataNode SIGKILL
    → 未完成复制的批次在幸存节点不可见
    → RTO：流量切走后吞吐恢复（~50s）✓
    → RPO：driver 计数 vs 库内 accounted 有 missing ✗
```

这与两次实测一致：**RTO 过、RPO 不过**。

---

## 5. 记录结论（给测评归档）

1. **问题成立**：IoTDB 在本实验室 HA 场景下无法通过严格 RPO 零丢点门禁（已复现）。
2. **根因归类**：产品默认数据共识 **IoTConsensus = 最终一致**；实验室未切换为 Ratis 强写一致。
3. **非 harness**：isolate / preflight / 故障注入与恢复路径正常。
4. **处置（已采纳）**：保持 IoTConsensus，**仅在 HA 报告中声明「最终一致 / 不保证强写一致与零 RPO」**；`report.onFailed=true` 以便失败仍出报告。不改为 Ratis，不以强一致门禁否决该库。

---

## 6. 证据索引

- 配置：`/data/fyx/iotdb/iotdb/conf/iotdb-system.properties`（三节点）
- 模板默认：同目录 `iotdb-system.properties.template`（`data_region_consensus_protocol_class=...IoTConsensus`，`data_replication_factor=1`）
- Gap 日志：`generated/batch/formal-gap-rerun-20261214-003949/gap-rerun.log`（实验 `tsbs-iotdb-ha-1h-20261214012739`）
- YAML：`generated/compare/a8-ha-1h/tsbs-iotdb-ha-1h.yaml`
- 官方：[System Config Manual — replication / consensus / read_consistency_level](https://iotdb.apache.org/UserGuide/latest/Reference/System-Config-Manual_apache.html)
