**English** | [简体中文](README.zh-CN.md)

# Pure-Source DeviceTree Policy (Zero `.dtb`/`.dtbo` Binaries)

Per the **UniOHOS Zero Proprietary Binary Policy**, raw binary `.dtb` and `.dtbo` files extracted from retail firmware partitions are **not** stored in this Git repository.

The active UniOHOS Linux 6.18 baseline (**`6.18.21-os4.0.5.0`** -> `dts-current`, 9 pure UTF-8 `.dts` sources) resides in [`../dts-reconstructed/`](../dts-reconstructed/) and compiles deterministically via:

```bash
make b overlays
make dtboimg-hmos
```
