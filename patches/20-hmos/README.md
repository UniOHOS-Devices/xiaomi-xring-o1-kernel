# HarmonyOS NEXT 7.0 专属内核增强补丁栈（`patches/20-hmos`）

本目录在 `kernel/os4-ultra`（`00-upstream-lts` + `10-xring-opt`）基座之上叠加面向 HarmonyOS NEXT 7.0 用户态的专属内核适配补丁，保持全部 `3,948` 项原厂基线导出符号 `0` CRC 漂移（总导出 `3,957` 项，`module_layout = 0x60801db3`，`task_struct = 4,736 B`）。

## 级联应用清单（基于 `10-xring-opt` 之后）

| 序号 | 补丁文件 | 核心技术内容与符号契约 |
| ---: | --- | --- |
| `0001` | `0001-dijun-hmos-ipc-readonly-typed-api-v2.patch` | 新增 `drivers/android/dijun_hmos_ipc_exports.c` 与只读类型化 CFI 函数表 `dijun_hmos_ipc_api_v2`（协议魔数 `DIJUNIPC` / `0x4350494e554a4944`，版本 `2`，符号 CRC `0xcf4c0200`）；配合 `configs/6.18/ksym-whitelist-hmos-opt4.txt` 稳定放行 9 项 HMOS 外部 IPC / 命名空间关键符号（`dijun_hmos_ipc_api_v2`、`get_task_pid`、`pid_nr_ns`、`task_active_pid_ns`、`make_kuid`、`from_kuid`、`from_kuid_munged`、`make_kgid`、`from_kgid`） |
| `0002` | `0002-f2fs-flexible-ssr-and-hmfs-ioctl-compat.patch` | 在主线 Linux 6.18 `fs/f2fs` 内零结构体偏移实现 **11 项 HarmonyOS `HMFS` `0xf5xx` ioctl 语义兼容层**（`CONFIG_F2FS_HMFS_IOCTL_COMPAT=y`：冷热/禁压缩流标志 `0xf546/0xf547`、16 字节扩展扩容 `0xf510`、补丁落盘固定 `0xf51f/0xf520`、SDP 13B 策略 `0xf550/0xf551`、EL5 12B 策略 `0xf554/0xf555`、安装同步屏障 `0xf55d`）及 `CONFIG_F2FS_FLEXIBLE_SSR=y` 弹性段回收 |

## 继承与基线协同特性说明

- **`EROFS` 64KB 连续页与 `Tier-1 LZ4P-Ultra` 极速解压**：内核侧 `LZ4P-Ultra v3.3.1` 零重叠直通与 Per-CPU `gbuf` 弹射解压加速已在父分支 `patches/10-xring-opt/0005-lz4p-ultra-v331-x925-and-erofs-accel.patch` 就绪，本分支通过 `fragments/hmos-opt4-v331.config` 进一步激活 `CONFIG_EROFS_FS_ZIP_{LZMA,DEFLATE,ZSTD}=y`、`CONFIG_EROFS_FS_BACKED_BY_FILE=y` 与 `CONFIG_EROFS_FS_PCPU_KTHREAD_HIPRI=y`；
- **`ashmem` 共享内存兼容**：`CONFIG_ASHMEM=y` 已在 `configs/6.18/dijun-os4.0.5.0.config` 基线原生开启并在 `fragments/hmos-opt4-v331.config` 显式锁定。
