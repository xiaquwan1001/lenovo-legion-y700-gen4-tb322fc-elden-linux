# wlroots（`wlroots/wlroots`）

## 现状（2026-12-21 只读现查）

- 上游：<https://gitlab.freedesktop.org/wlroots/wlroots>（默认分支 `master`）。
- `master` HEAD：`9797d0e45dc4`（2026-12-21，`keyboard: short-circuit wlr_keyboard_keymaps_match on equal pointers`）。
- 上游 `types/wlr_output_power_management_v1.c`（本轮只读 raw 现查）仍保留：
  - `output_power_manager_get_output_power()`：遍历 `manager->output_powers`，若同 output 已有对象 → `zwlr_output_power_v1_send_failed()` + destroy + return；
  - `output_power_handle_output_destroy()` 也发 `failed`。
- 协议原文（`wlr-output-power-management-unstable-v1.xml`，`failed` 事件描述）明确列：
  - 「Another client already has **exclusive** power management mode control for this output」；
  - 「Upon receiving this event, the client should destroy this object.」
- 同题 MR/issue 现查：`merge_requests?search=output power` 最相关只有 `!4757 merged`（output destroy 时发 `failed`，merged 2024-08-01 / updated 2024-08-06）；issue 搜索无「多客户端允许」同题。

## 本地改动分类

来源：`/home/xuqianhui/projects/armlinux-phosh/patches/phoc-output-power-20261114/` 与镜像 `y700-elden/phosh/patches/phoc-output-power-20261114/`（另有 phoc 侧 `0002-phoc-diagnose-output-power.patch`，属 Phosh 仓 `gitlab.gnome.org`，不在本清单）。

| 补丁 | 内容 | 分类 | 是否可投 | 判据 |
|---|---|---|---|---|
| `0001-wlroots-allow-multiple-output-power-clients.patch` | 同一 output 第二个 client 不再 `failed`，直接 `break` 允许并存 | **产品/合成器侧规避（违背协议 exclusive 语义）** | **否** | 协议文本明确「另一客户端已有独占控制」应发 `failed`；本补丁是本地 shell/helper 场景（前一实例/helper 占了对象）下的绕过，`phoc` 内部把多个请求合并进同一 `set_mode` 信号；上游不会接收违反已发布协议描述的放宽，除非先改 wlr 协议（需独立立项） |
| `0001-wlroots-diagnose-output-power.patch` | 在 `get_output_power`/`send_mode`/`output_destroy`/duplicate 分支加 `wlr_log(WLR_ERROR, ...)` | **调试诊断日志** | **否** | 含中文注释 `T20` 与大量噪声日志，纯现场诊断，不上游 |

- 本目录**未放可投补丁**（无满足「干净 base + 上游惯例 + 非特例」的改动）。
- 真实根因应在 **phoc**（`gitlab.gnome.org`）侧：让 shell 复用/共享既有 `zwlr_output_power_v1` 对象，或正确处理 `failed` 后重建；wlroots 维持协议语义。

## 投递前置 / 待办

- [ ] 不向上游 wlroots 投这两个补丁。
- [ ] 若需彻底解决本机黑屏/不能熄屏：改在 phoc 侧修（另属 GNOME GitLab 议题，不在本包）。
- [ ] 若认为「多客户端」是协议层缺口：先查 `wlr-protocols` 上游是否有人提过，再走协议讨论/PR；不得以本地 `break` 直接投 wlroots。

## 证据指针

- `projects/armlinux-phosh/patches/phoc-output-power-20261114/`（原补丁）
- `y700-elden/phosh/patches/phoc-output-power-20261114/`（同物）
- 上游文件只读 raw：`GET /api/v4/projects/wlroots%2Fwlroots/repository/files/types%2Fwlr_output_power_management_v1.c/raw?ref=master`（2026-12-21）
- 协议 XML：`~/.cargo/registry/src/index.crates.io-1949cf8c6b5b557f/wayland-protocols-wlr-0.3.12/wlr-protocols/unstable/wlr-output-power-management-unstable-v1.xml`（L108–118 `failed` 描述）
- 本轮只读读数：`../EVIDENCE/readonly-checks-20261221.md`
