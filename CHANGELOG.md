**English** | [简体中文](CHANGELOG.zh-CN.md)

# Changelog

## `v0.1.0` (2026-11-29)

- Dedicated HarmonyOS / UniOHOS Linux 6.18 kernel adaptation repository for Xiaomi `XRING O1` (`main`).
- Decoupled platform-neutral base DeviceTrees to upstream [`Hi-Jiajun/xiaomi-dijun-devicetree`](https://github.com/Hi-Jiajun/xiaomi-dijun-devicetree), retaining strictly HarmonyOS incremental overlays (`overlays/hmos-usb-peripheral.dts`).
- UniOHOS IPC v2 + `F2FS` `HMFS ioctl` compatibility patches (`patches/20-hmos/`), optional `6.18.65` LTS & `XRING O1` performance patches (`00-upstream-lts/`, `10-xring-opt/`), and three custom zero-GOT `.ko` C sources (`kmod/`).
