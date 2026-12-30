# lane-freedesktop：freedesktop open MR/issue 文案清理（2026-12-27）

依据：`upstream/etiquette/SKILL.md` §1/§4/§7 + `upstream/reports/pr-issue-body-tradeoff-20261227.md`。
入口：GitLab API v4（`https://gitlab.freedesktop.org/api/v4`，token 取自 `~/.config/pi-auto/tokens.env` 的 `GITLAB_TOKEN_FREEDESKTOP`，全程未打印）
+ SSH fork `ssh://git@ssh.gitlab.freedesktop.org/xuqianhui/wayland-protocols.git`（clone 到 `/tmp/wp-fork`）。

## 0. 数字结论

- **已改 6 处**：4 个 description（wayland-protocols#343、!561、iio-sensor-proxy#442、pipewire#5659）+ 2 条 issue 343 的自有 note（3879020、3869271）+ 1 个 fork commit message 纯改写（force-with-lease push，tree 不变）= 实际 7 项动作，全部成功。
- **未解 0 项**，**失败 0 项**；**未证实 0 项**（API PUT notes 可用，已实测 HTTP 200）。
- 未改代码 diff、未改 Draft 状态、未改标题、未动他人评论、未动其他 issue/MR。

## 1. 逐项表格

| # | 件 | URL | 旧字符/行 | 新字符/行 | 旧 head sha | 新 head sha | 状态 |
|---|---|---|---|---|---|---|---|
| 1 | wayland-protocols#343 description | https://gitlab.freedesktop.org/wayland/wayland-protocols/-/work_items/343 | 1159 / 5 | **1197 / 11** | n/a (issue) | n/a | **已改** |
| 2 | wayland-protocols#343 note 3879020 | https://gitlab.freedesktop.org/wayland/wayland-protocols/-/issues/343#note_3879020 | 2172 / 13 | **202 / 1** | n/a | n/a | **已改**（PUT notes HTTP 200） |
| 3 | wayland-protocols#343 note 3869271 | https://gitlab.freedesktop.org/wayland/wayland-protocols/-/issues/343#note_3869271 | 723 / 5 | **548 / 5** | n/a | n/a | **已改**（附件句 → MR !561 链接） |
| 4 | wayland-protocols!561 description | https://gitlab.freedesktop.org/wayland/wayland-protocols/-/merge_requests/561 | 719 / 8 | **683 / 8** | n/a | n/a | **已改**（去 self-proof 后缀；Draft 保持 true） |
| 5 | wayland-protocols!561 fork commit msg | 分支 `draft-xx-navigation-intent-minimal` | maxcol 76 | **maxcol 71** | `71f7797d9116e0fbc6bb0a4179b201b0c8bd1d9d` | **`7b87ea034b133d9cb74547a1de206472bfd16dfb`** | **已改**（tree 不变，force-with-lease） |
| 6 | hadess/iio-sensor-proxy#442 description | https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/442 | 1359 / 9 | **1193 / 9** | n/a | n/a | **已改** |
| 7 | pipewire/pipewire#5659 description | https://gitlab.freedesktop.org/pipewire/pipewire/-/work_items/5659 | 2822 / 34 | **1184 / 14** | n/a | n/a | **已改** |

回读验证（改后 GET）：#343 描述 `toplevel` 出现 0 次、末行 `Assisted-by: pi coding agent (LLM)`；!561 `draft=true`、`sha=7b87ea03…`、描述无 `reviewed and edited by the author`；#442 无 `Suggestion`、末行 `Assisted-by: pi coding agent (LLM)`；#5659 末行 AI 披露一行。`git diff 71f7797..7b87ea0` 为空、`^{tree}` 两侧同为 `0b173b46d2cc8e891c8e74e07d55f320efac9411`；`git ls-remote` 回读 fork 分支 = `7b87ea03…`。

## 2. 各项最终 description 全文（逐字核验用）

### 2.1 wayland-protocols#343（1197 字符 / 11 行，已回读一致）

```
The compositor has to interpret edge swipes: core Wayland lets it claim a touch stream as a global gesture (`wl_touch.cancel`). There is nowhere to send the result; closing the view is the only shell-side action available, which is wrong for any client with a history of its own, and a hardware back key or mouse back button has no navigation meaning either.

The shape Guido proposed on 2026-12-03 is what I want to specify: `intent(direction)` (`back`/`forward`) delivered to the surface the input went to, plus `set_availability(direction, availability)` telling the compositor whether that action would do anything. Gesture recognition is out of scope; whether a toolkit handles the touches itself or a compositor claims the edge stays policy.

If `back` is unavailable, a compositor may use that swipe for something else, such as closing the view; thresholds, timing and whether a sequence is claimed are also compositor policy. The protocol fixes only the event and the state.

A client whose view spans several surfaces should report the same availability for all of them; what a compositor does with objects that disagree is unspecified.

Draft MR: !561

Assisted-by: pi coding agent (LLM)
```

原地来自 12-27 note 3879020 的修正文本：per-surface、`intent(direction)` / `set_availability(direction, availability)`、跨 surface availability 句齐备；`toplevel` 0 残留；末尾一行 AI 披露（无 self-proof 后缀）；MR 用 `!561`（GitLab 自动链接，省字符）。

### 2.2 wayland-protocols!561（683 字符 / 8 行）

```
Minimal draft to probe direction, related to https://gitlab.freedesktop.org/wayland/wayland-protocols/-/issues/343

Adds a per-surface protocol: xx_navigation_intent_manager_v1.get_navigation_intent(wl_surface) -> xx_navigation_intent_v1, client set_availability(direction, availability), compositor intent(direction). direction is back or forward; availability defaults to unavailable. Added: experimental/xx-navigation-intent/xx-navigation-intent-v1.xml + README, one meson.build entry.

Questions: is a protocol-level answer wanted at all, and is experimental/xx_ the right shape for it?

Assisted-by: pi coding agent (LLM)
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
```

改动仅一处：`Assisted-by: pi coding agent (LLM); reviewed and edited by the author.` → `Assisted-by: pi coding agent (LLM)`（`Signed-off-by` 保留）。

### 2.3 hadess/iio-sensor-proxy#442（1193 字符 / 9 行）

```
In iio-sensor-proxy 3.9 a ClaimAccelerometer can stay unanswered for the full GLib 25 s D-Bus timeout when ReleaseAccelerometer arrives before the first measurement.

Details: name_acquired_handler() calls driver_open(), appends the Claim invocation to sensor_startup_dbus_invocations_delayed[type] (src/iio-sensor-proxy.c:529-536). If Release arrives in the same main-loop turn, client_release() only calls driver_set_polling(FALSE) (src/iio-sensor-proxy.c:418-431) and does not drain that array; the SSC driver clears its measurement handler before close (src/drv-ssc-accel.c:120-129), so the stored invocation is never answered. A later first measurement can steal and answer it via maybe_notify_sensor_startup_finished() (src/iio-sensor-proxy.c:828-846).

Observed on device (Debian arm64 phone, iio-sensor-proxy 3.9-1, SSC accel): 3 of 20 Claims failed at +25.002/+25.001/+25.444 s and 4 late callbacks were discarded as stale; standalone repro with no other accel client showed 3 pending invocations answered together on a later claim. This path was added with the delayed startup reply in da8bee3 (3.6); it is not #437/#441.

I have not sent a patch.

Assisted-by: pi coding agent (LLM)
```

删整段 `Suggestion: ...`（解决方案细节），保留 `I have not sent a patch.`（收成独立一句）；末尾披露去 `; edits checked by author`。现象/位置/设备读数原样保留。

### 2.4 pipewire/pipewire#5659（1184 字符 / 14 行）

````
One TWS headset plays only the right earbud under plain SBC (JOINT_STEREO); SBC-XQ (DUAL_CHANNEL) fixes it. Both channels decode full-scale, so the stream is fine and the headset's joint-stereo rendering is what fails.

```
pactl set-card-profile bluez_card.XX a2dp-sink        # plain SBC -> right ear only
pactl set-card-profile bluez_card.XX a2dp-sink-sbc_xq # SBC-XQ    -> both ears
```

btmon: plain SBC negotiates JOINT_STEREO (`0x11 0x15 0x02 0x35`), SBC-XQ DUAL_CHANNEL (`0x14 0x15 0x02 0x27`); both captured streams decode full-scale on both channels, no L/R swap.

Root cause, `spa/plugins/bluez5/a2dp-codec-sbc.c` (1.6.11): `sbc_channel_modes[]` (L121-126) ranks JOINT_STEREO first and `codec_select_config()` (L175-179) picks it unconditionally. Settings reach `select_config()` (`bluez5-dbus.c` L806/L4855), but the SBC codec never reads them, so the channel mode cannot be forced.

No patch yet; can prepare and test once the route is agreed. Per-codec setting is smaller; #5545 is the same class of failure on another codec parameter, #5608 would cover this device. Which route do you prefer?

Assisted-by: Claude (LLM); verified against local reproductions by a human.
````

（上面 4 反引号块内嵌的 3 反引号 `pactl` 代码块即 GitLab 渲染的原文。）

删：首行重复标题、`## Reproduction/## Evidence/## Root cause location/## Proposal` 四级标题模板、Evidence 4 列表格、Proposal 的实现细节段（键名/`codec_init_props`/默认值承诺）；Evidence 压成 btmon 一行结论；Proposal 压成「no patch yet + 选路线的问题」；AI 披露压成一行（保留 Claude 工具信息 + 人工核验）。

## 3. note 编辑前后

### 3.1 note 3879020（issue 343）

**改前**（2172 字符 / 13 行）：

```
The description still says per-toplevel and does not mention cross-surface availability; here is the corrected text (per-surface, `intent(direction)` / `set_availability(direction, availability)`), matching the submitted XML:

The compositor already has to interpret edge swipes: core Wayland lets it claim a touch stream as a global gesture (`wl_touch.cancel` in [wayland.xml](https://gitlab.freedesktop.org/wayland/wayland/-/blob/main/protocol/wayland.xml)). There is nowhere to send the result. Closing the view is the only shell-side action available, and that is wrong for any client with a history of its own; a hardware back key or a mouse back button has no navigation meaning in any protocol either.

The shape Guido proposed on 2026-12-03 is what I would like to specify: an intent event, `back` or `forward`, delivered to the surface the input was delivered to, plus a per-surface availability telling the compositor whether that action would do anything. Gesture recognition is not part of this proposal; whether a toolkit handles the touches itself, or a compositor claims the edge and emits the event, stays policy.

If availability reports `back` as unavailable, a compositor may use that swipe for something else, such as closing the view. Thresholds, timing, and whether a sequence is claimed at all are also compositor policy; the protocol fixes only the event and the state.

A client whose view spans several surfaces should report the same availability for all of them; what a compositor does with objects that disagree is unspecified.

The minimal draft is open as a Draft MR: https://gitlab.freedesktop.org/wayland/wayland-protocols/-/merge_requests/561 (experimental/xx-navigation-intent/xx-navigation-intent-v1.xml + README + one meson.build entry). It passed `wayland-scanner --strict` in client-header, server-header, private-code, public-code and enum-header modes (1.26.0), plus the upstream C99-pedantic and C++ build checks. One local compositor prototype exists; no implementations or ACKs claimed. Feedback on per-surface availability and the `xx_` naming is welcome.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
```

**改后**（202 字符 / 1 行，原位编辑未删除）：

```
The description has been updated with the corrected scope (per-surface, `intent(direction)` / `set_availability(direction, availability)`) and the cross-surface availability note; the full corrected text now lives there.
```

### 3.2 note 3869271（issue 343）

**改前**（723 字符 / 5 行）：

```
Here is a minimal draft protocol patch for this discussion, attached (experimental/xx-navigation-intent/xx-navigation-intent-v1.xml + README + one meson.build entry, against current main): [0001-experimental-add-xx-navigation-intent-v1-protocol.patch](https://gitlab.freedesktop.org/wayland/wayland-protocols/-/project/2891/uploads/d3daba532f57e87b1c7615366b13e55b/0001-experimental-add-xx-navigation-intent-v1-protocol.patch)

Is this direction wanted at all, and is experimental/xx_ the right shape for it? It carries only the per-surface availability and the back/forward intent; gesture recognition, thresholds and fallback stay compositor policy.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
```

**改后**（548 字符 / 5 行；只改首段附件句）：

```
The minimal draft protocol patch for this discussion is open as a Draft MR: https://gitlab.freedesktop.org/wayland/wayland-protocols/-/merge_requests/561 (experimental/xx-navigation-intent/xx-navigation-intent-v1.xml + README + one meson.build entry).

Is this direction wanted at all, and is experimental/xx_ the right shape for it? It carries only the per-surface availability and the back/forward intent; gesture recognition, thresholds and fallback stay compositor policy.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
```

（后两段按「最小改动、不扩 scope」原样保留；上传的 `.patch` 文件仍在 GitLab 上，未删。）

## 4. commit message 改写前后（!561 fork 分支）

**改前**（`71f7797d…`，max col 76）：

```
experimental: add xx-navigation-intent-v1 protocol

Let a client tell a compositor whether a back or forward navigation would do
anything, and let the compositor deliver the navigation intent to that
surface. Gesture recognition, thresholds and fallback stay compositor
policy.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
```

**改后**（`7b87ea03…`，max col 71，内容不变，仅 72 列折行）：

```
experimental: add xx-navigation-intent-v1 protocol

Let a client tell a compositor whether a back or forward navigation
would do anything, and let the compositor deliver the navigation intent
to that surface. Gesture recognition, thresholds and fallback stay
compositor policy.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
```

- author/author-date 保留（`Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>` / 2026-12-20 19:29:49 +0800）。
- tree 不变：`71f7797^{tree}` = `7b87ea0^{tree}` = `0b173b46d2cc8e891c8e74e07d55f320efac9411`；`git diff 71f7797 7b87ea0` 为空。
- push 用 `git push --force-with-lease=draft-xx-navigation-intent-minimal:71f7797d…`，remote 回 `+ 71f7797...7b87ea0 (forced update)`；`git ls-remote` 回读分支 head = `7b87ea034b133d9cb74547a1de206472bfd16dfb`；API 回读 MR `sha` 同值、`draft=true`、标题未变。

## 5. 未证实 / 失败项

- 无失败项。API `PUT /projects/:id/issues/:iid/notes/:note_id` 在 gitlab.freedesktop.org 实测可用（HTTP 200），note 3879020 与 3869271 均为原位编辑（未删除）。
- 观察项（未改，供后续裁决）：!561 的 **commit trailer** 仍保留 `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`（任务书对 commit 明确要求「内容不变」，只折行）；note 3869271 也未动其 `Assisted-by` 行末尾的 self-proof 后缀（任务书只要求改附件句）。若要彻底按 §7 第 4 类「自证材料」清掉这两处尾缀，需再做一次 amend/push + 一次 PUT note。

## 6. 回滚方式

回滚件全部存于本报告（§2/§3/§4 的改前全文），另在 `/tmp/fd-cleanup/` 保留同一份（`old-343.md old-561.md old-442.md old-5659.md old-note-3879020.md old-note-3869271.md old-commit-msg` 由 §4 改前块还原）。

- description 回滚（逐字用改前全文）：
  `PUT /projects/2891/issues/343`、`PUT /projects/2891/merge_requests/561`、`PUT /projects/hadess%2Fiio-sensor-proxy/issues/442`、`PUT /projects/pipewire%2Fpipewire/issues/5659`，body `{"description": "<改前全文>"}`。
- note 回滚：`PUT /projects/2891/issues/343/notes/3879020`、`PUT /projects/2891/issues/343/notes/3869271`，body `{"body": "<改前全文>"}`。
- fork 分支回滚：`git push --force-with-lease=draft-xx-navigation-intent-minimal:7b87ea034b133d9cb74547a1de206472bfd16dfb <remote> 71f7797d9116e0fbc6bb0a4179b201b0c8bd1d9d:draft-xx-navigation-intent-minimal`（本地 `/tmp/wp-fork` 仍在，可直接 `git checkout` 旧提交）。
