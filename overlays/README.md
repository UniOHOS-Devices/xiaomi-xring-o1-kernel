# 增量设备树 Overlay 层（`overlays/`）

本目录维护面向 `dijun`（小米 15S Pro / XRING O1，`OS4.0.5.0` 设备树基线）的最小增量 `.dts` / `.dtso` 补丁源码，严格遵循**不直接手改上万行反编译 `dts-reconstructed/*/base.dts`** 的可审计原则。

## 目录结构

| 路径 | 用途 |
| --- | --- |
| [`hmos-usb-peripheral.dts`](hmos-usb-peripheral.dts)（软链别名 `hmos-xr-usb-peripheral.dtso`） | 补齐 `&usb`（`e1ac0000.xr_usb` / `/soc/xr_usb@e1890000`）早期外设枚举所需的 4 项初始状态属性（`init-state = "peripheral"`、`init-typec-direction = <0x00>`、`init-usbdp-mode = <0x01>`、`init-hpd = "hpd_plug_out"`） |
| [`custom/chosen-diag-example.dtso`](custom/chosen-diag-example.dtso) | `/chosen` 诊断属性最小叠加示例（供 `demo-patch.sh` 与 `fdtoverlay` 回归自检） |
| [`custom/panthor-g925-experimental.dtso`](custom/panthor-g925-experimental.dtso) | 主线开源 `drm/panthor` Valhall CSF v13 节点实验性覆盖（仅供内建 `CONFIG_DRM_PANTHOR=y` 评估，严禁与 `mali_kbase.ko` 共存） |

## 一键生成 `dtbo-os4050-hmos.img`

原厂 `OS4.0.5.0` 的 `dtbo.img`（8 条目）未在 `fragment@1`（`target = <&usb>`）设置 `init-state = "peripheral"`。在早期用户态未预载 4 枚 Type-C 动态重枚举模块的独立引导栈（如 HarmonyOS NEXT `_b` 槽）中，直接刷入未打补丁的原厂 `dtbo.img` 会导致 `e1ac0000.dwc3` UDC 无法在早启窗口内生成，进而阻断早期调试串口与硬件看门狗喂狗链路（约 262 秒周期性硬件看门狗复位）。

执行以下命令即可从 `dts-reconstructed/6.18.21-os4.0.5.0/dtbo/*.dts` 与 `overlays/hmos-usb-peripheral.dts` 一键无损生成 `build/dtbo-os4050-hmos.img`：

```bash
unset PYTHONHOME PYTHONPATH
make dtboimg-hmos
```

构建产物核对契约（由 `make check` 自动回归验证）：

- 有效 DTBO 容器字节数：`2,295,507` B（`header=32` + `8*entry=256` + 8 条目载荷，每条目精确增加 `141` B）；
- 有效 DTBO 容器 SHA-256：`849a3da2343bae01a60d8b73f133502269a18036e0bc3330256ad78fd6d83aab`（与真机 `_b` 槽实硅基准 `dtbo-os4050-usb-peripheral.img` `553a5ddb461eb050...` 前 `2,295,507` B 有效 `dt_table` 区域 **100% 逐字节一致**；24 MiB 分区镜像尾部 `[2295507..25165824)` 仅为零填充与分区 `AVB0` 哈希脚注）；
- `tools/fdtdiff.py` 结构化核对：`base.dtb + stock entry05 + hmos-usb-peripheral.dtbo` 与 `base.dtb + patched entry05` 合并结果 **0 节点差异、0 属性差异**。
