# 录屏式 UX 采样工具 `scripts/ux-capture.sh`（r77，2026-12-11）

- 交办：搭一个「输入动作 → 程序响应 → 页面变化」的**按帧**采样器（不是录视频），便于以后对比/复现。
- 本轮纪律：零外发；设备**只读**（只跑 grim / wlr-randr / libinput debug-events / journalctl / logctl / ps，未装包、未改
  `/usr/bin`、未改 schema、未重启服务）；不在写权内的文件一律没动（**`scripts/device-ctl` 一字未改**，见 §8.4）；
  不 git commit。
- 每条结论后面 `→` 跟 file:line 或命令读数。拿不到的写 **SKIP**。

---

## 0. 结论速览（数字先行）

1. **工具落地**：`scripts/ux-capture.sh` 833 行，5 个子命令（`run` / `list` / `diff` / `--selftest` / `--dry-run`），
   产物 = `out/ux-capture-<tag>-<ts>/`（帧 PNG + `MANIFEST.tsv` + `SUMMARY.md` + `scene.txt` + `cmd.log`）。
2. **自证绿**：`scripts/ux-capture.sh --selftest` → **rc=0，31 条 PASS / 0 条 FAIL**，三类坏夹具全部判红
   （坏 PNG rc=4 / 尺寸不一致 rc=4 / 空集 rc=4），好样本 rc=0 且 `ratio`、`bbox` 数值可核。
3. **真机实跑两次**（读数在 §4）：
   - `out/ux-capture-r77-ptr-20261211-153752`：2 帧（1 动作），两帧 **sha 完全相同**（`6e27f147…`，445 920 B ×2）⇒
     帧差 0。这与「指针动作没送到」**不是同一件事**：设备侧 `libinput` 已测到 `POINTER_MOTION +20.00/0.00`，
     而 `grim`（含 `grim -c`）**拿不到光标** ⇒ 指针动作在帧里天生不可见（§8.2，**这是本轮新增的实测限制**）。
   - `out/ux-capture-r77-demo-20261211-153348`：3 帧（1 次触摸点击 + 1.5 s 等待），三帧 sha 互不相同，
     `diff` 读数 1→2 `ratio=0.000297 bbox=3016,251,3031,359`、1→3 `ratio=0.000302 bbox=60,147,3031,359`
     ⇒ 工具链（取帧→落盘→sha→逐帧差）**全通**；但把差图放大 8 倍看，实际变化只是**右边缘一条滚动条像素**，
     目标按钮**没有响应**（页面未导航）⇒ 触摸落点本轮**未证实**（§8.4，含原因与下一步）。
4. **注入闸在设备访问之前**：场景含动作但没 `--allow-input` → rc=3，且**不建产物目录、不连设备**（自证里断言）。
5. **`--dry-run` 不落盘**：只打印将下发的 ssh/grim/ydotool/device-ctl 行（自证里断言）。

---

## 1. 为什么另起一个（不复用现成的）

现成的件都只覆盖一段，拼不出「动作 + 帧 + 可 diff」：

| 现有件 | 它有的 | 它缺的（本工具补） |
|---|---|---|
| `scripts/device-ctl`（grab/tap/swipe/key/type/windows） | 单张截图、单次注入、坐标换算（`touch_native()`，`scripts/device-ctl:387-402`） | 没有「序列」概念：动作与帧不配对，没有 MANIFEST，没有逐帧差 |
| `scripts/osk-face-run.sh` | 场景脚本 + 稠密采样（`readings.tsv`） | 判据绑死 OSK 的 `sm.puri.OSK0 Visible`，帧只用来算 sha8，不做像素差 |
| `scripts/gtk4-row-probe.sh` | 指针/像素判据（hover 带、MAE 阈值） | 只能测一件事，场景写死在脚本里 |
| `scripts/ux-probe.sh` | 三态判据框架（PASS/FAIL/SKIP） | 只读快照，不做输入-响应配对 |
| `archive/20261219-reports-old/device-automation-inventory-20261130.md` §3.2 | **设计**：三档判据 + 阴性对照 + 「连拍间隔 ≥1 s」 | 只有文字，没有实现 |

设计直接抄 §3.2 的三档判据，把第 2/3 档（区域像素 / 整屏差）做成 `diff` 子命令。

---

## 2. 子命令与 DSL

`scripts/ux-capture.sh --help`（正文见 `scripts/ux-capture.sh:2-60`）：

```sh
scripts/ux-capture.sh run <scene|-> [--tag N] [--allow-input] [--dry-run] [--min-gap S]
scripts/ux-capture.sh list                     # 列 out/ux-capture-* 概览（含 STATIC 标记）
scripts/ux-capture.sh list <dir>               # 列某次采样的帧表
scripts/ux-capture.sh diff A.png B.png  [--threshold R] [--tol N]
scripts/ux-capture.sh diff DIR1 DIR2    [--threshold R] [--tol N]   # 按帧序配对
scripts/ux-capture.sh --selftest
```

场景 DSL（解析+全量校验在 `parse_scene()`，`scripts/ux-capture.sh:290-355`；**先校验再执行**，所以坏 DSL 在
`--dry-run` 下也必红）：

```
sleep SECS                       # 非负，可小数
frame NAME                       # 截一帧；NAME 进文件名与 MANIFEST
mouse abs X Y                    # ydotool mousemove --absolute -x X -y Y（0..65535）
mouse rel DX DY                  # ydotool mousemove -- DX DY
mouse down | mouse up            # ydotool click 0x40 / 0x80
touch tap X Y                    # → scripts/device-ctl tap（逻辑坐标）
touch swipe X1 Y1 X2 Y2 [ms]     # → scripts/device-ctl swipe（ms→steps=ms/20，默认 240）
```

三个坐标口径（写进 `--help`，也写进每份 `SUMMARY.md`）：

- **逻辑坐标**（`touch`）：本机 Transform 270 / Scale 3 ⇒ 1013×635。换算**唯一实现 = device-ctl**
  （`scripts/device-ctl:387-402` 的 `touch_native()`，PITFALLS #849）；本工具**不复制**这段数学，
  只拼命令行（`action_cmd()`，`scripts/ux-capture.sh:357-378`）⇒ 口径将来修好，这里自动跟着好。
- **ydotool 口径**（`mouse abs`）：0..65535。⚠ 本机实测等价**相对**移动（§8.1）。
- **帧 PNG 像素**（`diff` 的 bbox）：grim 原样落盘，本机 **3040×1902 RGBA**。
  与逻辑坐标的关系实测 = ×3（3040/1013.3、1902/634.0），见 §8.3。

## 3. 产物与判据

```
out/ux-capture-<tag>-<ts>/
├── 0001-baseline.png            帧（序号 + 动作名；序号 4 位补零）
├── 0002-action.png
├── 0003-settled.png
├── MANIFEST.tsv                 11 列：idx name phase action at_utc elapsed_ms sha256 bytes width height png
├── SUMMARY.md                   人读：帧表（含逐帧 vs 前一帧的 ratio@bbox）+ 判定 + 重跑命令
├── scene.txt                    场景原文（sha256 记进 SUMMARY；重跑用这份）
└── cmd.log                      实际下发的每条 ssh / grim / ydotool / device-ctl 命令
```

`phase` 三态（`do_frame()`，`scripts/ux-capture.sh:421-443`）就是「动作帧 vs 截图帧」的机器口径：

- `baseline`：还没执行过任何动作时的帧（对照基准）；
- `action`：**紧跟动作之后、中间没有 sleep** 的帧 =「动作帧」（t+0 的即时态）；
- `settled`：中间有 `sleep` 隔开的帧 =「截图帧」（稳定态）。

判据（三档，抄 inventory §3.2）：

1. **语义**：`device-ctl windows` / `a11y-dump`（本工具不重复做）；
2. **区域像素**：`diff` 的 `bbox=x0,y0,x1,y1`（含端点）+ `bbox_w/h`；
3. **整屏差**：`ratio = changed_px/total_px`；给 `--threshold R` 时 `ratio > R` → **rc=5 判红**。

另有两条硬纪律落进代码：

- **全程静止告警**：所有帧 sha 相同时，`SUMMARY.md` 与 stdout 都打「别把它当『没复现』」（PITFALLS #893 的预防条）。
  自证里有一条专门断言这个告警会响。
- **注入间隔**：两次注入动作之间 ≥ `--min-gap`（默认 1.0 s，`gap_wait()`，`scripts/ux-capture.sh:381-388`），
  依据 = `tools/uinput-touch.c:66`（`UI_DEV_CREATE` 后 `usleep(400000)`）+ `:148-149`（`usleep(120000)` 再 `UI_DEV_DESTROY`）
  + inventory §3.2「连拍间隔别小于 1 s」。截帧不受此限（grim 不碰输入设备）。

退出码：`0` 成功 / `1` 设备或执行失败 / `2` 用法或 DSL 错（含场景 0 帧）/ `3` 需 `--allow-input` /
`4` 坏 PNG、尺寸不一致、空集 / `5` 阈值判红。

---

## 4. 自证与真机实跑（命令 + 读数）

### 4.1 `--selftest`（纯本地夹具，rc=0）

```console
$ scripts/ux-capture.sh --selftest ; echo "RC=$?"
== ux-capture --selftest（纯本地夹具，不碰设备）==

-- 坏夹具 1/3：坏 PNG（64 字节随机数，扩展名 .png）
      mode=file ERROR	bad_png	/tmp/uxcap-selftest.5ckdNp/bad.png (cannot identify image file ...)
PASS  bad_png                            rc=4 rc 必须 4（不许当 0 差异）
-- 坏夹具 2/3：尺寸不一致（10x10 vs 16x16）
      mode=file ERROR	size_mismatch	.../a.png=10x10 .../big.png=16x16
PASS  size_mismatch                      rc=4
-- 坏夹具 3/3：空集（两个目录，各 0/2 帧）
      ERROR	empty_set	A=.../empty 帧 0 / B=.../setA 帧 2
PASS  empty_set                          rc=4
PASS  empty_set(两侧皆空)                rc=4
PASS  set_count_mismatch                 rc=4  2 帧 vs 1 帧
...
PASS  good_pair(1 像素差)                rc=0
      mode=file changed_px=1 total_px=100 ratio=0.010000 bbox=2,3,2,3 bbox_w=1 bbox_h=1 max_delta=235
PASS  ratio 数值可核 (0.010000)
PASS  bbox 定位可核 (2,3,2,3)
PASS  threshold 0.005 vs ratio 0.01      rc=5 过阈必须 5
PASS  无 --allow-input（闸）              rc=3
PASS  注入闸之前未建产物目录
PASS  dry-run 打印了将下发的 ydotool 行
PASS  dry-run 未落盘
PASS  全链路 run（取帧桩）                rc=0
PASS  MANIFEST 3 行 / 帧文件名 0001-pre.png / 首帧 phase=baseline / 第二帧 phase=settled / 列数 11
PASS  全同帧 ⇒ 打「全程静止」告警
self-test PASS
RC=0
```

（共 31 条 PASS、0 条 FAIL；`--selftest` 不碰设备：全部夹具在 `mktemp -d` 里造，取帧走桩
`UXCAP_GRAB_STUB`、几何走 `UXCAP_GEOM`，见 `scripts/ux-capture.sh:654-800`。）

**「坏输入必红」的三类**（完成判据点）：

| 夹具 | 造法 | 期望 | 实测 |
|---|---|---|---|
| 坏 PNG | `head -c 64 /dev/urandom > bad.png` | rc=4 + `bad_png` | ✅ rc=4，`ERROR bad_png … cannot identify image file` |
| 尺寸不一致 | 10×10 与 16×16 两张合法 PNG | rc=4 + `size_mismatch` | ✅ rc=4，打印两边尺寸 |
| 空集 | 两个目录其一 0 帧（另含两侧皆空、2 帧 vs 1 帧） | rc=4 + `empty_set` / `set_count_mismatch` | ✅ 三条全红 |

### 4.2 真机实跑 A：2 帧最小场景（指针动作帧 + 截图帧）

```console
$ cat /tmp/uxcap-ptr.scene
# r77 最小 2 帧（动作帧 + 截图帧）：只动指针，不改任何 UI 状态
frame before
mouse rel 240 240
frame after-action

$ LOCK_WAIT=240 scripts/ux-capture.sh run /tmp/uxcap-ptr.scene --tag r77-ptr --allow-input
  frame 0001 before        phase=baseline 3040x1902  445920B  -
  frame 0002 after-action  phase=action   3040x1902  445920B  mouse rel 240 240

== ux-capture r77-ptr ==
  目录   /home/xuqianhui/y700-elden/out/ux-capture-r77-ptr-20261211-153752
  帧数   2（不同 sha 的帧 1）
  几何   1904 3040 270 3.000000（mode mw mh / transform / scale）
  ⚠ 全程静止：所有帧 sha 相同 ⇒ 可能是注入空转（PITFALLS #893），别当「没复现」
RC=0
```

MANIFEST（`out/ux-capture-r77-ptr-20261211-153752/MANIFEST.tsv`）：

```
# idx	name	phase	action	at_utc	elapsed_ms	sha256	bytes	width	height	png
1	before	baseline	-	2026-12-11T07:37:53Z	943	6e27f1472c0adb58244ace6e87579778b37e2edca4308a798142602cbedfffec	445920	3040	1902	0001-before.png
2	after-action	action	mouse rel 240 240	2026-12-11T07:37:54Z	2052	6e27f147…（同一 sha）	445920	3040	1902	0002-after-action.png
```

`diff 0001-before.png 0002-after-action.png` → `changed_px=0 total_px=5782080 ratio=0.000000 bbox=none verdict=SAME`。

**这不是「输入没送到」**：同一台机器上 `libinput debug-events --device /dev/input/event7`（ydotoold 虚拟指针）
实测到 `POINTER_MOTION +20.00/0.00 (+20.00/+0.00)`（§8.1）；而 `grim` 与 `grim -c` 都**不含光标**（§8.2）。
⇒ 指针类场景在帧差上**天生不可观测**，要判指针必须用 hover 底色、`wlrctl`、或客户端协议日志。这条限制已写进
`SUMMARY.md` 的判定段与 §9。

### 4.3 真机实跑 B：3 帧（baseline / 动作帧 / 截图帧），一次触摸点击

```console
$ cat /tmp/uxcap-demo.scene
# r77 真机最小场景：基线帧 → 一次触摸点击（yelp 内「活动概览」按钮，逻辑 93,347）
frame baseline
touch tap 93 347
frame action
sleep 1.5
frame settled

$ LOCK_WAIT=240 scripts/ux-capture.sh run /tmp/uxcap-demo.scene --tag r77-demo --allow-input
  frame 0001 baseline  phase=baseline 3040x1902  446018B  -
  frame 0002 action    phase=action   3040x1902  446150B  touch tap 93 347
  frame 0003 settled   phase=settled  3040x1902  446171B  touch tap 93 347
RC=0        # 无「全程静止」告警（三帧 sha 不同）
```

MANIFEST（`out/ux-capture-r77-demo-20261211-153348/MANIFEST.tsv`，sha 全值）：

```
1	baseline	baseline	-	07:33:50Z	1034	bea08b008ed29bef18a2c17f712e5f4a61b8af78287d50e6722fc51ed040d893	446018
2	action	action	touch tap 93 347	07:33:52Z	2889	4aa419febbc9d16912d5fb1adc4246de852ba6ff369ec73768e9272d350d5602	446150
3	settled	settled	touch tap 93 347	07:33:54Z	5303	426bb2e58c2de42f654e58caf6134a1a433a60a949a498e56308b9e1e93b047a	446171
```

`diff` 三对读数：

| 对 | changed_px | ratio | bbox（含端点） | max_delta |
|---|---|---|---|---|
| 1→2（基线→动作帧） | 1718 | 0.000297 | `3016,251,3031,359`（16×109） | 28 |
| 1→3（基线→截图帧） | 1748 | 0.000302 | `60,147,3031,359` | 45 |
| 2→3（动作帧→截图帧） | — | 0.000282 | `60,147,3031,359` | — |

阈值判红示例（同一对）：

```console
$ scripts/ux-capture.sh diff $D/0001-baseline.png $D/0002-action.png --threshold 0.0001
...
ratio=0.000297
bbox=3016,251,3031,359
threshold=0.000100	verdict=OVER
RC=5
```

**但「有差异」不等于「点中了」**：把 1→3 的差图裁出来 ×8 放大 → 除**最右边缘一条竖线**（滚动条）外几乎全黑
（`/tmp/diffband8.png`，本轮临时件）。即：目标按钮没响应，页面没导航。原因见 §8.4。

---

## 5. 三个真实用法示例

### 例 1（完整场景脚本）：**一次鼠标拖拽手势**——概览页把卡片「拎起来再放下」

抓的正是用户保留的现场（`out/ux-capture-r77/scene-A-20261211/MANIFEST.tsv`：「概览页 foot 卡片被鼠标上滑后
缩成小缩略图卡在顶部中间（半成品态）」）。

```sh
cat > scenes/drag-overview.scene <<'EOF'
# 复现 Bug A：概览页上鼠标按住一张卡片往上拖 → 松手 → 看它是「缩成缩略图」还是「回到原处」
# 前置：脚本自己不做前置（开概览 = Super 键不在 DSL 里）；请人工先把界面停在概览页
frame before                 # 起点：卡片原样
mouse rel 300 900            # 先把指针挪到卡片附近（相对位移，见 §8.1 限制）
frame pointer-moved          # 指针是否落在卡片上：只能靠 hover 底色判，光标本身不进帧
mouse down                   # BTN_LEFT 按下（0x40）
sleep 0.2
mouse rel 0 -120             # 往上拖 120 px 原始位移（受 libinput 加速，实际更少）
frame drag-25                # 动作帧 1/4：拖动 25%
mouse rel 0 -120
frame drag-50
mouse rel 0 -120
frame drag-75
mouse rel 0 -120
frame drag-100               # 动作帧 4/4：拖到底、还没松手
mouse up                     # BTN_LEFT 抬起（0x80）
frame settled-1s             # 松手瞬间（≤0.5 s 后，grim 自身耗时 ~0.5 s）
sleep 2
frame settled-3s             # 稳定态：这里应看到「缩成缩略图卡在顶部中间」的半成品态
EOF

scripts/ux-capture.sh run scenes/drag-overview.scene --tag dragA --dry-run    # 先核命令行
scripts/ux-capture.sh run scenes/drag-overview.scene --tag dragA --allow-input
scripts/ux-capture.sh list out/ux-capture-dragA-<ts>                          # 帧表
scripts/ux-capture.sh diff out/ux-capture-dragA-<ts>/0001-before.png \
                         out/ux-capture-dragA-<ts>/0009-settled-3s.png --threshold 0.01
```

判红口径：`before → settled-3s` 的 `bbox` 必须落在卡片区域（`ratio` 是量级参考，位置才是判据）；
阴性对照 = 同一场景把 4 个 `mouse rel 0 -120` 全删掉（只按下+抬起），此时 `before → settled-3s` 的
`ratio` 应≈0 —— 否则说明「变化不是我这一拖造成的」。

> 本场景**未在本轮执行**（需要先把设备停在概览页，属人工前置；且 §8.1 的指针加速未标定）。本轮只做了
> §4.2/§4.3 两个最小场景，并按纪律标注。

### 例 2：触摸点击的修前/修后回归（本轮真跑的就是这一类）

```sh
# 修前
scripts/ux-capture.sh run scenes/tap-activity-overview.scene --tag tapA-before --allow-input
# 改代码/改配置后
scripts/ux-capture.sh run scenes/tap-activity-overview.scene --tag tapA-after  --allow-input
# 结论只看两集的对应帧差
scripts/ux-capture.sh diff out/ux-capture-tapA-before-<ts> out/ux-capture-tapA-after-<ts>
# → set_max_ratio=…  set_changed_frames=…（帧数不等会 rc=4：不许用不同长度的采样比）
```

判据：`set_changed_frames` 从 1 变 0（或反过来）+ 逐帧 `frame i` 行的 ratio/verdict；
**这一档最容易自证**，所以必须配阴性对照（例 3 的空白处点击）。

### 例 3：`GtkListBox` 行点不动（PITFALLS #799）的 A/B + 阴性对照

```sh
cat > scenes/row-activate.scene <<'EOF'
frame before
touch tap 120 300            # 侧栏某行（逻辑坐标；行是「大目标」，可盲打）
sleep 1
frame after-tap-row          # 命中 ⇒ 右侧内容页标题变；不命中 ⇒ 只闪一下高亮（帧差很小）
touch tap 900 620            # 阴性对照：点窗外空白处（应无变化）
sleep 1
frame control-blank
EOF
```

判据：`after-tap-row` vs `before` 的 `bbox` 若只覆盖侧栏一行（窄条）⇒ 只是高亮，没切页（= #799 复现）；
若覆盖右侧内容区 ⇒ 切页成功。`control-blank` vs `after-tap-row` 的 `ratio` 应≈0，
否则说明「画面自己在变」（时钟/滚动条/光标），该轮读数作废 —— 这就是 §3.2 说的阴性对照。

---

## 6. 怎么用它抓某个 bug 的动作序列（工作流）

1. **先把 bug 写成「动作序列」**，不是写成一句话。例：「概览页 → 按住卡片 → 上拖 3 段 → 松手 → 卡片缩成缩略图」。
   每个动作后面立刻一个 `frame`（得到动作帧），需要稳定态再 `sleep 1~2` + `frame`（截图帧）。
2. **`--dry-run` 核一遍命令行**（不碰设备、不建目录）。重点看三处：坐标口径对不对、是否有 `mouse abs`（本机等同相对）、
   `sleep` 是否够（`uinput` 建/毁 400+120 ms，注入间隔 ≥1 s 由 `--min-gap` 兜底）。
3. **真跑**（`--allow-input`），拿 `MANIFEST.tsv` 的 sha/key 读数与 `SUMMARY.md` 的逐帧 ratio@bbox。
4. **判读顺序**（别跳步）：
   - `list <dir>` 先看有没有 `STATIC(全同)`：全同 ⇒ 先怀疑注入空转（#893 三成因）而不是「产品没复现」；
   - `diff` 看 `bbox` **落在哪**（位置比 ratio 有信息量）；`bbox` 只覆盖窄条/边缘 ⇒ 可能只是滚动条或 hover；
   - 需要「它对不对」时切**语义判据**：`device-ctl windows`（窗口在不在）、`a11y-dump --grep`（节点在不在）。
5. **留档**：把 `run` 的 tag、`MANIFEST` 里相关帧的 `sha8`、`diff` 的 `ratio`/`bbox` 抄进台账行；
   **不要**写「看起来好了」。
6. **修完再跑同一份 `scene.txt`**（每次 run 都把场景原文存进产物目录，重跑命令也写在 `SUMMARY.md` 里），
   用 `diff DIR1 DIR2` 做回归。

---

## 7. 判据表（每个子命令的红/绿怎么算）

| 子命令 | 绿 | 红 |
|---|---|---|
| `run` | rc=0，帧数 = 场景 `frame` 数，MANIFEST 每行 sha 非空 | rc=3（缺 `--allow-input`）/ rc=1（grim 或 scp 或动作失败）/ rc=2（DSL 错或 0 帧） |
| `run` 的「全同帧」 | — | **不判红**，但 stdout + `SUMMARY.md` 打「全程静止」告警（#893） |
| `list` | rc=0，帧表与 MANIFEST 一致 | rc=2（目录不存在 / 无 MANIFEST） |
| `diff <两帧>` | rc=0，输出 `changed_px/total_px/ratio/bbox/max_delta/verdict` | rc=4（坏 PNG / 尺寸不一致）；rc=5（给了 `--threshold` 且 `ratio>` 它） |
| `diff <两集>` | rc=0，逐帧行 + `set_max_ratio` / `set_changed_frames` | rc=4（空集 / 帧数不等 / 坏 PNG）；rc=5（`set_max_ratio` 过阈） |
| `--selftest` | rc=0 | 任一条夹具判错（含「坏输入没红」「好样本被判红」） |

---

## 8. 本轮顺带测到的设备事实（都是新读数，含与既有文档的出入）

### 8.1 `ydotool click` 的位掩码语义：0x40 按下 / 0x80 抬起 / 0xC0 整击

```console
# 设备侧：libinput debug-events --device /dev/input/event7 旁听，同时注入
$ ydotool click 0x40 ; sleep 0.4 ; ydotool click 0x80 ; sleep 0.4 ; ydotool click 0xC0
 event7   POINTER_BUTTON  +0.000s  BTN_LEFT (272) pressed,  seat count: 1
 event7   POINTER_BUTTON  +0.428s  BTN_LEFT (272) released, seat count: 0
 event7   POINTER_BUTTON  +0.857s  BTN_LEFT (272) pressed,  seat count: 1
 event7   POINTER_BUTTON  +0.882s  BTN_LEFT (272) released, seat count: 0
```

→ 任务书给的「0xC0=左键单击、0x40=按下、0x80=松开」**实测成立**。同时这也是对
`scripts/gtk4-row-probe.sh:6`「`ydotool click 0x00` 不发任何按键事件」的**口径收窄**：不发事件的是
**掩码 0x00**（= 什么都不按），不是 `click` 本身。`mouse down/up` 因此可以放心实现。

### 8.2 指针动作在帧里不可见（`grim` 拿不到光标）

```console
# 设备侧，同一静止界面
grim /tmp/c-nocursor-1.png ; grim -c /tmp/c-cursor-1.png
ydotool mousemove -- 600 300 ; sleep 1
grim /tmp/c-nocursor-2.png ; grim -c /tmp/c-cursor-2.png
c-nocursor-1.png cbf461d9d171ac37  445996
c-nocursor-2.png e7d36f8b8d2be3cf  446016
c-cursor-1.png   b81484c061d2dfc6  446012
c-cursor-2.png   e7d36f8b8d2be3cf  446016   ← 与不带 -c 的那张**同 sha**
```

→ `grim -c`（`--cursor`）在本机**不产生光标像素**；指针移动后的两帧差异只有 4~7 px、落在 **y=1900-1901**
（画面最底 2 行边缘），`max_delta=105`。合理解释：光标走 DRM cursor plane，不进 screencopy 的合成面
（本轮**未取证** plane 配置，这条按【推断】看）。可直接用的结论：**腰斩「用帧差验指针」这条路**，
指针类判据只能靠 hover 底色（T76 的 `(61,61,64)` 手法）或客户端协议日志。

### 8.3 帧 PNG 尺寸 3040×1902 与三个坐标空间的换算

- 面板模式 = `1904x3040`（`wlr-randr` 现查，`Transform: 270`、`Scale: 3.000000`）；
- 逻辑 = 1013×635（`mh/s × mw/s`，与 `scripts/device-ctl:132` 的 usage 一致）；
- 帧 PNG = **3040×1902 RGBA**（`file` 读数）。3040/3=1013.3、1902/3=634.0 ⇒ **PNG = 逻辑 × 3**（近似，
  高度按逻辑整数截断）。
⇒ 从帧 bbox 反推逻辑坐标：`lx ≈ x/3`、`ly ≈ y/3`（**横向**，因为 PNG 已经是旋转后的画面）。
这条换算**只**用于人读时对照，`touch` 的坐标仍一律走 device-ctl（不复制数学）。

### 8.4 ⚠ `device-ctl` 的 `t==270` 分支与 PITFALLS #849/#895 的实测公式**互斥**（本工具落点未证实的原因）

本轮那次点击的下发命令（读自 device-ctl 自己的日志 `out/device-ctl/20261211-153350/cmd.log`）：

```
if command -v uinput-touch … ; then VS_W=1904 VS_H=3040 uinput-touch tap 1041 2761 ; fi
```

- device-ctl 的内部假设（`scripts/device-ctl:397` 的 `t == 270` 支：`px = ly·s`、`py = mh − lx·s`）
  反解回逻辑 = **(93, 347)** —— 正是我要点的位置（说明它「自认为」落点正确）。
- 按 `PITFALLS #895` 的实测公式（`nat_x = NAT_W − ly·s`、`nat_y = lx·s`，即 `scripts/device-ctl:396` 的
  **`t == 90`** 支）反解，(1041,2761) 对应逻辑 **(920, 288)**（屏幕右侧中部）。
- 实跑结果：页面**没有**导航，变化只有右边缘滚动条像素（§4.3）。**倾向于**后者才对。

结论与边界：
1. 本轮**不改 device-ctl**（不在写权范围内），只记录；
2. 严格说这是「未证实」而非「已证伪」——把点击落点钉死需要一次落点标定（PITFALLS #895 预防条
   「先标定再跑场景」，工具 = `scripts/touch-probe.html`）；本轮**不做**（要在设备上起 GUI 客户端，超出
   「只读设备」范围）；
3. **另一条同样成立的解释**（不能排除）：这次触摸可能**根本没到 phoc**（#893 第二成因的变体：新建设备的
   inode 没被 libinput 打开成功）。本轮只否掉了它的两个旁证（journal 无 `Failed to open device`、phoc 的 fd 集
   正常，§8.5），**没有**做「同一虚拟触屏设备上 `libinput debug-events` 旁听一次 tap」这条决定性判据
   （那要再注入一次，且仍只证明「到了内核」不证明「到了合成器」）⇒ **SKIP**，列为下一步；
4. 对我这个采样工具的直接影响：**`touch` 动词的落点在本机当前状态下不可信**；`run` 的 `--dry-run` 会把
   `device-ctl --dry-run tap …` 原样打出来，便于人先核。报告与 `SUMMARY.md` 里都写明这条。

### 8.5 `#893` 的两个「静默空转」成因本轮都不成立

```console
$ journalctl -b -o cat | grep -i 'Failed to open device' | tail -5      # 空（本 boot 无该条）
$ for fd in /proc/$(pgrep -x phoc|head -1)/fd/*; do readlink $fd; done | grep -o 'event[0-9]*' | sort | uniq -c
      9 event
      1 event0 / event1 / event4 / event5 / event6 / event7 / event8
```

→ phoc 持有 `event7`（ydotoold 虚拟指针，§8.1 的旁听设备）且 journal 无「打不开设备」⇒ 指针链路通、
热插拔正常。也就说明 §4.2 的零帧差**不是**空转，而是「光标不进帧」（§8.2）。

---

## 9. 已知限制（用之前必须知道）

1. **光标不可见**（§8.2）：指针类动作在帧差里恒为 0。想验指针 → 用 hover 底色/`wlrctl`/`WAYLAND_DEBUG`，
   别用 `ratio=0` 当结论。
2. **帧的时间分辨力 ≈ grim 一次取帧的耗时（本机 ~0.5 s）**：抓不到按键高亮、涟漪、动画关键帧这类
   <0.5 s 的瞬态。本工具是「关键帧采样」而不是录屏；要真时间序得上录屏（`wf-recorder` 本机**未装**，
   inventory §0.2 实测缺）。
3. **`touch` 落点当前不可信**（§8.4）：device-ctl 的 transform 分支与 #849/#895 实测公式互斥，本轮不做标定。
   `touch` 动词在有标定结论前只适合「大目标 + 事后用帧差反证落点」的用法。
4. **`mouse abs` 名不副实**（§8.1、inventory 6b）：
   `mousemove --absolute` 在本机走 REL（设备 `B: ABS=` 为空），实测两次同样参数都是 `+32767/+32767`
   ⇒ 绝对定位不存在，`--help` 与 `SUMMARY` 都写明「等价相对移动」。
5. **相对位移受 libinput 加速**：`mousemove -- 20 0` 的 `POINTER_MOTION` 读数是 `8.00/0.00 (+20.00/+0.00)`
   ⇒ 想「挪 120 px」拿不到 120 px。要精确指针位置只能自建 uinput ABS 指针
   （`scripts/gtk4-row-tap-interval.sh:114-196` 的内嵌 `ptr.c`，本轮未复用）。
6. **单会话单屏**：注入会与真人抢焦点、会改 OSK 状态（inventory §3.3）。本工具不提供承载隔离；
   要隔离得用虚拟显示器（Xvfb / sway headless），那条路**判不了**真机 OSK/触屏。
7. **无语义断言**：`diff` 只会算像素。判「对不对」必须配 `device-ctl windows` / `a11y-dump`（#799 的
   GTK4 行无 a11y 动作，光靠 a11y 也不够）。
8. **没有音频/触觉/相机通道**：`arecord` RMS、`ffrumble`、`v4l2-ctl` 都能做客观判据（inventory §1 #16/#17），
   但不在本工具范围。
9. **`list` 不认容器目录**：`out/ux-capture-r77/`（人工留的 Bug A 现场，MANIFEST 在下一层）在 `list`
   里显示 `frames=? NO-MANIFEST(非本工具采样)`——是**故意**的，不冒充「空采样」。

---

## 10. 验证清单（本轮跑过的命令与 rc）

| # | 命令 | rc | 读数 |
|---|---|---|---|
| 1 | `bash -n scripts/ux-capture.sh` | 0 | 语法 OK |
| 2 | `shellcheck -S warning scripts/ux-capture.sh` | 0 | 无告警（SC2010/SC2034 三条已改掉） |
| 3 | `scripts/ux-capture.sh --selftest` | **0** | 31 PASS / 0 FAIL（§4.1） |
| 4 | `scripts/ux-capture.sh`（无子命令） | 2 | usage 到 stderr |
| 5 | `scripts/ux-capture.sh diff x.png`（少参数） | 2 | usage |
| 6 | `scripts/ux-capture.sh run /nope.scene` | 2 | 「场景文件不存在」 |
| 7 | `printf … \| scripts/ux-capture.sh run - --dry-run` | 0 | stdin 场景可用 |
| 8 | `scripts/ux-capture.sh run /tmp/uxcap-ptr.scene --tag r77-ptr --allow-input` | 0 | 2 帧，sha 全同（§4.2） |
| 9 | `scripts/ux-capture.sh run /tmp/uxcap-demo.scene --tag r77-demo --allow-input` | 0 | 3 帧，3 个 sha（§4.3） |
| 10 | `… diff …/0001-baseline.png …/0002-action.png --threshold 0.0001` | **5** | `ratio=0.000297 VERDICT=OVER` |
| 11 | `… diff <demo-dir> <demo-dir>`（自比） | 0 | `set_max_ratio=0.000000 set_changed_frames=0` |
| 12 | `… list` / `… list <dir>` | 0 | 概览 3 行（含 `STATIC(全同)` 与 `NO-MANIFEST`）/ 帧表 3 行 + `frames=3` |
| 13 | 设备侧 `libinput debug-events --device /dev/input/event7`（只读旁听） | 0 | `POINTER_BUTTON` 三态 + `POINTER_MOTION +20.00`（§8.1） |
| 14 | 设备侧 `journalctl -b -o cat \| grep -i 'Failed to open device'` | 1（grep 无命中） | 空 ⇒ #893 成因不成立（§8.5） |

设备现态：`uname -r` = `7.4.0-rc6-debug-vk189-suspend-g06781135fc2d`；`DSI-1 1904x3040 Transform 270 Scale 3`；
`/usr/bin/grim`、`/usr/bin/ydotool`、`/usr/local/bin/uinput-touch` 均在位；`ydotoold` socket =
`/run/user/1001/.ydotool_socket`（`srw------- xuqianhui1001`）。

---

## 11. 交付物与下一步

- 新增：`scripts/ux-capture.sh`（唯一新代码，833 行；未 git commit，工作区里是 `?? scripts/ux-capture.sh`）。
- 产物：`out/ux-capture-r77-ptr-20261211-153752/`、`out/ux-capture-r77-demo-20261211-153348/`。
- 未做（按纪律）：
  - **SKIP** 触摸落点标定（需在设备上起 GUI 客户端跑 `scripts/touch-probe.html`）——§8.4；
  - **SKIP** 鼠标拖拽手势场景的真机执行（需人工把界面停在概览页，且指针加速未标定）——例 1；
  - **SKIP** 录音频/触觉/相机通道（不在本工具范围）。
- 建议下一步（给接手的人）：
  1. 用 `scripts/touch-probe.html` 把 Transform 270 的落点标定一次，得到「逻辑→原生」唯一裁定；
     若证明 `device-ctl` 的 `t==270` 支是错的，那是 device-ctl 的一个真 bug（改它的写权不在本轮）。
  2. 给本工具补一个 `touch long-press`（压住 4 s 抓 mid-press 帧）= 「注入落点」的零外部依赖标定法
     ——需要 uinput-touch 的坐标换算，最好先按第 1 条统一口径再上。
  3. 若需要时间序（动画/瞬态），另立录屏通道（`wf-recorder` 需先装 = 写设备，留给人）。
