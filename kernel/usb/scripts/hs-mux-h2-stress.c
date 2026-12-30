// SPDX-License-Identifier: GPL-2.0-only
/* Included by hs-mux-h2-held.c. No wall time, actual locks or hardware. */
static void cycles(void)
{
	const int count = 1000;
	int i;

	ready();
	for (i = 0; i < count; i++) {
		u64 old = dwc.h2_generation;
		pm_message_t rpm = { .event = 1 };
		pm_message_t sleep = { .event = 2 };

		CHECK(!cmd("prepare") && dwc.h2_generation > old, "new token");
		CHECK(!cmd("check") && dwc.h2_state == DWC3_H2_HELD, "quiet");
		CHECK(dwc3_h2_command(&dwc, "release", owner, old) == -ESTALE, "old token");
		CHECK(cmd("prepare") == -EBUSY && pin_calls == i + 1, "no second pin");
		CHECK(dwc3_suspend_common(&dwc, sleep) == -EBUSY, "system suspend");
		CHECK(dwc3_resume_common(&dwc, sleep) == -EBUSY, "system resume");
		CHECK(dwc3_suspend_common(&dwc, rpm) == -EBUSY, "runtime suspend");
		CHECK(dwc3_resume_common(&dwc, rpm) == -EBUSY, "runtime resume");
		CHECK(soft_connect_store(&udc.dev, &dummy_attr, "connect", 7) == -EBUSY,
		      "sysfs connect blocked");
		dwc3_err_recovery_work(&dwc.err_recovery_work);
		CHECK(!cmd("check") && rs_writes == i && !gadget.connected &&
		      pin_calls + pm_get_calls == pm_put_calls + 1, "held accounting");
		if (i & 1) {
			CHECK(!cmd("drop") && rs_writes == i && !gadget.connected, "drop");
			CHECK(!usb_gadget_connect_locked(&gadget), "fresh connect");
		} else {
			CHECK(!cmd("release"), "release");
		}
		CHECK(dwc.h2_state == DWC3_H2_IDLE && !dwc.h2_owner && !udc.h2_held &&
		      !dwc.h2_starter && !udc.h2_reconnect && rs_writes == i + 1 &&
		      gadget.connected && dwc.pullups_connected && dwc.softconnect &&
		      (reg_dctl & DWC3_DCTL_RUN_STOP) && !(reg_dsts & DWC3_DSTS_DEVCTRLHLT) &&
		      test_disconnect_calls == i + 1 && pin_calls + pm_get_calls == pm_put_calls,
		      "idle accounting");
		if (failures)
			break;
		/* Only simulate the host reconfiguring the device. Do not reset
		 * state, counters, register file, owner, or generation here. */
		dwc.connected = true;
		gadget.state = USB_STATE_CONFIGURED;
	}
	printf("CYCLES %d release=%d drop=%d RS_writes=%d disconnect=%d pins=%d get=%d put=%d failures=%d\n",
	       i, (i + 1) / 2, i / 2, rs_writes, test_disconnect_calls,
	       pin_calls, pm_get_calls, pm_put_calls, failures);
}

static void fenced(const char *name, int ret, int writes)
{
	int i;

	for (i = 0; i < 100; i++) {
		CHECK(cmd("release") < 0 && cmd("drop") < 0 && cmd("check") < 0 &&
		      cmd("prepare") < 0 && usb_gadget_connect_locked(&gadget) < 0,
		      "fenced retries");
		dwc3_err_recovery_work(&dwc.err_recovery_work);
		if (failures)
			break;
	}
	printf("FAULT %s ret=%d state=%d retries=%d RS_writes=%d PM_delta=%d\n",
	       name, ret, dwc.h2_state, i, rs_writes, pin_calls + pm_get_calls - pm_put_calls);
	CHECK(ret < 0 && dwc.h2_state == DWC3_H2_FENCED && !dwc.h2_starter &&
	      udc.h2_held && !gadget.connected && rs_writes == writes &&
	      pin_calls + pm_get_calls == pm_put_calls + 1, name);
}

static void pulse(struct usb_gadget *g)
{
	/* IRQ-safe producer. Deliver the work only after both notifications. */
	usb_udc_vbus_handler(g, false);
	usb_udc_vbus_handler(g, true);
}

static void replay(bool callback)
{
	int ret;

	ready();
	if (callback)
		gdrv.disconnect = pulse;
	CHECK(!cmd("prepare"), "prepare pulse");
	if (!callback)
		pulse(&gadget);
	CHECK(udc.vbus_work.pending && udc.vbus && vbus_schedule_calls == 2, "pulse");
	CHECK(cmd("prepare") == -EBUSY, "repeated prepare cannot clear the loss");
	udc.vbus_work.pending = false;
	vbus_event_work(&udc.vbus_work);
	CHECK(!rs_writes && !gadget.connected, "no restart inside held");
	ret = cmd("release");
	printf("PULSE %s ret=%d state=%d RS_writes=%d\n",
	       callback ? "disconnect-callback" : "while-held", ret, dwc.h2_state, rs_writes);
	bool rejected = ret == -ESTALE && dwc.h2_state == DWC3_H2_FENCED &&
			!rs_writes && udc.h2_held && !gadget.connected;
	CHECK(rejected, "low-high must revoke old intent");
}

static int pulsing_pullup(struct usb_gadget *g, int on)
{
	int ret = dwc3_gadget_pullup(g, on);

	if (on && !ret)
		pulse(g);
	return ret;
}

static void release_pulse(void)
{
	struct usb_gadget_ops ops = gadget_ops;
	int ret;

	held();
	ops.pullup = pulsing_pullup;
	gadget.ops = &ops;
	ret = cmd("release");
	gadget.ops = &gadget_ops;
	vbus_event_work(&udc.vbus_work);
	printf("PULSE during-pullup ret=%d state=%d RS_writes=%d final_RS=%d\n",
	       ret, dwc.h2_state, rs_writes, !!(reg_dctl & DWC3_DCTL_RUN_STOP));
	bool stopped = ret == -ESTALE && dwc.h2_state == DWC3_H2_FENCED && rs_writes == 1 &&
		       !(reg_dctl & DWC3_DCTL_RUN_STOP) && !gadget.connected && udc.h2_held;
	CHECK(stopped, "pulse after authorized start must not publish success");
}

static void controls(void)
{
	ready();
	usb_udc_vbus_handler(&gadget, false);
	CHECK(cmd("prepare") == -EBUSY && !dctl_writes && !udc.h2_held, "low rejects admission");
	usb_udc_vbus_handler(&gadget, true);
	vbus_event_work(&udc.vbus_work);
	CHECK(!cmd("prepare"), "fresh session may supersede past loss");
	usb_udc_vbus_handler(&gadget, true);
	vbus_event_work(&udc.vbus_work);
	CHECK(!cmd("release") && rs_writes == 1 && gadget.connected, "high alone is harmless");
	held();
	CHECK(!cmd("drop") && !rs_writes && !gadget.connected, "drop does not request reconnect");
	printf("CONTROLS admission-low fresh-session high-only drop failures=%d\n", failures);
}

static void pending_drop(void)
{
	int ret;

	held();
	pulse(&gadget);
	ret = cmd("drop");
	vbus_event_work(&udc.vbus_work);
	printf("PULSE pending-drop ret=%d state=%d RS_writes=%d\n", ret, dwc.h2_state, rs_writes);
	bool denied = ret == -ESTALE && dwc.h2_state == DWC3_H2_FENCED && udc.h2_held && !rs_writes;
	CHECK(denied, "pending work after stale drop");
}

static void delayed_high(void)
{
	held();
	usb_udc_vbus_handler(&gadget, true);
	CHECK(!cmd("drop") && !rs_writes, "drop before delayed work");
	udc.vbus_work.pending = false;
	vbus_event_work(&udc.vbus_work);
	printf("HIGH deferred-before-drop state=%d RS_writes=%d\n", dwc.h2_state, rs_writes);
	CHECK(!rs_writes && !gadget.connected, "old high replayed after drop");
	usb_udc_vbus_handler(&gadget, true);
	vbus_event_work(&udc.vbus_work);
	CHECK(rs_writes == 1 && gadget.connected, "fresh high after drop");
}

#ifdef H2_INJECT
/* Two real teardown functions and the existing gadget_unbind_driver().
 * The outer remove path, device core, locks, workers, IRQs, PM and gadget
 * function callbacks are NOT run. Track only the extra H2 reference. */
static int debug_removed, pin_puts;
static void debugfs_remove(void *file)
{
	CHECK(file == &debug_removed && !debug_removed, "remove H2 file once");
	debug_removed++;
}

static void pm_runtime_put_noidle(struct device *d)
{
	CHECK(d == dwc.dev && debug_removed == 1, "pin after debugfs drain");
	pin_puts++;
}

#include "teardown.inc"

static void teardown(const char *label, enum dwc3_h2_state state, bool online)
{
	struct usb_gadget_ops ops = gadget_ops;
	int disconnects = test_disconnect_calls, stops = gadget_stop_calls;
	int starts = rs_writes, writes = dctl_writes, barriers = pm_barrier_calls;
	int pinned = state != DWC3_H2_IDLE;

	CHECK(dwc.h2_state == state && udc.h2_held == pinned && gadget.connected == online &&
	      udc.started && udc.driver == &gdrv && gdrv.is_bound && !udc.vbus_work.pending &&
	      pin_calls + pm_get_calls - pm_put_calls == pinned, "teardown entry");
	debug_removed = pin_puts = 0;
	dwc.h2_file = &debug_removed;
	ops.udc_async_callbacks = dwc3_gadget_async_callbacks;
	gadget.ops = &ops;
	dwc.async_callbacks = true;
	gadget.irq = 0; /* DWC3 stores irq_gadget separately. */
	gadget.dev.driver = &gdrv.driver;
	dwc3_h2_debug_exit(&dwc);
	/* Model device_del(gadget) dispatching to the bound driver's remove. */
	gadget_unbind_driver(&gadget.dev);
	gadget.ops = &gadget_ops;
	CHECK(debug_removed == 1 && pin_puts == pinned &&
	      pin_calls + pm_get_calls == pm_put_calls + pin_puts, "H2 pin balance");
	CHECK(!udc.allow_connect && !udc.started && !udc.driver && !gdrv.is_bound &&
	      !dwc.gadget_driver && !dwc.async_callbacks && !gadget.connected &&
	      cancel_work_calls == 1 && test_unbind_calls == 1 && free_irq_calls == 1,
	      "UDC detached");
	CHECK(test_disconnect_calls - disconnects == online && gadget_stop_calls - stops == online &&
	      pm_barrier_calls - barriers == online && dctl_writes - writes == online &&
	      starts == rs_writes && !(reg_dctl & DWC3_DCTL_RUN_STOP) &&
	      (reg_dsts & DWC3_DSTS_DEVCTRLHLT), "no second stop or restart");
	printf("TEARDOWN %s pin_put=%d disconnect_delta=%d DCTL_delta=%d RS1_delta=%d unbind=%d free_irq=%d\n",
	       label, pin_puts, test_disconnect_calls - disconnects, dctl_writes - writes,
	       rs_writes - starts, test_unbind_calls, free_irq_calls);
}

static void teardown_cases(void)
{
	ready();
	teardown("configured", DWC3_H2_IDLE, true);
	held();
	CHECK(!cmd("test-high"), "queue high");
	udc.vbus_work.pending = false;
	vbus_event_work(&udc.vbus_work);
	CHECK(!cmd("release"), "release high");
	dwc.connected = true;
	gadget.state = USB_STATE_CONFIGURED;
	teardown("high-released", DWC3_H2_IDLE, true);
	held();
	CHECK(!cmd("drop"), "drop");
	teardown("dropped", DWC3_H2_IDLE, false);
	held();
	teardown("held", DWC3_H2_HELD, false);
	held();
	CHECK(!cmd("test-pulse"), "queue pulse");
	udc.vbus_work.pending = false;
	vbus_event_work(&udc.vbus_work);
	CHECK(cmd("release") == -ESTALE && cmd("check") == -ESTALE, "pulse fence");
	teardown("pulse", DWC3_H2_FENCED, false);
	ready();
	CHECK(cmd("test-timeout") == -ETIMEDOUT && cmd("check") == -ETIMEDOUT,
	      "timeout fence");
	teardown("timeout", DWC3_H2_FENCED, false);
}

static void inject(void)
{
	int ret;

	ready();
	CHECK(cmd("test-pulse") == -ESTALE && !vbus_schedule_calls, "not held");
	held();
	CHECK(dwc3_h2_command(&dwc, "test-pulse", owner + 1, dwc.h2_generation) == -ESTALE &&
	      dwc3_h2_command(&dwc, "test-high", owner, dwc.h2_generation - 1) == -ESTALE &&
	      !vbus_schedule_calls, "token gate");
	CHECK(!cmd("test-high") && vbus_schedule_calls == 1, "test-high");
	vbus_event_work(&udc.vbus_work);
	CHECK(!rs_writes && !cmd("release") && rs_writes == 1, "high control");
	printf("TEST high RS_writes=%d failures=%d\n", rs_writes, failures);
	held();
	CHECK(!cmd("test-pulse") && vbus_schedule_calls == 2 && udc.vbus, "test-pulse");
	vbus_event_work(&udc.vbus_work);
	CHECK(!cmd("check") && cmd("test-high") == -EBUSY, "cannot forget pulse");
	ret = cmd("release");
	CHECK(ret == -ESTALE && cmd("test-pulse") < 0 && vbus_schedule_calls == 2, "pulse revoke");
	fenced("test-pulse", ret, 0);
	ready();
	CHECK(!dwc3_h2_command(&dwc, "prepare", owner, 0), "regular prepare");
	CHECK(cmd("test-timeout") == -EBUSY && !dwc.h2_mask_halt && !cmd("release"),
	      "busy must clear mask");
	ready();
	ret = cmd("test-timeout");
	CHECK(ret == -ETIMEDOUT && hlt_polls == 2001 && !dwc.h2_mask_halt &&
	      (reg_dsts & DWC3_DSTS_DEVCTRLHLT) && cmd("check") == -ETIMEDOUT &&
	      hlt_polls == 2002 && !rs_writes, "real HLT unmasked after timeout");
	printf("TEST stop polls=%d status_halted=%d failures=%d\n", hlt_polls,
	       !!(reg_dsts & DWC3_DSTS_DEVCTRLHLT), failures);
	fenced("test-timeout", ret, 0);
}
#endif

int main(void)
{
	int ret;

	cycles();
	ready();
	hlt_mode = HLT_OFF_TIMEOUT;
	ret = cmd("prepare");
	CHECK(ret == -ETIMEDOUT, "stop timeout");
	reg_dsts |= DWC3_DSTS_DEVCTRLHLT;
	fenced("stop-late-halt", ret, 0);
	held();
	hlt_mode = HLT_START_TIMEOUT;
	ret = cmd("release");
	CHECK(ret == -ETIMEDOUT && !(reg_dctl & DWC3_DCTL_RUN_STOP), "start timeout");
	fenced("start-timeout", ret, 1);
	held();
	model_pm_get_ret = -EIO;
	fenced("resume-error", cmd("release"), 0);
	held();
	dwc.err_state = DWC3_ERR_RECOVERY;
	dwc3_err_recovery_work(&dwc.err_recovery_work);
	fenced("recovery-work", cmd("release"), 0);
	held();
	inject_role_on_start = true;
	fenced("role-lost-at-start", cmd("release"), 1);
	controls();
	replay(false);
	replay(true);
	release_pulse();
	pending_drop();
	delayed_high();
#ifdef H2_INJECT
	inject();
	teardown_cases();
#endif
	printf("STRESS failures=%d\n", failures);
	return !!failures;
}
