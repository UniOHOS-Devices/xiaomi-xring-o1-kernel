#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Standalone pure-source offline verification for UniOHOS-Devices/xiaomi-xring-o1-kernel
set -euo pipefail
unset PYTHONHOME PYTHONPATH
export PYTHONDONTWRITEBYTECODE=1

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"

resolve_gki_sdk_tools() {
    if [ -n "${GKI_SDK_TOOLS:-}" ] && [ -d "${GKI_SDK_TOOLS}" ]; then
        printf '%s' "${GKI_SDK_TOOLS}"
        return 0
    fi
    for cand in         "${ROOT}/.gki-sdk/gki_porting_sdk/tools"         "${ROOT}/../../UniOHOS/gki-sdk/gki_porting_sdk/tools"         "${ROOT}/../gki-sdk/gki_porting_sdk/tools"; do
        if [ -f "${cand}/mkdtboimg.py" ]; then
            printf '%s' "${cand}"
            return 0
        fi
    done
    python3 -B -c "import gki_porting_sdk, os; print(os.path.join(os.path.dirname(gki_porting_sdk.__file__), 'tools'))" 2>/dev/null || true
}

GKI_SDK_TOOLS="$(resolve_gki_sdk_tools)"
export GKI_SDK_TOOLS
if [ -z "${GKI_SDK_TOOLS}" ] || [ ! -f "${GKI_SDK_TOOLS}/dtbo-extract.py" ]; then
    echo "ERROR: UniOHOS/gki-sdk not found. Clone https://github.com/UniOHOS/gki-sdk into .gki-sdk or set GKI_SDK_TOOLS=/path/to/gki_porting_sdk/tools" >&2
    exit 1
fi

if command -v dtc >/dev/null 2>&1; then
    mkdir -p build
    make -s -B overlays
    echo "PASS  HarmonyOS incremental DTBO overlays compiled"
    for dt_cand in "${DIJUN_DT_DIR:-}" "${ROOT}/.devicetree" "${ROOT}/../../personal-public/xiaomi-dijun-devicetree" "${ROOT}/../xiaomi-dijun-devicetree"; do
        if [ -n "$dt_cand" ] && [ -d "$dt_cand/dts-reconstructed/6.18.21-os4.0.5.0/dtbo" ]; then
            DIJUN_DT_DIR="$dt_cand" make -s dtboimg-hmos
            python3 -B "${GKI_SDK_TOOLS}/dtbo-extract.py" --img build/dtbo-os4050-hmos.img --info | grep -q "entries=8"
            echo "PASS  dtbo-os4050-hmos.img merged with upstream xiaomi-dijun-devicetree (8 entries)"
            break
        fi
    done
else
    echo "SKIP  dtc not installed; skipping DTB compilation"
fi

test -s vendor-modules.symvers
python3 -B "${GKI_SDK_TOOLS}/module-inventory.py" --help >/dev/null
python3 -B "${GKI_SDK_TOOLS}/kcfi-ko-gate.py" --help >/dev/null
bash scripts/audit-public-ready.sh --check-history
echo "VERIFY PASS"
