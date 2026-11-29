# OS4.0.5.0 19 枚原厂硅片驱动四组唤醒契约、UFS 分区只读边界与内核编译红线

本文档沉淀 `dijun`（小米 15S Pro / XRING O1，`OS4.0.5.0` 基线）在 `Linux 6.18` 演进与实硅验证中确认的四项核心硬件与内核二进制契约。

---

## 1. 全机 19 枚（`15+4`）原厂 `OS4.0.5.0` 硅片驱动四组拓扑唤醒契约 `[已验证]`

严守**「原厂闭源 `.ko` 100% 零降级覆盖」**原则，除早期 `vendor_boot` 静态预载闭包外，`vendor_dlkm`（及 `dw_wdt`）中 19 枚玄戒硅片功耗、性能计数、三级缓存、MPAM、微秒触控与 32 位兼容驱动必须严格按以下 `modules.dep` 有向无环图分 4 组顺序唤醒（配套脚本见 [`scripts/hotload_os4_15mods_4groups.sh`](../../scripts/hotload_os4_15mods_4groups.sh)，机器可读拓扑见 [`os4_19mods_topology.json`](os4_19mods_topology.json)）：

| 组别 | 拓扑顺序与模块名 | 前置依赖（`modules.dep`） | 核心硅片职责与实硅运行期契约 |
| --- | --- | --- | --- |
| **第 1 组：深睡与硬件看门狗** | `1. xr_cpuidle.ko`<br>`2. xring_sys_pm.ko`<br>`3. dw_wdt.ko` | `sched_walt`<br>`xr_timestamp, xr_pm_comm`<br>`xr_dfx, xr_bootup_stage1` | 激活玄戒四丛集 BL31 断电深睡（`governor=xring`、`cpu-sleep-l`）、系统级电源管理与 256 秒硬件防死锁看门狗 |
| **第 2 组：调度器硬件遥测计数器** | `4. xring_amu.ko`<br>`5. dsu_pmu.ko`<br>`6. os_cpu_qi.ko`<br>`7. os_cpu_qs.ko` | 无额外未载前置<br>无额外未载前置<br>`perf_actuator, os_cpu_vip_sched`<br>`os_cpu_qi, os_cpu_vip_sched, os_cpu_plat_common` | 注册 ARMv9 指令效率计数器（`arm_amu`）、DSU 三级缓存命中率计数器（`arm_dsu_0`）与 CPU 停顿监测引擎 |
| **第 3 组：体质降压、L3 缓存、MPAM 与触控加速** | `8. xr_nv.ko`<br>`9. xring_avs.ko`<br>`10. atf_shmem.ko`<br>`11. l3_devfreq.ko`<br>`12. l3_lp_ctrl.ko`<br>`13. xring_mpam.ko`<br>`14. touch_boost.ko`<br>`15. gic_routing.ko` | 只读 `/dev/block/by-name/nvmem`<br>`dmd, xr_nv`<br>BL31 共享内存底座<br>`xr_vote_mng, atf_shmem`<br>`l3_devfreq`<br>`securelib, os_cpu_qi`<br>`xr_cpuidle, sched_walt`<br>GICv3 中断路由 | **三项实硅必守细则**：<br>① 加载 `xring_avs.ko` 前必须先建立只读软链 `/dev/block/by-name/nvmem -> /dev/block/platform/soc/e1a40000.dwc_ufs/by-name/nvmem` 并加载 `xr_nv.ko`；<br>② `l3_devfreq.ko` 默认落入 `performance` 满频档，加载后须立即将 `/sys/class/devfreq/l3_devfreq/governor` 切至 `simple_ondemand`（238.74 MHz..1593.6 MHz 10 档弹性调频）；<br>③ `touch_boost.ko` 须动态解析 `/proc/interrupts` 触控中断号（实测 `virq 222`），向 `/sys/devices/platform/touch_boost/config` 注入温和档 `1 222 12000000 0x3f0`（12 ms）或电竞档 `40000000`（40 ms） |
| **第 4 组：高速网络/存储池与 32 位兼容** | `16. wlan_page_pool.ko`<br>`17. dynamic_readahead.ko`<br>`18. flowctrl_vote.ko`<br>`19. tango32.ko` | 无额外未载前置 | Wi-Fi 7 零分配高速内存池、前台动态大预读、片上总线显示带宽保护与 ARMv9 `tango32` 32 位指令翻译器 |

> 注：纯厂商遥测上报模块 `millet*` 保持不加载；任何单组加载异常均须按逆序（`G4 -> G3 -> G2 -> G1`）无损回滚止损。

---

## 2. UFS 4.1 四 LUN 物理拓扑、`8/8` 校准区只读边界与 `Dijun-BBG` 红线 `[已验证]`

`dijun` 的 UFS 4.1 存储器在内核 SCSI 层映射为 4 个独立物理 LUN（`sda / sdb / sdc / sdd`），块层防护（`Dijun-BBG`）与用户态挂载必须严格区分整盘锁死 LUN 与主系统 LUN：

| SCSI 盘符 | 扇区数（512 B） | 物理角色 | Ring-0 块层写保护策略 |
| --- | ---: | --- | --- |
| `/dev/block/sda` | `8,192` (4 MiB) | UFS Boot LUN A（`xloader_a`、`xrse_a` 等 L2 引导链） | **整盘与全部分区无条件拒绝写入/擦除**（`DIJUN_BBG_DENY_WHOLE_BOOT_LUN`） |
| `/dev/block/sdb` | `8,192` (4 MiB) | UFS Boot LUN B（`xloader_b`、`xrse_b` 等 L2 引导链） | **整盘与全部分区无条件拒绝写入/擦除**（`DIJUN_BBG_DENY_WHOLE_BOOT_LUN`） |
| `/dev/block/sdd` | `655,360` (320 MiB) | 工厂校准与持久化 LUN（含 `persist` `sdd2`、射频/传感器校准） | **整盘与全部分区无条件拒绝写入/擦除**（挂载侧严格 `ro,norecovery`） |
| `/dev/block/sdc` | `2,065,874,944` (~1 TB) | 86 分区主 LUN（含 `_a/_b` 引导槽、`super` `sdc78`、`misc` `sdc66`、`userdata` `sdc86`） | **严禁整盘一刀切锁死 `sdc`**（否则会导致 `userdata` `sdc86` 与 `misc` `sdc66` 报 `EIO` 无法挂载）；必须精准拦截：① 首尾各 64 扇区（32 KiB）主备物理 GPT 表、② L2 引导链分区名、③ `8/8` 基带与工厂校准分区（含绕过分区节点对 `/dev/block/sdc` 受保护扇区跨度的原始偏移直写） |

### 受保护分区硬清单（Ring-0 即使 `uid=0` / `CAP_SYS_ADMIN` 亦返回 `BLK_STS_PROTECTION`）

- **L2 引导链与硬件参数区**：`xloader`、`bl2`、`bl31`、`uefi`、`tee`、`xrse`、`xhee`、`xspm`、`xsps`、`vbmeta`、`ddr_param`、`xctrl_*`、`sec_dtbo`、`hdcp`、`pvmfw`（含 `_a/_b` 双槽后缀）。
- **`8/8` UFS 只读基带与工厂校准区**：`nvdata`、`nvcfg`、`protect_f`、`protect_s`、`persist`、`modem`、`sap`、`mcf_ota`（以及 `protect1`、`protect2`、`frp`、`proinfo`、`devinfo`、`sec_efs`、`nvmem`、`nvram`、`gsort`）。用户态挂载该 `8/8` 分区时必须同时携带 `ro,norecovery` 标志（`host_rw=0`）。

---

## 3. `CONFIG_HZ=250` 不可变铁律与两趟式 `ThinLTO` KMI/KCFI 约束 `[已验证]`

1. **`CONFIG_HZ=250` 绝对锁死（严禁改为 `100` / `300` / `1000`）**：
   - `OS4.0.5.0` 原厂 332 枚预编译闭源 `.ko` 在编译期将 `HZ=250`（`1 jiffy = 4 ms`）内联进了大量 `msecs_to_jiffies()` 常量折叠表达式、看门狗喂狗周期、Type-C PD `tSenderResponse` 超时与 GPU/DVFS 采样定时器。修改 `CONFIG_HZ` 虽未必触发 `modversions` CRC 报错，但会导致全机硬件驱动定时比例失真甚至看门狗复位。
   - 前台响应与 I/O 低延迟统一通过 `CONFIG_BLK_WBT_MQ=y`、`kyber`（读 `250 us` / 写 `2 ms`）、`CONFIG_ZSMALLOC_CHAIN_SIZE=8`（避免 `CHAIN_SIZE=16` 下 `zsmalloc` 页链表 `4.88x` 遍历退化）与 `WALT + VIP` 调度协同实现。
2. **两趟式 `ThinLTO + AutoFDO` 零漂移契约**：
   - 第一趟（`base`）以 `CONFIG_GENDWARFKSYMS=y` + `KBUILD_GENDWARFKSYMS_STABLE=1` 生成基准 `Module.symvers`；
   - 第二趟（`lto`）通过 `KBUILD_FROZEN_SYMVERS` 锁定全部导出符号 CRC（`module_layout = 0x60801db3`、`task_struct = 4,736 B`），开启 `CONFIG_LTO_CLANG_THIN=y` + `CONFIG_AUTOFDO_CLANG=y` + `-march=armv9.2-a`，并通过全量导出符号 CRC 与 `__kcfi_typeid_*` 零偏差门禁。
   - **签名红线**：因内核开启 `CONFIG_MODULE_SIG_PROTECT=y`（`kernel/module/main.c:1277`），同源构建产出的系统模块 `rust_binder.ko` 必须使用当次内核内嵌 `certs/signing_key.pem` 执行 `scripts/sign-file sha512` 附加 PKCS#7 签名尾，否则运行期加载将返回 `-EACCES`。

---

## 4. 自研伴侣 `.ko` 的 `.this_module == 0x680` 与 `GOT == 0` 链接红线 `[已验证]`

所有面向 `6.18.32-4k` 构建的树外伴侣内核模块（如 `dijun_hmos_vip_bridge.ko`、`dijun_rekernel_hmos.ko`、`dijun_pps_smartfv_unlock.ko`）在编译后必须通过 ``tools/kcfi-ko-gate.py`` 离线硬门禁：

1. **`.gnu.linkonce.this_module` 尺寸必须严格等于 `0x680`（`1,664` 字节）**：
   - 必须使用 Linux 6.18 标准 Kbuild `scripts/module.lds` 链接脚本（保留 4 KB 页对齐以兼容 `EL2 xhee` 页表权限映射），禁止自定义裁剪或膨胀 `struct module` 节布局。
2. **ARM64 GOT 重定位计数必须严格等于 `0`（严禁 `extern ... __weak`）**：
   - Linux 6.18 `arch/arm64/kernel/module.c::apply_relocate_add()` **不支持** `R_AARCH64_ADR_GOT_PAGE`（`311`）与 `R_AARCH64_LD64_GOT_LO12_NC`（`312`）重定位类型，一旦出现即在 `insmod` 时拒载返回 `-ENOEXEC`（`unsupported RELA relocation: 311`）。
   - 引用 `vendor-modules.symvers` 中常驻模块导出符号（如 `os_cpu_vip_sched` 的 `set_vip_prio`、`perf-actuator` 的 `on_hwc_fence_signal`）时，**严禁声明为 `__weak`**（Clang 会为弱符号判空生成 GOT 间接寻址），必须使用强 `extern` 声明生成直接 `R_AARCH64_CALL26` 调用，并通过 `module_param` 布尔开关提供运行期优雅降级。

---

## 5. `e1ac0000.xr_usb` 早启外设 `dtbo` 四属性契约 `[已验证]`

对实硅 `_b` 槽基准镜像与原厂 `OS4.0.5.0` `dtbo.img` 全部 8 个条目反编译对比确认，`fragment@1`（`target = <&usb>`）必须包含 [`overlays/hmos-usb-peripheral.dts`](../../overlays/hmos-usb-peripheral.dts) 定义的 4 条属性：

```dts
init-state = "peripheral";
init-typec-direction = <0x00>;
init-usbdp-mode = <0x01>;
init-hpd = "hpd_plug_out";
```

通过 `make dtboimg-hmos` 生成的 `build/dtbo-os4050-hmos.img`（`2,295,507` B，SHA-256 `849a3da2343bae01a60d8b73f133502269a18036e0bc3330256ad78fd6d83aab`）与实硅 `cur_dtbo_b.img`（`553a5ddb461eb050...`）前 `2,295,507` B 有效 `dt_table` 容器 **100% 逐字节吻合**。
