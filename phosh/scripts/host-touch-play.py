#!/usr/bin/env python3
"""host-touch-play.py — 在**宿主**（平板本机）用 uinput 造一台虚拟多点触摸屏，按下发的时间轴回放手势。

为什么不在 cell 里注入 touch：droidloom 容器里**没有 /dev/uinput 也没有 /dev/input**
（`ls /dev` 无 input、`mknod c 10 223` = EPERM，见 PITFALLS #933），atouch 那套（`~/android-testkit`，uinput 虚拟触摸屏）
在 cell 内不可用。本件是宿主侧的替代注入端。

**但它到不了 droidloom 的 Android**（2026-12-14 实测，PITFALLS #932）：按住 5 s 期间 cell 侧
`dumpsys input` 仍是 `TouchStatesByDisplay: <no displays touched>`，点按也换不动 `mCurrentFocus`；
宿主 phoc/phosh 自己的客户端（phosh 是客户端）**照旧有反应** ⇒ 只看宿主截图必假绿。
⇒ 本件实用档位 = **宿主侧「点按/聚焦」**（配合 PITFALLS #760/#761：给 droidloom 窗口键盘焦点、验 phosh UI），
**不要**拿它当「Android 收到了触摸」的证据，也不要拿它做手势验收（#760：虚拟触屏滑动不触发 phoc 手势）。
要断言 Android 真收到触摸，只用 Android 侧判据（`dumpsys input` 的 `TouchStatesByDisplay` / `dumpsys window` 的 `mCurrentFocus`）。

用法（在平板上跑；坐标单位 = 屏幕像素，按真实触摸屏 ABS 范围线性换算）：

  host-touch-play.py tap   X Y [--ms 60]          # 单击
  host-touch-play.py swipe X1 Y1 X2 Y2 [--ms 300] [--steps 12]
  host-touch-play.py fling X1 Y1 X2 Y2 --velocity 3000
  host-touch-play.py hold  X Y [--ms 800] [--drag DX DY] [--drag-ms 400]
  host-touch-play.py pinch CX CY [--r1 100] [--r2 400] [--ms 400]
  host-touch-play.py burst [--seconds 20] [--seed 1] [--mode pure|ui]
                                     # 一条时间轴上连打：滑动/快滑/点击/捏合（复位复现用的混合手势）
  host-touch-play.py caps             # 打印真实触摸屏的名字与 ABS 范围（--dev 可换 event 号）

纪律：
  * 每个手势是**一次** uinput 设备生命周期（create→回放→destroy），不与真实触摸屏抢事件。
  * `--dev` 默认自动挑「名字里有 Touch、且有 ABS_MT_POSITION_X」的那台，取其 ABS 范围，保证 1:1 对屏。
  * 只注入触摸，不改任何设备状态；不做权限/系统设置动作。
退出码：0 ok；2 用法/环境（没有 /dev/uinput 或无触摸屏）；3 注入被内核拒绝。
"""
import argparse
import math
import os
import random
import sys
import time

try:
    import evdev
    from evdev import ecodes as e
except Exception:  # noqa: BLE001
    sys.stderr.write("host-touch-play: 缺 python3-evdev\n")
    sys.exit(2)


def die(msg, rc=2):
    sys.stderr.write("host-touch-play: " + msg.rstrip() + "\n")
    sys.exit(rc)


def find_touch(dev=None):
    if dev:
        try:
            d = evdev.InputDevice(dev)
        except Exception as exc:  # noqa: BLE001
            die(f"打不开 {dev}: {exc}")
        return d
    for path in evdev.list_devices():
        try:
            d = evdev.InputDevice(path)
        except Exception:  # noqa: BLE001
            continue
        caps = d.capabilities(absinfo=True)
        absx = caps.get(e.EV_ABS) or []
        codes = [c for c, _ in absx]
        if e.ABS_MT_POSITION_X in codes and e.ABS_MT_POSITION_Y in codes and "ouch" in d.name:
            return d
    # 兜底：任意一台带 MT 坐标的设备
    for path in evdev.list_devices():
        try:
            d = evdev.InputDevice(path)
        except Exception:  # noqa: BLE001
            continue
        codes = [c for c, _ in (d.capabilities(absinfo=True).get(e.EV_ABS) or [])]
        if e.ABS_MT_POSITION_X in codes and e.ABS_MT_POSITION_Y in codes:
            return d
    die("没找到真实触摸屏（--dev 指定 /dev/input/eventN）")


def ranges(d):
    info = {}
    for code, ai in d.capabilities(absinfo=True).get(e.EV_ABS, []):
        info[code] = (ai.min, ai.max)
    return info


class Screen:
    """真实触摸屏的 ABS 范围 → 像素坐标换算 + 虚拟设备创建。"""

    def __init__(self, dev=None, width=1904, height=3042):
        d = find_touch(dev)
        r = ranges(d)
        self.name = d.name
        self.ax = r.get(e.ABS_MT_POSITION_X) or r.get(e.ABS_X) or (0, 19040)
        self.ay = r.get(e.ABS_MT_POSITION_Y) or r.get(e.ABS_Y) or (0, 30400)
        d.close()
        if not os.access("/dev/uinput", os.W_OK):
            die("/dev/uinput 不可写（需要 root 或 input 组）")
        caps = {
            # 本机 python3-evdev 的 UInput 收 (code, (val,min,max,fuzz,flat,res))，不是 uinput 五元组
            e.EV_ABS: [
                (e.ABS_MT_SLOT, (0, 0, 9, 0, 0, 0)),
                (e.ABS_MT_TRACKING_ID, (0, 0, 65535, 0, 0, 0)),
                (e.ABS_MT_POSITION_X, (0, self.ax[0], self.ax[1], 0, 0, 0)),
                (e.ABS_MT_POSITION_Y, (0, self.ay[0], self.ay[1], 0, 0, 0)),
                (e.ABS_MT_TOUCH_MAJOR, (0, 0, 255, 0, 0, 0)),
                (e.ABS_MT_PRESSURE, (0, 0, 1, 0, 0, 0)),
            ],
            e.EV_KEY: [e.BTN_TOUCH],
        }
        self.ui = evdev.UInput(caps, name="elden-host-touch", input_props=[e.INPUT_PROP_DIRECT],
                               version=1)
        self.w = float(width)
        self.h = float(height)

    def px(self, x, y):
        ax0, ax1 = self.ax
        ay0, ay1 = self.ay
        return (int(ax0 + x * (ax1 - ax0) / self.w), int(ay0 + y * (ay1 - ay0) / self.h))

    # ── 轨迹回放（单指或双指）：frames = [(t_ms, [(slot, x, y, down), ...]), ...]
    def play(self, frames, t0=None):
        u = self.ui
        down_slots = set()
        t0 = time.monotonic() if t0 is None else t0
        for t_ms, pts in frames:
            dt = t0 + t_ms / 1000.0 - time.monotonic()
            if dt > 0:
                time.sleep(dt)
            for slot, x, y, down in pts:
                ax, ay = self.px(x, y)
                u.write(e.EV_ABS, e.ABS_MT_SLOT, slot)
                if down and slot not in down_slots:
                    u.write(e.EV_ABS, e.ABS_MT_TRACKING_ID, 1000 + slot)
                    down_slots.add(slot)
                    if len(down_slots) == 1:
                        u.write(e.EV_KEY, e.BTN_TOUCH, 1)
                u.write(e.EV_ABS, e.ABS_MT_POSITION_X, ax)
                u.write(e.EV_ABS, e.ABS_MT_POSITION_Y, ay)
                u.write(e.EV_ABS, e.ABS_MT_TOUCH_MAJOR, 40)
                u.write(e.EV_ABS, e.ABS_MT_PRESSURE, 1)
                u.write(e.EV_SYN, e.SYN_REPORT, 0)
                if not down and slot in down_slots:
                    u.write(e.EV_ABS, e.ABS_MT_SLOT, slot)
                    u.write(e.EV_ABS, e.ABS_MT_TRACKING_ID, -1)
                    u.write(e.EV_SYN, e.SYN_REPORT, 0)
                    down_slots.discard(slot)
                    if not down_slots:
                        u.write(e.EV_KEY, e.BTN_TOUCH, 0)
                        u.write(e.EV_SYN, e.SYN_REPORT, 0)
        # 收尾：任何还按着的都抬起
        for slot in sorted(down_slots):
            u.write(e.EV_ABS, e.ABS_MT_SLOT, slot)
            u.write(e.EV_ABS, e.ABS_MT_TRACKING_ID, -1)
            u.write(e.EV_SYN, e.SYN_REPORT, 0)
        if down_slots:
            u.write(e.EV_KEY, e.BTN_TOUCH, 0)
            u.write(e.EV_SYN, e.SYN_REPORT, 0)
        u.syn()

    def close(self):
        try:
            self.ui.close()
        except Exception:  # noqa: BLE001
            pass


# ── 轨迹生成 ─────────────────────────────────────────────────────────────────────
def swipe_frames(x1, y1, x2, y2, ms=300, steps=12, slot=0):
    frames = [(0, [(slot, x1, y1, True)])]
    for i in range(1, steps + 1):
        f = i / steps
        frames.append((int(ms * f), [(slot, x1 + (x2 - x1) * f, y1 + (y2 - y1) * f, True)]))
    frames.append((ms + 20, [(slot, x2, y2, False)]))
    return frames


def tap_frames(x, y, ms=60, slot=0):
    return [(0, [(slot, x, y, True)]), (ms, [(slot, x, y, False)])]


def hold_frames(x, y, ms=800, dx=0, dy=0, drag_ms=400, slot=0):
    frames = [(0, [(slot, x, y, True)]), (ms, [(slot, x, y, True)])]
    if dx or dy:
        steps = 10
        for i in range(1, steps + 1):
            f = i / steps
            frames.append((ms + int(drag_ms * f), [(slot, x + dx * f, y + dy * f, True)]))
        x, y = x + dx, y + dy
        ms = ms + drag_ms
    frames.append((ms + 30, [(slot, x, y, False)]))
    return frames


def pinch_frames(cx, cy, r1=100, r2=400, ms=400, steps=10):
    frames = []
    for i in range(steps + 1):
        f = i / steps
        r = r1 + (r2 - r1) * f
        t = int(ms * f)
        frames.append((t, [(0, cx - r, cy, True), (1, cx + r, cy, True)]))
    frames.append((ms + 30, [(0, cx - r2, cy, False), (1, cx + r2, cy, False)]))
    return frames


def burst_frames(seconds=20, seed=1, mode="pure", w=1904, h=3042):
    """一条时间轴上连打手势；mode=ui 时避免落在系统手势区（左右 40px / 底部 80px）。"""
    rnd = random.Random(seed)
    frames = []
    t = 0
    x0, x1 = 120, w - 120
    y0, y1 = 200, h - 200
    if mode == "ui":
        x0, x1 = 60, w - 60
        y0, y1 = 260, h - 260
    kinds = ["swipe", "fling", "tap", "pinch", "hold"]
    while t < seconds * 1000:
        kind = rnd.choice(kinds)
        xa = rnd.uniform(x0, x1)
        ya = rnd.uniform(y0, y1)
        if kind == "tap":
            g = tap_frames(xa, ya, ms=60)
        elif kind == "pinch":
            g = pinch_frames(xa, ya, r1=120, r2=rnd.uniform(260, 420), ms=400)
        elif kind == "hold":
            g = hold_frames(xa, ya, ms=700, dx=rnd.uniform(-120, 120), dy=rnd.uniform(-200, 200))
        else:
            dx = rnd.uniform(-400, 400)
            dy = rnd.choice([-1, 1]) * rnd.uniform(300, 900)
            xb = max(x0, min(x1, xa + dx))
            yb = max(y0, min(y1, ya + dy))
            if kind == "fling":
                dist = math.hypot(xb - xa, yb - ya) or 1
                ms = max(60, int(dist / 3000 * 1000))
                g = swipe_frames(xa, ya, xb, yb, ms=ms, steps=8)
            else:
                g = swipe_frames(xa, ya, xb, yb, ms=rnd.choice([250, 400, 700]), steps=12)
        for (gt, pts) in g:
            frames.append((t + gt, pts))
        t += g[-1][0] + rnd.choice([250, 500, 900])
    return frames


def main():
    ap = argparse.ArgumentParser(prog="host-touch-play", description="宿主侧 uinput 触摸手势回放")
    ap.add_argument("--dev")
    ap.add_argument("--screen", default="1904x3042", help="屏幕像素尺寸（与 grim 输出一致）")
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("caps")
    p = sub.add_parser("tap"); p.add_argument("x", type=float); p.add_argument("y", type=float)
    p.add_argument("--ms", type=int, default=60)
    p = sub.add_parser("swipe")
    for a in ("x1", "y1", "x2", "y2"):
        p.add_argument(a, type=float)
    p.add_argument("--ms", type=int, default=300); p.add_argument("--steps", type=int, default=12)
    p = sub.add_parser("fling")
    for a in ("x1", "y1", "x2", "y2"):
        p.add_argument(a, type=float)
    p.add_argument("--velocity", type=float, default=3000)
    p = sub.add_parser("hold"); p.add_argument("x", type=float); p.add_argument("y", type=float)
    p.add_argument("--ms", type=int, default=800); p.add_argument("--drag", nargs=2, type=float)
    p.add_argument("--drag-ms", type=int, default=400)
    p = sub.add_parser("pinch"); p.add_argument("cx", type=float); p.add_argument("cy", type=float)
    p.add_argument("--r1", type=float, default=100); p.add_argument("--r2", type=float, default=400)
    p.add_argument("--ms", type=int, default=400)
    p = sub.add_parser("burst"); p.add_argument("--seconds", type=float, default=20)
    p.add_argument("--seed", type=int, default=1); p.add_argument("--mode", default="pure",
                                                                 choices=["pure", "ui"])
    a = ap.parse_args()

    if a.cmd == "caps":
        s = Screen.__new__(Screen)
        d = find_touch(a.dev)
        print(f"name={d.name} abs={ {e.ABS[k]: v for k, v in ranges(d).items() if k in (e.ABS_MT_POSITION_X, e.ABS_MT_POSITION_Y)} }")
        d.close()
        return 0
    try:
        w, h = (int(v) for v in a.screen.lower().split("x"))
    except Exception:  # noqa: BLE001
        die("--screen 需要 WxH，例 1904x3042")
    s = Screen(a.dev, w, h)
    try:
        if a.cmd == "tap":
            s.play(tap_frames(a.x, a.y, a.ms))
        elif a.cmd == "swipe":
            s.play(swipe_frames(a.x1, a.y1, a.x2, a.y2, a.ms, a.steps))
        elif a.cmd == "fling":
            dist = math.hypot(a.x2 - a.x1, a.y2 - a.y1) or 1
            ms = max(40, int(dist / a.velocity * 1000))
            s.play(swipe_frames(a.x1, a.y1, a.x2, a.y2, ms, 8))
        elif a.cmd == "hold":
            dx, dy = a.drag if a.drag else (0, 0)
            s.play(hold_frames(a.x, a.y, a.ms, dx, dy, a.drag_ms))
        elif a.cmd == "pinch":
            s.play(pinch_frames(a.cx, a.cy, a.r1, a.r2, a.ms))
        elif a.cmd == "burst":
            fr = burst_frames(a.seconds, a.seed, a.mode)
            s.play(fr)
            print(f"burst: {len(fr)} frames over {fr[-1][0] / 1000.0:.1f}s (seed {a.seed}, mode {a.mode})")
    finally:
        s.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
