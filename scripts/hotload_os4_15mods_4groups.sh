#!/bin/sh
# SPDX-License-Identifier: MIT
# hotload_os4_15mods_4groups.sh - Post-Wave 4.8 Topic 12 v3.2
# Strict 4-Group Topological Awakening & Reversible Hotload Script for the
# 15+4 Stock OS4.0.5.0 XRING O1 Silicon Drivers (Zero Downgrade Overwrite).
#
# v3.2 Live-Silicon Root-Cause Fixes:
#   1. Fixed P1-HOTLOAD-15MODS-SH-MNAME-SHADOW: strictly isolated variable names
#      across mod_loaded (_ml_*), find_ko_path (_fk_*), check_prereqs (_cp_*),
#      do_insmod_one (_di_*), do_rmmod_one (_dr_*), and group loops (_lg_*).
#   2. Fixed P1-XR_NV-NOT-PRELOADED (+ P2 nvmem read-only symlink): preloads
#      stock /vendor_dlkm/lib/modules/xr_nv.ko at the head of Group 3 before xring_avs.ko.
#   3. Fixed l3_devfreq default performance governor drain: automatically switches
#      /sys/class/devfreq/l3_devfreq/governor to simple_ondemand immediately after
#      l3_devfreq loads.
#
# Groups (strictly ordered per modules.dep DAG):
#   Group 1 (Deep Idle & Watchdog):
#     xr_cpuidle.ko -> xring_sys_pm.ko -> dw_wdt.ko
#   Group 2 (Scheduler Hardware Telemetry):
#     xring_amu.ko -> dsu_pmu.ko -> os_cpu_qi.ko -> os_cpu_qs.ko
#   Group 3 (XR_NV Preload, AVS, L3, MPAM, Microsecond Touch Boost & GIC Routing):
#     xr_nv.ko -> xring_avs.ko -> atf_shmem.ko -> l3_devfreq.ko (+ simple_ondemand)
#     -> l3_lp_ctrl.ko -> xring_mpam.ko (dep os_cpu_qi) -> touch_boost.ko (dep xr_cpuidle)
#     -> gic_routing.ko
#     + Dynamic /proc/interrupts touch IRQ parsing & DijunControl mild (12ms) / esports (40ms) injection
#   Group 4 (High-Speed Net/Storage Pools & 32-bit Compat):
#     wlan_page_pool.ko -> dynamic_readahead.ko -> flowctrl_vote.ko -> tango32.ko
#
# Strictly POSIX /bin/sh & Toybox compliant.
# Supports automatic reverse-order rollback stop-loss on any group load failure.

set -eu

SYS_ROOT="${DIJUN_SYS_ROOT:-}"
MOD_ROOT="${DIJUN_MOD_ROOT:-/vendor_dlkm/lib/modules}"
VB_MOD_ROOT="${DIJUN_VB_MOD_ROOT:-/vendor/lib/modules}"
GROUP="all"
ACTION="load"
DRY_RUN=1
TB_PROFILE=""
TB_CONF_REL="/data/vendor/dijun/touch_boost_profile.conf"

if [ "${FORCE_DRY_RUN:-0}" = "1" ]; then
    DRY_RUN=1
fi

G1_MODS="xr_cpuidle xring_sys_pm dw_wdt"
G2_MODS="xring_amu dsu_pmu os_cpu_qi os_cpu_qs"
G3_MODS="xr_nv xring_avs atf_shmem l3_devfreq l3_lp_ctrl xring_mpam touch_boost gic_routing"
G4_MODS="wlan_page_pool dynamic_readahead flowctrl_vote tango32"

usage() {
    cat <<'EOF'
Usage:
  hotload_os4_15mods_4groups.sh [--group=1|2|3|4|all] [--dry-run|--apply]
      [--rollback] [--status] [--touch-boost-profile=mild|esports|off]
      [--mod-root=<dir>] [--vb-mod-root=<dir>] [--sys-root=<dir>]
  hotload_os4_15mods_4groups.sh --self-test <mock_dir>
EOF
}

is_effective_dry() {
    if [ "${FORCE_DRY_RUN:-0}" = "1" ] || [ "$DRY_RUN" -eq 1 ]; then
        return 0
    fi
    return 1
}

mod_loaded() {
    _ml_name="$1"
    _ml_proc="${SYS_ROOT}/proc/modules"
    [ -r "$_ml_proc" ] || return 1
    while IFS= read -r _ml_line; do
        _ml_first=${_ml_line%% *}
        if [ "$_ml_first" = "$_ml_name" ]; then
            return 0
        fi
    done < "$_ml_proc"
    return 1
}

find_ko_path() {
    _fk_name="$1"
    for _fk_base in "${SYS_ROOT}${MOD_ROOT}" "${SYS_ROOT}${VB_MOD_ROOT}" "$MOD_ROOT" "$VB_MOD_ROOT"; do
        if [ -f "$_fk_base/${_fk_name}.ko" ]; then
            printf '%s' "$_fk_base/${_fk_name}.ko"
            return 0
        fi
    done
    # Fallback well-known vendor_boot subpath for dw_wdt.ko
    if [ "$_fk_name" = "dw_wdt" ] && [ -f "${SYS_ROOT}${VB_MOD_ROOT}/extra/xring-modules/drivers/wdt/dw_wdt.ko" ]; then
        printf '%s' "${SYS_ROOT}${VB_MOD_ROOT}/extra/xring-modules/drivers/wdt/dw_wdt.ko"
        return 0
    fi
    return 1
}

mod_prereqs() {
    case "$1" in
        xr_cpuidle)      printf '%s' "sched_walt" ;;
        xring_sys_pm)    printf '%s' "xr_timestamp xr_pm_comm" ;;
        dw_wdt)          printf '%s' "xr_dfx xr_bootup_stage1" ;;
        os_cpu_qi)       printf '%s' "perf_actuator os_cpu_vip_sched" ;;
        os_cpu_qs)       printf '%s' "os_cpu_qi os_cpu_vip_sched os_cpu_plat_common" ;;
        xr_nv)           printf '' ;;
        xring_avs)       printf '%s' "dmd xr_nv" ;;
        l3_devfreq)      printf '%s' "xr_vote_mng atf_shmem" ;;
        xring_mpam)      printf '%s' "securelib os_cpu_qi" ;;
        touch_boost)     printf '%s' "xr_cpuidle sched_walt" ;;
        *)               printf '' ;;
    esac
}

check_prereqs() {
    _cp_name="$1"
    _cp_prereqs=$(mod_prereqs "$_cp_name")
    for _cp_dep in $_cp_prereqs; do
        if ! mod_loaded "$_cp_dep"; then
            # In Group 3 dry-run, xr_nv / atf_shmem precede xring_avs / l3_devfreq in the same batch
            if is_effective_dry; then
                printf 'DRY_PREREQ_CHECK mod=%s requires=%s (expected loaded)\n' "$_cp_name" "$_cp_dep"
            else
                printf 'PREREQ_MISSING mod=%s missing_dep=%s\n' "$_cp_name" "$_cp_dep" >&2
                return 1
            fi
        fi
    done
    return 0
}

ensure_xr_nv_readonly_symlink() {
    _nv_link="${SYS_ROOT}/dev/block/by-name/nvmem"
    _nv_src="${SYS_ROOT}/dev/block/platform/soc/e1a40000.dwc_ufs/by-name/nvmem"
    if [ -e "$_nv_link" ]; then
        return 0
    fi
    if is_effective_dry; then
        printf 'DRY_XR_NV_SYMLINK %s -> /dev/block/platform/soc/e1a40000.dwc_ufs/by-name/nvmem\n' "$_nv_link"
        return 0
    fi
    if [ -e "$_nv_src" ]; then
        mkdir -p "${SYS_ROOT}/dev/block/by-name" 2>/dev/null || true
        ln -sf "/dev/block/platform/soc/e1a40000.dwc_ufs/by-name/nvmem" "$_nv_link" 2>/dev/null || true
    fi
    return 0
}

configure_l3_devfreq_governor() {
    _l3_gov_node="${SYS_ROOT}/sys/class/devfreq/l3_devfreq/governor"
    _l3_avail_node="${SYS_ROOT}/sys/class/devfreq/l3_devfreq/available_governors"
    _l3_target="simple_ondemand"

    if is_effective_dry; then
        printf 'DRY_L3_DEVFREQ_GOV node=%s <= %s\n' "$_l3_gov_node" "$_l3_target"
        return 0
    fi
    if [ -r "$_l3_avail_node" ]; then
        IFS= read -r _l3_avail < "$_l3_avail_node" || _l3_avail=""
        if [ -n "$_l3_avail" ]; then
            case " $_l3_avail " in
                *" simple_ondemand "*) ;;
                *)
                    printf 'WARN_L3_DEVFREQ_GOV_UNAVAILABLE avail=%s\n' "$_l3_avail" >&2
                    return 0
                    ;;
            esac
        fi
    fi
    if [ -w "$_l3_gov_node" ] || [ -f "$_l3_gov_node" ]; then
        printf '%s\n' "$_l3_target" > "$_l3_gov_node"
        printf 'L3_DEVFREQ_GOV_APPLIED node=%s governor=%s\n' "$_l3_gov_node" "$_l3_target"
    else
        printf 'WARN_L3_DEVFREQ_NODE_MISSING %s\n' "$_l3_gov_node" >&2
    fi
    return 0
}

do_insmod_one() {
    _di_name="$1"
    if [ "$_di_name" = "xr_nv" ]; then
        ensure_xr_nv_readonly_symlink || true
    fi
    if mod_loaded "$_di_name"; then
        printf 'ALREADY_LOADED %s\n' "$_di_name"
        if [ "$_di_name" = "l3_devfreq" ]; then
            configure_l3_devfreq_governor || true
        fi
        return 0
    fi
    check_prereqs "$_di_name" || return 1
    _di_kopath=$(find_ko_path "$_di_name" || true)
    if is_effective_dry; then
        printf 'DRY_INSMOD mod=%s path=%s\n' "$_di_name" "${_di_kopath:-<stock-os4-${_di_name}.ko>}"
        if [ "$_di_name" = "l3_devfreq" ]; then
            configure_l3_devfreq_governor || true
        fi
        return 0
    fi
    if [ -z "$_di_kopath" ] || [ ! -f "$_di_kopath" ]; then
        printf 'ERR_KO_NOT_FOUND mod=%s\n' "$_di_name" >&2
        return 1
    fi
    if insmod "$_di_kopath"; then
        printf 'INSMOD_OK mod=%s path=%s\n' "$_di_name" "$_di_kopath"
        if [ "$_di_name" = "l3_devfreq" ]; then
            configure_l3_devfreq_governor || true
        fi
        return 0
    fi
    printf 'INSMOD_FAIL mod=%s path=%s\n' "$_di_name" "$_di_kopath" >&2
    return 1
}

do_rmmod_one() {
    _dr_name="$1"
    if is_effective_dry; then
        printf 'DRY_RMMOD mod=%s\n' "$_dr_name"
        return 0
    fi
    if ! mod_loaded "$_dr_name"; then
        printf 'SKIP_NOT_LOADED %s\n' "$_dr_name"
        return 0
    fi
    if rmmod "$_dr_name" 2>/dev/null; then
        printf 'RMMOD_OK mod=%s\n' "$_dr_name"
        return 0
    fi
    printf 'RMMOD_WARN mod=%s (in-use or non-unloadable)\n' "$_dr_name" >&2
    return 0
}

# Pure POSIX /proc/interrupts parser for touch controller virq
detect_touch_irq() {
    _dti_f="${SYS_ROOT}/proc/interrupts"
    [ -r "$_dti_f" ] || return 1
    while IFS= read -r _dti_line; do
        case "$_dti_line" in
            *xiaomi_touch*|*goodix*|*gt9916*|*fts_ts*|*tpsynaptics*|*synaptics*|*touch_irq*|*touchscreen*)
                _dti_raw=${_dti_line%%:*}
                _dti_irq=""
                for _dti_tok in $_dti_raw; do
                    _dti_irq="$_dti_tok"
                    break
                done
                case "$_dti_irq" in
                    ""|*[!0-9]*) ;;
                    *)
                        printf '%s' "$_dti_irq"
                        return 0
                        ;;
                esac
                ;;
        esac
    done < "$_dti_f"
    return 1
}

resolve_touch_boost_profile() {
    _rtb_prof="$TB_PROFILE"
    if [ -z "$_rtb_prof" ] && [ -r "${SYS_ROOT}${TB_CONF_REL}" ]; then
        while IFS= read -r _rtb_line; do
            case "$_rtb_line" in
                profile=*)
                    _rtb_prof=${_rtb_line#profile=}
                    ;;
            esac
        done < "${SYS_ROOT}${TB_CONF_REL}"
    fi
    if [ -z "$_rtb_prof" ]; then
        _rtb_prof="mild"
    fi
    printf '%s' "$_rtb_prof"
}

configure_touch_boost() {
    _ctb_prof=$(resolve_touch_boost_profile)
    case "$_ctb_prof" in
        mild)    _ctb_lim_ns="12000000" ;;
        esports) _ctb_lim_ns="40000000" ;;
        off)     _ctb_lim_ns="0" ;;
        *)
            printf 'WARN_UNKNOWN_TB_PROFILE %s -> mild\n' "$_ctb_prof" >&2
            _ctb_prof="mild"
            _ctb_lim_ns="12000000"
            ;;
    esac

    _ctb_cpumask="0x3f0"
    _ctb_irq=$(detect_touch_irq || true)
    if [ -z "$_ctb_irq" ]; then
        if is_effective_dry; then
            _ctb_irq="222"
        else
            printf 'WARN_TOUCH_IRQ_NOT_FOUND skip_touch_boost_inject\n' >&2
            return 0
        fi
    fi

    # Standard touch_boost.c config_store format: "<irq_type:1=virq> <virq> <lim_ns> <cpumask>"
    _ctb_cfg="1 ${_ctb_irq} ${_ctb_lim_ns} ${_ctb_cpumask}"
    _ctb_node="${SYS_ROOT}/sys/devices/platform/touch_boost/config"
    if is_effective_dry; then
        printf 'DRY_TOUCH_BOOST profile=%s irq=%s node=%s <= %s\n' "$_ctb_prof" "$_ctb_irq" "$_ctb_node" "$_ctb_cfg"
        return 0
    fi
    if [ -w "$_ctb_node" ] || [ -f "$_ctb_node" ]; then
        printf '%s\n' "$_ctb_cfg" > "$_ctb_node"
        printf 'TOUCH_BOOST_APPLIED profile=%s irq=%s lim_ns=%s cpumask=%s\n' "$_ctb_prof" "$_ctb_irq" "$_ctb_lim_ns" "$_ctb_cpumask"
    else
        printf 'WARN_TOUCH_BOOST_NODE_MISSING %s\n' "$_ctb_node" >&2
    fi
    return 0
}

load_group_with_stoploss() {
    _lg_gid="$1"
    shift
    _lg_rev=""
    printf 'GROUP_BEGIN id=%s action=load\n' "$_lg_gid"
    for _lg_m in "$@"; do
        if ! do_insmod_one "$_lg_m"; then
            printf 'GROUP_STOPLOSS_TRIGGERED id=%s failed_mod=%s\n' "$_lg_gid" "$_lg_m" >&2
            for _lg_prev in $_lg_rev; do
                do_rmmod_one "$_lg_prev" || true
            done
            return 1
        fi
        _lg_rev="$_lg_m $_lg_rev"
    done
    if [ "$_lg_gid" = "3" ]; then
        configure_touch_boost || true
    fi
    printf 'GROUP_OK id=%s\n' "$_lg_gid"
    return 0
}

rollback_group() {
    _rg_gid="$1"
    shift
    _rg_rev=""
    for _rg_m in "$@"; do
        _rg_rev="$_rg_m $_rg_rev"
    done
    printf 'GROUP_BEGIN id=%s action=rollback\n' "$_rg_gid"
    for _rg_m in $_rg_rev; do
        do_rmmod_one "$_rg_m" || true
    done
    printf 'GROUP_ROLLBACK_DONE id=%s\n' "$_rg_gid"
}

show_status() {
    for _ss_spec in "1:$G1_MODS" "2:$G2_MODS" "3:$G3_MODS" "4:$G4_MODS"; do
        _ss_gid=${_ss_spec%%:*}
        _ss_mods=${_ss_spec#*:}
        for _ss_m in $_ss_mods; do
            _ss_st="unloaded"
            if mod_loaded "$_ss_m"; then
                _ss_st="loaded"
            fi
            printf 'G%s %s=%s\n' "$_ss_gid" "$_ss_m" "$_ss_st"
        done
    done
    printf 'HOTLOAD_STATUS_DONE\n'
}

run_selftest() {
    _st_dir="$1"
    mkdir -p "$_st_dir/proc" \
             "$_st_dir/sys/devices/platform/touch_boost" \
             "$_st_dir/sys/class/devfreq/l3_devfreq" \
             "$_st_dir/vendor_dlkm/lib/modules" \
             "$_st_dir/data/vendor/dijun"
    # Intentionally omit xr_nv from /proc/modules to verify Group 3 preloads xr_nv before xring_avs!
    cat > "$_st_dir/proc/modules" <<'EOF'
sched_walt 163840 0 - Live 0x0000000000000000
xr_timestamp 16384 0 - Live 0x0000000000000000
xr_pm_comm 24576 0 - Live 0x0000000000000000
xr_dfx 32768 0 - Live 0x0000000000000000
xr_bootup_stage1 16384 0 - Live 0x0000000000000000
perf_actuator 20480 0 - Live 0x0000000000000000
os_cpu_vip_sched 40960 0 - Live 0x0000000000000000
os_cpu_plat_common 20480 0 - Live 0x0000000000000000
dmd 16384 0 - Live 0x0000000000000000
xr_vote_mng 24576 0 - Live 0x0000000000000000
securelib 20480 0 - Live 0x0000000000000000
EOF
    cat > "$_st_dir/proc/interrupts" <<'EOF'
           CPU0       CPU1
  38:       123          0     GICv3  70 Level     arch_timer
 222:      5792          0 xr-dwapb-gpio  12 Level     xiaomi_tpsynaptics_tcm
EOF
    : > "$_st_dir/sys/devices/platform/touch_boost/config"
    printf 'npu_freq_qos userspace powersave performance simple_ondemand\n' > "$_st_dir/sys/class/devfreq/l3_devfreq/available_governors"
    printf 'performance\n' > "$_st_dir/sys/class/devfreq/l3_devfreq/governor"
    : > "$_st_dir/vendor_dlkm/lib/modules/xr_nv.ko"
    printf 'profile=esports\n' > "$_st_dir/data/vendor/dijun/touch_boost_profile.conf"

    SYS_ROOT="$_st_dir"
    _st_irq=$(detect_touch_irq)
    [ "$_st_irq" = "222" ] || return 1

    # Dry-run all 4 groups and strictly assert EVERY SINGLE module name is preserved (zero mname shadowing!)
    DRY_RUN=1
    _st_dry_log="$_st_dir/dry_run_all.log"
    {
        load_group_with_stoploss 1 $G1_MODS
        load_group_with_stoploss 2 $G2_MODS
        load_group_with_stoploss 3 $G3_MODS
        load_group_with_stoploss 4 $G4_MODS
    } > "$_st_dry_log"

    _st_dry_txt=$(cat "$_st_dry_log")
    for _st_exp in $G1_MODS $G2_MODS $G3_MODS $G4_MODS; do
        case "$_st_dry_txt" in
            *"DRY_INSMOD mod=${_st_exp} "*) ;;
            *)
                printf 'SELFTEST_FAIL: missing exact DRY_INSMOD mod=%s (mname shadowing!)\n' "$_st_exp" >&2
                return 1
                ;;
        esac
    done
    # Verify xr_nv path resolved to /vendor_dlkm/lib/modules/xr_nv.ko and l3_devfreq governor dry-run fired
    case "$_st_dry_txt" in
        *"DRY_INSMOD mod=xr_nv path=${_st_dir}/vendor_dlkm/lib/modules/xr_nv.ko"*) ;;
        *)
            printf 'SELFTEST_FAIL: xr_nv.ko path not resolved\n' >&2
            return 1
            ;;
    esac
    case "$_st_dry_txt" in
        *"DRY_L3_DEVFREQ_GOV "*" <= simple_ondemand"*) ;;
        *)
            printf 'SELFTEST_FAIL: DRY_L3_DEVFREQ_GOV simple_ondemand missing\n' >&2
            return 1
            ;;
    esac

    # Non-dry touch_boost + l3_devfreq governor injection test (unless FORCE_DRY_RUN=1)
    if [ "${FORCE_DRY_RUN:-0}" != "1" ]; then
        DRY_RUN=0
        configure_l3_devfreq_governor >/dev/null
        IFS= read -r _st_l3_gov < "$_st_dir/sys/class/devfreq/l3_devfreq/governor"
        [ "$_st_l3_gov" = "simple_ondemand" ] || return 1

        TB_PROFILE="mild"
        configure_touch_boost >/dev/null
        IFS= read -r _st_tb_mild < "$_st_dir/sys/devices/platform/touch_boost/config"
        [ "$_st_tb_mild" = "1 222 12000000 0x3f0" ] || return 1

        TB_PROFILE=""
        configure_touch_boost >/dev/null
        IFS= read -r _st_tb_esp < "$_st_dir/sys/devices/platform/touch_boost/config"
        [ "$_st_tb_esp" = "1 222 40000000 0x3f0" ] || return 1
    fi

    printf 'HOTLOAD_15MODS_SELFTEST_PASS irq=%s mods_verified=19 l3_gov=simple_ondemand\n' "$_st_irq"
}

while [ $# -gt 0 ]; do
    case "$1" in
        --group=*)
            GROUP=${1#--group=}
            shift
            ;;
        --group)
            [ $# -ge 2 ] || { usage >&2; exit 2; }
            GROUP="$2"
            shift 2
            ;;
        --dry-run)
            DRY_RUN=1
            shift
            ;;
        --apply)
            if [ "${FORCE_DRY_RUN:-0}" != "1" ]; then
                DRY_RUN=0
            fi
            shift
            ;;
        --rollback)
            ACTION="rollback"
            shift
            ;;
        --status)
            ACTION="status"
            shift
            ;;
        --touch-boost-profile=*)
            TB_PROFILE=${1#--touch-boost-profile=}
            shift
            ;;
        --mod-root=*)
            MOD_ROOT=${1#--mod-root=}
            shift
            ;;
        --vb-mod-root=*)
            VB_MOD_ROOT=${1#--vb-mod-root=}
            shift
            ;;
        --sys-root=*)
            SYS_ROOT=${1#--sys-root=}
            shift
            ;;
        --self-test)
            [ $# -ge 2 ] || { usage >&2; exit 2; }
            run_selftest "$2"
            exit 0
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

if [ "$ACTION" = "status" ]; then
    show_status
    exit 0
fi

if [ "$ACTION" = "rollback" ]; then
    case "$GROUP" in
        1)   rollback_group 1 $G1_MODS ;;
        2)   rollback_group 2 $G2_MODS ;;
        3)   rollback_group 3 $G3_MODS ;;
        4)   rollback_group 4 $G4_MODS ;;
        all)
            rollback_group 4 $G4_MODS
            rollback_group 3 $G3_MODS
            rollback_group 2 $G2_MODS
            rollback_group 1 $G1_MODS
            ;;
        *) echo "Invalid group: $GROUP" >&2; exit 2 ;;
    esac
    printf 'HOTLOAD_15MODS_DONE action=rollback group=%s rc=0\n' "$GROUP"
    exit 0
fi

case "$GROUP" in
    1)   load_group_with_stoploss 1 $G1_MODS ;;
    2)   load_group_with_stoploss 2 $G2_MODS ;;
    3)   load_group_with_stoploss 3 $G3_MODS ;;
    4)   load_group_with_stoploss 4 $G4_MODS ;;
    all)
        load_group_with_stoploss 1 $G1_MODS
        load_group_with_stoploss 2 $G2_MODS
        load_group_with_stoploss 3 $G3_MODS
        load_group_with_stoploss 4 $G4_MODS
        ;;
    *) echo "Invalid group: $GROUP" >&2; exit 2 ;;
esac
printf 'HOTLOAD_15MODS_DONE action=load group=%s rc=0\n' "$GROUP"
