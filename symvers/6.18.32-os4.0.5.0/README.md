# 6.18.32 / OS4.0.5.0 只读符号表 SDK（`sdk/os4.0.5.0` 基线）

本目录保存与 `OS4.0.5.0.XODCNXM` 原厂模块池逐符号对应的纯文本 `Module.symvers`，供 `scripts/build-extmod.sh`、`tools/abi-gate.py` 与 `tools/kmi-check.py` 直接使用，避免重复编译完整内核导致符号 CRC 漂移 `[已验证]`。

| 文件 | 行数 | SHA-256（前 16 位） | 说明与核心常量 |
| --- | ---: | --- | --- |
| `vmlinux-pure.symvers` | 3,642 | `6ef00833f3647df9...` | 纯净 `6.18.32` + `OS4.0.5.0`（白名单 4,951 条）内核导出表；`module_layout = 0x60801db3` |
| `vendor-modules.symvers`（根目录软链 `../../vendor-modules.symvers`） | 2,518 | `72982df6f6bb5798...` | 从 `OS4.0.5.0` 原厂 `vendor_boot`（139 个）+ `vendor_dlkm`（193 个）共 332 个驱动模块提取的导出符号 CRC 表 |

> 注：HarmonyOS NEXT 增强内核的完整 `3,957` 条导出符号表（`symvers/vmlinux-hmos-opt4-v331.symvers`，SHA-256 `4a4d47cb7f98a4c6...`，含 `dijun_hmos_ipc_api_v2 = 0xcf4c0200`）随 `kernel/hmos-opt4` 分支发布；仓库内仅保存纯文本符号表，绝不包含任何闭源 `.ko` 二进制。
