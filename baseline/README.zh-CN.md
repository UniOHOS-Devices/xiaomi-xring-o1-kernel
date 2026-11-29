[English](README.md) | **简体中文**

# 纯文本设备树源码规范（零 `.dtb`/`.dtbo` 二进制）

遵循 `UniOHOS` 零专有二进制托管准则，本仓库不存储任何提取自零售固件分区的 `.dtb`/`.dtbo` 二进制文件。

本仓库仅保留 UniOHOS 当前使用的 Linux 6.18 基线设备树（**`6.18.21-os4.0.5.0`** -> `dts-current`，共 9 份纯 UTF-8 `.dts` 源码，存于 [`../dts-reconstructed/`](../dts-reconstructed/)），可在本地执行以下命令确定性编译：

```bash
make b overlays
make dtboimg-hmos
```
