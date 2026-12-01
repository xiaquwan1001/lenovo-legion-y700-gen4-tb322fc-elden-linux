# Draft MR 描述（≤1200 字符，T79 口径；**未投递**）

> 目标仓：`World/Phosh/phosh-mobile-settings`，源分支 = 本目录 `0001-apps-panel-Add-…patch`（单 commit `16690cc`），
> 目标分支 `main`（p-m-s 0.59 系列）。投递前先看 `~/.pi/agent/skills/software-development/upstream-pr-etiquette`（长度硬线 / 先问后写）。
> 关联：issue `#26` 我方 note `2952671`（已说明形状），`guidog` note `2952139`（落点裁决）。

## 标题

```
apps-panel: Add an Apps panel with per-app subpages
```

## 正文（490 字符 / 10 行，可直接粘；含 `Assisted-by` 尾行）

```
Add an "Apps" panel, as asked for in #26. Each app gets a row that opens a
subpage of its own, so further per-app settings (notification controls) can
be added there later without another panel.

The subpage holds the "Mobile friendly" switch and a "Reset to Default" row,
modelled on the keyboard-shortcut page. The switch only adds or removes the
app id in phosh's existing `mobi.phosh.shell` `force-adaptive` list - no new
settings key, no polkit rule, no shell change.

Assisted-by: LLM
```

## 投递检查单（照 T79 五问）

| 检查 | 现状 |
|---|---|
| 落点已问过维护者？ | ✅ `#26` note `2952139`（要新 panel + 每 app 子页 + Reset 按钮） |
| 描述 ≤1200 字符 / ≤30 行？ | ✅ 490 字符 / 10 行（同仓 merged 常态 4 行 / 186–190 字符，本件因需说明形状略长） |
| 首段说清「放哪 + 为什么放这」？ | ✅ 第一句 + 第二段 |
| 复用现有 API 而非新造？ | ✅ 只用 `force-adaptive`，UI 复用 `AdwSwitchRow`/`AdwNavigationPage`/`AdwToast`，行控件范式抄 `ms-hidden-app-row` |
| AI 披露按 phosh 政策？ | ✅ commit 尾 `Assisted-by: LLM` + 描述尾同 |
| 人工过目 | ⏳ 投递前需用户过一遍正文（T79「禁止把生成式长文直接投」） |
| 构建证据 | 部分：新 TU 真编 0 warning；**完整 meson 在主机装不齐**（`BUILD.md` §9）⇒ MR 里**不**声称「完整编译通过」，如实写「local build blocked by missing phosh-plugins/settings dev files」 |
| commit 消息 | `apps-panel: Add "Apps" panel with per-app subpages` + 5 行正文 + `Signed-off-by` + `Assisted-by` |

## 若被问「为什么不用 g-c-c 的 Apps 面板」

一句话：`force-adaptive` 是 phosh 的 key，g-c-c 不认识它；且 `#26` 的落点裁决就是 p-m-s。
