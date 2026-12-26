/*
 * xwin_capture.c — 从 X11 侧抓一个**顶层窗口自身**的画面（2026-12-05 第十八轮 lane c）
 *
 * 为什么不用 ffmpeg -f x11grab：ATL 跑在 vscreen 的 sway（headless）里，客户端是 Xwayland 的
 * X11 客户。Xwayland 是 rootless：顶层窗口各自被重定向成 wl_surface，X 根窗口上**没有**它们的内容
 * ⇒ x11grab 抓到的是空根窗口（实测：跑 gles3jni 与空屏两帧逐字节同大小）。要拿客户端真正画出来的
 * 像素，必须走 Composite 的窗口 pixmap。
 *
 * 用法：xwin_capture <dpy> <name 子串> <out.ppm>
 *   退出码 0 = 抓到并写出；1 = 找不到窗口；2 = 抓不到 pixmap
 */
#include <X11/Xlib.h>
#include <X11/Xutil.h>
#include <X11/extensions/Xcomposite.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>

/* 找「面积最大的可见顶层窗」：@any 用它（APK 的窗标题五花八门，不能靠名字猜） */
static Window find_largest(Display *dpy, Window root)
{
	Window r, parent, *kids = NULL, best = 0;
	unsigned int n = 0;
	long best_area = 0;
	if (!XQueryTree(dpy, root, &r, &parent, &kids, &n))
		return 0;
	for (unsigned int i = 0; i < n; i++) {
		XWindowAttributes a;
		if (!XGetWindowAttributes(dpy, kids[i], &a) || a.map_state != IsViewable)
			continue;
		char *name = NULL;
		int named = XFetchName(dpy, kids[i], &name) && name && *name;
		if (name)
			XFree(name);
		if (!named)
			continue;   /* 没有名字的多半是 Xwayland/sway 自己的壳 */
		long area = (long)a.width * a.height;
		if (area > best_area) {
			best_area = area;
			best = kids[i];
		}
	}
	if (kids)
		XFree(kids);
	return best;
}

static Window find_by_name(Display *dpy, Window root, const char *needle)
{
	Window r, parent, *kids = NULL;
	unsigned int n = 0;
	Window hit = 0;
	if (!XQueryTree(dpy, root, &r, &parent, &kids, &n))
		return 0;
	for (unsigned int i = 0; i < n && !hit; i++) {
		char *name = NULL;
		if (XFetchName(dpy, kids[i], &name) && name) {
			if (strcasestr(name, needle)) {
				XWindowAttributes a;
				if (XGetWindowAttributes(dpy, kids[i], &a) && a.map_state == IsViewable)
					hit = kids[i];
			}
			XFree(name);
		}
		if (!hit)
			hit = find_by_name(dpy, kids[i], needle);
	}
	if (kids)
		XFree(kids);
	return hit;
}

int main(int argc, char **argv)
{
	if (argc != 4) {
		fprintf(stderr, "usage: %s <dpy> <name-substr> <out.ppm>\n", argv[0]);
		return 2;
	}
	Display *dpy = XOpenDisplay(argv[1]);
	if (!dpy) {
		fprintf(stderr, "cannot open display %s\n", argv[1]);
		return 2;
	}
	Window root = DefaultRootWindow(dpy);
	Window win = strcmp(argv[2], "@any") ? find_by_name(dpy, root, argv[2]) : find_largest(dpy, root);
	if (!win) {
		fprintf(stderr, "window with name containing '%s' not found\n", argv[2]);
		XCloseDisplay(dpy);
		return 1;
	}
	XWindowAttributes a;
	XGetWindowAttributes(dpy, win, &a);
	/* 已经是重定向的窗口（Xwayland rootless）可以直接取 pixmap；不是就先做自动重定向 */
	Pixmap pm = XCompositeNameWindowPixmap(dpy, win);
	if (!pm) {
		XCompositeRedirectWindow(dpy, win, CompositeRedirectAutomatic);
		XSync(dpy, False);
		pm = XCompositeNameWindowPixmap(dpy, win);
	}
	if (!pm) {
		fprintf(stderr, "XCompositeNameWindowPixmap failed for 0x%lx\n", win);
		XCloseDisplay(dpy);
		return 2;
	}
	XImage *img = XGetImage(dpy, pm, 0, 0, a.width, a.height, AllPlanes, ZPixmap);
	if (!img) {
		fprintf(stderr, "XGetImage failed\n");
		return 2;
	}
	FILE *f = fopen(argv[3], "wb");
	if (!f) {
		perror("fopen");
		return 2;
	}
	fprintf(f, "P6\n%u %u\n255\n", a.width, a.height);
	for (int y = 0; y < a.height; y++) {
		for (int x = 0; x < a.width; x++) {
			unsigned long p = XGetPixel(img, x, y);
			unsigned char rgb[3] = {(p >> 16) & 0xff, (p >> 8) & 0xff, p & 0xff};
			fwrite(rgb, 1, 3, f);
		}
	}
	fclose(f);
	char *wname = NULL;
	XFetchName(dpy, win, &wname);
	printf("captured 0x%lx \"%s\" %dx%d -> %s\n", win, wname ? wname : "(noname)", a.width,
	       a.height, argv[3]);
	if (wname)
		XFree(wname);
	XDestroyImage(img);
	XCloseDisplay(dpy);
	return 0;
}
