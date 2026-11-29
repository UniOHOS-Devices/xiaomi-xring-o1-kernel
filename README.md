**English** | [简体中文](README.zh-CN.md)

# UniOHOS-Devices/xiaomi-xring-o1-kernel

**Dedicated UniOHOS Linux 6.18 Pure-Source DeviceTree, Kernel Patch Stack, and Custom `.ko` Kernel Modules for Xiaomi `XRING O1` (`GPL-2.0-only`)**

> **Early Development & Compliance Sanitization Notice**
>
> UniOHOS is currently under **active early development**. Documentation, interfaces, and repository layouts may undergo major breaking changes and are **not yet considered stable**; please understand the risks before testing or relying on any component.
>
> For open-source license, trademark, and compliance reasons, parts of the code, configurations, and paths in these public repositories have been **sanitized, parameterized, or omitted**, and no proprietary firmware or non-public workarounds are included. Developers building on their own hardware will need to review the source and locally configure, revise, or supplement relevant sections to use them properly. Developers and device porters are warmly welcome to join via Issues, Discussions, and Pull Requests to improve the ecosystem together.

> **Legal & Trademark Notice**
>
> **UniOHOS** is an independent, non-profit open-source community dedicated to OpenHarmony ecosystem porting and multi-platform hardware adaptation.
> 1. **Non-Affiliation**: UniOHOS is **NOT** affiliated with, endorsed by, sponsored by, or authorized by Huawei Technologies Co., Ltd., the OpenAtom Foundation, Xiaomi Corporation, Qualcomm Incorporated, MediaTek Inc., Arm Limited, or any device manufacturer. Product and technology names such as `OpenHarmony`, `HarmonyOS`, `Xiaomi`, `HyperOS`, `XRING`, `Snapdragon`, `Dimensity`, and `Arm` are trademarks of their respective owners and are referenced strictly under **Nominative Fair Use** to describe hardware compatibility and interface specifications.
> 2. **Zero Proprietary Binary Hosting**: UniOHOS and UniOHOS-Devices Git repositories host **ONLY** original open-source source code, build recipes, and documentation. **Zero bytes** of proprietary system images, closed-source shared libraries, closed-source kernel modules, trusted applications, proprietary firmware, or commercial packages are stored, hosted, or redistributed.

---

## Repository Contents (`main`)

This repository is dedicated exclusively to **UniOHOS / OpenHarmony** on Xiaomi `XRING O1` silicon and maintains a single clean default branch **`main`** (tagged `v0.1.0`):

| Directory | Contents |
| :--- | :--- |
| `dts-reconstructed/6.18.21-os4.0.5.0/` (`dts-current`) | 9 pure UTF-8 Linux 6.18 `.dts` sources (`base.dts` + 8 board `dtbo/*.dts` overlays; zero `.dtb`/`.dtbo` binaries). |
| `overlays/` & `include/dt-bindings/` | UniOHOS USB peripheral overlay (`hmos-usb-peripheral.dts`), custom `.dtso` overlays, and DeviceTree binding headers. |
| `patches/00-upstream-lts/` | Linux `6.18.32 -> 6.18.65` KMI-safe LTS backports. |
| `patches/10-xring-opt/` | `XRING O1` ARM64 `LZ4P-Ultra` / EROFS / ZRAM / ThinLTO / block write-guard patches. |
| `patches/20-hmos/` | UniOHOS read-only typed IPC v2 table and `F2FS` `HMFS ioctl` (`0xf5xx`) compatibility patches. |
| `kmod/` | 3 custom out-of-tree zero-GOT `.ko` C sources (`dijun_hmos_vip_bridge`, `dijun_rekernel_hmos`, `dijun_pps_smartfv_unlock`; optional charging-policy tuning module `dijun_pps_smartfv_unlock` is provided for testing at the user's own risk). |
| `configs/6.18/` & `symvers/` | Linux 6.18 UniOHOS kernel config fragments, KMI symbol whitelists, and plain-text `.symvers` CRC tables. |
| `scripts/` & `tools/` | Device-specific helpers (`build-dtbo-hmos.py`, `patch-module-crc.py`) and offline verification scripts (`make verify`; generic GKI tools live solely in [`UniOHOS/gki-sdk`](https://github.com/UniOHOS/gki-sdk)). |
| `docs/` | DeviceTree notes, hardware module closures, and GKI KMI alignment references. |

> For upstream vendor Android 15 (Linux 6.6) reference DeviceTree sources, refer directly to Xiaomi's official open-source kernel repository rather than mirroring it here.

### Multi-Device Support on Shared `XRING O1`

All devices powered by `XRING O1` (phones and tablets) share this single **`main`** branch. Board hardware differences (panel timing, touch IC, battery/speaker layout) are represented as distinct `.dts`/`.dtbo` targets selected by `kernel.dtbo_target` in [`UniOHOS/devices`](https://github.com/UniOHOS/devices).

---

## Pure-Source Build & Audit Quick Start

```bash
# Install UniOHOS/gki-sdk (or export GKI_SDK_TOOLS=/path/to/gki-sdk/gki_porting_sdk/tools)
make b overlays        # Compile all 9 pure-text .dts sources & overlays via dtc
make dtboimg-hmos      # Build dtbo-os4050-hmos.img from pure-text .dts + overlay
make verify            # Run standalone pure-source DTS + audit gate
```

## License

Licensed under **`GPL-2.0-only`** (see [`LICENSE`](LICENSE), [`COPYING`](COPYING), [`LICENSES/preferred/GPL-2.0`](LICENSES/preferred/GPL-2.0), [`LICENSES/exceptions/Linux-syscall-note`](LICENSES/exceptions/Linux-syscall-note), and [`NOTICE`](NOTICE); auxiliary build/audit scripts under [`LICENSE-MIT`](LICENSE-MIT)). Zero proprietary binaries exist in any commit.
