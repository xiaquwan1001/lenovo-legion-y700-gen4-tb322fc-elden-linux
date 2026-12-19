# wp_ → xx_ mechanical rename list (draft-20261219)

Source: `navigation-intent-v1.xml` (= byte-identical copy of
`patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml`,
sha256 `be305b06…80ef60b`).
Derived copy: `xx-navigation-intent-v1.xml` (sha256 `1a76a77b…0869fba5`).

The only differences between the two files are the 7 lines below
(`diff -u` full output: `out/wayland-343-20261219/diff-wp-to-xx.txt`).

| line | before (`wp_`) | after (`xx_`) |
|---|---|---|
| 2 | `<protocol name="navigation_intent_v1">` | `<protocol name="xx_navigation_intent_v1">` |
| 56 | `<interface name="wp_navigation_intent_manager_v1" version="1">` | `<interface name="xx_navigation_intent_manager_v1" version="1">` |
| 64 | `Destroy the wp_navigation_intent_manager_v1 object.` (destroy desc) | `Destroy the xx_navigation_intent_manager_v1 object.` |
| 71 | `These errors are raised on the wp_navigation_intent_manager_v1` | `These errors are raised on the xx_navigation_intent_manager_v1` |
| 84 | `If the wl_surface already has a wp_navigation_intent_v1 object` | `If the wl_surface already has a xx_navigation_intent_v1 object` |
| 87 | `<arg name="id" type="new_id" interface="wp_navigation_intent_v1"` | `<arg name="id" type="new_id" interface="xx_navigation_intent_v1"` |
| 94 | `<interface name="wp_navigation_intent_v1" version="1">` | `<interface name="xx_navigation_intent_v1" version="1">` |

Counts: source has 6 occurrences of `wp_navigation_intent` (3 manager, 3
other) plus the protocol name attribute; derived file has 0 occurrences of
`wp_` and 8 occurrences of `xx_navigation_intent` (4 manager, 4 other).

Convention check (upstream main, read 2026-12-19):
- `staging/<name>/<name>-v1.xml`: `<protocol name="content_type_v1">` with
  interfaces `wp_content_type_manager_v1` / `wp_content_type_v1`
  (no namespace prefix in `<protocol name>`, no prefix in file name).
- `experimental/xx-zones/xx-zones-v1.xml`: `<protocol name="xx_zones_v1">`
  with interfaces `xx_zone_manager_v1` / `xx_zone_v1`;
  `experimental/xx-hotkey/xx-hotkey-v1.xml`: `<protocol name="xx_hotkey_v1">`
  (so experimental files do carry the `xx-` file-name prefix and `xx_`
  protocol/interface prefix).

## One text swap NOT covered by the prefix rename

Both `xdg-nav-v2.xml` and the two copies already carry the **experimental**
disclaimer (identical wording to `experimental/xx-zones/xx-zones-v1.xml`):

```
Warning! The protocol described in this file is currently in the testing
phase. Backward compatible changes may be added together with the
corresponding interface version bump. Backward incompatible changes can
only be done by creating a new major version of the extension.
```

If Path B (`staging/`) is chosen instead, upstream README requires the
staging disclaimer instead:

```
Warning! The protocol described in this file is currently in the staging
phase. Backward compatible changes may be added together with the
corresponding interface version bump. Backward incompatible changes can
only be done by creating a new major version of the protocol.
```

That paragraph swap is the only XML text change needed for Path B beyond the
file name (`navigation-intent-v1.xml`); it was **not** applied to either copy
in this package (canonical copy kept byte-identical to `xdg-nav-v2.xml`).
