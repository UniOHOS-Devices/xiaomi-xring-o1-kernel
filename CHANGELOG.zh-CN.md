[English](CHANGELOG.md) | **简体中文**

# 版本变更记录

## `v0.1.0` (2026-11-29)

- 建立面向 UniOHOS 的小米玄戒 `XRING O1` 单一默认分支（`main`）Linux 6.18 内核支持仓库。
- 收录 9 份纯文本 Linux 6.18 设备树基线源码（`dts-reconstructed/6.18.21-os4.0.5.0/`）与 `overlays/hmos-usb-peripheral.dts`（零 `.dtb`/`.dtbo` 二进制）。
- 收录 Linux `6.18.32 -> 6.18.65` KMI 兼容 LTS 补丁栈（`patches/00-upstream-lts/`）、`XRING O1` 性能与存储优化补丁（`patches/10-xring-opt/`），以及 UniOHOS IPC v2 与 `F2FS` `HMFS ioctl` 兼容补丁（`patches/20-hmos/`）。
- 收录 `kmod/` 下 3 枚自定义树外零 GOT `.ko` 模块 C 源码（`dijun_hmos_vip_bridge`、`dijun_rekernel_hmos`、`dijun_pps_smartfv_unlock`）。
