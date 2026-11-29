[English](README.md) | **简体中文**

# UniOHOS-Devices/xiaomi-xring-o1-kernel

**面向 UniOHOS / OpenHarmony 的小米玄戒 `XRING O1` Linux 6.18 特化内核补丁、增量叠加层与自定义 `.ko` 模块源码仓（`GPL-2.0-only`）**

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

## 相关上游仓库索引

为保持平台通用设备树与 HarmonyOS 特化内核适配层的清晰解耦（跨仓零重复），通用底包 `.dts` 源码统一维护在上游设备树仓库中：

- **小米 15S Pro（`dijun`）多代通用纯文本设备树与自编内核基线（`OS2` / `OS3` / `OS4` / `custom-6.18`）**：[`Hi-Jiajun/xiaomi-dijun-devicetree`](https://github.com/Hi-Jiajun/xiaomi-dijun-devicetree)
- **小米官方开源内核参考仓库（`Android 15 V` / `6.6.30`）**：[`MiCode/Xiaomi_Kernel_OpenSource` (`dijun-v-oss`)](https://github.com/MiCode/Xiaomi_Kernel_OpenSource/tree/dijun-v-oss)
- **GKI ABI / KMI / KCFI / DTB 纯 Python 工具箱**：[`UniOHOS/gki-sdk`](https://github.com/UniOHOS/gki-sdk)

---

## 仓库目录结构（`main`）

| 目录 | 作用与内容 |
| :--- | :--- |
| `patches/20-hmos/` | **HarmonyOS 核心必选兼容补丁**：只读类型化 OpenHarmony IPC v2 分发表与原生 `F2FS` 上的 `HMFS ioctl`（`0xf5xx`）兼容支持。 |
| `overlays/` 与 `include/dt-bindings/` | HarmonyOS 专属 Type-C 外设增量叠加层（`hmos-usb-peripheral.dts`，通过 `make dtboimg-hmos` 与上游 `xiaomi-dijun-devicetree` 合并打包）。 |
| `kmod/` | 3 枚自定义树外零 GOT `.ko` 纯 C 源码（VIP 渲染调度、冻结任务唤醒通知、可选快充实验模块 `dijun_pps_smartfv_unlock`）。 |
| `patches/00-upstream-lts/` 与 `10-xring-opt/` | 可选的 Linux `6.18.32 -> 6.18.65` KMI 零漂移回移与玄戒 `LZ4P-Ultra` ZRAM/EROFS 优化补丁（对应 `--profile hmos-opt4`）。 |
| `configs/6.18/` 与 `symvers/` | Linux 6.18 鸿蒙配置片段（`hmos-opt4-v331.config`）、KMI 符号白名单与纯文本 `.symvers` 符号 CRC 基线。 |
| `scripts/`、`tools/` 与 `docs/` | `build-dtbo-hmos.py`、`build-kernel.sh`、`build-extmod.sh` 及早期 19 模块拓扑契约（`docs/hardware-contracts/os4_19mods_topology.json`）。 |

---

## 快速构建与联动校验

```bash
# 拉取上游通用设备树仓与 GKI 工具箱：
git clone https://github.com/Hi-Jiajun/xiaomi-dijun-devicetree.git .devicetree
git clone https://github.com/UniOHOS/gki-sdk.git .gki-sdk

make overlays          # 编译鸿蒙增量 .dtbo 叠加层
make dtboimg-hmos      # 基于上游 xiaomi-dijun-devicetree 合并生成 dtbo-os4050-hmos.img
make verify            # 运行叠加层编译、DTBO 合并与零二进制/DCO 审计门禁
```

## 许可证声明

本仓库核心内容采用 **`GPL-2.0-only`**（详见 [`LICENSE`](LICENSE)、[`COPYING`](COPYING)、[`LICENSES/preferred/GPL-2.0`](LICENSES/preferred/GPL-2.0)、[`LICENSES/exceptions/Linux-syscall-note`](LICENSES/exceptions/Linux-syscall-note) 与 [`NOTICE`](NOTICE)；辅助构建与审计脚本采用 [`LICENSE-MIT`](LICENSE-MIT)）。全仓不含任何专有二进制文件。
