/* uinput-power — 只广告 KEY_POWER 的短生命周期虚拟键盘，发 press(+release) 即销毁。
 *
 * 用途（phosh !2018 夹具批次 1 的锁屏/熄屏输入，草案 §2.3）：
 *   本机 `loginctl lock-session` 返回 `Access denied … interactive authentication`（人工门），
 *   不得用 polkit 绕过 ⇒ 用 uinput 的 KEY_POWER 让 logind/phosh 自己走 HandlePowerKey。
 *
 * 关键约束（照 uinput-back.c：phoc is_keyboard 判据 + 免压掉 OSK）：
 *   只广告 KEY_POWER(116)，不广告 KEY_A/KEY_ENTER/KEY_SPACE（否则被当成硬件键盘）；
 *   不设 INPUT_PROP_DIRECT、不广告 EV_REL/EV_ABS（不装成鼠标/触摸屏）。
 *
 * 用法:
 *   uinput-power                  发一次 KEY_POWER press+release 后退出
 *   uinput-power --hold-ms MS     按下与松开之间的保持时长（默认 0；不触发时先加大这一项）
 *   uinput-power --repeat N       发 N 次（默认 1），间隔 --delay-ms（默认 100）
 *   uinput-power --list           只打印设备将广告的名字与能力，不创建设备、不按键
 *   uinput-power --dry-run        完整流程但不写 /dev/uinput（只打印动作）
 *   uinput-power --help
 *
 * 未证实（需上机，草案 §7 未解 5）：logind/phosh 是否拾取 uinput 的 KEY_POWER（udev/evdev 打标）、
 * 走 PHOSH_STATE_LOCKED 还是 BLANKED、触发延迟（0.4–1 s 级）。兜底顺序：① 加 --hold-ms；
 * ② 换 uhid 键盘只发 KEY_POWER（phosh/scripts/tools/uhid-kbd.c）；③ 记未解（需人工按键），
 * **不得**改用 loginctl/systemd-inhibit 冒充。
 */
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <linux/uinput.h>
#include <sys/ioctl.h>

#define DEFAULT_DELAY_MS 100
#define CREATE_SETTLE_MS 400	/* UI_DEV_CREATE 后等 libinput/logind/phoc 认到设备 */

static const char *DEV_NAME = "elden-power";

static void die(const char *what)
{
	fprintf(stderr, "uinput-power: %s: %s\n", what, strerror(errno));
	exit(1);
}

static void print_capabilities(void)
{
	printf("device name : %s\n", DEV_NAME);
	printf("id          : bustype=BUS_VIRTUAL vendor=0x1 product=0x4\n");
	printf("evbits      : EV_KEY, EV_SYN\n");
	printf("keys        : KEY_POWER (code %d, from linux/input-event-codes.h) — 只广告这一个键\n", KEY_POWER);
	printf("props       : none (no INPUT_PROP_DIRECT, no INPUT_PROP_BUTTONPAD)\n");
	printf("not advertised: EV_ABS/EV_REL/EV_SW, no letters/enter/space, no KEY_LEFTMETA\n");
}

/* dry_run=1 时只打印将要发生的事。fd<0 表示 dry-run。 */
static void emit(int fd, int dry_run, int type, int code, int value)
{
	if (dry_run) {
		printf("dry-run: emit type=%d code=%d value=%d\n", type, code, value);
		return;
	}
	struct input_event ev;
	memset(&ev, 0, sizeof ev);
	ev.type = type;
	ev.code = code;
	ev.value = value;
	if (write(fd, &ev, sizeof ev) != sizeof ev)
		die("write input_event");
}

static void send_power(int fd, int dry_run, long hold_ms)
{
	emit(fd, dry_run, EV_KEY, KEY_POWER, 1);
	emit(fd, dry_run, EV_SYN, SYN_REPORT, 0);
	if (hold_ms > 0)
		usleep((useconds_t) hold_ms * 1000);
	emit(fd, dry_run, EV_KEY, KEY_POWER, 0);
	emit(fd, dry_run, EV_SYN, SYN_REPORT, 0);
}

static void usage(FILE *out)
{
	fprintf(out,
		"usage: uinput-power [--repeat N] [--delay-ms MS] [--hold-ms MS] [--list] [--dry-run] [--help]\n"
		"  --repeat N     send N KEY_POWER press+release pairs (default 1)\n"
		"  --delay-ms MS  delay between repeats (default %d)\n"
		"  --hold-ms MS   keep the key pressed for MS milliseconds (default 0)\n"
		"  --list         print device name/capabilities only; create nothing\n"
		"  --dry-run      full flow without touching /dev/uinput\n", DEFAULT_DELAY_MS);
}

int main(int argc, char **argv)
{
	long repeat = 1;
	long delay_ms = DEFAULT_DELAY_MS;
	long hold_ms = 0;
	int list_only = 0, dry_run = 0;

	for (int i = 1; i < argc; i++) {
		if (!strcmp(argv[i], "--repeat") && i + 1 < argc) {
			repeat = strtol(argv[++i], NULL, 10);
			if (repeat < 1 || repeat > 1000) {
				fprintf(stderr, "uinput-power: --repeat out of range (1..1000): %s\n", argv[i]);
				return 2;
			}
		} else if (!strcmp(argv[i], "--delay-ms") && i + 1 < argc) {
			delay_ms = strtol(argv[++i], NULL, 10);
			if (delay_ms < 0 || delay_ms > 10000) {
				fprintf(stderr, "uinput-power: --delay-ms out of range (0..10000): %s\n", argv[i]);
				return 2;
			}
		} else if (!strcmp(argv[i], "--hold-ms") && i + 1 < argc) {
			hold_ms = strtol(argv[++i], NULL, 10);
			if (hold_ms < 0 || hold_ms > 10000) {
				fprintf(stderr, "uinput-power: --hold-ms out of range (0..10000): %s\n", argv[i]);
				return 2;
			}
		} else if (!strcmp(argv[i], "--list")) {
			list_only = 1;
		} else if (!strcmp(argv[i], "--dry-run")) {
			dry_run = 1;
		} else if (!strcmp(argv[i], "--help") || !strcmp(argv[i], "-h")) {
			usage(stdout);
			return 0;
		} else {
			fprintf(stderr, "uinput-power: unknown argument: %s\n", argv[i]);
			usage(stderr);
			return 2;
		}
	}

	if (list_only) {
		print_capabilities();
		return 0;
	}

	if (dry_run) {
		printf("dry-run: would open /dev/uinput and create \"%s\" (KEY_POWER only)\n", DEV_NAME);
		printf("dry-run: would wait %d ms after UI_DEV_CREATE\n", CREATE_SETTLE_MS);
		for (long n = 0; n < repeat; n++)
			send_power(-1, 1, hold_ms);
		printf("dry-run: would UI_DEV_DESTROY and exit\n");
		return 0;
	}

	int fd = open("/dev/uinput", O_WRONLY | O_NONBLOCK);
	if (fd < 0)
		die("open /dev/uinput (run as root or add udev rule)");

	if (ioctl(fd, UI_SET_EVBIT, EV_KEY) < 0)
		die("UI_SET_EVBIT EV_KEY");
	if (ioctl(fd, UI_SET_EVBIT, EV_SYN) < 0)
		die("UI_SET_EVBIT EV_SYN");
	if (ioctl(fd, UI_SET_KEYBIT, KEY_POWER) < 0)
		die("UI_SET_KEYBIT KEY_POWER");
	/* 故意不做: UI_SET_PROPBIT(INPUT_PROP_DIRECT)、EV_REL/EV_ABS、字母/回车/空格/LEFTMETA */

	struct uinput_setup us;
	memset(&us, 0, sizeof us);
	snprintf(us.name, UINPUT_MAX_NAME_SIZE, "%s", DEV_NAME);
	us.id.bustype = BUS_VIRTUAL;
	us.id.vendor = 0x1;
	us.id.product = 0x4;
	if (ioctl(fd, UI_DEV_SETUP, &us) < 0)
		die("UI_DEV_SETUP");
	if (ioctl(fd, UI_DEV_CREATE) < 0)
		die("UI_DEV_CREATE");
	usleep(CREATE_SETTLE_MS * 1000);	/* 等 libinput/logind/phoc 认到设备 */

	for (long n = 0; n < repeat; n++) {
		send_power(fd, 0, hold_ms);
		if (n + 1 < repeat && delay_ms > 0)
			usleep(delay_ms * 1000);
	}
	usleep(100 * 1000);

	if (ioctl(fd, UI_DEV_DESTROY) < 0)
		fprintf(stderr, "uinput-power: UI_DEV_DESTROY: %s\n", strerror(errno));
	close(fd);
	return 0;
}
