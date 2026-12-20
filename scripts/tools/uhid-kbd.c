/* uhid-kbd.c — create a "looks like physical keyboard" HID device via /dev/uhid
 * (T127 D1, r78 lane A).
 *
 * Why uhid: its syspath (/sys/devices/virtual/misc/uhid/…) survives the lane-C
 * patch that excludes /sys/devices/virtual/input/ (uinput), so the created
 * device keeps counting as a physical keyboard (reports E4, PITFALLS #893/#654).
 *
 * Subcommands:
 *   create [--keys a,b,enter]   fork a daemon holding the uhid fd; name prefix
 *                               "elden-sim-kbd"; optionally auto-press keys
 *   destroy                     ask daemon to UHID_DESTROY + exit
 *   key KEYNAME                 inject press+release of one key
 *
 * Requires root (/dev/uhid is root:root 600). Exit paths always send
 * UHID_DESTROY_REQ before closing (closing alone also destroys the device).
 *
 * build: musl or glibc cross gcc, no external deps (linux uapi headers only).
 */
#include <linux/uhid.h>
#include <linux/input-event-codes.h>

#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <termios.h>
#include <time.h>
#include <unistd.h>

#define UHID_PATH        "/dev/uhid"
#define PID_PATH         "/run/elden-sim-kbd.pid"
#define SOCK_PATH        "/run/elden-sim-kbd.sock"
#define DEV_NAME         "elden-sim-kbd"          /* required prefix */
#define DEV_PHYS         "elden-sim/uhid"
#define MSG_DESTROY      (-2)      /* sentinel over the unix socket */

/* Standard IBM PC/AT boot keyboard report descriptor (8-byte reports:
 * modifier byte, reserved, 6 keycodes). */
static const __u8 kbd_report_desc[] = {
	0x05, 0x01,			/* USAGE_PAGE (Generic Desktop) */
	0x09, 0x06,			/* USAGE (Keyboard) */
	0xa1, 0x01,			/* COLLECTION (Application) */
	0x05, 0x07,			/*   USAGE_PAGE (Keyboard) */
	0x19, 0xe0,			/*   USAGE_MINIMUM (Keyboard LeftControl) */
	0x29, 0xe7,			/*   USAGE_MAXIMUM (Keyboard Right GUI) */
	0x15, 0x00,			/*   LOGICAL_MINIMUM (0) */
	0x25, 0x01,			/*   LOGICAL_MAXIMUM (1) */
	0x75, 0x01,			/*   REPORT_SIZE (1) */
	0x95, 0x08,			/*   REPORT_COUNT (8) */
	0x81, 0x02,			/*   INPUT (Data,Var,Abs) */
	0x95, 0x01,			/*   REPORT_COUNT (1) */
	0x75, 0x08,			/*   REPORT_SIZE (8) */
	0x81, 0x03,			/*   INPUT (Cnst,Var,Abs) - reserved */
	0x95, 0x06,			/*   REPORT_COUNT (6) */
	0x75, 0x08,			/*   REPORT_SIZE (8) */
	0x15, 0x00,			/*   LOGICAL_MINIMUM (0) */
	0x25, 0x65,			/*   LOGICAL_MAXIMUM (101) */
	0x05, 0x07,			/*   USAGE_PAGE (Keyboard) */
	0x19, 0x00,			/*   USAGE_MINIMUM (Reserved) */
	0x29, 0x65,			/*   USAGE_MAXIMUM (Keyboard Application) */
	0x81, 0x00,			/*   INPUT (Data,Ary,Abs) */
	0xc0				/* END_COLLECTION */
};

/* small name -> KEY_* table (enough for A/B probes) */
struct keymap { const char *name; __u16 code; };
static const struct keymap keymap[] = {
	{ "a", KEY_A }, { "b", KEY_B }, { "c", KEY_C }, { "d", KEY_D },
	{ "e", KEY_E }, { "f", KEY_F }, { "g", KEY_G }, { "h", KEY_H },
	{ "i", KEY_I }, { "j", KEY_J }, { "k", KEY_K }, { "l", KEY_L },
	{ "m", KEY_M }, { "n", KEY_N }, { "o", KEY_O }, { "p", KEY_P },
	{ "q", KEY_Q }, { "r", KEY_R }, { "s", KEY_S }, { "t", KEY_T },
	{ "u", KEY_U }, { "v", KEY_V }, { "w", KEY_W }, { "x", KEY_X },
	{ "y", KEY_Y }, { "z", KEY_Z },
	{ "1", KEY_1 }, { "2", KEY_2 }, { "3", KEY_3 }, { "4", KEY_4 },
	{ "5", KEY_5 }, { "6", KEY_6 }, { "7", KEY_7 }, { "8", KEY_8 },
	{ "9", KEY_9 }, { "0", KEY_0 },
	{ "space", KEY_SPACE }, { "enter", KEY_ENTER }, { "esc", KEY_ESC },
	{ "tab", KEY_TAB }, { "backspace", KEY_BACKSPACE },
	{ "up", KEY_UP }, { "down", KEY_DOWN },
	{ "left", KEY_LEFT }, { "right", KEY_RIGHT },
	{ "leftctrl", KEY_LEFTCTRL }, { "leftshift", KEY_LEFTSHIFT },
	{ "leftalt", KEY_LEFTALT }, { "leftmeta", KEY_LEFTMETA },
	{ NULL, 0 },
};

static int send_destroy_msg (int pid);

static int
lookup_key (const char *name, __u16 *out)
{
	const struct keymap *k;
	for (k = keymap; k->name; k++) {
		if (strcmp (k->name, name) == 0) {
			*out = k->code;
			return 0;
		}
	}
	return -1;
}

static int
uhid_write (int fd, const void *buf, size_t len)
{
	ssize_t n = write (fd, buf, len);
	if (n < 0 || (size_t) n != len) {
		fprintf (stderr, "uhid-kbd: uhid write failed: %s\n", strerror (errno));
		return -1;
	}
	return 0;
}

static int
uhid_send_input (int fd, const __u8 *report, __u16 size)
{
	struct {
		struct uhid_event ev;
		__u8 data[8];
	} __attribute__((packed)) buf;
	struct uhid_event *ev = &buf.ev;

	memset (&buf, 0, sizeof (buf));
	ev->type = UHID_INPUT2;
	ev->u.input2.size = size;
	memcpy (ev->u.input2.data, report, size);
	return uhid_write (fd, ev, sizeof (ev->type) + sizeof (ev->u.input2.size) + size);
}

static int
uhid_send_destroy (int fd)
{
	struct uhid_event ev;
	memset (&ev, 0, sizeof (ev));
	ev.type = UHID_DESTROY;
	return uhid_write (fd, &ev, sizeof (ev));
}

static void
sleep_ms (int ms)
{
	struct timespec ts = { .tv_sec = ms / 1000, .tv_nsec = (ms % 1000) * 1000000L };
	nanosleep (&ts, NULL);
}

/* press + release of one keycode inside an 8-byte boot report */
static int
uhid_tap_key (int fd, __u16 code)
{
	__u8 report[8] = { 0 };

	report[2] = code & 0xff;
	if (uhid_send_input (fd, report, 8) < 0)
		return -1;
	sleep_ms (30);
	memset (report, 0, sizeof (report));
	return uhid_send_input (fd, report, 8);
}

static int g_uhid_fd = -1;

static void
daemon_cleanup (int sig)
{
	if (g_uhid_fd >= 0) {
		uhid_send_destroy (g_uhid_fd);
		close (g_uhid_fd);
		g_uhid_fd = -1;
	}
	unlink (PID_PATH);
	unlink (SOCK_PATH);
	_exit (0);
}

/* invert UHID_START/OPEN/… until socket tells us to inject or quit */
static int
daemon_loop (int fd)
{
	struct uhid_event ev;
	struct sockaddr_un addr;
	int sfd, conn, cmd;
	ssize_t n;
	int rc;

	signal (SIGTERM, daemon_cleanup);
	signal (SIGINT, daemon_cleanup);
	signal (SIGPIPE, SIG_IGN);

	sfd = socket (AF_UNIX, SOCK_SEQPACKET, 0);
	if (sfd < 0) {
		perror ("uhid-kbd: socket");
		return 1;
	}
	memset (&addr, 0, sizeof (addr));
	addr.sun_family = AF_UNIX;
	strncpy (addr.sun_path, SOCK_PATH, sizeof (addr.sun_path) - 1);
	unlink (SOCK_PATH);
	if (bind (sfd, (struct sockaddr *) &addr, sizeof (addr)) < 0 || listen (sfd, 4) < 0) {
		perror ("uhid-kbd: bind/listen");
		return 1;
	}

	for (;;) {
		fd_set rfds;
		FD_ZERO (&rfds);
		FD_SET (fd, &rfds);
		FD_SET (sfd, &rfds);
		rc = select ((fd > sfd ? fd : sfd) + 1, &rfds, NULL, NULL, NULL);
		if (rc < 0) {
			if (errno == EINTR) continue;
			perror ("uhid-kbd: select");
			return 1;
		}

		if (FD_ISSET (fd, &rfds)) {
			memset (&ev, 0, sizeof (ev));
			n = read (fd, &ev, sizeof (ev));
			if (n <= 0) {
				fprintf (stderr, "uhid-kbd: uhid fd closed by kernel\n");
				g_uhid_fd = -1;
				daemon_cleanup (0);
			}
			switch (ev.type) {
			case UHID_START:
				fprintf (stderr, "uhid-kbd: UHID_START\n");
				break;
			case UHID_OPEN:
				fprintf (stderr, "uhid-kbd: UHID_OPEN (a hidrd reader attached)\n");
				break;
			case UHID_CLOSE:
				fprintf (stderr, "uhid-kbd: UHID_CLOSE\n");
				break;
			case UHID_OUTPUT:
			case UHID_GET_REPORT:
				/* boot keyboard: answer GET_REPORT with an empty report */
				if (ev.type == UHID_GET_REPORT) {
					ev.u.get_report_reply.err = -ENOSYS;
					ev.u.get_report_reply.size = 0;
					uhid_write (fd, &ev, sizeof (ev));
				}
				break;
			default:
				break;
			}
		}

		if (FD_ISSET (sfd, &rfds)) {
			conn = accept (sfd, NULL, NULL);
			if (conn < 0)
				continue;
			n = read (conn, &cmd, sizeof (cmd));
			close (conn);
			if (n != sizeof (cmd))
				continue;
			if (cmd == MSG_DESTROY) {
				daemon_cleanup (0);
			} else if (cmd >= 0 && cmd <= 0xffff) {
				uhid_tap_key (fd, (__u16) cmd);
			}
		}
	}
}

static int
cmd_create (int argc, char **argv)
{
	struct uhid_event ev;
	int fd, pid, i;
	FILE *f;	__u16 autokeys[8];
	int nkeys = 0;

	for (i = 1; i < argc; i++) {
		if (strcmp (argv[i], "--keys") == 0 && i + 1 < argc) {
			char *tok, *list = strdup (argv[++i]), *save = NULL;
			for (tok = strtok_r (list, ",", &save); tok && nkeys < 8;
			     tok = strtok_r (NULL, ",", &save)) {
				if (lookup_key (tok, &autokeys[nkeys]) < 0) {
					fprintf (stderr, "uhid-kbd: unknown key '%s'\n", tok);
					return 2;
				}
				nkeys++;
			}
			free (list);
		}
	}

	if (access (PID_PATH, F_OK) == 0) {
		fprintf (stderr, "uhid-kbd: already running (pid file %s exists); destroy first\n",
			 PID_PATH);
		return 6;
	}

	fd = open (UHID_PATH, O_RDWR | O_CLOEXEC);
	if (fd < 0) {
		fprintf (stderr, "uhid-kbd: cannot open %s: %s\n", UHID_PATH, strerror (errno));
		return 3;
	}

	memset (&ev, 0, sizeof (ev));
	ev.type = UHID_CREATE2;
	strcpy ((char *) ev.u.create2.name, DEV_NAME);
	strcpy ((char *) ev.u.create2.phys, DEV_PHYS);
	ev.u.create2.rd_size = sizeof (kbd_report_desc);
	memcpy (ev.u.create2.rd_data, kbd_report_desc, sizeof (kbd_report_desc));
	ev.u.create2.bus = BUS_USB;
	ev.u.create2.vendor = 0x1337; /* placeholder vid/pid, non-conflicting */
	ev.u.create2.product = 0x5117;
	ev.u.create2.version = 1;
	ev.u.create2.country = 0;

	if (uhid_write (fd, &ev, sizeof (ev)) < 0) {
		close (fd);
		return 3;
	}

	pid = fork ();
	if (pid < 0) {
		perror ("uhid-kbd: fork");
		uhid_send_destroy (fd);
		close (fd);
		return 3;
	}
	if (pid > 0) {
		/* parent: record pid, optionally tap keys, leave daemon alive */
		f = fopen (PID_PATH, "w");
		if (f) { fprintf (f, "%d\n", pid); fclose (f); }
		printf ("uhid-kbd: created '%s' (pid %d, descriptor %zu bytes, keys=%d)\n",
			DEV_NAME, pid, sizeof (kbd_report_desc), nkeys);
		if (nkeys) {
			sleep_ms (150); /* let hidrd/hid-generic attach first */
			for (i = 0; i < nkeys; i++)
				uhid_tap_key (fd, autokeys[i]);
		}
		close (fd);
		return 0;
	}

	/* child = daemon holding the uhid fd */
	g_uhid_fd = fd;
	setsid ();
	return daemon_loop (fd);
}

static int
read_pid (void)
{
	FILE *f = fopen (PID_PATH, "r");
	int pid = -1;
	if (!f)
		return -1;
	if (fscanf (f, "%d", &pid) != 1)
		pid = -1;
	fclose (f);
	return pid;
}

static int
cmd_destroy (void)
{
	int pid = read_pid ();
	if (pid < 0 || kill (pid, 0) < 0) {
		fprintf (stderr, "uhid-kbd: no live daemon (pid file %s)\n", PID_PATH);
		unlink (PID_PATH);
		unlink (SOCK_PATH);
		return 0; /* idempotent */
	}
	if (send_destroy_msg (pid) < 0)
		kill (pid, SIGTERM); /* fallback: signal handler also destroys */
	for (int i = 0; i < 50; i++) {
		if (kill (pid, 0) < 0)
			break;
		sleep_ms (20);
	}
	if (kill (pid, 0) == 0) {
		kill (pid, SIGKILL);
		waitpid (pid, NULL, 0);
	}
	unlink (PID_PATH);
	unlink (SOCK_PATH);
	printf ("uhid-kbd: destroyed (pid %d)\n", pid);
	return 0;
}

static int
send_destroy_msg (int pid)
{
	struct sockaddr_un addr;
	int sfd, cmd = MSG_DESTROY;
	ssize_t n;

	sfd = socket (AF_UNIX, SOCK_SEQPACKET, 0);
	if (sfd < 0)
		return -1;
	memset (&addr, 0, sizeof (addr));
	addr.sun_family = AF_UNIX;
	strncpy (addr.sun_path, SOCK_PATH, sizeof (addr.sun_path) - 1);
	if (connect (sfd, (struct sockaddr *) &addr, sizeof (addr)) < 0) {
		close (sfd);
		return -1;
	}
	n = write (sfd, &cmd, sizeof (cmd));
	close (sfd);
	return n == sizeof (cmd) ? 0 : -1;
}

static int
cmd_key (const char *name)
{
	struct sockaddr_un addr;
	int sfd;
	__u16 code;
	ssize_t n;

	if (lookup_key (name, &code) < 0) {
		fprintf (stderr, "uhid-kbd: unknown key '%s'\n", name);
		return 2;
	}
	sfd = socket (AF_UNIX, SOCK_SEQPACKET, 0);
	memset (&addr, 0, sizeof (addr));
	addr.sun_family = AF_UNIX;
	strncpy (addr.sun_path, SOCK_PATH, sizeof (addr.sun_path) - 1);
	if (sfd < 0 || connect (sfd, (struct sockaddr *) &addr, sizeof (addr)) < 0) {
		fprintf (stderr, "uhid-kbd: cannot reach daemon at %s (create first)\n", SOCK_PATH);
		return 4;
	}
	n = write (sfd, &code, sizeof (code));
	close (sfd);
	if (n != sizeof (code)) {
		fprintf (stderr, "uhid-kbd: short write to daemon\n");
		return 4;
	}
	printf ("uhid-kbd: sent key %s (code %u)\n", name, code);
	return 0;
}

int
main (int argc, char **argv)
{
	if (argc < 2) {
		fprintf (stderr, "usage: uhid-kbd create [--keys k1,k2] | destroy | key KEYNAME\n");
		return 1;
	}
	if (strcmp (argv[1], "create") == 0)
		return cmd_create (argc, argv);
	if (strcmp (argv[1], "destroy") == 0)
		return cmd_destroy ();
	if (strcmp (argv[1], "key") == 0) {
		if (argc < 3) {
			fprintf (stderr, "usage: uhid-kbd key KEYNAME\n");
			return 1;
		}
		return cmd_key (argv[2]);
	}
	fprintf (stderr, "uhid-kbd: unknown subcommand '%s'\n", argv[1]);
	return 1;
}
