/* uinput-touch — 在 /dev/uinput 上造一个虚拟多点触控屏并注入触摸。
 * 用法:
 *   uinput-touch tap X Y
 *   uinput-touch long-press X Y [hold_ms]
 *   uinput-touch swipe X1 Y1 X2 Y2 [steps]
 *   uinput-touch hold-swipe X1 Y1 X2 Y2 [attach_ms] [steps]
 *   uinput-touch hold-arc   X1 Y1 X2 Y2 [attach_ms] [steps] [bow]
 *   uinput-touch script <file|->
 *   uinput-touch --selftest
 * 全局选项（可放在任意位置）:
 *   --dry-run        只解析/打印事件序列，不开 /dev/uinput（宿主离线自检用）
 *   --batch          script: 默认每条指令后不自动 SYN_REPORT；用 `syn` 或 sleep/结束收尾
 *   --step-ms N      script: move 后的最小步进间隔（毫秒，默认 20；与 swipe 一致）
 * 坐标与尺寸:
 *   所有 X/Y 均为**面板原生 px**（0..VS_W / 0..VS_H）；宿主用 device-ctl touch_native 换算。
 *   VS_W/VS_H 由环境变量给出（= wlr-randr 当前 mode 尺寸，device-ctl 已现取现传）；
 *   缺省取面板实际 mode 1904x3040（不再是旧的 3042）。
 * 协议:
 *   多 slot（0..9）协议 B：每个 slot 独立 ABS_MT_TRACKING_ID（递增、唯一），
 *   BTN_TOUCH 在任一触点活跃时为 1、全部抬起为 0；BTN_TOOL_FINGER/DOUBLETAP/TRIPLETAP/
 *   QUADTAP/QUINTTAP 跟随活跃触点数；ABS_X/Y 跟随最后 down/move 的 slot（单指兼容）。
 *   INPUT_PROP_DIRECT 必须保留（否则 phosh 不把 uinput 当触摸屏，OSK 不展开）。
 * script 指令（每行一条，`#` 注释/空行忽略；先全量校验再执行）:
 *   down <id> <px> <py>      slot id 0..9（必须空闲）
 *   move <id> <px> <py>      slot 必须已 down
 *   up <id>                  slot 必须已 down
 *   sleep <ms>               保持（batch 下先 flush SYN_REPORT）
 *   tap <px> <py>            糖：在最低空闲 slot 上 down→保持 60ms→up
 *   drag <x1> <y1> <x2> <y2> <steps> <step_ms>   糖：多步直线拖动
 *   syn                      显式 SYN_REPORT
 * 错误（语法/越界/slot 未 down 就 move/up 等）报错非零退出；设备创建后仍会销毁。
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <math.h>
#include <fcntl.h>
#include <unistd.h>
#include <linux/uinput.h>
#include <sys/ioctl.h>

#define MAX_SLOTS 10
#define TRACKING_ID_MAX 32767

/* 面板 mode 缺省值：取自真机 wlr-randr（1904x3040），不再用旧的 3042。 */
static int SW = 1904, SH = 3040;

static int fd = -1;
static int created = 0;
static int g_dry = 0;	/* 只打印事件，不碰 /dev/uinput */
static int g_record = 0;	/* selftest：事件进内存缓冲，不打印不写入 */
static int g_batch = 0;
static int g_step_ms = 20;

/* ---- 事件汇（fd / dry-run 打印 / selftest 内存记录） ---- */
typedef struct { int type, code, value; } Ev;
static Ev *g_ev;
static int g_evn, g_evcap;

static const char *ev_code_name(int type, int code) {
	static char buf[32];
	if (type == EV_SYN && code == SYN_REPORT) return "SYN_REPORT";
	if (type == EV_KEY) {
		switch (code) {
		case BTN_TOUCH: return "BTN_TOUCH";
		case BTN_TOOL_FINGER: return "BTN_TOOL_FINGER";
		case BTN_TOOL_DOUBLETAP: return "BTN_TOOL_DOUBLETAP";
		case BTN_TOOL_TRIPLETAP: return "BTN_TOOL_TRIPLETAP";
		case BTN_TOOL_QUADTAP: return "BTN_TOOL_QUADTAP";
		case BTN_TOOL_QUINTTAP: return "BTN_TOOL_QUINTTAP";
		}
	}
	if (type == EV_ABS) {
		switch (code) {
		case ABS_MT_SLOT: return "ABS_MT_SLOT";
		case ABS_MT_TRACKING_ID: return "ABS_MT_TRACKING_ID";
		case ABS_MT_POSITION_X: return "ABS_MT_POSITION_X";
		case ABS_MT_POSITION_Y: return "ABS_MT_POSITION_Y";
		case ABS_X: return "ABS_X";
		case ABS_Y: return "ABS_Y";
		}
	}
	snprintf(buf, sizeof buf, "%d", code);
	return buf;
}

static void emit(int type, int code, int val) {
	if (g_record) {
		if (g_evn == g_evcap) {
			g_evcap = g_evcap ? g_evcap * 2 : 128;
			g_ev = realloc(g_ev, (size_t)g_evcap * sizeof *g_ev);
			if (!g_ev) { fprintf(stderr, "uinput-touch: out of memory\n"); exit(1); }
		}
		g_ev[g_evn].type = type;
		g_ev[g_evn].code = code;
		g_ev[g_evn].value = val;
		g_evn++;
		return;
	}
	if (g_dry) {
		const char *t = (type == EV_SYN) ? "EV_SYN" : (type == EV_ABS) ? "EV_ABS" :
				(type == EV_KEY) ? "EV_KEY" : "EV_?";
		printf("EV %s %s %d\n", t, ev_code_name(type, code), val);
		return;
	}
	struct input_event ev;
	memset(&ev, 0, sizeof ev);
	ev.type = type; ev.code = code; ev.value = val;
	if (write(fd, &ev, sizeof ev) != sizeof ev) { perror("write"); }
}

static void syn(void) { emit(EV_SYN, SYN_REPORT, 0); }

static void wait_ms(int ms) {
	if (ms <= 0) return;
	if (g_record) return;
	if (g_dry) { printf("SLEEP %d\n", ms); return; }
	usleep((useconds_t)ms * 1000);
}

static void cleanup(void) {
	if (fd >= 0) {
		if (created) {
			usleep(120000);	/* 让下游消费最后事件后再销毁设备 */
			ioctl(fd, UI_DEV_DESTROY);
			created = 0;
		}
		close(fd);
		fd = -1;
	}
}

static void setup(void) {
	fd = open("/dev/uinput", O_WRONLY | O_NONBLOCK);
	if (fd < 0) { perror("open /dev/uinput"); exit(1); }
	atexit(cleanup);
	ioctl(fd, UI_SET_EVBIT, EV_ABS);
	ioctl(fd, UI_SET_EVBIT, EV_KEY);
	ioctl(fd, UI_SET_EVBIT, EV_SYN);
	ioctl(fd, UI_SET_KEYBIT, BTN_TOUCH);
	ioctl(fd, UI_SET_KEYBIT, BTN_TOOL_FINGER);
	ioctl(fd, UI_SET_KEYBIT, BTN_TOOL_DOUBLETAP);
	ioctl(fd, UI_SET_KEYBIT, BTN_TOOL_TRIPLETAP);
	ioctl(fd, UI_SET_KEYBIT, BTN_TOOL_QUADTAP);
	ioctl(fd, UI_SET_KEYBIT, BTN_TOOL_QUINTTAP);
	/* INPUT_PROP_DIRECT 不得丢：没有它 phosh 不把该设备当触摸屏，OSK 不展开。 */
	ioctl(fd, UI_SET_PROPBIT, INPUT_PROP_DIRECT);
	ioctl(fd, UI_SET_ABSBIT, ABS_MT_SLOT);
	ioctl(fd, UI_SET_ABSBIT, ABS_MT_TRACKING_ID);
	ioctl(fd, UI_SET_ABSBIT, ABS_MT_POSITION_X);
	ioctl(fd, UI_SET_ABSBIT, ABS_MT_POSITION_Y);
	ioctl(fd, UI_SET_ABSBIT, ABS_X);
	ioctl(fd, UI_SET_ABSBIT, ABS_Y);

	struct uinput_abs_setup as;
	memset(&as, 0, sizeof as);
	as.absinfo.maximum = 65535;
	as.code = ABS_MT_POSITION_X; ioctl(fd, UI_ABS_SETUP, &as);
	as.code = ABS_MT_POSITION_Y; ioctl(fd, UI_ABS_SETUP, &as);
	as.code = ABS_X; ioctl(fd, UI_ABS_SETUP, &as);
	as.code = ABS_Y; ioctl(fd, UI_ABS_SETUP, &as);
	as.absinfo.maximum = MAX_SLOTS - 1; as.absinfo.minimum = 0;
	as.code = ABS_MT_SLOT; ioctl(fd, UI_ABS_SETUP, &as);
	as.absinfo.maximum = 65535; as.absinfo.minimum = -1;
	as.code = ABS_MT_TRACKING_ID; ioctl(fd, UI_ABS_SETUP, &as);

	struct uinput_setup us;
	memset(&us, 0, sizeof us);
	snprintf(us.name, UINPUT_MAX_NAME_SIZE, "elden-virtual-touch");
	us.id.bustype = BUS_VIRTUAL; us.id.vendor = 0x1; us.id.product = 0x2;
	ioctl(fd, UI_DEV_SETUP, &us);
	if (ioctl(fd, UI_DEV_CREATE) < 0) { perror("UI_DEV_CREATE"); exit(1); }
	created = 1;
	usleep(400000);	/* 让 libinput/phoc 认到设备 */
}

static int to_x(int px) { return (int)((long long)px * 65535 / SW); }
static int to_y(int py) { return (int)((long long)py * 65535 / SH); }

/* ---- 多点 slot 状态 ---- */
struct Slot { int active; int tid; int px, py; };
static struct Slot slots[MAX_SLOTS];
static int cur_slot = -1;
static int next_tid = 1;
static int active_count = 0;
static int tool_btn = 0;

static int count_to_tool(int n) {
	switch (n) {
	case 1: return BTN_TOOL_FINGER;
	case 2: return BTN_TOOL_DOUBLETAP;
	case 3: return BTN_TOOL_TRIPLETAP;
	case 4: return BTN_TOOL_QUADTAP;
	default: return n >= 5 ? BTN_TOOL_QUINTTAP : 0;
	}
}

static void update_tool(void) {
	int want = count_to_tool(active_count);
	if (want == tool_btn) return;
	if (tool_btn) emit(EV_KEY, tool_btn, 0);
	if (want) emit(EV_KEY, want, 1);
	tool_btn = want;
}

static int coord_ok(int x, int y) {
	return x >= 0 && x <= SW && y >= 0 && y <= SH;
}

static int slot_down(int slot, int px, int py) {
	if (slot < 0 || slot >= MAX_SLOTS || !coord_ok(px, py) || slots[slot].active)
		return -1;
	emit(EV_ABS, ABS_MT_SLOT, slot);
	cur_slot = slot;
	int tid = next_tid;
	next_tid = (next_tid >= TRACKING_ID_MAX) ? 1 : next_tid + 1;
	slots[slot].active = 1;
	slots[slot].tid = tid;
	slots[slot].px = px;
	slots[slot].py = py;
	emit(EV_ABS, ABS_MT_TRACKING_ID, tid);
	emit(EV_ABS, ABS_MT_POSITION_X, to_x(px));
	emit(EV_ABS, ABS_MT_POSITION_Y, to_y(py));
	emit(EV_ABS, ABS_X, to_x(px));
	emit(EV_ABS, ABS_Y, to_y(py));
	active_count++;
	if (active_count == 1) emit(EV_KEY, BTN_TOUCH, 1);
	update_tool();
	return 0;
}

static int slot_move(int slot, int px, int py) {
	if (slot < 0 || slot >= MAX_SLOTS || !coord_ok(px, py) || !slots[slot].active)
		return -1;
	if (slot != cur_slot) {
		emit(EV_ABS, ABS_MT_SLOT, slot);
		cur_slot = slot;
	}
	slots[slot].px = px;
	slots[slot].py = py;
	emit(EV_ABS, ABS_MT_POSITION_X, to_x(px));
	emit(EV_ABS, ABS_MT_POSITION_Y, to_y(py));
	emit(EV_ABS, ABS_X, to_x(px));
	emit(EV_ABS, ABS_Y, to_y(py));
	return 0;
}

static int slot_up(int slot) {
	if (slot < 0 || slot >= MAX_SLOTS || !slots[slot].active)
		return -1;
	emit(EV_ABS, ABS_MT_SLOT, slot);
	cur_slot = slot;
	emit(EV_ABS, ABS_MT_TRACKING_ID, -1);
	slots[slot].active = 0;
	slots[slot].tid = 0;
	active_count--;
	if (active_count == 0) emit(EV_KEY, BTN_TOUCH, 0);
	update_tool();
	return 0;
}

/* ---- 旧子命令用：单指（slot 0）封装，事件序列与旧版一致 ---- */
static void touch_down(int px, int py) { slot_down(0, px, py); syn(); }
static void touch_move(int px, int py) { slot_move(0, px, py); syn(); }
static void touch_up(void) { slot_up(0); syn(); }

/* ---- 脚本解析 / 校验 / 执行 ---- */
enum { C_DOWN, C_MOVE, C_UP, C_SLEEP, C_TAP, C_DRAG, C_SYN };
struct Cmd { int op; int slot, x, y, x2, y2, steps, step_ms, ms; int line; };

struct Script {
	struct Cmd *cmds;
	int n, cap;
	int sim_active[MAX_SLOTS];
};

static void script_free(struct Script *sc) { free(sc->cmds); sc->cmds = NULL; sc->n = sc->cap = 0; }

static int script_push(struct Script *sc, struct Cmd c) {
	if (sc->n == sc->cap) {
		sc->cap = sc->cap ? sc->cap * 2 : 64;
		sc->cmds = realloc(sc->cmds, (size_t)sc->cap * sizeof *sc->cmds);
		if (!sc->cmds) { fprintf(stderr, "uinput-touch: out of memory\n"); exit(1); }
	}
	sc->cmds[sc->n++] = c;
	return 0;
}

static int parse_int(const char *tok, long *out) {
	char *end = NULL;
	if (!tok || !*tok) return -1;
	long v = strtol(tok, &end, 10);
	if (end == tok || *end != '\0') return -1;
	*out = v;
	return 0;
}

static int free_slot_sim(int active[MAX_SLOTS]) {
	for (int i = 0; i < MAX_SLOTS; i++) if (!active[i]) return i;
	return -1;
}

static int script_parse(FILE *fp, const char *name, struct Script *sc) {
	char line[512];
	int lineno = 0;
	memset(sc, 0, sizeof *sc);
	while (fgets(line, sizeof line, fp)) {
		lineno++;
		char *p = line;
		while (*p == ' ' || *p == '\t') p++;
		char *hash = strchr(p, '#');
		if (hash) *hash = '\0';
		char *nl = strpbrk(p, "\r\n");
		if (nl) *nl = '\0';
		char *tok[10];
		int ntok = 0;
		for (char *t = strtok(p, " \t"); t && ntok < 10; t = strtok(NULL, " \t"))
			tok[ntok++] = t;
		if (ntok == 0) continue;
		struct Cmd c;
		memset(&c, 0, sizeof c);
		c.line = lineno;
		long a = 0, b = 0, d = 0, e = 0, f = 0, g = 0;
		if (!strcmp(tok[0], "down") || !strcmp(tok[0], "move")) {
			if (ntok != 4 || parse_int(tok[1], &a) || parse_int(tok[2], &b) ||
			    parse_int(tok[3], &d)) goto syntax;
			if (a < 0 || a >= MAX_SLOTS) {
				fprintf(stderr, "uinput-touch: %s:%d: slot %ld 越界（0..%d）\n",
					name, lineno, a, MAX_SLOTS - 1);
				script_free(sc);
				return 2;
			}
			if (!coord_ok((int)b, (int)d)) {
				fprintf(stderr, "uinput-touch: %s:%d: 坐标 (%ld,%ld) 越界（0..%d, 0..%d）\n",
					name, lineno, b, d, SW, SH);
				script_free(sc);
				return 2;
			}
			c.op = tok[0][0] == 'd' ? C_DOWN : C_MOVE;
			c.slot = (int)a; c.x = (int)b; c.y = (int)d;
		} else if (!strcmp(tok[0], "up")) {
			if (ntok != 2 || parse_int(tok[1], &a)) goto syntax;
			if (a < 0 || a >= MAX_SLOTS) {
				fprintf(stderr, "uinput-touch: %s:%d: slot %ld 越界（0..%d）\n",
					name, lineno, a, MAX_SLOTS - 1);
				script_free(sc);
				return 2;
			}
			c.op = C_UP; c.slot = (int)a;
		} else if (!strcmp(tok[0], "sleep")) {
			if (ntok != 2 || parse_int(tok[1], &a) || a < 0 || a > 600000) goto syntax;
			c.op = C_SLEEP; c.ms = (int)a;
		} else if (!strcmp(tok[0], "tap")) {
			if (ntok != 3 || parse_int(tok[1], &a) || parse_int(tok[2], &b)) goto syntax;
			if (!coord_ok((int)a, (int)b)) {
				fprintf(stderr, "uinput-touch: %s:%d: 坐标 (%ld,%ld) 越界（0..%d, 0..%d）\n",
					name, lineno, a, b, SW, SH);
				script_free(sc);
				return 2;
			}
			c.op = C_TAP; c.x = (int)a; c.y = (int)b;
		} else if (!strcmp(tok[0], "drag")) {
			if ((ntok != 7 && ntok != 6) || parse_int(tok[1], &a) || parse_int(tok[2], &b) ||
			    parse_int(tok[3], &d) || parse_int(tok[4], &e) || parse_int(tok[5], &f) ||
			    (ntok == 7 && parse_int(tok[6], &g))) goto syntax;
			if (f < 1 || f > 10000 || (ntok == 7 && (g < 0 || g > 60000))) goto syntax;
			if (!coord_ok((int)a, (int)b) || !coord_ok((int)d, (int)e)) {
				fprintf(stderr, "uinput-touch: %s:%d: 坐标越界（0..%d, 0..%d）\n",
					name, lineno, SW, SH);
				script_free(sc);
				return 2;
			}
			c.op = C_DRAG; c.x = (int)a; c.y = (int)b; c.x2 = (int)d; c.y2 = (int)e;
			c.steps = (int)f; c.step_ms = (ntok == 7) ? (int)g : g_step_ms;
		} else if (!strcmp(tok[0], "syn")) {
			if (ntok != 1) goto syntax;
			c.op = C_SYN;
		} else {
			fprintf(stderr, "uinput-touch: %s:%d: 未知指令 '%s'\n", name, lineno, tok[0]);
			script_free(sc);
			return 2;
		}
		script_push(sc, c);
		continue;
syntax:
		fprintf(stderr, "uinput-touch: %s:%d: 语法错误\n", name, lineno);
		script_free(sc);
		return 2;
	}
	/* 语义校验：slot 未 down 就 move/up、重复 down、糖无空闲 slot */
	memset(sc->sim_active, 0, sizeof sc->sim_active);
	for (int i = 0; i < sc->n; i++) {
		struct Cmd *c = &sc->cmds[i];
		if (c->op == C_DOWN) {
			if (sc->sim_active[c->slot]) {
				fprintf(stderr, "uinput-touch: %s:%d: slot %d 已 down（重复 down）\n",
					name, c->line, c->slot);
				script_free(sc);
				return 2;
			}
			sc->sim_active[c->slot] = 1;
		} else if (c->op == C_MOVE || c->op == C_UP) {
			if (!sc->sim_active[c->slot]) {
				fprintf(stderr, "uinput-touch: %s:%d: slot %d 未 down 就 %s\n",
					name, c->line, c->slot, c->op == C_MOVE ? "move" : "up");
				script_free(sc);
				return 2;
			}
			if (c->op == C_UP) sc->sim_active[c->slot] = 0;
		} else if (c->op == C_TAP || c->op == C_DRAG) {
			int s = free_slot_sim(sc->sim_active);
			if (s < 0) {
				fprintf(stderr, "uinput-touch: %s:%d: 没有空闲 slot（tap/drag）\n",
					name, c->line);
				script_free(sc);
				return 2;
			}
			if (c->op == C_TAP) {
				/* tap = 同帧 down/up，slot 状态净零 */
			} else {
				(void)s;
			}
		}
	}
	return 0;
}

static void flush_pending(int *pending) {
	if (*pending) { syn(); *pending = 0; }
}

static void maybe_syn(int *pending) {
	if (g_batch) *pending = 1;
	else { syn(); *pending = 0; }
}

static int script_exec(const struct Script *sc) {
	int pending = 0;
	for (int i = 0; i < sc->n; i++) {
		const struct Cmd *c = &sc->cmds[i];
		switch (c->op) {
		case C_DOWN:
			if (slot_down(c->slot, c->x, c->y) < 0) return 1;
			maybe_syn(&pending);
			break;
		case C_MOVE:
			if (slot_move(c->slot, c->x, c->y) < 0) return 1;
			maybe_syn(&pending);
			if (g_step_ms > 0) wait_ms(g_step_ms);
			break;
		case C_UP:
			if (slot_up(c->slot) < 0) return 1;
			maybe_syn(&pending);
			break;
		case C_SLEEP:
			flush_pending(&pending);
			wait_ms(c->ms);
			break;
		case C_SYN:
			syn();
			pending = 0;
			break;
		case C_TAP: {
			/* 运行期按当前 slot 状态挑最低空闲 slot */
			int active[MAX_SLOTS];
			for (int k = 0; k < MAX_SLOTS; k++) active[k] = slots[k].active;
			int s = free_slot_sim(active);
			if (s < 0) return 1;
			if (slot_down(s, c->x, c->y) < 0) return 1;
			maybe_syn(&pending);
			if (g_batch) flush_pending(&pending);
			wait_ms(60);
			if (slot_up(s) < 0) return 1;
			maybe_syn(&pending);
			break;
		}
		case C_DRAG: {
			int active[MAX_SLOTS];
			for (int k = 0; k < MAX_SLOTS; k++) active[k] = slots[k].active;
			int s = free_slot_sim(active);
			if (s < 0) return 1;
			if (slot_down(s, c->x, c->y) < 0) return 1;
			maybe_syn(&pending);
			if (g_batch) flush_pending(&pending);
			for (int k = 1; k <= c->steps; k++) {
				int px = c->x + (c->x2 - c->x) * k / c->steps;
				int py = c->y + (c->y2 - c->y) * k / c->steps;
				if (slot_move(s, px, py) < 0) return 1;
				maybe_syn(&pending);
				if (g_batch) flush_pending(&pending);
				wait_ms(c->step_ms);
			}
			if (slot_up(s) < 0) return 1;
			maybe_syn(&pending);
			break;
		}
		}
	}
	if (g_batch) flush_pending(&pending);
	return 0;
}

static int run_script_file(const char *path) {
	FILE *fp;
	if (!strcmp(path, "-")) fp = stdin;
	else {
		fp = fopen(path, "r");
		if (!fp) {
			fprintf(stderr, "uinput-touch: 打不开脚本 %s: %s\n", path, strerror(errno));
			perror(path);
			return 2;
		}
	}
	struct Script sc;
	int rc = script_parse(fp, path, &sc);
	if (fp != stdin) fclose(fp);
	if (rc) return rc;
	if (!g_dry) setup();
	rc = script_exec(&sc);
	script_free(&sc);
	if (!g_dry) cleanup();
	return rc;
}

/* ---- --selftest（纯离线，不开 /dev/uinput） ---- */
static int st_fail = 0, st_total = 0;
static void st_check(int ok, const char *name, const char *detail) {
	st_total++;
	if (ok) { printf("[selftest] %s PASS\n", name); return; }
	st_fail++;
	printf("[selftest] %s FAIL%s%s\n", name, detail ? ": " : "", detail ? detail : "");
}

static int parse_mem(const char *text, struct Script *sc) {
	FILE *fp = tmpfile();
	if (!fp) { perror("tmpfile"); exit(1); }
	fputs(text, fp);
	rewind(fp);
	int rc = script_parse(fp, "<mem>", sc);
	fclose(fp);
	return rc;
}

static void record_reset(void) {
	g_record = 1; g_dry = 0; g_evn = 0;
	memset(slots, 0, sizeof slots);
	cur_slot = -1; next_tid = 1; active_count = 0; tool_btn = 0;
}

static int count_ev(int type, int code, int val) {
	int n = 0;
	for (int i = 0; i < g_evn; i++)
		if (g_ev[i].type == type && g_ev[i].code == code && g_ev[i].value == val) n++;
	return n;
}

static int find_ev_seq(const Ev *seq, int n) {
	int k = 0;
	for (int i = 0; i < g_evn && k < n; i++) {
		if (g_ev[i].type == seq[k].type && g_ev[i].code == seq[k].code &&
		    g_ev[i].value == seq[k].value) k++;
	}
	return k == n;
}

static void selftest(void) {
	struct Script sc;
	int rc;

	/* 1) 默认尺寸是真实 mode 1904x3040（不是 3042） */
	st_check(SW == 1904 && SH == 3040, "default-size-1904x3040", "SW/SH not 1904x3040");

	/* 2) 多点脚本语法 + 事件序列（并发 2 slot） */
	const char *multi =
		"# comment line\n"
		"\n"
		"down 0 100 200\n"
		"sleep 10\n"
		"down 1 300 400\n"
		"move 0 110 210\n"
		"up 0\n"
		"move 1 310 410\n"
		"up 1\n";
	rc = parse_mem(multi, &sc);
	st_check(rc == 0, "parse-multitouch", rc ? "rc!=0" : NULL);
	if (rc == 0) {
		record_reset();
		g_batch = 0; g_step_ms = 0;
		rc = script_exec(&sc);
		int ok = rc == 0
			&& count_ev(EV_ABS, ABS_MT_SLOT, 0) >= 3
			&& count_ev(EV_ABS, ABS_MT_SLOT, 1) >= 3
			&& count_ev(EV_KEY, BTN_TOUCH, 1) == 1
			&& count_ev(EV_KEY, BTN_TOUCH, 0) == 1
			&& count_ev(EV_KEY, BTN_TOOL_FINGER, 1) >= 1
			&& count_ev(EV_KEY, BTN_TOOL_DOUBLETAP, 1) == 1
			&& count_ev(EV_KEY, BTN_TOOL_DOUBLETAP, 0) == 1
			&& count_ev(EV_SYN, SYN_REPORT, 0) == 6;
		st_check(ok, "multitouch-event-sequence", ok ? NULL : "unexpected BTN_TOUCH/tool/syn counts");
		/* tracking id 唯一且非负 */
		int tids[32], ntid = 0, dup = 0;
		for (int i = 0; i < g_evn; i++) {
			if (g_ev[i].type == EV_ABS && g_ev[i].code == ABS_MT_TRACKING_ID && g_ev[i].value >= 0) {
				for (int k = 0; k < ntid; k++) if (tids[k] == g_ev[i].value) dup = 1;
				if (ntid < 32) tids[ntid++] = g_ev[i].value;
			}
		}
		st_check(ntid == 2 && !dup, "tracking-ids-unique", "expected 2 unique tracking ids");
		/* move 同 slot 不重复发 ABS_MT_SLOT（旧单指兼容） */
		/* 在 slot0 down 与 slot1 down 之间：slot1 的 SLOT 切换后 move 0 必须发 SLOT 0 */
		int seen_slot0_switch = 0;
		for (int i = 0; i + 1 < g_evn; i++) {
			if (g_ev[i].type == EV_ABS && g_ev[i].code == ABS_MT_SLOT && g_ev[i].value == 0 &&
			    g_ev[i + 1].type == EV_ABS && g_ev[i + 1].code != ABS_MT_SLOT)
				seen_slot0_switch++;
		}
		st_check(seen_slot0_switch >= 2, "slot-switch-before-move", "missing ABS_MT_SLOT before move");
		script_free(&sc);
	}

	/* 3) 单指（slot 0）事件与旧版顺序一致：down 后 move 不发 SLOT */
	record_reset();
	g_batch = 0; g_step_ms = 0;
	touch_down(100, 200);
	touch_move(110, 210);
	touch_up();
	{
		Ev down_expect[] = {
			{EV_ABS, ABS_MT_SLOT, 0},
			{EV_ABS, ABS_MT_TRACKING_ID, 1},
			{EV_ABS, ABS_MT_POSITION_X, to_x(100)},
			{EV_KEY, BTN_TOUCH, 1},
			{EV_KEY, BTN_TOOL_FINGER, 1},
			{EV_SYN, SYN_REPORT, 0},
		};
		int ok = find_ev_seq(down_expect, 6)
			&& count_ev(EV_ABS, ABS_MT_SLOT, 0) == 2 /* down + up，move 不发 */
			&& count_ev(EV_ABS, ABS_MT_TRACKING_ID, -1) == 1
			&& count_ev(EV_KEY, BTN_TOUCH, 0) == 1
			&& count_ev(EV_KEY, BTN_TOOL_FINGER, 0) == 1
			&& count_ev(EV_SYN, SYN_REPORT, 0) == 3;
		st_check(ok, "single-touch-backcompat-events", ok ? NULL : "single touch sequence differs");
	}

	/* 4) 糖：tap/drag + batch/syn */
	const char *sugar =
		"tap 10 20\n"
		"drag 10 20 50 60 3 0\n"
		"syn\n";
	rc = parse_mem(sugar, &sc);
	st_check(rc == 0, "parse-sugar-tap-drag", rc ? "rc!=0" : NULL);
	if (rc == 0) {
		record_reset();
		g_batch = 1; g_step_ms = 0;
		rc = script_exec(&sc);
		int ok = rc == 0
			&& count_ev(EV_KEY, BTN_TOUCH, 1) == 2
			&& count_ev(EV_KEY, BTN_TOUCH, 0) == 2
			&& count_ev(EV_ABS, ABS_MT_TRACKING_ID, -1) == 2
			&& count_ev(EV_SYN, SYN_REPORT, 0) >= 3;
		st_check(ok, "sugar-tap-drag-batch", ok ? NULL : "sugar/batch events wrong");
		script_free(&sc);
	}

	/* 5) 坏脚本必须红（解析或语义校验） */
	struct { const char *name, *text; } bad[] = {
		{"bad-move-without-down", "move 0 10 20\n"},
		{"bad-up-without-down", "up 0\n"},
		{"bad-double-down", "down 0 10 20\ndown 0 30 40\n"},
		{"bad-slot-range", "down 10 10 20\n"},
		{"bad-oob-x", "down 0 99999 20\n"},
		{"bad-oob-neg", "down 0 -1 20\n"},
		{"bad-unknown-cmd", "bogus 1 2\n"},
		{"bad-argc", "down 0 10\n"},
		{"bad-nonint", "down x 10 20\n"},
		{"bad-sleep", "sleep -5\n"},
		{"bad-drag-steps", "drag 1 2 3 4 0 20\n"},
	};
	int all_bad = 1;
	for (unsigned i = 0; i < sizeof bad / sizeof bad[0]; i++) {
		struct Script bsc;
		int brc = parse_mem(bad[i].text, &bsc);
		if (brc == 0) {
			all_bad = 0;
			printf("[selftest] 阴性 %s 未报错（应 rc!=0）\n", bad[i].name);
			script_free(&bsc);
		}
	}
	st_check(all_bad, "negative-bad-scripts-all-fail", "some bad script accepted");

	/* 6) 坐标换算端点 */
	st_check(to_x(0) == 0 && to_x(SW) == 65535 && to_y(SH) == 65535, "coord-scaling", "to_x/to_y scaling");

	/* 7) 多指 3 触点 tool 切换 */
	record_reset();
	g_batch = 0; g_step_ms = 0;
	slot_down(0, 10, 10); syn();
	slot_down(1, 20, 20); syn();
	slot_down(2, 30, 30); syn();
	slot_up(2); syn();
	slot_up(1); syn();
	slot_up(0); syn();
	st_check(count_ev(EV_KEY, BTN_TOOL_TRIPLETAP, 1) == 1 &&
		 count_ev(EV_KEY, BTN_TOOL_TRIPLETAP, 0) == 1 &&
		 count_ev(EV_KEY, BTN_TOOL_DOUBLETAP, 1) >= 1 &&
		 count_ev(EV_KEY, BTN_TOOL_DOUBLETAP, 0) >= 1 &&
		 count_ev(EV_KEY, BTN_TOUCH, 1) == 1 && count_ev(EV_KEY, BTN_TOUCH, 0) == 1,
		 "triple-touch-tool-buttons", "tool button transitions wrong");

	printf("[uinput-touch] selftest %s (%d/%d)\n", st_fail ? "FAIL" : "PASS",
	       st_total - st_fail, st_total);
	g_record = 0;
	exit(st_fail ? 1 : 0);
}

static void usage(const char *prog) {
	fprintf(stderr,
		"usage: %s [--dry-run] [--batch] [--step-ms N] tap X Y\n"
		"       %s [--dry-run] long-press X Y [hold_ms]\n"
		"       %s [--dry-run] swipe X1 Y1 X2 Y2 [steps]\n"
		"       %s [--dry-run] hold-swipe X1 Y1 X2 Y2 [attach_ms] [steps]\n"
		"       %s [--dry-run] hold-arc X1 Y1 X2 Y2 [attach_ms] [steps] [bow]\n"
		"       %s [--dry-run] script <file|->\n"
		"       %s --selftest\n"
		"  坐标一律面板原生 px（VS_W/VS_H 环境变量，缺省 1904x3040）。\n"
		"  long-press: 按下后保持 hold_ms（默认 800 ms）再抬起（GTK 的 touch-only 长按手势只能这样触发）\n"
		"  hold-swipe: 建好设备后先等 attach_ms（默认 6000）让 lisgd 之类的 daemon 认到该 evdev 节点，再发 swipe\n"
		"  hold-arc:   同上，但轨迹是弦 + 法向 bow（默认 25%% 弦长）的二次贝塞尔曲线\n"
		"  script:     多 slot 脚本化轨迹；--dry-run 只解析并打印事件序列（不开 /dev/uinput）\n",
		prog, prog, prog, prog, prog, prog, prog);
}

int main(int argc, char **argv) {
	char *args[64];
	int nargs = 0;
	for (int i = 1; i < argc && nargs < 63; i++) {
		if (!strcmp(argv[i], "--dry-run")) { g_dry = 1; continue; }
		if (!strcmp(argv[i], "--batch")) { g_batch = 1; continue; }
		if (!strcmp(argv[i], "--selftest")) { selftest(); return 0; }
		if (!strcmp(argv[i], "--step-ms")) {
			if (i + 1 >= argc) { fprintf(stderr, "uinput-touch: --step-ms 缺参数\n"); return 2; }
			g_step_ms = atoi(argv[++i]);
			if (g_step_ms < 0) { fprintf(stderr, "uinput-touch: --step-ms 必须 >=0\n"); return 2; }
			continue;
		}
		if (!strcmp(argv[i], "--help") || !strcmp(argv[i], "-h")) { usage(argv[0]); return 0; }
		args[nargs++] = argv[i];
	}
	args[nargs] = NULL;
	const char *prog = argv[0];
	char *env;
	if ((env = getenv("VS_W"))) SW = atoi(env);
	if ((env = getenv("VS_H"))) SH = atoi(env);
	if (SW <= 0 || SH <= 0) {
		fprintf(stderr, "uinput-touch: VS_W/VS_H 非法（%d x %d）\n", SW, SH);
		return 2;
	}
	if (nargs < 1) { usage(prog); return 2; }
	const char *cmd = args[0];

	if (!strcmp(cmd, "script")) {
		if (nargs != 2) { usage(prog); return 2; }
		return run_script_file(args[1]);
	}

	int longpress = !strcmp(cmd, "long-press");
	int tapcmd = !strcmp(cmd, "tap");
	int hold = !strcmp(cmd, "hold-swipe") || !strcmp(cmd, "hold-arc");
	int arc = !strcmp(cmd, "hold-arc");
	int swipe = hold || (!longpress && !strcmp(cmd, "swipe"));
	if (!tapcmd && !longpress && !swipe) { usage(prog); return 2; }
	int need = swipe ? 5 : 3;
	if (nargs < need) { usage(prog); return 2; }
	for (int i = 1; i < need; i++) {
		char *end = NULL;
		(void)strtol(args[i], &end, 10);
		if (!args[i][0] || !end || *end) { usage(prog); return 2; }
	}
	int x1 = atoi(args[1]), y1 = atoi(args[2]);
	int x2 = swipe ? atoi(args[3]) : 0, y2 = swipe ? atoi(args[4]) : 0;
	int steps = (swipe && !hold && nargs > 5) ? atoi(args[5]) : 12;
	int attach_ms = (hold && nargs > 5) ? atoi(args[5]) : 6000;
	if (hold && nargs > 6) steps = atoi(args[6]);
	if (steps < 1) steps = 1;
	int hold_ms = (longpress && nargs > 3) ? atoi(args[3]) : 800;
	if (!coord_ok(x1, y1) || (swipe && !coord_ok(x2, y2))) {
		fprintf(stderr, "uinput-touch: 坐标越界（0..%d, 0..%d）\n", SW, SH);
		return 2;
	}
	/* 弧线参数：把弦中点沿法向推开 bow 像素（正负决定弧的哪一侧）。 */
	double dx = x2 - x1, dy = y2 - y1;
	double len = sqrt(dx * dx + dy * dy);
	double bow = (arc && nargs > 7) ? atof(args[7]) : (arc ? 0.25 * len : 0);
	double cx = (x1 + x2) / 2.0, cy = (y1 + y2) / 2.0;
	if (arc && len > 0) { cx += bow * (-dy) / len; cy += bow * dx / len; }
	if (!g_dry) {
		setup();
		if (hold) {
			fprintf(stderr, "%s: device up, waiting %d ms for daemons to attach\n",
				arc ? "hold-arc" : "hold-swipe", attach_ms);
		}
	}
	if (hold) wait_ms(attach_ms);
	touch_down(x1, y1);
	if (swipe) {
		for (int i = 1; i <= steps; i++) {
			double t = (double)i / steps;
			int px, py;
			if (arc) {
				double u = 1.0 - t;
				px = (int)lround(u * u * x1 + 2 * u * t * cx + t * t * x2);
				py = (int)lround(u * u * y1 + 2 * u * t * cy + t * t * y2);
			} else {
				px = x1 + (x2 - x1) * i / steps;
				py = y1 + (y2 - y1) * i / steps;
			}
			if (!coord_ok(px, py)) { px = px < 0 ? 0 : (px > SW ? SW : px);
						  py = py < 0 ? 0 : (py > SH ? SH : py); }
			touch_move(px, py);
			wait_ms(20);
		}
	} else wait_ms(longpress ? hold_ms : 60);
	touch_up();
	wait_ms(120);
	if (!g_dry) cleanup();
	return 0;
}
