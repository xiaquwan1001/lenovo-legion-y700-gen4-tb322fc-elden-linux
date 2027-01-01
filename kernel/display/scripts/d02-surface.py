#!/usr/bin/env python3
"""D02 inert gesture surface and disposable GTK entry. Private rehearsal only."""
import os
from pathlib import Path
import re
import signal
import sys
import time

if (not os.geteuid() or not os.getegid() or os.environ.get('XDG_RUNTIME_DIR') != '/tmp/d02'
        or os.environ.get('WAYLAND_DISPLAY') != 'inner'
        or not Path('/test/test-d02-surface.py').is_file() or Path('/run').exists()
        or not Path('/tmp/d02/inner').is_socket() or Path('/dev/input').exists()):
    raise SystemExit('only inside test-d02-surface.sh')

import gi

from gi.repository import Gio, GLib

# Importing the PyGObject GTK override can open Wayland and wait for
# a compositor reply before the first D-Bus check. Only the UI needs GTK.
OBSERVER = sys.argv[1:] == ['--observe']
if not OBSERVER:
    gi.require_version('Gtk', '4.0')
    gi.require_version('GdkWayland', '4.0')
    gi.require_version('GLibUnix', '2.0')
    from gi.repository import GdkWayland, GLibUnix, Gtk

SM = 'org.gnome.SessionManager'
SS = 'org.gnome.ScreenSaver'
OSK = 'sm.puri.OSK0'
BUS = 'org.freedesktop.DBus'
IDLE = (8,)
CELLS = {'TL': (0, 0), 'TR': (4, 0), 'BR': (4, 4), 'BL': (0, 4), 'C': (2, 2)}
CUES = tuple(CELLS) * 2 + ('DUAL', 'SWIPE')
SECONDS = (7,) * 10 + (12, 12)
CODE = 'vv'


class Stop(Exception):
    pass


def require(condition, reason):
    if not condition:
        raise Stop(reason)


class Session:
    """Use one bus connection and only our own cookie, never change the idle setting."""
    def __init__(self):
        self.bus = Gio.bus_get_sync(Gio.BusType.SESSION)
        self.owners = {BUS: BUS}
        for name in (SM, SS, OSK):
            peer = self.owner(name)
            uid, = self.call(BUS, 'GetConnectionUnixUser', '(u)', '(s)', (peer,))
            require(uid == os.geteuid(), 'service uid')
            self.owners[name] = peer
        self.cookie = None

    def call(self, name, method, result, sig='()', args=(), iface=None):
        reply = self.bus.call_sync(self.owners[name], '/' + name.replace('.', '/'), iface or name,
                                   method, GLib.Variant(sig, args), GLib.VariantType.new(result),
                                   Gio.DBusCallFlags.NO_AUTO_START, 500, None)
        return reply.unpack()

    def owner(self, name):
        return self.call(BUS, 'GetNameOwner', '(s)', '(s)', (name,))[0]

    def idle(self):
        return self.call(SM, 'IsInhibited', '(b)', '(u)', IDLE)[0]

    def check(self, held):
        for name in (SM, SS, OSK):
            require(self.owners[name] == self.owner(name), 'owner')
        require(self.idle() is held, 'idle')
        require(not self.call(SS, 'GetActive', '(b)')[0], 'blank')
        visible, = self.call(OSK, 'Get', '(v)', '(ss)', (OSK, 'Visible'), 'org.freedesktop.DBus.Properties')
        require(type(visible) is bool, 'visibility')
        return visible

    def acquire(self):
        require(not self.check(False), 'busy')
        self.cookie, = self.call(SM, 'Inhibit', '(u)', '(susu)', ('io.elden.D02', 0, 'D02 touch', *IDLE))
        require(self.cookie, 'cookie')
        require(not self.check(True), 'busy')

    def release(self):
        if self.cookie:
            self.call(SM, 'Uninhibit', '()', '(u)', (self.cookie,))
            # Error exits may destroy the entry with the OSK still showing.
            # Wait for its animation only after releasing our own cookie. This
            # post-close check cannot supply the in-window empty-hidden event.
            deadline = time.monotonic() + 2
            while self.check(False):
                require(time.monotonic() < deadline, 'not-hidden')
                time.sleep(.05)


def owners(session):
    return [session.owners[name] for name in (SM, SS, OSK)]


def observe():
    """A separate connection across the lifetime of the UI, never a root bus client."""
    session = Session()
    phases = {'initial': False, 'ready': True, 'keyboard': True, 'restored': False}
    while request := os.read(0, 129):
        match = re.fullmatch(rb'([0-9a-f]{32}) (initial|ready|keyboard|restored)\n', request)
        require(match, 'observer command')
        require(not session.check(phases[match[2].decode()]), 'busy')
        print(match[1].decode(), *owners(session), flush=True)
    return 0


class Surface:
    def __init__(self, tag, seconds=SECONDS, expected=None):
        self.seconds = seconds
        require(re.fullmatch('[a-f0-9]{32}', tag), 'tag')
        self.tag = tag
        self.loop = GLib.MainLoop()
        self.session = Session()
        if expected is not None:
            require(owners(self.session) == expected, 'changed owners')
        self.window = Gtk.Window(title='D02 · OFFLINE ONLY', decorated=False, default_width=360, default_height=600)
        self.window.connect('close-request', lambda *_: self.stop('close'))
        self.grid = Gtk.Grid(column_homogeneous=True, row_homogeneous=True)
        # GtkGrid skips empty tracks, even in homogeneous mode.
        self.grid.attach(Gtk.Label(), 1, 3, 1, 1)
        self.grid.attach(Gtk.Label(), 3, 3, 1, 1)
        self.label = Gtk.Label(justify=Gtk.Justification.CENTER)
        self.grid.attach(self.label, 0, 1, 5, 1)
        self.label.set_text('请勿触屏 · 等待采集开始')
        self.dots = {}
        for target, (x, y) in CELLS.items():
            dot = Gtk.Label()
            self.grid.attach(dot, x, y, 1, 1)
            self.dots[target] = dot
        self.window.set_child(self.grid)
        self.entry = None
        self.hidden_since = None
        self.stage = 'opening'
        self.error = None
        self.index = 0
        self.deadline = time.monotonic() + 7

    def event(self, action):
        print('OFFLINE_ONLY', self.tag, action, time.time_ns(), flush=True)

    def stop(self, error):
        self.error = self.error or error
        self.loop.quit()
        return True

    def geometry(self):
        win = self.window
        display = win.get_display()
        monitors = display.get_monitors()
        require(isinstance(display, GdkWayland.WaylandDisplay) and monitors.get_n_items() == 1, 'display')
        rect = monitors.get_item(0).get_geometry()
        require(rect.width >= 360 and abs(rect.width / rect.height - 1904 / 3040) < .003, 'portrait')
        return (win.get_mapped() and win.is_active() and win.is_fullscreen()
                and (win.get_width(), win.get_height()) == (rect.width, rect.height))

    def cue(self):
        for dot in self.dots.values():
            dot.set_text('')
        if self.index == len(CUES):
            self.label.set_text('请勿触屏 · 等待采集结束与复核')
            self.stage = 'rest'
            self.event('rest')
            return
        target = CUES[self.index]
        if target in self.dots:
            text = '轻点圆心一次，抬手等下一点'
            self.dots[target].set_markup('<span size="32000">⊙</span>')
        elif target == 'DUAL':
            text = '屏内双指同时外移\n各超过一成屏宽，然后抬手'
        else:
            text = '单指从屏内左侧平滑划到右侧，\n超过半屏后抬手'
        self.label.set_text(f'{self.index + 1} / 12\n{text}')
        self.next_cue += self.seconds[self.index]
        self.index += 1
        self.event('cue-' + target)

    def keyboard(self, now):
        # No editable, buttons or keyboard focus on the gesture page.
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=18, margin_top=40,
                      margin_start=32, margin_end=32, valign=Gtk.Align.START)
        self.entry = Gtk.Entry(height_request=64, input_hints=Gtk.InputHints.PRIVATE | Gtk.InputHints.NO_SPELLCHECK)
        self.entry.set_enable_undo(False)
        # A press must not steal focus (and hide the OSK) before release activates the button.
        self.clear = Gtk.Button(label='核对回显后清空并收起', height_request=64, sensitive=False, focus_on_click=False)
        self.clear.connect('clicked', self.clear_text)
        box.append(Gtk.Label(label=f'仅输入测试串 {CODE}，勿输入其他信息'))
        box.append(self.entry)
        box.append(self.clear)
        self.window.set_child(box)
        require(self.entry.grab_focus(), 'focus')
        self.stage = 'showing'
        self.deadline = now + 140
        self.event('entry')

    def clear_text(self, *_):
        if self.stage != 'echo' or self.entry.get_text() != CODE:
            return self.stop('wrong-echo')
        self.entry.set_text('')
        if not self.clear.grab_focus():
            return self.stop('focus')
        self.entry.set_sensitive(False)
        self.clear.set_sensitive(False)
        self.stage = 'hiding'
        self.event('cleared')

    def step(self):
        require(time.monotonic() < self.deadline, 'timeout')
        if not self.geometry():
            require(self.stage == 'opening', 'surface-lost')
            return
        visible = self.session.check(True)
        now = time.monotonic()
        require(now < self.deadline, 'timeout')
        if self.entry is None:
            require(not visible, 'early-osk')
            for target, (x, y) in CELLS.items():
                ok, bounds = self.dots[target].compute_bounds(self.window)
                require(ok and abs(bounds.get_center().x / self.window.get_width() - (x + .5) / 5) < .01
                        and abs(bounds.get_center().y / self.window.get_height() - (y + .5) / 5) < .01, 'targets')
        if self.stage == 'opening':
            self.stage = 'ready'
            self.deadline = now + 25
            self.event('ready')
        try:
            data = os.read(0, 128)
        except BlockingIOError:
            data = None
        if data is not None:
            require(data, 'eof')
            if self.stage == 'ready' and data == f'{self.tag} begin\n'.encode():
                self.stage = 'gestures'
                self.deadline = now + 200
                self.next_cue = now
            elif self.stage == 'rest' and data == f'{self.tag} verified\n'.encode():
                self.keyboard(now)
                return
            else:
                raise Stop('order')
        if self.stage == 'gestures' and now >= self.next_cue:
            require(now - self.next_cue < 1, 'late')
            self.cue()
        elif self.stage == 'showing':
            require(not self.entry.get_text(), 'early-input')
            if visible:
                self.stage = 'typing'
                self.event('shown')
        elif self.stage in ('typing', 'echo'):
            require(visible, 'early-hide')
            text = self.entry.get_text()
            require(CODE.startswith(text) and (self.stage != 'echo' or text == CODE), 'wrong-echo')
            if text == CODE and self.stage == 'typing':
                self.stage = 'echo'
                self.clear.set_sensitive(True)
                self.event('echo')
        elif self.stage == 'hiding':
            require(not self.entry.get_text(), 'not-empty')
            # Visible changes at the start of the animation. A stable false is
            # stronger than one sample; the fixture also checks role teardown.
            if not visible and self.hidden_since is None:
                self.hidden_since = now
            if self.hidden_since is not None:
                require(not visible, 'reshown')
                if now - self.hidden_since < 1:
                    return
                self.stage = 'done'
                self.event('empty-hidden')
                self.loop.quit()

    def tick(self):
        try:
            self.step()
        except Stop as exc:
            self.stop(str(exc))
        except GLib.Error:
            self.stop('bus')
        except Exception:
            self.stop('internal')
            raise
        return True

    def run(self):
        os.set_blocking(0, False)
        for sig in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
            GLibUnix.signal_add(GLib.PRIORITY_HIGH, sig, self.stop, 'signal')
        try:
            self.session.acquire()
            self.window.fullscreen()
            self.window.present()
            GLib.timeout_add(100, self.tick)
            self.loop.run()
        except (Stop, GLib.Error) as exc:
            self.error = str(exc) if isinstance(exc, Stop) else 'bus'
        finally:
            if self.entry is not None:
                self.entry.set_text('')
            self.window.destroy()
            self.window.get_display().sync()
            try:
                self.session.release()
            except (GLib.Error, Stop):
                self.event('release-failed')
                self.error = self.error or 'release'
        if self.error or self.stage != 'done':
            self.event('stop-' + (self.error or 'incomplete'))
            return 65
        self.event('closed')
        return 0


if __name__ == '__main__':
    if OBSERVER:
        sys.exit(observe())
    sys.exit(Surface(sys.argv[1], expected=sys.argv[2:] or None).run())
