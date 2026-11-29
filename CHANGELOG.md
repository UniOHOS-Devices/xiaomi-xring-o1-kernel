**English** | [简体中文](CHANGELOG.zh-CN.md)

# Changelog

## `v0.1.0` (2026-11-29)

- Dedicated single-branch (`main`) UniOHOS Linux 6.18 kernel support repository for Xiaomi `XRING O1`.
- Pure-text Linux 6.18 DeviceTree baseline (`dts-reconstructed/6.18.21-os4.0.5.0/`, 9 `.dts` sources) and `overlays/hmos-usb-peripheral.dts` (zero `.dtb`/`.dtbo` binaries).
- Linux `6.18.32 -> 6.18.65` KMI-safe LTS patch stack (`patches/00-upstream-lts/`), `XRING O1` performance/storage patches (`patches/10-xring-opt/`), and UniOHOS IPC v2 + `F2FS` `HMFS ioctl` compatibility patches (`patches/20-hmos/`).
- Three custom out-of-tree zero-GOT `.ko` kernel module C sources under `kmod/` (`dijun_hmos_vip_bridge`, `dijun_rekernel_hmos`, `dijun_pps_smartfv_unlock`).
