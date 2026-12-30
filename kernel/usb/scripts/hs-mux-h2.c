// SPDX-License-Identifier: GPL-2.0-only
/* Single-thread schedule witnesses, not a USB/PHY or workqueue emulator. */
#include <assert.h>
#include <errno.h>
#include <stdbool.h>
#include <stdio.h>
#include "role.inc"

#define N USB_ROLE_NONE
#define H USB_ROLE_HOST
#define D USB_ROLE_DEVICE
#define USB_DR_MODE_OTG 3
#define USB_DR_MODE_HOST H
/* Synthetic mode IDs. Only equality and != 0 matter in this test. */
#define DWC3_GCTL_PRTCAP_HOST H
#define DWC3_GCTL_PRTCAP_DEVICE D
#define DWC3_GCTL_PRTCAP_OTG USB_DR_MODE_OTG
#define DWC3_OTG_ROLE_IDLE 0
#define DWC3_IP_IS(...) 0
#define DWC3_VER_IS_PRIOR(...) 0
#define DWC3_GCTL 0
#define DWC3_GUCTL3 0
#define DWC3_GCTL_CORESOFTRESET 1
#define DWC3_GUCTL3_SPLITDISABLE 1
#define PHY_MODE_USB_HOST H
#define PHY_MODE_USB_DEVICE D

typedef unsigned int u32;
struct mutex { int unused; };
struct work_struct { bool pending; };
struct mux_control { unsigned int route; };
struct dwc3_qcom { enum usb_role current_role; bool override; };
struct dwc3 {
	struct work_struct drd_work;
	struct dwc3_qcom glue;
	u32 current_dr_role, desired_dr_role, dr_mode, role_switch_default_mode;
	enum usb_role current_otg_role, requested_role;
	bool requested_role_pending, edev, dis_split_quirk, usb2_phy;
	int desired_otg_role, num_usb2_ports, num_usb3_ports;
};
struct usb_role_switch { struct dwc3 *dwc; };
static struct dwc3 controller;
static int exits, starts, none_seen, pm_error, init_error;
static u32 mode_at_select;
static int none_at_select;
static struct mux_control line;

#define mutex_lock(...) ((void)0)
#define mutex_unlock(...) ((void)0)
#define spin_lock_irqsave(lock, flags) ((flags) = 0)
#define spin_unlock_irqrestore(lock, flags) ((void)(flags))
#define pm_runtime_get_sync(...) ((void)0)
#define pm_runtime_put_autosuspend(...) ((void)0)
#define pm_runtime_resume_and_get(...) pm_error
#define pm_runtime_mark_last_busy(...) ((void)0)
#define pm_runtime_put_sync(...) ((void)0)
#define dev_dbg(...) ((void)0)
#define dev_err(...) ((void)0)
#define to_dwc3_qcom(dwc) (&(dwc)->glue)
#define dwc3_qcom_vbus_override_enable(q, on) ((q)->override = (on))
#include "qcom.inc"

static void dwc3_pre_set_role(struct dwc3 *dwc, enum usb_role role)
{
	none_seen += role == N;
	dwc3_qcom_set_role_notifier(dwc, role);
}

/* One pending work item; snapshot only when explicitly dispatched. */
#define queue_work(wq, work) ((work)->pending = true)
#define work_to_dwc(work) (&controller)
#define dwc3_host_exit(dwc) (++exits)
#define dwc3_gadget_exit(dwc) (++exits)
#define dwc3_host_init(dwc) (++starts, init_error)
#define dwc3_gadget_init(dwc) (++starts, init_error)
#define dwc3_set_prtcap(dwc, mode, ignored) ((dwc)->current_dr_role = (mode))
#define dwc3_event_buffers_cleanup(...) ((void)0)
#define dwc3_event_buffers_setup(...) ((void)0)
#define dwc3_otg_update(...) ((void)0)
#define dwc3_otg_init(...) ((void)0)
#define dwc3_otg_exit(...) ((void)0)
#define dwc3_readl(...) 0U
#define dwc3_writel(dwc, addr, val) ((void)(val))
#define msleep(...) ((void)0)
#define phy_set_mode(...) ((void)0)
#define otg_set_vbus(...) ((void)0)
#define dwc3_core_soft_reset(...) ((void)0)
#define usb_role_switch_get_drvdata(sw) ((sw)->dwc)
#include "core.inc"
#include "drd.inc"

static void dispatch(void)
{
	assert(controller.drd_work.pending);
	controller.drd_work.pending = false;
	__dwc3_set_mode(&controller.drd_work);
}

static int mux_control_select(struct mux_control *mux, unsigned int state)
{
	mode_at_select = controller.current_dr_role;
	none_at_select = none_seen;
	mux->route = state;
	return 0;
}

#define mux_control_deselect(mux) 0 /* AS_IS */
#define usb_role_switch_set_role dwc3_usb_role_switch_set
#include "mux.inc"

static struct usb_hs_mux mux;
static struct usb_role_switch sw = { &controller };
#define request(i, role) usb_hs_mux_update(&mux.ports[i], role)

/* Seed an established role. No assumption about a real cable or pull-up. */
static void seed(unsigned int a, enum usb_role old)
{
	controller = (struct dwc3) {
		.dr_mode = USB_DR_MODE_OTG, .current_dr_role = old,
		.role_switch_default_mode = D, .glue.current_role = old,
	};
	line.route = a;
	mux = (struct usb_hs_mux) { .mux = &line, .ctrl_sw = &sw };
	for (int i = 0; i < 2; i++) {
		mux.ports[i].state = i;
		mux.ports[i].parent = &mux;
	}
	if (old == D)
		dwc3_qcom_run_stop_notifier(&controller, true);
	assert(!request(a, old));
	dispatch();
	exits = starts = none_seen = mode_at_select = 0;
	none_at_select = -1;
}

int main(void)
{
	const char *names = "NHD";
	int cases = 0;

	puts("route roles NONE_dispatch mode_at_select NONE_at_select NONE_total exits starts final_mode");
	for (int a = 0; a < 2; a++)
	for (int old = H; old <= D; old++)
	for (int next = H; next <= D; next++)
	for (int early = 0; early < 2; early++) {
		seed(a, old);
		assert(!request(a, N));
		if (early)
			dispatch();
		assert(!request(!a, next));
		assert(line.route == !a && none_at_select == early);
		assert(mode_at_select == (u32)(early ? D : old));
		dispatch();
		assert(none_seen == early && controller.current_dr_role == (u32)next);
		assert(exits == starts && exits == (early ? (old != D) + (next != D) : old != next));
		printf("%d->%d %c->%c %s %c %d %d %d %d %c\n", a, !a, names[old], names[next],
		       early ? "before-select" : "deferred", names[mode_at_select],
		       none_at_select, none_seen, exits, starts, names[controller.current_dr_role]);
		cases++;
	}
	printf("schedule witnesses: %d\n", cases);

	seed(0, D);
	assert(request(1, H) == -EBUSY);
	assert(!request(0, N));
	assert(request(1, H) == -EBUSY && line.route == 0);
	assert(!request(1, N) && !request(1, H));
	dispatch();
	assert(line.route == 1 && none_seen == 0);
	puts("overlap: EBUSY, A:N, EBUSY, B:N, B:H -> route B, zero NONE notifications to glue");

	seed(0, D);
	assert(!request(0, N));
	dispatch();
	assert(!controller.glue.override && dwc3_usb_role_switch_get(&sw) == D);
	dwc3_qcom_run_stop_notifier(&controller, true);
	assert(controller.glue.override && controller.glue.current_role == N);
	puts("D->N drained: get=D, override off; injected pre_run_stop(true): override on, glue=N");

	seed(0, D);
	pm_error = -EIO;
	assert(!request(0, N));
	dispatch();
	assert(controller.glue.current_role == D && controller.glue.override && !mux.reset_failed);
	pm_error = 0;
	puts("injected glue PM failure: set(N)=0, glue=D, reset_failed=false");

	seed(0, D);
	init_error = -EIO;
	assert(!request(0, H));
	dispatch();
	assert(starts == 1 && dwc3_usb_role_switch_get(&sw) == H);
	assert(!request(0, H));
	dispatch();
	assert(starts == 1);
	puts("injected host init failure: get=H; repeated H does not retry host_init");
	return 0;
}
