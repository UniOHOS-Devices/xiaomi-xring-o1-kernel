**English** | [简体中文](README.zh-CN.md)

# UniOHOS-Devices/xiaomi-xring-o1-kernel

**OpenHarmony / HarmonyOS Linux 6.18 Kernel Adaptation, Incremental Overlays, and Custom `.ko` Modules for Xiaomi `XRING O1` (`GPL-2.0-only`)**

> **Early Development & Compliance**: UniOHOS is under active development and interfaces may change. Public repositories contain source code, recipes, and documentation only (no proprietary firmware or prebuilt commercial images); see [`LEGAL.md`](https://github.com/UniOHOS/.github/blob/main/LEGAL.md) for full compliance and non-affiliation terms.

---

## Related Upstream Repositories

Platform-neutral base DeviceTrees are maintained separately upstream to avoid duplicating files across repositories:

- **Platform-Neutral `dijun` DeviceTree & Multi-OS Kernel Baselines (`OS2` / `OS3` / `OS4` / `custom-6.18`)**: [`Hi-Jiajun/xiaomi-dijun-devicetree`](https://github.com/Hi-Jiajun/xiaomi-dijun-devicetree)
- **Official Xiaomi Open-Source Kernel Reference (`Android 15 V` / `6.6.30`)**: [`MiCode/Xiaomi_Kernel_OpenSource` (`dijun-v-oss`)](https://github.com/MiCode/Xiaomi_Kernel_OpenSource/tree/dijun-v-oss)
- **GKI ABI / KMI / KCFI / DTB Verification Toolkit**: [`UniOHOS/gki-sdk`](https://github.com/UniOHOS/gki-sdk)

---

## Repository Contents (`main`)

| Directory | Contents |
| :--- | :--- |
| `patches/20-hmos/` | **Core OpenHarmony / HarmonyOS compatibility patches**: read-only typed OpenHarmony IPC v2 dispatch table and `F2FS` `HMFS ioctl` (`0xf5xx`) compatibility layer. |
| `overlays/` & `include/dt-bindings/` | Incremental USB Type-C peripheral overlay (`hmos-usb-peripheral.dts`, merged onto upstream `Hi-Jiajun/xiaomi-dijun-devicetree` via `make dtboimg-hmos`). |
| `kmod/` | 3 custom out-of-tree zero-GOT `.ko` C sources (`dijun_hmos_vip_bridge`, `dijun_rekernel_hmos`, and optional research module `dijun_pps_smartfv_unlock` used at your own risk). |
| `patches/00-upstream-lts/` & `10-xring-opt/` | Optional KMI-safe Linux `6.18.32 -> 6.18.65` LTS backports and `XRING O1` `LZ4P-Ultra` ZRAM/EROFS optimization patches (selected via `build-kernel.sh --profile hmos-opt4`, which combines the OpenHarmony IPC/F2FS patches with the optimization set). |
| `configs/6.18/` & `symvers/` | Linux 6.18 UniOHOS kernel config fragments (`hmos-opt4-v331.config`), KMI symbol whitelists, and plain-text `.symvers` CRC anchors. |
| `scripts/`, `tools/` & `docs/` | `build-dtbo-hmos.py`, `build-kernel.sh`, `build-extmod.sh`, and 19-module early-boot topology (`docs/hardware-contracts/os4_19mods_topology.json`). |

---

## Build & Verification Quick Start

```bash
# Clone upstream DeviceTree baseline & GKI SDK into .devicetree / .gki-sdk:
git clone https://github.com/Hi-Jiajun/xiaomi-dijun-devicetree.git .devicetree
git clone https://github.com/UniOHOS/gki-sdk.git .gki-sdk

make overlays          # Compile incremental .dtbo overlays
make dtboimg-hmos      # Merge hmos-usb-peripheral.dts onto upstream xiaomi-dijun-devicetree
make verify            # Run overlay, DTBO merge, and zero-binary/DCO hygiene gate
```

## License & Compliance

- Licensed under **`GPL-2.0-only`** (see [`LICENSE`](LICENSE), [`COPYING`](COPYING), [`LICENSES/preferred/GPL-2.0`](LICENSES/preferred/GPL-2.0), [`LICENSES/exceptions/Linux-syscall-note`](LICENSES/exceptions/Linux-syscall-note), and [`NOTICE`](NOTICE); auxiliary build/audit scripts under [`LICENSE-MIT`](LICENSE-MIT)).
- **Compliance & Contributing**: Source and configuration only (zero proprietary binaries); commits require DCO 1.1 sign-off (`git commit -s`). See [`LEGAL.md`](https://github.com/UniOHOS/.github/blob/main/LEGAL.md) and [`CONTRIBUTING.md`](https://github.com/UniOHOS/.github/blob/main/CONTRIBUTING.md).
- **Non-Affiliation**: Independent open-source community, not affiliated with any silicon or device vendor; brand names are used solely for hardware compatibility identification.
