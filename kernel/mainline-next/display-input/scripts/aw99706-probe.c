// SPDX-License-Identifier: GPL-2.0
/* Host-only fixtures for the pinned aw99706 probe paths in driver.inc. */
#include <assert.h>
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#define EPROBE_DEFER 517 /* Linux include/linux/errno.h, not a host errno */
enum variant { T, D, B1, V2 };
typedef uint8_t u8;
struct device { int unused; };
struct i2c_client { struct device dev; };
struct backlight_properties { int type, scale; };
struct backlight_device { int unused; };
struct aw99706_device {
	struct device *dev;
	struct i2c_client *client;
	struct backlight_device *bl_dev;
	void *regmap, *hwen_gpio;
	struct { u8 reg, mask, val; } init_tbl[1];
};

static struct aw99706_device chip;
static struct backlight_device bl;
static int id, init_err, register_err;
static char trace[32];
static void (*release)(void *);
static void *arg;

static void event(char c)
{
	size_t n = strlen(trace);
	assert(n + 1 < sizeof(trace));
	trace[n] = c;
	trace[n + 1] = 0;
}

#define ARRAY_SIZE(a) ((int)(sizeof(a) / sizeof((a)[0])))
#define BACKLIGHT_RAW 1
#define BACKLIGHT_SCALE_LINEAR 1
#define IS_ERR(p) ((intptr_t)(p) < 0)
#define PTR_ERR(p) ((int)(intptr_t)(p))
#define devm_kzalloc_obj(...) (&chip)
#define devm_regmap_init_i2c(...) (&chip)
#define i2c_set_clientdata(...) ((void)0)
static int dev_err_probe(struct device *dev, int err, const char *format, ...)
{
	(void)dev;
	(void)format;
	return err;
}
#define dev_err(...) ((void)0)
#define aw99706_dt_parse(...) ((void)0)
#define aw99706_i2c_update_bits(...) (event('I'), init_err)
#define devm_backlight_device_register(dev, name, parent, data, ops, props) \
	(assert((props)->type == BACKLIGHT_RAW && (props)->scale == BACKLIGHT_SCALE_LINEAR), \
	 event('B'), register_err ? (struct backlight_device *)(intptr_t)register_err : &bl)

enum { GPIOD_ASIS, GPIOD_OUT_LOW, GPIOD_OUT_HIGH };
#define devm_gpiod_get(dev, name, mode) (event("A01"[mode]), &chip)
#define usleep_range(lo, hi) (assert((lo) == 1000 && (hi) == 2000), event('W'))
#define gpiod_direction_output(desc, value) (gpiod_set_value_cansleep(desc, value), 0)
#define devm_add_action_or_reset(dev, fn, data) (release = (fn), arg = (data), 0)

static void gpiod_set_value_cansleep(void *desc, int value)
{
	assert(desc == &chip);
	event(value ? '1' : '0');
}

static int regmap_read(void *map, unsigned int reg, unsigned int *val)
{
	assert(map == &chip && reg == 0x11);
	event('R');
	if (id < 0)
		return id;
	*val = id;
	return 0;
}

#include "driver.inc"

int main(void)
{
	static const struct {
		const char *name;
		int read, init, reg, rc;
		const char *events[4];
	} cases[] = {
		{ "match", 7, 0, 0, 0, { "R01IB", "1WR1IB", "A1R1IB", "01R1IB" } },
		{ "mismatch", 0, 0, 0, -ENODEV, { "R", "1WR", "A1R0", "01R0" } },
		{ "read", -EIO, 0, 0, VARIANT == B1 ? -EIO : -ENODEV,
		  { "R", "1WR", "A1R0", "01R0" } },
		{ "defer", -EPROBE_DEFER, 0, 0, VARIANT == B1 ? -EPROBE_DEFER : -ENODEV,
		  { "R", "1WR", "A1R0", "01R0" } },
		{ "init", 7, -EIO, 0, -EIO, { "R01I", "1WR1I", "A1R1I0", "01R1I0" } },
		{ "register", 7, 0, -ENOMEM, -ENOMEM,
		  { "R01IB", "1WR1IB", "A1R1IB0", "01R1IB0" } },
	};

	for (int i = 0; i < ARRAY_SIZE(cases); i++) {
		struct i2c_client client = { 0 };
		chip = (struct aw99706_device){ 0 };
		trace[0] = 0;
		release = NULL;
		id = cases[i].read;
		init_err = cases[i].init;
		register_err = cases[i].reg;
		int rc = aw99706_probe(&client);
		/* Model only the driver's registered action on failed probe. */
		if (rc && release)
			release(arg);
		printf("%-9s rc=%4d %s\n", cases[i].name, rc, trace);
		assert(rc == cases[i].rc);
		assert(!strcmp(trace, cases[i].events[VARIANT]));
	}
	return 0;
}
