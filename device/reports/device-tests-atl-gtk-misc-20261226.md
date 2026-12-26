# ATL !383 / GTK !10837 / droid-juicer !46 真机测试与可测性核对（2026-12-26）

任务 `t-20261226-4ada4a`（接续 503 中断的上一轮；上一轮已装 rework jar 但未恢复/未写报告）。
设备：TB322FC/elden，Linux 槽 `_b`，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，Debian forky/sid。
证据目录：`device/reports/artifacts/device-tests-atl-gtk-misc-20261226/`（下文相对该目录）。
**零分区/GPT/boot/固件写入；零设备编译；零外发；未改 `atl/drafts/` `phosh/gtk/drafts/` 草稿与待发命令。**

## 0. 数字结论（一页内）

| 路线 | 结论 | 关键读数 |
|---|---|---|
| **ATL !383**（rework jar，删 `System.out.println`，`AlertDialog.Builder.setOnDismissListener`） | **真机 PASS（弹窗路径 + 无异常）；listener 被 dismiss 触发未证实** | rework 跑：`onJsConfirm`=1 → `AlertDialog.Builder setMessage`=1 → `setPositiveButton`=1 → `setNegativeButton`=1 → **`showing the Dialog`=1** → `- onCreate - Dialog!`=1 → `timed out waiting for the JsResult`=1；`setOnDismissListener` 字样=**0**；`NoSuchMethodError`=**0** / `JNI DETECTED ERROR`=**0** / `Fatal signal`=**0** / `SIGABRT`=**0** / `SIGSEGV`=**0**；`atl_rc=124`（110 s 外层 timeout）。同机 stock 对照 1 次：同路径 + `setOnDismissListener called`=1。 |
| **GTK !10837**（`gtk/deprecated/gtkentrycompletion.c` 弹窗行高稳定） | **未上机 / 未证实** | 设备系统 GTK `4.24.1+ds-1`（`libgtk-4-1`，`libgtk-4.so.1.2400.1`，13,880,240 B）被 `phoc`(1)/`phosh`(1) 依赖；无 `libgtk-4-dev`（`/usr/include/gtk-4.0` 不存在，`pkg-config --exists gtk4` rc=1）、无 `gtk4-demo`/`gtk4-widget-factory` 等测试程序；rework 本机也没链接出 `libgtk-4.so`（fontconfig 2.17.1 挡 pango）→ 无安全可上机的替换件与复现程序。 |
| **droid-juicer !46**（`configs/lenovo,elden.toml`） | **未上机 / 未证实** | 设备**没有** droid-juicer：`command -v droid-juicer` 空、`/usr/bin/droid-juicer` 不存在、`dpkg-query` 无包、`/usr/share/droid-juicer/` 不存在、`systemctl show droid-juicer.service` → `LoadState=masked`/`UnitFileState=masked`（`/etc/systemd/system/droid-juicer.service -> /dev/null`）、`droid_juicer_proc=0` ⇒ **无可执行面**，无法在不装包的前提下做抽取。 |
| **设备恢复** | **已恢复 stock 并读回校验** | `api-impl.jar` sha256 = `f5f765df9c46a773ca70b9cdc6253c6f2540b6b0724ab040d45bc965b6ad8057`（1,260,625 B，1000:1000，644）＝备份＝12-22 tarball 内同件；`weston_n=0 atl_n=0`；`/tmp` 无 `atl|api-impl|mr383|probe` 残留；`/root/atl-backup-20261226` 已删（最终读数 `14-final-verification.txt` 04:03:26Z）。 |

未证实项（诚实边界）：**①** `Builder.setOnDismissListener` 注册的 listener 在用户点 OK/Cancel 后被回调（dismiss 闭环）未在真机证实 —— headless weston 无输入注入（12-22 报告同结论；点击闭环只在 x86 同源构建上做过）；**②** listener 对象是否真的挂到 `Dialog` 实例上（只能按代码路径 + 无异常到达 `Dialog.show()` 推断）；**③** GTK / droid-juicer 两条路线没有任何运行时读数。

## 1. 接续现场（03:20Z 上游 503 中断后 → 03:54Z 拿到 taskboard 锁）

- 上一子代理留下：`/opt/atl-arm64/.../api-impl.jar` = rework `0312a976…`（未恢复）；`/root/atl-backup-20261226/api-impl.jar` = stock `f5f765df…`；`/tmp/api-impl-rework.jar`、`/tmp/device-run-atl-mr383.sh`、`/tmp/probe-readonly.sh`、`/tmp/atl-run-mr383/`。
- 本轮拿锁后只读查（`04-pickup-state.txt`，03:54:43Z）：`weston_n=0 atl_n=0`（上一轮残余进程已被各自 `timeout` 收掉）；`/tmp` 已无 `atl|api-impl|probe|mr383` 任何残留（`/tmp/atl-run-mr383/` 及上一轮 log 不在，原因未查——非本轮删除；上一轮 atl.log 因此丢失，本条测试全部重跑）；jar=rework 0312a976，backup=stock f5f765df。
- taskboard：`claim t-20261226-4ada4a --ttl 4h --wait 7200` 首次 `lock-busy resource device (1/1)`（`t-20261226-969362` 03:22:19Z 持锁）。按纪律轮询不绕锁（03:37:12–03:54:37Z 轮询 52 次、此前另有 2 次单发 claim；期间 holder 轮换 969362→efa116→f2b53c），03:54:37Z claim 成功（attempt 2/3）。

## 2. ATL !383（rework jar：删 println 后 setOnDismissListener 真机验证）

### 2.1 rework jar 与设备 stock jar 的等价性（保证 A/B 单变量）

本地用 Android SDK `dexdump`（build-tools 36.0.0）对两个 `classes.dex` 做结构对比（`02b-rework-vs-stock-dex-equivalence.txt`）：

| 项 | stock（`f5f765df…`，12-22 arm64 部署件） | rework（`0312a976…`，本轮上机件） |
|---|---|---|
| dex sha256 | `0f4e02b4dcf1b4a25d1cdc909de1571a2aeb3b46e30554ced59578422b305f87` | `b96ef1f1c4d5df510942ce166c8c8960bdb5285102fe3db354e4b61d57cb3156` |
| 类数 | 1704 | 1704 |
| 方法签名（名称+描述符）集合 | 41523 个 | 41523 个，差集 **0 / 0** |
| 代码体（方法 → insns size）集合 | 13010 个 | 13010 个，**仅 1 处差异** |
| `AlertDialog$Builder.setOnDismissListener` 字节码 | 13 code units，含 `sget-object System.out` + `const-string "AlertDialog.Builder setOnDismissListener called"` + `PrintStream.println` | **6 code units**：`iget-object dialog` → `invoke-virtual AlertDialog.setOnDismissListener` → `return-object` |
| dex 内 `"setOnDismissListener called"` 串 | 1 | **0** |
| 方法名 `setOnDismissListener` 是否仍在 | 是 | 是（`Dialog.setOnDismissListener` + `Builder.setOnDismissListener`；dex 串池去重后 1 次） |

⇒ rework jar 与设备 stock 只差「删掉那 3 条 println 指令」，其余 1704 类 / 41523 方法 / 13010 代码体逐项一致（同源构建；stock 是 arm64 rootfs `dx` 产出、rework 是宿主 x86 `dx` 产出，dex 与架构无关，类/方法/代码体集合已对齐）。

### 2.2 真机上机（headless weston，`xuqianhui1001`，APK sha `fe705a15…` 同 12-22）

设备侧脚本：`device-run-atl-mr383-v2.sh`（POSIX sh，`/tmp` 整文件 scp；`HOME/TMPDIR/ANDROID_APP_DATA_DIR` 全在 `/tmp` 新建；ATL 外层 `timeout -k 10 110`，weston `timeout -k 5 160`；**不抢物理屏**；写文件只有 `/tmp` 与待测 jar）。

**rework 臂**（`05-atl-run-rework-mr383.txt`、`06-atl-postrun-state.txt`、`07-atl-rework-mr383-atl.log`、`07b-marker-counts-both-runs.txt`）：
- 运行期 jar sha：`jar_sha_at_run=0312a9769f2e5406fb001e441776d195d999152e3a5201a98b27d746fc8ea503`（meta 内绑定，`03:55:05Z` 起，`03:56:56Z` 止）。
- `atl_rc=124`（110 s timeout 收尾），140 行 log，关键行号：
  `110: - onCreate - yay!` → `119: making an AlertDialog$Builder as we speak, my word!` → `131: at org.asafonov.accelerace.MyWebChromeClient.onJsConfirm(MyWebChromeClient.java:44)` → `134: AlertDialog.Builder setMessage called with: 'Game over. Start again?'` → `136: AlertDialog.Builder setPositiveButton called with text: 'OK'` → `137: AlertDialog.Builder setNegativeButton called with text: 'Cancel'` → **`138: showing the Dialog android.app.AlertDialog@37d0b48`** → `139: - onCreate - Dialog!` → `140: ATL script dialog: timed out waiting for the JsResult to be handled`。
- 计数：`setOnDismissListener`=**0**（rework 已删 println，**不再用自证句**）、`NoSuchMethodError`=0、`JNI DETECTED ERROR`=0、`Fatal signal`=0、`SIGABRT`=0、`SIGSEGV`=0。
- 判据：`showing the Dialog` 出自 ATL `Dialog.java:94`（`Dialog.show()`）；同一 APK/同一运行路径上未修 `Builder.setOnDismissListener` 时的实测（12-22 x86 同源树，`device/out/atl-webview-dialogs-real-apk-20261222/run-real-fixed/.../raw/atl.log:149-150`）是：`setNegativeButton 'Cancel'` 之后、**在 `showing the Dialog` 之前**抛 `NoSuchMethodError: No virtual method setOnDismissListener(...)` 于 `MyWebChromeClient.onJsConfirm(MyWebChromeClient.java:63)` → `JNI DETECTED ERROR` → `Fatal signal 6 (SIGABRT)` rc=134。⇒ rework 臂能走到 `Dialog.show()` + `onCreate - Dialog!` 且全程 0 异常/0 abort，**只能是 App 在第 63 行对 `AlertDialog.Builder.setOnDismissListener` 的调用已解析并正常返回**（`AlertDialog$Builder.class` 的该方法字节码只做 `dialog.setOnDismissListener(listener); return this;`）。

**stock 对照臂**（同机、同脚本、只换回 stock jar：`08-restore-stock.txt`、`09-atl-run-stock-control.txt`、`09b-atl-stock-control-atl.log`）：
- `jar_sha_at_run=f5f765df…`（03:58:45Z 起，04:00:36Z 止），141 行 log，`atl_rc=124`。
- 同路径：`110 onCreate` / `119 making an AlertDialog$Builder` / `131 onJsConfirm(MyWebChromeClient.java:44)` / `134 Builder setMessage` / `136 setPositiveButton 'OK'` / `137 setNegativeButton 'Cancel'` / **`138 AlertDialog.Builder setOnDismissListener called`** / `139 showing the Dialog` / `140 - onCreate - Dialog!` / `141 timed out waiting for the JsResult`。异常计数全 0。
- 作用：证明**在该设备、该 APK、该运行方式下 App 确实在 `setNegativeButton` 与 `show()` 之间调用 `Builder.setOnDismissListener`**（stock 的 println 只是把同一调用点在 log 里显形），从而把 rework 臂的「到达 show 且无异常」绑定到「该方法被调用且返回」。

### 2.3 判定

- **PASS（rework jar 下弹窗路径打通、无 NoSuchMethodError/abort）**：符合 !383 rework 描述里「本树未在真机验证」的缺口补测。
- **未证实**：dismiss 后 listener 回调（需在对话框窗口点 OK/Cancel；headless weston 无输入注入协议，12-22 x86 用 xdotool 的点击闭环不能当 arm64 真机读数）；`Builder.setOnDismissListener` 之后 `Dialog` 内部 `mDismissListener` 字段是否被正确赋值只由「`Dialog.setOnDismissListener` 既有实现 + 无异常到达 `show()`」推断，无独立运行时读数。

## 3. GTK !10837（设备侧只读可测性）

读数（`11-probe-gtk-dj.txt`、`12-probe-partlabels.txt`）：
- 包：`libgtk-4-1 4.24.1+ds-1`、`libgtk-4-common 4.24.1+ds-1`、`gir1.2-gtk-4.0 4.24.1+ds-1`、`libadwaita-1-0 1.10.0-2`；`libgtk-4-dev`/`gtk-4-examples` 未装。
- 库：`/usr/lib/aarch64-linux-gnu/libgtk-4.so.1 -> libgtk-4.so.1.2400.1`（13,880,240 B，2026-10-04）；导出 `gtk_entry_completion_*` 符号 **25** 个；`gtk_tree_view_column_cell_get_size` 导出 1；`_gtk_entry_completion_resize_popup` 不导出（内部符号，`nm -D` 0 命中——与 MR 改动落在内部函数一致）。
- 复现/构建面：`/usr/include/gtk-4.0` 不存在；`pkg-config --exists gtk4` **rc=1**；`gtk4-demo`/`gtk4-demo-application`/`gtk4-widget-factory`/`gtk4-builder-tool`/`gtk4-encode-symbolic-svg` 全 **absent**；`/usr/bin` 下只有 `gtk4-update-icon-cache`/`gtk-update-icon-cache`。
- 系统依赖：`phoc_n=1 phosh_n=1`（桌面合成器/壳跑在系统 GTK 上）；`toybox` 无（不相关）。
- 本机（宿主）rework 状态（`phosh/gtk/gtk-10837/reports/gtk-10837-rework-20261226.md` §3）：目标文件可编，但 `libgtk-4.so` 链接被环境 fontconfig 2.17.1（subproject pango 需 ≥2.19）挡住 ⇒ **没有任何已构建的 patched `libgtk-4.so`** 可部署。

结论：**未上机 / 未证实**。原因按优先级：① 没有 patched `libgtk-4.so` 可部署（宿主链接被环境挡）；② 设备无 GTK dev 头/pkg-config/测试程序，无法在设备上构建「>10 匹配项 → 测弹窗行高抖动」的复现程序（且设备侧编译被纪律禁止）；③ 换系统 `libgtk-4.so.1` 会影响正在跑的 `phoc`/`phosh`，属核心库替换，不在本任务低风险范围。该 MR 的「25 px 稳定行高」行为真机/宿主运行时复现仍是**未证实**缺口（改动的上游数值口径也未获维护者确认）。

## 4. droid-juicer !46（设备侧只读可测性）

读数（`11-probe-gtk-dj.txt`、`12-probe-partlabels.txt`、`13-probe-dj-outputs-tmpclean.txt`）：
- 可执行面：`command -v droid-juicer` 空；`/usr/bin/droid-juicer` 不存在；`dpkg-query ... droid-juicer` 无包；`find /usr /opt /usr/local /etc -maxdepth 4 -iname '*droid-juicer*'` 只命中 masked unit 本身；`/usr/share/droid-juicer/`（配置文件目录）**不存在**；`systemctl show` → `LoadState=masked UnitFileState=masked ActiveState=inactive FragmentPath=/etc/systemd/system/droid-juicer.service`，`ls -la` 为 `-> /dev/null`；`droid_juicer_proc=0`。⇒ **设备上没有 droid-juicer 二进制/配置/unit，无安全可测的可执行面**。
- 抽取来源面（只读，仅记录 `!46` 配置所需分区是否存在）：
  - by-partlabel：`modem_a -> ../../sde6`、`modem_b -> ../../sde39`、`bluetooth_a -> ../../sde7`、`bluetooth_b -> ../../sde40`、`persist -> ../../sda6`、`super -> ../../sda10`、`userdata -> ../../sda16`；**没有 `vendor_a`/`vendor_b`**（`vendor` 是 `super` 内动态分区：`lsblk` 见 `loop3 ext4 LABEL vendor`；配置里 `dynpart = "super"` 正好对应）；`modem/bluetooth` 均未挂载（`/proc/mounts` 无相关行）。
  - 目标产物目录（`!46` 抽取目标，已由板级固件包提供，均在位，只读 `ls`）：`/usr/lib/firmware/ath12k/PEACH/hw2.0/{amss.bin,aux_ucode.bin,board-2.bin,board.bin,m3.bin,qdss_trace_config.bin,regdb.bin,tmel.bin}`；`/usr/lib/firmware/qcom/sm8750/gen80000_{zap.mbn,gmu.bin,sqe.fw,aqe.fw}`；`/usr/lib/firmware/novatek_ts_csot_3k_fw.bin`；`/usr/lib/firmware/awinic/y700-gen4-speakers.bin`；`/usr/lib/firmware/qcom/vpu/vpu35_p4.mbn`；`/usr/lib/firmware/qca/{brhbtfw20.tlv,brhbtnv20.bin,brhperifw20.tlv,brhperinv20.bin,tmel_peach_20.elf}`；`/usr/share/qcom/sm8750/LENOVO/TB322FC/sensors/{sns_reg.conf,config/,registry/}`。
  - 说明：虽然分区与目标准备面在，但设备上无 droid-juicer 可执行件、且 unit 被 mask；装包/解 mask 属额外写操作且不属本任务范围 ⇒ 不改设备，记 **未上机 / 未证实**。「`!46` 配置在真实 droid-juicer 上抽取是否 success」仍无读数。

## 5. 设备恢复验证（收尾）

- 恢复动作：`08-restore-stock.txt`（04:00Z）：`cp -a /root/atl-backup-20261226/api-impl.jar $JAR && chmod 644` → 两侧 `sha256sum` 均 `f5f765df9c46a773ca70b9cdc6253c6f2540b6b0724ab040d45bc965b6ad8057`，`1260625 B 12月22日 12:37`，`1000:1000`。
- 清理（`10-cleanup-final-state.txt`，04:00:57Z）：删 `/tmp/atl-run-mr383v2`、`/tmp/atl-run-mr383stock`、`/tmp/atl-rt`、`/tmp/atl-home`、`/tmp/atl-tmp`、`/tmp/atl-appdata`、`/tmp/device-run-atl-mr383-v2.sh`、`/tmp/device-run-atl-mr383.sh`、`/tmp/api-impl-rework.jar`、`/tmp/probe-readonly.sh`、`/tmp/probe-gtk-dj.sh`、`/root/atl-backup-20261226`（restore 校验通过后删）。
- 最终只读复核（`14-final-verification.txt`，04:03:26Z）：`device-ctl who` = 在线 Linux、active 槽 `_b`；`jar_sha=f5f765df…`（stock）；`weston_n=0 atl_n=0`；`/tmp` 无 `atl|api-impl|mr383|probe` 残留；`/root/atl-backup-20261226` 不存在。
- 最外层 `device/scripts/device-lock.sh -w 7200` 仅包住各条设备命令（每条结束即释放 flock）；taskboard `device:1` 锁在 `done` 时释放。

## 6. 未证实项汇总

1. ATL !383：`setOnDismissListener` 的 listener 在**用户点 OK/Cancel（dismiss）后是否真的被回调** —— 未证实（headless weston 无输入注入）；`Dialog` 内部 `mDismissListener` 赋值只按代码路径+无异常推断，无独立读数。
2. GTK !10837：**完全未上机**（无 patched `libgtk-4.so` 产物、无复现程序、系统核心库不可替换）；「>10 匹配项时弹窗行高 25 px 稳定不再抖动」无运行时读数；上游是否接受该行高口径仍待维护者确认。
3. droid-juicer !46：**完全未上机**（设备无二进制/包/配置目录、unit masked）；配置真实抽取输出未验证；分区/dynpart 与目标路径已只读核对在位。
4. 上一轮 `/tmp/atl-run-mr383/` 在交接前被清掉（非本轮删），上一轮那份 atl.log 不可复得；本轮两份 log 均为本轮新跑。

## 7. 证据清单（`device/reports/artifacts/device-tests-atl-gtk-misc-20261226/`）

| 文件 | 内容 |
|---|---|
| `00-lockstatus.txt` `00-who.txt` `01-probe-readonly.txt` `02-atl-backup-install.txt` `03-*.txt` `probe-readonly.sh` `device-run-atl-mr383.sh` | 上一轮（503 中断前）产物，原样保留 |
| `02b-rework-vs-stock-dex-equivalence.txt` | rework vs stock dex 结构对比 + 两个 `setOnDismissListener` 字节码 |
| `04-pickup-state.txt` | 本轮接续只读现场（jar/rework、backup、ps、/tmp） |
| `05-atl-run-rework-mr383.txt` `06-atl-postrun-state.txt` `07-atl-rework-mr383-atl.log` `07-atl-rework-mr383-weston.log` | rework 臂真机运行与 log |
| `07b-marker-counts-both-runs.txt` | 两臂 marker 计数对照 |
| `08-restore-stock.txt` | 恢复 stock 与 sha 读回 |
| `09-atl-run-stock-control.txt` `09b-atl-stock-control-atl.log` | stock 对照臂运行与 log |
| `10-cleanup-final-state.txt` | 清理与即时复核 |
| `11-probe-gtk-dj.txt` `probe-gtk-dj.sh` | GTK/droid-juicer 只读探针 |
| `12-probe-partlabels.txt` `13-probe-dj-outputs-tmpclean.txt` | 分区/固件目标/清理读数 |
| `14-final-verification.txt` | 收尾最终复核（jar sha / 进程 / /tmp） |
| `device-run-atl-mr383-v2.sh` | 本轮设备侧运行脚本（POSIX sh） |
