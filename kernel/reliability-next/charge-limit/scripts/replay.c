/* Host-only serial harness. driver.h and types.h come from run.py, not a build tree. */
#include <assert.h>
#include <errno.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

/* Stub just the kernel environment used by the selected functions. */
typedef uint32_t u32, __le32;
typedef uint8_t u8;
struct pmic_glink_hdr { u32 owner, type, opcode; };
#include <types.h>
struct qcom_battmgr_message {
	struct pmic_glink_hdr hdr;
	struct { u32 property, value, result; } intval;
};
struct work_struct { bool pending; };
struct qcom_battmgr {
	struct qcom_battmgr_usb usb;
	struct work_struct enable_work;
	int variant, error, ack, lock;
	bool service_up, client_gone;
	void *client;
};
struct power_supply { struct qcom_battmgr *data; };
struct dwc3 { struct work_struct vbus_draw_work; struct power_supply *usb_psy; int current_limit; };
union power_supply_propval { int intval; };
enum power_supply_property {
	POWER_SUPPLY_PROP_ONLINE, POWER_SUPPLY_PROP_VOLTAGE_NOW, POWER_SUPPLY_PROP_VOLTAGE_MAX,
	POWER_SUPPLY_PROP_CURRENT_NOW, POWER_SUPPLY_PROP_CURRENT_MAX,
	POWER_SUPPLY_PROP_INPUT_CURRENT_LIMIT, POWER_SUPPLY_PROP_USB_TYPE, POWER_SUPPLY_PROP_TEMP
};
enum { POWER_SUPPLY_USB_TYPE_SDP = 1, DCP, POWER_SUPPLY_USB_TYPE_CDP,
       POWER_SUPPLY_USB_TYPE_PD = 6, PPS = 8 };
enum { QCOM_BATTMGR_SC8280XP, QCOM_BATTMGR_X1E80100, QCOM_BATTMGR_SM8550, QCOM_BATTMGR_SM8750 };
enum { USB_ONLINE, USB_VOLT_NOW, USB_VOLT_MAX, USB_CURR_NOW, USB_CURR_MAX,
       USB_INPUT_CURR_LIMIT, USB_ADAP_TYPE = 7, USB_TEMP = 10 };
enum { BATTMGR_REQUEST_NOTIFICATION = 4, BATTMGR_USB_PROPERTY_GET = 0x32,
       BATTMGR_USB_PROPERTY_SET, BATTMGR_CHG_CTRL_LIMIT_EN = 0x48 };
enum { PMIC_GLINK_OWNER_BATTMGR, PMIC_GLINK_REQ_RESP, PMIC_GLINK_NOTIFY, SERVREG_SERVICE_STATE_UP };
#define power_supply_get_drvdata(psy) ((psy)->data)
#define qcom_battmgr_bat_sc8280xp_update(...) (abort(), -EINVAL)
#define ARRAY_SIZE(a) (sizeof(a) / sizeof((a)[0]))
#define DIV_ROUND_CLOSEST(x, d) (((x) + (d) / 2) / (d))
#define cpu_to_le32(x) (x)
#define le32_to_cpu(x) (x)
#define container_of(p, t, m) ((t *)((char *)(p) - offsetof(t, m)))
#define mutex_lock(p) do { assert(!*(p)); *(p) = 1; } while (0)
#define mutex_unlock(p) do { assert(*(p)); *(p) = 0; } while (0)
#define lockdep_assert_held(p) assert(*(p))
#define schedule_work(p) ((p)->pending = true)
#define reinit_completion(p) (*(p) = 0)
#define complete(p) (*(p) = 1)
#define wait_for_completion_timeout(p, hz) (*(p))
#define dev_warn(...) ((void)0)
#define dev_err(...) ((void)0)
#define dev_dbg(...) ((void)0)
static int pmic_glink_send(void *, void *, size_t);
static int setter_rc;
#define power_supply_set_property(...) (setter_rc = qcom_battmgr_usb_set_property(__VA_ARGS__))
#include <driver.h>

/* The wire log counts attempts, NOT ACKs. GET replies are independent inputs. */
enum fault { OK, NOTIFY_TIMEOUT, TYPE_TIMEOUT, TYPE_REJECT, SET_TIMEOUT,
	     REJECT, WRONG_PROPERTY, SHORT_SET, EMPTY_SET, READ_TIMEOUT };
static struct qcom_battmgr mgr;
static struct power_supply psy = { &mgr };
static struct dwc3 dwc = { .usb_psy = &psy };
static enum fault fault;
static int source, read_ua, notifications, types, sets, reads, sent;
#ifndef REV_T
/* Independent oracle for the last successful explicit request, not readback. */
static int saved;
#endif

static int pmic_glink_send(void *client, void *data, size_t len)
{
	struct pmic_glink_hdr *hdr = data;
	struct qcom_battmgr_message reply = { .hdr = *hdr };
	size_t size = sizeof(reply);

	assert(mgr.lock);
	if (hdr->opcode == BATTMGR_REQUEST_NOTIFICATION) {
		assert(len == sizeof(struct qcom_battmgr_enable_request));
		notifications++;
		if (fault == NOTIFY_TIMEOUT)
			return 0;
	} else {
		struct qcom_battmgr_property_request *req = data;
		assert(len == sizeof(*req));
		reply.intval.property = req->property;
		if (hdr->opcode == BATTMGR_USB_PROPERTY_SET) {
			assert(req->property == USB_INPUT_CURR_LIMIT);
			sets++;
			sent = req->value;
			if (fault == SET_TIMEOUT)
				return 0;
			if (fault == WRONG_PROPERTY)
				reply.intval.property = USB_ADAP_TYPE;
			if (fault == SHORT_SET)
				size -= sizeof(u32);
			if (fault == EMPTY_SET)
				size = sizeof(*hdr);
			reply.intval.result = fault == REJECT;
		} else {
			assert(hdr->opcode == BATTMGR_USB_PROPERTY_GET);
			if (req->property == USB_ADAP_TYPE) {
				types++;
				if (fault == TYPE_TIMEOUT)
					return 0;
				reply.intval.result = fault == TYPE_REJECT;
				reply.intval.value = source;
			} else {
				assert(req->property == USB_INPUT_CURR_LIMIT);
				reads++;
				if (fault == READ_TIMEOUT)
					return 0;
				reply.intval.value = read_ua;
			}
		}
	}
	qcom_battmgr_sm8350_callback(&mgr, &reply, size);
	return 0;
}

#define SDP POWER_SUPPLY_USB_TYPE_SDP
#define CDP POWER_SUPPLY_USB_TYPE_CDP
#define PD POWER_SUPPLY_USB_TYPE_PD
#define NONE (-1)
static void down(void)
{
	qcom_battmgr_pdr_notify(&mgr, 0);
	assert(!mgr.service_up && !mgr.enable_work.pending);
}

static void up(int adapter, enum fault f, int expected_ua)
{
	int n = notifications, s = sets, r = reads, t = types;
	bool expect_type = false;
#ifndef REV_T
	expect_type = saved != NONE && f != NOTIFY_TIMEOUT;
#endif
	fault = f;
	source = adapter;
	qcom_battmgr_pdr_notify(&mgr, SERVREG_SERVICE_STATE_UP);
	assert(mgr.service_up && mgr.enable_work.pending);
	mgr.enable_work.pending = false;
	qcom_battmgr_enable_worker(&mgr.enable_work);
	assert(notifications == n + 1 && !mgr.enable_work.pending && !mgr.lock);
	assert(types == t + expect_type && reads == r);
	assert(sets == s + (expected_ua != NONE));
	assert(expected_ua == NONE || sent == expected_ua);
}

static void start(void)
{
#ifdef REV_T
	mgr = (struct qcom_battmgr){ .variant = QCOM_BATTMGR_SM8550 };
#else
	mgr = (struct qcom_battmgr){ .variant = QCOM_BATTMGR_SM8750 };
	saved = NONE;
#endif
	notifications = types = sets = reads = 0;
	up(SDP, OK, NONE);
	assert(!types);
}

static void draw(int ma, enum fault f, int expected_rc)
{
	int s = sets, t = types;
	fault = f;
	dwc.current_limit = ma;
	setter_rc = 1;
	dwc3_vbus_draw_work(&dwc.vbus_draw_work);
	assert(setter_rc == expected_rc && !mgr.lock);
	if (expected_rc == -EAGAIN || ma < 0) {
		assert(sets == s && types == t);
	} else {
#ifdef REV_T
		assert(types == t);
#else
		assert(types == t + 1);
#endif
		if (f == TYPE_TIMEOUT || f == TYPE_REJECT || expected_rc == -EINVAL)
			assert(sets == s);
		else
			assert(sets == s + 1 && sent == ma * 1000);
	}
#ifndef REV_T
	if (!expected_rc)
		saved = ma * 1000;
	assert(mgr.usb.current_limit_set == (saved != NONE));
	assert(saved == NONE || mgr.usb.requested_current_limit == saved);
#endif
}

static void readback(int ua, enum fault f)
{
	union power_supply_propval val = { .intval = NONE };
	int r = reads, s = sets;
	fault = f;
	read_ua = ua;
	int rc = qcom_battmgr_usb_get_property(&psy, POWER_SUPPLY_PROP_INPUT_CURRENT_LIMIT, &val);
	assert(reads == r + 1 && sets == s);
	assert(rc == (f == READ_TIMEOUT ? -ETIMEDOUT : 0));
	assert(val.intval == (rc ? NONE : ua));
}

int main(void)
{
	start();
	draw(500, OK, 0);
	down();
	draw(100, OK, -EAGAIN);
#ifdef REV_T
	up(SDP, OK, NONE);
	assert(!types && sets == 1);
	puts("500 -> DOWN -> 100 (-EAGAIN) -> UP: no SET");
	draw(100, REJECT, 0); /* T ignores the injected nonzero result */
	readback(500000, OK);
	assert(!types);
	puts("generic SET result=1 -> rc=0; independent GET=500000");
#else
	up(SDP, OK, 500000);
	assert(types == 2 && sets == 2 && dwc.current_limit == 100);
	printf("500 -> DOWN -> 100 (-EAGAIN) -> UP: SET %d uA; ICL reads=%d\n", sent, reads);
	readback(100000, OK);
	readback(0, READ_TIMEOUT);
	down();
	up(SDP, OK, 500000); /* GET did not replace the saved SET. */
	draw(100, OK, 0);
	down();
	up(SDP, OK, 100000);
	readback(100000, OK);
	puts("GET mismatch / timeout / explicit 100 retry + matching GET");

	start();
	down();
	draw(100, OK, -EAGAIN);
	up(SDP, OK, NONE);
	draw(0, OK, 0);
	down();
	up(SDP, OK, 0);
	start();
	draw(250, OK, 0);
	down();
	draw(100, OK, -EAGAIN);
	up(SDP, OK, 250000);
	down();
	draw(0, OK, -EAGAIN);
	up(CDP, OK, 250000);
	puts("no cache != zero; 250 -> rejected reset / disconnect -> SET 250000");

	start();
	draw(500, OK, 0);
	draw(-1, OK, -EINVAL); /* invalid input to the property setter only */
	draw(100, TYPE_TIMEOUT, -ETIMEDOUT);
	draw(100, TYPE_REJECT, -EREMOTEIO);
	draw(100, SET_TIMEOUT, -ETIMEDOUT);
	draw(100, REJECT, -EREMOTEIO);
	draw(100, WRONG_PROPERTY, -EPROTO);
	draw(100, SHORT_SET, -EPROTO);
#ifdef REV_D
	draw(100, EMPTY_SET, -ETIMEDOUT);
	puts("header-only SET: -ETIMEDOUT");
#else
	draw(100, EMPTY_SET, -ENODATA);
	puts("header-only SET: -ENODATA");
#endif
	down();
	up(SDP, NOTIFY_TIMEOUT, NONE);
	assert(mgr.service_up && !mgr.ack);
	down();
	up(DCP, OK, NONE);
	draw(100, OK, -EINVAL);
	down();
	up(PPS, OK, NONE);
	down();
	up(PD, TYPE_TIMEOUT, NONE);
	down();
	up(PD, REJECT, 500000);
	assert(mgr.error == -EREMOTEIO);
	down();
	up(CDP, SET_TIMEOUT, 500000);
	assert(!mgr.ack);
	down();
	up(SDP, OK, 500000);
	assert(mgr.ack && !mgr.error);
	puts("type/SET faults; notify timeout; DCP/PPS blocked; PD reject, CDP timeout, SDP retry");
#endif
	puts("PASS (host stubs only)");
}
