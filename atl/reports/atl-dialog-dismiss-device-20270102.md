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
