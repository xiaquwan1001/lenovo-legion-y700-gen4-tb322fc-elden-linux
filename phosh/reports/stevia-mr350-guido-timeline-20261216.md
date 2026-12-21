# stevia MR !350 与 guido 交互时间线 / 现况与下一步（2026-12-16）

- MR：https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350（Draft，opened）
- 分支：`xuqianhui1001/stevia:osk-split-layouts` → `World/Phosh/stevia:main`
- 现 head：`d9e43aa63c94f8cf2a282e2030a08ea2b8d5e85c`（2026-12-15）；最新 pipeline **#1165969 = success**
- 真源：GitLab API `notes`（2026-12-16 11:5x +08 重抓）+ `patches-userland/stevia-split-kbd-{upstream,r111,r112}-20261215/`

## 1 时间线（2026-12-15，UTC）

| 时间（UTC） | 谁 | 事件 | 内容 / 读数 |
|---|---|---|---|
| 2025-11-20 | guidog | issue **#72** | “Split layouts in landscape”；同日评论：不要增加可配置性，但 split 做进开箱体验是「nice, isolated project」 |
| 03:42 | 我方 | 开 **Draft MR !350** | 单提交 `3a2176c`（7 文件 +1025/−11）：`us-split.json`、split 几何、`insert_xkb_split_layout`、测试；`Closes:#72` + `Signed-off-by` + `Assisted-by` |
| 03:46 | CI | pipeline **#1165722 failed** | 阻塞 job `test-layouts`：`us-split` 非 xkb 布局名 → NULL → Handy-CRITICAL abort；`format-check`/Alpine build 为 allow_failure |
| 04:21–04:24 | 我方 | amend `bb9269d` + 升级描述 | 加 `insert_xkb_test_layout()`；pipeline **#1165762 success**；MR 描述 API 升级为多行 15 行/952 字符 |
| 07:47 | guidog | 第一轮评审（3 条） | ① inline `` `test_` ? ``（`POS_TEST_LAYOUT` 分支）；② 总评：split 为何不能与普通布局统一？若不能为何不用派生类？应拆 fixes/prep/feature，且缺测试；③ 09:30 inline：`That's not how such keys are added. See !351`（`@enter@` marker） |
| 10:38 | 我方 | 3 条回帖 + 新 head `d9e43aa` | 三提交：`887cee2` fixes（NULL symbol 过滤 + 回归测试）、`0690e08` prep（`PosOskWidget` 可派生 + vfunc）、`d9e43aa` feature（`PosOskSplitWidget` 派生类 + `us-split.json` 功能键照 !351 改 key 对象 + `test-osk-split-widget` 6 子测）；中间态 `bd76c9c` pipeline #1165958 因测试缺 NULL 终止符失败，修后 **#1165969 success**；描述更新为 18 行/1160 字符 |
| 13:39 | guidog | 第二轮评审（3 条） | ① inline：`It's clear what this does but you can't break the layout code like this. Split layouts are regular wide layouts with some spring factor.`；② inline NULL symbol：`Where is that the case? Which layouts are currently missing symbols? If anything this should be runtime check but a key without a symbol looks wrong.`；③ 总评（13:42）：先讲清目标与设计——实现逻辑、配置怎么工作、spring 如何把两簇推到边、布局如何产生（是否维护多套）、如何选择、何时提供给用户 |
| 14:22 | 我方 | 3 条回帖（无代码改动） | ① 同意重写为普通布局 + spring/spacer 键（中间键吸收空宽、stagger 行用小 spacer），去掉 `PosOskSplitWidget` 与 split 特判，并重看 `POS_TEST_LAYOUT`；② 设计说明：目标=安卓 IME 式分栏、layout first；不新增 GSettings，走现有布局菜单；布局集暂只 `us-split.json` 一个 opt-in；仅菜单选择、不自动切；撤掉派生类与无关 commit；③ NULL symbol：当前布局都不触发，只有 JSON 里 icon-only 键会触发，与本 split 无关，撤出 MR 留给 !351 |
| 15:45 | guidog | 最新回复 | `A PosOskSplitWidget might still be useful. That's why I'm arguing that you pin down the full design first to save you same busy work :smile:` |

## 2 现况

1. MR 仍 open/Draft，head 仍是 `d9e43aa`（**派生类 + NULL symbol fix 仍在分支上**），与 14:22 回帖承诺的「普通布局 + spring/spacer、撤派生类/撤 fix」不一致——尚未重写。
2. 最新 CI（`d9e43aa`）全绿（阻塞 job 全 success；Alpine allow_failure 仍基础设施红）。
3. guido 的最新口径有两点要同时满足：
   - 13:39：split 应是 **regular wide layouts + spring factor**（不要把 split 当特殊布局代码路径）；
   - 15:45：**`PosOskSplitWidget` 仍可能有用**，但先 **pin down full design** 再写代码。
   ⇒ 不是立刻改代码，而是先把设计提议发出去对齐。
4. 设备侧仍是本地 v3 分栏件（与上游分支无关联，零触碰）。
5. 网络：本机带代理走 gitlab.gnome.org 会 TLS 失败；`env -u https_proxy …` 直连 API 200 可用。

## 3 打算做的事（顺序）

1. **写设计提案（文档/回帖，不动代码）**：覆盖 guido 要的六问——
   - 目标：宽屏（横/竖）左右分簇 + 中间留白，功能键两拇指可及；
   - 数据/实现：row = 左簇 + **spring/spacer 键** + 右簇，stagger 行用 spacer；span/宽度语义（固定宽键 + 可伸缩 spring 分配剩余宽度）；通用布局代码只新增 spacer/spring，不引入 split 分支；
   - 是否保留派生类：明确回答 guido 15:45（默认倾向「纯数据 + 通用 spring」；若需要 split-only 几何则说明派生类边界）；
   - 配置/选择：不新增 GSettings key，沿用布局菜单 `English (US)` / `English (US) (Split)`；不自动切（自动切列为 follow-up）；
   - 布局集：只维护 opt-in 文件 `us-split.json`（或后续从 base 生成，成本对比）；
   - 何时提供：先只在布局菜单，不按用途/提示强推。
2. **发 MR !350 评论（或 issue #72）请 guido 确认设计**，等一句认可再动代码（`upstream-pr-etiquette`）。
3. **按确认后的设计重写分支**（基于上游最新 main；若 !351 先合入则同步其 key 对象格式）：
   - commit 1：通用 spacer/spring 支持 + 单测；
   - commit 2：`us-split.json` + 布局菜单注册 + 测试；
   - **删除** `887cee2` NULL-symbol fix（归 !351）与 `PosOskSplitWidget`（若设计未保留）；
   - 重看 `POS_TEST_LAYOUT` 特判（最好通用化：非 xkb 布局名映射/跳过不产生 CRITICAL）。
4. **本地门**：交叉构建 0 warning、`meson test`、几何自检 15 负控制、`git apply --check`；推送 fork 分支更新 MR 描述；看 CI；逐条回帖。

## 4 指针

- MR !350 / issue #72 / 参照 MR !351
- 备料：`patches-userland/stevia-split-kbd-{upstream,r111,r112}-20261215/`
- 报告：`reports/stevia-upstream-prep-20261215.md`、`reports/stevia-mr350-r111-20261215.md`、`reports/stevia-ci-r107-20261215.md`
- 本地设备件：`reports/stevia-split-kbd-{20261213,v3-20261213,decisions-r96-20261213}.md`
