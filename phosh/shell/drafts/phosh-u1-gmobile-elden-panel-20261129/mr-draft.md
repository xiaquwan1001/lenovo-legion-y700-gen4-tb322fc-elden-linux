<!-- U1 — 已提交件留档（World/Phosh/gmobile !131）。
     本文件记录的是 **2026-11-28 实际提交到上游的正文原文**（2026-11-29 由 GitLab API 读回，逐字），
     不是新草稿，**不要重发**。要改只有两种合法动作：force-push commit / 改 MR 元数据，两者都属外发，需放行。 -->

MR: https://gitlab.gnome.org/World/Phosh/gmobile/-/merge_requests/131
State (2026-11-29 现查): opened, draft=false, 2 notes, updated 2026-11-28T09:39:36Z
Head sha: 4865aa8de663cd51be06c1e91da7c51de4b5338f (branch `xuqianhui1001/gmobile:lenovo-elden-panel`)
Title (as-is): display-panels: Add Lenovo Legion Y700 Gen4

## MR description (verbatim, as submitted)

Add `lenovo,elden.json` and register it in the resource catalog.

The 80 px corner radii come from the vendor Android WindowManager state of this
display (on the device, TB322FC / `lenovo,elden`, 1904x3040). Tested with Phosh
on a Legion Y700 Gen4 using gmobile built from this branch: gmobile reports the
panel with an 80 px corner radius.

Assisted-by: pi coding agent (LLM)

## Commit message (as rewritten after maintainer feedback)

    data: Add display panel for Lenovo Legion Y700 Gen4

    Add lenovo,elden.json (1904x3040, 80 px corner radii, no cutouts) and
    register it in the resource catalog.

    The corner radii (80 px, all four corners) are the value the vendor Android
    WindowManager reports for this panel; the panel has no cutout.

    Tested with Phosh on a Legion Y700 Gen4 with gmobile built from this branch.

    Assisted-by: pi coding agent (LLM)
    Part-of: <https://gitlab.gnome.org/World/Phosh/gmobile/-/merge_requests/131>
    Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>

> 说明：commit 正文为改写后的形态（`archive/20261219-reports-old/phosh-replies-20261128.md` §2.1 记录「描述压到 4 段 + 补
> Signed-off-by / Assisted-by / Part-of」）；本 lane **未再向 git 取回原始 message**，如要逐字引用请以
> `git log 4865aa8 -1` 为准。标题仍是 `display-panels:`（**与 commit 的 `data:` 不一致，见 README §7 R4**）。

## Diff (summary; 2 files changed as reported by the MR)

```
 data/devices/display-panels/lenovo,elden.json | 8 ++++++++
 data/gmobile.gresources.xml                   | 1 +
```

Proposed file contents (draft; upstream `main` schema — see `proposed-change.diff`):

```json
{
  "name": "Lenovo Legion Y700 Gen4",
  "x-res": 1904,
  "y-res": 3040,
  "corner-radii": [80, 80, 80, 80],
  "width": 119,
  "height": 189,
  "cutouts": []
}
```

## How to verify (for the reviewer, and for us)

1. Build gmobile from the MR branch and install `libgmobile`.
2. On the device (`lenovo,elden`, 1904x3040, scale 3.0):
   `gresource list /usr/lib/aarch64-linux-gnu/libgmobile.so.0 | grep 'lenovo,elden'`
3. With `mobi.phosh.shell shell-layout` = `device`, the top bar must inset at the
   four corners. Note 80 px / 3.0 = 26.7 logical px, i.e. larger than the 9 px
   minimum padding the top bar already has, so the *icon positions* stay as they
   are; only the corner shift calculation changes.
4. `grim`/`screencap` output is always square in the corners (software framebuffer
   does not include the hardware mask) — judge by the top bar inset, not by screenshots.

## Open points (not part of the submitted MR)

- R4: MR **title** still says `display-panels:` while the commit says `data:`.
  Renaming the title is an outward-facing metadata change ⇒ needs a decision.
- R1: 80 px is the vendor WindowManager's own value; not cross-checked against a
  physical measurement.
- R3: `width`/`height` (119/189 mm) derived from 8.8" 16:10, not from CAD.

Assisted-by: pi coding agent (LLM)
