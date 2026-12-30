// SPDX-License-Identifier: GPL-2.0-only
/* S1 lab-patch fixture: same explicit stubs as the baseline. No actual IRQs,
 * PM, competing tasks or controller. Count all attempted RS=1 writes; the
 * extra defensive io.h mask is deliberately absent from this model.
 */
#define CONFIG_USB_DWC3_H2_LAB 1
#include <stdint.h>
#include <stdbool.h>
typedef uint64_t u64;
typedef uint64_t atomic64_t;
#define ATOMIC64_INIT(x) (x)
#define atomic64_inc_return(p) (++*(p))
#define READ_ONCE(x) (x)
#define WRITE_ONCE(x, v) ((x) = (v))
#define list_empty(p) (!*(p))
#define DWC3_DEVTEN 0x190U
#define DWC3_DALEPENA 0x194U
#define DWC3_GEVNTCOUNT_MASK 0xfffc
#define DWC3_EVENT_PENDING BIT(0)
#define DWC3_EP_ENABLED BIT(0)
#define DWC3_EP_TRANSFER_STARTED BIT(3)
#define DWC3_EP_END_TRANSFER_PENDING BIT(4)
#define DWC3_EP_DELAY_STOP BIT(13)
static struct task_struct { int unused; } task;
#define current (&task)
#define in_task() true
#define mutex_trylock(p) (!(p)->unused)
#define device_trylock(p) (!device_busy)
#define queue_work(wq, w) schedule_work(w)
#define pm_runtime_get_if_active(d) (pin_calls++, pin_ret)
static int pin_calls, pin_ret, rs_writes, event_setup_ret, reg_devten, reg_dalepena;
static bool device_busy, inject_role_on_start;
#define main unused_baseline_main
#include "hs-mux-h2-dd-interface.c"
#undef main

static const u64 owner = 93;
static int cases;

static void ready(void)
{
	seed_connected();
	dwc.role_sw = true;
	dwc.desired_dr_role = DWC3_GCTL_PRTCAP_DEVICE;
	dwc.requested_role = USB_ROLE_DEVICE;
	pin_ret = 1;
	pin_calls = rs_writes = event_setup_ret = reg_devten = reg_dalepena = 0;
	device_busy = inject_role_on_start = false;
}

static int cmd(const char *name)
{
	return dwc3_h2_command(&dwc, name, owner, dwc.h2_generation);
}

static void held(void)
{
	ready();
	CHECK(!cmd("prepare") && dwc.h2_generation && dwc.h2_owner == owner, "prepare");
	CHECK(!cmd("check") && dwc.h2_state == DWC3_H2_HELD, "held");
	CHECK(test_disconnect_calls == 1 && udc.h2_held && !gadget.connected, "function off");
	CHECK(!(reg_dctl & DWC3_DCTL_RUN_STOP) && (reg_dsts & DWC3_DSTS_DEVCTRLHLT), "RS=0 HLT=1");
	CHECK(!rs_writes && sync_irq_calls >= 3 && pm_get_calls + pin_calls == pm_put_calls + 1,
	      "no early RS, IRQ sync and pinned PM");
}

#define CASE(label, expr) do { \
	bool ok = !!(expr); \
	printf("CASE %s %s state=%d RS_writes=%d hlt_reads=%d\n", label, ok ? "PASS" : "FAIL", \
	       dwc.h2_state, rs_writes, hlt_polls); \
	CHECK(ok, label); cases++; \
} while (0)
#define DENY(label, op) do { held(); CASE(label, (op) == -EBUSY && !rs_writes && udc.h2_held); } while (0)
#define DRAIN(label, fault) do { ready(); fault; CASE(label, cmd("prepare") < 0 && \
	dwc.h2_state == DWC3_H2_FENCED && cmd("release") < 0 && !rs_writes); } while (0)
#define START_FAIL(label, fault) do { held(); fault; CASE(label, cmd("release") < 0 && \
	dwc.h2_state == DWC3_H2_FENCED && !gadget.connected && !dwc.pullups_connected && \
	!dwc.softconnect && udc.h2_held && !rs_writes && usb_gadget_connect_locked(&gadget) < 0); } while (0)

#ifdef H2_STRESS
static int __attribute__((unused)) baseline_held_cases(void)
#else
int main(void)
#endif
{
	pm_message_t rpm = { .event = 1 }, sleep = { .event = 2 };
	u64 gen;
	int before;

	held();
	gen = dwc.h2_generation;
	CASE("release", !cmd("release") && dwc.h2_state == DWC3_H2_IDLE && !udc.h2_held &&
	     gadget.connected && dwc.pullups_connected && rs_writes == 1 &&
	     !(reg_dsts & DWC3_DSTS_DEVCTRLHLT) && pin_calls + pm_get_calls == pm_put_calls);
	CASE("replay-release", cmd("release") == -ESTALE && rs_writes == 1);
	held();
	CASE("old-generation", dwc3_h2_command(&dwc, "release", owner, gen) == -ESTALE && !rs_writes);
	CASE("other-owner", dwc3_h2_command(&dwc, "release", owner + 1, dwc.h2_generation) == -ESTALE && !rs_writes);
	CASE("repeat-prepare", cmd("prepare") == -EBUSY && !rs_writes && pin_calls == 1);
	CASE("drop-no-start", !cmd("drop") && !rs_writes && !udc.h2_held && !gadget.connected &&
	     pin_calls + pm_get_calls == pm_put_calls);
	ready();
	pin_ret = 0;
	CASE("suspended-refused", cmd("prepare") == -EHOSTDOWN && !dctl_reads && !udc.h2_held);
	ready();
	pin_ret = -EIO;
	CASE("pm-error", cmd("prepare") == -EIO && !dctl_reads && !pm_put_calls);
	ready();
	dwc.current_dr_role = DWC3_GCTL_PRTCAP_HOST;
	CASE("host-refused", cmd("prepare") < 0 && !pin_calls);
	ready();
	dwc.requested_role_pending = true;
	CASE("pending-role", cmd("prepare") == -EBUSY && !dctl_writes && pm_put_calls == 1);
	ready();
	dwc.connect_mutex.unused = 1;
	CASE("recovery-in-flight", cmd("prepare") == -EBUSY && !dctl_writes);
	ready();
	device_busy = true;
	CASE("unbind-in-flight", cmd("prepare") == -EBUSY && !pin_calls);
	ready();
	gadget.deactivated = true;
	CASE("disabled", cmd("prepare") == -EBUSY && !dctl_writes);
	ready();
	gadget.connected = false;
	CASE("unconnected", cmd("prepare") == -EBUSY && !dctl_writes);
	ready();
	hlt_mode = HLT_OFF_TIMEOUT;
	CASE("stop-timeout", cmd("prepare") == -ETIMEDOUT && dwc.h2_state == DWC3_H2_FENCED && !rs_writes);
	before = hlt_polls;
	CASE("retry-fresh-hlt", cmd("check") < 0 && hlt_polls > before && !rs_writes);
	reg_dsts |= DWC3_DSTS_DEVCTRLHLT;
	CASE("late-hlt-still-fenced", cmd("check") < 0 && cmd("release") < 0 && !rs_writes);
	DRAIN("ep0-timeout", dwc.ep0state = EP0_DATA_PHASE; ep0_wait_ret = 0);
	DRAIN("pending-ep", ep3.pending_list = 1);
	DRAIN("started-ep", ep2.started_list = 1);
	DRAIN("cancelled-ep", ep1.cancelled_list = 1);
	DRAIN("end-transfer", ep3.flags |= DWC3_EP_END_TRANSFER_PENDING);
	DRAIN("event-count", reg_gevcnt = 4);
	DRAIN("pending-irq", dwc.pending_events = true);
	DRAIN("cached-event", evbuf.flags = DWC3_EVENT_PENDING);
	DRAIN("devten", reg_devten = 1);
	DRAIN("dalepena", reg_dalepena = 1);
	DENY("sysfs-connect", soft_connect_store(&udc.dev, &dummy_attr, "connect", 7));
	DENY("sysfs-disconnect", soft_connect_store(&udc.dev, &dummy_attr, "disconnect", 10));
	DENY("connect-locked", usb_gadget_connect_locked(&gadget));
	DENY("activate", usb_gadget_activate(&gadget));
	DENY("udc-start", dwc3_gadget_start(&gadget, &gdrv));
	DENY("pullup", dwc3_gadget_pullup(&gadget, 1));
	DENY("soft-connect", dwc3_gadget_soft_connect(&dwc));
	DENY("run-stop", dwc3_gadget_run_stop(&dwc, true));
	DENY("rpm-suspend", dwc3_suspend_common(&dwc, rpm));
	DENY("system-suspend", dwc3_suspend_common(&dwc, sleep));
	DENY("rpm-resume", dwc3_resume_common(&dwc, rpm));
	DENY("system-resume", dwc3_resume_common(&dwc, sleep));
	held();
	dwc.softconnect = true;
	CASE("resume-with-intent", dwc3_gadget_resume(&dwc) == -EBUSY && !rs_writes);
	dwc.err_state = DWC3_ERR_RECOVERY;
	dwc3_err_recovery_work(&dwc.err_recovery_work);
	CASE("recovery-work", !rs_writes && cmd("release") < 0 && dwc.h2_state == DWC3_H2_FENCED);
	held();
	usb_udc_vbus_handler(&gadget, true);
	vbus_event_work(&udc.vbus_work);
	CASE("vbus-on", vbus_schedule_calls == 1 && !rs_writes && !gadget.connected);
	usb_udc_vbus_handler(&gadget, false);
	vbus_event_work(&udc.vbus_work);
	CASE("vbus-off-revokes", cmd("release") < 0 && !rs_writes);
	held();
	gadget.dev.driver = &gdrv.driver;
	gadget_unbind_driver(&gadget.dev);
	CASE("unbind-rebind", gadget_bind_driver(&gadget.dev) == -EBUSY && !udc.driver &&
	     !test_bind_calls && !rs_writes && !cmd("drop") && !rs_writes);
	CASE("fresh-bind-after-drop", !gadget_bind_driver(&gadget.dev) && rs_writes == 1);
	held();
	CASE("role-change", dwc3_set_role(&dwc, DWC3_GCTL_PRTCAP_HOST, USB_ROLE_HOST) == -EBUSY &&
	     !dwc.drd_work.pending && cmd("release") < 0 && !rs_writes);
	held();
	dwc.desired_dr_role = DWC3_GCTL_PRTCAP_HOST;
	__dwc3_set_mode(&dwc.drd_work);
	CASE("late-worker", !host_init_calls && !gadget_exit_calls && !rs_writes);
	CASE("direct-mode", dwc3_set_mode(&dwc, DWC3_GCTL_PRTCAP_HOST) == -EBUSY && !rs_writes);
	held();
	reg_dsts = 0;
	CASE("lost-hlt", cmd("release") < 0 && !rs_writes && dwc.h2_state == DWC3_H2_FENCED);
	START_FAIL("event-setup", event_setup_ret = -EIO);
	START_FAIL("start-config", start_config_ret = -EIO);
	START_FAIL("ep0-enable", ep_enable_ret0 = -EIO);
	START_FAIL("ep1-enable", ep_enable_ret1 = -EIO);
	START_FAIL("reset-timeout", csfrtst_timeout = true);
	START_FAIL("pm-resume-shortcut", model_pm_get_ret = 0);
	held();
	hlt_mode = HLT_START_TIMEOUT;
	CASE("start-hlt-timeout", cmd("release") == -ETIMEDOUT && rs_writes == 1 &&
	     !(reg_dctl & DWC3_DCTL_RUN_STOP) && !dwc.pullups_connected && !gadget.connected &&
	     dwc.h2_state == DWC3_H2_FENCED && cmd("release") < 0 && rs_writes == 1);
	held();
	inject_role_on_start = true;
	CASE("role-during-start", cmd("release") < 0 && rs_writes == 1 && !gadget.connected &&
	     !(reg_dctl & DWC3_DCTL_RUN_STOP) && dwc.h2_state == DWC3_H2_FENCED);
	printf("SUMMARY cases=%d failures=%d\n", cases, failures);
	return !!failures;
}

#ifdef H2_STRESS
#include "hs-mux-h2-stress.c"
#endif
