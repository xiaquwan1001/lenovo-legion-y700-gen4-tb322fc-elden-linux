# ATL !383：arm64 真机独立计数按钮与关闭回调（2027-01-02）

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

[构建脚本](../api-impl/probes/dismiss-383/build.sh)需 `ANDROID_SDK_ROOT`、android-35 和 build-tools 36.0.0，参数为不存在的输出目录；重建另核摘要。按[踩坑 #981](../pitfalls/sessions/981-dismiss-callback.md)保留原卡：只有具备区分重入来源的观测或可回退候选才另审真机窗口，届时核两按钮各恰好一次、无按钮关闭仍有效、恢复一致。不要为补报原样再点，未外发。

## 三臂来源观测

**最终版独立构建 2 次，各跑 1 个 x86_64 宿主进程，回执逐字相同。** 按钮 4/4 见同一实例在第 1 次 `nativeClose` 返回前再次进入 `dismiss`，两个请求各派发一次；无按钮 2/2 只派发一次。每窗 [55 行回执](artifacts/atl-dialog-dismiss-trace-20270102/host-x86.txt)的检查结果都是 **10**。新观测在 arm64 **0/3，未上机**，不能倒推上面的真机次数由哪一层造成，也不能归因于 !383 或转 ready。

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

[宿主运行器](../api-impl/probes/dismiss-383/trace/run-x86.sh)用 `prefix-fixed`、私有 Xvfb/总线/HOME，不安装。启动器 `3570242b…`，`libtranslation_layer_main.so` `1634600a…` 与本地 `tree/build` 产物一致，该树 C 文件同摘要 `ad253db3…`；未核 arm64 动态库。首轮预演靠 12 s 超时停止（124），改为等末标后另留 1 s；脚本预演时总线服务在 stdout 加了一行 `SpiRegistry`，检查器拒收；现将服务输出另存 `session.log`，只对 ATL 日志用[收集器](../api-impl/probes/dismiss-383/trace/collect.awk)。最终窗各 `fatal=0 diagnostics=14`，含 ART 镜像回退、GTK/GDK 和包解析诊断，不表示无异常。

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

父审 `2b5072ab27`（`t-20270102-8c69c6`）：另建一次干净宿主副本，原 7 个 class 和 dex 回比相等，观测 jar、APK 两个摘要均与表中相同。Xvfb 复跑 1 窗，55 行与归档逐字相同；普通、优化各 5 组回归，原 arm64 与新宿主检查器均返回 10。此窗只验可复现性，不并入作者两窗或真机分母。独立夹具副本正反套、`dash -n`、ShellCheck 与还原比对均通过，私有构建与检查目录已清。13:28:19–32 CST 复用上文 B01 路径，两件摘要前后均符，[全链](../../device/scripts/qemu-full-chain-smoke.sh) J1–4 4/4，仅作安全对照，尚未核 arm64 库标记、事件顺序及撤场。

**`t-20261226-c48902` 仍需同机验证。** [夹具差异](../api-impl/probes/dismiss-383/trace/fixture.patch)只供后续审查，在原 `stage.sh`、`headless.sh` 的独立副本上 `patch -F0 -p1`，另带 `collect.awk`。固定新 jar/APK，stage 参数依次为 boot ID、APK 摘要、headless 摘要、收集器摘要；哈希回执走 stderr，降权后 fd 3 单送事件。仅做正反应用、`dash -n`、ShellCheck、反向 `cmp` 和宿主私有总线 fd 3 分流对照，未执行设备脚本。新件必须配套，不能放宽原入口校验。本轮回退只撤宿主私有目录，不改在役件；真机仍须按上节原恢复标准复核。另审获准窗口才按原准入、同机身份、隔离和恢复条件核三臂，先核 native 标记与顺序；缺标即停，不靠次数猜来源。观测不消除重复，保留原验收和 Draft。
