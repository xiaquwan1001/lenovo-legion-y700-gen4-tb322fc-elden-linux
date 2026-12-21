/* uimdrag: 带 ABS_X/ABS_Y 的 uinput 指针，做一次真拖拽（press → 插值 move → release）。
 * 交叉编：~/toolchains/aarch64-linux-musl-cross/bin/aarch64-linux-musl-gcc \
 *            -O2 -static -o uimdrag device/scripts/tools/uimdrag.c     （设备装 /usr/local/bin/uimdrag）
 * 起由：wlrctl 的 pointer 只有 click(按下+抬起一体) 与相对 move ⇒ 无法驱动 slurp 选框；
 * ydotoold 设备无 EV_ABS ⇒ 绝对定位退化。坐标 0..65535 映射到整个输出。 */
#include <linux/uinput.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <sys/ioctl.h>

static void emit(int fd, int type, int code, int val)
{
	struct input_event ev;
	memset(&ev, 0, sizeof ev);
	ev.type = type; ev.code = code; ev.value = val;
	if (write(fd, &ev, sizeof ev) < 0) perror("write");
}

static void absxy(int fd, int x, int y)
{
	emit(fd, EV_ABS, ABS_X, x);
	emit(fd, EV_ABS, ABS_Y, y);
	emit(fd, EV_SYN, SYN_REPORT, 0);
}

int main(int argc, char **argv)
{
	if (argc < 5) {
		fprintf(stderr, "usage: %s <x1> <y1> <x2> <y2> [steps] [attach_ms]\n"
			"  坐标 0..65535（映射到整个输出）；attach_ms 默认 1200（等 phoc 认到新设备）\n", argv[0]);
		return 2;
	}
	int x1 = atoi(argv[1]), y1 = atoi(argv[2]);
	int x2 = atoi(argv[3]), y2 = atoi(argv[4]);
	int steps = (argc > 5) ? atoi(argv[5]) : 12;
	int attach = (argc > 6) ? atoi(argv[6]) : 1200;
	if (steps < 1) steps = 1;

	int fd = open("/dev/uinput", O_WRONLY | O_NONBLOCK);
	if (fd < 0) { perror("open /dev/uinput"); return 1; }

	ioctl(fd, UI_SET_EVBIT, EV_KEY); ioctl(fd, UI_SET_KEYBIT, BTN_LEFT);
	ioctl(fd, UI_SET_EVBIT, EV_ABS); ioctl(fd, UI_SET_ABSBIT, ABS_X);
	ioctl(fd, UI_SET_ABSBIT, ABS_Y);

	struct uinput_abs_setup abs = { 0 };
	abs.code = ABS_X;
	abs.absinfo.minimum = 0; abs.absinfo.maximum = 65535;
	ioctl(fd, UI_ABS_SETUP, &abs);
	abs.code = ABS_Y;
	ioctl(fd, UI_ABS_SETUP, &abs);

	struct uinput_setup us;
	memset(&us, 0, sizeof us);
	us.id.bustype = BUS_USB; us.id.vendor = 0x1234; us.id.product = 0x567a;
	snprintf(us.name, sizeof us.name, "elden-abs-drag");
	ioctl(fd, UI_DEV_SETUP, &us);
	if (ioctl(fd, UI_DEV_CREATE) < 0) { perror("UI_DEV_CREATE"); return 1; }

	usleep(attach * 1000);
	absxy(fd, x1, y1);
	usleep(150000);
	emit(fd, EV_KEY, BTN_LEFT, 1); emit(fd, EV_SYN, SYN_REPORT, 0);
	usleep(120000);
	for (int i = 1; i <= steps; i++) {
		int x = x1 + (x2 - x1) * i / steps;
		int y = y1 + (y2 - y1) * i / steps;
		absxy(fd, x, y);
		usleep(30000);
	}
	usleep(120000);
	emit(fd, EV_KEY, BTN_LEFT, 0); emit(fd, EV_SYN, SYN_REPORT, 0);
	usleep(200000);
	ioctl(fd, UI_DEV_DESTROY); close(fd);
	return 0;
}
