# HarmonyOS NEXT 自研伴侣内核模块源码（`kmod/`）

本目录收录面向 `6.18.32-4k`（`hmos/v3.3.1-lz4p-ultra`）零侵入、可随时 `insmod`/`rmmod` 的 3 枚纯自研 `GPL-2.0` 伴侣内核模块源码（仓库严格只存 `.c`/`.h`/`Kbuild` 源码，不存 `.ko` 二进制）：

| 模块名 | 源码文件 | 外部符号依赖来源 | 核心职责 |
| --- | --- | --- | --- |
| `dijun_hmos_vip_bridge.ko` | `dijun_hmos_vip_bridge.{c,h}` | `os_cpu_vip_sched`（`set_vip_prio`）、`perf-actuator`（`on_hwc_fence_signal`） | 创建鸿蒙 `/dev/qos_sched_ctrl` 与 `/dev/sched_rtg_ctrl`，将渲染/合成/音频关键线程直通玄戒硬件 VIP 调度与帧栅栏加速（**强 `extern` 0-GOT 版，彻底消除 `R_AARCH64_ADR_GOT_PAGE=311` `-ENOEXEC`**） |
| `dijun_rekernel_hmos.ko` | `dijun_rekernel_hmos.{c,h}` | GKI `android_vh_binder_proc_transaction` | 监测发往 `cgroup.freeze=1` 冰封后台进程的关键同步 Binder 事务，通过高优工作队列在 `<=1ms` 内经 Netlink 与 `/dev/dijun_rekernel_hmos` 唤醒上层解冻 |
| `dijun_pps_smartfv_unlock.ko` | `dijun_pps_smartfv_unlock.c` | `mca_common`、`mca_protocol_pd_class`、`mca_event` | 识别合规高电压第三方 PD 3.0 PPS 充电器（`>=18V`、`>=45W`）解锁 `DIV_4` 双电荷泵高功率档，并在硬件 `DTPT` 无故障时释放非安全 `smart_fv` 容量扣减投票（恢复完整 `6100mAh` 可用容量） |

## 一键隔离构建与五重门禁核验

```bash
export CLANG_BIN=<llvmc>/bin
make -C kmod KERNEL_SRC=<clean-aosp-6.18.32-src> OUT=/tmp/dijun-hmos-kmods
```

构建过程由 [`../scripts/build-extmod.sh`](../scripts/build-extmod.sh) 自动绑定 [`../symvers/vmlinux-hmos-opt4-v331.symvers`](../symvers/vmlinux-hmos-opt4-v331.symvers)（`4a4d47cb...`）与 [`../vendor-modules.symvers`](../vendor-modules.symvers)，并自动执行：

1. `vermagic == "6.18.32-4k SMP preempt mod_unload modversions aarch64"`；
2. `module_layout == 0x60801db3`；
3. `.gnu.linkonce.this_module == 0x680`（`1,664` B）；
4. ARM64 GOT 重定位计数 `== 0` 且 `WEAK UND == 0`（``../tools/kcfi-ko-gate.py``）；
5. `tools/abi-gate.py` 全符号 CRC 零漂移校验。
