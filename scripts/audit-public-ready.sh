#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# UniOHOS-Devices/xiaomi-xring-o1-kernel Pure-Source Hygiene & GPL-2.0 Audit Gate
set -euo pipefail
unset PYTHONHOME PYTHONPATH
export PYTHONDONTWRITEBYTECODE=1

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"

python3 -B - <<'PY'
import glob
import os
import re
import subprocess
import sys

req_files = [
    "LICENSE",
    "COPYING",
    "LICENSES/preferred/GPL-2.0",
    "LICENSES/exceptions/Linux-syscall-note",
    "LICENSE-MIT",
    "NOTICE",
    "overlays/hmos-usb-peripheral.dts",
]
errs = []
for rf in req_files:
    if not os.path.isfile(rf) or os.path.getsize(rf) == 0:
        errs.append(f"missing_license_or_contract:{rf}")

dts_sources = glob.glob("dts-reconstructed/*/base.dts") + glob.glob("dts-reconstructed/*/dtbo/*.dts")
real_dts = [p for p in dts_sources if not os.path.islink(os.path.dirname(p)) and not os.path.islink(os.path.dirname(os.path.dirname(p)))]
if len(real_dts) != 9:
    errs.append(f"expected_9_reconstructed_dts_got:{len(real_dts)}")

FORBIDDEN_EXTS = (".so", ".ko", ".img", ".erofs", ".hap", ".apk", ".ta", ".bin", ".fw", ".dtb", ".dtbo", ".pyc", ".key", ".pem", ".ttf", ".otf", ".sdf")
TM_EN = "\x6c\x65\x69\x63\x61"
TM_ZH = "\u5f95\u5361"
AV_TM_EN = "\x64\x6f\x6c\x62\x79|\x64\x6f\x76\x69|\x73\x61\x76\x69\x74\x65\x63\x68"
PATS = [
    ("host_home", re.compile(r"/" + "home" + r"/(?!runner\b|ubuntu\b|user\b|dijun\b|debian\b|uniohos\b)[a-zA-Z0-9._-]+")),
    ("serial_hex", re.compile(r"(?<![A-Fa-f0-9])0285[A-Fa-f0-9]{8,16}(?![A-Fa-f0-9])", re.I)),
    ("priv_key", re.compile(r"-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----")),
    ("rec_rm", re.compile(r"\brm\s+-[a-zA-Z]*r[a-zA-Z]*f\b")),
    ("optical_en", re.compile(TM_EN, re.I)),
    ("optical_zh", re.compile(TM_ZH)),
    ("av_tm_en", re.compile(AV_TM_EN, re.I)),
    ("root_kw", re.compile("\x73\x75\x6b\x69\x73\x75|\x6b\x65\x72\x6e\x65\x6c\x73\x75|\x73\x75\x73\x66\x73|jiagu_" + "stealth|su_" + "guard|verifiedbootstate=" + "green|flash[.]" + "locked=1", re.I)),
    ("commercial_cfg_or_bypass", re.compile("app_" + "signature|HWSTARTUP" + "GUIDE|activation_" + "lock|native_screenlock_" + "request|fsverity-" + "compat|dijun_screen_" + "unlock|sheng_memavailable_" + "kb")),
]

tracked = subprocess.check_output(["git", "ls-files"], text=True).splitlines()
for f in tracked:
    if os.path.islink(f):
        if not os.path.exists(f):
            errs.append(f"broken_symlink:{f}")
        continue
    if f.lower().endswith(FORBIDDEN_EXTS):
        errs.append(f"forbidden_ext:{f}")
        continue
    raw = open(f, "rb").read()
    if b"\x00" in raw:
        errs.append(f"binary_blob:{f}")
        continue
    txt = raw.decode("utf-8", errors="strict")
    for label, rx in PATS:
        if rx.search(txt):
            errs.append(f"{label}:{f}")

for pf in sorted(glob.glob("patches/**/*.patch", recursive=True)):
    ptxt = open(pf, encoding="utf-8").read()
    if "--- a/" not in ptxt or "+++ b/" not in ptxt or "\n@@ " not in ptxt:
        errs.append(f"bad_patch_header:{pf}")

if os.path.isdir("kmod"):
    for cf in sorted(glob.glob("kmod/*.c")):
        ctxt = open(cf, encoding="utf-8").read()
        if "SPDX-License-Identifier:" not in ctxt:
            errs.append(f"missing_spdx:{cf}")
        code_only = re.sub(r"/\*.*?\*/|//[^\n]*", "", ctxt, flags=re.S)
        if re.search(r"\bextern\b[^;]*\b__weak\b", code_only) or "__attribute__((weak))" in code_only:
            errs.append(f"weak_extern_got_hazard:{cf}")

revs = subprocess.check_output(["git", "rev-list", "--no-merges", "--all"], text=True).splitlines()
for rev in revs:
    msg = subprocess.check_output(["git", "show", "-s", "--format=%B", rev], text=True)
    if "Signed-off-by:" not in msg:
        errs.append(f"missing_dco:{rev[:12]}")

if errs:
    for e in errs:
        print("FAIL:", e, file=sys.stderr)
    sys.exit(1)
print("PUBLIC-AUDIT PASS")
PY
