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
#endif
	printf("STRESS failures=%d\n", failures);
	return !!failures;
}
