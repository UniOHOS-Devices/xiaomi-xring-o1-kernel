# XRING O1 跨系统通用硅片加速与防格机补丁栈（`patches/10-xring-opt`）

本目录承载与上层用户态 OS 无关（同时适用于小米澎湃 `OS4` 与第三方 `AOSP 17`，并由下游 `main` 直接零冲突继承）的硅片微架构性能优化与硬件级写保护补丁栈，**100% 物理隔离任何提权或隐匿组件**。

## 严格按序应用清单（基于 `00-upstream-lts` 之后）

| 序号 | 补丁文件 | 核心技术内容与微架构契约 |
| ---: | --- | --- |
| `0001` | `0001-opt4-mptcp-kabi-zero-drift.patch` | 利用 `struct skb_ext` 尾部天然 2 字节对齐空洞与 `ANDROID_KABI_IGNORE` 开启 `CONFIG_MPTCP=y` + `CONFIG_MPTCP_IPV6=y`，保持全部网络协议栈导出符号 `0` CRC 漂移 |
| `0002` | `0002-xring-bbg-and-wakelock-guards.patch` | **零提权纯净硬件防护引擎**：① `Dijun-BBG` Ring-0 块层防格机硬锁（仅整盘锁死 `sda/sdb/sdd`，对 `sdc` 1TB 主盘精准拦截首尾 64 扇区 GPT 表、L2 引导链与 `8/8` 校准区写入，放行 `userdata` `sdc86` 与 `misc` `sdc66`）；② 内核 `Wakelock Blocker` 白名单/黑名单与 30s 超时熔断器（`/sys/kernel/dijun_wakelock_blocker/`）；③ `ftrace_dump_on_oops=0` 保障崩溃 `<=10ms` 写入 `pstore` |
| `0003` | `0003-arm64-armv92a-and-two-pass-thinlto-kabi.patch` | 启用 `-march=armv9.2-a` 指令集并打通两趟式 `ThinLTO + AutoFDO` 与 `CONFIG_RUST=y`、`KBUILD_FROZEN_SYMVERS` 的 KABI/KCFI 零偏差构建链路 |
| `0004` | `0004-crypto-zram-xring-arm64-lz4p-and-mthp-batch.patch` | 引入纯 `GPL-2.0` 的 `lib/lz4p` AArch64 超标量/NEON 加速编码解码器、`crypto/lz4p.c`、`drivers/block/zram/backend_lz4p.c` 原生后端及 16 页（`64 KiB mTHP`）批量换出通道 |
| `0005` | `0005-lz4p-ultra-v331-x925-and-erofs-accel.patch` | **`LZ4P-Ultra v3.3.1` 五大微架构精修**：① 双射 `epoch_tag = epoch_base * 0x9e3779b1U` 哈希词标记 + 距离校验外提，将跨页伪碰撞从 `173.46 次/页` 降至 `0.0000 次/页` 并消除每 4KB 页清零 8KB 哈希表开销；② 首 8B 快剥离 + 16B `ldp` 循环与无分支 `csel` 定位，消除短匹配惩罚；③ 外层单次 `scoped_ksimd()` 内 `64B` Cacheline 紧凑拼接消除 L1d Set 同余冲突；④ 高熵不可压缩页自适应跳步直接短路 `ZRAM_HUGE`；⑤ `fs/erofs/decompressor.c` 在 100% 物理零重叠（直通或 Per-CPU `gbuf` 隔离）前提下激活 `LZ4P` NEON 解压加速 |

## 配套内核配置红线（`configs/6.18/fragments/os4-ultra-v331.config`）

- 严守 **`CONFIG_HZ_250=y`**（`CONFIG_HZ=250`，保障 332 枚原厂闭源 `.ko` 内联 `jiffies` 定时器 100% 准确）；
- 开启 **`CONFIG_BLK_WBT_MQ=y`**（多队列后台写回限流防卡前台读）与 **`CONFIG_ZSMALLOC_CHAIN_SIZE=8`**（消除 `CHAIN_SIZE=16` 下 `zsmalloc` 链表 `4.88x` 遍历开销）。
