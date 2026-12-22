# phosh issue draft — Wi-Fi Settings fallback when Mobile Settings has no panel

- Status: **NOT SENT** — local draft only. Awaiting independent review and user approval before posting.
- Target: `World/Phosh/phosh` (issue; relates to phosh 0.59 `Wi-Fi Settings` routing and `!1952` / `da1c0ea1`).
- Chosen landing point: scheme 2 — phosh falls back to GNOME Settings `launch-panel` when
  phosh-mobile-settings does not provide the requested panel.
- Background (one sentence): the same gap can be closed in phosh, in phosh-mobile-settings
  (defaulting/documenting `gcc-panels`), or in distro packaging; this draft proposes the phosh-side fallback.
- Compliance checks: English, 27 lines / 1521 chars, no device model, no local path, `Assisted-by:` disclosure;
  reviewed 2026-12-20 (`upstream-gate check --no-receipt`: U7/U9 pass, body trimmed 1862 -> 1521 chars / 34 -> 27 lines).

## Title candidate

`Wi-Fi Settings button opens Mobile Settings without a Wi-Fi panel when gcc-panels is disabled`

## Body (draft)

```text
phosh 0.59's Wi-Fi status page routes its "Wi-Fi Settings" button to Mobile
Settings via `panel.launch-mobile-panel` (`src/ui/wifi-status-page.ui:83-84`).
It calls `phosh_util_open_settings_panel (..., mobile=TRUE)`
(`src/util.c:938-967`), which launches `mobi.phosh.MobileSettings.desktop` with
`set-panel` (`src/top-panel.c:366-375`).

phosh-mobile-settings 0.59 defaults `gcc-panels` to false (`meson.options:17`),
and Debian's 0.59.0-1 package also builds without `-Dgcc-panels=true`. Then
`set-panel` reports `Error: panel 'wifi' not available, launching with default
options.` (`src/ms-application.c:325-326`), so the button opens Mobile Settings
on its default page, with no Wi-Fi panel.

Measured on Debian sid (0.59 stack):
- default phosh-mobile-settings 0.59.0-1: the button opens Mobile Settings with
  that warning; no Wi-Fi panel.
- phosh-mobile-settings 0.59 rebuilt with `-Dgcc-panels=true`
  (gnome-control-center 50.4 subproject): the same button opens the embedded
  Wi-Fi panel, and the sidebar shows Connectivity and Sound.

Would phosh accept falling back to GNOME Settings `launch-panel` when Mobile
Settings cannot provide the panel? Either try the mobile panel path first and
fall back to `org.gnome.Settings.desktop` with `launch-panel`, or detect panel
availability first. The gap could also be fixed in phosh-mobile-settings or in
packaging; I propose the phosh-side fallback. I can prepare a patch for either
direction.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
```
