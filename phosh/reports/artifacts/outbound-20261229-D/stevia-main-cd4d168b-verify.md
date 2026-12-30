# Stevia main cd4d168b verification for layersurface ack-commit patch

Source: https://gitlab.gnome.org/World/Phosh/stevia.git main at cd4d168b00187bdbc9cb702b6e3ee04ff9c53765 (2026-12-28 17:13:47 +0000).
Patch applied: phosh/stevia/patches/stevia-osk-ack-commit-20261228/0001-contrib-layersurface-Commit-after-ack-configure.patch
`src/contrib/layersurface.c` sha256: 7941b544c6de061d0aa9d3a06728e62217d08c4812c9274c2984a19f88b297d9 (same as tested baseline).

Commands and results (2026-12-29, host aarch64 cross build with /opt/elden/arm64-sid):
- `git apply --check` + `git apply` -> rc=0 (1 file, +5 lines)
- `python3 .gitlab-ci/check-style.py --dry-run` -> rc=0
- `meson setup /tmp/stevia-ack-main-build/_b --cross-file ... -Dtests=true -Dgtk_doc=false -Dman=false` -> rc=0
- `ninja -C /tmp/stevia-ack-main-build/_b` -> rc=0 (277/277 targets)
- `xvfb-run -a meson test -C /tmp/stevia-ack-main-build/_b --print-errorlogs` -> rc=0, 13/13 OK, 0 Fail (current main has 13 tests; the earlier split-layout build had 14)

Commit created: f91a0df0063883fe1d0ccd9f719870d5aec75895
Branch: xuqianhui1001/stevia:layersurface-ack-commit -> Draft MR !353
