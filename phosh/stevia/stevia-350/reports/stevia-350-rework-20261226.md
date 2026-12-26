# stevia !350（split keyboard / #72）整改报告 — 2026-12-26

- 主题：`World/Phosh/stevia!350`（Draft: osk-widget: Add split (two thumb) layouts）与其同题 issue
  `#72 Split layouts in landscape`；审计依据 `upstream/reports/inflight-mr-audit-20261226/lane-a-gnome-phosh.md` §2.5。
- 状态：**本地整改完成并已上机（横屏 + 注入触摸），未外发**（无 push / 无 MR 改描述 / 无评论）。
  未解决项在 §6、未上机/未证实项在 §7。
- 设备测试报告：`phosh/stevia/stevia-350/reports/stevia-350-rework-device-20261226.md`
  （证据目录 `phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226/`：`logs/01..06`、
  `screenshots/01..15`、`bin/`、`backup/`、`SHA256SUMS`）。
- 备料目录：`phosh/stevia/stevia-350/drafts/stevia-350-rework-20261226/`（补丁、MR 描述、回帖草稿、gate
  receipts、构建日志、`PUSH-COMMANDS.sh`；真机读数已回填到 MR 描述/回帖/README/脚本，preflight 已重跑）。

## 0 结论（数字）

- 上游 MR head 仍 `d9e43aa6`（3 提交：`887cee21` NULL-symbol fix + `0690e080` derivable + `d9e43aa6`
  split）；本地 fork 分支/树**不存在**，本次从上游克隆并 `fetch refs/merge-requests/350/head` 复核。
- 整改后分支：**2 枚提交**，基于当前 main `ec0d0a7`（比 MR base `8815209` 多 3 个翻译提交，无代码冲突）：
  - `e2b95db` `osk-widget: Support spacer keys and a keyboard width`
  - `1e2295d` `layouts: Add a split (two thumb) layout for us`
- 改动 11 文件 +701/−26（新增 `src/layouts/us-split.json` 211 行、`tests/test-osk-split-layout.c` 304 行）。
- 构建：aarch64 交叉 `meson setup` rc=0、`ninja` rc=0 / **0 warning**（head 与 commit 1 各自成立）。
- 测试：`meson test` **14/14 Ok, 0 Fail**（含新 `test-osk-split-layout` 4 子测、`test-osk-widget` 新增
  `spacer_keys`）；gtest 直跑 12 个二进制 **28 ok / 0 not ok / 2 SKIP（基线同）**。
- 门禁：`upstream-gate check` MR 描述 `rc=0`（PASS 21 / WARN 1 / FAIL 0）、回帖 `rc=0`（PASS 18 /
  WARN 2 / FAIL 0 / SKIP 1，U1 已清）；receipt 在 `gate/receipt-{mr,reply}.json`（回填后重跑于
  2026-12-26T04:27:18Z，TTL 到 08:27:18Z，原输出 `logs/gate-preflight-20261226.log`）。
- 设备实测（2026-12-26，报告见起首指针）：`e2b95db`+`1e2295d` 交叉构建物 sha `42acc13b…ff4` 已上机；
  菜单 `English (US) (Split)` 可选；横屏 4 行 / 键距 55.9 logical / spring 396 logical = 41.7% / 双 2u space /
  功能键布局；9 键点击流逐字一致；shift/backspace/123/enter 通过；跨键滑取消/同键滑出 q；
  中央 spacer tap 不可按且 critical=0/assertion=0；PID 27987 稳定无 core；已恢复测前件 sha `13b74d18…`、
  布局回 `English (US)`、failed=0。

## 1 审计 §2.5 五条问题逐条对账

| # | 审计条目 | 现状（整改前 `d9e43aa6`） | 本次整改 |
|---|---|---|---|
| 1 | 5 条 guidog 线程未 resolve；实现与 12-20 自述/guidog 口径相反 | `PosOskSplitWidget` 派生类 394 行 + `pos-osk-widget-priv.h` 150 行 + vfunc 5 个 + JSON `null` 群集 + `"split"` 几何块 | **全部删除**：无派生类、无 vfunc、无 priv 头、无 `split` 几何块、无 `null` 群集；`us-split.json` 是 regular layout（spacer/spring） |
| 2 | 已承诺移除的 NULL-symbol commit `887cee21` 仍在（helper + tests） | `pos-osk-widget.c` 新 helper 里的 `if (symbol)` 条件 + `test_symbols_without_symbol` 仍在 | **整枚移除**：helpers 回到 main 原样；测试只新增 spacer 相关断言（`spacer` 键不进 `symbols` 列表，按 `use` 判定，不是按 symbol NULL 判定） |
| 3 | `POS_TEST_LAYOUT` 特判（`insert_test_layout` + `split_osk_name` 特判 / `test-load-layouts` 的 `-split` 后缀分支） | 3 处特判 | **去掉**：`insert_test_layout` 删除、`pos_input_surface_constructed` 回到 main 一行；改为 `insert_xkb_layout` 内**通用回退**：没有 xkb keymap 的布局文件（`gnome_xkb_info_get_layout_info` 失败）直接按布局文件名加载（`src/pos-input-surface.c:2185-2195`）；`test-load-layouts` 同样改成「有 xkb keymap 走原路，否则直接载入布局文件」 |
| 4 | R1 轻微 reflow：`parse_rows` 签名折行 | MR 改了该行 | **未改该行**（`git diff` 不含 `parse_rows` 签名；`check-style.py --dry-run` 唯一提示就是这一行 main 既有行，我们保留上游原样） |
| 5 | alpine build 失败被掩（allow_failure） | `/tmp/stevia-ci-r107/…` 记录 `so:libxml2.so.2` 断链，r107/r111 均同 | **未解**：本地无法跑 alpine 容器；非本 MR 引入（基线同），见 §7 |
| 6 | 依赖 !351（`layouts: Add all keys to the layout`，head `d0e665f`，未合入） | `us-split.json` 的功能键按 !351 的 key object 形式内联 | **不再依赖 !351 的形状**：`us-split.json` 只放字符键与 space，功能键（shift/backspace/menu/123/enter）全部由既有 `add_common_keys_pre/post` 生成；!351 合入与否都不需 rebase 该 JSON（如 !351 改 key object 语义，仍要复核） |

另：旧 MR 的 `us-split.json`（692 行）里有多处**重复键**（normal 行1 `g` 两次、行2 `v` 两次；opt 行1
`&` 两次、行2 `;` 两次并丢了 `_` `/`；opt+shift 行1 `^` 两次、行2 `℅` 两次并丢了 `<` `>`）。新的
`us-split.json` 由 `us.json` 机械派生（生成脚本 `/tmp/svbuild/gen_us_split.py`，未入库），并加了
`same-keys` 测试断言「除 space 多一个外，us-split 每层符号多重集 == us」。

## 2 只读复核记录（未外发）

- 上游 MR：`git ls-remote https://gitlab.gnome.org/World/Phosh/stevia.git 'refs/merge-requests/350/*'`
  → `d9e43aa63c94f8cf2a282e2030a08ea2b8d5e85c refs/merge-requests/350/head`（与审计一致）；
  `351/head` = `d0e665f`（`layouts: Add all keys to the layout`，base `8815209`）。
- main：`ec0d0a7`（`8815209..ec0d0a7` 只有 3 个翻译提交：pt/eo/az）。
- 本地备料（只读）：`phosh/stevia/stevia-350/patches/stevia-split-kbd-r111-20261215/000{1,2,3}-*.patch`（旧 3 提交）、
  `drafts/stevia-split-kbd-{upstream,r111,r112,reply-layout-sets}-2026121x/`、`reports/stevia-mr350-*.md`。
- 无本地 fork 分支/树：`/tmp/stevia-main`、`/tmp/stevia-check` 只有 upstream `main`；本次在
  `/tmp/stevia-rework-2626` 克隆 + fetch MR ref（`origin/mr350`）。

## 3 新实现（regular layout + generic spacer/spring）

`e2b95db osk-widget: Support spacer keys and a keyboard width`
- `src/pos-enums.h`：`PosOskKeyUse` 增 `POS_OSK_KEY_USE_SPACER`（JSON `"use": "spacer"`）。
- `src/pos-osk-widget.c`：
  - `parse_row`：spacer 键不进 `self->symbols`（符号表不被 spacer 截断）。
  - `parse_rows`：`layer->width = MAX (max_width, self->layout.width)`；扩展键选择改为
    **优先 spacer，其次首个 `expand` 键**（这样一行里的两个 space bar 保持 2.0，中间 spacer 吸收空宽）。
  - `parse_layout`：读顶层可选 `"width"`（key 单位）；`pos_osk_widget_layout_free` 复位。
  - `locate_key`：落在 spacer 返回 NULL；`key_press` 对 NULL 直接忽略（原来 `g_return_val_if_fail` 会 critical）；
    touch/motion 跨键拖动遇 NULL 走 cancel；`key_release_action` 增 spacer 分支；`draw` 跳过 spacer。
- `src/pos-osk-key.c`：`width` 下限 1.0 → 0.01（行内 stagger 用 0.5 单位的 spacer）。

`1e2295d layouts: Add a split (two thumb) layout for us`
- `src/layouts/us-split.json`：`"width": 17`；每层 4 行 = 左簇键 + `{"use":"spacer","expand":true,"width":1.0}` +
  右簇键；第 2 行两端各加 `{"use":"spacer","width":0.5}` 做 half-key stagger；space 行写 `[","] [" "] spacer [" "] ["."]`（两拇指各一个 space bar）；功能键由 common keys 生成。
- `src/pos-input-surface.c`：`insert_xkb_layout` 对无 xkb keymap 的布局文件直接载入（通用回退）；
  `insert_xkb_split_layout`（`<name>:split` + `"%s (Split)"` 翻译串）仍在，负责把 `<layout>-split.json`
  作为 `(Split)` 变体加进布局菜单（仅在基础布局是 xkb 布局时）。
- `pos-osk-widget.c`（`parse_layout`）：无 `display_name` 时回退到布局文件 `name`（供直接载入路径 / 菜单显示）。
- 测试：`tests/test-osk-split-layout.c`（geometry / spring / spacer-not-pressable / same-keys 4 子测）、
  `tests/test-osk-widget.c::test_spacer_keys`、`tests/test-load-layouts.c` 通用回退；`tests/meson.build` 注册。

1200×240 面高实测（测试断言值）：key width = 1200/17 = 70.6 px、key height = 60 px；row0 左簇 5 键贴左
（x=0）、右簇 5 键贴右（end=1200）、中间 spring = 7 units = 494 px（**41%**）；row1 两簇内缩 0.5 unit = 35 px；
row3 两个 space bar 各 2.0 unit、spring 7 unit。旧实现（派生类）在同尺寸下是 53 px 方键 + 5 px gap + 12 px margin。

## 4 本地构建 / 测试（可复现命令在 drafts README）

环境：`aarch64-linux-gnu-gcc` + sysroot `device/out/sysroot-sid-arm64`（略坑：sysroot 的 343 个 `.pc`
里 prefix 仍写旧路径 `~/y700-elden/out/...`（拆分迁移前），本次在 `/tmp/svbuild/sysroot-pc` 重写副本；
libsoup 3.6.5 → pc-shim 3.6.6；sysroot 缺 `libhunspell-dev` → 从 Debian 镜像取 dev deb 抽头文件，
`libhunspell-1.7.so` 链到 sysroot 里已有 `.so.0.0.1`；**未改源树**）。

| 对象 | 命令 | 结果 |
|---|---|---|
| head（`1e2295d`）clean 构建 | `meson setup _b3 … --cross-file cross-aarch64-test.ini -Dtests=true` + `ninja` | setup rc=0；ninja rc=0；**0 warning**（`logs/ninja-b3.log`） |
| head 测试（`meson test`，qemu exe_wrapper） | `xvfb-run -a meson test -C _b3` | **14/14 Ok / 0 Fail**（`logs/meson-test-log.txt`） |
| head gtest 直跑（`MALLOC_PERTURB_=125`、`G_DEBUG=gc-friendly,fatal-warnings`） | 12 个 `tests/test-*` | 12/12 rc=0，28 ok（`logs/meson-tests-final.log`）；main 基线 23 ok |
| commit 1（`e2b95db`）单独构建 | worktree `wt1`，`meson setup _b1` + `ninja` | rc=0，0 warning；`test-osk-widget` 2/2 ok、`test-load-layouts` ok（`logs/ninja-c1.log`） |
| 补丁系列 | main `ec0d0a7` 纯树 `git apply 0001` → `git apply --check 0002` | rc=0（按序） |
| 风格 | `python3 .gitlab-ci/check-style.py --sha ec0d0a7 --dry-run` | 唯一提示 = main 既有 `parse_rows` 签名折行（未改）；无我们新增的格式问题 |
| `POS_TEST_LAYOUT` 路径（无 phosh 合成器） | scratch harness（`include pos-input-surface.c`，`G_DEBUG=fatal-criticals`） | `us-split` → visible child `us-split`、display name `English United States (Split)`、rc=0（无 critical）；`us` → `xkb:us`、osks=2（us + (Split) 变体）；`bogus` 仍失败（与 main 同，未回归） |
| JSON / po 侧 | `json.loads` + gresource 预处理构建通过；`po/POTFILES.in` 含 `src/pos-input-surface.c`；新增串 `"%s (Split)"` 不需改 .po | OK；`intltool-update` 本机缺（CI `check-po` 待跑） |

## 5 设计收敛（待维护者答复，未替其决定）

`REPLY-design-20261226.md` 要点（草稿，未发）：
- 说明分支按「regular wide layout + spring」重写，NULL-symbol commit 已撤，派生类/vfunc 已撤，`test_` 特判已无。
- 问两件仍开放的事（不预设结论）：
  1. **选择方式**：现为布局菜单条目、不自动切（我们上一轮的立场）；要不要默认在 landscape 自动选宽布局、由什么触发（monitor 比例 / 面高）；
  2. **派生类**：plain widget 已能出几何，故删；派生类唯一独有收益是「方键按面高算」而非「按 units 网格」
     （key width = 面宽 / 声明宽），是否值得留一个只做按键尺寸的子类。
- MR 描述的 "Open from review" 段同样只列这两个问题。

## 6 未做 / 未解决 / 与旧 MR 的差异（如实）

1. **几何口径变了**：旧实现是像素常量（margin 12 / gap 5 / stagger 0.5u）+ 由面高推方键 u（`u<32` 回退 plain、
   portrait 收紧 margin/gap/减半 stagger、`get_key_scale` +12% 字号）；新实现是**纯 key-unit 网格**：键宽由
   `面宽/声明宽(17)` 决定（1200 宽 → 70.6 px）、键高由面高/4 决定（60 px，非正比方键），无 margin/gap 像素常量
   （键间 4 px 见既有 CSS `pos-key{margin:2px}`），**无 portrait 特判、无 `u<32` 回退**（窄屏只会等比变小）。
   ⇒ 这是 §5 第 2 问的核心，等维护者表态后可再决定是否加回派生类/像素旋钮。
2. **stagger 用数据表达**（行两端 0.5 unit spacer），要 0.5 单位必须放宽 `PosOskKey:width` 下限（已放宽到 0.01）。
   upstream 若不愿放宽 key 宽度范围，这条要换写法（例如 stagger 不进 JSON）。
3. **布局菜单条目只在本次会话有效**：`(Split)` 变体由 `insert_xkb_split_layout` 在插入基础布局时临时加进
   deck/osks 列表，选择不写回 GSettings（与旧 MR 同）。另外 `layouts.json` 里也会出现
   `layout-id: us-split`（`write-layout-info.py` globs 全部 `src/layouts/*.json`），现在 `xkb:us-split`
   作为 input source 也能直接载入（新加的通用回退），但若 sources 里同时有 `xkb:us` 与 `xkb:us-split`，
   菜单里会出现两个 split 变体（`xkb:us:split` 与 `us-split`）—— 未修，属设计问题（自动/显式/来源唯一性）。
4. **`meson test` 里的 layout JSON 校验**：本机无 `json-glib-validate`（meson 按 `required:false` 跳过），
   CI `test:native-debian-forky` 会跑；`us-split.json` 语法已用 `json.loads` 与 gresource 预处理验证。
5. **5 条 guidog 线程仍未 resolve**：本轮不动 GitLab（不 resolve、不回帖）；待放行后按 §9 命令操作。
6. **alpine build 失败**（`so:libxml2.so.2` 断链，allow_failure）：未解；本地无法验证，属基线/基础设施。
7. **依赖 !351**：不再依赖其 key object 形状，但 !351 若改布局语义/字段，仍需复核 `us-split.json`。
8. **review-log**：`device/drafts/upstream/review-log.md` 不在本主题目录，本次未写（按技能要求应由放行方补一行）。

## 7 未证实 / 未上机

**已上机（2026-12-26，详见 `stevia-350-rework-device-20261226.md`）**：横屏 split 几何（4 行 / 键距 55.9 logical /
spring 396 logical=41.7% / 双 2u space / 功能键 1.5u·2u）、`English (US) (Split)` 菜单可选、9 键点击流逐字一致、
shift/backspace/123/enter、跨键与 spacer 滑动取消/同键滑出 q、中央 spacer tap 无输入（critical=0 / assertion=0）、
PID 27987 稳定无 core、测前件 `13b74d18…` 已恢复（布局回 `English (US)`、failed=0）。

**未上机**：
- 竖屏（transform 0/90/180）split 几何与拇指可达性（本轮仅横屏 transform 270）。
- 真手指落点观感与双拇指长时间输入舒适度（本轮为 `uinput-touch` 注入触摸 + 截图/靶子读数）。
- 长按字符候选弹窗（本轮未点长按；spacer 不进 `symbols` 仅由本地单测覆盖）。
- `osk-features` 开启 `key-drag` 时的跨键滑动（设备现设 `['key-indicator']`，实测跨键取消符合代码）。
- landscape 自动选宽布局（设计未定，未实现；本轮验证为菜单显式选择）；`(Split)` 变体在 phosh 实际 deck 里的
  swap/尺寸；`layouts.json` 的 `us-split` 条目在 pms 输入源对话框里的实际显示。

**未证实 / 未跑**：
- 旧 MR 描述里的 "On a 240 px high surface: 4 rows … 53 px keys" 仍是旧实现自述；新实现的真机读数仅横屏
  950×595 逻辑宽一份（`1200×240` 面仍只是本地单测断言 + headless 路径）。
- CI（pipeline 要等 push 后才生成）；`check-po`（缺 intltool）；`sanity`（ci-fairy 的 commit 规则我只手工核了
  `.gitlab-ci/commit-rules.yml` 的正则 + 行宽 ≤75）；alpine build 基线红未解。

## 8 待放行外发（只给命令，未执行）

见 `phosh/stevia/stevia-350/drafts/stevia-350-rework-20261226/README.md` §2–§3 与 `PUSH-COMMANDS.sh`：
1. `git push --force-with-lease=refs/heads/osk-split-layouts:d9e43aa6… <fork-ssh> HEAD:refs/heads/osk-split-layouts`；
2. `PUT /projects/19269/merge_requests/350` 只改 `description`（`MR-DESCRIPTION.md`，1189 字符 / 22 行，已含真机读数与未上机边界；标题与
   Draft 态不动 —— 标题仍 `Draft: osk-widget: Add split (two thumb) layouts`，若放行方要改成 `layouts: Add a
   split (two thumb) layout for us` 属新决定，脚本不做）；
3. 可选：讨论 `85a3932e0c8fde3e1827434a52de970396bff526` 发 `REPLY-design-20261226.md`（脚本要
   `STEVIA_350_REPLY=1` 才发）；
4. 放行后：`git ls-remote` 回读 fork sha、看 pipeline（alpine 失败是否仍为基线红）、按审阅结果 resolve 旧线程。

gate preflight 已重跑（2026-12-26T04:27:18Z）：`gate/receipt-mr.json`（rc=0，PASS 21 / WARN 1 / FAIL 0）、
`gate/receipt-reply.json`（rc=0，PASS 18 / WARN 2 / FAIL 0 / SKIP 1），原输出 `logs/gate-preflight-20261226.log`
（TTL 到 08:27:18Z，放行前用 README 里的同一条命令刷新）。

## 9 零越界声明

- 只写了 `phosh/stevia/stevia-350/reports/stevia-350-rework-20261226.md`、`phosh/stevia/stevia-350/reports/stevia-350-rework-device-20261226.md`
  （及其 `phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226/` 证据目录）与
  `phosh/stevia/stevia-350/drafts/stevia-350-rework-20261226/**`（补丁、MR 描述、回帖、README、`PUSH-COMMANDS.sh`、
  `gate/`、`logs/`）；仓内未 `git add/commit`，未改 `upstream/versions/upstream-watch.tsv` 或其他主题目录。
- 第二阶段（设备测试回填）只改：`MR-DESCRIPTION.md`、`REPLY-design-20261226.md`、`README.md`、
  `PUSH-COMMANDS.sh`、`gate/receipt-{mr,reply}.json`（重跑）、`gate/latest.json`（工具同写）、
  `logs/gate-preflight-20261226.log`、本报告；**无上游外发（无 push / 无 MR/issue 改 / 无评论 / 无设备写入）**。
- 工作分支/构建在 `/tmp/stevia-rework-2626`、`/tmp/svbuild`（含跨树 worktree `wt1`/`wtmain`）；`/tmp/svbuild/wtmain`
  只做了 `git apply` 检查（临时副本，未提交）。
- 上游侧：只做了 `git clone` / `git fetch refs/merge-requests/350|351/head` / `git ls-remote`（只读）与
  `glab api` 的 GET 查询（dedup/flood/probe）；**未 push、未 PUT/POST、未 resolve 线程**。
- 设备：阶段一（整改/备料）无 ssh、无 device-ctl、无 fastboot/EDL；阶段二设备测试只走 `device-ctl`
  （测试/恢复，见设备报告 §1–§5）：未写 boot/GPT/分区/固件，未 fastboot/kexec/EDL，未在设备编译，
  结束时已恢复测前件 `13b74d18…` 并读回校验。
- token：只从 `~/.config/pi-auto/tokens.env` 读入内存用于 gate 工具/将来放行脚本，未打印、未落盘；
  `gate/*.json` 里无 token 字段（含 GitLab 返回的 issue/MR 公共字段）。
