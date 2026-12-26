# ATL !383 dismiss-listener 闭环 + !379 弹窗点击→JS 回值闭环：arm64 真机验证（2026-12-26，批次 D4）

- 任务：独立上机批次 D4（接 `atl/reports/atl-mr383-dismiss-test-plan-20261226.md` 的未证实项；上一轮只做到
  dialog-path PASS，点击回调未证实，见 `device/reports/device-tests-atl-gtk-misc-20261226.md` §2/§6.1）。
- 设备：TB322FC/elden，Linux 槽 `_b`（`androidboot.slot_suffix=_b`），内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，`root@192.168.7.1`。
- 边界：零分区/GPT/boot/固件写入；零设备编译；零外发/评论/commit/push；设备侧只写 `/tmp`（+ 作业要求的
  `api-impl.jar` 替换，收尾已恢复 stock）；设备侧脚本 POSIX sh 整文件 `scp` 到 `/tmp`；全部设备命令走
  `device/scripts/device-lock.sh -w <预算>` + `timeout -k`。
- 证据目录：`device/reports/artifacts/atl-dialog-click-closure-20261226/`（下文相对该目录）。

## 0. 数字结论（一页内）

| 臂 | 结论 | 关键读数 |
|---|---|---|
| **!379 点击→JS 回值（真）**：AT-SPI `DoAction` 点 `OK` | **PASS（真机）** | `act_rc=0`（`applied: DoAction(0) -> true`）→ `dismissing the Dialog`=**2**（L140/141）→ **+13 s 第二次** `making an AlertDialog$Builder`(L142)/`showing the Dialog`(L148) ⇒ `confirm()` 返回 **true** → `location.reload()` → 游戏重开再撞车。`showing=2 / making=2 / timed_out=0`。 |
| **!379 点击→JS 回值（假）**：点 `Cancel` | **PASS（真机）** | `DoAction(0) -> true` → `dismissing the Dialog`=**2**（L140/141）→ **无第二次弹窗**（等满 40 s）；`timed_out=0` ⇒ `cancel()` 返回 **false**、JS 立即解开（非超时）。 |
| **!383 dismiss-listener 被回调**：`window.close`（不点任何按钮地 dismiss 对话框） | **PASS（真机，行为判据）** | `DoAction(0) -> true`（`window.close`）→ `dismissing the Dialog`=**1**（L140）→ **`timed out waiting for the JsResult`=0**（act 后等满 40 s、距 `showing the Dialog` 45 s > 30 s 超时窗）⇒ 该臂唯一能 `cancel()` 的代码路径就是 `Builder.setOnDismissListener` 装上的 `OnDismissListener`（`MyWebChromeClient.onJsConfirm` L63-68）⇒ **listener 真的被调用了**。 |
| **!383 弹窗路径（连带复核）** | **PASS** | 四臂均 `onJsConfirm`=1、`setMessage`=1、`setPositiveButton`=1、`setNegativeButton`=1、`showing the Dialog`≥1、`onCreate - Dialog`=1；`setOnDismissListener` 字样=**0**（rework 已删 println，非缺调用）；`NoSuchMethodError`=**0** / `JNI DETECTED ERROR`=**0** / `Fatal signal`=**0** / `SIGABRT`=**0** / `SIGSEGV`=**0**。 |
| **上机件** | rework jar `0312a976…`（四臂 meta 绑 `jar_sha_at_run`） | 收尾恢复 stock `f5f765df…` 并读回（`restore_sha_ok=yes`）；`weston_n=0 atl_n=0 wl_n=0`；`/tmp` 无本批残留；`/root/atl-backup-20261226-d4` 已删。 |
| **注入通道** | **headless weston + AT-SPI `DoAction`（计划 §4.1 的 R1）** | 设备侧 a11y 树可见 `button OK|Cancel action=Click`、`window asafonov.org`；**不需要** VNC/物理点击（`vnc-backend.so` 在设备上确认存在，未使用）。 |
| **主机侧可行性（先做）** | **PASS（x86 同源前缀，XTEST 真点击）** | x86 `run ok`：点 (20,24) → `dismissing`=2 → 第二次弹窗 **+16 s**；`run cancel`：点 (20,58) → `dismissing`=2 → 无第二次弹窗。判据签名与真机四臂一致（设备 ok 臂也是 dismissing=2 + 第二次弹窗）。 |

**一句话**：上一轮两条「未证实」都清掉了 —— !379 的 `点击→JS 回值` 真/假两支在 arm64 真机上闭合；
!383 的 `Builder.setOnDismissListener` 装上的 listener 在 dismiss 时确实被调用（subject 行为判据，非 println）。
**边界**：`!383` 的「点击 OK/Cancel 之后顺带触发的 dismiss」这一支仍不是「可区分读数」（`JsResult` first-wins 把
listener 的 `cancel()` 吞掉），listener 回调的证据来自 `window.close` 臂（无按钮、只有 listener 能解 JsResult）；
「listener 对象是不是非空挂到 Dialog 上」由该臂间接判（挂不上就会 30 s 超时）。

## 1. 主机侧可行性（先做，零设备时间）

现成面：x86 同源前缀 `device/out/atl-webview-dialogs-20261222-x86/prefix`（12-22 合并树，含 P0/P1/P2，
`api-impl.jar` sha `e43e4b7e…`）；`vscreen` 的 `lob-remake`（headless sway 1.11 + Xwayland，2560x1440；
`GDK_BACKEND=x11`，ATL 是 X 客户端）；`xdotool 3.20160805.1`；真实 APK `fe705a15…`。
脚本：`x86-click-probe.sh`（+ 诊断脚本 `x86-diag.sh`/`x86-diag2.sh`），跑法 `x86-click-probe.sh <ok|cancel|snap>`。

读数（`x86-host/{snap,ok,cancel}/summary.txt`、`atl-clean.log`、`windows.txt`、`shots/`）：

| 臂 | 读数 |
|---|---|
| `snap`（只截图不点） | 弹窗窗口 `asafonov.org` @ (1206,683) **148x74**（主窗 `Accelerrace` 960x540）；截图 `x86-host/snap/shots/dialog.png`（裁剪 `dialog-crop.png`：标题「Game over. Start again?」+ `OK` 行 + `Cancel` 行）。 |
| `ok` | dialog up 21 s；`click win=4194334 abs=1226,707 rel=20,24` → `dismissing the Dialog`=2（L154/155，与 12-22 run3 同形）→ **+16 s** 第二次 `making`/`showing`（L156/163）；`showing=2 timed_out=0`。 |
| `cancel` | dialog up 18 s；`rel=20,58` → `dismissing`=2 → 无第二次弹窗；`showing=1 timed_out=0`。 |

诊断过程中的两条实测（写下来防重复踩）：
- **坐标**：窗口 (74,30) 那一带之前点不动是因为（a）同一 profile 里残留的上一轮 ATL 窗口占着同坐标，XTEST 落到
  旧窗（旧 log 里也没有 dismissing）；（b）能命中的点在 `OK` 行内 x∈[20,130] y∈[24,38]、`Cancel` 行 y≈58。
  ⇒ 判定前先要求 `stale_asafonov_windows=0`（脚本里已写成硬门，非 0 直接 rc=3 abort）。
- **注入通道**：sweet spot 是 **`xdotool mousemove <abs>` + `click 1`**（绝对坐标，取自 `getwindowgeometry`）。
  `swaymsg seat seat0 cursor press` / `wlrctl` 未用上（seat0 `capabilities: 0`、`devices: []`，`get_inputs` 为空）。

QEMU 边界（诚实）：该面（GTK4/ATL 弹窗 + 合成器输入）在本仓**没有可复用的 QEMU 目标**（`qemu-full-chain-smoke.sh`
是引导链烟测，且 arm64 rootfs 里的 weston/GTK 在 qemu-user 下跑真实 WebKitGTK 进程不现实）⇒ 主机侧可行性用
**x86 同源构建 + XTEST 真点击**做（=12-22 run3 的口径），它验证的是「判据签名 + 点击落点标定」，**不是** arm64
设备的输入通道 —— 设备通道单独用 AT-SPI 验证（§2）。

## 2. 设备侧上机

### 2.1 前置只读探针（`probe-step0.sh`，16:07Z 前后，证据见报告 §5 引用的 transcript）

- 现态：`jar=f5f765df…`（stock）、`weston_n=0 atl_n=0 phoc_n=1 phosh_n=1`、`/run/user/1001/{wayland-0,bus}` 在、
  DSI-1 `enabled/On`、`org.a11y.Bus` 在役（`at-spi-bus-launcher`）。
- **关键件**：`/usr/lib/aarch64-linux-gnu/libweston-16/` 里有 `vnc-backend.so`/`rdp-backend.so`/`headless-backend.so`/
  `wayland-backend.so`（计划 §4.2 的 R2 备选可行，未用）；`weston 16.0.2`、`wtype`/`ydotool`/`wlrctl`/`uinput-touch` 在；
  APK `fe705a15…` 在位；`python3-gi` 在（`/usr/lib/python3/dist-packages/gi`）。

### 2.2 上机件（rework jar）

`device-install-rework.sh`（一次 `scp` + 一次 `sh`）：备份 stock 到 `/root/atl-backup-20261226-d4/api-impl.jar`，
装 `/tmp/api-impl-rework.jar`（源 `/tmp/mr383-merged/api-impl-rework.jar`，sha256
`0312a9769f2e5406fb001e441776d195d999152e3a5201a98b27d746fc8ea503`，1206859 B，`1000:1000`，644）——
与 12-26 `device/reports/device-tests-atl-gtk-misc-20261226.md` §2.1 里那枚 rework jar **同 sha**（!383 的 +5/−0 树）。

### 2.3 四臂（同一脚本 `device-run-atl-click.sh <tag>`，每次一个全新 headless weston + ATL）

脚本要点（与 12-26 版只差三处）：weston 显式 `--width=1024 --height=640`；ATL env **补
`DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus`**（12-26 那轮没给所以 `Unable to acquire session bus`，
a11y 面当时是关着的）；ATL 起后等 `showing the Dialog` 再 `python3 /tmp/atspi-atl.py list|act`。
`atspi-atl.py` 是 `phosh/ux/scripts/atspi-probe.py` 的同协议 /tmp 侧裁剪版（bus 发现/树遍历/`DoAction` 同线），
**没有**仓内 `--apply` 的 phosh 白名单（计划 §4.1b 的授权口径；不动仓内白名单；目标只是本测试自己拉起的 ATL 进程）。

| 臂 | 时间（UTC） | dialog up | 动作 | 关键读数 |
|---|---|---|---|---|
| `probe` | 08:09:00→08:09:21 | 12 s | 只读 a11y | `a11y_list_rc=0`（41 节点）、`a11y_actions_rc=0`（14 节点）：`window asafonov.org` actions=`window.close,default.activate` extents `0,0,213,112`；`button OK`/`button Cancel` actions=**`Click`** extents `0,0,213,26`；`label 'Game over. Start again?'`；`showing=1 dismissing=0 timed_out=0` |
| `ok` | 08:10:05→08:10:40 | 13 s | `DoAction(0)` on `button OK` | `applied: DoAction(0) -> true`（`act_rc=0`）→ `dismissing`=2（L140,141）→ **+13 s** 第二次 `making`(L142)/`showing`(L148)；`showing=2 making=2 dismissing=2 timed_out=0` |
| `cancel` | 08:10:44→08:11:47 | 12 s | `DoAction(0)` on `button Cancel` | `DoAction(0) -> true` → `dismissing`=2（L140,141）→ `showing=1`（等满 40 s）`timed_out=0` |
| `close` | 08:11:51→08:12:58 | 17 s | `DoAction(0)` on `window asafonov.org`（= `window.close`） | `DoAction(0) -> true` → `dismissing`=**1**（L140）→ `showing=1`、**`timed_out=0`**（act 后等满 40 s；距 `showing` 45 s > 30 s 超时窗） |

四臂异常计数全 0：`NoSuchMethodError` / `JNI DETECTED ERROR` / `Fatal signal` / `SIGABRT` / `SIGSEGV`。
四臂 `meta` 内 `jar_sha_at_run=0312a976…`、`apk_sha_at_run=fe705a15…`。

### 2.4 判据链（为什么这几条读数等于「闭环」）

代码路径（`/tmp/atl-rework-20261226/base` 同源树）：
- `Dialog.dismiss()`（`Dialog.java:143-157`）：打 `dismissing the Dialog` → `postDelayed(10 ms)` → `nativeClose()` +
  `if (onDismissListener != null) onDismissListener.onDismiss(Dialog.this)`。
- `AlertDialog.setButton` 的包装（`AlertDialog.java:40-47`）：`listener.onClick(...)` **然后** `dismiss()`。
  `dismiss()` 里的 `nativeClose` → `gtk_window_close` → `Dialog` 的 `close-request` 处理器（`android_app_Dialog.c`）
  → `DialogInterface.dismiss()` 再来一次 ⇒ **点击臂出现 2 条 `dismissing`**；**`window.close` 臂只有 1 条**（窗口已在
  closing，不再触发第二次 close-request）—— 与主机 x86 / 真机四臂逐项一致。
- `WebView.internalScriptDialog`（`WebView.java:72-79`）：`onJsConfirm` 返回 true 后 `awaitScriptDialogResult(result)`
  → `native_waitScriptDialog(waitId, SCRIPT_DIALOG_TIMEOUT_MS=30000)`；**只有** `isHandled()` 才不打印
  `ATL script dialog: timed out waiting for the JsResult to be handled`（`WebView.java:101-128`）；之后
  `return result.isConfirmed() ? "1" : "0"`。
- `JsResult`（`JsResult.java`）：`confirm()/cancel()` **first-wins**（`handled` 置位后忽略后续调用）。

⇒ 判据：
1. **`ok` 臂**：`DoAction` 点 `OK` → 按钮 `onClick` → `result.confirm()` → `dismiss()`（dismissing×2）→
   JS `confirm()` 得 `"1"` → `location.reload()` → 游戏重开、再次撞车弹窗（+13 s 第二次 `making`/`showing`）。
   **#!379 的真支闭合。**
2. **`cancel` 臂**：点 `Cancel` → `result.cancel()` → `dismiss()`（dismissing×2）→ JS 得 `"0"` → 不 reload；
   且 `timed_out=0` ⇒ 是「被解开」而不是「30 s 超时」。**!379 的假支闭合。**
3. **`close` 臂**：`window.close`（**不点任何按钮**）→ `Dialog` 的 `close-request` → `dismiss()`（dismissing×1）→
   10 ms 后 `onDismissListener.onDismiss` → `result.cancel()` → JS 得 `"0"` → `timed_out=0`。
   该臂**没有任何按钮 onClick 参与**，唯一能把 `JsResult` 置 `handled` 的调用点就是 `Builder.setOnDismissListener`
   装上去的那个 listener（`MyWebChromeClient.java:63-68`）⇒ **!383 的 listener 被回调**（并且它拿到的不是 null）。
   反证：若 `Builder.setOnDismissListener` 没转发（12-22 前的前缀），该臂会在 30 s 后打 `timed out…` 且
   按钮路径在更早处就 `NoSuchMethodError` 崩（`device/reports/device-tests-atl-gtk-misc-20261226.md` §2.2 有 stock
   先在 `showing the Dialog` 之前抛 `NoSuchMethodError`/SIGABRT 的实测）。

## 3. 恢复与清理（收尾）

- `device-restore-stock.sh`（08:13Z）：`cp -a /root/atl-backup-20261226-d4/api-impl.jar $JAR` → 两侧 sha 均
  `f5f765df9c46a773ca70b9cdc6253c6f2540b6b0724ab040d45bc965b6ad8057`（1260625 B，12月22日 12:37，`1000:1000` 644），
  `restore_sha_ok=yes` → 删 `/root/atl-backup-20261226-d4` 与本批 `/tmp` 文件
  （`/tmp/atl-run-{probe,ok,cancel,close}`、`/tmp/atl-{rt,home,tmp,appdata}`、`/tmp/atspi-atl.py`、
  `/tmp/device-run-atl-click.sh`、`/tmp/device-install-rework.sh`、`/tmp/probe-step0.sh`、`/tmp/api-impl-rework.jar`）。
- 最终只读复核（08:14:26Z）：`jar_sha=f5f765df…`（stock）、`weston_n=0 atl_n=0 wl_n=0`、
  `/root/atl-backup-20261226-d4` 不存在、`/tmp` 无本批残留（`no-batch-tmp-residue`）；`slot_suffix=_b`。
- 宿主侧残留：`vscreen lob-remake`（本批起的 sway）仍在跑（其它 agent 共用 `ncm-ui`/`lob-render`，未动它们）；
  x86 运行产物在 `device/out/atl-dialog-click-closure-20261226/`（git-ignored）。设备侧无持久状态。

## 4. 未证实 / 边界

1. **点击后顺带触发的 dismiss 与 listener 回调仍不可区分**：`JsResult` first-wins 下，点 OK 后 listener 的
   `cancel()` 被 `onClick` 的 `confirm()` 抢先，点 Cancel 后两者一致 ⇒ 「点击臂」不能单独证明 listener 被调；
   本次用 `window.close` 臂补上了这条（behavioural proof）。若还要「逐调用点 println」级别的直接读数，需再打一枚
   instrumented probe jar（计划 §4.4，本次未做，非必需）。
2. **AT-SPI `Click` 动作为真机实测可用**（`gtk4 4.24.1` 的 `GtkButton` a11y action 名是 `Click`；上一版计划里
   「未证实」项已清）。仓内 `atspi-probe.py --apply` 白名单仍只放 phosh ⇒ 本次走 `/tmp` 侧裁剪脚本，
   **没有**放宽仓内白名单；以后要常态化对第三方 app 做 a11y 动作需另立项（本任务未作决定）。
3. **`close` 臂的 `window.close` 不是用户手势的按键**（是 AT-SPI 的窗口关闭动作）。它命中的是 ATL 自己的
   `Dialog` `close-request` 处理器，与 GtkWindow 被合成器/用户关掉走同一路径；`dismiss()` 里 10 ms 后的
   `onDismissListener.onDismiss` 是这条路径唯一可观测的副作用。
4. **VNC 后端（R2）**设备上确认存在（`vnc-backend.so`），本次未起；`weston --backend=vnc` 的端口/TLS 默认值仍无读数。
5. **QEMU**：该面没有可复用 QEMU 目标（§1 末），本次主机可行性用 x86 同源前缀 + XTEST 真点击；arm64 的输入通道
   是设备侧 AT-SPI（非 QEMU 验证）。`!383`/`!379` 的结论**不依赖**主机 x86 读数，主机读数只做判据签名对照。
6. `!383` 的 dex 等价性（vs stock 只差 13→6 code units）沿用 12-26 报告 §2.1（本次 jar 同 sha `0312a976…`，未重测）。
7. 设备上 `/tmp` 有别的批次的文件（`.wake-screen-probe.png`、`droidloom-backup-*`），不属本批，未动。

## 5. 证据清单（`device/reports/artifacts/atl-dialog-click-closure-20261226/`）

| 文件 | 内容 |
|---|---|
| `probe-step0.sh` | 设备只读探针（weston 模块/工具/现态 jar/bus/屏/APK） |
| `device-install-rework.sh` `device-restore-stock.sh` | rework 安装（含备份）/ 恢复 stock + 清理 |
| `device-run-atl-click.sh` | 设备侧四臂运行脚本（POSIX sh，`<tag>` = probe/ok/cancel/close） |
| `atspi-atl.py` | /tmp 侧 a11y `list`/`act`（`atspi-probe.py` 同协议裁剪版，无 phosh 白名单） |
| `transcript-{probe,ok,cancel,close,restore}.txt` | 四次上机 + 恢复的完整 ssh 输出（含 meta/marker/关键行/a11y 树） |
| `device-runs/atl-run-{probe,ok,cancel,close}/` | 设备侧 `/tmp/atl-run-*` 原样拷回：`atl.log`/`weston.log`/`meta`/`a11y-{list,actions,asafonov}.txt`/`act.txt` |
| `x86-click-probe.sh` `x86-diag.sh` `x86-diag2.sh` | 主机 x86 点击探针与坐标/通道诊断脚本 |
| `x86-host/{snap,ok,cancel}/` | x86 三臂 `summary.txt`/`atl-clean.log`/`windows.txt`/`click.txt`/`second.txt`；`snap/shots/dialog.png`+`dialog-crop.png` |

入库口径：按 `.gitignore` 的 `reports/artifacts` 块，`.txt`/`.sh`/`.png` 入库，**`.log` 不入库**
（`device-runs/*/*.log` 按磁盘上原样保留；全部判据读数已在 `transcript-*.txt` 与 `a11y-*.txt` 里，要入库日志需
`git add -f`，本批**未**暂存任何文件）。

## 6. 复现命令（摘要）

```sh
EV=device/reports/artifacts/atl-dialog-click-closure-20261226
# 主机侧（先做）
bash $EV/x86-click-probe.sh snap ; bash $EV/x86-click-probe.sh ok ; bash $EV/x86-click-probe.sh cancel
# 设备侧（每步都在 device-lock 里；timeout -k 包住）
timeout -k 5 120 device/scripts/device-lock.sh -w 300 scp -q $EV/probe-step0.sh root@192.168.7.1:/tmp/
timeout -k 5 120 device/scripts/device-lock.sh -w 300 ssh root@192.168.7.1 'sh /tmp/probe-step0.sh'
timeout -k 5  90 device/scripts/device-lock.sh -w 300 scp -q /tmp/mr383-merged/api-impl-rework.jar root@192.168.7.1:/tmp/api-impl-rework.jar
timeout -k 5  90 device/scripts/device-lock.sh -w 300 scp -q $EV/device-install-rework.sh root@192.168.7.1:/tmp/
timeout -k 5 120 device/scripts/device-lock.sh -w 300 ssh root@192.168.7.1 'sh /tmp/device-install-rework.sh'
timeout -k 5  90 device/scripts/device-lock.sh -w 300 scp -q $EV/atspi-atl.py $EV/device-run-atl-click.sh root@192.168.7.1:/tmp/
for t in probe ok cancel close; do
  timeout -k 5 290 device/scripts/device-lock.sh -w 300 ssh root@192.168.7.1 "sh /tmp/device-run-atl-click.sh $t"
done
timeout -k 5  90 device/scripts/device-lock.sh -w 300 scp -q $EV/device-restore-stock.sh root@192.168.7.1:/tmp/
timeout -k 5 120 device/scripts/device-lock.sh -w 300 ssh root@192.168.7.1 'sh /tmp/device-restore-stock.sh; rm -f /tmp/device-restore-stock.sh'
```
