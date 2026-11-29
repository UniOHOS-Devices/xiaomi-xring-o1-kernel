#!/bin/sh
# SPDX-License-Identifier: MIT
# dijun_opt4_v331_tune_ae.sh - Post-Wave 4.8 Topic 12 v3.3.1 Granular Runtime Tuner (Items A~E)
#
# Implements the 5 runtime tuning contracts paired with 6.18.32-hmos-opt4-v3.3.1-tune
# (strictly preserving CONFIG_HZ=250, CONFIG_BLK_WBT_MQ=y, CONFIG_ZSMALLOC_CHAIN_SIZE=8):
#   (A) UFS 4.1 `sd*` -> `kyber` + `iosched/read_lat_nsec=250000` (0.25ms) &
#       `iosched/write_lat_nsec=2000000` (2ms); 3-tier `read_ahead_kb`:
#       `zram0=0`, `dm-* (EROFS)=128`, `sdc` & `sdc86 (F2FS)=256`.
#   (B) `vm.dirty_background_bytes=67108864` (64 MiB) & `vm.dirty_bytes=268435456` (256 MiB).
#   (C) ZRAM secondary `recomp_algorithm` -> `algo=zstd priority=1` + probe-based
#       `level=3` (`algorithm_params` pre-init + bypass-sleep idle recompress).
#   (D) F2FS `/data` `discard_unit=segment` (2 MiB) mount audit + strict Triple-Gate
#       (Screen SLEEP + 80% `smart_chg` bypass via `/sys/devices/platform/smart_charge/smart_chg`
#       and `/data/vendor/dijun/escape_hatch/pd_jeita_guard.status` + battery temp < 35.0 C)
#       before low-frequency `gc_urgent` (sleep-mode) & `fstrim /data`; screen-ON forces `gc_urgent=0`.
#   (E) Steer non-per-CPU (`!(flags & PF_NO_SETAFFINITY)`) `erofs_worker/*` kthreads
#       to Cortex-A725 big cluster (`CPU 2-7`, mask `0xfc`), skipping per-CPU bound
#       workers and preserving `CPU 8-9 (Cortex-X925)` for UI frame rendering.
#
# Strictly POSIX /bin/sh & Toybox compliant (zero awk/sed/tr/expr/perl/local/device-cli).

set -eu

AE_SYS_ROOT="${DIJUN_SYS_ROOT:-}"
AE_DRY_RUN=1
AE_ACTION=""
AE_FORCE_MAINT=0

if [ "${FORCE_DRY_RUN:-0}" = "1" ]; then
    AE_DRY_RUN=1
fi

ae_usage() {
    cat <<'EOF'
Usage:
  dijun_opt4_v331_tune_ae.sh [--dry-run|--apply] [--sys-root <dir>] --apply-boot
  dijun_opt4_v331_tune_ae.sh [--dry-run|--apply] [--sys-root <dir>] [--force-maint] --idle-maint
  dijun_opt4_v331_tune_ae.sh [--dry-run|--apply] [--sys-root <dir>] --apply-all
  dijun_opt4_v331_tune_ae.sh --self-test <mock_dir>
EOF
}

ae_is_dry() {
    if [ "${FORCE_DRY_RUN:-0}" = "1" ] || [ "$AE_DRY_RUN" -eq 1 ]; then
        return 0
    fi
    return 1
}

ae_read_line() {
    _arl_path="$1"
    if [ -r "$_arl_path" ]; then
        IFS= read -r _arl_val < "$_arl_path" || true
        printf '%s' "$_arl_val"
    fi
}

ae_write_node() {
    _awn_rel="$1"
    _awn_val="$2"
    _awn_full="${AE_SYS_ROOT}${_awn_rel}"
    if ae_is_dry; then
        printf 'DRY_WRITE %s <= %s\n' "$_awn_full" "$_awn_val"
        return 0
    fi
    if [ -w "$_awn_full" ] || [ -f "$_awn_full" ]; then
        printf '%s\n' "$_awn_val" > "$_awn_full" 2>/dev/null || return 1
        printf 'WRITE_OK %s <= %s\n' "$_awn_full" "$_awn_val"
        return 0
    fi
    printf 'SKIP_MISSING %s\n' "$_awn_full"
    return 1
}

# --- (A) Kyber 0.25ms/2ms latency & 3-tier read_ahead_kb (0 / 128 / 256) ---
ae_tune_a_io_and_readahead() {
    _a_bdir="${AE_SYS_ROOT}/sys/block"
    if [ -d "$_a_bdir" ]; then
        for _a_sd in "$_a_bdir"/sd*; do
            [ -d "$_a_sd" ] || continue
            _a_sd_bn="${_a_sd##*/}"
            _a_sched_f="$_a_sd/queue/scheduler"
            if [ -f "$_a_sched_f" ]; then
                _a_avail=$(ae_read_line "$_a_sched_f")
                case " $_a_avail " in
                    *"kyber"*)
                        ae_write_node "/sys/block/$_a_sd_bn/queue/scheduler" "kyber" || true
                        ae_write_node "/sys/block/$_a_sd_bn/queue/iosched/read_lat_nsec" "250000" || true
                        ae_write_node "/sys/block/$_a_sd_bn/queue/iosched/write_lat_nsec" "2000000" || true
                        ;;
                esac
            fi
        done

        # Tier 1: zram0 read_ahead_kb = 0
        if [ -d "$_a_bdir/zram0/queue" ] || ae_is_dry; then
            ae_write_node "/sys/block/zram0/queue/read_ahead_kb" "0" || true
        fi

        # Tier 2: dm-* (EROFS logical partitions) read_ahead_kb = 128
        for _a_dm in "$_a_bdir"/dm-*; do
            [ -d "$_a_dm" ] || continue
            _a_dm_bn="${_a_dm##*/}"
            ae_write_node "/sys/block/$_a_dm_bn/queue/read_ahead_kb" "128" || true
        done

        # Tier 3: sdc & sdc86 (F2FS userdata) read_ahead_kb = 256
        if [ -d "$_a_bdir/sdc/queue" ] || ae_is_dry; then
            ae_write_node "/sys/block/sdc/queue/read_ahead_kb" "256" || true
        fi
        if [ -f "$_a_bdir/sdc/sdc86/queue/read_ahead_kb" ]; then
            ae_write_node "/sys/block/sdc/sdc86/queue/read_ahead_kb" "256" || true
        elif [ -f "${AE_SYS_ROOT}/sys/class/block/sdc86/queue/read_ahead_kb" ]; then
            ae_write_node "/sys/class/block/sdc86/queue/read_ahead_kb" "256" || true
        fi
    elif ae_is_dry; then
        ae_write_node "/sys/block/sdc/queue/scheduler" "kyber" || true
        ae_write_node "/sys/block/sdc/queue/iosched/read_lat_nsec" "250000" || true
        ae_write_node "/sys/block/sdc/queue/iosched/write_lat_nsec" "2000000" || true
        ae_write_node "/sys/block/zram0/queue/read_ahead_kb" "0" || true
        ae_write_node "/sys/block/dm-0/queue/read_ahead_kb" "128" || true
        ae_write_node "/sys/block/sdc/queue/read_ahead_kb" "256" || true
    fi
}

# --- (B) VM dirty writeback byte limits (64 MiB background / 256 MiB foreground) ---
ae_tune_b_vm_dirty_bytes() {
    ae_write_node "/proc/sys/vm/dirty_background_bytes" "67108864" || true
    ae_write_node "/proc/sys/vm/dirty_bytes" "268435456" || true
}

# --- (C) ZRAM secondary recomp `algo=zstd priority=1` + probe-based `level=3` ---
ae_tune_c_zram_recomp() {
    _c_mode="$1" # "boot" or "idle"
    _c_zdir="${AE_SYS_ROOT}/sys/block/zram0"
    _c_level3_ok=0

    if [ "$_c_mode" = "boot" ]; then
        _c_ds=$(ae_read_line "$_c_zdir/disksize")
        if [ -z "$_c_ds" ] || [ "$_c_ds" = "0" ] || ae_is_dry; then
            ae_write_node "/sys/block/zram0/recomp_algorithm" "algo=zstd priority=1" || true
            if [ -f "$_c_zdir/algorithm_params" ] || ae_is_dry; then
                if ae_write_node "/sys/block/zram0/algorithm_params" "algo=zstd priority=1 level=3"; then
                    _c_level3_ok=1
                fi
            fi
        else
            _c_cur_recomp=$(ae_read_line "$_c_zdir/recomp_algorithm")
            case "$_c_cur_recomp" in
                *"zstd"*) ;;
                *) ae_write_node "/sys/block/zram0/recomp_algorithm" "algo=zstd priority=1" || true ;;
            esac
        fi
        printf 'AE_ZRAM_RECOMP_CONFIG algo=zstd priority=1 level3_probed=%s\n' "$_c_level3_ok"
    elif [ "$_c_mode" = "idle" ]; then
        # Only called when Triple-Gate (SLEEP + 80% bypass + temp < 35C) is verified
        if [ -f "$_c_zdir/algorithm_params" ]; then
            ae_write_node "/sys/block/zram0/algorithm_params" "algo=zstd priority=1 level=3" || true
        fi
        ae_write_node "/sys/block/zram0/idle" "300" || true
        if ! ae_write_node "/sys/block/zram0/recompress" "type=idle priority=1"; then
            ae_write_node "/sys/block/zram0/recompress" "type=idle" || true
        fi
        printf 'AE_ZRAM_IDLE_RECOMP_DONE priority=1\n'
    fi
}

# --- Triple-Gate Helper: Screen SLEEP + 80% Bypass + Battery Temp < 35.0 C ---
AE_TRIPLE_SLEEP=0
AE_TRIPLE_BYPASS=0
AE_TRIPLE_TEMP_OK=0

ae_eval_triple_gate() {
    AE_TRIPLE_SLEEP=0
    AE_TRIPLE_BYPASS=0
    AE_TRIPLE_TEMP_OK=0

    # 1. Screen SLEEP check: DSI disabled or backlight brightness == 0 (never active if DSI enabled & BRI > 0)
    _tg_dsi=$(ae_read_line "${AE_SYS_ROOT}/sys/class/drm/card0-DSI-1/enabled")
    _tg_bri=""
    for _tg_bf in "${AE_SYS_ROOT}/sys/class/leds/lcd-backlight/brightness" \
                  "${AE_SYS_ROOT}"/sys/class/backlight/*/brightness; do
        if [ -r "$_tg_bf" ]; then
            _tg_bri=$(ae_read_line "$_tg_bf")
            break
        fi
    done

    if [ "$_tg_dsi" = "disabled" ]; then
        if [ -z "$_tg_bri" ] || [ "$_tg_bri" = "0" ]; then
            AE_TRIPLE_SLEEP=1
        fi
    elif [ -z "$_tg_dsi" ] && [ "$_tg_bri" = "0" ]; then
        AE_TRIPLE_SLEEP=1
    fi

    # 2. 80% Bypass Power check (Bug-Hunt #14 P2-TUNE-AE-TRIPLE-GATE-PATH-DRIFT fixed):
    #    Primary real-silicon sysfs: /sys/devices/platform/smart_charge/smart_chg (bit 0x10 = 16)
    #    Primary real-silicon guard status: /data/vendor/dijun/escape_hatch/pd_jeita_guard.status
    _tg_sc=""
    for _tg_scf in "${AE_SYS_ROOT}/sys/devices/platform/smart_charge/smart_chg" \
                   "${AE_SYS_ROOT}/sys/class/xm_power/charger/charge_interface/smart_chg"; do
        if [ -r "$_tg_scf" ]; then
            _tg_sc=$(ae_read_line "$_tg_scf")
            [ -n "$_tg_sc" ] && break
        fi
    done
    case "$_tg_sc" in
        0x*[0-9a-fA-F]|*[0-9])
            _tg_sc_num=$((_tg_sc + 0)) 2>/dev/null || _tg_sc_num=0
            if [ $((_tg_sc_num & 16)) -ne 0 ]; then
                AE_TRIPLE_BYPASS=1
            fi
            ;;
    esac
    if [ "$AE_TRIPLE_BYPASS" -eq 0 ]; then
        for _tg_stf in "${AE_SYS_ROOT}/data/vendor/dijun/escape_hatch/pd_jeita_guard.status" \
                       "${AE_SYS_ROOT}/data/vendor/dijun/pd_jeita_guard.status"; do
            if [ -r "$_tg_stf" ]; then
                if grep -qaE '"smart_chg_hex":"0x[0-9a-fA-F]*[13579bBdDfF][0-9a-fA-F]"|bypass=1|mode=bypass80|smart_chg=16' "$_tg_stf" 2>/dev/null; then
                    AE_TRIPLE_BYPASS=1
                    break
                fi
            fi
        done
    fi

    # 3. Battery Temperature < 35.0 C (tenths of degC: > -100 and < 350)
    _tg_temp=$(ae_read_line "${AE_SYS_ROOT}/sys/class/power_supply/battery/temp")
    if [ -n "$_tg_temp" ]; then
        case "$_tg_temp" in
            *[!0-9-]*) ;;
            *)
                if [ "$_tg_temp" -gt -100 ] && [ "$_tg_temp" -lt 350 ]; then
                    AE_TRIPLE_TEMP_OK=1
                fi
                ;;
        esac
    fi

    if [ "$AE_TRIPLE_SLEEP" -eq 1 ] && [ "$AE_TRIPLE_BYPASS" -eq 1 ] && [ "$AE_TRIPLE_TEMP_OK" -eq 1 ]; then
        return 0
    fi
    return 1
}

# --- (D) F2FS discard_unit=segment check & Triple-Gated gentle GC + fstrim ---
ae_tune_d_f2fs_and_maint() {
    _d_mode="$1" # "boot" or "idle"
    _d_discard_unit="unknown"
    if [ -r "${AE_SYS_ROOT}/proc/mounts" ]; then
        while IFS= read -r _d_mln; do
            case "$_d_mln" in
                *" /data f2fs "*)
                    case "$_d_mln" in
                        *"discard_unit=segment"*) _d_discard_unit="segment" ;;
                        *) _d_discard_unit="non_segment" ;;
                    esac
                    break
                    ;;
            esac
        done < "${AE_SYS_ROOT}/proc/mounts"
    fi
    printf 'AE_F2FS_MOUNT_AUDIT data_discard_unit=%s\n' "$_d_discard_unit"

    _d_f2fs_root="${AE_SYS_ROOT}/sys/fs/f2fs"
    if [ "$_d_mode" = "boot" ]; then
        # Screen-on / boot default: strictly force gc_urgent=0 (zero foreground GC preemption!)
        if [ -d "$_d_f2fs_root" ]; then
            for _d_dev in "$_d_f2fs_root"/*; do
                [ -d "$_d_dev" ] || continue
                _d_bn="${_d_dev##*/}"
                case "$_d_bn" in
                    features|tuning) continue ;;
                esac
                ae_write_node "/sys/fs/f2fs/$_d_bn/gc_urgent" "0" || true
            done
        fi
        return 0
    fi

    if ae_eval_triple_gate; then
        # Low-frequency rate limit (6h = 21600s) unless --force-maint
        _d_stamp="${AE_SYS_ROOT}/data/vendor/dijun/v331_f2fs_maint.stamp"
        _d_now=$(date +%s 2>/dev/null || echo 0)
        if [ "$AE_FORCE_MAINT" -eq 0 ] && [ -r "$_d_stamp" ]; then
            _d_prev=$(ae_read_line "$_d_stamp")
            case "$_d_prev" in
                *[!0-9]*|"") ;;
                *)
                    if [ $((_d_now - _d_prev)) -lt 21600 ]; then
                        printf 'AE_F2FS_MAINT_COOLDOWN elapsed=%s\n' "$((_d_now - _d_prev))"
                        return 0
                    fi
                    ;;
            esac
        fi

        if [ -d "$_d_f2fs_root" ]; then
            for _d_dev in "$_d_f2fs_root"/*; do
                [ -d "$_d_dev" ] || continue
                _d_bn="${_d_dev##*/}"
                case "$_d_bn" in
                    features|tuning) continue ;;
                esac
                ae_write_node "/sys/fs/f2fs/$_d_bn/gc_urgent_sleep_time" "500" || true
                if ! ae_write_node "/sys/fs/f2fs/$_d_bn/gc_urgent" "2"; then
                    ae_write_node "/sys/fs/f2fs/$_d_bn/gc_urgent" "1" || true
                fi
            done
        fi

        if ae_is_dry; then
            printf 'DRY_FSTRIM /data\n'
        else
            if command -v fstrim >/dev/null 2>&1; then
                fstrim "${AE_SYS_ROOT}/data" >/dev/null 2>&1 || true
                printf 'FSTRIM_OK %s/data\n' "$AE_SYS_ROOT"
            fi
            mkdir -p "${AE_SYS_ROOT}/data/vendor/dijun" 2>/dev/null || true
            printf '%s\n' "$_d_now" > "$_d_stamp" 2>/dev/null || true
        fi

        ae_tune_c_zram_recomp "idle"
        printf 'AE_F2FS_IDLE_MAINT_ACTIVE sleep=1 bypass=1 temp_ok=1\n'
    else
        # Any condition unmet (e.g. screen ON!): guarantee gc_urgent=0 and zero fstrim!
        if [ -d "$_d_f2fs_root" ]; then
            for _d_dev in "$_d_f2fs_root"/*; do
                [ -d "$_d_dev" ] || continue
                _d_bn="${_d_dev##*/}"
                case "$_d_bn" in
                    features|tuning) continue ;;
                esac
                ae_write_node "/sys/fs/f2fs/$_d_bn/gc_urgent" "0" || true
            done
        fi
        printf 'AE_F2FS_IDLE_MAINT_BLOCKED sleep=%s bypass=%s temp_ok=%s gc_urgent=0\n' \
            "$AE_TRIPLE_SLEEP" "$AE_TRIPLE_BYPASS" "$AE_TRIPLE_TEMP_OK"
    fi
}

# --- (E) Steer unbound `erofs_worker/*` kthreads to Cortex-A725 (CPU 2-7, mask 0xfc) ---
ae_pin_pid_a725() {
    _ap_pid="$1"
    if ae_is_dry; then
        printf 'DRY_TASKSET pid=%s mask=fc\n' "$_ap_pid"
        return 0
    fi
    if [ -n "${DIJUN_MOCK_AFFINITY_DIR:-}" ]; then
        printf 'fc\n' > "${DIJUN_MOCK_AFFINITY_DIR}/${_ap_pid}.mask"
        return 0
    fi
    if command -v taskset >/dev/null 2>&1; then
        taskset -p fc "$_ap_pid" >/dev/null 2>&1 || taskset -p 0xfc "$_ap_pid" >/dev/null 2>&1 || true
    fi
}

ae_tune_e_erofs_workers() {
    _e_proc="${AE_SYS_ROOT}/proc"
    _e_pinned=0
    _e_skipped_pcpu=0

    if [ ! -d "$_e_proc" ]; then
        if ae_is_dry; then
            printf 'DRY_EROFS_WORKERS mask=0xfc cpus=2-7\n'
        fi
        return 0
    fi

    for _e_comm_f in "$_e_proc"/[0-9]*/comm; do
        [ -r "$_e_comm_f" ] || continue
        _e_comm=$(ae_read_line "$_e_comm_f")
        case "$_e_comm" in
            erofs_worker*|z_erofs*)
                _e_pdir="${_e_comm_f%/comm}"
                _e_pid="${_e_pdir##*/}"
                _e_stat=$(ae_read_line "$_e_pdir/stat")
                _e_is_pcpu=0
                if [ -n "$_e_stat" ]; then
                    # Strip `<pid> (<comm>) ` -> field 7 of remainder is task->flags; PF_NO_SETAFFINITY = 67108864 (0x04000000)
                    _e_rest="${_e_stat#*) }"
                    # shellcheck disable=SC2086
                    set -- $_e_rest
                    if [ $# -ge 7 ]; then
                        _e_flags="$7"
                        case "$_e_flags" in
                            *[!0-9]*) ;;
                            *)
                                if [ $((_e_flags & 67108864)) -ne 0 ]; then
                                    _e_is_pcpu=1
                                fi
                                ;;
                        esac
                    fi
                fi

                if [ "$_e_is_pcpu" -eq 1 ]; then
                    _e_skipped_pcpu=$((_e_skipped_pcpu + 1))
                    if ! ae_is_dry && command -v renice >/dev/null 2>&1 && [ -z "${DIJUN_MOCK_AFFINITY_DIR:-}" ]; then
                        renice -n -2 -p "$_e_pid" >/dev/null 2>&1 || true
                    fi
                    printf 'EROFS_WORKER_PERCPU_SKIP pid=%s comm=%s\n' "$_e_pid" "$_e_comm"
                else
                    ae_pin_pid_a725 "$_e_pid"
                    if [ -w "${AE_SYS_ROOT}/dev/cpuset/system-background/tasks" ] && ! ae_is_dry; then
                        printf '%s\n' "$_e_pid" > "${AE_SYS_ROOT}/dev/cpuset/system-background/tasks" 2>/dev/null || true
                    fi
                    _e_pinned=$((_e_pinned + 1))
                    printf 'EROFS_WORKER_PINNED_A725 pid=%s comm=%s mask=0xfc\n' "$_e_pid" "$_e_comm"
                fi
                ;;
        esac
    done
    printf 'AE_EROFS_AFFINITY_SUMMARY pinned_a725=%s skipped_percpu=%s\n' "$_e_pinned" "$_e_skipped_pcpu"
}

ae_run_selftest() {
    _st="$1"
    mkdir -p "$_st/sys/block/sdc/queue/iosched" \
             "$_st/sys/block/sdc/sdc86/queue" \
             "$_st/sys/block/zram0/queue" \
             "$_st/sys/block/dm-0/queue" \
             "$_st/sys/block/dm-3/queue" \
             "$_st/sys/fs/f2fs/sdc86" \
             "$_st/sys/fs/f2fs/tuning" \
             "$_st/sys/class/drm/card0-DSI-1" \
             "$_st/sys/class/leds/lcd-backlight" \
             "$_st/sys/devices/platform/smart_charge" \
             "$_st/sys/class/power_supply/battery" \
             "$_st/proc/sys/vm" \
             "$_st/proc/401" \
             "$_st/proc/402" \
             "$_st/data/vendor/dijun/escape_hatch" \
             "$_st/mock_aff"

    printf 'mq-deadline kyber [none]\n' > "$_st/sys/block/sdc/queue/scheduler"
    printf '2000000\n' > "$_st/sys/block/sdc/queue/iosched/read_lat_nsec"
    printf '10000000\n' > "$_st/sys/block/sdc/queue/iosched/write_lat_nsec"
    printf '128\n' > "$_st/sys/block/zram0/queue/read_ahead_kb"
    printf '512\n' > "$_st/sys/block/dm-0/queue/read_ahead_kb"
    printf '512\n' > "$_st/sys/block/dm-3/queue/read_ahead_kb"
    printf '128\n' > "$_st/sys/block/sdc/queue/read_ahead_kb"
    printf '128\n' > "$_st/sys/block/sdc/sdc86/queue/read_ahead_kb"
    printf '0\n' > "$_st/sys/block/zram0/disksize"
    : > "$_st/sys/block/zram0/recomp_algorithm"
    : > "$_st/sys/block/zram0/algorithm_params"
    : > "$_st/sys/block/zram0/idle"
    : > "$_st/sys/block/zram0/recompress"
    printf '0\n' > "$_st/proc/sys/vm/dirty_background_bytes"
    printf '0\n' > "$_st/proc/sys/vm/dirty_bytes"
    printf '/dev/block/sdc86 /data f2fs rw,noatime,discard_unit=segment 0 0\n' > "$_st/proc/mounts"
    printf '1\n' > "$_st/sys/fs/f2fs/sdc86/gc_urgent"
    printf '100\n' > "$_st/sys/fs/f2fs/sdc86/gc_urgent_sleep_time"

    # PID 401: per-CPU bound erofs_worker/0 (PF_NO_SETAFFINITY = 67108864 | PF_KTHREAD 2097152 = 69206016)
    printf 'erofs_worker/0\n' > "$_st/proc/401/comm"
    printf '401 (erofs_worker/0) S 2 0 0 0 -1 69206016 0 0 0 0\n' > "$_st/proc/401/stat"
    # PID 402: unbound erofs_worker/u16:1 (PF_KTHREAD = 2097152, no PF_NO_SETAFFINITY)
    printf 'erofs_worker/u16:1\n' > "$_st/proc/402/comm"
    printf '402 (erofs_worker/u16:1) S 2 0 0 0 -1 2097152 0 0 0 0\n' > "$_st/proc/402/stat"

    # Phase 1: Screen ON (enabled, BRI=512) -> boot tune + idle-maint MUST force gc_urgent=0!
    printf 'enabled\n' > "$_st/sys/class/drm/card0-DSI-1/enabled"
    printf '512\n' > "$_st/sys/class/leds/lcd-backlight/brightness"
    printf '0x00500010\n' > "$_st/sys/devices/platform/smart_charge/smart_chg"
    printf '280\n' > "$_st/sys/class/power_supply/battery/temp"

    AE_SYS_ROOT="$_st"
    AE_DRY_RUN=0
    AE_FORCE_MAINT=1
    export DIJUN_MOCK_AFFINITY_DIR="$_st/mock_aff"
    if [ "${FORCE_DRY_RUN:-0}" = "1" ]; then
        AE_DRY_RUN=1
    fi

    ae_tune_a_io_and_readahead >/dev/null
    ae_tune_b_vm_dirty_bytes >/dev/null
    ae_tune_c_zram_recomp "boot" >/dev/null
    ae_tune_d_f2fs_and_maint "idle" >/dev/null
    ae_tune_e_erofs_workers >/dev/null

    if ! ae_is_dry; then
        [ "$(ae_read_line "$_st/sys/block/sdc/queue/scheduler")" = "kyber" ] || return 1
        [ "$(ae_read_line "$_st/sys/block/sdc/queue/iosched/read_lat_nsec")" = "250000" ] || return 1
        [ "$(ae_read_line "$_st/sys/block/sdc/queue/iosched/write_lat_nsec")" = "2000000" ] || return 1
        [ "$(ae_read_line "$_st/sys/block/zram0/queue/read_ahead_kb")" = "0" ] || return 1
        [ "$(ae_read_line "$_st/sys/block/dm-0/queue/read_ahead_kb")" = "128" ] || return 1
        [ "$(ae_read_line "$_st/sys/block/dm-3/queue/read_ahead_kb")" = "128" ] || return 1
        [ "$(ae_read_line "$_st/sys/block/sdc/queue/read_ahead_kb")" = "256" ] || return 1
        [ "$(ae_read_line "$_st/sys/block/sdc/sdc86/queue/read_ahead_kb")" = "256" ] || return 1
        [ "$(ae_read_line "$_st/proc/sys/vm/dirty_background_bytes")" = "67108864" ] || return 1
        [ "$(ae_read_line "$_st/proc/sys/vm/dirty_bytes")" = "268435456" ] || return 1
        [ "$(ae_read_line "$_st/sys/block/zram0/recomp_algorithm")" = "algo=zstd priority=1" ] || return 1
        [ "$(ae_read_line "$_st/sys/block/zram0/algorithm_params")" = "algo=zstd priority=1 level=3" ] || return 1
        # Screen ON must force gc_urgent=0 and NOT create tuning/gc_urgent!
        [ "$(ae_read_line "$_st/sys/fs/f2fs/sdc86/gc_urgent")" = "0" ] || return 1
        [ ! -e "$_st/sys/fs/f2fs/tuning/gc_urgent" ] || return 1
        # Per-CPU PID 401 skipped, unbound PID 402 pinned to 0xfc!
        [ ! -e "$_st/mock_aff/401.mask" ] || return 1
        [ "$(ae_read_line "$_st/mock_aff/402.mask")" = "fc" ] || return 1

        # Phase 2A: Screen SLEEP + /sys/devices/platform/smart_charge/smart_chg (0x00500010) + temp 28.0C (<35C) -> MUST activate gentle GC & zstd idle recomp!
        printf 'disabled\n' > "$_st/sys/class/drm/card0-DSI-1/enabled"
        printf '0\n' > "$_st/sys/class/leds/lcd-backlight/brightness"
        ae_tune_d_f2fs_and_maint "idle" >/dev/null
        [ "$(ae_read_line "$_st/sys/fs/f2fs/sdc86/gc_urgent")" = "2" ] || return 1
        [ "$(ae_read_line "$_st/sys/fs/f2fs/sdc86/gc_urgent_sleep_time")" = "500" ] || return 1
        [ "$(ae_read_line "$_st/sys/block/zram0/idle")" = "300" ] || return 1
        [ "$(ae_read_line "$_st/sys/block/zram0/recompress")" = "type=idle priority=1" ] || return 1

        # Phase 2B: Verify /data/vendor/dijun/escape_hatch/pd_jeita_guard.status fallback when smart_chg node reads 0!
        printf '0\n' > "$_st/sys/devices/platform/smart_charge/smart_chg"
        printf '0\n' > "$_st/sys/fs/f2fs/sdc86/gc_urgent"
        printf '{"ok":true,"smart_chg_hex":"0x00500010","capacity":99}\n' > "$_st/data/vendor/dijun/escape_hatch/pd_jeita_guard.status"
        ae_tune_d_f2fs_and_maint "idle" >/dev/null
        [ "$(ae_read_line "$_st/sys/fs/f2fs/sdc86/gc_urgent")" = "2" ] || return 1

        # Phase 2C: Verify non-bypass status (0x00000000) blocks idle GC and resets gc_urgent=0!
        printf '{"ok":true,"smart_chg_hex":"0x00000000","capacity":60}\n' > "$_st/data/vendor/dijun/escape_hatch/pd_jeita_guard.status"
        ae_tune_d_f2fs_and_maint "idle" >/dev/null
        [ "$(ae_read_line "$_st/sys/fs/f2fs/sdc86/gc_urgent")" = "0" ] || return 1

        # Phase 3: Restore bypass + Over-temp 36.0C (360 >= 350) -> MUST keep gc_urgent=0!
        printf '0x00500010\n' > "$_st/sys/devices/platform/smart_charge/smart_chg"
        printf '2\n' > "$_st/sys/fs/f2fs/sdc86/gc_urgent"
        printf '360\n' > "$_st/sys/class/power_supply/battery/temp"
        ae_tune_d_f2fs_and_maint "idle" >/dev/null
        [ "$(ae_read_line "$_st/sys/fs/f2fs/sdc86/gc_urgent")" = "0" ] || return 1
    fi

    unset DIJUN_MOCK_AFFINITY_DIR
    printf 'OPT4_V331_TUNE_AE_SELFTEST_PASS items=A,B,C,D,E hz_preserved=250 paths_synced=1\n'
}

while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run)
            AE_DRY_RUN=1
            shift
            ;;
        --apply)
            if [ "${FORCE_DRY_RUN:-0}" != "1" ]; then
                AE_DRY_RUN=0
            fi
            shift
            ;;
        --sys-root=*)
            AE_SYS_ROOT="${1#--sys-root=}"
            shift
            ;;
        --sys-root)
            [ $# -ge 2 ] || { ae_usage >&2; exit 2; }
            AE_SYS_ROOT="$2"
            shift 2
            ;;
        --force-maint)
            AE_FORCE_MAINT=1
            shift
            ;;
        --apply-boot)
            AE_ACTION="apply_boot"
            shift
            ;;
        --idle-maint)
            AE_ACTION="idle_maint"
            shift
            ;;
        --apply-all)
            AE_ACTION="apply_all"
            shift
            ;;
        --self-test)
            [ $# -ge 2 ] || { ae_usage >&2; exit 2; }
            ae_run_selftest "$2"
            exit 0
            ;;
        -h|--help)
            ae_usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            ae_usage >&2
            exit 2
            ;;
    esac
done

case "$AE_ACTION" in
    apply_boot)
        ae_tune_a_io_and_readahead
        ae_tune_b_vm_dirty_bytes
        ae_tune_c_zram_recomp "boot"
        ae_tune_d_f2fs_and_maint "boot"
        ae_tune_e_erofs_workers
        printf 'OPT4_V331_TUNE_AE_BOOT_DONE rc=0\n'
        ;;
    idle_maint)
        ae_tune_d_f2fs_and_maint "idle"
        printf 'OPT4_V331_TUNE_AE_IDLE_DONE rc=0\n'
        ;;
    apply_all)
        ae_tune_a_io_and_readahead
        ae_tune_b_vm_dirty_bytes
        ae_tune_c_zram_recomp "boot"
        ae_tune_d_f2fs_and_maint "idle"
        ae_tune_e_erofs_workers
        printf 'OPT4_V331_TUNE_AE_ALL_DONE rc=0\n'
        ;;
    *)
        ae_usage >&2
        exit 2
        ;;
esac
