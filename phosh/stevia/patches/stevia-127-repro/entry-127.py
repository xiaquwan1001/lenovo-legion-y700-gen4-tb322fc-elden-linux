#!/usr/bin/env python3
"""entry-127.py - minimal GTK4 text entry used to reproduce stevia#127.

The entry requests `zwp_text_input_v3` (GTK4 does this for every editable
widget).  With an OSK that speaks `zwp_input_method_v2` (phosh-osk-stevia),
the compositor relays the text input to the OSK, and the OSK's own
`input_method` object becomes "active" - that is the state stevia#127 needs.

Every buffer change is printed to stdout as `TEXT <monotonic> <repr>`, so the
result of pressing the keypad backspace key is visible without a screenshot.

Usage:
    entry-127.py [--purpose digits|number|free] [--text INITIAL] [--fullscreen]
                 [--cursor end|start]

`--cursor` moves the caret (and clears the select-all that GTK applies when an
entry receives focus) so a backspace has an unambiguous effect.

Clicks/taps are printed as `CLICK <monotonic> <x> <y>` (window coordinates) so
the test harness can calibrate injected touch coordinates.

Exit with Ctrl-C (or kill) - the process is meant to be driven from a script.
"""

import sys
import time

import gi

gi.require_version("Gtk", "4.0")
from gi.repository import GLib, Gtk  # noqa: E402

PURPOSES = {
    "free": Gtk.InputPurpose.FREE_FORM,
    "digits": Gtk.InputPurpose.DIGITS,
    "number": Gtk.InputPurpose.NUMBER,
}


def log(line):
    print(f"{line}", flush=True)


class App(Gtk.Application):
    def __init__(self, purpose, text, fullscreen, cursor_start):
        super().__init__(application_id="org.elden.Entry127")
        self.purpose = purpose
        self.initial = text
        self.fullscreen = fullscreen
        self.cursor_start = cursor_start
        self.entry = None

    def do_activate(self):
        win = Gtk.ApplicationWindow(application=self, title="entry-127")
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        box.set_margin_top(24)
        box.set_margin_start(24)
        box.set_margin_end(24)
        win.set_child(box)

        entry = Gtk.Entry()
        entry.set_hexpand(True)
        entry.set_input_purpose(self.purpose)
        entry.set_text(self.initial)
        entry.set_placeholder_text("entry-127")
        box.append(entry)
        self.entry = entry

        status = Gtk.Label(label=f"purpose={self.purpose.value_name}")
        status.set_xalign(0)
        box.append(status)

        def on_changed(e):
            text = e.get_text()
            log(f"TEXT {time.monotonic():.3f} {text!r}")
            status.set_text(f"purpose={self.purpose.value_name} len={len(text)}")

        entry.connect("changed", on_changed)
        entry.connect("notify::has-focus", self._on_focus_changed)

        click = Gtk.GestureClick()
        click.connect("pressed", self._on_click)
        win.add_controller(click)

        if self.fullscreen:
            win.fullscreen()
        win.present()
        entry.grab_focus()
        GLib.timeout_add(600, lambda: (self._place_cursor(entry), False)[1])
        log(f"READY {time.monotonic():.3f} purpose={self.purpose.value_name}")


    def _on_focus_changed(self, w, _pspec):
        log(f"FOCUS {time.monotonic():.3f} {w.has_focus()}")
        if w.has_focus():
            self._place_cursor(w)

    def _place_cursor(self, w):
        w.select_region(0, 0)
        w.set_position(0 if self.cursor_start else len(w.get_text()))

    def _on_click(self, gesture, n_press, x, y):
        log(f"CLICK {time.monotonic():.3f} {x:.1f} {y:.1f} n_press={n_press}")


def main(argv):
    purpose = Gtk.InputPurpose.FREE_FORM
    text = ""
    fullscreen = False
    cursor_start = False
    args = argv[1:]
    while args:
        a = args.pop(0)
        if a == "--purpose":
            purpose = PURPOSES[args.pop(0)]
        elif a == "--text":
            text = args.pop(0)
        elif a == "--fullscreen":
            fullscreen = True
        elif a == "--cursor":
            cursor_start = args.pop(0) == "start"
        else:
            sys.stderr.write(f"unknown argument: {a}\n")
            return 2
    app = App(purpose, text, fullscreen, cursor_start)
    return app.run([])


if __name__ == "__main__":
    sys.exit(main(sys.argv))
