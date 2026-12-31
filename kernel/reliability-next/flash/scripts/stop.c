// SPDX-License-Identifier: GPL-2.0-only
/* Single-threaded host fixture. Only the bus model knows which writes landed. */
#include <assert.h>
#include <errno.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>

typedef uint8_t u8;
typedef uint32_t u32;
#define BIT(n) (1U << (n))
#define GENMASK(h, l) ((BIT((h) + 1) - 1) & ~(BIT(l) - 1))
#define FIELD_PREP(m, v) (((v) << __builtin_ctz(m)) & (m))
#define min(a, b) ((a) < (b) ? (a) : (b))
#define max(a, b) ((a) > (b) ? (a) : (b))
#define min_t(t, a, b) min((t)(a), (t)(b))
#define clamp_t(t, v, l, h) min_t(t, max((t)(v), (t)(l)), h)
#define rounddown(v, s) ((v) - (v) % (s))
#define container_of(p, t, m) ((t *)((char *)(p) - offsetof(t, m)))
#define pr_warn_ratelimited(...) do { if (0) printf(__VA_ARGS__); } while (0)
#define dev_err(dev, ...) pr_warn_ratelimited(__VA_ARGS__)
#define usleep_range(a, b) ((void)0)
#define IS_REACHABLE(c) 1
#define HZ 1000
#define msecs_to_jiffies(ms) (ms)
#define time_before(a, b) ((a) < (b))
#define to_delayed_work(w) container_of(w, struct delayed_work, work)
#define devm_delayed_work_autocancel(dev, w, fn) (((w)->run = (fn)), 0)
#define cancel_delayed_work(w) ((w)->pending = false)
#define mod_delayed_work(q, w, d) schedule(w, d, true)
#define queue_delayed_work(q, w, d) schedule(w, d, false)
#define get_battery_flash_current(data, ua) 0
#define lcdev_to_flcdev(p) container_of(p, struct led_classdev_flash, led_cdev)

struct mutex { bool held; };
static struct mutex *mutex_lock(struct mutex *m)
{
	assert(!m->held);
	m->held = true;
	return m;
}

static void mutex_unlock(struct mutex *m)
{
	assert(m->held);
	m->held = false;
}

static void release(struct mutex **m) { mutex_unlock(*m); }
#define guard(type) struct mutex *lock __attribute__((cleanup(release))) = mutex_lock

static unsigned long jiffies;
struct work_struct { int unused; };
struct delayed_work {
	struct work_struct work;
	void (*run)(struct work_struct *);
	unsigned long due;
	bool pending;
};

static void schedule(struct delayed_work *w, unsigned long delay, bool replace)
{
	assert(w->run && delay);
	if (!w->pending || replace)
		w->due = jiffies + delay;
	w->pending = true;
}

static void step(struct delayed_work *w)
{
	assert(w->pending && w->run);
	jiffies = max(jiffies, w->due);
	w->pending = false;
	w->run(&w->work);
}

enum led_brightness { LED_OFF, LED_FULL = 255 };
struct led_classdev { int unused; };
struct led_classdev_flash { struct led_classdev led_cdev; };
struct v4l2_flash { struct led_classdev_flash *fled_cdev; };
struct regmap_field { int id; unsigned int value; };
struct iio_channel { int temp, err, reads; };
static int iio_read_channel_processed(struct iio_channel *ntc, int *temp)
{
	ntc->reads++;
	*temp = ntc->temp;
	return ntc->err;
}

#include "types.h"

static struct qcom_flash_data data;
static struct qcom_flash_led led;
static struct iio_channel ntc;
static struct regmap_field reg[REG_MAX_COUNT];
static struct {
	bool fail_on, on_landed, fail_off, off_landed, fail_read;
	bool fail_module, fail_lmh;
	unsigned int stuck, on_calls, off_calls, reads;
} bus;

static int regmap_field_update_bits(struct regmap_field *f, u32 mask, u32 value)
{
	assert(data.lock.held);
	if (f->id == REG_CHAN_EN && value) {
		bus.on_calls++;
		if (bus.fail_on && !bus.on_landed)
			return -ETIMEDOUT;
		f->value |= value;
		return bus.fail_on ? -ETIMEDOUT : 0;
	}
	/* Exclude the initial idle clear before the first enable attempt. */
	if (f->id == REG_CHAN_EN && bus.on_calls) {
		bus.off_calls++;
		if (!bus.fail_off || bus.off_landed)
			f->value &= ~(mask & ~bus.stuck);
		return bus.fail_off ? -EREMOTEIO : 0;
	}
	f->value = (f->value & ~mask) | (value & mask);
	return 0;
}

static int regmap_field_read(struct regmap_field *f, u32 *value)
{
	assert(data.lock.held);
	if (f->id == REG_CHAN_EN) {
		bus.reads++;
		if (bus.fail_read)
			return -ENXIO;
	}
	*value = f->value;
	return 0;
}

static int regmap_field_write(struct regmap_field *f, u32 value)
{
	assert(data.lock.held);
	if (f->id == REG_MODULE_EN && !value && bus.fail_module)
		return -EIO;
	if (f->id == REG_MITIGATION_SW && !value && bus.fail_lmh)
		return -EAGAIN;
	f->value = value;
	return 0;
}

static int regmap_fields_write(struct regmap_field *f, u8 channel, u32 value)
{
	assert(channel < 4);
	return regmap_field_write(f, value);
}

#include "driver.h"

#if PATCHED
#define monitor led.monitor_work
#else
#define monitor led.ntc_work
#endif
#define channels reg[REG_CHAN_EN].value
#define module_on reg[REG_MODULE_EN].value
#define mitigation reg[REG_MITIGATION_SW].value

enum entry { TORCH, SOFTWARE, EXTERNAL };
static int request(enum entry path, bool on)
{
	struct v4l2_flash v4l2 = { &led.flash };

	if (path == TORCH)
		return qcom_flash_led_brightness_set(&led.flash.led_cdev, on ? LED_FULL : LED_OFF);
	if (path == SOFTWARE)
		return qcom_flash_strobe_set(&led.flash, on);
	return qcom_flash_external_strobe_set(&v4l2, on);
}

static void reset(bool sensor)
{
	static u8 ids[] = { 0, 3 };

	assert(!data.lock.held);
	jiffies = 0;
	bus = (typeof(bus)){};
	ntc = (struct iio_channel){ .temp = 25000 };
	data = (struct qcom_flash_data){ .ntc = sensor ? &ntc : NULL, .hw_type = QCOM_MVFLASH_4CH };
	for (int i = 0; i < REG_MAX_COUNT; i++) {
		reg[i] = (struct regmap_field){ .id = i };
		data.r_fields[i] = &reg[i];
	}
	led = (struct qcom_flash_led){
		.flash_data = &data, .chan_id = ids, .chan_count = 2,
		.max_torch_current_ua = 200000, .flash_current_ua = 1000000,
		.flash_timeout_ms = 100, .max_timeout_ms = 1280,
	};
	assert(!init_work(&led));
}

static void budget(enum entry path)
{
	u32 ua = path == TORCH ? 200000 : 1000000;

	assert(led.current_in_use_ua == ua && data.total_ua == ua);
	assert(data.strobe_current_ua == (path == TORCH ? 0 : ua));
	assert(module_on && data.chan_en_bits == 9 && mitigation == (path != TORCH));
}

static void stopped(void)
{
	bool state = true;

	assert(!qcom_flash_strobe_get(&led.flash, &state) && !state);
	assert(!channels && !data.chan_en_bits && !module_on && !mitigation && !data.lmh_enabled);
	assert(!led.current_in_use_ua && !data.total_ua && !data.strobe_current_ua);
	assert(!monitor.pending && !led.timeout_work.pending && !led.timer_armed);
}

static int residual;

static bool double_failure(enum entry path, bool sensor, bool on_landed, bool off_landed)
{
	bool state = true;

	reset(sensor);
	bus.fail_on = bus.fail_off = true;
	bus.on_landed = on_landed;
	bus.off_landed = off_landed;
	assert(request(path, true) == -ETIMEDOUT);
	assert(bus.off_calls == 1 && bus.on_calls == 1);
	assert(channels == (on_landed && !off_landed ? 9 : 0));
	residual += !!channels;
	assert(!led.timer_armed && !led.timeout_work.pending && !led.enabled);
	budget(path);
	if (!PATCHED) {
		assert(!monitor.pending && !qcom_flash_strobe_get(&led.flash, &state) && !state);
		return false;
	}
	assert(qcom_flash_strobe_get(&led.flash, &state) == -EIO);
	assert(monitor.pending && monitor.due == HZ);
	step(&monitor);
	assert(monitor.pending && bus.off_calls == 2 && ntc.reads == sensor);
	budget(path);
	bus.fail_off = false;
	step(&monitor);
	assert(bus.reads == 1 && bus.off_calls == 3 && bus.on_calls == 1);
	stopped();
	return true;
}

static bool failed_off(enum entry path, bool sensor)
{
	reset(sensor);
	assert(!request(path, true));
	assert(led.enabled && channels == 9 && monitor.pending == sensor);
	assert(led.timeout_work.pending == (path == SOFTWARE));
	bus.fail_off = true;
	assert(request(path, false) == -EREMOTEIO);
	assert(!led.timeout_work.pending && channels == 9);
	budget(path);
	assert(monitor.pending == (PATCHED || sensor));
	if (!monitor.pending)
		return false;
	bus.fail_off = false;
	step(&monitor);
	assert(ntc.reads == sensor);
	stopped();
	return true;
}

static bool readback(enum entry path, bool io_error)
{
	reset(true);
	assert(!request(path, true));
	bus.stuck = io_error ? 0 : BIT(3);
	bus.fail_read = io_error;
	int rc = request(path, false);

	assert(channels == bus.stuck);
	if (!PATCHED) {
		assert(!rc && !bus.reads && !data.total_ua && !monitor.pending);
		return false;
	}
	assert(rc == (io_error ? -ENXIO : -EIO));
	assert(bus.reads == 1 && monitor.pending);
	budget(path);
	bus.stuck = 0;
	bus.fail_read = false;
	step(&monitor);
	assert(bus.reads == 2);
	stopped();
	return true;
}

static bool tail_errors(bool module, bool lmh)
{
	reset(true);
	assert(!request(EXTERNAL, true));
	bus.fail_module = module;
	bus.fail_lmh = lmh;
	assert(request(EXTERNAL, false) == (module ? -EIO : -EAGAIN));
	assert(!channels && !data.total_ua && !data.strobe_current_ua);
	assert(module_on == module && mitigation == lmh && monitor.pending == PATCHED);
	if (!monitor.pending)
		return false;
	step(&monitor);
	assert(monitor.pending && !data.total_ua && !data.strobe_current_ua);
	bus.fail_module = bus.fail_lmh = false;
	step(&monitor);
	stopped();
	return true;
}

static void sibling(void)
{
	u8 id = 1;
	struct qcom_flash_led other = { .flash_data = &data, .chan_id = &id, .chan_count = 1,
		.flash_current_ua = 1000000, .flash_timeout_ms = 1280, .max_timeout_ms = 1280 };

	reset(true);
	assert(!init_work(&other));
	assert(!qcom_flash_strobe_set(&other.flash, true));
	assert(!request(EXTERNAL, true) && data.total_ua == 2000000 && channels == 11);
	bus.fail_off = true;
	assert(request(EXTERNAL, false) == -EREMOTEIO);
	bus.fail_off = false;
	step(&monitor);
	assert(channels == 2 && data.chan_en_bits == 2 && module_on && mitigation);
	assert(data.total_ua == 1000000 && data.strobe_current_ua == 1000000);
	assert(!led.enabled && !monitor.pending && other.enabled && other.timeout_work.pending);
	assert(!qcom_flash_strobe_set(&other.flash, false));
	stopped();
}

static void rearm(void)
{
	reset(false);
	bus.fail_on = bus.on_landed = true;
	assert(request(EXTERNAL, true) == -ETIMEDOUT);
	stopped(); /* rollback succeeded, no reason to keep polling */
	if (!PATCHED)
		return;

	reset(false);
	bus.fail_on = bus.on_landed = bus.fail_off = true;
	assert(request(EXTERNAL, true) == -ETIMEDOUT);
	jiffies += HZ / 2;
	assert(request(SOFTWARE, true) == -EREMOTEIO);
	assert(monitor.pending && monitor.due == HZ && bus.on_calls == 1);
	bus.fail_on = bus.fail_off = false;
	assert(!request(SOFTWARE, true));
	assert(!monitor.pending && led.timer_armed && channels == 9);
	monitor.run(&monitor.work); /* Old retry acquires the mutex after a new start. */
	assert(!monitor.pending && led.timer_armed && channels == 9);
	step(&led.timeout_work);
	stopped();
}

static void workers(void)
{
	reset(true);
	assert(!request(TORCH, true));
	ntc.temp = 125000;
	bus.fail_off = true;
	step(&monitor);
	assert(data.ntc_hot && monitor.pending && channels == 9);
	ntc.temp = 25000;
	bus.fail_off = false;
	step(&monitor);
	assert(data.ntc_hot && ntc.reads == 2); /* stop is independent of cooling */
	stopped();
	ntc.temp = 124000;
	assert(request(TORCH, true) == -EBUSY);
	ntc.temp--;
	assert(!request(TORCH, true));
	ntc.err = -EREMOTEIO;
	step(&monitor);
	stopped();

	reset(true);
	assert(!request(SOFTWARE, true));
	bus.fail_off = true;
	step(&led.timeout_work);
	assert(!led.timer_armed && monitor.pending);
	bus.fail_off = false;
	assert(!request(SOFTWARE, true));
	/* An old worker may have entered before this request released the lock. */
	monitor.run(&monitor.work);
	assert(led.enabled && led.timer_armed && channels == 9 && monitor.pending);
	step(&led.timeout_work);
	stopped();
}

int main(void)
{
	int both = 0, active = 0, verify = 0, tail = 0;

	for (enum entry p = TORCH; p <= EXTERNAL; p++) {
		for (int sensor = 0; sensor < 2; sensor++) {
			for (int bits = 0; bits < 4; bits++)
				both += double_failure(p, sensor, bits & 1, bits & 2);
			active += failed_off(p, sensor);
		}
		verify += readback(p, true);
		verify += readback(p, false);
	}
	for (int bits = 1; bits < 4; bits++)
		tail += tail_errors(bits & 1, bits & 2);
	sibling();
	rearm();
	workers();
	printf("after rollback nonzero %d/24; retry double %d/24, active %d/6, "
	       "readback %d/6, tail %d/3; controls OK (host only)\n",
	       residual, both, active, verify, tail);
}
