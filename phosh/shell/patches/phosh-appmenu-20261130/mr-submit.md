# MR 投递记录 — phosh app-grid「Mark/Unmark as Mobile Friendly」（2026-11-30）

> 状态：**已实发**。MR `!2013`，pipeline 18/18 自动 job 绿。
> 实发细节与原始 API 返回见 `out/gl-20261130/SENT.md`。
> 本文件 = 「发了什么 / 没发什么 / 为什么 / 门禁数字」，供 D25 上游化决策收口。

## 1. 结果一行

**https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2013** — sha `bc6975ae`，`opened`，
1 commit / 2 files / +144−0，pipeline 1155582：18 success + 2 manual（未触发），0 failed。

## 2. 投了什么 / 没投什么

| 项 | 处置 | 依据 |
|---|---|---|
| `0001` Mark/Unmark as Mobile Friendly（`.c` +134 / `.ui` +10） | **投了**，逐字节原样（`git am --keep-cr`，sha256 `ed375abc…a456`） | D25「纯 UI 暴露既有 gsettings，可提 MR」 |
| `0002` 无 gnome-software 时走本地 helper 卸载 | **没投** | D25「`卸载兜底走本地 helper` 属 Debian 镜像特化，**不投上游**」+ `mr-draft.md` §3「建议上游只提 0001」 |
| `elden-app-uninstall` helper 本体 | 没投 | 同上是下游策略（包管理器 / 保护名单 / zenity 确认） |

**关于工单文字「只放这两枚提交」的判读（如实记录）**：该句与同一段要求的
「注明 helper 兜底属 Debian 镜像特化、**不在本 MR 内**」直接冲突。按三份权威源一致的口径
（`TASKS/dim/D25.md` 开放项②、`mr-draft.md` §3、以及 MR 描述须声明 helper 不在本 MR 内）
取 **只提 0001**。若日后要提 0002，正确形状不是硬编码脚本名，而是把
view-details/uninstall 做成可选后端（portal / PackageKit / 外部 helper 接口）——已写进 mr-draft §3。

## 3. 提交体例（与 mr-draft 草稿的两处偏离，均有上游证据）

| 项 | mr-draft 草稿 | 实发 | 依据 |
|---|---|---|---|
| subject 前缀 | `app-grid-button:` | `app-grid-button:` | 上游 API 现查该文件历史 8/8 提交均为此前缀（`app-grid-button: Allow to undo the hide operation` 等）；工单写的 `app-grid:` 与实际上游体例不符，按「上游体例」取真值 |
| 提交 trailer | 无 `Part-of:` | `Part-of: <…/merge_requests/2013>` + `Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>` + `Assisted-by: AI` | `Part-of:` 需 MR iid ⇒ 先推 → 开 MR → amend → `--force-with-lease`（首推 `2eb4ffc9` → 终版 `bc6975ae`） |

- 首版 `git am` 带下来的 author 是 `elden lane <lane@invalid>`，已 `--reset-author` 改为
  `Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`（与 `Signed-off-by:` 一致 = `ci-fairy` 的 DCO 校验前提）。
- 补丁里自带的 `Assisted-by: AI` 从正文移到 trailer 区，避免 DCO 解析歧义。

## 4. 门禁数字（对 main tip `726bf753`，本轮实跑）

| 门 | 命令 | 结果 |
|---|---|---|
| 补丁应用 | `git am --keep-cr 0001-*.patch` | rc=0，无 fuzz（较 v0.59.0 基线，被改两文件在 main 的 16 个新提交里均未变动） |
| 交叉编 | `meson setup _b --cross-file /tmp/phosh059-cross.ini …` + `ninja -C _b -j12` | **718/718 rc=0**；warning 4 条全在 sysroot `spa-0.2/utils/json-core.h`（`-Wswitch-default`），本补丁文件 0 warning |
| 产物 | `file _b/src/phosh` | `ELF 64-bit LSB pie executable, ARM aarch64` |
| UI 资源 | `gresource extract … /mobi/phosh/ui/app-grid-button.ui` | 两个 label + 两个 action 全中 |
| 格式 | `.gitlab-ci/check-style.py --dry-run --sha <merge-base>` | rc=0，无 uncrustify 违规 |
| UI 简化 | `gtk4-builder-tool simplify src/ui/app-grid-button.ui` | 与基线差异**完全相同**（仅既有 `<property name="visible">1</property>`，本机 GTK 版本行为），新增两个 `<item>` 简化后逐字保留 ⇒ 零新增 |
| CI | pipeline 1155582 | `commit-log-check` / `check-style` / `check-ui` / `check-po` / `check-license-headers` / 5×build / unit / asan / integration / screenshot / tarball / doc / package / coverage **全 success**；`abi-compliance-checker` 与 `unit-test:native-alpinelinux-edge` 为 manual 未触发 |

`check-ui` 在 CI（Debian 镜像里的 GTK 版本）**通过**，而本机 `gtk4-builder-tool` 对**基线文件**也报
`visible` 可删 —— 即本机版本差异，非本补丁问题；判据是「补丁前后差异集相同」。

## 5. 三前提落实情况

1. **AI 披露**：MR 描述有独立 `## AI disclosure` 段 + 提交 trailer `Assisted-by: AI`（两处都在）。
2. **每条论断有据**：描述里 schema key 引 `data/mobi.phosh.shell.gschema.xml:29`、filter 行为引
   `src/app-grid.c:291` / `:464`、终端用法引 `docs/phosh.gsettings.rst:49`；运行时 5 步
   （含 `gsettings get` 前后值）逐步列出，本机证据见 `archive/20261219-reports-old/phosh-appmenu-20261130.md` §8.2
   （截图 `artifacts/phosh-appmenu-20261130/menu-popover.png` / `menu-unmark-state.png`）。
3. **review 到达后逐条回**：MR 目前 0 reviewer / 0 note，待维护者（likely `guidog`）评审。

## 6. 阻塞/风险（未解，记在册）

- **`POST projects/16747/merge_requests` 返回 403**（GitLab 原生，非 WAF）：可行路径 = 在 fork 项目
  `POST projects/41528/merge_requests` 带 `target_project_id: 16747`。下条 MR 直接用这条路径。
- **`glab api --input` 需自加 `-H "Content-Type: application/json"`**，否则 415。
- **工单给的 `glab api -H gitlab.gnome.org user`** 是用法错（`-H` 要 `Key: value`，rc=1），
  真正的凭据判据是 `glab api user --hostname gitlab.gnome.org`（本轮 ✓ id=176517 active）
  与 `glab auth status --hostname gitlab.gnome.org`（注意其尾部有
  `! Invalid token provided in configuration file` 警告 —— 配置文件里的 token 无效，但 keyring
  那份有效，API 实调成功；**未改任何配置**）。
- **`update_mobile_friendly_actions()` 只在 `set_app_info()` 重算** —— 已在 MR「Known limitations」自曝，
  若维护者要求改成挂 `changed::force-adaptive` 监听，是 ~10 行改动。
- **真机证据是我们设备的 0.59.0 二进制**（v0.59.0 + 本地 reclaim/scale 补丁），不是本 MR sha 的构建；
  描述里写的是「real hardware, phosh 0.59.0」，未声称跑的是 MR 二进制。

## 7. 复现本次投递（只读重放）

```sh
cd /home/xuqianhui/y700-elden
glab api user --hostname gitlab.gnome.org                      # 凭据
glab api "projects/16747/merge_requests/2013" --hostname gitlab.gnome.org
glab api "projects/41528/pipelines/1155582/jobs?per_page=100" --hostname gitlab.gnome.org
# 本地重建分支（不推送）
git clone --depth 60 --branch main https://gitlab.gnome.org/World/Phosh/phosh.git /tmp/replay
cd /tmp/replay && git checkout -b replay && git am --keep-cr \
  /home/xuqianhui/y700-elden/patches-userland/phosh-appmenu-20261130/0001-*.patch
```

回滚（若需撤 MR）：`glab mr close 2013 --repo World/Phosh/phosh` 或 API `PUT …/merge_requests/2013 -f state_event=close`；
fork 分支 `app-grid-button-mobile-friendly` 已设 `remove_source_branch=true`，合并后自动删。
