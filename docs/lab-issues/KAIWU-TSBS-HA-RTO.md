# 问题记录：KaiwuDB TSBS-HA — 故障后 RTO / 写驱动过早失败

| 字段 | 内容 |
| --- | --- |
| ID | `KAIWU-TSBS-HA-RTO` |
| 状态 | **retest-blocked**（驱动已修；missing-backfill 未执行该项；waiter 因 lab lock 失败；需 `--only a8-kaiwu-retry`） |
| 分类 | 内核 HA 写路径 + harness 误分类 |
| 实验 | `tsbs-kaiwudb-ha-1h` · fault=`node-process` |

## 现象

Gap 复现（`tsbs-kaiwudb-ha-1h-20261214033241`）：

- cycle1 杀 76 后：`breaker open` / `sending to all 3 replicas failed`
- 写驱动约 **+25s** 判 `non-connection` 失败
- 编排仍等到 `recoveryTimeoutSec=600` → RTO timeout（smoothed≈676.8）

## Harness 修复

- `JdbcConnectionErrors`：将 `breaker open` / `unable to dial` / `replicas failed` 等视为连接类 / 可重试
- `TsbsJdbcWritePool`：HA 瞬时错误在 stop 前持续重连重试（对齐 RTO 窗口）
- 补测：`run-formal-missing-backfill.sh` 组 `a8-kaiwu-retry`

## 内核侧

即便驱动不再自杀，若 10 分钟内吞吐仍回不到 0.70×steady，则仍记为 **Kaiwu TSBS 写路径故障切换不足**（对照同 suite sysbench-HA / TDengine TSBS-HA 曾通过）。
