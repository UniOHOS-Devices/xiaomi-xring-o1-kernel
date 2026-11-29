**English** | [简体中文](README.zh-CN.md)

# UniOHOS-Devices/xiaomi-xring-o1-kernel

**HarmonyOS / OpenHarmony Linux 6.18 Kernel Adaptation, Incremental Overlays, and Custom `.ko` Modules for Xiaomi `XRING O1` (`GPL-2.0-only`)**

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

## Related Upstream Repositories

To maintain clean separation between platform-neutral hardware descriptions and HarmonyOS-specific kernel adaptations, base DeviceTrees are not duplicated in this repository:

- **Platform-Neutral `dijun` DeviceTree & Multi-OS Kernel Baselines (`OS2` / `OS3` / `OS4` / `custom-6.18`)**: [`Hi-Jiajun/xiaomi-dijun-devicetree`](https://github.com/Hi-Jiajun/xiaomi-dijun-devicetree)
- **Official Xiaomi Open-Source Kernel Reference (`Android 15 V` / `6.6.30`)**: [`MiCode/Xiaomi_Kernel_OpenSource` (`dijun-v-oss`)](https://github.com/MiCode/Xiaomi_Kernel_OpenSource/tree/dijun-v-oss)
- **GKI ABI / KMI / KCFI / DTB Verification Toolkit**: [`UniOHOS/gki-sdk`](https://github.com/UniOHOS/gki-sdk)

---

## Repository Contents (`main`)

| Directory | Contents |
| :--- | :--- |
| `patches/20-hmos/` | **Core HarmonyOS compatibility patches**: read-only typed OpenHarmony IPC v2 dispatch table and `F2FS` `HMFS ioctl` (`0xf5xx`) compatibility layer. |
| `overlays/` & `include/dt-bindings/` | HarmonyOS incremental USB Type-C peripheral overlay (`hmos-usb-peripheral.dts`, merged onto upstream `Hi-Jiajun/xiaomi-dijun-devicetree` via `make dtboimg-hmos`). |
| `kmod/` | 3 custom out-of-tree zero-GOT `.ko` C sources (`dijun_hmos_vip_bridge`, `dijun_rekernel_hmos`, and optional research module `dijun_pps_smartfv_unlock` used at your own risk). |
| `patches/00-upstream-lts/` & `10-xring-opt/` | Optional KMI-safe Linux `6.18.32 -> 6.18.65` LTS backports and `XRING O1` `LZ4P-Ultra` ZRAM/EROFS optimization patches (`--profile hmos-opt4`). |
| `configs/6.18/` & `symvers/` | Linux 6.18 UniOHOS kernel config fragments (`hmos-opt4-v331.config`), KMI symbol whitelists, and plain-text `.symvers` CRC anchors. |
| `scripts/`, `tools/` & `docs/` | `build-dtbo-hmos.py`, `build-kernel.sh`, `build-extmod.sh`, and 19-module early-boot topology (`docs/hardware-contracts/os4_19mods_topology.json`). |

---

## Build & Verification Quick Start

```bash
# Clone upstream DeviceTree baseline & GKI SDK alongside or into .devicetree / .gki-sdk:
git clone https://github.com/Hi-Jiajun/xiaomi-dijun-devicetree.git .devicetree
git clone https://github.com/UniOHOS/gki-sdk.git .gki-sdk

make overlays          # Compile HarmonyOS incremental .dtbo overlays
make dtboimg-hmos      # Merge hmos-usb-peripheral.dts onto upstream xiaomi-dijun-devicetree
make verify            # Run full overlay, DTBO merge, and zero-binary/DCO hygiene gate
```

## License

Licensed under **`GPL-2.0-only`** (see [`LICENSE`](LICENSE), [`COPYING`](COPYING), [`LICENSES/preferred/GPL-2.0`](LICENSES/preferred/GPL-2.0), [`LICENSES/exceptions/Linux-syscall-note`](LICENSES/exceptions/Linux-syscall-note), and [`NOTICE`](NOTICE); auxiliary build/audit scripts under [`LICENSE-MIT`](LICENSE-MIT)). Zero proprietary binaries exist in any commit.
