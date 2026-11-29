# SPDX-License-Identifier: GPL-2.0-only
# UniOHOS-Devices/xiaomi-xring-o1-kernel Pure-Source DeviceTree & Custom Module Makefile
# Zero proprietary or prebuilt .dtb/.dtbo blobs in repository; all outputs compile from pure .dts text.

export PYTHONDONTWRITEBYTECODE := 1

ROOT     := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
B        := $(ROOT)/build
BVER     ?= 6.18.21-os4.0.5.0
DTC      ?= dtc
CPP      ?= cpp
JOBS     ?= 8

OVL_CPPFLAGS := -nostdinc -undef -D__DTS__ -x assembler-with-cpp -I$(ROOT)/include

B_VERS := 6.18.21-os4.0.5.0
B_BASES := $(foreach v,$(B_VERS),$(B)/b/$(v)/base.dtb)
B_DTBO_SRCS := $(foreach v,$(B_VERS),$(sort $(wildcard $(ROOT)/dts-reconstructed/$(v)/dtbo/*.dts)))
B_DTBOS := $(patsubst $(ROOT)/dts-reconstructed/%.dts,$(B)/b/%.dtbo,$(B_DTBO_SRCS))
B_O2S_LINKS := $(foreach v,$(B_VERS),$(B)/b/$(v)/o2s_phone_overlay.dtbo)
B_TARGETS := $(B_BASES) $(B_DTBOS) $(B_O2S_LINKS)

OVL_ROOT_SRCS := $(sort $(wildcard $(ROOT)/overlays/*.dts))
OVL_ROOT_TARGETS := $(patsubst $(ROOT)/overlays/%.dts,$(B)/overlays/%.dtbo,$(OVL_ROOT_SRCS))
OVL_CUST_SRCS := $(sort $(wildcard $(ROOT)/overlays/custom/*.dtso))
OVL_CUST_TARGETS := $(patsubst $(ROOT)/overlays/custom/%.dtso,$(B)/overlays/%.dtbo,$(OVL_CUST_SRCS))
OVL_TARGETS := $(OVL_ROOT_TARGETS) $(OVL_CUST_TARGETS)

.PHONY: all b overlays dtboimg dtboimg-os4 dtboimg-hmos verify check audit clean help
.DEFAULT_GOAL := b

all: b overlays
b: $(B_TARGETS)
overlays: $(OVL_TARGETS)

$(B)/b/%/base.dtb: $(ROOT)/dts-reconstructed/%/base.dts
	@mkdir -p $(@D)
	$(DTC) -q -@ -I dts -O dtb -o $@ $< 2>$@.dtc.log

$(B)/b/%.dtbo: $(ROOT)/dts-reconstructed/%.dts
	@mkdir -p $(@D)
	$(DTC) -q -@ -I dts -O dtb -o $@ $< 2>$@.dtc.log

$(B)/b/%/o2s_phone_overlay.dtbo: $(B)/b/%/dtbo/entry05_id090f0000_rev0.dtbo
	@mkdir -p $(@D)
	ln -sfn dtbo/entry05_id090f0000_rev0.dtbo $@

$(B)/overlays/%.dtbo: $(ROOT)/overlays/%.dts
	@mkdir -p $(@D)
	$(CPP) $(OVL_CPPFLAGS) $< -o $@.pp
	$(DTC) -q -@ -I dts -O dtb -o $@ $@.pp 2>$@.dtc.log

$(B)/overlays/%.dtbo: $(ROOT)/overlays/custom/%.dtso
	@mkdir -p $(@D)
	$(CPP) $(OVL_CPPFLAGS) $< -o $@.pp
	$(DTC) -q -@ -I dts -O dtb -o $@ $@.pp 2>$@.dtc.log

dtboimg: dtboimg-hmos

dtboimg-os4: b
	@TOOLS_DIR="$${GKI_SDK_TOOLS:-}"; \
	if [ -z "$$TOOLS_DIR" ]; then TOOLS_DIR=$$(unset PYTHONHOME PYTHONPATH && python3 -B -c "import os, pathlib; p = pathlib.Path('$(ROOT)').parents[1] / 'UniOHOS' / 'gki-sdk' / 'gki_porting_sdk' / 'tools'; print(p if p.is_dir() else '')" 2>/dev/null || true); fi; \
	if [ -z "$$TOOLS_DIR" ]; then TOOLS_DIR=$$(unset PYTHONHOME PYTHONPATH && python3 -B -c "import gki_porting_sdk, os; print(os.path.join(os.path.dirname(gki_porting_sdk.__file__), 'tools'))" 2>/dev/null || true); fi; \
	test -f "$$TOOLS_DIR/mkdtboimg.py" || { echo "ERROR: install UniOHOS/gki-sdk or set GKI_SDK_TOOLS=/path/to/gki_porting_sdk/tools" >&2; exit 1; }; \
	unset PYTHONHOME PYTHONPATH && python3 -B "$$TOOLS_DIR/mkdtboimg.py" --out $(B)/dtbo-6.18.21-os4.0.5.0.img \
	  $(foreach f,$(sort $(wildcard $(B)/b/6.18.21-os4.0.5.0/dtbo/*.dtbo)),--entry $(f))

dtboimg-hmos:
	@mkdir -p $(B)
	unset PYTHONHOME PYTHONPATH && python3 -B $(ROOT)/tools/build-dtbo-hmos.py \
	  --dts-dir $(ROOT)/dts-reconstructed/6.18.21-os4.0.5.0/dtbo \
	  --overlay $(ROOT)/overlays/hmos-usb-peripheral.dts \
	  --dtc $(DTC) \
	  --work $(B)/dtbo-hmos \
	  --out $(B)/dtbo-os4050-hmos.img

verify:
	bash $(ROOT)/scripts/verify.sh

check: verify

audit:
	bash $(ROOT)/scripts/audit-public-ready.sh --check-history

clean:
	unset PYTHONHOME PYTHONPATH && python3 -B -c "import os, shutil; p='$(B)'; os.path.isdir(p) and shutil.rmtree(p)"
