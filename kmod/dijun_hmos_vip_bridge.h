/* SPDX-License-Identifier: GPL-2.0 */
/*
 * dijun_hmos_vip_bridge.h - Shared UAPI and portable core contract for
 * HarmonyOS /dev/qos_sched_ctrl & /dev/sched_rtg_ctrl -> XRING O1 OS4
 * os_cpu_vip_sched::set_vip_prio & perf-actuator::on_hwc_fence_signal bridge.
 *
 * Verified against HarmonyOS 207.0.0.115 libqos.z.so binary disassembly and
 * SELinux system_common.cil allowx rules:
 *   - QOS_CTRL_BASIC_OPERATION  = _IOWR(0xcc, 1, struct dijun_qos_ctrl_data)  [0xc010cc01]
 *   - QOS_CTRL_POLICY_OPERATION = _IOWR(0xcc, 2, struct dijun_qos_policy_datas)[0xc0b0cc02]
 *   - RTG_CMD_SET_ENABLE        = _IOWR(0xab, 1, struct dijun_rtg_enable_data) [0xc010ab01]
 *   - RTG_CMD_SET_RTG           = _IOWR(0xab, 2, struct dijun_rtg_str_data)    [0xc010ab02]
 *
 * Zero private kernel struct assumptions. Dual-compilable for kernel & host 3-mode tests.
 */
#ifndef DIJUN_HMOS_VIP_BRIDGE_H
#define DIJUN_HMOS_VIP_BRIDGE_H

#ifdef __KERNEL__
#include <linux/ioctl.h>
#include <linux/types.h>
#include <linux/string.h>
#else
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>
#include <string.h>
#include <errno.h>
#include <sys/ioctl.h>
typedef uint32_t u32;
typedef uint64_t u64;
typedef int32_t s32;
#endif

#define DIJUN_QOS_CTRL_MAGIC        0xccU
#define DIJUN_RTG_CTRL_MAGIC        0xabU

#define DIJUN_QOS_LEVEL_MIN         0U
#define DIJUN_QOS_LEVEL_MAX         6U
#define DIJUN_QOS_POLICY_SLOTS      7U
#define DIJUN_VIP_TRACK_CAP         128U
#define DIJUN_RTG_GROUP_CAP         16U
#define DIJUN_RTG_STR_MAX           128U

/* Exact HarmonyOS libqos.z.so qos_ctrl operations (verified via disassembly) */
enum dijun_qos_op_type {
	DIJUN_QOS_OP_APPLY = 1,
	DIJUN_QOS_OP_LEAVE = 2,
	DIJUN_QOS_OP_GET   = 3,
	DIJUN_QOS_OP_MAX
};

/* Exact 16-byte layout used by QosApplyForOther / QosLeaveForOther / QosGetForOther */
struct dijun_qos_ctrl_data {
	int pid;
	unsigned int type;
	unsigned int level;
	int qos;
};

/* Exact 24-byte per-level policy item (7 * 24 + 8 = 176 = 0xb0 bytes) */
struct dijun_qos_policy_item {
	int nice;
	int latency_nice;
	int uclamp_min;
	int uclamp_max;
	unsigned int rt_sched_priority;
	unsigned int policy_flag;
};

/* Exact 176-byte (0xb0) layout used by QosPolicySet (ioctl 0xc0b0cc02) */
struct dijun_qos_policy_datas {
	int policy_type;
	unsigned int policy_flag;
	struct dijun_qos_policy_item policys[DIJUN_QOS_POLICY_SLOTS];
};

/* Exact 16-byte layout used by EnableRtg (ioctl 0xc010ab01) */
struct dijun_rtg_enable_data {
	int enable;
	int len;
	u64 data_ptr;
};

/* Exact 16-byte layout for RTG string commands (ioctl 0xc010ab02..0xab0c) */
struct dijun_rtg_str_data {
	int type;
	int len;
	u64 data_ptr;
};

/* Frame / HWC fence notification payload */
struct dijun_rtg_frame_data {
	int group_id;
	int state;
	int margin;
	int fence_type;
	u64 timestamp_ns;
};

#define DIJUN_QOS_CTRL_BASIC_OP   _IOWR(DIJUN_QOS_CTRL_MAGIC, 1, struct dijun_qos_ctrl_data)
#define DIJUN_QOS_CTRL_POLICY_OP  _IOWR(DIJUN_QOS_CTRL_MAGIC, 2, struct dijun_qos_policy_datas)

#define DIJUN_RTG_CMD_SET_ENABLE        _IOWR(DIJUN_RTG_CTRL_MAGIC, 1, struct dijun_rtg_enable_data)
#define DIJUN_RTG_CMD_SET_RTG           _IOWR(DIJUN_RTG_CTRL_MAGIC, 2, struct dijun_rtg_str_data)
#define DIJUN_RTG_CMD_SET_RTG_ATTR      _IOWR(DIJUN_RTG_CTRL_MAGIC, 3, struct dijun_rtg_str_data)
#define DIJUN_RTG_CMD_BEGIN_FRAME_FREQ  _IOWR(DIJUN_RTG_CTRL_MAGIC, 4, struct dijun_rtg_frame_data)
#define DIJUN_RTG_CMD_END_FRAME_FREQ    _IOWR(DIJUN_RTG_CTRL_MAGIC, 5, struct dijun_rtg_frame_data)
#define DIJUN_RTG_CMD_END_SCENE         _IOWR(DIJUN_RTG_CTRL_MAGIC, 6, struct dijun_rtg_frame_data)
#define DIJUN_RTG_CMD_SET_MIN_UTIL      _IOWR(DIJUN_RTG_CTRL_MAGIC, 7, struct dijun_rtg_frame_data)
#define DIJUN_RTG_CMD_SET_MARGIN        _IOWR(DIJUN_RTG_CTRL_MAGIC, 8, struct dijun_rtg_frame_data)
#define DIJUN_RTG_CMD_GET_ENABLE        _IOWR(DIJUN_RTG_CTRL_MAGIC, 12, struct dijun_rtg_enable_data)
#define DIJUN_RTG_CMD_HWC_FENCE_SIGNAL  _IOWR(DIJUN_RTG_CTRL_MAGIC, 15, struct dijun_rtg_frame_data)

/* Compile-time ABI size assertions matching libqos.z.so binary encodings */
typedef char dijun_assert_qos_ctrl_16b[(sizeof(struct dijun_qos_ctrl_data) == 16) ? 1 : -1];
typedef char dijun_assert_qos_pol_176b[(sizeof(struct dijun_qos_policy_datas) == 0xb0) ? 1 : -1];
typedef char dijun_assert_rtg_en_16b[(sizeof(struct dijun_rtg_enable_data) == 16) ? 1 : -1];
typedef char dijun_assert_rtg_str_16b[(sizeof(struct dijun_rtg_str_data) == 16) ? 1 : -1];

struct dijun_vip_slot {
	int tid;
	unsigned int qos_level;
	int vip_prio;
	int rtg_group;
	bool active;
};

struct dijun_vip_bridge_ops {
	int (*apply_vip)(int tid, int vip_prio, bool set_orig, void *ctx);
	int (*signal_hwc_fence)(u64 ts_ns, int fence_type, void *ctx);
	u64 (*now_ns)(void *ctx);
	void *ctx;
};

struct dijun_vip_bridge_state {
	struct dijun_vip_slot slots[DIJUN_VIP_TRACK_CAP];
	struct dijun_qos_policy_item policy_table[DIJUN_QOS_POLICY_SLOTS];
	bool policy_configured;
	bool rtg_enabled;
	unsigned int active_count;
	u64 qos_apply_ok;
	u64 qos_leave_ok;
	u64 qos_get_ok;
	u64 qos_policy_ok;
	u64 qos_invalid;
	u64 vip_direct_calls;
	u64 vip_fallback_calls;
	u64 rtg_cmd_ok;
	u64 rtg_hwc_fence_calls;
	u64 rtg_hwc_fallback_calls;
};

/*
 * Map HarmonyOS QoS level (0..6) to XRING OS4 VIP priority (0..5).
 * Levels 0..3 (BACKGROUND..USER_INITIATED) use normal WALT CFS (vip=0).
 * Levels 4..6 (DEADLINE_REQUEST, USER_INTERACTIVE, KEY_AUDIO/RENDER) map to VIP 2/4/5.
 */
static inline int dijun_qos_level_to_vip_prio(unsigned int qos_level)
{
	switch (qos_level) {
	case 4U:
		return 2;
	case 5U:
		return 4;
	case 6U:
		return 5;
	default:
		return 0;
	}
}

static inline void dijun_vip_bridge_state_init(struct dijun_vip_bridge_state *st)
{
	if (!st)
		return;
	memset(st, 0, sizeof(*st));
	st->rtg_enabled = true;
}

static inline struct dijun_vip_slot *dijun_vip_find_slot(
	struct dijun_vip_bridge_state *st, int tid, bool alloc_if_missing)
{
	unsigned int i;
	struct dijun_vip_slot *free_slot = NULL;

	for (i = 0; i < DIJUN_VIP_TRACK_CAP; i++) {
		if (st->slots[i].active && st->slots[i].tid == tid)
			return &st->slots[i];
		if (!st->slots[i].active && !free_slot)
			free_slot = &st->slots[i];
	}
	if (!alloc_if_missing)
		return NULL;
	if (!free_slot) {
		/* Bounded eviction of oldest slot (index 0) to guarantee O(1) memory bound */
		free_slot = &st->slots[0];
		if (st->active_count > 0U)
			st->active_count--;
	}
	memset(free_slot, 0, sizeof(*free_slot));
	free_slot->tid = tid;
	free_slot->active = true;
	st->active_count++;
	return free_slot;
}

static inline int dijun_vip_bridge_handle_qos_basic(
	struct dijun_vip_bridge_state *st,
	struct dijun_qos_ctrl_data *data,
	int caller_tid,
	const struct dijun_vip_bridge_ops *ops)
{
	int target_tid;
	struct dijun_vip_slot *slot;
	int vip_prio;
	int rc;

	if (!st || !data)
		return -EINVAL;

	target_tid = (data->pid > 0) ? data->pid : caller_tid;
	if (target_tid <= 0) {
		st->qos_invalid++;
		return -EINVAL;
	}

	switch (data->type) {
	case DIJUN_QOS_OP_APPLY:
		if (data->level > DIJUN_QOS_LEVEL_MAX) {
			st->qos_invalid++;
			return -EINVAL;
		}
		vip_prio = dijun_qos_level_to_vip_prio(data->level);
		slot = dijun_vip_find_slot(st, target_tid, true);
		slot->qos_level = data->level;
		slot->vip_prio = vip_prio;
		data->qos = (int)data->level;
		if (ops && ops->apply_vip) {
			rc = ops->apply_vip(target_tid, vip_prio, true, ops->ctx);
			if (rc == 0) {
				st->vip_direct_calls++;
			} else if (rc == -ENOSYS || rc == -ENOENT) {
				/* Symbol unavailable: graceful degradation without panic */
				st->vip_fallback_calls++;
			} else {
				return rc;
			}
		} else {
			st->vip_fallback_calls++;
		}
		st->qos_apply_ok++;
		return 0;

	case DIJUN_QOS_OP_LEAVE:
		slot = dijun_vip_find_slot(st, target_tid, false);
		if (slot) {
			slot->active = false;
			slot->qos_level = 0U;
			slot->vip_prio = 0;
			if (st->active_count > 0U)
				st->active_count--;
		}
		data->qos = -1;
		if (ops && ops->apply_vip) {
			rc = ops->apply_vip(target_tid, 0, true, ops->ctx);
			if (rc == 0)
				st->vip_direct_calls++;
			else if (rc == -ENOSYS || rc == -ENOENT)
				st->vip_fallback_calls++;
			else
				return rc;
		} else {
			st->vip_fallback_calls++;
		}
		st->qos_leave_ok++;
		return 0;

	case DIJUN_QOS_OP_GET:
		slot = dijun_vip_find_slot(st, target_tid, false);
		data->qos = slot ? (int)slot->qos_level : -1;
		st->qos_get_ok++;
		return 0;

	default:
		st->qos_invalid++;
		return -EINVAL;
	}
}

static inline int dijun_vip_bridge_handle_qos_policy(
	struct dijun_vip_bridge_state *st,
	const struct dijun_qos_policy_datas *pol)
{
	unsigned int i;

	if (!st || !pol)
		return -EINVAL;
	if (pol->policy_type < 0 || pol->policy_type > 16) {
		st->qos_invalid++;
		return -EINVAL;
	}
	for (i = 0; i < DIJUN_QOS_POLICY_SLOTS; i++) {
		if (pol->policys[i].nice < -20 || pol->policys[i].nice > 19) {
			st->qos_invalid++;
			return -EINVAL;
		}
		if (pol->policys[i].uclamp_min < 0 || pol->policys[i].uclamp_min > 1024 ||
		    pol->policys[i].uclamp_max < 0 || pol->policys[i].uclamp_max > 1024 ||
		    pol->policys[i].uclamp_min > pol->policys[i].uclamp_max) {
			st->qos_invalid++;
			return -EINVAL;
		}
	}
	memcpy(st->policy_table, pol->policys, sizeof(st->policy_table));
	st->policy_configured = true;
	st->qos_policy_ok++;
	return 0;
}

static inline int dijun_vip_bridge_parse_tid_kv(const char *str, int *out_tid, int *out_grp)
{
	const char *p = str;
	int tid = 0;
	int grp = 0;
	bool found_tid = false;

	if (!str)
		return -EINVAL;

	while (*p) {
		if (strncmp(p, "tid:", 4) == 0 || strncmp(p, "pid:", 4) == 0 ||
		    strncmp(p, "tid=", 4) == 0 || strncmp(p, "pid=", 4) == 0) {
			const char *q = p + 4;
			int v = 0;
			bool any = false;
			while (*q >= '0' && *q <= '9') {
				if (v > 200000000)
					return -ERANGE;
				v = v * 10 + (*q - '0');
				any = true;
				q++;
			}
			if (any && v > 0) {
				tid = v;
				found_tid = true;
			}
			p = q;
			continue;
		}
		if (strncmp(p, "grp:", 4) == 0 || strncmp(p, "rtg:", 4) == 0 ||
		    strncmp(p, "grp=", 4) == 0 || strncmp(p, "rtg=", 4) == 0) {
			const char *q = p + 4;
			int v = 0;
			while (*q >= '0' && *q <= '9') {
				if (v > 10000)
					break;
				v = v * 10 + (*q - '0');
				q++;
			}
			grp = v;
			p = q;
			continue;
		}
		p++;
	}
	if (out_tid)
		*out_tid = found_tid ? tid : 0;
	if (out_grp)
		*out_grp = grp;
	return found_tid ? 0 : -ENOENT;
}

static inline int dijun_vip_bridge_handle_rtg_enable(
	struct dijun_vip_bridge_state *st,
	struct dijun_rtg_enable_data *en,
	bool is_get)
{
	if (!st || !en)
		return -EINVAL;
	if (is_get) {
		en->enable = st->rtg_enabled ? 1 : 0;
		st->rtg_cmd_ok++;
		return 0;
	}
	if (en->len < 0 || en->len > 4096) {
		st->qos_invalid++;
		return -EINVAL;
	}
	st->rtg_enabled = (en->enable != 0);
	st->rtg_cmd_ok++;
	return 0;
}

static inline int dijun_vip_bridge_handle_rtg_bind_str(
	struct dijun_vip_bridge_state *st,
	const char *kv_str,
	int caller_tid,
	const struct dijun_vip_bridge_ops *ops)
{
	int tid = 0;
	int grp = 0;
	struct dijun_vip_slot *slot;
	int vip_prio;
	int rc;

	if (!st || !kv_str)
		return -EINVAL;

	if (dijun_vip_bridge_parse_tid_kv(kv_str, &tid, &grp) != 0)
		tid = caller_tid;
	if (tid <= 0) {
		st->qos_invalid++;
		return -EINVAL;
	}

	/* RTG foreground frame threads receive VIP priority 4 when rtg_enabled */
	vip_prio = (st->rtg_enabled && grp >= 0) ? 4 : 0;
	slot = dijun_vip_find_slot(st, tid, true);
	slot->rtg_group = grp;
	if (vip_prio > slot->vip_prio)
		slot->vip_prio = vip_prio;

	if (ops && ops->apply_vip) {
		rc = ops->apply_vip(tid, slot->vip_prio, true, ops->ctx);
		if (rc == 0)
			st->vip_direct_calls++;
		else if (rc == -ENOSYS || rc == -ENOENT)
			st->vip_fallback_calls++;
		else
			return rc;
	} else {
		st->vip_fallback_calls++;
	}
	st->rtg_cmd_ok++;
	return 0;
}

static inline int dijun_vip_bridge_handle_rtg_frame(
	struct dijun_vip_bridge_state *st,
	const struct dijun_rtg_frame_data *fd,
	bool trigger_hwc_fence,
	const struct dijun_vip_bridge_ops *ops)
{
	u64 ts;
	int fence_type;
	int rc;

	if (!st || !fd)
		return -EINVAL;

	if (trigger_hwc_fence && st->rtg_enabled) {
		ts = fd->timestamp_ns;
		if (ts == 0ULL && ops && ops->now_ns)
			ts = ops->now_ns(ops->ctx);
		fence_type = (fd->fence_type >= 0 && fd->fence_type <= 16) ? fd->fence_type : 0;
		if (ops && ops->signal_hwc_fence) {
			rc = ops->signal_hwc_fence(ts, fence_type, ops->ctx);
			if (rc == 0)
				st->rtg_hwc_fence_calls++;
			else if (rc == -ENOSYS || rc == -ENOENT)
				st->rtg_hwc_fallback_calls++;
			else
				return rc;
		} else {
			st->rtg_hwc_fallback_calls++;
		}
	}
	st->rtg_cmd_ok++;
	return 0;
}

#endif /* DIJUN_HMOS_VIP_BRIDGE_H */
