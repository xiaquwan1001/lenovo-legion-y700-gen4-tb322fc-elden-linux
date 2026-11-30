<!-- 用法：第 5 行 = Title 框（单行）；第 7 行起到末尾 = Description 框。注释（第 1-3 行）与空行都不要粘。
     Description 正文（第 7 行起）28 行，上限 36 行。
     目标仓：https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings -> Issues -> New issue -->

Where should per-app "mark as mobile friendly" live? (force-adaptive has no UI)

phosh!2013 was closed with the suggestion to bring this to p-m-s in an apps
panel, so I'm asking here instead of re-opening that MR.

I'd like to give `mobi.phosh.shell` `force-adaptive` a UI, because at the
moment it can only be edited by hand with `gsettings`. Is an apps panel here
the right home for it?

How I think it could work, reading the 0.59.0 tree:
- one list of installed apps, as `ms-feedback-panel.c` already builds with
  `g_app_info_get_all()`, one switch row per app;
- the switch only adds/removes the app's desktop id in `force-adaptive`, the
  same `mobi.phosh.shell` schema `ms-overview-panel.c` already binds, so no new
  key, no polkit rule, and no shell restart (`app-grid.c` watches
  `changed::force-adaptive`);
- apps that already ship `X-Purism-FormFactor=mobile` or
  `X-KDE-FormFactor=handset` would show the switch on but insensitive, since
  marking them is a no-op.

Two questions:
1. Would you take this in p-m-s, and which shape do you prefer: a new panel, or
   one more row in the existing "App Filtering and Hiding" group on the
   Overview panel? I have no preference, and `HACKING.md`'s "check whether
   GNOME settings is the better place" note made me ask first rather than pick.
2. Is there already a plan for this, e.g. as part of #103 (one settings app)?

Nothing is pushed; I'll write the code once you've said where it belongs.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
