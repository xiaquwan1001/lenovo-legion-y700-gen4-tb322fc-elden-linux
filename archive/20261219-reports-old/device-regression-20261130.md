# 统一设备回归入口 `scripts/device-regression.sh`（2026-11-30）

- 工单：**R**（新建统一回归入口；只写 `scripts/device-regression.sh`、`scripts/device-regression-selftest.sh`、本报告）
- 性质：只读验证入口（不 commit、不改其它脚本、不装包、不改设备配置）
- 设备：TB322FC / elden，`Linux elden 7.3.6-debug-vk189-suspend-ga6726a2def8f`，`usb0 = 192.168.7.1/24`，
  帧 `3040x1902`（DSI-1 1904x3040 `Transform 90` / `Scale 3`），会话 uid 1001
- 结论一句话：**一条命令拿到 `[PASS]/[FAIL]/[SKIP]` 表 + 退码**；9 项快检在真机全 PASS（1 项 SKIP = 未开的 `--ui`），
  自检 **44/44 PASS**，阴性对照（错标定值）**退 1 且其余项照跑**。

---

## 1. 用法与退码

```sh
scripts/device-regression.sh                 # --quick（第 1–9 项），默认；第 10 项占一行 SKIP
scripts/device-regression.sh --ui            # 加第 10 项（gtk4 行激活探针；会开 cc、约 1–2 分钟）
scripts/device-regression.sh --json          # stdout 只有 JSON（summary.pass/fail/skip + checks[]）
scripts/device-regression.sh --dry-run       # 只打印将执行的命令，不连设备、不建日志目录
scripts/device-regression.sh --selftest      # 离线自检（桩替掉 device-ctl 与行探针）
```

| 退码 | 含义 |
|---|---|
| 0 | 全 PASS（**允许 SKIP**） |
| 1 | 任一 FAIL（其余项仍跑完） |
| 2 | 用法错（未知参数 / 找不到 device-ctl） |
| 3 | 设备不可达（第 1 项 `ssh` FAIL ⇒ 后续项全部记 `SKIP 未跑`，不再连设备） |

输出形态（每项一行 + 末尾汇总）：

```
[PASS] ssh            ssh up（0s，root@192.168.7.1）
...
[SKIP] ui-row         未跑（--ui 才跑；会开 cc、约 1–2 分钟）
== 9 PASS / 0 FAIL / 1 SKIP ==
日志：out/device-regression/<ts>/（每项一个文件；截图 grab.png）
```

**日志落盘**：`out/device-regression/<YYYYmmdd-HHMMSS>/<name>.log`（每项一个，含该次 device-ctl 的原始 stdout+stderr
与末尾 `--> [PASS/FAIL] detail`）+ `grab.png`。`out/` 已在 `.gitignore:48` 内。

**纪律**：所有远端命令都经 `scripts/device-ctl`（统一 `device-lock` + `timeout -k` + `out/device-ctl/<ts>/cmd.log`），
本脚本无一处裸 `ssh`；无写设备、无重启、无装包；唯一的设备侧副作用来自 `device-ctl grab` 内建的「grim 失败才
`ydotool mousemove` 唤醒」与可选的第 10 项（切 cc 设置页，不改设置值）。

---

## 2. 检查项表（name / 判据 / 命令 / 预期）

| # | name | 判据 | 命令（全部经 device-ctl） | 预期 |
|---|---|---|---|---|
| 1 | `ssh` | SSH 可达 | `device-ctl wait-ssh 20` | rc=0 |
| 2 | `session` | 会话三件在跑 | `device-ctl ssh 'ps -eo comm'` → 宿主侧 `grep -cx` 计数 | `phoc`/`phosh`/`phosh-osk-stevia` 各 ≥1 |
| 3 | `failed-units` | systemd 无失败单元 | `device-ctl ssh 'systemctl --failed --no-legend \| wc -l'` | == 0 |
| 4 | `windows` | toplevel 列表可读 | `device-ctl windows`（wlrctl toplevel list） | rc=0 且非空；**空 ⇒ SKIP** |
| 5 | `screenshot` | 合成器出帧 | `device-ctl grab <logdir>/grab.png` + 本地 `wc -c` | rc=0 且 PNG > 20000 B |
| 6 | `topbar-color` | 顶栏像素符合标定 | `device-ctl assert-color 2400 20 <R G B> 16` | 逐通道 \|Δ\| ≤ 16（两态之一，见 §4） |
| 7 | `a11y` | 外壳按钮暴露 AT-SPI 动作 | `device-ctl a11y-dump --actions-only` → 数 `^\d+\|phosh\|` 行 | ≥ 5 |
| 8 | `audio` | Sink 有名含 Speaker 的条目 | `device-ctl ssh '<AS_USER> wpctl status'` | 有 = PASS；无/连不上 = **SKIP** |
| 9 | `lock-state` | 锁屏判定可给出结论 | `device-ctl lock-state` | `state=yes/no` = PASS；`unknown` = **SKIP** |
| 10 | `ui-row`（仅 `--ui`） | cc 侧栏行能激活并切页 | `scripts/gtk4-row-probe.sh --row 蓝牙` | rc=0；不跑时 SKIP（「会开 cc、约 1–2 分钟」） |

要点说明：

- 第 2 项**一次往返**取全 `ps -eo comm`，宿主侧 `grep -cx` 计数（不用 `pgrep -f`，避免命令行自匹配；
  与 `device-ctl ps` 同源语义）。
- 第 8 项必须带会话环境（`setpriv --reuid=1001 … env XDG_RUNTIME_DIR=/run/user/1001 wpctl status`）：
  **root 裸跑 `wpctl status` 直接 `Could not connect to PipeWire`**（实测），这不是缺 PipeWire，而是缺会话 env。
- 第 10 项的默认行名可用 `UI_ROW=<行名>` 覆盖。

---

## 3. 判据口径：哪些**只证「出帧」**、哪些**只证「存在」**

| 强度 | 项 | 口径 |
|---|---|---|
| 只证「合成器能出帧」 | 5 `screenshot` | 字节门 > 20000 B。**不证桌面正常**：黑底转圈实测也有 ~33 KB，正常桌面 60–97 KB，两者区间有重叠。脚本输出里逐字带这句：「（只证出帧，不证「桌面正常」）」 |
| 只证「帧与标定一致」 | 6 `topbar-color` | 单像素 + 容差 = 帧指纹代理，不是「顶栏渲染正确」。换壁纸/换主题/屏幕 dim/未知 UI 态都会 FAIL，**FAIL ≠ 桌面坏** |
| 只证「存在」 | 4 `windows` / 7 `a11y` | `windows` 只证 toplevel 数量，不证窗口内容与可交互；`a11y` 只证节点带动作，不证点了有反应（GTK4 行 `GetActions=[]`，PITFALLS #799） |
| 只证「进程在」 | 2 `session` | 进程名在 ≠ 桌面可用（三个进程都在但合成器不出帧是可能的 ⇒ 由第 5 项补） |
| 刻意判 SKIP | 4 空输出 / 8 无 Speaker / 9 unknown | 空 toplevel = app grid/greeter/无窗桌面，是**正常态**；音频不在本脚本职责；本机 greeter 态 `LockedHint` 不可信（`archive/20261219-reports-old/gtk4-row-activation-automation-20261130.md` §2.1.1） |

**SKIP 一律不影响退码**（自检用例 `skip-not-fail` 覆盖：3 项 SKIP 时仍 rc=0）。

---

## 4. 第 6 项标定点（现测，两态）

标定方法（宿主侧，只读）：

```sh
scripts/device-ctl grab /tmp/reg-shot.png           # → 3040x1902
python3 -c "from PIL import Image; im=Image.open('/tmp/reg-shot.png').convert('RGB'); print(im.getpixel((2400,20)))"
```

**无窗态（app grid / 桌面视口透出壁纸）**：连续两帧 `(2400,20) = (6,73,93)`，逐像素相同（另一条对照点
`(8,8)=(10,121,117)`、`(1500,60)=(8,96,101)` 也两帧相同）⇒ 帧稳定，"两帧一样"是真结论不是抓帧失败。
选点理由：数值 73/93 中等偏暗 ⇒ 屏幕 dim（×0.87）后 `|Δ|=(1,10,12)` 仍在容差 16 内，不会天天误报。

**有窗口态（窗口铺满时）**：phosh 顶栏变成不透明黑 —— 同一帧 `y=0..80` 全宽都是 `(0,0,0)`，窗口内容从 `y≈118`
开始（`(46,46,50)` / `(34,34,38)`）。

⇒ 第 6 项接受**两种已知态**：`TOPBAR_PIXEL="2400 20 6 73 93"`（无窗态）→ 失败再试
`TOPBAR_PIXEL_ALT="2400 20 0 0 0"`（有窗口态）；**两态都不符才 FAIL**，detail 会写明落在哪个态。
两个值都可用 env 覆盖（阴性对照就这么做，不改文件）。

容差 16 = 工单给定值；坐标口径 = **grab 落盘 PNG 的物理像素**（不是 logical 坐标，也不是 `grim -g` 的坐标系）。

---

## 5. 实测输出（原始，逐字）

### a) `bash scripts/device-regression.sh --selftest; echo rc=$?`

```
[selftest] all-pass (rc=0) PASS
[selftest] all-pass (9x[PASS]) PASS
[selftest] all-pass summary PASS
[selftest] all-pass screenshot 只说「出帧」 PASS
[selftest] all-pass session 计数 PASS
[selftest] all-pass audio PASS
[selftest] all-pass ui-row 未跑也占一行 PASS
[selftest] logs-per-check PASS
[selftest] skip-not-fail (rc=0) PASS
[selftest] skip-not-fail (4x[SKIP]) PASS
[selftest] skip-not-fail summary PASS
[selftest] skip-not-fail windows 理由 PASS
[selftest] one-fail (rc=1) PASS
[selftest] one-fail (1x[FAIL]) PASS
[selftest] one-fail summary PASS
[selftest] one-fail 后续仍跑 PASS
[selftest] one-fail 后续真的调了设备 PASS
[selftest] color-fail (rc=1) PASS
[selftest] color-fail PASS
[selftest] topbar-alt-state (rc=0) PASS
[selftest] topbar-alt-state PASS
[selftest] a11y-fail (rc=1) PASS
[selftest] a11y-fail PASS
[selftest] a11y-bus-rc-passthrough (rc=1) PASS
[selftest] a11y-bus-rc-passthrough PASS
[selftest] unreachable (rc=3) PASS
[selftest] unreachable summary PASS
[selftest] unreachable 后续标 SKIP PASS
[selftest] unreachable 不跑后续 PASS
[selftest] usage-error (rc=2) PASS
[selftest] usage-error PASS
[selftest] json (rc=0) PASS
[selftest] json 结构 PASS
[selftest] ui-row-pass (rc=0) PASS
[selftest] ui-row-pass (10x[PASS]) PASS
[selftest] ui-row-pass PASS
[selftest] ui-row 传默认行名 PASS
[selftest] ui-row-fail (rc=1) PASS
[selftest] ui-row-fail PASS
[selftest] dry-run (rc=0) PASS
[selftest] dry-run 列出 topbar-color PASS
[selftest] dry-run 计划条数 PASS
[selftest] dry-run 不建日志目录 PASS
[selftest] dry-run 不碰设备 PASS
== device-regression selftest 44/44 PASS ==
rc=0
```

自检覆盖的契约（工单要求的三条都在）：

- **一项 FAIL ⇒ 退 1 且其余仍跑**：`one-fail` 用例把第 3 项弄成 2 个失败单元，断言 `== 8 PASS / 1 FAIL / 1 SKIP ==`、
  第 9 项仍 `[PASS] lock-state`，且桩日志里确实收到了 `lock-state` 调用。
- **设备不可达 ⇒ 退 3 且不跑后续**：`STUB_SSH_RC=255`，断言 `== 0 PASS / 1 FAIL / 8 SKIP ==`、
  后续行写「未跑（设备不可达…）」、桩日志**没有** `ps -eo comm`。
- **SKIP 不影响退码**：`skip-not-fail` 用例（windows 空 + wpctl 连不上 + lock-state unknown）退 0。

另外覆盖：`--json` 结构（`json.load` + 断言 10 条 checks / summary 数值）、`--ui` 加第 10 项且行名默认「蓝牙」、
`--dry-run` **不建日志目录且一次都没调用桩**、每项日志 + `grab.png` 落盘、`topbar-alt-state`（第 1 次 assert-color
失败、第 2 次成功 ⇒ PASS 并标注「有窗口态」）。

### b) `bash scripts/device-regression.sh --dry-run | head -20`

```
# device-regression --dry-run：只打印将执行的命令，不连设备、不建日志目录
# 日志目录（真跑时）：/home/xuqianhui/y700-elden/out/device-regression/20261130-185947
[dry-run] ssh            /home/xuqianhui/y700-elden/scripts/device-ctl wait-ssh 20  # 预期 rc=0
[dry-run] session        /home/xuqianhui/y700-elden/scripts/device-ctl ssh 'ps -eo comm' # 预期 phoc/phosh/phosh-osk-stevia 各 grep -cx ≥1
[dry-run] failed-units   /home/xuqianhui/y700-elden/scripts/device-ctl ssh 'systemctl --failed --no-legend | wc -l' # 预期 == 0
[dry-run] windows        /home/xuqianhui/y700-elden/scripts/device-ctl windows      # 预期 rc=0 且输出非空；空 ⇒ SKIP
[dry-run] screenshot     /home/xuqianhui/y700-elden/scripts/device-ctl grab /home/xuqianhui/y700-elden/out/device-regression/20261130-185947/grab.png # 预期 rc=0 且 PNG > 20000 B（只证出帧）
[dry-run] topbar-color   /home/xuqianhui/y700-elden/scripts/device-ctl assert-color 2400 20 6 73 93 16（失败再试 2400 20 0 0 0） # 预期 逐通道 |Δ| ≤ tol
[dry-run] a11y           /home/xuqianhui/y700-elden/scripts/device-ctl a11y-dump --actions-only # 预期 |phosh| 动作节点 ≥ 5
[dry-run] audio          /home/xuqianhui/y700-elden/scripts/device-ctl ssh '<AS_USER> wpctl status' # 预期 Sinks 段含 Speaker；否/连不上 ⇒ SKIP
[dry-run] lock-state     /home/xuqianhui/y700-elden/scripts/device-ctl lock-state   # 预期 state=yes/no ⇒ PASS；unknown ⇒ SKIP
== dry-run：9 项将执行；退码 0=全 PASS（允许 SKIP）/1=任一 FAIL/3=设备不可达 ==
rc=0
```

### c) `bash scripts/device-regression.sh --quick; echo rc=$?`（真机，只读）

```
[PASS] ssh            ssh up（0s，root@192.168.7.1）
[PASS] session        phoc=1 phosh=1 phosh-osk-stevia=1
[PASS] failed-units   systemctl --failed = 0
[PASS] windows        1 个 toplevel: org.gnome.Settings: 设置
[PASS] screenshot     grab.png 288527 B > 20000（只证出帧，不证「桌面正常」）
[PASS] topbar-color   (2400,20) 标定 (0,0,0) tol=16（有窗口态）· pixel (2400,20) = (0,0,0); want (0,0,0); tol 16; |Δ| = (0,0,0)
[PASS] a11y           phosh 动作节点 191 个 ≥ 5
[PASS] audio          Sink 含 Speaker: 51. 内置音频 Speaker playback       [vol: 0.42]
[PASS] lock-state     state=no（原始证据见 lock-state.log）
[SKIP] ui-row         未跑（--ui 才跑；会开 cc、约 1–2 分钟）
== 9 PASS / 0 FAIL / 1 SKIP ==
日志：/home/xuqianhui/y700-elden/out/device-regression/20261130-185947/（每项一个文件；截图 grab.png）
结论：全 PASS（SKIP 不影响退码）
rc=0
```

本轮实测时的设备态（必须写清，否则数字会被误读）：**`gnome-control-center` 的 toplevel 正在开着**
（另一条并发任务用 cc 做界面验证），所以第 4 项有 toplevel、第 6 项落在「有窗口态」分支；
全流程 5.8 s（`--quick`，不含 `--ui`）。

对照：18:50 手工核查那会儿桌面停在 app grid（`device-ctl windows` 输出为空 = 0 个 toplevel），
按本脚本口径就是第 4 项 **SKIP**（自检用例 `skip-not-fail` 覆盖同一条分支）。

### d) 阴性对照：把第 6 项标定点改成错值 ⇒ 必须 FAIL

改法（不碰文件，走 env 接缝；两个标定态都要改错，否则会命中另一态）：

```sh
TOPBAR_PIXEL="2400 20 6 20 73" TOPBAR_PIXEL_ALT="2400 20 60 60 60" \
  bash scripts/device-regression.sh --quick
```

```
[PASS] ssh            ssh up（0s，root@192.168.7.1）
[PASS] session        phoc=1 phosh=1 phosh-osk-stevia=1
[PASS] failed-units   systemctl --failed = 0
[PASS] windows        1 个 toplevel: org.gnome.Settings: 设置
[PASS] screenshot     grab.png 291328 B > 20000（只证出帧，不证「桌面正常」）
[FAIL] topbar-color   (2400,20) 既非无窗态 (6,20,73) 也非有窗态 (60,60,60)（tol=16）· pixel (2400,20) = (0,0,0); want (6,20,73); tol 16; |Δ| = (6,20,73)
[PASS] a11y           phosh 动作节点 191 个 ≥ 5
[PASS] audio          Sink 含 Speaker: 51. 内置音频 Speaker playback       [vol: 0.42]
[PASS] lock-state     state=no（原始证据见 lock-state.log）
[SKIP] ui-row         未跑（--ui 才跑；会开 cc、约 1–2 分钟）
== 8 PASS / 1 FAIL / 1 SKIP ==
日志：/home/xuqianhui/y700-elden/out/device-regression/20261130-185951/（每项一个文件；截图 grab.png）
结论：有 FAIL —— 先看对应 .log；screenshot/topbar-color 的 FAIL 先排「屏熄/换 UI 态/换壁纸」，不等于桌面坏
rc=1
```

⇒ 颜色断言**真的会红**，且其余项照跑、退码 1。恢复 = 不设这两个 env（默认值即标定值），无需回滚文件。
（离线版同一条控制见自检 `color-fail`：`STUB_COLOR_RC=1` ⇒ `[FAIL] topbar-color` + rc=1。）

### e) `bash -n` 两个脚本

```
main bash -n rc=0
selftest bash -n rc=0
```

附加：`shellcheck -S warning` 两个脚本均无告警。

---

## 6. 实现过程中撞到的两个真坑（已修，写在这里防复发）

1. **`ps -eo comm` 把进程名截成 15 字符**（内核 `TASK_COMM_LEN=16`）⇒ `phosh-osk-stevia` 在 `comm` 里只能看到
   `phosh-osk-stevi`。第一版按全名 `grep -cx phosh-osk-stevia` 恒 0，真机直接误报 `[FAIL] session`。
   现在按截断名精确匹配（仍 `grep -x` 语义），并在脚本注释里写明原因。**这也解释了为什么 `pgrep -x`/`grep -x`
   在长名进程上会假阴性**（设备侧同类坑见 PITFALLS 的进程写法条目）。
2. **顶栏背景色随 UI 态变**：无窗态透出壁纸 `(6,73,93)`，窗口铺满时 phosh 顶栏变不透明黑 `(0,0,0)`。
   第一版只标定一种值 ⇒ 只要开着窗口就误报 FAIL。现在接受两态（见 §4）。

同样地，`wpctl status` 以 root 裸跑会 `Could not connect to PipeWire`（缺 `XDG_RUNTIME_DIR`），必须带会话 env
—— 这是第 8 项 SKIP 分支最容易误判的地方，已在脚本里按会话 env 下发。

---

## 7. 未覆盖项（明确不清账）

- **真实手感 / 观感**：顺不顺、误触、回弹动画（PITFALLS #760/#784/T36）；画面**撕裂/掉帧/首绘卡顿**
  （`glmark2` 分数不是等价物）；**声音杂音/音质**（本脚本只证「Sink 名含 Speaker」，不证出声、不证好听）。
- **物理键**：电源长按硬复位、音量键短接、EDL 短接（PMIC/GPIO 层，用户态无反向通道）。
- **失联态**：内核/USB gadget 死掉后 ssh 与串口同源同灭（PITFALLS #472）——那时本脚本只能给 rc=3，无法取证。
- **GTK4 行之外的 UI 链**：宿主 OSK / layer surface 上的触摸（#755）、phoc 手势（#760）、IME 候选与输入链
  （`assert-window 'osk'` 只证「有 toplevel」，不等于按键进得去应用）。
- **容器 / 相机**：droidloom cell 健康、`v4l2` 取帧内容（本轮未取帧）都不在 9 项内。
- **锁屏解锁**：`lock-state` 只报状态；`unlock`（注入 Space）不在本入口里（会改设备状态，工单要求只读）。

## 8. 本轮没做 / 建议后续

1. **`--ui` 没有真机跑**：`gtk4-row-probe.sh` 会切 cc 设置页，而验证时 cc 正被另一条并发任务使用
   ⇒ 避免互相污染，只跑离线自检里的桩分支（`ui-row-pass` / `ui-row-fail` / 行名默认值）。
   单独一次设备窗时可跑：`scripts/device-regression.sh --ui`（约 1–2 分钟）。
2. **`scripts/README.md` 索引未更新（已实测会红，必须下一轮补）**：工单只允许写 3 个文件，所以没动索引。
   实测（本轮）：

   ```
   $ bash scripts/doctor/24-scripts-index.sh
     [FAIL] 反作弊②收尾失败：撤掉探针后 --check 仍 rc=1（有残留）
     [FAIL] scripts/README.md 过期（rc=1）→ 跑 python3 scripts/gen-scripts-index.py 重新生成
   ```

   反证：把 `scripts/device-regression{,-selftest}.sh` 临时移走后同一条子门转绿（`[ok] scripts/README.md 最新
   （…396 个入口）`，反作弊②收尾也回到 `rc=0`）⇒ 这两条 FAIL **确由本工单新增的两个脚本引起**，不是存量问题。
   修法 = `python3 scripts/gen-scripts-index.py`（一行，不在本工单授权范围内）。
   另：`scripts/doctor/17-shell-hygiene.sh`（设备命令静态卫生）本轮跑过 = 全绿（新脚本无裸 ssh / 无缺 `timeout` / 无 `pkill -f`）。
3. 第 6 项若想更硬：改成「顶栏区域多像素/直方图」而不是单像素（单像素对壁纸/主题变化敏感）。
   本轮受工单约束（`assert-color` 单点 + tol 16）未扩。

---

## 9. 2026-11-30 11:1x 工单 T：接进实验闸门 `scripts/trial.sh --probe regression`

- 工单：**T**（只改 `scripts/trial.sh` + 本报告末尾 + `TASKS/next/T80.md` 末尾；不 commit、不刷写、不改槽、不重启）
- 结论一句话：**一次设备实验（`trial.sh run`）现在能带一整套统一回归**，
  逐项 `PASS/FAIL/SKIP` 落进 trial record（`probe_regression` 原文 + 顶层计数 + `probe_ok`），退码语义与 `verdict` 分离。

### 9.1 用法

```sh
scripts/trial.sh run --label <L> --image <IMG> --reset warm --deploy none --probe regression
scripts/trial.sh record --label <L> --image <IMG> --reset warm --verdict RAW \
    --probe regression --regression-json <logdir>/regression.json --regression-rc 1   # 离线补写/重放
```

| 项 | 行为 |
|---|---|
| `--probe regression` | 跑 `scripts/device-regression.sh --quick --json`，**替掉** `q28`/`raw`（一次实验只跑一套 probe，不双跑） |
| 合法值 | `regression|q28|raw|none`（**非法值一律 rc=2**；旧版只 warn 并按 `raw` 记录 ⇒ 打错字会静默变成一次「raw 实验」） |
| 调用接缝 | `DEVICE_REGRESSION=<path>` 换被调脚本（自检桩用）；日志根默认落到 trial 的 `LOGDIR/device-regression/` |
| 自检接缝 | `TRIAL_LIB_ONLY=1` ⇒ 源入只定义函数、不进主流程（selftest 用桩跑 `regression_probe`，离线） |

record 里的字段（**只有 `--probe regression` 才有；旧 record schema 不变**，selftest 有反例断言）：

| 字段 | 含义 |
|---|---|
| `probe` | `"regression"`（保持字符串，旧消费者不受影响） |
| `probe_regression` | device-regression 的 JSON **原文对象**（含 `checks[]` 逐项 `name/status/detail`） |
| `probe_regression_json` | 原文所在文件（`LOGDIR/regression.json`，逐字节就是 stdout） |
| `probe_pass` / `probe_fail` / `probe_skip` | 顶层计数（整数，便于 `grep`/`jq` 直接取） |
| `probe_ok` | `rc=0 → true`（允许 SKIP）/ `rc=1 → false` / `rc=3 → null`（不可达，不计对错） |
| `probe_skipped` | 仅 `rc=3` 出现，值 `"unreachable"` |
| `note` | `rc=1` 追加「regression 有 FAIL（probe_ok=false）—— verdict 仍由原判据决定」；`rc=3` 追加「设备不可达」 |

**退码语义（关键口径）**：`probe_ok=false` **不**改 `verdict`——`verdict` 仍只由原有判据（`RAW` / q28 的 `VERDICT=` / `NOROUTE`）决定，
probe 的好坏只在 `probe_ok` + `note` 里表达。理由：`FAIL` 可能是「屏熄/换 UI 态/换壁纸」这类与本次实验目标无关的项（见 §7），
让它改写实验结论就是假红；反过来「probe 全绿」也不等于本次实验成功。

### 9.2 实测（真机，只读 probe；`--deploy none`，未刷写/未改槽/未重启）

```
$ bash -n scripts/trial.sh && echo 'bash -n OK'
bash -n OK

$ bash scripts/trial.sh selftest
selftest OK json: selftest vk64
selftest OK index: 2 行
selftest OK probe: regression|q28|raw|none 均接受，非法值 rc=2
selftest OK regression_probe: 桩 rc=1 ⇒ REG_RC=1，实调参数 --quick --json
selftest OK regression json: reg-fail pass/fail/skip=7/1/1 probe_ok= False
selftest OK regression rc=3: probe_skipped= unreachable
selftest OK regression 缺 JSON: probe_regression=null，原文路径= …/nonexistent.json
selftest OK 旧 record schema 不变
selftest PASS          # rc=0
```

正例（真机 8 PASS / 0 FAIL / 2 SKIP，7.4 s）：

```
$ bash scripts/trial.sh run --label regression-smoke --image out/boot-elden-736-chipid.img \
    --reset warm --deploy none --probe regression
[trial] GATE=WARN 读不到 boot_b 槽属性（slot-attr.py 缺失？）line=''      # 存量：设备侧无 slot-attr.py
[lock] acquired（1 pid=90265）
ssh up（0s，root@192.168.7.1）
[trial] regression rc=0  JSON=…/reports/trials/20261130T111102Z-regression-smoke/regression.json
[trial] 逐项："summary":{"pass":8,"fail":0,"skip":2}
[trial] RECORD=…/reports/trials/20261130T111109Z-regression-smoke.json
[trial] VERDICT=RAW  reset=warm vk=
real  0m7.430s

record 关键字段（reports/trials/20261130T111109Z-regression-smoke.json）：
  label: regression-smoke   reset_type: warm   deploy: none
  probe: "regression"      verdict: "RAW"       probe_ok: true
  probe_pass: 8  probe_fail: 0  probe_skip: 2   probe_skipped: <absent>
  probe_regression.summary: {'pass': 8, 'fail': 0, 'skip': 2}
  checks: PASS ssh / PASS session / PASS failed-units / SKIP windows / PASS screenshot /
          PASS topbar-color / PASS a11y / PASS audio / PASS lock-state / SKIP ui-row(未开 --ui)
```

负对照（把两个顶栏标定都改成远处颜色 ⇒ `rc=1`；**verdict 仍是 RAW**）：

```
$ TOPBAR_PIXEL="2400 20 200 10 10" TOPBAR_PIXEL_ALT="2400 20 10 200 10" \
  bash scripts/trial.sh run --label regression-failctl3 --image out/boot-elden-736-chipid.img \
    --reset warm --deploy none --probe regression
[trial] regression rc=1  JSON=…/20261130T111216Z-regression-failctl3/regression.json
[trial] 逐项："summary":{"pass":7,"fail":1,"skip":2}
[trial] VERDICT=RAW  reset=warm vk=

{'probe': 'regression', 'verdict': 'RAW', 'probe_ok': False, 'probe_pass': 7, 'probe_fail': 1, 'probe_skip': 2,
 'note': 'regression 有 FAIL（probe_ok=false）—— verdict 仍由原判据决定，逐项见 probe_regression'}
probe_skipped absent? True
```

第一次负对照（`TOPBAR_PIXEL=2400 20 1 2 3`）**没红**——原因不是接线错，而是 `assert-color` 的 tol=16：
当前帧顶栏是 `(0,0,0)`，`(1,2,3)` 的逐通道 Δ ≤ 16 ⇒ **PASS**（记录 `regression-failctl{,2}` 保留作证据）。
⇒ 以后想造 topbar-color 的负对照，标定值必须离实测像素 **> tol**。

### 9.3 本轮遗留 / 注意

- **`index.tsv` 没加列**：顶层计数只进 `*.json`（TSV 加列会破既有 `awk`/`rg` 读法；需要时从 record JSON 取）。
- `rc=3` 只做了离线（selftest 桩）验证，**未在真机上伪造不可达**（断 SSH 会动设备状态，工单禁止）。
- `run` 的 `GATE=WARN`（设备侧缺 `slot-attr.py`）是本工单之前就有的存量现象，不在本次范围。
- 设备侧产物：`LOGDIR/regression.json`（stdout 原文）+ `LOGDIR/regression.err` + `LOGDIR/device-regression/<ts>/`
  （每项 `.log` 与 `grab.png`）——一处 trial 目录即可回放整套判据。
