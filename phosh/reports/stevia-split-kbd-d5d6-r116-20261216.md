# 分栏键盘 D5/D6（r116 lane C，2026-12-16）

> 输入：`phosh/archive/2026-12-21-decisions/stevia-split-kbd-decisions-r96-20261213.md`（D5/D6 行）、`reports/stevia-split-kbd-20261213.md`、
> `reports/stevia-split-kbd-v3-20261213.md`、`patches-userland/stevia-split-kbd-{20261213,r111-20261215,upstream-20261215}/`。
> 写面：只落 `patches-userland/stevia-split-kbd-r116-20261216/`、`out/stevia-d5d6-r116-20261216/`、
> `reports/stevia-split-kbd-d5d6-r116-20261216.md`、`reports/artifacts/stevia-r116-20261216/`、
> `reports/artifacts/r116/STEVIASPLIT-D5D6/receipt.md`。**未改** `scripts/**`、`TASKS/**`、`versions/**`、`INDEX.md`、
> `reports/stevia-mr350-*`，未 commit/push，零设备写。

## 0 结论（两行）

| 项 | 判词 | 一句话 |
|---|---|---|
| **D5** q 行 hint 只画、不做长按候选 | **PASS（主机侧：布局字段 + 解析器/渲染/长按路径 + 静态门 + 构建/行为级验证）** | 新构造属性 `PosOskKey:hint`；`us-split.json` q 行改对象式 `{"symbol":"q","hint":"1"}`；长按只读 `symbols` ⇒ q/w/r/t/y/p 不再弹 `{数字}`、e/u/i/o 只剩变音候选；旧数组格式仍兼容。静态门 A9 `--selftest` 15 NEG 全红；`ninja` rc=0；qemu 行为测试三行读数。**未上机看长按弹窗视觉**（设备写留父会话）。 |
| **D6** 竖屏 `tap` 无 Transform 0 标定 | **根因/修法 PASS（离线）；真机标定+逐键回放 未证实** | 根因 = `scripts/device-ctl touch_native()` 只认 Transform 270，其它 transform 直接 rc=1（竖屏 0 不可用）；且设备 2026-12-16 18:26 实读 `Transform: 90` ⇒ 连当前横屏都 rc=1。修法 = 0004 补丁按 wlroots `apply_output_transform` 给全 0/90/180/270 四支（`--selftest` 100/100 PASS）。真机竖屏三点标定/逐键回放需旋屏+TouchPoints+注入（设备写），本轮按只读边界**未做**，给出回放落点与命令。 |

## 1 D5 — hint 与长按候选解耦

### 1.1 根因（v3 现状）

`src/layouts/us-split.json` normal q 行的 `["q","1"]` 走 `parse_row()` 的数组分支 →
`parse_symbols()` 把下标 1..N 全部塞进 `PosOskKey:symbols`。同一份 `symbols` 同时被两处消费：

- `draw_key()`（`pos-osk-widget.c:1718-1725`）：`render_hint(..., symbols[0], ...)` 画右上角；
- `on_long_pressed()`（`pos-osk-widget.c:1482-1528`）：`symbols = pos_osk_key_get_symbols(key)` 全量作为弹窗候选。

⇒ `q` 长按弹 `{1}`、`e` 长按弹 `{3, è, é, ê, ë, ē}`（数字混进变音集合）。

### 1.2 改法（`0003-osk-split-hint-field-not-longpress.patch`，4 文件）

| 文件 | 改动 |
|---|---|
| `src/pos-osk-key.c` / `.h` | `PosOskKey` 新增 `hint` 字段、`PROP_HINT` 构造属性（`g_param_spec_string ("hint", ...)`）、`pos_osk_key_get_hint()`、finalize 释放 |
| `src/pos-osk-widget.c` | `draw_key()`：`hint = pos_osk_key_get_hint(key)`；`if (hint == NULL && symbols) hint = symbols[0]`（旧格式兼容）；`render_hint(..., hint, ...)`。`on_long_pressed()` **不改**（只读 `symbols`；空则 `return`） |
| `src/layouts/us-split.json` | normal q 行 10 键改对象式（layout 本就支持对象键，见 `ir.json`）：`{"symbol":"q","hint":"1"}` … `{"symbol":"e","hint":"3","symbols":["è","é","ê","ë","ē"]}` … `{"symbol":"p","hint":"0"}`；其余 3 层与几何**零改动** |

跨版本兼容：数组式 `["q","1"]` 语义不变（hint 回退 `symbols[0]`、长按仍出 `1`）；`hint` 字段只在对象式显式给出时生效。补丁可打性：`git -C ~/elden-cache/wt/stevia-rebase-20261202 apply --check` OK（日志 `10-patch-apply-check.log`）。

### 1.3 单变量与阴性对照（A/B + NEG 全红）

| 臂 | 布局 | 源码 | 门结果 |
|---|---|---|---|
| **A（旧布局/阴性）** | `~/elden-cache/wt/.../us-split.json`（v3 数组式） | 已打补丁 | `A9.1` **10 条 FAIL**（`q-row key i is not an object with an explicit "hint"`），rc=1 |
| **B（新布局/阳性）** | `out/.../work/stevia-src/src/layouts/us-split.json`（0003） | 已打补丁 | `A9 layout: keys=10 hints=['1'..'0']`，**PASS**，rc=0 |
| 几何门（两臂同值） | 上述两布局 | 同上 | `u=53 half=285 gap=419 (41.4%)` **PASS**（几何未被这次单变量改动） |

- 新门 = `patches-userland/stevia-split-kbd-r116-20261216/check-split-kbd-hint.py`：A9.1 布局（显式 hint、hint 不进 symbols、symbol/hint 非空、hint 不重复、条目类型）、A9.2 widget（渲染读 hint + 回退 + 长按只读 symbols + 空 symbols 提前 return + 长按里不得出现 `get_hint`）、A9.3 key 源（PROP_HINT / param spec / getter / finalize / 头声明）。
- `--selftest`：**15 个 NEG 全红**（7 布局 mutant：数组式键 / 整份 v3 基线 / hint 混进 symbols / 缺 hint / 空 hint / 缺 symbol / hint 重复；4 widget mutant：删 get_hint / 长按用 hint / 删空 symbols return / 删旧格式回退；4 key 源 mutant：删 PROP_HINT / getter / 头声明 / finalize）。
- 行为级（qemu-aarch64 跑真 `pos-osk-key.c` + json-glib `json_gobject_deserialize`，源码 `out/.../work/hint-deser-test.c`）：
  ```
  q-hint-only: symbol=q hint=1 symbols=[]
  e-hint-accents: symbol=e hint=3 symbols=[è,é,ê]
  legacy-array: symbol=q hint=(null) symbols=[1]
  ```
  ⇒ 新格式 `q` 的 `symbols=[]` 命中 `on_long_pressed` 的空 symbols 提前 return（无弹窗）；`e` 候选只剩变音；旧数组格式 `symbols=[1]` = 「未改布局仍出 1」阴性对照，向后兼容。
- 构建：`meson setup` + `ninja -C _b -j24` rc=0（真 `pos-osk-key.c`/`pos-osk-widget.c`/gresources 全重编）；件 sha `ac211f34…90688`（**未部署**；与 v3 在役 sha 差异仅因构建路径嵌入 debug info）。

### 1.4 D5 未测面（诚实）

- 真机长按弹窗视觉（`pos-char-popup` 在 split 小键上的候选集合/journal 行）未上机——需部署新件（设备写），留给父会话。
- 其余布局的 hint 回退路径只由源码级门覆盖；未逐语言布局回归（改动只在 `us-split.json` normal q 行）。

## 2 D6 — 竖屏（Transform 0）触摸换算与回放

### 2.1 根因（源码级 + 设备只读读数）

- **代码根因**：`scripts/device-ctl` `touch_native()`（r78 后）把公式钉死在 Transform 270：
  `if [ "$t" != "270" ]; then echo "...只标定了 Transform 270..."; return 1; fi`。竖屏（`Transform 0`
  或 180）与另一横屏朝向（`Transform 90`）全部 rc=1。
- **设备只读读数**（`scripts/device-lock.sh -w 1200 ssh …`，18:12 与 18:26 两次一致；零写/零注入/零重启，`logs/01-device-readonly.log`）：
  `DSI-1 1904x3040@165, Transform: 90, Scale: 3.000000`；内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；
  `/usr/bin/phosh-osk-stevia` sha `fc67b798…a439`（= v3 在役件；divert `elden-stevia-059-override` + `apt-mark hold` 在位）；
  OSK `active`；`systemctl --failed` = 0；本 boot `Split layout` journal 行 = 0。
  **注意：设备当前是 Transform 90**（不是 r78 标定的 270）⇒ stock `device-ctl tap` 此刻连横屏都 rc=1。
- **换算推导**（wlroots 0.20.x 源码 `types/wlr_cursor.c:725-768 apply_output_transform / :877-899 handle_touch_*`）：
  libinput 归一化 `[0,1]` → 按 output transform 旋/镜 → 映射进逻辑布局盒（`wlr_output_effective_resolution`，
  90/270 交换宽高）：
  | t | 公式（逻辑→面板原生注入） | 依据 |
  |---|---|---|
  | 0 | `px = lx·s，py = ly·s` | NORMAL：`dx=x, dy=y`（本轮补） |
  | 90 | `px = ly·s，py = mh − lx·s` | `dx=1−y, dy=x`（本轮补；= r78 阴性对照支） |
  | 180 | `px = mw − lx·s，py = mh − ly·s` | `dx=1−x, dy=1−y`（本轮补） |
  | 270 | `px = mw − ly·s，py = lx·s` | `dx=y, dy=1−x`（r78 E5 三点实测支，残差 ≤6 px） |

### 2.2 修法（`0004-device-ctl-touch-transform-generic.patch`，只出补丁、**未应用**）

- `touch_native()` 四支齐全；逻辑尺寸按 transform 取（竖屏 634.67×1013.33，横屏 1013.33×634.67）；
  `FLIPPED_*` 仍拒绝；越界 rc=2 保留。
- `--selftest` 增 4 个 transform 换算 + 竖屏越界：**100/100 PASS**（原 95/95 无回归）。`git apply --check` OK。
- 验证在副本 `out/stevia-d5d6-r116-20261216/work/ctlcheck/scripts/device-ctl`（真件是仓库 `scripts/device-ctl`，只读）。

### 2.3 单变量 / 阴性对照 / 判词依据（`logs/08-D6-transform-selftest.log`）

- **单变量（离线）**：同一 `device-ctl`，只差 0004 补丁——stock 在 t=0/90/180 必 rc=1 且报「只标定了 Transform 270」；
  patched 四支全通（`(560,405)` 分别 → t0 `(1680,1215)`、t90 `(1215,1360)`、t180 `(224,1825)`、t270 `(689,1680)`，
  t270 与 r78 实测式逐值相等）。
- **r78 实测回归**（3 点）：阳性残差 **5.3 px**（阈值 <20），阴性 t90/t0/t180 = **3961 / 1587 / 2572 px**（>1000），
  判别比 **298×**。
- **竖屏阴性控制**：t=0 把公式错当 t=270 → `(951,1518)` 变 `(386,951)`；轴互换 → `(1518,951)`；
  竖屏逻辑宽 634.67 下 `lx=700` 必须越界（stock/patched 实现均据此判定）。
- **竖屏帧像素核验**（缓存既有竖屏 v3 帧 `out/stevia-split-v3/port_v3_zh.png`，1904×3042，只读）：
  5 个回放落点落在键面（fill 0.91/0.76/0.94/0.76/0.94），中缝阴性点（逻辑 x=317）fill=0.00。
- **设备级单变量不成立（诚实标注）**：竖屏标定需要 `wlr-randr --transform 0` 旋屏 + 开 `TouchPoints` +
  注入触点，均属设备状态写/运行中 D-Bus 修改，本轮只读边界内不做 ⇒ 真机标定与逐键回放判 **未证实**，不是失败。

### 2.4 竖屏逐键回放（未执行；待父会话授权设备写）

布局几何（v3 报告 §2，portrait：`u=48,g=4,m=8,stagger=0.25`，surface 634×212），逻辑落点 = 帧像素/3：

| 键 | 逻辑 (lx,ly) | 面板原生注入 (t=0) | 帧像素核验 |
|---|---|---|---|
| `q` | (32, 814) | (96, 2442) | 键面 fill 0.91 |
| 左 `空格` | (212, 970) | (636, 2910) | 0.76 |
| 左 `v` | (240, 918) | (720, 2754) | 0.94 |
| 右 `空格` | (422, 970) | (1266, 2910) | 0.76 |
| 右 `v` | (394, 918) | (1182, 2754) | 0.94 |

期望：初值 `ab` → 依次 5 tap ⇒ `abq v v`。授权后步骤：
1. `su - xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 wlr-randr --output DSI-1 --transform 0'`
   （并建议先 `scripts/touch-calib.sh --run` 扩到 t=0 三点实测复核公式；r78 只测过 270）。
2. 布局菜单选 `English (US) (Split)`；起 `elden-osk-flow-target --text ab …`。
3. 用打补丁的 `device-ctl tap` 按上表 5 点连点；`--dump` 验 `abq v v`。

## 3 产物与复现

- 补丁/门脚本：`patches-userland/stevia-split-kbd-r116-20261216/{0003-…patch,0004-…patch,check-split-kbd-hint.py,check-split-kbd-touch-transform.py,README.md}`
- 日志（原始命令+读数）：`out/stevia-d5d6-r116-20261216/logs/01..10-*.log`
- 工作副本与行为测试件：`out/stevia-d5d6-r116-20261216/work/{stevia-src,hint-deser-test.c,hint-deser-test,ctlcheck}`
- 复现命令：见 `patches-userland/stevia-split-kbd-r116-20261216/README.md`「复现」节（全主机侧、零设备写）。

## 4 边界

- 未改上游 MR !350 分支/设计；未写 `reports/stevia-mr350-*`（并发 peer 产物，只读）；未改 `TASKS/**`/`versions/**`/`INDEX.md`。
- 设备全程只读（持 `device-lock -w 1200`，两次 ssh 只读查询）；未部署新件、未旋屏、未注入。
- 未 git commit/push。
