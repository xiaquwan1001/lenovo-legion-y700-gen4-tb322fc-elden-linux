// SPDX-License-Identifier: GPL-2.0-only
/*
 * Host fixture for S1 DWC3 gadget / UDC lifecycle and QCOM glue.
 * The source functions in the generated *.inc files are extracted verbatim
 * from the pinned git revision.  The register file, HLT/CSFRST timing, PM,
 * IRQ, workqueue, locks, callbacks and QCOM scratchpad are synthetic stubs.
 * No concurrency, kernel memory model, PHY, VBUS, GPIO or wire is modelled.
 */
#include <errno.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef CONFIG_USB_DWC3_H2_LAB
#include "h2-lab.inc"
#endif

typedef uint8_t u8;
typedef uint16_t u16;
typedef uint32_t u32;
typedef long ssize_t;
typedef int irqreturn_t;
typedef unsigned long ulong;

#define BIT(n) (1U << (n))
#define container_of(ptr, type, member) \
	((type *)(void *)((char *)(uintptr_t)(ptr) - offsetof(type, member)))
#define __must_hold(x)
#define cpu_to_le16(x) ((u16)(x))

struct spinlock { int unused; };
struct mutex { int unused; };
struct completion { int unused; };
struct work_struct { bool pending; };
struct device_driver { int unused; };
struct kobject { int unused; };
struct device { const struct device_driver *driver; struct kobject kobj; };
struct device_attribute { int unused; };
#define min(a, b) ((a) < (b) ? (a) : (b))
struct phy { int unused; };
struct otg { int unused; };
struct usb2_phy { struct otg *otg; };
struct dwc3_ep;
struct usb_gadget;
struct usb_udc;
struct usb_gadget_driver;
struct dwc3;

enum usb_role { USB_ROLE_NONE = 0, USB_ROLE_HOST = 1, USB_ROLE_DEVICE = 2 };
enum usb_device_speed {
	USB_SPEED_UNKNOWN = 0, USB_SPEED_LOW, USB_SPEED_FULL,
	USB_SPEED_HIGH, USB_SPEED_SUPER, USB_SPEED_SUPER_PLUS,
};
enum usb_ssp_rate {
	USB_SSP_GEN_UNKNOWN = 0, USB_SSP_GEN_1x1, USB_SSP_GEN_1x2,
	USB_SSP_GEN_2x1, USB_SSP_GEN_2x2,
};
struct usb_gadget_ops {
	int (*pullup)(struct usb_gadget *, int);
	int (*udc_start)(struct usb_gadget *, struct usb_gadget_driver *);
	int (*udc_stop)(struct usb_gadget *);
	void (*udc_async_callbacks)(struct usb_gadget *, bool);
	void (*udc_set_speed)(struct usb_gadget *, enum usb_device_speed);
	void (*udc_set_ssp_rate)(struct usb_gadget *, enum usb_ssp_rate);
};
struct usb_gadget_driver {
	struct device_driver driver;
	const char *function;
	int max_speed;
	bool is_bound;
	int (*bind)(struct usb_gadget *, struct usb_gadget_driver *);
	void (*unbind)(struct usb_gadget *);
	void (*disconnect)(struct usb_gadget *);
	int (*setup)(struct usb_gadget *, const void *);
};
struct usb_gadget {
	const struct usb_gadget_ops *ops;
	struct usb_udc *udc;
	struct dwc3 *dwc;
	struct device dev;
	bool connected;
	bool deactivated;
	int state;
	enum usb_device_speed speed;
	enum usb_device_speed max_speed;
	enum usb_ssp_rate max_ssp_rate;
	int irq;
};
struct usb_udc {
	struct usb_gadget *gadget;
	struct usb_gadget_driver *driver;
	struct device dev;
	struct mutex connect_lock;
	struct work_struct vbus_work;
	bool started;
	bool allow_connect;
	bool vbus;
#ifdef CONFIG_USB_DWC3_H2_LAB
	bool h2_held, h2_reconnect;
	struct spinlock h2_vbus_lock;
	bool h2_vbus_lost, h2_skip_vbus;
#endif
};
struct dwc3_qcom {
	struct device *dev;
	void *qscratch_base;
	enum usb_role current_role;
};
struct dwc3_glue_ops {
	void (*pre_set_role)(struct dwc3 *, enum usb_role);
	void (*pre_run_stop)(struct dwc3 *, bool);
};
struct dwc3_ep {
#ifdef CONFIG_USB_DWC3_H2_LAB
	int pending_list, started_list, cancelled_list;
#endif
	struct dwc3 *dwc;
	u32 flags;
	u32 trb_enqueue;
	unsigned int number;
	const char *name;
};
struct dwc3_hwparams { u32 hwparams0; };
struct dwc3_event_buffer { unsigned int count, flags; };
struct dwc3 {
#ifdef CONFIG_USB_DWC3_H2_LAB
	enum dwc3_h2_state h2_state;
	struct task_struct *h2_starter, *h2_mask_halt;
	u64 h2_generation, h2_owner;
	bool h2_role_lost, pending_events, role_sw;
	int h2_error;
#ifdef H2_INJECT
	void *h2_file;
	bool async_callbacks;
#endif
#endif
	struct device *dev;
	struct mutex mutex;
	struct mutex connect_mutex;
	struct spinlock lock;
	struct work_struct drd_work;
	struct work_struct err_recovery_work;
	struct dwc3_glue_ops *glue_ops;
	struct dwc3_qcom glue;
	u32 current_dr_role;
	u32 desired_dr_role;
	u32 dr_mode;
	u32 role_switch_default_mode;
	enum usb_role requested_role;
	bool requested_role_pending;
	bool edev;
	bool pullups_connected;
	bool connected;
	bool softconnect;
	bool delayed_status;
	bool suspended;
	bool ep0_bounced;
	bool dis_split_quirk;
	bool dis_u2_susphy_quirk;
	bool dis_enblslpm_quirk;
	bool needs_full_reinit;
	bool xhci_power_lost;
	bool susphy_state;
	u32 desired_otg_role;
	u32 imod_interval;
	u32 max_cfg_eps;
	u32 ep0state;
	bool ep0_expect_in;
	u32 link_state;
	u32 err_recovery_count;
	int err_state;
	int irq_gadget;
	struct dwc3_event_buffer *ev_buf;
	struct completion ep0_in_setup;
	struct dwc3_ep *eps[4];
	int num_eps;
	struct dwc3_hwparams hwparams;
	struct usb_gadget *gadget;
	struct usb_gadget_driver *gadget_driver;
	struct usb2_phy *usb2_phy;
	struct phy *usb2_generic_phy[2];
	struct phy *usb3_generic_phy[2];
	int num_usb2_ports;
	int num_usb3_ports;
	u32 current_otg_role;
};
typedef struct { int event; } pm_message_t;
#define PMSG_IS_AUTO(msg) ((msg).event == 1)

/* Source-header bit definitions used by the extracted functions. */
#define DWC3_DCTL_RUN_STOP		BIT(31)
#define DWC3_DCTL_CSFTRST		BIT(30)
#define DWC3_DCTL_KEEP_CONNECT		BIT(19)
#define DWC3_DCTL_INITU2ENA		BIT(12)
#define DWC3_DCTL_INITU1ENA		BIT(10)
#define DWC3_DCTL_ULSTCHNGREQ_MASK	(0x0fU << 5)
#define DWC3_DCTL_ULSTCHNGREQ(n)	(((u32)(n) << 5) & DWC3_DCTL_ULSTCHNGREQ_MASK)
#define DWC3_DCTL_TRGTULST_MASK		(0x0fU << 17)
#define DWC3_DCTL_TRGTULST_RX_DET	(5U << 17)
#define DWC3_DSTS_DEVCTRLHLT		BIT(22)
#define DWC3_GUSB2PHYCFG_SUSPHY		BIT(6)
#define DWC3_GUSB2PHYCFG_ENBLSLPM	BIT(8)
#define DWC3_GUSB3PIPECTL_SUSPHY	BIT(6)
#define DWC3_GCTL_CORESOFTRESET		BIT(2)
#define DWC3_GCTL_PRTCAPDIR(n)		(((u32)(n) & 3) << 12)
#define DWC3_GCTL_PRTCAP(reg)		(((u32)(reg) >> 12) & 3)
#define DWC3_GCTL_PRTCAP_HOST		1U
#define DWC3_GCTL_PRTCAP_DEVICE	2U
#define DWC3_GCTL_PRTCAP_OTG		3U
#define DWC3_GUCTL3_SPLITDISABLE	BIT(0)
#define DWC3_GHWPARAMS0_MODE(x)		(((u32)(x) >> 4) & 3)
#define DWC3_GHWPARAMS0_MODE_DRD	2U
#define DWC3_GRXTHRCFG_PKTCNTSEL	BIT(29)
#define DWC31_GRXTHRCFG_PKTCNTSEL	BIT(26)
#define DWC3_DCFG_IGNSTRMPP		BIT(23)
#define DWC3_DCFG1_DIS_MST_ENH		BIT(1)
#define DWC3_GEVNTCOUNT_EHB		BIT(31)
#define DWC3_DEPCFG_ACTION_INIT		0U
#define DWC3_EP_TXFIFO_RESIZED		BIT(12)
#define DWC3_EP_RESOURCE_ALLOCATED	BIT(14)
#define DWC3_PULL_UP_TIMEOUT		500
#define DWC3_ERR_RECOVERY_MAX		3
#define DWC3_ERR_NONE			0
#define DWC3_ERR_RECOVERY		1
#define DWC3_ERR_UNRECOVERABLE		2
#define DWC3_OTG_ROLE_IDLE		0
#define DWC3_OTG_ROLE_DEVICE		1
#define DWC3_OTG_ROLE_HOST		2
#define PHY_MODE_USB_HOST		1
#define PHY_MODE_USB_DEVICE		2
#define DWC3_LINK_STATE_SS_DIS		4
#define DWC3_IP_IS(ip)			((ip) == DWC3)
#define DWC3_VER_IS_PRIOR(...)		0
#define DWC3_VER_IS_WITHIN(...)		0
#define DWC3_MST_CAPABLE(hw)		0
enum { DWC3 = 0, DWC31 = 1, DWC32 = 2 };
#define DWC3_GEVNTCOUNT(n)		(0x150U + (n))
#define DWC3_GEVNTSIZ(n)		(0x160U + (n))
#define DWC3_GEVNTADRLO(n)		(0x170U + (n))
#define DWC3_GEVNTADRHI(n)		(0x180U + (n))
#define DWC3_DEV_IMOD(n)		(0x140U + (n))
#define DWC3_DCFG			0x130U
#define DWC3_DCFG1			0x134U
#define DWC3_DCTL			0x138U
#define DWC3_DSTS			0x13cU
#define DWC3_GRXTHRCFG			0x128U
#define DWC3_GUCTL3			0x124U
#define DWC3_GCTL			0x120U
#define DWC3_GUSB3PIPECTL(n)		(0x110U + (n))
#define DWC3_GUSB2PHYCFG(n)		(0x100U + (n))
#define USB_DR_MODE_OTG			3
#define EP0_SETUP_PHASE			0
#define EP0_DATA_PHASE			1
#define EP0_STATUS_PHASE		2
#define USB_STATE_NOTATTACHED		0
#define USB_STATE_CONFIGURED		7
#define QSCRATCH_HS_PHY_CTRL		0x10U
#define UTMI_OTG_VBUS_VALID		BIT(20)
#define SW_SESSVLD_SEL			BIT(28)
#define QSCRATCH_SS_PHY_CTRL		0x30U
#define LANE0_PWR_PRESENT		BIT(24)
#define HS_OVERRIDE_BITS		(UTMI_OTG_VBUS_VALID | SW_SESSVLD_SEL)
#define SS_OVERRIDE_BITS		LANE0_PWR_PRESENT
#define IRQF_SHARED			0
#define KOBJ_CHANGE			0
#define le16_to_cpu(x) ((u16)(x))

#define dev_err(...) do { dev_err_calls++; } while (0)
#define dev_warn(...) do { dev_warn_calls++; } while (0)
#define dev_dbg(...) ((void)0)
#define trace_usb_gadget_connect(...) ((void)0)
#define trace_usb_gadget_disconnect(...) ((void)0)
#define trace_usb_gadget_deactivate(...) ((void)0)
#define trace_usb_gadget_activate(...) ((void)0)
#define trace_dwc3_set_prtcap(...) ((void)0)
#define trace_dwc3_event(...) ((void)0)

static struct {
	u32 hs, ss;
} qscratch;
static struct device dev;
static struct mutex udc_lock;
static struct dwc3 dwc;
static struct usb_gadget gadget;
static struct usb_udc udc;
static struct dwc3_ep ep0, ep1, ep2, ep3;
static struct usb_gadget_driver gdrv;
static struct dwc3_event_buffer evbuf;
static struct { u16 wMaxPacketSize; } dwc3_gadget_ep0_desc;

enum hlt_mode { HLT_NORMAL, HLT_OFF_TIMEOUT, HLT_START_TIMEOUT };
static enum hlt_mode hlt_mode;
static bool csfrtst_timeout;
static u32 reg_dctl, reg_dsts, reg_gp0, reg_gctl, reg_grxthr, reg_dcfg;
static u32 reg_dcfg1, reg_imod, reg_gevcnt, reg_guctl3;
static int dctl_writes, dctl_reads, hlt_polls;
static int udelay_calls, usleep_calls, msleep100_calls, msleep_calls;
static int dev_err_calls, dev_warn_calls, trace_calls;
static int pm_get_calls, pm_put_calls, pm_put_auto_calls, pm_set_susp_calls;
static int pm_barrier_calls, pm_suspended_at_disconnect;
static bool model_pm_suspended;
static int model_pm_get_ret;
static int qcom_pm_get_calls, qcom_pm_put_calls, qcom_pm_resume_calls;
static int qcom_pm_ret, qcom_writes, qcom_mark_busy_calls;
static int gadget_exit_calls, gadget_init_calls, host_exit_calls, host_init_calls;
static int gadget_event_setup_calls, gadget_event_cleanup_calls;
static int start_config_calls, setup_nump_calls, ep0_out_start_calls;
static int ep_enable0_calls, ep_enable1_calls, ep_disable_calls;
static int remove_requests_calls, gadget_stop_calls, disconnect_sleepable_calls;
static int ep0_delayed_send_calls, ep0_wait_calls, ep0_reinit_calls;
static int ep0_end_control_calls, ep0_stall_restart_calls;
static int speed_set_calls, core_init_resume_calls, core_exit_calls;
static int sync_irq_calls, irq_request_calls, free_irq_calls;
static int request_irq_ret, start_config_ret, ep_enable_ret0, ep_enable_ret1;
static int host_init_ret, gadget_init_ret, core_init_resume_ret;
static int ep0_wait_ret, gadget_sleep_calls;
static int test_bind_calls, test_unbind_calls, test_disconnect_calls;
static int vbus_schedule_calls, uevent_calls;
static int cancel_work_calls, device_lock_calls;
static int phy_set_mode_calls, otg_vbus_calls;
static int suspend_softconnect_saved;

#define CHECK(cond, label) do { \
	if (!(cond)) { \
		printf("FAIL line %d: %s\n", __LINE__, label); \
		failures++; \
	} \
} while (0)
static int failures;

static void model_after_dctl_write(u32 value)
{
	if (value & DWC3_DCTL_RUN_STOP) {
		if (hlt_mode == HLT_START_TIMEOUT)
			reg_dsts |= DWC3_DSTS_DEVCTRLHLT;
		else
			reg_dsts &= ~DWC3_DSTS_DEVCTRLHLT;
	} else {
		if (hlt_mode == HLT_OFF_TIMEOUT)
			reg_dsts &= ~DWC3_DSTS_DEVCTRLHLT;
		else
			reg_dsts |= DWC3_DSTS_DEVCTRLHLT;
	}
}

static u32 dwc3_readl(struct dwc3 *d, u32 addr)
{
	(void)d;
	if (addr == DWC3_DCTL) {
		dctl_reads++;
		if ((reg_dctl & DWC3_DCTL_CSFTRST) && !csfrtst_timeout)
			reg_dctl &= ~DWC3_DCTL_CSFTRST;
		return reg_dctl;
	}
	if (addr == DWC3_DSTS) {
#ifdef CONFIG_USB_DWC3_H2_LAB
		if (inject_role_on_start && (reg_dctl & DWC3_DCTL_RUN_STOP))
			d->h2_role_lost = true;
#endif
		hlt_polls++;
		return reg_dsts;
	}
	if (addr == DWC3_GCTL)
		return reg_gctl;
	if ((addr & ~1U) == DWC3_GUSB2PHYCFG(0))
		return reg_gp0;
	if (addr == DWC3_GRXTHRCFG)
		return reg_grxthr;
	if (addr == DWC3_DCFG)
		return reg_dcfg;
	if (addr == DWC3_DCFG1)
		return reg_dcfg1;
	if (addr == DWC3_DEV_IMOD(0))
		return reg_imod;
	if (addr == DWC3_GEVNTCOUNT(0))
		return reg_gevcnt;
	if (addr == DWC3_GUCTL3)
		return reg_guctl3;
#ifdef CONFIG_USB_DWC3_H2_LAB
	if (addr == DWC3_DEVTEN)
		return reg_devten;
	if (addr == DWC3_DALEPENA)
		return reg_dalepena;
#endif
	return 0;
}

static void dwc3_writel(struct dwc3 *d, u32 addr, u32 value)
{
	(void)d;
	if (addr == DWC3_DCTL) {
		if (value & DWC3_DCTL_RUN_STOP) {
#ifdef CONFIG_USB_DWC3_H2_LAB
			rs_writes++;
#endif
		}
		reg_dctl = value;
		dctl_writes++;
		model_after_dctl_write(value);
	} else if (addr == DWC3_GCTL) {
		reg_gctl = value;
	} else if ((addr & ~1U) == DWC3_GUSB2PHYCFG(0)) {
		reg_gp0 = value;
	} else if (addr == DWC3_GRXTHRCFG) {
		reg_grxthr = value;
	} else if (addr == DWC3_DCFG) {
		reg_dcfg = value;
	} else if (addr == DWC3_DCFG1) {
		reg_dcfg1 = value;
	} else if (addr == DWC3_DEV_IMOD(0)) {
		reg_imod = value;
	} else if (addr == DWC3_GEVNTCOUNT(0)) {
		reg_gevcnt = value;
	} else if (addr == DWC3_GUCTL3) {
		reg_guctl3 = value;
	}
}

static void udelay(unsigned long x) { (void)x; udelay_calls++; }
static void usleep_range(unsigned long a, unsigned long b) { (void)a; (void)b; usleep_calls++; }
static void msleep(unsigned int x) { if (x == 100) msleep100_calls++; msleep_calls++; }
static unsigned long msecs_to_jiffies(unsigned int x) { return x; }
static void pm_runtime_barrier(struct device *d) { (void)d; pm_barrier_calls++; }
static bool pm_runtime_suspended(struct device *d) { (void)d; return model_pm_suspended; }
static int pm_runtime_get_sync(struct device *d) { (void)d; pm_get_calls++; return model_pm_get_ret; }
static void pm_runtime_put(struct device *d) { (void)d; pm_put_calls++; }
static void pm_runtime_put_autosuspend(struct device *d) { (void)d; pm_put_auto_calls++; }
static void pm_runtime_set_suspended(struct device *d) { (void)d; pm_set_susp_calls++; }
static void pm_runtime_mark_last_busy(struct device *d) { (void)d; qcom_mark_busy_calls++; }
static void pm_runtime_put_sync(struct device *d) { (void)d; qcom_pm_put_calls++; }
static int pm_runtime_resume_and_get(struct device *d)
{
	(void)d;
	qcom_pm_get_calls++;
	qcom_pm_resume_calls++;
	return qcom_pm_ret;
}
static bool device_may_wakeup(struct device *d) { (void)d; return true; }
static void synchronize_irq(int irq) { (void)irq; sync_irq_calls++; }
static void device_lock(struct device *d) { (void)d; device_lock_calls++; }
static void device_unlock(struct device *d) { (void)d; }
static void mutex_lock(struct mutex *m) { (void)m; }
static void mutex_unlock(struct mutex *m) { (void)m; }
#define spin_lock_irqsave(l, f) do { (void)(l); (f) = 0; } while (0)
#define spin_unlock_irqrestore(l, f) do { (void)(l); (void)(f); } while (0)
static void schedule_work(struct work_struct *w) { w->pending = true; vbus_schedule_calls++; }
static void cancel_work_sync(struct work_struct *w) { (void)w; cancel_work_calls++; }
static bool sysfs_streq(const char *a, const char *b) { return strcmp(a, b) == 0; }
static int kobject_uevent(void *kobj, int action) { (void)kobj; (void)action; uevent_calls++; return 0; }

static void dwc3_qcom_setbits(void *base, u32 offset, u32 val)
{
	(void)base;
	qcom_writes++;
	if (offset == QSCRATCH_HS_PHY_CTRL)
		qscratch.hs |= val;
	else if (offset == QSCRATCH_SS_PHY_CTRL)
		qscratch.ss |= val;
}
static void dwc3_qcom_clrbits(void *base, u32 offset, u32 val)
{
	(void)base;
	qcom_writes++;
	if (offset == QSCRATCH_HS_PHY_CTRL)
		qscratch.hs &= ~val;
	else if (offset == QSCRATCH_SS_PHY_CTRL)
		qscratch.ss &= ~val;
}
#define to_dwc3_qcom(d) (&(d)->glue)

static void dwc3_gadget_exit(struct dwc3 *d) { (void)d; gadget_exit_calls++; }
static int dwc3_gadget_init(struct dwc3 *d) { (void)d; gadget_init_calls++; return gadget_init_ret; }
static void dwc3_host_exit(struct dwc3 *d) { (void)d; host_exit_calls++; }
static int dwc3_host_init(struct dwc3 *d) { (void)d; host_init_calls++; return host_init_ret; }
static void dwc3_event_buffers_cleanup(struct dwc3 *d) { (void)d; gadget_event_cleanup_calls++; }
static int dwc3_event_buffers_setup(struct dwc3 *d)
{
	(void)d;
	gadget_event_setup_calls++;
#ifdef CONFIG_USB_DWC3_H2_LAB
	return event_setup_ret;
#else
	return 0;
#endif
}
static void dwc3_otg_update(struct dwc3 *d, int v) { (void)d; (void)v; }
static void dwc3_otg_init(struct dwc3 *d) { (void)d; }
static void dwc3_otg_exit(struct dwc3 *d) { (void)d; }
static void dwc3_otg_host_init(struct dwc3 *d) { (void)d; }
static void dwc3_enable_susphy(struct dwc3 *d, bool enable) { (void)d; (void)enable; }
static void __dwc3_enable_susphy(struct dwc3 *d, bool enable) { (void)d; (void)enable; }
static void otg_set_vbus(struct otg *otg, bool on) { (void)otg; (void)on; otg_vbus_calls++; }
static void phy_set_mode(struct phy *p, int mode) { (void)p; (void)mode; phy_set_mode_calls++; }
static void phy_pm_runtime_get_sync(struct phy *p) { (void)p; }
static void phy_pm_runtime_put_sync(struct phy *p) { (void)p; }
static void dwc3_core_exit(struct dwc3 *d) { (void)d; core_exit_calls++; }
static int dwc3_core_init_for_resume(struct dwc3 *d)
{
	(void)d;
	core_init_resume_calls++;
	return core_init_resume_ret;
}
static bool dwc3_has_imod(struct dwc3 *d) { (void)d; return false; }
static void dwc3_gadget_setup_nump(struct dwc3 *d) { (void)d; setup_nump_calls++; }
static void __dwc3_gadget_set_speed(struct dwc3 *d) { (void)d; speed_set_calls++; }
static int dwc3_gadget_start_config(struct dwc3 *d, u32 x)
{
	(void)d; (void)x;
	start_config_calls++;
	return start_config_ret;
}
static void dwc3_ep0_out_start(struct dwc3 *d) { (void)d; ep0_out_start_calls++; }
static void dwc3_gadget_enable_irq(struct dwc3 *d) { (void)d; }
static void __dwc3_gadget_stop(struct dwc3 *d) { (void)d; gadget_stop_calls++; }
static void dwc3_disconnect_gadget_sleepable(struct dwc3 *d)
{
	(void)d;
	disconnect_sleepable_calls++;
}
static void dwc3_ep0_send_delayed_status(struct dwc3 *d)
{
	(void)d;
	ep0_delayed_send_calls++;
}
static void dwc3_ep0_end_control_data(struct dwc3 *d, struct dwc3_ep *dep)
{
	(void)d; (void)dep;
	ep0_end_control_calls++;
}
static void dwc3_ep0_stall_and_restart(struct dwc3 *d)
{
	ep0_stall_restart_calls++;
	d->ep0state = EP0_SETUP_PHASE;
}
static void dwc3_remove_requests(struct dwc3 *d, struct dwc3_ep *dep,
				 int status, bool interrupt)
{
	(void)d; (void)dep; (void)status; (void)interrupt;
	remove_requests_calls++;
}
static int __dwc3_gadget_ep_enable(struct dwc3_ep *dep, u32 action)
{
	(void)action;
	if (dep == &ep0) {
		ep_enable0_calls++;
		return ep_enable_ret0;
	}
	if (dep == &ep1) {
		ep_enable1_calls++;
		return ep_enable_ret1;
	}
	return 0;
}
static void __dwc3_gadget_ep_disable(struct dwc3_ep *dep)
{
	(void)dep;
	ep_disable_calls++;
}
static void reinit_completion(struct completion *c) { (void)c; ep0_reinit_calls++; }
static unsigned long wait_for_completion_timeout(struct completion *c, unsigned long j)
{
	(void)c; (void)j;
	ep0_wait_calls++;
	return (unsigned long)ep0_wait_ret;
}
static void usb_gadget_set_state(struct usb_gadget *g, int state)
{
	g->state = state;
}
static irqreturn_t dwc3_interrupt(int irq, void *dwc) { (void)irq; (void)dwc; return 0; }
static irqreturn_t dwc3_thread_interrupt(int irq, void *dwc) { (void)irq; (void)dwc; return 0; }
static int request_threaded_irq(int irq, irqreturn_t (*h)(int, void *),
				irqreturn_t (*t)(int, void *), unsigned long flags,
				const char *name, void *data)
{
	(void)irq; (void)h; (void)t; (void)flags; (void)name; (void)data;
	irq_request_calls++;
	return request_irq_ret;
}
static void free_irq(int irq, void *data) { (void)irq; (void)data; free_irq_calls++; }
static int test_bind(struct usb_gadget *g, struct usb_gadget_driver *d)
{
	(void)g; (void)d;
	test_bind_calls++;
	return 0;
}
static void test_unbind(struct usb_gadget *g) { (void)g; test_unbind_calls++; }
static void test_disconnect(struct usb_gadget *g) { (void)g; test_disconnect_calls++; }
static int test_setup(struct usb_gadget *g, const void *ctrl) { (void)g; (void)ctrl; return 0; }
static struct device_attribute dummy_attr;

#define gadget_to_dwc(g) ((g)->dwc)
#define work_to_dwc(w) container_of(w, struct dwc3, drd_work)
#define work_to_udc(w) container_of(w, struct usb_udc, vbus_work)
#define dev_to_usb_gadget(d) container_of(d, struct usb_gadget, dev)

static int __dwc3_gadget_start(struct dwc3 *dwc);
int dwc3_core_soft_reset(struct dwc3 *dwc);

#ifdef CONFIG_USB_DWC3_H2_LAB
int usb_gadget_h2_notify(struct usb_gadget *, bool);
int usb_gadget_h2_hold(struct usb_gadget *, int (*)(struct usb_gadget *));
int usb_gadget_h2_release(struct usb_gadget *, bool, int (*)(struct usb_gadget *, bool));
#endif
#include "inlines.inc"
#include "qcom.inc"
#include "dwc.inc"
#include "udc.inc"

static const struct usb_gadget_ops gadget_ops = {
	.pullup = dwc3_gadget_pullup,
	.udc_start = dwc3_gadget_start,
	.udc_stop = dwc3_gadget_stop,
};
static struct dwc3_glue_ops qcom_glue_ops = {
	.pre_set_role = dwc3_qcom_set_role_notifier,
	.pre_run_stop = dwc3_qcom_run_stop_notifier,
};

static void reset_model(void)
{
	memset(&dwc, 0, sizeof(dwc));
	memset(&gadget, 0, sizeof(gadget));
	memset(&udc, 0, sizeof(udc));
	memset(&gdrv, 0, sizeof(gdrv));
	memset(&qscratch, 0, sizeof(qscratch));
	memset(&ep0, 0, sizeof(ep0));
	memset(&ep1, 0, sizeof(ep1));
	memset(&ep2, 0, sizeof(ep2));
	memset(&ep3, 0, sizeof(ep3));
	memset(&evbuf, 0, sizeof(evbuf));
	memset(&udc_lock, 0, sizeof(udc_lock));
	reg_dctl = reg_dsts = reg_gp0 = reg_gctl = reg_grxthr = reg_dcfg = 0;
	reg_dcfg1 = reg_imod = reg_gevcnt = reg_guctl3 = 0;
	hlt_mode = HLT_NORMAL;
	csfrtst_timeout = false;
	dctl_writes = dctl_reads = hlt_polls = 0;
	udelay_calls = usleep_calls = msleep100_calls = msleep_calls = 0;
	dev_err_calls = dev_warn_calls = trace_calls = 0;
	pm_get_calls = pm_put_calls = pm_put_auto_calls = pm_set_susp_calls = 0;
	pm_barrier_calls = pm_suspended_at_disconnect = 0;
	model_pm_suspended = false;
	model_pm_get_ret = 1;
	qcom_pm_get_calls = qcom_pm_put_calls = qcom_pm_resume_calls = 0;
	qcom_pm_ret = 0;
	qcom_writes = qcom_mark_busy_calls = 0;
	gadget_exit_calls = gadget_init_calls = host_exit_calls = host_init_calls = 0;
	gadget_event_setup_calls = gadget_event_cleanup_calls = 0;
	start_config_calls = setup_nump_calls = ep0_out_start_calls = 0;
	ep_enable0_calls = ep_enable1_calls = ep_disable_calls = 0;
	remove_requests_calls = gadget_stop_calls = disconnect_sleepable_calls = 0;
	ep0_delayed_send_calls = ep0_wait_calls = ep0_reinit_calls = 0;
	ep0_end_control_calls = ep0_stall_restart_calls = 0;
	speed_set_calls = core_init_resume_calls = core_exit_calls = 0;
	sync_irq_calls = irq_request_calls = free_irq_calls = 0;
	request_irq_ret = start_config_ret = 0;
	ep_enable_ret0 = ep_enable_ret1 = 0;
	host_init_ret = gadget_init_ret = core_init_resume_ret = 0;
	ep0_wait_ret = 1;
	gadget_sleep_calls = 0;
	test_bind_calls = test_unbind_calls = test_disconnect_calls = 0;
	vbus_schedule_calls = uevent_calls = 0;
	cancel_work_calls = device_lock_calls = 0;
	phy_set_mode_calls = otg_vbus_calls = 0;
	suspend_softconnect_saved = 0;

	dwc.dev = &dev;
	dwc.mutex.unused = 0;
	dwc.connect_mutex.unused = 0;
	dwc.dr_mode = USB_DR_MODE_OTG;
	dwc.current_dr_role = DWC3_GCTL_PRTCAP_DEVICE;
	dwc.num_eps = 4;
	dwc.num_usb2_ports = 0;
	dwc.num_usb3_ports = 0;
	dwc.ep0state = EP0_SETUP_PHASE;
	dwc.ep0_expect_in = false;
	dwc.glue.dev = &dev;
	dwc.glue.qscratch_base = &qscratch;
	dwc.glue.current_role = USB_ROLE_DEVICE;
	dwc.ev_buf = &evbuf;
	dwc.irq_gadget = 43;
	dwc.eps[0] = &ep0;
	dwc.eps[1] = &ep1;
	dwc.eps[2] = &ep2;
	dwc.eps[3] = &ep3;
	ep0.dwc = &dwc; ep0.number = 0; ep0.name = "ep0";
	ep1.dwc = &dwc; ep1.number = 1; ep1.name = "ep1";
	ep2.dwc = &dwc; ep2.number = 2; ep2.name = "ep2out";
	ep3.dwc = &dwc; ep3.number = 3; ep3.name = "ep3in";
	dwc.gadget = &gadget;
	gadget.dwc = &dwc;
	gadget.udc = &udc;
	gadget.ops = &gadget_ops;
	gadget.dev.driver = NULL;
	gadget.irq = 42;
	gadget.speed = USB_SPEED_UNKNOWN;
	gadget.max_speed = USB_SPEED_HIGH;
	gadget.max_ssp_rate = USB_SSP_GEN_1x1;
	gadget.connected = false;
	gadget.deactivated = false;
	gadget.state = USB_STATE_NOTATTACHED;
	udc.gadget = &gadget;
	udc.dev.driver = NULL;
	udc.started = false;
	udc.allow_connect = false;
	udc.vbus = true;
	gdrv.function = "synthetic-function";
	gdrv.max_speed = USB_SPEED_HIGH;
	gdrv.bind = test_bind;
	gdrv.unbind = test_unbind;
	gdrv.disconnect = test_disconnect;
	gdrv.setup = test_setup;
}

static void seed_connected(void)
{
	reset_model();
	dwc.current_dr_role = DWC3_GCTL_PRTCAP_DEVICE;
	dwc.pullups_connected = true;
	dwc.connected = true;
	dwc.softconnect = true;
	dwc.gadget_driver = &gdrv;
	gadget.connected = true;
	gadget.state = USB_STATE_CONFIGURED;
	udc.driver = &gdrv;
	udc.started = true;
	udc.allow_connect = true;
	udc.vbus = true;
	gdrv.is_bound = true;
	reg_dctl = DWC3_DCTL_RUN_STOP | DWC3_DCTL_INITU1ENA |
		   DWC3_DCTL_INITU2ENA | DWC3_DCTL_ULSTCHNGREQ(5);
	reg_dsts = 0;
	reg_gp0 = DWC3_GUSB2PHYCFG_SUSPHY | DWC3_GUSB2PHYCFG_ENBLSLPM;
}

static void seed_halted(void)
{
	reset_model();
	reg_dctl = 0;
	reg_dsts = DWC3_DSTS_DEVCTRLHLT;
	reg_gp0 = DWC3_GUSB2PHYCFG_SUSPHY | DWC3_GUSB2PHYCFG_ENBLSLPM;
	gadget.state = USB_STATE_NOTATTACHED;
}

static void seed_disconnected_bound(void)
{
	seed_halted();
	dwc.gadget_driver = &gdrv;
	udc.driver = &gdrv;
	udc.started = true;
	udc.allow_connect = true;
	udc.vbus = true;
	gdrv.is_bound = true;
	gadget.connected = false;
}

int main(void)
{
	pm_message_t auto_msg = { .event = 1 };

	puts("H2 DEVICE->DEVICE LIFECYCLE FIXTURE (S1 verbatim functions)");
	puts("stubs=register-HLT/CSFRST,PM,IRQ,workqueue,lock,callbacks,QCOM scratch; no concurrency/wire");

	/* A. run_stop, soft disconnect/connect and UDC error masking. */
	seed_connected();
	CHECK(dwc3_gadget_run_stop(&dwc, 0) == 0, "A1 direct stop ret");
	CHECK(!(reg_dctl & DWC3_DCTL_RUN_STOP), "A1 RUN_STOP clear");
	CHECK(reg_dsts & DWC3_DSTS_DEVCTRLHLT, "A1 HLT visible");
	CHECK(!dwc.pullups_connected, "A1 cached pullups false");
	CHECK((reg_gp0 & (DWC3_GUSB2PHYCFG_SUSPHY | DWC3_GUSB2PHYCFG_ENBLSLPM)) ==
	      (DWC3_GUSB2PHYCFG_SUSPHY | DWC3_GUSB2PHYCFG_ENBLSLPM), "A1 PHY cfg restored");
	CHECK((reg_dctl & DWC3_DCTL_ULSTCHNGREQ_MASK) == 0, "A1 ULST request masked");
	printf("CASE A1 run-stopped ret=0 runstop=0 hlt=1 pullups=0 sleep_calls=%d\n",
	       usleep_calls);

	seed_halted();
	CHECK(dwc3_gadget_run_stop(&dwc, 1) == 0, "A2 direct start ret");
	CHECK(reg_dctl & DWC3_DCTL_RUN_STOP, "A2 RUN_STOP set");
	CHECK(!(reg_dsts & DWC3_DSTS_DEVCTRLHLT), "A2 HLT clear");
	CHECK(dwc.pullups_connected, "A2 cached pullups true");
	CHECK(speed_set_calls == 1, "A2 speed programmed");
	printf("CASE A2 run-started ret=0 runstop=1 hlt=0 pullups=1 speed_calls=%d sleep_calls=%d\n",
	       speed_set_calls, usleep_calls);

	seed_connected();
	CHECK(usb_gadget_disconnect_locked(&gadget) == 0, "A3 UDC normal disconnect ret");
	CHECK(!gadget.connected && !dwc.pullups_connected && !dwc.softconnect,
	      "A3 state caches cleared");
	CHECK(!(reg_dctl & DWC3_DCTL_RUN_STOP) && (reg_dsts & DWC3_DSTS_DEVCTRLHLT),
	      "A3 hardware halted in model");
	CHECK(gadget.state == USB_STATE_NOTATTACHED, "A3 gadget state NOTATTACHED");
	CHECK(test_disconnect_calls == 1, "A3 driver disconnect called");
	CHECK(gadget_stop_calls == 1, "A3 __dwc3_gadget_stop called");
	printf("CASE A3 udc-disconnect ret=0 connected=0 driver_disconnect=%d runstop=0 hlt=1 pullups=0\n",
	       test_disconnect_calls);

	seed_connected();
	hlt_mode = HLT_OFF_TIMEOUT;
	CHECK(usb_gadget_disconnect_locked(&gadget) == -ETIMEDOUT, "A4 HLT timeout ret");
	CHECK(gadget.connected, "A4 UDC connected stayed true");
	CHECK(!dwc.pullups_connected, "A4 DWC cache already false");
	CHECK(!(reg_dctl & DWC3_DCTL_RUN_STOP) && !(reg_dsts & DWC3_DSTS_DEVCTRLHLT),
	      "A4 RUN_STOP clear but HLT never set");
	CHECK(gadget.state == USB_STATE_NOTATTACHED, "A4 state marked NOTATTACHED");
	CHECK(test_disconnect_calls == 1, "A4 driver disconnect called despite timeout");
	CHECK(gadget_stop_calls == 1, "A4 gadget stop still called");
	printf("CASE A4 hlt-timeout ret=-ETIMEDOUT connected=1 driver_disconnect=%d state=NOTATTACHED pullups=0 runstop=0 hlt=0\n",
	       test_disconnect_calls);

	dctl_writes = hlt_polls = test_disconnect_calls = 0;
	CHECK(usb_gadget_disconnect_locked(&gadget) == 0, "A5 retry ret");
	CHECK(!gadget.connected, "A5 retry clears UDC connected");
	CHECK(test_disconnect_calls == 1, "A5 driver callback repeated");
	CHECK(dctl_writes == 0 && hlt_polls == 0, "A5 retry has no hardware access");
	CHECK(!(reg_dsts & DWC3_DSTS_DEVCTRLHLT), "A5 HLT still not observed");
	printf("CASE A5 hlt-timeout-retry ret=0 connected=0 driver_disconnect=%d dctl_writes=%d hlt_polls=%d hlt=0\n",
	       test_disconnect_calls, dctl_writes, hlt_polls);

	seed_disconnected_bound();
	hlt_mode = HLT_START_TIMEOUT;
	CHECK(usb_gadget_connect_locked(&gadget) == -ETIMEDOUT, "A6 start HLT timeout ret");
	CHECK(!gadget.connected, "A6 UDC connected remained false");
	CHECK(dwc.pullups_connected, "A6 DWC cache true despite timeout");
	CHECK((reg_dctl & DWC3_DCTL_RUN_STOP) && (reg_dsts & DWC3_DSTS_DEVCTRLHLT),
	      "A6 RUN_STOP set but HLT still set");
	printf("CASE A6 start-hlt-timeout ret=-ETIMEDOUT connected=0 pullups=1 runstop=1 hlt=1 hlt_polls=%d\n",
	       hlt_polls);

	dctl_writes = hlt_polls = gadget_event_setup_calls = start_config_calls = 0;
	CHECK(usb_gadget_connect_locked(&gadget) == 0, "A7 start retry ret");
	CHECK(gadget.connected, "A7 UDC connect reported success");
	CHECK(dctl_writes == 0 && hlt_polls == 0 && gadget_event_setup_calls == 0 &&
	      start_config_calls == 0, "A7 retry skipped all hardware setup");
	CHECK(reg_dsts & DWC3_DSTS_DEVCTRLHLT, "A7 HLT still set");
	printf("CASE A7 start-hlt-timeout-retry ret=0 connected=1 dctl_writes=%d hlt_polls=%d event_setup=%d start_config=%d hlt=1\n",
	       dctl_writes, hlt_polls, gadget_event_setup_calls, start_config_calls);

	seed_disconnected_bound();
	start_config_ret = -EIO;
	CHECK(usb_gadget_connect_locked(&gadget) == 0, "A8 ignored start_config error ret");
	CHECK(gadget.connected && dwc.pullups_connected, "A8 connect accepted");
	CHECK(start_config_calls == 1 && ep_enable0_calls == 0, "A8 start stopped at config");
	CHECK((reg_dctl & DWC3_DCTL_RUN_STOP) && !(reg_dsts & DWC3_DSTS_DEVCTRLHLT),
	      "A8 RUN_STOP turned on after failed start");
	printf("CASE A8 start-config-fail ret=0 connected=1 start_config=%d ep0_enables=%d runstop=1 hlt=0\n",
	       start_config_calls, ep_enable0_calls);

	seed_halted();
	start_config_ret = -EIO;
	CHECK(__dwc3_gadget_start(&dwc) == -EIO, "A9a direct start config fail");
	printf("CASE A9a direct-start-config-fail ret=-EIO ep0_enables=%d ep_disable=%d\n",
	       ep_enable0_calls, ep_disable_calls);
	seed_halted();
	ep_enable_ret0 = -ENOMEM;
	CHECK(__dwc3_gadget_start(&dwc) == -ENOMEM, "A9b direct start ep0 fail");
	CHECK(ep_enable0_calls == 1 && ep_enable1_calls == 0 && ep_disable_calls == 0,
	      "A9b ep0 error path");
	printf("CASE A9b direct-start-ep0-fail ret=-ENOMEM ep0_enables=%d ep1_enables=%d ep_disable=%d\n",
	       ep_enable0_calls, ep_enable1_calls, ep_disable_calls);
	seed_halted();
	ep_enable_ret1 = -EIO;
	CHECK(__dwc3_gadget_start(&dwc) == -EIO, "A9c direct start ep1 fail");
	CHECK(ep_enable0_calls == 1 && ep_enable1_calls == 1 && ep_disable_calls == 1,
	      "A9c ep1 error disables ep0");
	printf("CASE A9c direct-start-ep1-fail ret=-EIO ep0_enables=%d ep1_enables=%d ep_disable=%d\n",
	       ep_enable0_calls, ep_enable1_calls, ep_disable_calls);

	seed_connected();
	model_pm_suspended = true;
	CHECK(usb_gadget_disconnect_locked(&gadget) == 0, "A10 suspended early return");
	CHECK(!gadget.connected && test_disconnect_calls == 1, "A10 UDC notified driver");
	CHECK(dctl_writes == 0 && (reg_dctl & DWC3_DCTL_RUN_STOP), "A10 no DWC stop issued");
	CHECK(dwc.pullups_connected, "A10 DWC cached pullups remains true");
	CHECK(gadget.state == USB_STATE_CONFIGURED, "A10 DWC state not changed");
	printf("CASE A10 pm-suspended-disconnect ret=0 connected=0 driver_disconnect=%d dctl_writes=%d runstop=1 pullups=1 state=%d\n",
	       test_disconnect_calls, dctl_writes, gadget.state);

	seed_connected();
	model_pm_get_ret = -EIO;
	CHECK(usb_gadget_disconnect_locked(&gadget) == -EIO, "A11 PM error propagated");
	CHECK(gadget.connected && dwc.pullups_connected, "A11 hardware caches unchanged");
	CHECK(test_disconnect_calls == 1, "A11 callback still ran");
	CHECK((reg_dctl & DWC3_DCTL_RUN_STOP) && !(reg_dsts & DWC3_DSTS_DEVCTRLHLT),
	      "A11 DCTL untouched");
	CHECK(pm_put_calls == 1 && pm_set_susp_calls == 1, "A11 PM error path bookkeeping");
	printf("CASE A11 pm-get-error ret=-EIO connected=1 driver_disconnect=%d dctl_writes=%d runstop=1 pullups=1 pm_put=%d set_susp=%d\n",
	       test_disconnect_calls, dctl_writes, pm_put_calls, pm_set_susp_calls);

	seed_connected();
	model_pm_get_ret = 0;
	CHECK(usb_gadget_disconnect_locked(&gadget) == 0, "A12 resume-return path ret");
	CHECK(!gadget.connected && test_disconnect_calls == 1, "A12 UDC saw success");
	CHECK(dctl_writes == 0 && (reg_dctl & DWC3_DCTL_RUN_STOP), "A12 no local stop");
	CHECK(dwc.pullups_connected, "A12 cached pullups still true");
	CHECK(gadget.state == USB_STATE_CONFIGURED, "A12 DWC state untouched");
	printf("CASE A12 pm-get-zero-disconnect ret=0 connected=0 driver_disconnect=%d dctl_writes=%d runstop=1 pullups=1 state=%d pm_put=%d\n",
	       test_disconnect_calls, dctl_writes, gadget.state, pm_put_calls);

	seed_connected();
	dwc.ep0state = EP0_DATA_PHASE;
	dwc.delayed_status = true;
	ep0_wait_ret = 0;
	CHECK(usb_gadget_disconnect_locked(&gadget) == 0, "A13 EP0 timeout path ret");
	CHECK(ep0_delayed_send_calls == 1 && ep0_wait_calls == 1, "A13 EP0 wait/send");
	CHECK(ep0_end_control_calls == 1 && ep0_stall_restart_calls == 1,
	      "A13 forced EP0 reset");
	CHECK(dwc.ep0state == EP0_SETUP_PHASE, "A13 EP0 back in setup");
	CHECK(!(reg_dctl & DWC3_DCTL_RUN_STOP) && (reg_dsts & DWC3_DSTS_DEVCTRLHLT),
	      "A13 halt after EP0 timeout");
	CHECK(dev_warn_calls == 1, "A13 warned about SETUP timeout");
	printf("CASE A13 ep0-timeout-then-hlt ret=0 wait=%d %d reset=%d/%d ep0state=%d runstop=0 hlt=1 state=%d\n",
	       ep0_delayed_send_calls, ep0_wait_calls, ep0_end_control_calls,
	       ep0_stall_restart_calls, dwc.ep0state, gadget.state);

	/* B. core reset, mode switch, PM and error recovery. */
	seed_halted();
	reg_dctl = DWC3_DCTL_RUN_STOP | DWC3_DCTL_INITU1ENA;
	CHECK(dwc3_core_soft_reset(&dwc) == 0, "B1 core soft reset normal");
	CHECK(!(reg_dctl & DWC3_DCTL_CSFTRST) && !(reg_dctl & DWC3_DCTL_RUN_STOP),
	      "B1 reset clears CSFTRST and RUN_STOP");
	CHECK(reg_dctl & DWC3_DCTL_INITU1ENA, "B1 other DCTL bits preserved");
	CHECK(dctl_writes == 1 && udelay_calls == 0, "B1 reset completed in one poll");
	printf("CASE B1 core-soft-reset ret=0 csfrtst=0 runstop=0 dctl_writes=%d polls=%d udelay=%d\n",
	       dctl_writes, dctl_reads, udelay_calls);

	seed_halted();
	reg_dctl = DWC3_DCTL_RUN_STOP;
	csfrtst_timeout = true;
	CHECK(dwc3_core_soft_reset(&dwc) == -ETIMEDOUT, "B2 reset timeout ret");
	CHECK((reg_dctl & DWC3_DCTL_CSFTRST) && !(reg_dctl & DWC3_DCTL_RUN_STOP),
	      "B2 reset bit stuck");
	CHECK(udelay_calls == 1000 && dev_warn_calls == 1, "B2 timeout diagnostics");
	printf("CASE B2 core-soft-reset-timeout ret=-ETIMEDOUT csfrtst=1 runstop=0 udelay=%d warn=%d\n",
	       udelay_calls, dev_warn_calls);

	seed_halted();
	dwc.current_dr_role = DWC3_GCTL_PRTCAP_HOST;
	reg_dctl = DWC3_DCTL_RUN_STOP;
	CHECK(dwc3_core_soft_reset(&dwc) == 0, "B3 host role early return");
	CHECK(dctl_writes == 0 && (reg_dctl & DWC3_DCTL_RUN_STOP),
	      "B3 host role did not touch DCTL");
	printf("CASE B3 core-soft-reset-host-mode ret=0 dctl_writes=%d runstop=1\n",
	       dctl_writes);

	seed_connected();
	dwc.desired_dr_role = DWC3_GCTL_PRTCAP_DEVICE;
	dwc.requested_role = USB_ROLE_NONE;
	dwc.requested_role_pending = true;
	dwc.glue.current_role = USB_ROLE_DEVICE;
	dwc.glue_ops = &qcom_glue_ops;
	qscratch.hs = HS_OVERRIDE_BITS;
	qscratch.ss = SS_OVERRIDE_BITS;
	__dwc3_set_mode(&dwc.drd_work);
	CHECK(dwc.current_dr_role == DWC3_GCTL_PRTCAP_DEVICE, "B4 desired same keeps D");
	CHECK(dwc.glue.current_role == USB_ROLE_NONE, "B4 glue saw NONE");
	CHECK(qscratch.hs == 0 && qscratch.ss == 0, "B4 glue cleared HS/SS override");
	CHECK(gadget_exit_calls == 0 && gadget_init_calls == 0 &&
	      host_exit_calls == 0 && host_init_calls == 0, "B4 no role rebuild");
	CHECK(dctl_writes == 0 && (reg_dctl & DWC3_DCTL_RUN_STOP) &&
	      !(reg_dsts & DWC3_DSTS_DEVCTRLHLT), "B4 gadget still running");
	CHECK(!dwc.requested_role_pending, "B4 pending notification cleared");
	printf("CASE B4 setmode-d-to-d-with-requested-N current=D glue=%d scratch=%x/%x role_exits=%d+%d reinit=%d+%d dctl_writes=%d running=1\n",
	       dwc.glue.current_role, qscratch.hs, qscratch.ss,
	       gadget_exit_calls, host_exit_calls, gadget_init_calls, host_init_calls,
	       dctl_writes);

	seed_connected();
	dwc.desired_dr_role = DWC3_GCTL_PRTCAP_HOST;
	host_init_ret = -EIO;
	__dwc3_set_mode(&dwc.drd_work);
	CHECK(dwc.current_dr_role == DWC3_GCTL_PRTCAP_HOST, "B5 role set before init");
	CHECK(gadget_exit_calls == 1 && host_init_calls == 1, "B5 transition attempted");
	CHECK(msleep100_calls == 1, "B5 GCTL reset delay executed");
	printf("CASE B5 setmode-D-to-H-host-init-fail current=H gadget_exit=%d host_init=%d msleep100=%d\n",
	       gadget_exit_calls, host_init_calls, msleep100_calls);

	seed_connected();
	dwc.current_dr_role = DWC3_GCTL_PRTCAP_HOST;
	dwc.desired_dr_role = DWC3_GCTL_PRTCAP_DEVICE;
	csfrtst_timeout = true;
	gadget_init_ret = -ENOMEM;
	reg_dctl = 0;
	__dwc3_set_mode(&dwc.drd_work);
	CHECK(dwc.current_dr_role == DWC3_GCTL_PRTCAP_DEVICE, "B6 mode says D");
	CHECK(host_exit_calls == 1 && gadget_init_calls == 1 && gadget_event_setup_calls == 1,
	      "B6 D init still called");
	CHECK((reg_dctl & DWC3_DCTL_CSFTRST) && !(reg_dctl & DWC3_DCTL_RUN_STOP),
	      "B6 ignored soft reset timeout left CSFTRST");
	CHECK(udelay_calls == 1000 && dev_warn_calls == 1, "B6 reset failure logged only");
	CHECK(gadget_exit_calls == 0, "B6 no gadget_exit in new D transition");
	printf("CASE B6 setmode-H-to-D-reset+init-fail current=D host_exit=%d event_setup=%d gadget_init=%d csfrtst=1 udelay=%d warn=%d\n",
	       host_exit_calls, gadget_event_setup_calls, gadget_init_calls,
	       udelay_calls, dev_warn_calls);

	seed_connected();
	CHECK(dwc3_suspend_common(&dwc, auto_msg) == 0, "B7 suspend ret");
	CHECK(dwc.softconnect, "B7 softconnect survives suspend stop");
	CHECK(!(reg_dctl & DWC3_DCTL_RUN_STOP) && (reg_dsts & DWC3_DSTS_DEVCTRLHLT),
	      "B7 suspend halted in model");
	CHECK(!dwc.pullups_connected, "B7 suspend cached pullups false");
	CHECK(disconnect_sleepable_calls == 1 && core_exit_calls == 1,
	      "B7 suspend cleanup");
	CHECK(dwc3_resume_common(&dwc, auto_msg) == 0, "B7 resume ret");
	CHECK((reg_dctl & DWC3_DCTL_RUN_STOP) && !(reg_dsts & DWC3_DSTS_DEVCTRLHLT),
	      "B7 resume restarted gadget");
	CHECK(dwc.pullups_connected && gadget_event_setup_calls == 1,
	      "B7 resume setup done");
	CHECK(core_init_resume_calls == 1 && sync_irq_calls == 1,
	      "B7 resume core init/sync");
	printf("CASE B7 auto-suspend-resume ret=0 suspend_softconnect=1 suspend_runstop=0 resume_runstop=1 resume_hlt=0 event_setup=%d core_exit=%d core_init_resume=%d sync_irq=%d\n",
	       gadget_event_setup_calls, core_exit_calls, core_init_resume_calls,
	       sync_irq_calls);

	seed_connected();
	hlt_mode = HLT_OFF_TIMEOUT;
	CHECK(dwc3_gadget_suspend(&dwc) == -EAGAIN, "B8 suspend stop timeout ret");
	CHECK((reg_dctl & DWC3_DCTL_RUN_STOP) && !(reg_dsts & DWC3_DSTS_DEVCTRLHLT),
	      "B8 reconnect turned RUN_STOP back on");
	CHECK(dwc.pullups_connected && dwc.softconnect, "B8 reconnect caches");
	CHECK(disconnect_sleepable_calls == 0, "B8 no sleepable disconnect reached");
	printf("CASE B8 gadget-suspend-stop-timeout ret=-EAGAIN runstop=1 hlt=0 pullups=1 softconnect=1 disconnect_sleepable=%d event_setup=%d\n",
	       disconnect_sleepable_calls, gadget_event_setup_calls);

	seed_connected();
	hlt_mode = HLT_OFF_TIMEOUT;
	csfrtst_timeout = true;
	CHECK(dwc3_gadget_suspend(&dwc) == -EAGAIN, "B9 partial reconnect failure ret");
	CHECK((reg_dctl & DWC3_DCTL_CSFTRST) && !(reg_dctl & DWC3_DCTL_RUN_STOP),
	      "B9 failed reconnect left reset stuck");
	CHECK(!(reg_dsts & DWC3_DSTS_DEVCTRLHLT) && !dwc.pullups_connected,
	      "B9 HLT not set and pullups false");
	CHECK(gadget_event_setup_calls == 0 && disconnect_sleepable_calls == 0,
	      "B9 failed reconnect skipped setup");
	printf("CASE B9 gadget-suspend-stop-timeout+reconnect-reset-timeout ret=-EAGAIN runstop=0 hlt=0 pullups=0 csfrtst=1 event_setup=%d warn=%d udelay=%d\n",
	       gadget_event_setup_calls, dev_warn_calls, udelay_calls);

	seed_disconnected_bound();
	dwc.softconnect = true;
	dwc.pullups_connected = false;
	csfrtst_timeout = true;
	core_init_resume_ret = 0;
	CHECK(dwc3_resume_common(&dwc, auto_msg) == 0, "B10 resume return ignores gadget error");
	CHECK(core_init_resume_calls == 1 && gadget_event_setup_calls == 0,
	      "B10 gadget resume failed before setup");
	CHECK((reg_dctl & DWC3_DCTL_CSFTRST) && !dwc.pullups_connected,
	      "B10 reset failure not propagated");
	printf("CASE B10 resume-common-connect-fail ret=0 core_init_resume=%d event_setup=%d csfrtst=1 pullups=0 warn=%d udelay=%d\n",
	       core_init_resume_calls, gadget_event_setup_calls, dev_warn_calls,
	       udelay_calls);

	seed_halted();
	dwc.softconnect = true;
	dwc.gadget_driver = &gdrv;
	dwc.err_state = DWC3_ERR_RECOVERY;
	dwc3_err_recovery_work(&dwc.err_recovery_work);
	CHECK(dwc.err_recovery_count == 1 && dwc.err_state == DWC3_ERR_NONE,
	      "B11 recovery count/state");
	CHECK((reg_dctl & DWC3_DCTL_RUN_STOP) && !(reg_dsts & DWC3_DSTS_DEVCTRLHLT),
	      "B11 recovery restarted gadget");
	CHECK(dwc.pullups_connected && disconnect_sleepable_calls == 1 &&
	      gadget_event_setup_calls == 1 && sync_irq_calls == 1,
	      "B11 recovery reconnect calls");
	printf("CASE B11 err-recovery-from-halted count=%u state=%d runstop=1 hlt=0 pullups=1 softconnect=1 event_setup=%d disconnect_sleepable=%d sync_irq=%d\n",
	       dwc.err_recovery_count, dwc.err_state, gadget_event_setup_calls,
	       disconnect_sleepable_calls, sync_irq_calls);

	seed_halted();
	dwc.softconnect = true;
	dwc.gadget_driver = &gdrv;
	dwc.err_state = DWC3_ERR_RECOVERY;
	dwc.err_recovery_count = DWC3_ERR_RECOVERY_MAX;
	dwc3_err_recovery_work(&dwc.err_recovery_work);
	CHECK(dwc.err_state == DWC3_ERR_UNRECOVERABLE, "B12 cap enters unrecoverable");
	CHECK(!(reg_dctl & DWC3_DCTL_RUN_STOP) && (reg_dsts & DWC3_DSTS_DEVCTRLHLT),
	      "B12 cap did not restart");
	CHECK(gadget_event_setup_calls == 0 && dwc.err_recovery_count == 4,
	      "B12 no reconnect after cap");
	printf("CASE B12 err-recovery-over-cap count=%u state=%d runstop=0 hlt=1 event_setup=%d disconnect_sleepable=%d\n",
	       dwc.err_recovery_count, dwc.err_state, gadget_event_setup_calls,
	       disconnect_sleepable_calls);

	seed_halted();
	dwc.softconnect = false;
	dwc.gadget_driver = &gdrv;
	dwc.err_state = DWC3_ERR_RECOVERY;
	dwc3_err_recovery_work(&dwc.err_recovery_work);
	CHECK(dwc.err_state == DWC3_ERR_NONE && !(reg_dctl & DWC3_DCTL_RUN_STOP),
	      "B13 softconnect false skips reconnect");
	CHECK(gadget_event_setup_calls == 0 && disconnect_sleepable_calls == 1,
	      "B13 recovery completed without start");
	printf("CASE B13 err-recovery-softconnect-false state=%d runstop=0 hlt=1 event_setup=%d disconnect_sleepable=%d\n",
	       dwc.err_state, gadget_event_setup_calls, disconnect_sleepable_calls);

	seed_connected();
	CHECK(usb_gadget_disconnect_locked(&gadget) == 0, "B14 normal disconnect");
	gadget_event_setup_calls = 0;
	CHECK(dwc3_gadget_resume(&dwc) == 0, "B14 resume after normal disconnect ret");
	CHECK(!(reg_dctl & DWC3_DCTL_RUN_STOP) && (reg_dsts & DWC3_DSTS_DEVCTRLHLT),
	      "B14 resume keeps halted while softconnect false");
	CHECK(gadget_event_setup_calls == 0, "B14 no reconnect");
	printf("CASE B14 resume-after-normal-disconnect ret=0 runstop=0 hlt=1 softconnect=0 event_setup=%d\n",
	       gadget_event_setup_calls);

	/* C. UDC reentry paths. */
	seed_connected();
	CHECK(usb_gadget_deactivate(&gadget) == 0, "C1 deactivate ret");
	CHECK(gadget.deactivated && gadget.connected, "C1 deactivate remembers connected");
	CHECK(!(reg_dctl & DWC3_DCTL_RUN_STOP) && (reg_dsts & DWC3_DSTS_DEVCTRLHLT) &&
	      !dwc.pullups_connected && test_disconnect_calls == 1,
	      "C1 deactivate did disconnect hardware once");
	CHECK(usb_gadget_activate(&gadget) == 0, "C1 activate ret");
	CHECK(!gadget.deactivated && gadget.connected, "C1 activate connected");
	CHECK((reg_dctl & DWC3_DCTL_RUN_STOP) && !(reg_dsts & DWC3_DSTS_DEVCTRLHLT) &&
	      dwc.pullups_connected && gadget_event_setup_calls == 1,
	      "C1 activate restarted gadget");
	printf("CASE C1 deactivate-activate deactivate_runstop=0 activate_runstop=1 activate_hlt=0 driver_disconnect=%d event_setup=%d\n",
	       test_disconnect_calls, gadget_event_setup_calls);

	seed_halted();
	udc.started = true;
	udc.allow_connect = true;
	udc.vbus = true;
	gadget.deactivated = true;
	gadget.connected = false;
	dwc.softconnect = false;
	CHECK(usb_gadget_connect_locked(&gadget) == 0, "C2 deferred connect ret");
	CHECK(gadget.connected && dctl_writes == 0 && !(reg_dctl & DWC3_DCTL_RUN_STOP),
	      "C2 pending connect stored without hardware");
	CHECK(usb_gadget_activate(&gadget) == 0, "C2 activate ret");
	CHECK((reg_dctl & DWC3_DCTL_RUN_STOP) && !(reg_dsts & DWC3_DSTS_DEVCTRLHLT),
	      "C2 activate consumed pending connect");
	printf("CASE C2 deferred-connect-then-activate deferred_dctl_writes=1 activate_runstop=1 activate_hlt=0 event_setup=%d\n",
	       gadget_event_setup_calls);

	seed_halted();
	udc.started = true;
	udc.allow_connect = true;
	udc.vbus = false;
	gadget.connected = false;
	dwc.gadget_driver = &gdrv;
	usb_udc_vbus_handler(&gadget, true);
	CHECK(vbus_schedule_calls == 1 && udc.vbus && dctl_writes == 0 &&
	      !(reg_dctl & DWC3_DCTL_RUN_STOP), "C3 vbus handler schedules work only");
	vbus_event_work(&udc.vbus_work);
	CHECK((reg_dctl & DWC3_DCTL_RUN_STOP) && !(reg_dsts & DWC3_DSTS_DEVCTRLHLT) &&
	      dwc.pullups_connected && gadget.connected,
	      "C3 vbus work connected gadget");
	printf("CASE C3 vbus-event-reconnect scheduled=%d runstop=1 hlt=0 connected=1 event_setup=%d\n",
	       vbus_schedule_calls, gadget_event_setup_calls);

	seed_halted();
	gadget.dev.driver = &gdrv.driver;
	udc.vbus = true;
	CHECK(gadget_bind_driver(&gadget.dev) == 0, "C4 bind ret");
	CHECK(gdrv.is_bound && udc.driver == &gdrv && udc.started && udc.allow_connect,
	      "C4 bind state");
	CHECK((reg_dctl & DWC3_DCTL_RUN_STOP) && !(reg_dsts & DWC3_DSTS_DEVCTRLHLT) &&
	      dwc.pullups_connected && gadget.connected && test_bind_calls == 1,
	      "C4 bind auto-connected");
	CHECK(dwc.gadget_driver == &gdrv && irq_request_calls == 1 && uevent_calls == 1,
	      "C4 bind started UDC and notified");
	printf("CASE C4 bind-autoconnect ret=0 started=1 allow=1 runstop=1 hlt=0 connected=1 bind_cb=%d irq_req=%d event_setup=%d uevent=%d\n",
	       test_bind_calls, irq_request_calls, gadget_event_setup_calls, uevent_calls);

	seed_halted();
	hlt_mode = HLT_START_TIMEOUT;
	gadget.dev.driver = &gdrv.driver;
	udc.vbus = true;
	CHECK(gadget_bind_driver(&gadget.dev) == -ETIMEDOUT, "C5 bind timeout ret");
	CHECK(!udc.started && !udc.allow_connect && !gdrv.is_bound && udc.driver == NULL,
	      "C5 bind error cleanup");
	CHECK(test_bind_calls == 1 && test_unbind_calls == 1 && irq_request_calls == 1 &&
	      free_irq_calls == 1 && uevent_calls == 0,
	      "C5 cleanup callbacks");
	CHECK(dwc.pullups_connected && dwc.softconnect &&
	      (reg_dctl & DWC3_DCTL_RUN_STOP) && (reg_dsts & DWC3_DSTS_DEVCTRLHLT),
	      "C5 DWC cache stuck true with HLT set");
	CHECK(dwc.gadget_driver == NULL && !gadget.connected,
	      "C5 UDC stopped and disconnected");
	printf("CASE C5 bind-start-timeout ret=-ETIMEDOUT started=0 driver=0 bind=%d unbind=%d irq_req=%d free_irq=%d pullups=1 runstop=1 hlt=1 uevent=%d\n",
	       test_bind_calls, test_unbind_calls, irq_request_calls, free_irq_calls,
	       uevent_calls);

	/* Deliberate retry without clearing the synthetic controller/cache. */
	dctl_writes = hlt_polls = gadget_event_setup_calls = irq_request_calls = 0;
	free_irq_calls = uevent_calls = test_bind_calls = test_unbind_calls = 0;
	gadget.dev.driver = &gdrv.driver;
	udc.vbus = true;
	CHECK(gadget_bind_driver(&gadget.dev) == 0, "C6 rebind ret");
	CHECK(gadget.connected && udc.started && udc.allow_connect && gdrv.is_bound,
	      "C6 rebind accepted");
	CHECK(dctl_writes == 0 && hlt_polls == 0 && gadget_event_setup_calls == 0,
	      "C6 rebind skipped hardware due stale pullups cache");
	CHECK((reg_dsts & DWC3_DSTS_DEVCTRLHLT) && (reg_dctl & DWC3_DCTL_RUN_STOP),
	      "C6 HLT still set after bind success");
	CHECK(test_bind_calls == 1 && test_unbind_calls == 0 && irq_request_calls == 1 &&
	      uevent_calls == 1, "C6 bind callbacks");
	printf("CASE C6 rebind-after-timeout ret=0 connected=1 dctl_writes=%d hlt_polls=%d event_setup=%d runstop=1 hlt=1 bind=%d unbind=%d uevent=%d\n",
	       dctl_writes, hlt_polls, gadget_event_setup_calls, test_bind_calls,
	       test_unbind_calls, uevent_calls);

	seed_connected();
	gadget.dev.driver = &gdrv.driver;
	gadget_unbind_driver(&gadget.dev);
	CHECK(!udc.started && !udc.allow_connect && !gdrv.is_bound && udc.driver == NULL &&
	      dwc.gadget_driver == NULL, "C7 unbind state cleared");
	CHECK(!(reg_dctl & DWC3_DCTL_RUN_STOP) && (reg_dsts & DWC3_DSTS_DEVCTRLHLT) &&
	      dwc.pullups_connected == false && dwc.softconnect == false,
	      "C7 unbind stopped hardware");
	CHECK(test_disconnect_calls == 1 && test_unbind_calls == 1 &&
	      free_irq_calls == 1 && cancel_work_calls == 1 && uevent_calls == 1,
	      "C7 unbind sequence");
	printf("CASE C7 unbind-normal started=0 allow=0 driver=0 disconnect_cb=%d unbind_cb=%d free_irq=%d runstop=0 hlt=1 pullups=0\n",
	       test_disconnect_calls, test_unbind_calls, free_irq_calls);

	seed_connected();
	hlt_mode = HLT_OFF_TIMEOUT;
	gadget.dev.driver = &gdrv.driver;
	gadget_unbind_driver(&gadget.dev);
	CHECK(!udc.started && udc.driver == NULL && dwc.gadget_driver == NULL &&
	      !gdrv.is_bound, "C8 unbind cleared driver despite timeout");
	CHECK(test_disconnect_calls == 1 && test_unbind_calls == 1 && free_irq_calls == 1 &&
	      cancel_work_calls == 1, "C8 unbind continued after failed disconnect");
	CHECK(!(reg_dctl & DWC3_DCTL_RUN_STOP) && !(reg_dsts & DWC3_DSTS_DEVCTRLHLT) &&
	      gadget.connected == true, "C8 HLT unconfirmed and UDC connected bit stale");
	printf("CASE C8 unbind-disconnect-timeout started=0 driver=0 disconnect_cb=%d unbind_cb=%d runstop=0 hlt=0 connected_bit=%d\n",
	       test_disconnect_calls, test_unbind_calls, gadget.connected);

	seed_connected();
	{
		ssize_t r = soft_connect_store(&udc.dev, &dummy_attr, "disconnect", 10);
		CHECK(r == 10, "C9 sysfs disconnect return");
		CHECK(!udc.started && udc.driver == &gdrv && dwc.gadget_driver == NULL,
		      "C9 sysfs disconnect stopped UDC but kept driver");
		CHECK(!(reg_dctl & DWC3_DCTL_RUN_STOP) && (reg_dsts & DWC3_DSTS_DEVCTRLHLT),
		      "C9 sysfs disconnect halted");
		irq_request_calls = free_irq_calls = gadget_event_setup_calls = 0;
		r = soft_connect_store(&udc.dev, &dummy_attr, "connect", 8);
		CHECK(r == 8, "C9 sysfs connect return");
		CHECK(udc.started && gadget.connected && dwc.gadget_driver == &gdrv,
		      "C9 sysfs connect restarted UDC");
		CHECK((reg_dctl & DWC3_DCTL_RUN_STOP) && !(reg_dsts & DWC3_DSTS_DEVCTRLHLT) &&
		      dwc.pullups_connected && gadget_event_setup_calls == 1 &&
		      irq_request_calls == 1, "C9 sysfs connect restarted hardware");
		printf("CASE C9 sysfs-disconnect-connect disconnect_ret=10 connect_ret=8 started=1 driver_kept=1 irq_req=%d event_setup=%d runstop=1 hlt=0\n",
		       irq_request_calls, gadget_event_setup_calls);
	}

	seed_halted();
	udc.driver = &gdrv;
	gdrv.is_bound = true;
	request_irq_ret = -EBUSY;
	{
		ssize_t r = soft_connect_store(&udc.dev, &dummy_attr, "connect", 8);
		CHECK(r == 8, "C10 sysfs connect returns success on start failure");
		CHECK(!udc.started && dwc.gadget_driver == NULL &&
		      gadget.connected == true, "C10 pending connect stored after start failure");
		CHECK(!(reg_dctl & DWC3_DCTL_RUN_STOP) && (reg_dsts & DWC3_DSTS_DEVCTRLHLT) &&
		      !dwc.pullups_connected && dctl_writes == 0 && gadget_event_setup_calls == 0,
		      "C10 no hardware start");
		printf("CASE C10 sysfs-connect-start-failure ret=8 started=0 connected_bit=%d irq_req=%d runstop=0 hlt=1 dctl_writes=%d\n",
		       gadget.connected, irq_request_calls, dctl_writes);
	}

	seed_connected();
	hlt_mode = HLT_OFF_TIMEOUT;
	{
		ssize_t r = soft_connect_store(&udc.dev, &dummy_attr, "disconnect", 10);
		CHECK(r == 10, "C11 sysfs disconnect timeout returns success");
		CHECK(!udc.started && udc.driver == &gdrv && dwc.gadget_driver == NULL &&
		      free_irq_calls == 1, "C11 UDC stopped although no halt confirmation");
		CHECK(!(reg_dctl & DWC3_DCTL_RUN_STOP) && !(reg_dsts & DWC3_DSTS_DEVCTRLHLT) &&
		      gadget.connected == true, "C11 HLT unconfirmed");
		printf("CASE C11 sysfs-disconnect-timeout ret=10 started=0 driver=0 driver_disconnect=%d runstop=0 hlt=0 connected_bit=%d\n",
		       test_disconnect_calls, gadget.connected);
	}

	/* D. QCOM glue register notifier. */
	seed_halted();
	qscratch.hs = HS_OVERRIDE_BITS;
	qscratch.ss = SS_OVERRIDE_BITS;
	dwc3_qcom_run_stop_notifier(&dwc, false);
	CHECK(qscratch.hs == HS_OVERRIDE_BITS && qscratch.ss == SS_OVERRIDE_BITS &&
	      qcom_writes == 0 && qcom_pm_get_calls == 0 && qcom_mark_busy_calls == 0,
	      "D1 stop notifier is a no-op");
	printf("CASE D1 qcom-runstop-false writes=%d hs=%x ss=%x pm_get=%d\n",
	       qcom_writes, qscratch.hs, qscratch.ss, qcom_pm_get_calls);

	seed_halted();
	dwc3_qcom_run_stop_notifier(&dwc, true);
	CHECK(qscratch.hs == HS_OVERRIDE_BITS && qscratch.ss == SS_OVERRIDE_BITS &&
	      dwc.glue.current_role == USB_ROLE_DEVICE && qcom_writes == 2 &&
	      qcom_mark_busy_calls == 1, "D2 start notifier enables HS/SS override");
	printf("CASE D2 qcom-runstop-true writes=%d hs=%x ss=%x role=%d mark_busy=%d\n",
	       qcom_writes, qscratch.hs, qscratch.ss, dwc.glue.current_role,
	       qcom_mark_busy_calls);

	seed_halted();
	hlt_mode = HLT_START_TIMEOUT;
	dwc.glue_ops = &qcom_glue_ops;
	dwc.glue.current_role = USB_ROLE_DEVICE;
	CHECK(dwc3_gadget_run_stop(&dwc, 1) == -ETIMEDOUT, "D3 start timeout ret");
	CHECK(qscratch.hs == HS_OVERRIDE_BITS && qscratch.ss == SS_OVERRIDE_BITS &&
	      dwc.pullups_connected && (reg_dsts & DWC3_DSTS_DEVCTRLHLT),
	      "D3 override left enabled after failed start");
	printf("CASE D3 runstop-start-timeout-with-glue ret=-ETIMEDOUT hs=%x ss=%x pullups=1 hlt=1\n",
	       qscratch.hs, qscratch.ss);

	{
		struct {
			enum usb_role from, to;
			u32 init_hs, init_ss, exp_hs, exp_ss;
			enum usb_role exp_role;
			int exp_pm;
		} rows[] = {
			{ USB_ROLE_DEVICE, USB_ROLE_NONE, HS_OVERRIDE_BITS, SS_OVERRIDE_BITS, 0, 0, USB_ROLE_NONE, 1 },
			{ USB_ROLE_DEVICE, USB_ROLE_HOST, HS_OVERRIDE_BITS, SS_OVERRIDE_BITS, 0, 0, USB_ROLE_HOST, 1 },
			{ USB_ROLE_HOST, USB_ROLE_NONE, 0, 0, HS_OVERRIDE_BITS, SS_OVERRIDE_BITS, USB_ROLE_NONE, 1 },
			{ USB_ROLE_NONE, USB_ROLE_DEVICE, 0, 0, HS_OVERRIDE_BITS, SS_OVERRIDE_BITS, USB_ROLE_DEVICE, 1 },
			{ USB_ROLE_NONE, USB_ROLE_HOST, 0, 0, HS_OVERRIDE_BITS, SS_OVERRIDE_BITS, USB_ROLE_HOST, 1 },
			{ USB_ROLE_HOST, USB_ROLE_HOST, 0, 0, 0, 0, USB_ROLE_HOST, 0 },
			{ USB_ROLE_DEVICE, USB_ROLE_DEVICE, HS_OVERRIDE_BITS, SS_OVERRIDE_BITS,
			  HS_OVERRIDE_BITS, SS_OVERRIDE_BITS, USB_ROLE_DEVICE, 0 },
		};
		for (unsigned int i = 0; i < sizeof(rows) / sizeof(rows[0]); i++) {
			char label[64];
			seed_halted();
			dwc.glue.current_role = rows[i].from;
			qscratch.hs = rows[i].init_hs;
			qscratch.ss = rows[i].init_ss;
			dwc3_qcom_set_role_notifier(&dwc, rows[i].to);
			snprintf(label, sizeof(label), "D4 row %u", i);
			CHECK(dwc.glue.current_role == rows[i].exp_role, label);
			CHECK(qscratch.hs == rows[i].exp_hs && qscratch.ss == rows[i].exp_ss, label);
			CHECK(qcom_pm_get_calls == rows[i].exp_pm, label);
			printf("CASE D4.%u qcom-role %d->%d hs=%x ss=%x role=%d pm_get=%d\n",
			       i, rows[i].from, rows[i].to, qscratch.hs, qscratch.ss,
			       dwc.glue.current_role, qcom_pm_get_calls);
		}
	}

	seed_halted();
	dwc.glue.current_role = USB_ROLE_DEVICE;
	qscratch.hs = HS_OVERRIDE_BITS;
	qscratch.ss = SS_OVERRIDE_BITS;
	qcom_pm_ret = -EIO;
	dwc3_qcom_set_role_notifier(&dwc, USB_ROLE_NONE);
	CHECK(qscratch.hs == HS_OVERRIDE_BITS && qscratch.ss == SS_OVERRIDE_BITS &&
	      dwc.glue.current_role == USB_ROLE_DEVICE && qcom_pm_get_calls == 1 &&
	      qcom_pm_put_calls == 0, "D5 PM failure leaves override and role untouched");
	printf("CASE D5 qcom-role-pm-fail hs=%x ss=%x role=%d pm_get=%d pm_put=%d\n",
	       qscratch.hs, qscratch.ss, dwc.glue.current_role,
	       qcom_pm_get_calls, qcom_pm_put_calls);

	printf("SUMMARY failures=%d\n", failures);
	return failures ? 1 : 0;
}
