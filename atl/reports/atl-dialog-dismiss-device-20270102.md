# ATL !383：arm64 真机独立计数按钮与关闭回调（2027-01-02）

**arm64 来源观测 1 窗、3 个独立实例：按钮 2/2 在原生关闭内重入，无按钮 1/1 仅一次关闭回调。** [三臂实录](#arm64-三臂实录)中 OK、Cancel 都是两个请求各派发一次，不是同一请求派发两次。三臂恰好一次为 **1/3**；重复未解，!383 保持 Draft。[宿主候选](#宿主候选与后继关闭反例)在同实例第二次关闭时仍可见，不进入设备验证。

## 首窗：不插桩的独立计数

**1 窗、2 个独立弹窗，按钮回调各 1 次，关闭回调各 2 次。** 两臂均先 `onClick` 后 `onDismiss`，所有回调对象与该臂 `create()` 返回的实例相同。准确一次的判据 **0/2**。这回答了[旧补报核查 §3](atl-dialog-click-closure-gap-20261229.md#3-不确定性与必须保留的边界不得写过头)不能从 `JsResult` 推断的问题，但不能说行为正常，也不能把本次的次数补写成旧应用的实读。

| 应用内 `performClick()` | 点击 | 方法返回 | 随后同实例关闭 | 1.5 s 后计数（点击，关闭） |
|---|---|---|---|---|
| [OK](artifacts/atl-dialog-dismiss-device-20270102/events.txt#L4-L9) | `-1` ×1 | true | 1 → 2 | 1,2 |
| [Cancel](artifacts/atl-dialog-dismiss-device-20270102/events.txt#L10-L15) | `-2` ×1 | true | 1 → 2 | 1,2 |

[独立探针](../api-impl/probes/dismiss-383/Probe.java)在主线程为每个弹窗创建独立的两个 listener 接口实现与计数器，经 Builder 设置按钮和 `setOnDismissListener`。应用自己只调用一次该臂 `getButton(which).performClick()`，不调用 `dismiss()`。第二臂另建实例，末标后再等 1 s，停子进程再取事件。没有触摸、AT-SPI、WebView、网络请求或业务应用。两臂属于同一次应用启动；没有测出窗口之外的次数或字段赋值指令。

[旧 D4 代码链](atl-dialog-click-closure-20261226.md#L93-L100)可解释这个现象：`AlertDialog.setButton` 调 `onClick` 后 `dismiss`，后者延迟 10 ms 调 `nativeClose` 再通知 listener；`gtk_window_close` 的 `close-request` 又可以调 `DialogInterface.dismiss`。旧 D4 每个按钮两条 `dismissing`，只数到了方法入口。本次有独立的应用回调和共 4 个方法入口，未打 JNI 栈或做归因对照；不能据此认定重复由 !383 的转发引入。

## 执行和恢复

- `t-20270102-2b2574` 承接无锁原卡 `t-20261226-c48902` 的一次窗口。01:09:32–44 UTC [同批 B01](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/B01/identity.tsv) IMAGE/SLIM 经[全链对照](../../device/scripts/qemu-full-chain-smoke.sh) J1–4 4/4，执行前复核两份 SHA。不是生产同核证明，判不了 arm64 用户态回调。
- 01:49:42.521–01:49:53.948 UTC，板锁 `device:1`，`dev-lease run elden:atl383 -s y700 --mode critical --ttl 10m`，桥锁 fd 9 为独占写锁，路径与仓库一致，别名与 SSH 目标同机；首条 [who](../../device/scripts/device-ctl#L920) 为 TB322FC/elden Linux `_b`，DT、UTS、根源与[生产基线](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/D00/window-baseline.tsv)核对。另核前台程序、资源与私有目录归属。
- 只在设备 `/tmp` 本轮新建目录用 [put](../../device/scripts/device-ctl#L1126) 逐件核上传与落位。沿用 [D4 rework](atl-dialog-click-closure-20261226.md#L66-L72) `api-impl.jar`（`0312a9769f2e5406fb001e441776d195d999152e3a5201a98b27d746fc8ea503`），[无权限 APK](../api-impl/probes/dismiss-383/AndroidManifest.xml) 3488 B（`041a0220d6b8bd9b34f5456ea8d8f85ad8e6bd6f73d97b96b9aaa61abbfd0f37`）。[stage](../api-impl/probes/dismiss-383/stage.sh) 校 boot 与摘要，链接现有 framework、辅助 jar 和 native 库；按唯一 phoc 的实际 UID 核 socket 属主，降权、清环境，独立 HOME、运行目录和会话总线。[无头 Weston](../api-impl/probes/dismiss-383/headless.sh) 使用私有 socket，`RUN_FROM_BUILDDIR=1` 按启动器约定从当前目录加载测试 jar。未安装 APK、替换在役件、接入真实桌面或重启。
- `stage_rc=0` 是探针取数结束，不是次数合格。[回执末行](artifacts/atl-dialog-dismiss-device-20270102/events.txt#L17)指定 fatal 模式命中 0；宽泛诊断匹配 9 行，未保留原文，归属未证实。另一路 stderr 中私有总线的 portal GTK 后端 `cannot open display` 11 行，不能声称无警告，也不能将两个流逐行对应。未重发。
- 运行前、停止子进程后、清理后 3 份快照逐字一致：同 boot、槽、UTS、根、stock jar `f5f765df9c46a773ca70b9cdc6253c6f2540b6b0724ab040d45bc965b6ad8057`；Weston/ATL/Phoc/Phosh 数量 0/0/1/1，后两者 PID 不变。凭同 boot、非软链、root 属主及原设备号/inode 清理私有目录，核路径消失。仅无头夹具记[屏幕收尾](../../device/scripts/fixture-screen-teardown.sh) `na`，3 次另实读 DSI/背光 **Off/4**。恢复码 0，`leased=0 free=1 queue=0`。不推断全系统无其他进程变化。

## 离线核对与原卡余项

仓根运行[回执检查](../api-impl/probes/dismiss-383/check-events.py)，本次实录普通与优化模式均须返回 **10**（重复），而非 0（每臂恰好一次）。缺行、异实例、顺序错误、尾部多事件或 fatal 等不能作有效次数判定。只核本探针的回调流，不签设备身份、诊断或恢复。

```sh
python3 -IB atl/api-impl/probes/dismiss-383/check-events.py atl/reports/artifacts/atl-dialog-dismiss-device-20270102/events.txt
```

[构建脚本](../api-impl/probes/dismiss-383/build.sh)需 `ANDROID_SDK_ROOT`、android-35 和 build-tools 36.0.0，参数为不存在的输出目录；重建另核摘要。按[踩坑 #981](../pitfalls/sessions/981-dismiss-callback.md)保留原卡；首窗不能判别重复来源，故另审下文三臂观测，不为补报原样再点。

## 三臂来源观测

**最终版独立构建 2 次，各跑 1 个 x86_64 宿主进程，回执逐字相同。** 按钮 4/4 见同一实例在第 1 次 `nativeClose` 返回前再次进入 `dismiss`，两个请求各派发一次；无按钮 2/2 只派发一次。每窗 [55 行回执](artifacts/atl-dialog-dismiss-trace-20270102/host-x86.txt)的检查结果都是 **10**。这是宿主分母，与[后续真机窗口](#arm64-三臂实录)分开记。

| [观测 APK](../api-impl/probes/dismiss-383/trace/Probe.java) 一次动作 | 直接请求 → 关闭回入 | 派发请求号 → 同实例回调序号 | 末计数（点击，关闭） |
|---|---|---|---|
| [OK](artifacts/atl-dialog-dismiss-trace-20270102/host-x86.txt#L1-L20) | 按钮 `1` → `2 parent=1` | 1→1、2→2 | 1,2 |
| [Cancel](artifacts/atl-dialog-dismiss-trace-20270102/host-x86.txt#L21-L40) | 按钮 `1` → `2 parent=1` | 1→1、2→2 | 1,2 |
| [不装按钮，调用 `hide()`](artifacts/atl-dialog-dismiss-trace-20270102/host-x86.txt#L41-L54) | `nativeClose` 入口 `0` → `1 parent=0` | 1→1 | 0,1 |

该版 `Dialog.hide()`（L212–215）只调用 `nativeClose`，自己既不调 `dismiss` 也不通知 listener。因此第三臂检验不经过按钮的原生关闭路径，**不是**直接调 `dismiss()`，也不等同于 [D4 的 AT-SPI `window.close`](atl-dialog-click-closure-20261226.md#L87-L100) 或手势。三臂均核动作前可见、1.5 s 后不可见和应用引用相等，末标再等 1 s，停进程后取全流。未改 10 ms 延迟、监听器转发或 GTK 行为；插桩和刷新输出可能影响时序。

### 怎么区分

- [观测差异](../api-impl/probes/dismiss-383/trace/observe.patch)只改两份 Java 副本。`T383 实例号 事件序号 事件` 从主线程按构造顺序分实例，逐实例连续编号；每次 `dismiss` 另取请求号，捕获到对应的延迟任务，跨 `native-enter/leave` 和 `dispatch/dispatched` 对账。`parent=-1` 是不在本实例 `nativeClose` 内的入口；在此状态再来一次是 `direct-repeat`，不能记作重入。
- 同树 `android_app_Dialog.c` L60 注册 `close-request`，L86–91 调 `gtk_window_close`，L11–16 在调用 `DialogInterface.dismiss` 前打印 `on_close_request`。`stdbuf -o0` 保持 C 输出顺序。该行自身**没有实例号**；只在单窗串行、同实例 `native-enter N` 与 `native-leave N` 之间，且紧接 `dismiss M parent=N` 时记 `N→M`。单行、错位、丢失不判重入。每个延迟任务均核派发与应用回调；同请求多次派发是 `dispatch-repeat`，一次派发内多次回调是 `callback-repeat`。
- [检查器](../api-impl/probes/dismiss-383/trace/check.py)的 0 只表示三臂各收到一次；10 表示完整流有重复；1 表示证据不足，不能签收。漏行、异实例、顺序错、末标后事件、汇总不符或 fatal 均拒收。[回归](../api-impl/probes/dismiss-383/trace/test.py)普通和 `-O` 各 5 组，逐删 55 行、逐改 51 个实例字段和 7 个回调引用判据；单次与三类直接重复是**合成对照**，不作运行证据。原检查器和原回执未改，仍返回 10。

### 同版核对、复算与回退

[构建脚本](../api-impl/probes/dismiss-383/trace/build.sh)先核 D4 合并树快照 `mr383-merged` 的原 jar、`rework-hax.jar`、两份 Java 与 JNI C 源和两份工具 jar 摘要。`javac 25.0.5.1` 重编 `Dialog` 和 `AlertDialog` 的 **7/7** 个 class 与 hax 逐字一致，`dx` 再生 dex 与原 `0312a976…` 内 `classes.dex` 逐字一致（`b96ef1f1…`），不是凭 MR 分支名认同版。改一字节或复用输出目录均拒绝构建。仅向新目录的 jar 副本换入观测 dex，112 项仅 `classes.dex` 内容改变，反向补丁后两份源码 `cmp` 一致。两次重建配对件：

| 件 | 字节 | SHA-256 |
|---|---:|---|
| `api-impl.jar` | 1206468 | `83d1be9c42496dceaf232f5e713829328491640a9be080e6a203acdc95adc61f` |
| `probe.apk` | 3486 | `f64c2f9eb1e7bced9012c09b5eb1b83ca9062e80fb0de17e277fa835df87f68b` |

[宿主运行器](../api-impl/probes/dismiss-383/trace/run-x86.sh)用 `prefix-fixed`、私有 Xvfb/总线/HOME，不安装。启动器 `3570242b…`，`libtranslation_layer_main.so` `1634600a…` 与本地 `tree/build` 产物一致，该树 C 文件同摘要 `ad253db3…`；宿主阶段未核 arm64 动态库。首轮预演靠 12 s 超时停止（124），改为等末标后另留 1 s；脚本预演时总线服务在 stdout 加了一行 `SpiRegistry`，检查器拒收；现将服务输出另存 `session.log`，只对 ATL 日志用[收集器](../api-impl/probes/dismiss-383/trace/collect.awk)。最终窗各 `fatal=0 diagnostics=14`，含 ART 镜像回退、GTK/GDK 和包解析诊断，不表示无异常。

仓根可直接回放；后半段需原构建快照、宿主前缀、SDK 35/build-tools 36.0.0，不具备时不要以别版代替：

```sh
p=atl/api-impl/probes/dismiss-383/trace
python3 -IB "$p/test.py" && python3 -IOB "$p/test.py"
rc=0; python3 -IB "$p/check.py" atl/reports/artifacts/atl-dialog-dismiss-trace-20270102/host-x86.txt || rc=$?
test "$rc" = 10

# 仅宿主重建：本次 MERGED=/tmp/mr383-merged，ATL_PREFIX=/tmp/atlwork/prefix-fixed
(
    set -eu
    : "${MERGED:?}" "${ATL_PREFIX:?}" "${ANDROID_SDK_ROOT:?}"
    out=$(mktemp -d "$p/.verify.XXXXXXXX")
    trap 'rm -rf -- "$out"' EXIT
    bash "$p/build.sh" "$MERGED" "$ATL_PREFIX/lib/x86_64-linux-gnu/java" "$out/build"
    bash "$p/run-x86.sh" "$ATL_PREFIX" "$out/build" >"$out/events"
    rc=0; python3 -IB "$p/check.py" "$out/events" || rc=$?; test "$rc" = 10
)
```

### 派前复核（13:28 CST）

父审 `2b5072ab27`（`t-20270102-8c69c6`）：另建一次干净宿主副本，原 7 个 class 和 dex 回比相等，观测 jar、APK 两个摘要均与表中相同。Xvfb 复跑 1 窗，55 行与归档逐字相同；普通、优化各 5 组回归，原 arm64 与新宿主检查器均返回 10。此窗只验可复现性，不并入作者两窗或真机分母。独立夹具副本正反套、`dash -n`、ShellCheck 与还原比对均通过，私有构建与检查目录已清。13:28:19–32 CST 复用上文 B01 路径，两件摘要前后均符，[全链](../../device/scripts/qemu-full-chain-smoke.sh) J1–4 4/4，仅作安全对照，arm64 库标记、事件顺序及撤场由下文真机窗口另核。

[夹具差异](../api-impl/probes/dismiss-383/trace/fixture.patch)在原 `stage.sh`、`headless.sh` 的独立副本上 `patch -F0 -p1`，另带 `collect.awk`。固定新 jar/APK，stage 参数依次为 boot ID、APK 摘要、headless 摘要、收集器摘要；哈希回执走 stderr，降权后 fd 3 单送事件。派前只做正反应用、`dash -n`、ShellCheck、反向 `cmp` 和宿主私有总线 fd 3 分流对照，不计真机样本。

## arm64 三臂实录

**来源链完整 3/3，应用收到 5 次关闭回调。** `t-20270102-f4e8e8` 只用下列一窗，三臂串行。按[判据](#怎么区分)逐实例对账：

| 动作 | 同实例请求与同步原生标记 | 派发请求号 → 回调序号 | 点击，关闭 |
|---|---|---|---|
| [OK](artifacts/atl-dialog-dismiss-trace-20270102/arm64.txt#L1-L20) `performClick()` ×1 | `1 parent=-1`；在 1 内 `on_close_request` 紧接 `2 parent=1` | 1→1，2→2 | 1，2 |
| [Cancel](artifacts/atl-dialog-dismiss-trace-20270102/arm64.txt#L21-L40) `performClick()` ×1 | `1 parent=-1`；在 1 内 `on_close_request` 紧接 `2 parent=1` | 1→1，2→2 | 1，2 |
| [无按钮](artifacts/atl-dialog-dismiss-trace-20270102/arm64.txt#L41-L54) `hide()` ×1 | 在 0 内 `on_close_request` 紧接 `1 parent=0`；0 本身不派发 | 1→1 | 0，1 |

两次按钮点击都先收到一次 `onClick`。请求 1 的 `native-leave` 之前已经进入第二次 `dismiss`，随后两个请求分别派发并各收到一次 `same=true` 回调。各臂动作前可见，1.5 s 后不可见。这里能区分的是**本窗**的重入来源；没有未加 !383 的对照，也不能倒推首窗或旧应用的调用栈。C 标记本身仍不带实例号，插桩和刷流可能改变时序。不是用户手势、AT-SPI 或修复验收。

- **准入与用时**：45 min 预算，05:31 UTC 开工，05:38 首报。复核[派前全链对照](#派前复核1328-cst)的 B01 IMAGE/SLIM 摘要 2/2，未另算 QEMU 样本。SDK 35 / build-tools 36.0.0 新目录重建，原 7 个 class 与 dex 回比相等，观测件与上表两份全摘要一致。私有夹具副本零模糊套、审差、反套比对、语法和 ShellCheck 通过。撤场由宿主独立执行，离线模拟确认拒收不一致的读回，检查命令不匹配自身。05:46:48.815–05:47:05.384 UTC [单次 critical 窗](artifacts/atl-dialog-dismiss-trace-20270102/arm64-window.txt#L4-L20)，不等待、不补发；租约 600 s，宿主设备命令预算 360 s，降权会话 / Weston / ATL 各限 52 / 46 / 35 s。
- **同机与隔离**：板锁 `device:1`，`elden:atl383-trace` 首尾核 pin 与默认桥锁 fd 9 独占、别名与 SSH 目标一致。首条 [who](../../device/scripts/device-ctl#L920) 隔离 adb、禁 fastboot 回退。对上生产 DT、UTS、根、槽及 stock，另核资源、桌面 PID 和 socket 属主。先核在役库 ELF64 AArch64、`on_close_request` 字串与 `stdbuf -o0` 映射，再用 [put](../../device/scripts/device-ctl#L1126) 逐件双校验 5/5。只在本次新建的 `/tmp/d383.*` 用上述夹具副本降权，使用独立 HOME、私有会话总线和无头 Weston，未安装、未替换在役件、未接真实桌面。库摘要不等同于从参考 C 源重建的证明。
- **完整性和诊断**：末标后另留 1 s，停子进程再收集。对停止后的 170 行 ATL 日志重算，与 fd 3 [55 行实录](artifacts/atl-dialog-dismiss-trace-20270102/arm64.txt)逐字相同，末标在原日志第 170 行，其后 0 行。与宿主前 54 行相同，末行仅 `diagnostics=9` 而非 14。指定 fatal 0；[9 行宽匹配](artifacts/atl-dialog-dismiss-trace-20270102/arm64-window.txt#L26-L42)按关键词先匹配先计，GTK/GDK/Wayland 6、ART 类 1、包或资源类 2，仅分类不判根因。另一路 stderr 有 GTK portal `cannot open display` 和激活失败各 11 行等，不能与 9 行逐条对应，也不能说无警告。
- **恢复**：[5 份快照](artifacts/atl-dialog-dismiss-trace-20270102/arm64-window.txt#L44-L64)逐字一致，同 boot、`_b`、生产根、stock jar、native 库和启动器，Weston/ATL/Phoc/Phosh 为 0/0/1/1，桌面 UID、PID 不变，实读 Off/4；仅无头夹具记 `na`。两次核对均未见进程以本窗目录或其 `work` 子目录为当前目录，也未见降权 UID 下命令行或环境含本窗路径。同机、同 boot、root 属主、非链接、设备号和 inode 匹配才清，路径消失，恢复码 0，`leased=0 free=1 queue=0`。

仓根离线复核：[检查器](../api-impl/probes/dismiss-383/trace/check.py)普通和优化模式均返回 **10**（重复），与取数 `stage_rc=0` 和恢复码分列。对本窗实录的内存副本，逐删 55 行、逐改 51 个实例号和 7 个 `same=true` 字段，两种模式各拒收 113/113；另核 fatal、尾部多事件、两种错误 parent 和标记错位均拒收。这些是离线反例，不增加真机分母。

父审 `fa3cfb9deb`：核对 55 行事件摘要、5 个快照摘要与 PID、停后重采及释放记录。[回归](../api-impl/probes/dismiss-383/trace/test.py)加入本窗实录后普通和优化各 6/6，核对两份三臂回执及各自 113 个拒绝例，不增加设备分母。原卡 `t-20261226-c48902` 仍缺可回退候选的同机验证：两个按钮各恰好一次，且无按钮关闭仍有效、撤场一致。不沿用本次发令，不转 ready，未外发。

```sh
for mode in -IB -IOB; do
    rc=0
    python3 "$mode" atl/api-impl/probes/dismiss-383/trace/check.py \
        atl/reports/artifacts/atl-dialog-dismiss-trace-20270102/arm64.txt || rc=$?
    test "$rc" = 10 || exit 1
done
```

## 宿主候选与后继关闭反例

**x86_64 各 1 窗，候选首次关闭 3/3，后继关闭 0/1，整窗拒收。** [最小反例：B 第 1–13 行](artifacts/atl-dialog-dismiss-candidate-20270102/B.txt#L1-L13)：点 OK 后同实例收到一次 `onDismiss`，1.5 s 后不可见。原对象再次 `show()`，500 ms 后可见，单独调用一次 `dismiss()`；方法返回后收到同实例第 2 次 `onDismiss`，但 1.5 s 后 **`isShowing()` 仍为 true**。后继通知没有被吞，不能据此判窗口已关闭。A 也仍可见，不能说是候选引入；两边均含 !383 转发，不作 !383 归因。

| [同一 APK](../api-impl/probes/dismiss-383/candidate/Probe.java) 的动作顺序 | A 原版：1.5 s 时点击、关闭、可见 | B 仅加重入保护：同口径 |
|---|---|---|
| 实例 1 OK `performClick` | [1，2，否](artifacts/atl-dialog-dismiss-candidate-20270102/A.txt#L1-L8) | [1，1，否](artifacts/atl-dialog-dismiss-candidate-20270102/B.txt#L1-L7) |
| 实例 1 再显示、直接 `dismiss`，沿用原 listener 和累计数 | [1，150，是](artifacts/atl-dialog-dismiss-candidate-20270102/A.txt#L305-L311) | [1，2，是](artifacts/atl-dialog-dismiss-candidate-20270102/B.txt#L8-L13) |
| 实例 2 Cancel `performClick` | [点击 1](artifacts/atl-dialog-dismiss-candidate-20270102/A.txt#L408-L417)，[关闭 2，否](artifacts/atl-dialog-dismiss-candidate-20270102/A.txt#L708) | [1，1，否](artifacts/atl-dialog-dismiss-candidate-20270102/B.txt#L14-L20) |
| 实例 3 不装按钮 `hide` | [点击 0](artifacts/atl-dialog-dismiss-candidate-20270102/A.txt#L808-L813)，[关闭 1，否](artifacts/atl-dialog-dismiss-candidate-20270102/A.txt#L1106) | [0，1，否](artifacts/atl-dialog-dismiss-candidate-20270102/B.txt#L21-L26) |

- **观测边界**：两边 ATL 均不插桩。沿用 `T383` 行格式和[原收集器](../api-impl/probes/dismiss-383/trace/collect.awk)，本节编号由应用的独立 listener 实例和递增序号产生，不是请求号。回调逐次核 `d == dialog`，不去重。各次动作前 `isShowing()` 为真；按钮均是点击、返回 true、再通知；无按钮为原生标记、`hide` 返回、再通知。A 后两臂与实例 1 的迟到回调交错，不能把裸 C 标记分配给具体对象。可见性只指 ATL 查询，不是看屏。
- **尾段与拒收**：[宿主运行器](../api-impl/probes/dismiss-383/trace/run-x86.sh)等末标再留 1 s，停进程后重采与附件逐字相同。A 原日志 2103 行，末标 1780；[末标后](artifacts/atl-dialog-dismiss-candidate-20270102/A.txt#L1107-L1317)仍有实例 1 回调 105 次（累计至 647）。原日志第 2044 行 `on_close_request` 前有 NUL，收集器记 `fatal=1`，不修剪重判，不签完整来源链。B 原日志第 161 行即末行，[回执](artifacts/atl-dialog-dismiss-candidate-20270102/B.txt#L27-L28)无迟到、`fatal=0`。两窗指定崩溃关键词均 0，宽匹配诊断 A/B 为 15/14，含 ART、GTK/GDK、包解析；A 末标后另见 `ZipFile.finalize` 空指针诊断。运行器均返回 0，**不等于**应用判据合格。
- **候选范围**：[差异](../api-impl/patches/atl-dismiss-reentry-20270102/guard.patch)只改 `Dialog.java`（+12/−1）。仅主线程在本实例延迟任务的 `nativeClose` 栈内不再排第二个任务，`finally` 减深度后才通知 listener；保留原入口日志、10 ms、Builder 转发和 `hide()`。故 B 仍有 7 个入口（3 次主动请求和 4 个原生关闭标记与之相符），不是通过压掉日志得到 4 次通知。该保护不处理 GTK 窗口复用；根因未证实。`t-20270102-670085` 到此停止，不改原生生命周期、不换新实例绕过反例。候选 arm64 **0/3，未上机、未部署**；父会话回填 `t-20261226-c48902`，不拿此件放行。

父审 `a7905ac523`：私有副本只重建不启动，A、B 及共用 APK 的摘要与下表一致，反套后原文相同。逐实例复算 A 末标后还有 105 次回调和 104 条原生标记，保留 `fatal=1`；B 的 27 行事件与预期只差第 13 行可见性，不能以首关 3/3 代签。普通和优化各 4/4 验证的是**拒收**。保留执行卡原失败结果，`t-20261226-c48902` 不派；先核复用时的原生窗口生命周期和可见性，须有能通过同实例后继关闭的另一候选再审，不重跑本件。

### 候选复核与回退

[构建](../api-impl/probes/dismiss-383/candidate/build.sh)复用上文 D4 快照、SDK 和只读前缀，先跑 `trace/build.sh` 核原 7/7 class、dex、观测件两份摘要；观测件不参加 A/B。A 逐字复制原 jar。B 在私有源码副本 `patch -F0 -p1` 后重编，再 `-R` 反套、两份源码 `cmp`；hax 1815 项仅 4 个 `Dialog` 系 class 内容不同，运行 jar 112 项仅 `classes.dex` 不同。补入摘要门禁后另建目录重编，四件与运行时逐字相同，拒绝复用旧输出目录，未再启动 ATL。

| 运行件 | 字节 | SHA-256 |
|---|---:|---|
| A `api-impl.jar` | 1206859 | `0312a9769f2e5406fb001e441776d195d999152e3a5201a98b27d746fc8ea503` |
| B `api-impl.jar` | 1206104 | `6a5ddd815abfd2d6241982a5a1d31e3c83551f8d6d39f1e8b89569bb092fb181` |
| 共用 `probe.apk` | 4033 | `38d5ac05389a039652e316377b512d044a59e89cbc3ad8deae6ad4b8344132f4` |

06:36:45–55 / 06:37:34–45 UTC，私有 Xvfb、DBus、HOME 各跑一次，不接真实桌面，不安装。查本 UID 可读进程的 cwd 或 HOME 指向本窗目录，首查命中 1，后续复核均 0，未杀其他进程。复核原源件、工具、启动器、动态库和共享前缀 jar 摘要不变，核目录身份后清除两处私有目录并确认消失，无设备或上游操作。

仓根回放：[严格检查器](../api-impl/probes/dismiss-383/candidate/check.py)对 A、B 均返回 **1**，首个不符分别在第 7、13 行。[回归](../api-impl/probes/dismiss-383/candidate/test.py)普通和优化各 4/4，含合成全匹配对照及逐删、逐重复、改实例号和引用 85/85 拒收，另拒收乱序、错误可见性、迟到与 fatal。历史回归各 6/6，原首窗和两份来源回执原检查器仍为 **10**。合成对照不增加运行分母。

```sh
(
    set -eu
    c=atl/api-impl/probes/dismiss-383/candidate
    a=atl/reports/artifacts/atl-dialog-dismiss-candidate-20270102
    for mode in -IB -IOB; do
        python3 "$mode" "$c/test.py"
        python3 "$mode" "$c/../trace/test.py"
        for x in A B; do
            rc=0; python3 "$mode" "$c/check.py" "$a/$x.txt" || rc=$?
            test "$rc" = 1
        done
    done
)
```

以下仅供同快照离线重现反例，不要求 A 的重复次数或诊断逐次相同；两份运行回执分别判定，不把拒收换算为合格：

```sh
(
    set -eu
    : "${MERGED:?}" "${ATL_PREFIX:?}" "${ANDROID_SDK_ROOT:?}"
    c=atl/api-impl/probes/dismiss-383/candidate
    out=$(mktemp -d "$c/.ab.XXXXXXXX")
    trap 'rm -rf -- "$out"' EXIT
    env -i PATH=/usr/bin:/bin LC_ALL=C.UTF-8 ANDROID_SDK_ROOT="$ANDROID_SDK_ROOT" \
        bash "$c/build.sh" "$MERGED" "$ATL_PREFIX" "$out/build"
    for x in A B; do
        env -i PATH=/usr/bin:/bin LC_ALL=C.UTF-8 bash "$c/../trace/run-x86.sh" \
            "$ATL_PREFIX" "$out/build/$x" >"$out/$x.txt"
        LC_ALL=C awk -f "$c/../trace/collect.awk" "$out/build/$x/x86/atl.log" | cmp - "$out/$x.txt"
        awk '/ counts | end$|^show=/{print NR, $0}' "$out/$x.txt"
        rc=0; python3 -IB "$c/check.py" "$out/$x.txt" || rc=$?
        printf '%s check=%s\n' "$x" "$rc"
    done
    exit "$rc"  # B 的验收码，本窗为 1
)
```

## 独立 GTK4 首关与再显示中止

**1 个默认臂进程，首关 1 次，第二次 `close` 记录 0 条；仅隐藏臂 0 次。** [实录](artifacts/atl-gtk-lifetime-20270102/default.txt)止于第二轮 `present` **调用前**的快照，随后进程收到 `SIGABRT`。没有第二轮 `realize`、`map` 或 `close-request` 的记录，不能判断再次显示是否成功，更不能据此解释 [ATL 的后继关闭反例](#宿主候选与后继关闭反例)。`t-20270102-1cb4d3` 遇异常即停，未补跑、未启动 `hide-on-close` 对照。原卡 `t-20261226-c48902` 不派，候选 arm64 **0/3，未上机、未部署**。

| [同一个窗口](../api-impl/probes/dismiss-383/gtk-lifetime/probe.c) | `is_visible` / `mapped` / `realized` | GDK surface | 本窗在顶层列表 / 列表总数 | 原来的子控件仍挂接 / 三位状态 |
|---|---|---|---|---|
| [首显前](artifacts/atl-gtk-lifetime-20270102/default.txt#L2) | 0/0/0 | 无 | 1/2 | 是 / 000 |
| [首关前及 `close-request` 内](artifacts/atl-gtk-lifetime-20270102/default.txt#L3-L6) | 1/1/1 | mapped | 1/2 | 是 / 111 |
| [首关返回、再过 1.500880 s、第二轮 `present` 前](artifacts/atl-gtk-lifetime-20270102/default.txt#L7-L11) | 0/0/0 | 无 | 0/1 | 是 / 000 |

- **可判范围**：`hide-on-close` 实读 0。首显 `realize → map`，首关 `close-request` 一次后 `unmap → unrealize`，再到 `returned`。每条事件比较实参和原窗口弱指针；快照逐项取 `gtk_window_get_toplevels()` 的对象比较并释放临时引用，父窗仍登记且瞬态关系仍在。`child` 双向核 `get_child` 和 `get_parent`，三位同窗口口径。**失去顶层登记不等于对象已释放**：额外强引用仍在，最后一次快照还能读原对象和子控件。没有末段 `destroy`、弱指针清空或列表归零的证据；不以进程退出替代。可见性是 GTK 查询，不是看屏。
- **与 JNI 的交集和差异**：只读对账 `mr383-merged/src/src` 与 `atlwork/tree/src` 两树，前后 `api-impl-jni/app/android_app_Dialog.c` 均为 `ad253db366647c91f876ca80b697d077eb2d15af4ef5e0e210941ca59e828750`，`api-impl/android/app/Dialog.java` 均为 `a3224bd35b69ad56610e9cfffb2a38f99ae7073fb2c17250702c14fd00bda066`。Java L41–43 构造写 `nativePtr` 并传给 `Window`，L126、139、152、214 复用。C L54–61 设瞬态父窗、挂 decor 的父控件，为信号持有 `_REF(this)`（Java 全局引用），另以 `g_object_ref(dialog)` 返回原生指针；`Window.set_native_window` 对应的 `jobject` 是另一份弱引用。C L80–97 对应 `present`、移除外触处理后 `close`、查 `gtk_widget_is_visible`。探针只挂一个 `GtkLabel`、显式持有窗口，信号处理只观测并返回 `FALSE`，**不**执行 JNI L11–16 的 Java `dismiss`、10 ms 延迟任务或 listener；没有触摸控制器、ATL、JVM、APK 或旧 A/B。不作 !383 归因或候选验收。
- **隔离和退出**：[运行器](../api-impl/probes/dismiss-383/gtk-lifetime/run.py)仅在 Linux x86_64 宿主，`pkg-config` 2.5.1、GTK/gtk4-x11 4.22.4、cc 15.2.0，`-std=c11 -Wall -Wextra -Werror`。每次新建私有目录，清环境，独立 HOME、运行目录、Xauthority 和无 TCP 的 Xvfb，核显示锁 PID、socket 和 GDK 后端；两个总线地址均指向不配置服务激活目录的私有会话总线，`GTK_A11Y=none`、`NO_AT_BRIDGE=1`。服务就绪各限 5 s，探针限 12 s。无设备、安装或外发。
- **失败证据**：[窗口摘录](artifacts/atl-gtk-lifetime-20270102/window.txt)只保留时刻、异常末行、摘要、判读和清场计数。07:28:37.393–39.861 UTC（含编译 2.468 s），子进程 `-6`、运行器 `1`，`G_DEBUG=fatal-warnings` 下 stderr **150 B**，运行器仅记长度，未保留正文，触发位置和原因未证实，不能说无警告。本窗不能补证；[后续离线回归](#离线异常诊断和清场)只验脱敏分类和失败退场。两个服务均经 `finally` 终止、等待及进程组检查，未报清场异常；失败路径未输出成功尾据。事后 `.run-*` 目录 0、选址范围内 X 锁和 socket 各 0；同 UID 可读 cwd 255 个，本轮目录前缀命中 0，另 10 个无权读。不推断全局无残留。

父审 `b18bfe98e2`：对账默认臂 11 行、1076 B 和 SHA-256，探针源码用 `-Werror -fsyntax-only` 核过，未重启任一臂。普通和优化模式均在第 12 行拒收。只收首关读数与失败现场；两服务退出和目录消失不能替代 GTK 对象退场。新观测前须先能保留脱敏异常诊断，不从 150 B 长度猜内容。

[严格判读](../api-impl/probes/dismiss-383/gtk-lifetime/check.py)中的完整事件顺序和两臂状态是事前假设，**不是实测**。旧窗发令为 `env -i PATH=/usr/bin:/bin LC_ALL=C.UTF-8 python3 -IB "$p/run.py" default`，含编译与限时运行；不重发。

### 离线异常诊断和清场

**普通、优化各 14/14 组，新增 GTK/ATL 样本 0。** `t-20270102-5295f9` 只在私有临时目录用 Python 子进程写合成数据、休眠和退出，不调用 `observe()`，不启显示服务、总线或任一臂。[原件](artifacts/atl-gtk-lifetime-20270102/default.txt)与 `b18bfe98e2` 同一 blob，两模式仍为 **1**，首错 `line 12: expected r2 realize same=1 requests=1`。原执行卡 `t-20270102-1cb4d3` 的失败不改判，150 B 内容及中止原因未证实；`t-20261226-c48902` 不派，候选 arm64 **0/3**。

- [运行器](../api-impl/probes/dismiss-383/gtk-lifetime/run.py)对探针和两服务分别用管道计字节，每流只在内存留前 16 KiB。诊断只认 ≤512 B 的整行：`Gtk`、`GLib`、`GLib-GObject` 与源文件、函数须命中固定组合，只报每流首个匹配及类别 `assert`、`unreachable` 或 `precondition`（无源文件记 `-`）。其他格式记 `unknown`，探针任一流超过 16 KiB 另记 `clipped=1`，不复制路径、行号、地址、表达式、任意标识符或异常文本；分类不等于根因。
- stdout 在退场后只发完整 C 记录前缀，遇外来行（含 `Bail out!`）、半行或伪尾据即截断并拒收。不改写可见性或补齐事件。成功须子进程退出 0、stderr 空、清场各项通过，且含拟发尾据的完整流经原检查器接受。失败返回 1，不发成功尾据。stderr 第一行保留首错、退出码、超时和分类，第二行分列探针、两服务、显示锁、socket 和私有目录；进程项检查回收、组消失和管道结束，服务另核退出及诊断。未执行的检查不记成功。
- [合成回归](../api-impl/probes/dismiss-383/gtk-lifetime/test.py)：子进程退出 23，叠加服务退场码 17、模拟 socket 残留和目录删除异常，首错仍为 `probe-exit`。退出 0 但有 stderr、超时后强停、单独清场异常、退场时多诊断、双流超限和伪尾据均拒收。两种完整对照由检查器假设合成；不证明真实服务退出、GTK 对象释放或新运行器在实窗中的表现。

父审 `8ae8814c06`：普通、优化各 13/13 后，另用只输出[原 11 行](artifacts/atl-gtk-lifetime-20270102/default.txt)并正常退出的替身，叠加总线替身在收到 TERM 时输出异常诊断。旧版缺少服务计数就跳过回执检查，错报 `first=cleanup:dbus-daemon`。现在缺计数也在内存中以格式占位尾行调用原检查器；占位不发布，真实计数不全仍拒收。[新增回归](../api-impl/probes/dismiss-383/gtk-lifetime/test.py#L184)首错为 `receipt rejected`，清场仍单列 `dbus-daemon=diagnostics`。同一清场异常叠加退出 23 或超时，首错分别保留 `probe-exit`、`probe-timeout`，三种均无成功尾据。探针、检查器和旧实录未改。

仓根只回放离线回归和原件：

```sh
p=atl/api-impl/probes/dismiss-383/gtk-lifetime
a=atl/reports/artifacts/atl-gtk-lifetime-20270102
for mode in -IB -IOB; do
    env -i PATH=/usr/bin:/bin LC_ALL=C.UTF-8 python3 "$mode" -W error::ResourceWarning "$p/test.py" -fv || exit 1
    rc=0; env -i PATH=/usr/bin:/bin LC_ALL=C.UTF-8 python3 "$mode" "$p/check.py" default "$a/default.txt" || rc=$?
    test "$rc" = 1 || exit 1
done
```
