# Linux `6.18.32 -> 6.18.65` KMI 无损上游修复回移（`patches/00-upstream-lts`）

## 基线与筛选门禁

- **上游干净源码锚点**：AOSP `android17-6.18-2026-09` 分支提交 `b1e96f99cc54fce82ed2e4f3ddc909e5e25fa5a3`（`Linux 6.18.32`，`UTS_RELEASE = 6.18.32-4k`）。
- **KMI 零漂移筛选准则**：从 `v6.18.33 ~ v6.18.65`（共 33 个 LTS 小版本）筛选所有不改变任何导出结构体大小/偏移的内核缺陷与安全修复，经 `tools/abi-gate.py` 全量校验 `3,948` 项基线导出符号 `CRC mismatch == 0`、`task_struct == 4,736 B`。

## 收录补丁

- `0001-upstream-6.18.33-to-6.18.65-kmi-safe-backports.patch`（覆盖 78 个核心源码文件）：
  1. **`fs/erofs` 稳定性修复（含 `ca456b19f`）**：修复特定页边界下 `EROFS` LZ4 解压与 `zdata` 引用计数边界隐患；
  2. **UFS 4.1 / `block` 多队列防死锁（含 `975f57a49` / `2a1eb00cc`）**：修复 `blk-mq`、`bdev` 与休眠唤醒并发下的生命周期与队列静默问题；
  3. **Type-C PD `tcpm` 与 `uvcvideo` 修复**：增强第三方高功率 PD 充电器 `tSenderResponse` 握手鲁棒性并修复外接 USB 摄像头丢帧；
  4. **BPF / Netfilter / TCP / MPTCP / `nl80211` 安全与稳定性修复**。
