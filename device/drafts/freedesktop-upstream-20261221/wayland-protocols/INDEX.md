# wayland-protocols（`wayland/wayland-protocols`）

## 现状（2026-12-21 只读现查）

- 上游仓库：<https://gitlab.freedesktop.org/wayland/wayland-protocols>（project id `2891`，默认分支 `main`）。
- `main` HEAD：`18c75ca1ac8e`（2026-12-10，`ext-background-effect: clarify capabilities event semantics`）——与本地分支基线一致。
- 本地分支：`~/src/wp-minimal-draft` 的 `draft-xx-navigation-intent-minimal` = `71f7797`（基 `18c75ca`），3 文件、+191 行：
  - `experimental/xx-navigation-intent/xx-navigation-intent-v1.xml`（sha256 `1a76a77b6661a5c9e34511e71f02f2b426734a8c6b5d492e98a40d620869fba5`，与 `phosh/ux/nav-343/drafts/wayland-navigation-intent-20261129/draft-20261219/xx-navigation-intent-v1.xml` 逐字节一致）
  - `experimental/xx-navigation-intent/README`（`Maintainers:` 行）
  - `meson.build`（`experimental_protocols` 加 `'xx-navigation-intent': {'v1': []},` 一行）
- issue **#343**：`opened`，`user_notes_count=21`，`updated_at=2026-12-20T11:45:35.886Z`；最新 note = `xuqianhui` `3869271`（2026-12-20T11:45:35.853Z），**已把本包同一补丁作为附件贴进 #343**（upload id `d3daba532f57e87b1c7615366b13e55b`），并问「direction wanted / experimental+xx_ 是否合适」。
- 未 fork、未开 MR：`GET /projects/xuqianhui%2Fwayland-protocols` = 404；按作者搜 MR = 0；`search=navigation` 仅 1 条无关（`!433`）；`search=intent` 19 条无同题；`search=xx-navigation-intent` = 0。

## 改动分类

**新协议（experimental）**：给客户端一个 per-surface 的 `availability`（back/forward 会不会有效）+ 合成器向该 surface 投递 `intent(back|forward)`。手势识别/阈值/回退全部留合成器策略；协议本身不绑触摸或具体触发方式。**无产品/机型特例**（XML/README/commit message 无 `y700-elden`/`phoc`/机型名）。

## 本目录补丁

| 文件 | 大小 | sha256 | base | 验证 |
|---|---|---|---|---|
| `0001-experimental-add-xx-navigation-intent-v1-protocol.patch` | 11028 B | `a862924adc4a71375501c0790504472341667840eed25948bba0a17f99447f0d` | `18c75ca1ac8e`（当前 `main` HEAD） | 本轮 `git archive 18c75ca` 后的干净树 `git apply --check` = **OK**；与 `git format-patch 18c75ca..71f7797` 输出 sha256 一致；与 `phosh/patches/wayland-343-minimal-mr-20261220/0001-…patch` 同物 |

### commit message 与上游惯例核对

- 上游 `README.md` L81：「explanation and motivation in the commit message」；L94：「Please include a `Signed-off-by` line at the end of the commit」。
- 本 commit：Subject `experimental: add xx-navigation-intent-v1 protocol`；body 一段说明「客户端告知可用性 + 合成器投递 intent，手势/阈值/回退留合成器」；随后披露行 `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`；**最后一行** `Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`。
- 上游近期 `experimental/` 新增提交确有同式 Subject（`cf59e711 experimental: add xx fractional scale v2 protocol`、`81632409 experimental: Add xx-zones protocol for window positioning in zones`、`ea7ff825 experimental: Add xx-cutouts protocol`；另 `819004ad xx-hotkey-v1: global hotkey protocol`）。
- AI 披露：只读复核上游 `README.md` 未见 AI/LLM 政策（本轮 grep `README`，仅 Signed-off-by/commit 要求）；本仓无 `CONTRIBUTING.md`（12-19 报告已查 404）。因此用平实披露句，不造额外 trailer。
- 协议命名/路径按 `GOVERNANCE.md` §2.1.1（item 1）/§2.3.1：experimental 用 `xx` 命名空间 + `experimental/<name>/<name>-v1.xml`。

## 已有验证读数（历史实测，本轮未重跑，不伪造）

- `wayland-scanner 1.26.0 --strict` 五模式（client-header / server-header / private-code / public-code / enum-header）对 `xx-navigation-intent-v1.xml`：**5/5 rc=0、stderr 0 B**（`phosh/ux/nav-343/reports/wayland-343-scanner-upgrade-20261220.md` §2；产物 `device/out/wayland-343-20261219-1.25/`）。
- 上游单协议等价 build 检查（pedantic C99 / C++，`-Werror`）：两份 XML 均 rc=0（同上报告 §3.3）。
- 未做：整棵 wayland-protocols `meson -Dtests=true`（需要把协议进树；12-20 报告已记为诚实边界）。

## 投递前置

1. 等 #343 维护者/agx 对「是否要协议层、`experimental` + `xx_` 形状、命名」表态（12-20 note 已问；现无新回复）。
2. 若决定开 Draft MR：
   - 重跑 `upstream-gate check`（12-20 的 receipt 已过 TTL）并确认 `main` 仍为 `18c75ca` 或重放补丁；
   - POST fork（`xuqianhui/wayland-protocols` 现不存在；12-21 `can_create_project=true`、`projects_limit=100`，12-20 的 limit 门已解除）；
   - push `draft-xx-navigation-intent-minimal`，开 **Draft MR**；标题/正文见 `phosh/patches/wayland-343-minimal-mr-20261220/mr-description.md`（备选完整版 `phosh/drafts/wayland-navigation-intent-20261129/draft-20261219/mr-description.md`）。
3. 投递前需用户放行（本轮未发任何写请求）。

## 证据指针

- `phosh/ux/nav-343/reports/wayland-343-draft-mr-prep-20261219.md`
- `phosh/ux/nav-343/reports/wayland-343-scanner-upgrade-20261220.md`
- `phosh/ux/nav-343/reports/nav-intent-community-scan-20261219.md`（§1.1 撞车核查：wp 无同题）
- `device/reports/upstream-guidog-feedback-20261220.md`（#343 note `3869271` 记录）
- `phosh/patches/wayland-343-minimal-mr-20261220/`（补丁、MR 文本、receipt）
- `device/out/wayland-343-20261219-1.25/`（1.26.0 scanner 产物/日志）
- `phosh/drafts/wayland-navigation-intent-20261129/draft-20261219/`（完整备料包；含 #343 描述修正版 `issue-343-description-amendment.md`、commit-message、mechanical-rename）
- `phosh/patches/wayland-protocols-nav-intent-20261201/README.md`（旧 12-01 形状已废弃，仅历史留档，不得投）

## 待办

- [ ] 等维护者回复（#343）；如请改形状/命名，按 `draft-20261219/mechanical-rename.md` 切 staging/`wp_` 或调整 XML。
- [ ] 可选：#343 描述修正（4 段修正版，未应用；见 `issue-343-description-amendment.md`）——需用户确认后再改线上 issue。
- [ ] 若开 MR：按「投递前置」2 执行（本轮不做）。
