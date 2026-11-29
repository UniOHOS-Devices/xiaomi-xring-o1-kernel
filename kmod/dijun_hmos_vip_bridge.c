// SPDX-License-Identifier: GPL-2.0
/*
 * dijun_hmos_vip_bridge.c - Post-Wave 4.8 Topic 12 v3.2 Companion Kernel Module
 *
 * Bridges HarmonyOS native /dev/qos_sched_ctrl and /dev/sched_rtg_ctrl ioctls
 * directly to stock OS4.0.5.0 exported symbols:
 *   - os_cpu_vip_sched::set_vip_prio(struct task_struct *p, int prio, bool set_orig)
 *   - perf-actuator::on_hwc_fence_signal(u64 timestamp, int fence_type)
 *
 * Design guarantees:
 *   1. Zero private kernel struct assumptions (strictly public Linux 6.18.32 APIs).
 *   2. Strong external bindings to permanent OS4.0.5.0 vendor symbols: direct
 *      R_AARCH64_CALL26 calls (zero ARM64 GOT relocations 311/312); runtime
 *      enable_vip_bridge=0 toggle preserves graceful no-panic degradation.
 *   3. Standard Linux 6.18 Kbuild scripts/module.lds layout (.gnu.linkonce.this_module Size == 0x680).
 *   4. 100% reversible rmmod cleanly deregisters miscdevices and /proc status node.
 */
#include <linux/kernel.h>
#include <linux/module.h>
#include <linux/moduleparam.h>
#include <linux/miscdevice.h>
#include <linux/fs.h>
#include <linux/uaccess.h>
#include <linux/pid.h>
#include <linux/sched.h>
#include <linux/sched/task.h>
#include <linux/mutex.h>
#include <linux/ktime.h>
#include <linux/proc_fs.h>
#include <linux/seq_file.h>

#include "dijun_hmos_vip_bridge.h"

/*
 * Stock OS4.0.5.0 permanent vendor-module symbols (verified on-device via
 * /proc/modules [permanent] & vendor-modules.symvers):
 *   - set_vip_prio        CRC 0x246f7f7e (os_cpu_vip_sched.ko)
 *   - on_hwc_fence_signal CRC 0xb86b0866 (perf-actuator.ko)
 * Declared as strong extern (no __weak) so Clang emits direct R_AARCH64_CALL26
 * instead of GOT relocations (311/312) rejected with -ENOEXEC by arm64 module.c.
 */
extern int set_vip_prio(struct task_struct *p, int prio, bool set_orig);
extern void on_hwc_fence_signal(u64 timestamp, int fence_type);

static bool enable_vip_bridge = true;
module_param(enable_vip_bridge, bool, 0644);
MODULE_PARM_DESC(enable_vip_bridge, "Enable QoS/RTG -> os_cpu_vip_sched/perf-actuator bridge");

static DEFINE_MUTEX(g_vip_lock);
static struct dijun_vip_bridge_state g_vip_state;
static struct proc_dir_entry *g_vip_proc;

static int k_apply_vip_prio(int tid, int vip_prio, bool set_orig, void *ctx)
{
	struct pid *pid_obj;
	struct task_struct *task;
	int ret;

	(void)ctx;
	if (!enable_vip_bridge)
		return -ENOSYS;

	rcu_read_lock();
	pid_obj = find_vpid(tid);
	task = pid_obj ? get_pid_task(pid_obj, PIDTYPE_PID) : NULL;
	rcu_read_unlock();

	if (!task)
		return -ESRCH;

	ret = set_vip_prio(task, vip_prio, set_orig);
	put_task_struct(task);
	return ret;
}

static int k_signal_hwc_fence(u64 ts_ns, int fence_type, void *ctx)
{
	(void)ctx;
	if (!enable_vip_bridge)
		return -ENOSYS;

	on_hwc_fence_signal(ts_ns, fence_type);
	return 0;
}

static u64 k_now_ns(void *ctx)
{
	(void)ctx;
	return ktime_get_mono_fast_ns();
}

static const struct dijun_vip_bridge_ops g_kops = {
	.apply_vip = k_apply_vip_prio,
	.signal_hwc_fence = k_signal_hwc_fence,
	.now_ns = k_now_ns,
	.ctx = NULL,
};

static long dijun_qos_ioctl(struct file *file, unsigned int cmd, unsigned long arg)
{
	void __user *uarg = (void __user *)(uintptr_t)arg;
	int caller_tid = task_pid_vnr(current);
	int rc;

	(void)file;
	if (!uarg)
		return -EINVAL;

	switch (cmd) {
	case DIJUN_QOS_CTRL_BASIC_OP: {
		struct dijun_qos_ctrl_data qd;

		if (copy_from_user(&qd, uarg, sizeof(qd)))
			return -EFAULT;

		mutex_lock(&g_vip_lock);
		rc = dijun_vip_bridge_handle_qos_basic(&g_vip_state, &qd, caller_tid, &g_kops);
		mutex_unlock(&g_vip_lock);

		if (rc == 0 && copy_to_user(uarg, &qd, sizeof(qd)))
			return -EFAULT;
		return rc;
	}
	case DIJUN_QOS_CTRL_POLICY_OP: {
		struct dijun_qos_policy_datas pol;

		if (copy_from_user(&pol, uarg, sizeof(pol)))
			return -EFAULT;

		mutex_lock(&g_vip_lock);
		rc = dijun_vip_bridge_handle_qos_policy(&g_vip_state, &pol);
		mutex_unlock(&g_vip_lock);
		return rc;
	}
	default:
		mutex_lock(&g_vip_lock);
		g_vip_state.qos_invalid++;
		mutex_unlock(&g_vip_lock);
		return -ENOTTY;
	}
}

static long dijun_rtg_ioctl(struct file *file, unsigned int cmd, unsigned long arg)
{
	void __user *uarg = (void __user *)(uintptr_t)arg;
	int caller_tid = task_pid_vnr(current);
	int rc;

	(void)file;
	if (!uarg)
		return -EINVAL;

	switch (cmd) {
	case DIJUN_RTG_CMD_SET_ENABLE:
	case DIJUN_RTG_CMD_GET_ENABLE: {
		struct dijun_rtg_enable_data en;
		bool is_get = (cmd == DIJUN_RTG_CMD_GET_ENABLE);

		if (copy_from_user(&en, uarg, sizeof(en)))
			return -EFAULT;

		mutex_lock(&g_vip_lock);
		rc = dijun_vip_bridge_handle_rtg_enable(&g_vip_state, &en, is_get);
		mutex_unlock(&g_vip_lock);

		if (rc == 0 && is_get && copy_to_user(uarg, &en, sizeof(en)))
			return -EFAULT;
		return rc;
	}
	case DIJUN_RTG_CMD_SET_RTG:
	case DIJUN_RTG_CMD_SET_RTG_ATTR: {
		struct dijun_rtg_str_data sd;
		char kbuf[DIJUN_RTG_STR_MAX];
		size_t copy_len;

		if (copy_from_user(&sd, uarg, sizeof(sd)))
			return -EFAULT;
		if (sd.len < 0 || sd.len >= (int)sizeof(kbuf))
			return -EINVAL;
		memset(kbuf, 0, sizeof(kbuf));
		if (sd.len > 0 && sd.data_ptr != 0ULL) {
			copy_len = (size_t)sd.len;
			if (copy_from_user(kbuf, (const void __user *)(uintptr_t)sd.data_ptr, copy_len))
				return -EFAULT;
			kbuf[copy_len] = '\0';
		}

		mutex_lock(&g_vip_lock);
		rc = dijun_vip_bridge_handle_rtg_bind_str(&g_vip_state, kbuf, caller_tid, &g_kops);
		mutex_unlock(&g_vip_lock);
		return rc;
	}
	case DIJUN_RTG_CMD_BEGIN_FRAME_FREQ:
	case DIJUN_RTG_CMD_END_FRAME_FREQ:
	case DIJUN_RTG_CMD_END_SCENE:
	case DIJUN_RTG_CMD_SET_MIN_UTIL:
	case DIJUN_RTG_CMD_SET_MARGIN:
	case DIJUN_RTG_CMD_HWC_FENCE_SIGNAL: {
		struct dijun_rtg_frame_data fd;
		bool trig = (cmd == DIJUN_RTG_CMD_END_FRAME_FREQ ||
			     cmd == DIJUN_RTG_CMD_HWC_FENCE_SIGNAL);

		if (copy_from_user(&fd, uarg, sizeof(fd)))
			return -EFAULT;

		mutex_lock(&g_vip_lock);
		rc = dijun_vip_bridge_handle_rtg_frame(&g_vip_state, &fd, trig, &g_kops);
		mutex_unlock(&g_vip_lock);
		return rc;
	}
	default:
		mutex_lock(&g_vip_lock);
		g_vip_state.qos_invalid++;
		mutex_unlock(&g_vip_lock);
		return -ENOTTY;
	}
}

static int dijun_ctrl_open(struct inode *inode, struct file *file)
{
	(void)inode;
	(void)file;
	return 0;
}

static const struct file_operations g_qos_fops = {
	.owner = THIS_MODULE,
	.open = dijun_ctrl_open,
	.unlocked_ioctl = dijun_qos_ioctl,
	.compat_ioctl = dijun_qos_ioctl,
};

static const struct file_operations g_rtg_fops = {
	.owner = THIS_MODULE,
	.open = dijun_ctrl_open,
	.unlocked_ioctl = dijun_rtg_ioctl,
	.compat_ioctl = dijun_rtg_ioctl,
};

static struct miscdevice g_qos_misc = {
	.minor = MISC_DYNAMIC_MINOR,
	.name = "qos_sched_ctrl",
	.fops = &g_qos_fops,
	.mode = 0666,
};

static struct miscdevice g_rtg_misc = {
	.minor = MISC_DYNAMIC_MINOR,
	.name = "sched_rtg_ctrl",
	.fops = &g_rtg_fops,
	.mode = 0666,
};

static int dijun_vip_proc_show(struct seq_file *m, void *v)
{
	(void)v;
	mutex_lock(&g_vip_lock);
	seq_printf(m,
		   "enabled=%d\n"
		   "sym_set_vip_prio=%d\n"
		   "sym_on_hwc_fence_signal=%d\n"
		   "rtg_enabled=%d\n"
		   "active_slots=%u\n"
		   "qos_apply_ok=%llu\n"
		   "qos_leave_ok=%llu\n"
		   "qos_get_ok=%llu\n"
		   "qos_policy_ok=%llu\n"
		   "qos_invalid=%llu\n"
		   "vip_direct_calls=%llu\n"
		   "vip_fallback_calls=%llu\n"
		   "rtg_cmd_ok=%llu\n"
		   "rtg_hwc_fence_calls=%llu\n"
		   "rtg_hwc_fallback_calls=%llu\n",
		   enable_vip_bridge ? 1 : 0,
		   1,
		   1,
		   g_vip_state.rtg_enabled ? 1 : 0,
		   g_vip_state.active_count,
		   g_vip_state.qos_apply_ok,
		   g_vip_state.qos_leave_ok,
		   g_vip_state.qos_get_ok,
		   g_vip_state.qos_policy_ok,
		   g_vip_state.qos_invalid,
		   g_vip_state.vip_direct_calls,
		   g_vip_state.vip_fallback_calls,
		   g_vip_state.rtg_cmd_ok,
		   g_vip_state.rtg_hwc_fence_calls,
		   g_vip_state.rtg_hwc_fallback_calls);
	mutex_unlock(&g_vip_lock);
	return 0;
}

static int dijun_vip_proc_open(struct inode *inode, struct file *file)
{
	return single_open(file, dijun_vip_proc_show, pde_data(inode));
}

static const struct proc_ops g_vip_proc_ops = {
	.proc_open = dijun_vip_proc_open,
	.proc_read = seq_read,
	.proc_lseek = seq_lseek,
	.proc_release = single_release,
};

static int __init dijun_hmos_vip_bridge_init(void)
{
	int rc;

	dijun_vip_bridge_state_init(&g_vip_state);

	rc = misc_register(&g_qos_misc);
	if (rc != 0) {
		pr_err("dijun_hmos_vip_bridge: misc_register(qos_sched_ctrl) failed (%d)\n", rc);
		return rc;
	}

	rc = misc_register(&g_rtg_misc);
	if (rc != 0) {
		pr_err("dijun_hmos_vip_bridge: misc_register(sched_rtg_ctrl) failed (%d)\n", rc);
		misc_deregister(&g_qos_misc);
		return rc;
	}

	g_vip_proc = proc_create("dijun_hmos_vip_bridge", 0444, NULL, &g_vip_proc_ops);
	pr_info("dijun_hmos_vip_bridge: loaded (/dev/qos_sched_ctrl,/dev/sched_rtg_ctrl vip=%d hwc=%d)\n",
		1, 1);
	return 0;
}

static void __exit dijun_hmos_vip_bridge_exit(void)
{
	if (g_vip_proc) {
		proc_remove(g_vip_proc);
		g_vip_proc = NULL;
	}
	misc_deregister(&g_rtg_misc);
	misc_deregister(&g_qos_misc);
	pr_info("dijun_hmos_vip_bridge: unloaded (vip_direct=%llu fallback=%llu hwc=%llu)\n",
		g_vip_state.vip_direct_calls, g_vip_state.vip_fallback_calls,
		g_vip_state.rtg_hwc_fence_calls);
}

module_init(dijun_hmos_vip_bridge_init);
module_exit(dijun_hmos_vip_bridge_exit);

MODULE_LICENSE("GPL");
MODULE_AUTHOR("uniohos-bsp");
MODULE_DESCRIPTION("Post-Wave 4.8 HarmonyOS QoS/RTG to XRING OS4 VIP and HWC fence bridge");
MODULE_VERSION("1.0-opt4");
