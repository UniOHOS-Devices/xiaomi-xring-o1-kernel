[English](README.md) | **简体中文**

# UniOHOS-Devices/xiaomi-xring-o1-kernel

**面向 UniOHOS 的小米玄戒 `XRING O1` Linux 6.18 纯文本设备树、内核补丁栈与自定义 `.ko` 内核模块源码仓（`GPL-2.0-only`）**

> **开发阶段、合规脱敏说明与共建邀请**
>
> 当前项目仍处于**早期积极完善阶段**，相关文档、接口与仓库结构后续可能会发生重大变更，暂不具备生产稳定性，使用前请充分知悉相关风险。
>
> 同时，出于开源许可证、第三方商标与合规性考虑，公开仓库中的部分代码、配置与路径已作**脱敏、参数化或裁剪处理**，不包含任何闭源固件或不适合公开托管的内容；开发者在自有设备上构建或适配时，需结合自身环境阅读相关代码并自行修订、配置或补充后方可正常使用。十分欢迎各位开发者通过 Issue、Discussions 与 Pull Request 积极加入 UniOHOS，一起完善各模块与更多机型支持。

> **法律与商标非官方免责声明**
>
> **UniOHOS** 是面向鸿蒙生态移植开发与多硬件平台适配的独立非营利开源技术社区。
> 1. **非官方声明**：本社区与华为技术有限公司（Huawei）、开放原子开源基金会（OpenAtom Foundation）、小米科技有限责任公司（Xiaomi）、高通（Qualcomm）、联发科（MediaTek）、Arm Limited 或任何终端制造商**均无隶属、合作、授权或官方背书关系**。文档中提及的 `OpenHarmony`、`HarmonyOS`、`鸿蒙`、`Xiaomi`、`HyperOS`、`XRING`、`玄戒`、`Snapdragon`、`Dimensity` 等名称均为各自权利人的商标，此处仅依据商标法「指示性合理使用（Nominative Fair Use）」原则客观描述兼容硬件与接口规格。
> 2. **零专有二进制托管原则**：`UniOHOS` 与 `UniOHOS-Devices` 旗下所有 Git 源码仓库仅存放原创开源代码、构建配方与文档；**绝不存储、托管或再分发任何提取自商业零售设备的专有系统镜像、闭源动态库、闭源内核模块、可信应用、闭源固件或商业应用包**。

---

## 仓库内容编排（单一 `main` 分支）

本仓库**专用于 UniOHOS / OpenHarmony** 在小米玄戒 `XRING O1` 芯片平台上的内核适配，采用单一默认分支 **`main`**（标签 `v0.1.0`）：

| 目录 | 作用与内容 |
| :--- | :--- |
| `dts-reconstructed/6.18.21-os4.0.5.0/`（`dts-current`） | 9 份纯 UTF-8 Linux 6.18 设备树源码（`base.dts` + 8 份板级 `dtbo/*.dts`，零 `.dtb`/`.dtbo` 二进制）。 |
| `overlays/` 与 `include/dt-bindings/` | UniOHOS USB 外设叠加层（`hmos-usb-peripheral.dts`）、自定义 `.dtso` 及设备树绑定头文件。 |
| `patches/00-upstream-lts/` | Linux `6.18.32 -> 6.18.65` 保持 KMI 零漂移的 LTS 回移补丁。 |
| `patches/10-xring-opt/` | `XRING O1` ARM64 `LZ4P-Ultra` / EROFS / ZRAM / ThinLTO 与块设备写保护补丁。 |
| `patches/20-hmos/` | UniOHOS 只读类型化 IPC v2 表与 `F2FS` `HMFS ioctl`（`0xf5xx`）兼容补丁。 |
| `kmod/` | 3 枚自定义树外零 GOT `.ko` 纯 C 源码（低延迟 VIP 渲染调度、后台进程事件通知、可选快充策略调节模块 `dijun_pps_smartfv_unlock`，其中快充策略调节仅用于自测、使用风险自担）。 |
| `configs/6.18/` 与 `symvers/` | Linux 6.18 UniOHOS 内核配置碎片、KMI 白名单与纯文本 `.symvers` 符号 CRC 表。 |
| `scripts/` 与 `tools/` | 平台专属打包与修补脚本（`build-dtbo-hmos.py`、`patch-module-crc.py`）以及离线自检脚本（`make verify`；通用 GKI 校验工具统一归口于 [`UniOHOS/gki-sdk`](https://github.com/UniOHOS/gki-sdk)）。 |
| `docs/` | 设备树记录、内核模块闭包与 GKI KMI 对齐参考笔记。 |

> 如需查阅厂商上游开源的 Android 15（Linux 6.6）参考设备树，请直接访问小米官方开源内核仓库，本仓库不直接镜像第三方上游参考树。

### 同芯片多机型共享方式

所有搭载小米玄戒 `XRING O1` 芯片的设备（手机、平板等）均共用单一 **`main`** 分支，不按机型切分分叉分支；屏幕时序、触控芯片、电池与扬声器等板级硬件差异以独立 `.dts`/`.dtbo` 目标存放，并由 [`UniOHOS/devices`](https://github.com/UniOHOS/devices) 中的 `kernel.dtbo_target` 指定选用。

---

## 纯源码构建与合规自检

```bash
# 先安装 UniOHOS/gki-sdk（或设置 GKI_SDK_TOOLS=/path/to/gki-sdk/gki_porting_sdk/tools）
make b overlays        # 通过 dtc 由 9 份纯文本 .dts 编译全部基础与叠加设备树
make dtboimg-hmos      # 由纯文本源码实时构建 dtbo-os4050-hmos.img
make verify            # 运行独立离线 DTS 编译与零二进制/零隐私/DCO 1.1 审计
```

## 许可证声明

本仓库核心内容采用 **`GPL-2.0-only`**（详见 [`LICENSE`](LICENSE)、[`COPYING`](COPYING)、[`LICENSES/preferred/GPL-2.0`](LICENSES/preferred/GPL-2.0)、[`LICENSES/exceptions/Linux-syscall-note`](LICENSES/exceptions/Linux-syscall-note) 与 [`NOTICE`](NOTICE)；辅助构建与审计脚本采用 [`LICENSE-MIT`](LICENSE-MIT)）。全部分支与历史提交不含任何专有二进制文件。
