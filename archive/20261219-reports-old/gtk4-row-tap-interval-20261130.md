# 连点间隔实测：真指针 60/100/250/500 ms 共 25 次，第二下点击**一次没丢**；>8 px 拖动才丢

- 日期：2026-11-30 18:19–18:41（设备窗）
- 工单：**Q**（设备实测 + 新脚本；只写 `scripts/gtk4-row-tap-interval.sh`、本报告，并在
  `archive/20261219-reports-old/gtk4-row-activation-automation-20261130.md` 末尾追加一节；不 commit、不装包、不改 gsettings）
- 对象：`TASKS/next/T76.md` ③「点太快只高亮、界面不切换」；关联 `PITFALLS #799`（触摸注入激活不了 GTK4 行）
- 设备：TB322FC / elden，Debian 13，`gnome-control-center 1:48.4`，GTK 4.18，phosh 0.59，
  输出 `DSI-1` 1904x3040 Transform 90 / Scale 3（grim 帧 = 3040x1902，logical 1013x634）
- **结论一句话**：用**真指针**（自建 uinput 绝对指针的 `BTN_LEFT`）在 cc 侧栏上按
  60 / 100 / 250 / 500 ms 连点「显示器 → 声音」各 5 次，**25/25 都切到了 B**（`page=ok_b`，
  与"单独点 B"的参照帧 MAE `0.00000`）；同一脚本的**阳性对照**（第二下改成「按下 → 移动 >8 px → 抬起」）
  稳定给出 `page=ok_a`（MAE `0.00000`）。⇒ **"连点太快丢点击"在真指针上不成立**，它不是速率问题；
  能被复现的丢激活条件是**按下期间指针移动超过 GTK 拖动阈值 8 px**（= 触摸的手指 dwell/抖动那条链路）。

---

## 1. 方法与判据（先说判据）

### 1.1 三态判据（都要给，不取多数）

| page | 定义 | 实测标定 |
|---|---|---|
| `ok_b` | 后帧 == **单独点 B 一次**的后帧（`ref_b`） | MAE = **0.00000**（逐像素相同） |
| `ok_a` | 后帧 == **单独点 A 一次**的后帧（`ref_a`） | MAE = **0.00000**（阳性对照即此值） |
| `neither` | 两个参照帧都不匹配 | ⇒ 两下都丢 / 落点异常，本帧不可判别 |

MAE = 内容区 `CROP=1550,120,3000,1850`（grim px）归一化平均绝对差；阈值 `MAE_THRESHOLD=0.003`
（标定：同页 0.00000；不同页 0.016–0.113；本报告 A=显示器 / B=声音 两页之距 = **0.04812**）。

参照帧口径（关键，否则"停在 A"与"切到 B"会互相污染）：

- `ref_w` = 预热行 W（Wi-Fi，idx 0）的页；用来证明**每次试验的起始状态**确实是 W
  （实测 `t*_pre_mae_w = 0.00000`，5/5、25/25 全成立）。
- `ref_a` = 点 A **之后**把指针移到 B **但不点** ⇒ 这正是"第二下被丢弃"时应有的画面
  （A 选中 `(67,67,71)`、B hover `(61,61,64)`、页面 = 显示器）。
- `ref_b` = 再点 B（指针停在 B）⇒ B 选中+hover `(73,73,77)`、页面 = 声音。

逐次像素复核（`.../20261130-183306-i100/`，x=600 侧栏列）：

```
ref_w  y722=(46,46,50) y866=(46,46,50)   ← 无选中、无 hover
ref_a  y722=(67,67,71) y866=(61,61,64)   ← A 选中、B hover
ref_b  y722=(46,46,50) y866=(73,73,77)   ← B 选中+hover
t3-after y722=(46,46,50) y866=(73,73,77) ← 与 ref_b 同
t3-pre   y722=(46,46,50) y866=(46,46,50) ← 与 ref_w 同
```

### 1.2 注入手段：自建 uinput **绝对**指针（不是 ydotool，也不是 touch）

`archive/20261219-reports-old/gtk4-row-activation-automation-20261130.md` §3 已证：本机 `ydotool click 0x00`
**不发任何 `POINTER_BUTTON`**（静默空操作，rc 仍 0）、`ydotool mousemove --absolute` 实为**相对**移动
（虚拟设备 `EV=7`，无 `EV_ABS`），且相对位移的放大倍数在 0.49–0.64 之间漂移 ⇒ 落点不可复现、
两下点击的间隔做不准。本轮改用一个**仿 usb-tablet** 的自建 uinput 设备
（`EV_ABS ABS_X/ABS_Y` + `BTN_LEFT`，`ABS` 范围 0..32767）：

- **确定性落点**（实测）：同一 abs 值重复 → 同一行带；回去的 abs 值 → 同一行带
  （`abs_y=12000 → grim 654–790`，两次一致；`→20000` 再回 `12000` 仍 `654–790`）。
- abs→grim 映射**不是常数增益**（4000→251、12000→722、20000→1154、28000→1625），
  所以脚本**不做公式换算**：用"哪个 abs 值命中哪一行带"的实测成对表，定位时重放该 abs 值，
  再不匹配就用 ±(Δy/0.055) 纠偏 ≤4 次（最终以栅格实测为准）。
- 行位置不做静态表：粗扫 17 个 abs 栅格点，按 hover 行带去重得到"当前可见行"的 y 表；
  先点一行拿列表焦点 + `Up×30` 把侧栏滚到顶，行序号才等于 `ROWS` 表序号。

### 1.3 连点时序（间隔怎么算的）

设备侧 C（`ptr.c` 的 `t2` 命令）：`移 A → 按下/抬起 A（40 ms）→ 先抬起再移 B → 等到 interval → 按下/抬起 B`，
打印 `press_gap_ms`（按下到按下的单调时钟差）。

- **先抬后移**是必须的：若抬起时指针已离开 A，GTK 看到的是"拖动"而不是点击（见 §4.3 的阳性对照）。
- 间隔口径 = **A 的按下 → B 的按下**。实测 `actual_ms`：请求 100 → 100；250 → 250/251；500 → 500/501。
- **工具下限 60 ms**：`--interval-ms 0` 与 `20` 实测都是 `actual_ms=60`（40 ms 按压 + 20 ms 抬后让位），
  所以本报告的"最快档"按 **60 ms** 记，0/20 两档是"打到工具下限"而不是"真 0 ms"。

### 1.4 安全边界

只点 **cc 侧栏行**（固定列 `ABS_X=6467` ⇒ grim x≈600）；不碰内容区开关/按钮/下拉；
起 cc 只按报告 §2.2 配方（`XDG_CURRENT_DESKTOP=Phosh:GNOME` + 会话总线）且**收尾只杀自己起的那个**；
不改 gsettings、不装包、不动服务。

---

## 2. 交付：`scripts/gtk4-row-tap-interval.sh`

```sh
bash scripts/gtk4-row-tap-interval.sh --row-a 显示器 --row-b 声音 --interval-ms 100 --repeat 5
bash scripts/gtk4-row-tap-interval.sh ... --control-drag      # 阳性对照（第二下改成 >8 px 拖动）
bash scripts/gtk4-row-tap-interval.sh --help                  # 用法（rc 语义写在这里）
```

流程（一条 `device-lock` 持有到底）：解锁 → cc 不在就起 → 屏幕 dim 自检 → 起常驻绝对指针 →
粗扫行 + 滚到顶 + 重扫 → 定位 A/B/预热 W（栅格 + 纠偏）→ 三张参照帧 → 每次：预热 W → 起始帧 →
连点 A→B → 后帧 → 宿主侧算 MAE。

- stdout = `KEY=VALUE`：`interval_ms= page= mae_a= mae_b= runs= ok_b= ok_a= neither= ref_diff= shots=`
  ＋逐次 `t<i>_page= t<i>_mae_a= t<i>_mae_b= t<i>_pre_mae_w= t<i>_actual_ms=`（`--control-drag` 另加 `control_page=`）。
  `mae_a/mae_b` 是**各次的最大值**（`--repeat 1` 时就是该次的值）。
- 退码：**0 = 每次都在 B**，1 = 有任一次不在 B（逐次见 `t<i>_page`，`page=mixed` 时不取多数），
  2 = 用法错，**3 = 前置不满足 / 参照帧不可区分**（不盲点）。
- 前置自检（rc=3）：无 cc toplevel、出不了帧、屏幕 dim、A/B 不在当前可见行、
  `ref_a` 与 `ref_b` 的 MAE ≤ 阈值（⇒ 判据失效）。

---

## 3. 实测：三档 100/250/500 ms 各 5 次（共 15 次）+ 补充两档

A = `显示器`（grim y=722，abs 11800，idx 3），B = `声音`（grim y=866，abs 15600，idx 4），
预热 W = `Wi-Fi`（grim y=251，abs 4200，idx 0）。原始 KEY=VALUE：
`out/gtk4-row-tap-interval/raw-20261130/iv{0,20,100,250,500}.log`。

| 档 | 次 | actual_ms | page | mae_a（vs ref_a） | mae_b（vs ref_b） | pre_mae_w |
|---|---|---|---|---|---|---|
| **100 ms** | t1 | 100 | **ok_b** | 0.04812 | 0.00000 | 0.00000 |
| 100 ms | t2 | 100 | **ok_b** | 0.04812 | 0.00000 | 0.00000 |
| 100 ms | t3 | 100 | **ok_b** | 0.04812 | 0.00000 | 0.00000 |
| 100 ms | t4 | 100 | **ok_b** | 0.04812 | 0.00000 | 0.00000 |
| 100 ms | t5 | 100 | **ok_b** | 0.04812 | 0.00000 | 0.00000 |
| **250 ms** | t1 | 251 | **ok_b** | 0.04812 | 0.00000 | 0.00000 |
| 250 ms | t2 | 250 | **ok_b** | 0.04812 | 0.00000 | 0.00000 |
| 250 ms | t3 | 251 | **ok_b** | 0.04812 | 0.00000 | 0.00000 |
| 250 ms | t4 | 250 | **ok_b** | 0.04812 | 0.00000 | 0.00000 |
| 250 ms | t5 | 250 | **ok_b** | 0.04812 | 0.00000 | 0.00000 |
| **500 ms** | t1 | 500 | **ok_b** | 0.04812 | 0.00000 | 0.00000 |
| 500 ms | t2 | 500 | **ok_b** | 0.04812 | 0.00000 | 0.00000 |
| 500 ms | t3 | 500 | **ok_b** | 0.04812 | 0.00000 | 0.00000 |
| 500 ms | t4 | 500 | **ok_b** | 0.04812 | 0.00000 | 0.00000 |
| 500 ms | t5 | 501 | **ok_b** | 0.04812 | 0.00000 | 0.00000 |
| 补充 60 ms（`--interval-ms 0`） | t1–t5 | 60–61 | **ok_b ×5** | 0.04812 | 0.00000 | 0.00000 |
| 补充 60 ms（`--interval-ms 20`） | t1–t5 | 60–61 | **ok_b ×5** | 0.04812 | 0.00000 | 0.00000 |

- 聚合行（原样）：三档都是 `page=ok_b runs=5 ok_b=5 ok_a=0 neither=0`；
  `ref_diff=0.04812`（= 判据里 A 页与 B 页的距离，远高于阈值 0.003）。
- **本报告没有"某档 5 次不一致"**：15 次 + 10 次补充全部 `ok_b`，逐次原值见上表，未做多数表决。
- 帧级复核：`t3-after` 侧栏 = `y722 (46,46,50) / y866 (73,73,77)`（B 选中+hover），页面截图确认是「声音」。

### 3.1 阳性对照：把第二下改成 >8 px 拖动 ⇒ 第二下必丢

`out/gtk4-row-tap-interval/raw-20261130/control.log`（`--interval-ms 100 --repeat 1 --control-drag`）：

```
t1_page=ok_b t1_mae_a=0.04812 t1_mae_b=0.00000 t1_pre_mae_w=0.00000 t1_actual_ms=100
control_page=ok_a control_mae_a=0.00000 control_mae_b=0.04812
interval_ms=100 page=ok_b mae_a=0.04812 mae_b=0.00000 runs=1 ok_b=1 ok_a=0 neither=0 ...
```

`control_page=ok_a` 且 `control_mae_a=0.00000`（逐像素等于 ref_a）⇒ **判据能红**：
这套注入 + 判据确实能把"第二下没有激活"测出来，不是"永远 ok"的假绿。
（对照序列：正常点 A → 移 B → **按下 → abs 再移 3000 单位 ≈ 165 grim px → 抬起**。）

---

## 4. 结论（按工单要的四条）

### 4.1 是否真的"丢点击"？——**真指针不丢**

60 / 100 / 250 / 500 ms 四档共 **25 次，25 次都切到了 B**（`mae_b=0.00000`），
起始状态每次都被 `pre_mae_w=0.00000` 证实是预热页 W。⇒ 在"干净点击"下，
**两下点击间隔低到 60 ms 也不会丢第二下**，页面切换正常。

### 4.2 边界在哪档？——**100–500 ms 区间内没有边界；能测到的最快档（60 ms，工具下限）也不丢**

- 100 / 250 / 500 ms：各 5/5 `ok_b`，无例外、无 `neither`。
- 补充 0 / 20 ms 请求档实际落在工具的 60 ms 下限，也各 5/5 `ok_b`。
- 所以"丢点击的边界"在这条注入路径上**不存在于 ≥60 ms**；是否在 <60 ms 有边界，本脚本现在测不到
  （要做就压 C 里的 40 ms 按压时长）——见 §4.4 的残余项。

### 4.3 与 `#799` / T76③ 的机制（press 只记 active_row、release 才 activate、8 px 阈值）是否一致？——**一致，而且正是它解释了"为什么速率不背锅"**

| 机制（cc 48.4 + GTK 4.18.6 源码直证，见 `archive/20261219-reports-old/cc-interaction-deep-20261130.md`） | 本轮实测对应 |
|---|---|
| `gtk/gtklistbox.c:1921` press 只记 `active_row`；select+activate 在 **release**（`:1946-1955`），且 release 点须仍落在同一行 | 我们的点击是"按下 40 ms（不动）→ 抬起"，release 必在同一行 ⇒ 每次都激活（25/25 ok_b） |
| `gtk/gtkgestureclick.c:253-254` 每次 move 超 `gtk-dnd-drag-threshold`（默认 **8 px**）即 `_gtk_gesture_click_stop()`，之后 release 不产生 `row-activated` | 阳性对照：按下后移 ≈165 grim px 再抬起 ⇒ `control_page=ok_a`（**丢激活**，页面停在 A）；这是本轮唯一能稳定复现"丢"的条件 |
| 速率本身**不在**机制里：两下点击是两次独立的 press/release 序列，间隔不触发任何丢弃逻辑 | 60–500 ms 全 ok_b；没有"太快"阈值 |

- ⇒ 用户在触摸上看到的"点太快只高亮不切换"，机制上不是"第二下太快被丢弃"，而是
  **某一下的 press/release 对不成立**：触摸 dwell 期间手指移动 >8 px（或抬起时点已不在原行）
  ⇒ 手势被 stop ⇒ 没有 activate，只剩 press 期间的 `:active` 高亮闪一下
  （`gtkwidget.c:13377`，与 `:hover`/`:selected` 是另一条链）。本轮用指针把这条链路**单独**证实了：
  只要"抬起仍落在同一行且中间不动"，任何间隔都能激活；一旦移动超阈值，第二下必丢。
- 与 `#799` 的关系：`#799` 说"触摸注入激活不了 GTK4 行"仍然成立（触摸路径的问题），
  本条补的是**它上面一层的机制边界**——不是速率、是 press→release 配对。

### 4.4 剩余必须人看的项

1. **真手指触摸**（`#760` dwell/抖动、`#755` 宿主 OSK layer）：注入指针**没有** dwell、没有亚像素抖动、
   不会在抬起瞬间滑出 8 px。所以"真手指在同样间隔下会不会丢"只能真人验；
   预期判据 = 同一脚本但换成真实触摸板/屏：录到 press 点到抬起点的位移是否 >8 px。
2. **"只高亮"的确切视觉**：本轮注入从未出现"只高亮"，所以"用户看到的到底是 `:active` 闪、
   `:hover` 残留（T76① 已证是 hover）还是 `:selected` 没换页"仍未在真手指下取证。
3. **cc 面板重建的排队/延迟**（T76②，`cc-panel-loader.c` 零实例缓存）：本轮只看"2.5 s 后落在哪一页"，
   没有量"点击 → 页面出现"的毫秒数；快速连点时是否出现"第一下还在加载、第二下被吞"需要
   `G_MESSAGES_DEBUG` + 逐帧时间戳，本轮没做。
4. **更快的间隔（<60 ms）与不同行距/跨分隔线的行对**：本轮只有一对相邻行（显示器→声音），
   60 ms 是工具下限；边界若存在于更短间隔需要改按压时长再测。

---

## 5. 复现与原始输出

```sh
bash -n scripts/gtk4-row-tap-interval.sh          # → 无输出（语法 OK）
bash scripts/gtk4-row-tap-interval.sh --help      # → 用法 / rc 语义 / 判据口径
bash scripts/gtk4-row-tap-interval.sh --row-a 显示器 --row-b 声音 --interval-ms 100 --repeat 5
# → t1_page=ok_b … t5_page=ok_b
#   interval_ms=100 page=ok_b mae_a=0.04812 mae_b=0.00000 runs=5 ok_b=5 ok_a=0 neither=0 ref_diff=0.04812 shots=out/…
```

设备侧 `device.log`（`out/gtk4-row-tap-interval/20261130-183306-i100/device.log`）原样：

```
row_a=显示器 idx_a=3 row_b=声音 idx_b=4 interval_ms=100 repeat=5
cc_before=0
cc_started=1
cc_count=1
row_count=11 row_y=251 395 539 722 866 1010 1154 1298 1481 1625 1769
row_count=11 row_y=251 395 539 722 866 1010 1154 1298 1481 1625 1769
row_y_top=251 395 539 722 866 1010 1154 1298 1481 1625 1769
row_a_y=722 ay_a=11800 row_b_y=866 ay_b=15600 warm_idx=0 warm_y=251 ay_w=4200
refs=ref_w,ref_a,ref_b
t1_actual_ms=100
t2_actual_ms=100
t3_actual_ms=100
t4_actual_ms=100
t5_actual_ms=100
done=1
dev_rc=0
```

（`row_count=11` = 当前可见行数；`row_y_top` = 滚动到顶后的行带中心，升序；
滚到顶前后一致说明本轮侧栏本来就在顶。）

---

## 6. 设备状态与清理（本轮收尾证据）

```
pgrep_cc=0                 # ps -eo comm | grep -cx gnome-control-c
tmp_gtk4row=0              # ls -d /tmp/gtk4-row-* | wc -l
uinput_virtual=0           # grep -c elden-virtual /proc/bus/input/devices
cc_after_kill=0            # cleanup.log：脚本杀自己起的 cc 后的计数
```

- 起过：本轮共 11 次脚本运行（含 2 次脚本早期版本参数漏传报错 rc=2 的运行），每次各自起一个 cc，
  脚本自己在收尾 `kill -TERM`（11/11 个 `cleanup.log` 全为 `cc_after_kill=0`）；
  另加 1 次"复用已有 cc"的复跑（先手工起 cc，脚本记 `cc_started=0`、跑完**不杀它**，随后我手工 `kill -TERM`）——
  两支路径都实测过；
  另外我先手工起过一个 cc（pid 1223965）做 uinput-abs 可行性验证，已单独 `kill -TERM` 关掉。
- 设备 `/tmp`：脚本收尾删 `/tmp/gtk4-row-tap-*`；我手工验证留下的 `/tmp/absptr*`、`/tmp/ptr2*`、
  `/tmp/t1.sh`、`/tmp/t2.sh`、`/tmp/startcc.sh`、截图等也已删除（`tmp_gtk4row=0`，且无 `elden-virtual` 设备残留）。
- **未**：装包、改 gsettings、改 `scripts/device-ctl`、改 `scripts/gtk4-row-probe.sh`、git commit。
- 本轮设备窗内没有出现 `archive/20261219-reports-old/gtk4-row-activation-automation-20261130.md` §2.4 记的那种
  session 抖动；`device.err` 为空（= 无 scp/截图失败）。

---

## 7. 局限（读结论时请带上）

- 只测了 **1 对行**（相邻、同一分组内：显示器 idx3 → 声音 idx4）与 **1 个 cc/GTK 版本**
  （cc 48.4 / GTK 4.18.6 / phosh 0.59）；跨分隔线的行对、边框/滚动后的行未测。
- 注入点击**太干净**：无 dwell、无抖动、无 OSK 层遮挡；真手指的 dwell 与抖动正是机制里 >8 px 的来源。
- `mae_a` 在 25 次里逐位相同（0.04812）是因为 cc 渲染确定性 + 三次参照帧同一会话内取，
  不是"判据卡住"：`control_mae_a=0.00000`、`ref_diff=0.04812`、`pre_mae_w=0.00000` 三个不同值同时成立。
- `--interval-ms ≤ 20` 受工具 60 ms 下限限制（见 §1.3），不是"0 ms 也测过了"。
