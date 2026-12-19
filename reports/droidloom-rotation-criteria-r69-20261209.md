# droidloom 旋转判据脚本化（T73）· 第六十九轮（2026-12-09）

> lane c。产物 = **`scripts/droidloom-rotation-check.sh`**（新文件，16→19 个键的读数契约、5 条判据、三态退出码、`--selftest` 造红造绿、`--template` 骨架）。
> 判据**不新造语义**：全部从两份既有报告抄下来再写成可执行形式 ——
> `archive/20261219-reports-old/droidloom-rotation-20261130.md`（合成空间被首帧 configure 钉死 + 已开窗口不重配）、
> `archive/20261219-reports-old/droidloom-7479-device-20261204.md`（旋转后 `xdg_toplevel.configure` 计数 = 0）。
> 分级：[实测] = 本机命令输出；[静态] = 报告/脚本事实；[未取证] = 本轮没有的数（写明缺什么）。

## 0. 一句话结论

**「旋转后是否非等比拉伸 / 是否留旧方向窗口」现在是可复跑的二值判断**：`--check <读数目录>` 三态退出（**0 绿 / 1 红 / 2 用法错或数据不足 = SKIP**），`--selftest` **PASS=12 FAIL=0**（含 **3 例造坏**、**1 例真读数必须判红**、**1 例缺数据必须 rc=2**、**1 例容差内必须转绿**，故不恒绿也不恒红）。
拿 2026-12-04 的真读数跑 = **RED（C2 旧方向窗口 + C4 非等比合成除数）**，与报告的人工结论一致。

## 1. 判据从哪来（逐条可回溯）

| 判据 | 出处（报告 · 段） | 原话要点 |
|---|---|---|
| **C1** 显示区跟随旋转 | `droidloom-rotation-20261130.md` §4.1 **J1** | 「`dumpsys window displays` 第 3 行在旋转后是否翻转 … 翻转（已验证会翻）」 |
| **C2** 已开窗口被重配 | 同上 §4.1 **J3** + `droidloom-7479-device-20261204.md` §3.2/§0 表 `#79` | 「旋转后是否出现新的 configure 行 … **不出现 ⇒ R2**」；7479：「`grep -c xdg_toplevel` 同一份日志 = **0**」 |
| **C3** 窗口↔画布比例 | 同上 §4.1 **J4**（+ §1.4 R3 的「方块」形态） | 「`mBounds` 宽高比 vs 当前 `wlr-randr` 画布宽高比，应一致；横屏下 `1902x1902` = 方块」 |
| **C4** 合成除数等比（非等比拉伸的本体） | 同上 §1.1、§1.3、§4.1 **J2** | 「`layer.display_frame` 除以 extent 得 clip space … **extent 偏小 ⇒ 放大并裁到左上角；extent 宽高比与 SF 不同 ⇒ 被拉伸**」；「`634x634` vs `1902x1902` ⇒ 不符」 |
| **C5** viewport 目的尺寸等比 | `droidloom-7479-device-20261204.md` §3.3 | 「`create(3039, 1902)` + `set_destination(1013, 634)`」⇒ 两轴比例须相等（该例 3.000× = 等比，故 7479 的问题是**空间错**不是拉伸） |

**关键区分（写进脚本注释，避免误判）**：等比但空间错 ⇒ 放大/裁切（C4 只给 INFO）；**宽高比不同 ⇒ 非等比拉伸**（C4 判红）。这条区分直接来自 20261130 §1.1，不是本脚本的发明。

## 2. 输入契约：一个 `expr.env`（全部只读采集，脚本本身不上机）

`--template <目录>` 生成骨架（每行带取值命令）。键 → 命令 → 归属判据：

| 键 | 设备侧取值命令 | 用于 |
|---|---|---|
| `RELEASE` | `grep -o '"release": [0-9]*' /usr/share/droidloom/package.json` | 台账（判据不看） |
| `MODE_W` `MODE_H` `SCALE` | `wlr-randr --json`（mode 的 `width/height`、`scale`） | 画布推算 |
| `TRANSFORM_BEFORE` `TRANSFORM_AFTER` | `wlr-randr --json` → `.transform`（旋转前/后各一次） | C0 画布 |
| `ANDROID_DISPLAY_BEFORE` `_AFTER` | `adb shell 'dumpsys window displays \| sed -n 3p'`（`cur=WxH`） | C1 |
| `CONFIGURE_COUNT_BEFORE` `_AFTER` | `journalctl --user -b \| grep -c xdg_toplevel`（旋转前基线 / 旋转后） | C2 |
| `WINDOW_BOUNDS_BEFORE` `_AFTER` | `adb shell 'dumpsys window windows \| grep -o "mBounds=Rect([^)]*)"'`（**同一 App**） | C2 旁证、C3 |
| `COMPOSITION_CONFIGURE_1` `_2` | `journalctl --user -b \| grep "composition targets"`（同一 task 前两条） | C4 |
| `POLICY` | `~xuqianhui1001/.config/droidloom/window-policy-v1.json` 的 `default`（`fit_output`/`windowed`） | C3 是否适用 |
| `BUFFER_SIZE_AFTER`（可选） | `WAYLAND_DEBUG=1` 里 `zwp_linux_buffer_params_v1.create(W,H,…)` | C5 |
| `VIEWPORT_DESTINATION_AFTER`（可选） | 同上 `wp_viewport.set_destination(W,H)` | C5 |

**格式宽容度（[实测]）**：宽高接受 `1904x3040` / `0,0-1902,1902` / `Rect(0,0-1902,1902)`；`transform` 接受 `normal|0|90|180|270|flipped|90 flipped|270 flipped`；行尾 `# 注释` 会被剥掉（不认识的 transform ⇒ SKIP，不猜）。容差 `DRLC_TOL` 默认 **0.02**（2%）：定 2% 的理由 = 本机实测偏差要么是 **0.7%** 内（缩放取整），要么是 **37% / 60.8%**（方向错），两者之间没有中间态（[实测] 见 §5 的「容差内样本」与「red-stale-window」）。

## 3. 五条判据 · 绿/红/否证条件

| 判据 | 绿（PASS） | 红（RED） | 否证条件（什么时候本判据不该红） |
|---|---|---|---|
| **C1** 显示区跟随旋转 | `oriented(MODE, TRANSFORM_*)` 逐像素 = `ANDROID_DISPLAY_*`（before 与 after 都要） | 任一不等 ⇒ 「旋转没传到 Android」（J1 否证） | 若 `dumpsys` 读的不是 `cur=` 而是 `init=`（旧行号）⇒ 读数无效；脚本读到不可解析即 SKIP |
| **C2** 已开窗口被重配 | `CONFIGURE_COUNT_AFTER > BEFORE`（旋转后至少 1 条新 configure） | 未增 ⇒ 「旧方向窗口残留（R2 / J3 否证）」，`mBounds` 有则一并打印 | 若计数取自**全局** `journalctl` 而基线取自**窗口**日志 ⇒ 口径不一致，须重取（脚本只能比数字，口径由采集者保证） |
| **C3** 窗口↔画布比例 | `POLICY=fit_output` 且 `aspect(bounds_after)` ≈ `aspect(canvas_after)`（±2%） | 不同 ⇒ 「非等比（旧方向/方块）」，附相对差 % | **`POLICY=windowed` ⇒ N/A**（R3 判据只在 `fit_output` 下成立，7479 §2 已踩过：windowed `1904x3040` 在横屏被钳成方块，现象被掩盖） |
| **C4** 合成除数等比 | `aspect(COMPOSITION_CONFIGURE_1)` ≈ `aspect(ANDROID_DISPLAY_AFTER)` | 不同 ⇒ 「非等比拉伸（R1/首帧钉死）」，附相对差 % | 若 divisor 与显示空间**等比但不等值**（如 3.000×）⇒ 只给 **INFO**（放大/裁切，不是拉伸，见 20261130 §1.1） |
| **C5** viewport 等比 | `bufW/destW` ≈ `bufH/destH`（±2%） | 两轴比例不同 ⇒ 直接拉伸 | 未提供 buffer/viewport ⇒ **N/A**（可选判据，不影响结论） |

**三态退出码（硬口径）**

| rc | 含义 | 触发 |
|---|---|---|
| 0 | **绿** | 无 RED 且无「数据不足」SKIP（允许 N/A） |
| 1 | **红** | ≥1 条 RED |
| 2 | **用法错 或 数据不足** | 缺 `expr.env` / 缺必需键 / 值不可解析 / 参数错 —— **数据不足绝不当 PASS** |

## 4. `--selftest` 读数（[实测]，`out/droidloom-r69/selftest.log`）

```
$ timeout -k 5 120 bash scripts/droidloom-rotation-check.sh --selftest ; echo RC=$?
  PASS  样本 green（造绿）rc=0 期望 0；RESULT: GREEN
  PASS  样本 red-stale-window（用 archive/20261219-reports-old/droidloom-7479-device-20261204.md §3 真读数造坏 = 阴性控制）rc=1 期望 1；命中 C2/C3/C4
  PASS  样本 red-stale-window 的 C5 判绿（buffer 3039x1902 → dest 1013x634 两轴都是 3.000×）⇒ 该样本证的是「空间错」不是「拉伸」
  PASS  样本 red-divisor（只注入 C4 坏值）rc=1 期望 1；只 C4 红（单判据隔离）
  PASS  样本 red-display（只注入 C1 坏值）rc=1 期望 1；只 C1 红
  PASS  样本 skip-missing（缺键造 SKIP = 阴性控制）rc=2 期望 2；未把数据不足当 PASS
  PASS  空目录 rc=2 期望 2（无 expr.env ⇒ SKIP）
  PASS  缺参数 rc=2 期望 2（用法错）
  PASS  未知参数 rc=2 期望 2
  PASS  --help rc=0 期望 0 且含判据表
  PASS  --template 造骨架 rc=0；空骨架被 --check 判 SKIP（rc=2），不当 PASS
  PASS  容差内样本（bounds 1890x3040 对 canvas 1904x3040，偏差 0.7% < TOL 2%）rc=0 ⇒ 不是恒红
[selftest] PASS=12 FAIL=0（造绿 1 + 造坏 3 + SKIP/用法/模板/容差 6；阴性控制 = 真读数样本必须判红）
[selftest] RESULT: 全绿（FAIL=0）
RC=0
```

**为什么这组自测能证明判据活着**（三条反自欺）：①「造绿」证明存在可通过的输入形态；②「造坏 3 例 + 单判据隔离」证明每条判据都能被独立触发（不是只有一个总开关）；③「真读数样本 → 红」是**阴性控制**：2026-12-04 的人工结论就是「有 bug」，脚本必须复现同一结论；④「容差内 → 绿」证明没有把阈值定成恒红；⑤「缺数据 → rc=2」证明数据不足不会冒充 PASS。

## 5. 拿仓内真读数复跑（样本目录随报告入库）

`out/droidloom-r69/sample-7479-20261204/expr.env` 逐项标了来源（`archive/20261219-reports-old/droidloom-7479-device-20261204.md` §1/§3.1/§3.2/§3.3）；**报告里没取到的一律留空**（`WINDOW_BOUNDS_BEFORE/AFTER` → SKIP，不借 54 期的数）。

```
$ timeout -k 5 60 bash scripts/droidloom-rotation-check.sh --check out/droidloom-r69/sample-7479-20261204 ; echo RC=$?
== droidloom 旋转判据 · 读数目录：out/droidloom-r69/sample-7479-20261204（TOL=0.02）==
  INFO  release=55  policy=fit_output
  INFO  C0 画布(after)=1904x3040（MODE=1904x3040 × transform=normal × scale=3.0）
  INFO  C0 画布(before)=3040x1904（transform=90）
  PASS  C1 显示区跟随旋转：before=3040x1904=画布before；after=1904x3040=画布after
  RED   C2 旧方向窗口残留：旋转后 configure 计数 0 → 0（未增，J3 否证）；mBounds 未取证，只凭计数判（R2）
  SKIP  C3 缺键 WINDOW_BOUNDS_AFTER（数据不足 ⇒ 不当 PASS）
  RED   C4 非等比拉伸：合成除数 configure#1=634x634 aspect=1.0000 ≠ Android 显示空间=1904x3040 aspect=0.6263（相对差 37.4%；R1/首帧钉死）
  INFO  C4 注：configure#1→#2 = 634x634 → 1902x1902（宽高比同，仅线性 3.000 倍）
  PASS  C5 viewport 等比：buffer=3039x1902 → dest=1013x634，sx=3.0000 sy=3.0000
== 汇总：PASS=2 RED=2 SKIP=1 N/A=0 ==
RESULT: RED（2 条判据命中）
RC=1
```

读数两点价值：① C1 绿 + C2 红 同时出现，**正是 20261130 §0「SF 侧翻了、合成器没翻」的机读形态**；② C5 绿说明 7479 的 `3039x1902 → 1013x634` 是**等比 3.000×** ⇒ 该病是「按旧空间合成 ⇒ 裁切」，把它喊成「拉伸」是错的（脚本把两者分开）。

## 6. 设备 lane（e）怎么用（逐条命令，零写盘）

```sh
# 0) 备好目录（只在本机写，不动设备）
mkdir -p out/dl-rot-r69/run-$(date -u +%Y%m%dT%H%M)
bash scripts/droidloom-rotation-check.sh --template out/dl-rot-r69/run-XXXX

# 1) 旋转前基线（全部只读）
$U WAYLAND_DISPLAY=wayland-0 wlr-randr --json > rot-before.json
adb -s 10.177.0.2:5555 shell 'dumpsys window displays | sed -n 3p'
adb -s 10.177.0.2:5555 shell 'dumpsys window windows | grep -o "mBounds=Rect([^)]*)"'
journalctl --user -b -o cat | grep -c xdg_toplevel        # CONFIGURE_COUNT_BEFORE
journalctl --user -b -o cat | grep "composition targets" | tail -4
$U WAYLAND_DISPLAY=wayland-0 grim /tmp/rot-before.png

# 2) 旋转（唯一一次写动作；属设备 lane 职责，lane c 本轮零执行）
$U WAYLAND_DISPLAY=wayland-0 wlr-randr --output DSI-1 --transform normal   # 或 90
sleep 2

# 3) 旋转后同一组读数（同上四条）+ 再 grim
# 4) 填 expr.env → 判：rc=0 绿 / 1 红 / 2 SKIP（缺项就补采，别硬凑）
bash scripts/droidloom-rotation-check.sh --check out/dl-rot-r69/run-XXXX
```

**阴性对照（必须做）**：`wlr-randr --transform` 改回原值后再判一次 —— 若「改回后现象复原、判据回到绿」，才排除了「本来就坏」；脚本不替你做这一步，但 `--check` 可以在两段读数上各跑一次（`before/after` 只写在 `expr.env` 里，不依赖设备状态）。
**设备侧坑（沿用 7479 §2）**：`droidloomctl window-mode` 必须 `HOME=/home/xuqianhui1001` 且收尾 `chown 1001:1001`；`POLICY` 不是 `fit_output` 时 C3 会 N/A —— 别把 N/A 当成绿。

## 7. 本脚本**不**判什么（避免越权结论）

1. **不判根因分层**：R1（首帧钉死）/R2（不重配）/R3（窗口策略）谁主谁次，脚本只报「哪条判据红」；分层结论仍回 20261130 §3。
2. **不判像素后果的幅度**：`grim` 图不参与；「裁掉右侧约 1/3」这类结论要人看截图（7479 §3.3）。
3. **不替设备 lane 下「上游已修」判断**：C1~C5 全绿只说明**这一组读数自洽**；是否上游修了要 `release`/`tag` 现查（见 `droidloom-upstream-follow-r69-20261209.md` §1：本轮上游仍止于 `v0.1.0-63`，`origin/main` = `708779d`）。
4. **C3 的适用范围**：只在 `fit_output` 下成立；`windowed` 一律 N/A（原因 = R3 会把现象掩盖成方块）。
5. **口径依赖**：`CONFIGURE_COUNT_*` 必须同口径（窗口日志 vs 全局日志不可混）；`COMPOSITION_CONFIGURE_1/2` 必须是**同一 task** 的前两条。脚本无法自证采集口径，只能自证「数字之间是否自洽」。

## 8. 构建 / Soong 判词（本轮零编译）

- 本脚本**纯 bash**：无编译、无 Soong、无 AOSP 依赖；判据全部在读数上算（`git grep`/`awk` 级别）。
- 若要把 C4 下沉成上游回归单测（`cargo test -p droidloom-composer-aidl`，见 20261130 §6.1 判据①）⇒ **需 droidloom 源码树 + Rust 工具链**，本 lane 未做、也**未假装编过**（本轮 `cargo` 零次调用）。
- 若要改 Android 侧（`surfaceflinger` 补丁 / `denial` 协议字段）⇒ 判词「**需 AOSP 树**」，不在本 lane。
- 设备写：**零**（本 lane 未 ssh、未 adb、未碰 `droidloomctl`）。

## 9. 指针

- 脚本：`scripts/droidloom-rotation-check.sh`（`--help` 自带判据表与采集命令）
- 自测与样本：`out/droidloom-r69/selftest.log`、`out/droidloom-r69/sample-7479-20261204/{expr.env,check.log}`
- 上游态（含 T110 七条 keep 复核、`#106` 零回复、`#79` 已 closed）：`reports/droidloom-upstream-follow-r69-20261209.md`
- 事实源：`archive/20261219-reports-old/droidloom-rotation-20261130.md`（§1.1/§1.3/§4.1）、`archive/20261219-reports-old/droidloom-7479-device-20261204.md`（§2/§3）、`TASKS/next/T73.md`、`TASKS/next/T110.md`
