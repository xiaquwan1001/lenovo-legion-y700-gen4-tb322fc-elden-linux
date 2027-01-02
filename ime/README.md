# ime/ — 中文输入法与屏幕键盘（主题内按支线分小节）

> 2026-12-26 主题内细分：`zh-ime/`（fcitx5/Rime/中文栈）、`phoc-ime/`（phoc 输入法弹窗/版本门/T98）、`stevia-formal-ime/`（stevia 正式 IME 协议与 pipe 选词草稿）。
> 归档 `archive/`、主题根 `reports/` `scripts/` 留主题根。不新增顶层、不动上游形状。

[1 月 2 日生产只读前置](reports/input-preflight-device-20270102.md)：在役 Stevia 与本地 overlay 一致，不是 !350 试验件。Droidloom 74 的 IME 投影声明 1 条，传感器 0 条；四项功能均未签收。[同日现连 cell 只读核查](reports/droidloom74-ime-prod-readonly-20270102.md)：默认 HostInputMethod，可用 2 项；当前选中字段和中文实输未证实。

## 目录

- `zh-ime/`：**中文输入法栈（fcitx5 / Rime / focusd / 候选条 / 拼音词库）**
  - `patches/zh-ime/`（fcitx5/focusd/toggle）、`patches/zh-ime-rime-20261123/`（rime completer/layout/haptic/sound）、`patches/stevia-059-20261129/`、`patches/stevia-059-rebase-20261202/`（旧 0.59 completer/退格补丁）
  - `drafts/zh-ime/withdrawn/`：已撤回候选条草稿
  - `scripts/{deploy-zh-ime.sh,gen-pinyin-*.py,ime-candidates-check.sh,ime-single-stack.sh,check-ime-candidates.sh}`、`scripts/probes/ime/`、`scripts/tools/`（含 `voice-stt/`）
  - `reports/tablet-mobian-phosh-ime-20261221.md`、`reports/rime-completer-probe-20261124.c`、`reports/artifacts/{ime-*,voice-stt-*}`
  - `pitfalls/sessions/`（focusd State0、rime user-data 空）
- `phoc-ime/`：**phoc 输入法弹窗 / OSK 版本门 / T98**
  - `patches/phoc-ime-popup-20261129/`（含 probe）、`patches/phoc-osk-versiongate-20261111/`、`patches/phoc-t98-20261203/`
  - `drafts/phoc-ime-popup-20261129/`、`drafts/phoc-im-keyboard-grab-2026-10-18/`、`drafts/phoc-osk-activate-intent-20261210/`
  - `reports/artifacts/{phoc-ime-popup-visible-20261129,phosh-ime-20261128}/`
- `stevia-formal-ime/`：**stevia 正式 IME 协议（D-Bus completer）与 pipe 选词草稿**
  - `drafts/stevia-formal-ime-protocol-20261221/`（设计/协议/issue 草稿）、`drafts/zh-ime-pipe-selection-20261220/`（已否定的 pipe 选词实验留档）
  - `scripts/{stevia-formal-ime-proto-selftest.sh,ime-pipe-proto-selftest.sh}`
  - `reports/{ime-pipe-selection-protocol-20261220.md,review-external-drafts-ime-20261220.md,stevia-formal-ime-57-comment-20261222.md}`、`reports/artifacts/stevia-formal-ime-20261222/`
- 主题根（跨小节）：
  - [路线](reports/route-plan-20261220-ime-osk.md) · [补丁清点](reports/ime-osk-patch-inventory-20261220.md) · [上游复核](reports/ime-osk-upstream-recheck-20261220.md) · [Stevia #120：外接键盘与 OSK 共存的五组验收设计](reports/stevia-120-decision-20270101.md)
  - `scripts/check-split-kbd-geometry.py`（stevia 分栏键盘静态几何门，跨 phosh/stevia 使用）
- `archive/`：历史归档，默认不检索。

**2026-12-26 删除（重复/过时，不再搬运）**
- `ime/patches/wayland-protocols-nav-20261203/`：与 `phosh/ux/` 的 wayland-protocols #343 草稿重复且已被取代（phosh/ux 为主责）。
- `ime/reports/MOVED-TO-armlinux-ime.md`：迁移期纯指针文档。
- `ime/patches/stevia-059-20261129/rime/0005-completer-always-active.patch`：与 `phosh/stevia/patches/stevia-059-rebase-20261202/02-0005-completer-always-active.patch` 逐字节重复，保留 phosh 版。

---

## 边界 / 上游 / 溯源（吸收自 armlinux-ime，2026-12-22）

通用 ARM Linux 上游跟进仓：**中文输入法 / 虚拟键盘（zh-ime, fcitx5/Rime, OSK focusd）**。
测试机可能是 Lenovo Y700（elden/TB322FC），但本仓补丁/脚本不带产品/机型特例；设备服务配置与真机证据留 `xqh/y700-elden`。

## 边界
- `zh-ime/patches/zh-ime*`、`zh-ime/patches/stevia-059-*`：fcitx5/Rime/OSK completer 相关补丁系列
- `zh-ime/scripts/`、`ime/scripts/`（`check-split-kbd-geometry.py`）
- `phoc-ime/`：phoc 输入法弹窗/版本门/T98 的补丁、草稿与证据
- `stevia-formal-ime/`：正式 IME 协议草稿/issue 与离线判据（pipe 选词草稿留档）
- 不含：`rootfs/debian/elden-ime-*` / fcitx5 服务文件（设备 profile，留 `distro/`）、`build-phoc*`（归 `phosh`）
- stevia 补丁归属：`stevia` 源码补丁与上游 MR 台账归 `armlinux-phosh`（`phosh/stevia/`）；中文输入法栈语义、需求规格与验收判据归本仓。

## 上游
fcitx5 / Rime / squeekboard / stevia（OSK）及 `phosh` 的 input-method 协议面（具体落点见各补丁 README）。

## 迁移来源
迁移来源见 `git log -3 -- ime/MIGRATION.md`：来自 `xqh/y700-elden@05b145253f7a2d29ca3c67936ef5e9cd1417f770`，
**108 文件 / 82 commits**，`git filter-repo` 保留历史；源仓历史未改。远端：https://git.ustc.edu.cn/xqh/armlinux-ime（public，main 已首推）；发展轨迹概况用 `git log --oneline -- ime/TRAJECTORY.md` 复核。

## 红线
- 通用代码不写产品/机型特例（elden/TB322FC/Lenovo）。
- 投递上游前按 `upstream/etiquette` 自查。

## 收尾屏态终态口径（2026-12-27 增补）

- 根因：2026-12-26 夜夹具收尾后 Linux 显示器留在亮屏过夜 ⇒ 掉电 boot-loop。
- 设备侧夹具/探针：`zh-ime/scripts/{ime-single-stack.sh,ime-candidates-check.sh,check-ime-candidates.sh}`
  结束统一调 `device/scripts/fixture-screen-teardown.sh` 熄屏并读回 `drm_dpms=Off`；
  非本机目标（`HOST`/`TARGET` 覆盖）与无设备时显式 `screen_teardown=N/A` + 原因（禁止对其它主机熄屏）。
  设备侧 `phoc-ime-popup.../probe/probe-run.sh`（全屏 popup）在内联 ScreenSaver.SetActive(true) + dpms 读回，
  未达 Off 时输出 `screen_teardown=FAIL`。
- 纯离线自检（`stevia-formal-ime/scripts/*selftest.sh`、`drafts/zh-ime-pipe-selection-20261220/selftest.sh`）
  输出 `screen_teardown=N/A` + 原因。
- 状态：host 语法/离线 selftest 绿；设备重跑**未上机**。
