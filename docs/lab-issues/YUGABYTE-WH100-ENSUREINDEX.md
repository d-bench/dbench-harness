# 问题记录：Yugabyte TPC-C wh100 — ensureIndexes 被管理员中断

| 字段 | 内容 |
| --- | --- |
| ID | `YUGABYTE-WH100-ENSUREINDEX` |
| 状态 | **open** |
| 分类 | 内核/集群侧（服务端终止会话） |
| 严重度 | 阻塞 A4 Yugabyte wh100 正式交付 |
| 记录日期 | 2026-12-15 |
| 关联批次 | `formal-missing-backfill-20261214-053157` |
| 完整分析 | [FORMAL-MISSING-BACKFILL-FAILURE-ANALYSIS-20261214.md](../FORMAL-MISSING-BACKFILL-FAILURE-ANALYSIS-20261214.md) |

## 现象

- 实验：`tpcc-yugabyte-wh100-stress-1h`
- LoadData：100 仓 + Orders **完成**
- 随后 `ensureIndexes`（`TpccSchemaBootstrap.ensureIndexes`）运行约 **36 min**
- 失败：`致命错误: 由于管理员命令中断联接`（`org.postgresql.util.PSQLException`）
- `report.onFailed=false` → 无正式报告

## 根因读

- 非 isolate/preflight/鉴权问题；装数已成功。
- 错误语义为 **服务端管理员终止连接**（或等价的 backend terminate），发生在长 DDL/建索引窗口。
- 同批对照：YB **wh10 TPC-C OK**、A5 **sysbench OK** → 问题集中在 **wh100 索引阶段长事务/资源**。

## 建议

1. 查 YB master/tserver 日志：是否 OOM、tablet split、手动/脚本 `pg_terminate`、yugabyted 重启。
2. 确认建索引超时/statement_timeout；必要时串行建索引或加大资源。
3. 复跑仅 A4 YB wh100（isolate+reinstall）。

## 证据路径

- 实验室：`…/formal-missing-backfill-20261214-053157/Yugabyte-wh100.log`
- 本地：`generated/reports-eval/formal-missing-backfill-20261214/logs/Yugabyte-wh100.log`
- 栈：`TpccSchemaBootstrap.ensureIndexes` ← JDBC receiveErrorResponse
