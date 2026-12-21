# nav-gdk-client — patched-GDK navigation-intent client (GTK4, local, not sent)

Purpose: minimal GTK4 app that exercises the **public GDK API** added by
`patches-userland/wayland-nav-gdk-20261219/0001-gdk-wayland-add-wp-navigation-intent-v1.patch`:

- signal `GdkSurface::navigation-intent(direction)` (`GdkNavigationDirection`)
- `gdk_surface_set_navigation_availability (surface, direction, availability)`
- enums `GdkNavigationDirection` / `GdkNavigationAvailability`

It deliberately does **not** bind `wp_navigation_intent_manager_v1` itself. The old
`wayland-nav-toy-gtk-20261219` client does, and on patched GDK it would create a second
per-surface object for the same `wl_surface`, triggering `error.navigation_intent_exists`.
Use `nav-gdk-client` with patched GDK; use `nav-toy-gtk` only with unpatched GDK.

## Content

- `main.c`: two-page state machine.
  - page 0: back unavailable, forward available.
  - page 1: back available, forward unavailable.
  - On map it grabs the window's `GdkSurface` via `gtk_native_get_surface()`, connects
    `::navigation-intent`, and reports the initial availability.
  - Page switches call `gdk_surface_set_navigation_availability()` for both directions and log
    `set_navigation_availability: back=... forward=... (call #N)`.
  - `::navigation-intent` logs and switches pages.
  - 1.5 s after activation it logs `post-start check: ... set_availability_calls=N intent_events=M`.
- `build.sh`: compiles/links against `out/wayland-nav-gdk-20261219/build-host` using the
  build-host `meson-uninstalled/gtk4-uninstalled.pc` (GTK 4.25.2 + subproject glib/pango) and
  embeds an rpath for the build-host shared libraries. It refuses an unpatched GTK source tree.

## Build and run

```sh
sh patches-userland/wayland-nav-gdk-client-20261219/build.sh
# headless smoke on a compositor without wp_navigation_intent_manager_v1 (headless sway via vscreen):
vscreen exec lob-render --transient -- sh -c \
  'RUN=/tmp/vscreen/lob-render/run; \
   WD=$(sed -n "s/.*Running compositor on wayland display .\(wayland-[0-9]*\).*/\1/p" /tmp/vscreen/lob-render/sway.log|tail -1); \
   XDG_RUNTIME_DIR=$RUN WAYLAND_DISPLAY=$WD WAYLAND_DEBUG=1 \
   timeout -k 5 4 out/wayland-nav-gdk-client-20261219/nav-gdk-client'
```

Expected on a no-protocol compositor: logs `attached GdkSurface ...`, `set_navigation_availability:
back=... forward=... (call #1)`, `post-start check: ...`, stays alive until `timeout` kills it
(rc=124 is timeout, not a crash); `WAYLAND_DEBUG=1` registry output shows no
`wp_navigation_intent_manager_v1` global. With a v2 compositor (A1 phoc prototype) the same
binary should receive `::navigation-intent` events.

## Not done

- No roundtrip with a v2 compositor was attempted here (depends on A1 phoc v2 prototype).
- Only x86_64 host build; no arm64 cross build.
