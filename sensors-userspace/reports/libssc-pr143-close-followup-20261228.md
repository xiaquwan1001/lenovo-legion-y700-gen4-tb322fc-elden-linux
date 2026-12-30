# libssc #143：disable 失败该由哪一路报错？（2026-12-28）

**TB322FC 真机：21/21 次 disable 得到 QMI SUCCESS、SSC Response=0，0 次观察到 130；12/12 次 close_sync 返回 TRUE。** 流中追加 514 则 3/3 次得到同样的成功应答，随后均收到两条 130，3 秒内无新样本；不发 514 的对照每次 75 条。真机 disable 失败未证实；非零 SSC 状态被忽略仅在 mock 中复现。建议 #143 保留 discovery/open 处理，另议对明确属于 disable 的应答失败返回 GError，不靠延时等 130。未改 libssc 源码、未部署、未外发。

## 追问和纠正

只读核对 [Dylan 的追问](https://codeberg.org/DylanVanAssche/libssc/pulls/143#issuecomment-30848483)（review 2499116，PR HEAD `3b90734`）：

> If I understand it correctly: when it happens on disabling a sensor, libssc ignores it and that is fine?
> Shouldn't the `close()` emit then an error as well?

**建议回复**：同意明确的 disable 失败应报错，区分已有的 QMI 错误传播、仅在 mock 验证的 SSC 应答遗漏和不能按请求归因的 130；询问是否另提补丁。[英文备稿](../drafts/libssc-upstream-20261224/pr-143-close-followup-20261228.md)仅供本人核对。

[上次实际回复](https://codeberg.org/DylanVanAssche/libssc/pulls/143#issuecomment-30837893) 说 “measurements continued”，需要主动更正。以 [原始行摘录与哈希](artifacts/libssc-pr143-close-20261228/device-timeline.txt) 为准，不能照发旧 #141 草稿或复用上一版摘要：

- TB322FC 的 `device-s2.log`：12 条 1025 **全在** 514 之前（最后一条 L808，21:17:51.371）。L810 发 514，L894/L921 收 130（0803/0802），第二条到 L922 发 disable 间约 2.82 秒，**0 条** 1025。不能据此说永久停流或 130 是停流原因。运行中的额外请求触发了错误，不是无请求自发出错的证据。只有旧的 operating mock 在 130 后继续送样本。
- 514 的 Control 事务 5 已回 SUCCESS、Response=0，之后两条 Report 的事务号却为 18、19；disable 是后来的事务 6（SUCCESS、0）。故这两个 130 不属于 disable，也不能拿应答检查代替 #143。正常/重复、失败 open 后、特殊 UID 和非空 payload 的 disable 试验均未观察到 130。不能断言固件绝不发或一定会发；debug 探针只记录了通用应答成功，未读出每个 0x11。

## 三种结果，三个判据

1. [发送和应答](https://codeberg.org/xuqianhui/libssc/src/commit/3b90734dfee3207632d0450d044b8e5aecd4a4c9/src/libssc-client.c#L132-L162)检查 `qmi_client_ssc_control_finish()` 和 `qmi_message_ssc_control_output_get_result()`（TLV 0x02）。[父类 close](https://codeberg.org/xuqianhui/libssc/src/commit/3b90734dfee3207632d0450d044b8e5aecd4a4c9/src/libssc-sensor.c#L102-L144) 有自己的 GTask；[加速度计](https://codeberg.org/xuqianhui/libssc/src/commit/3b90734dfee3207632d0450d044b8e5aecd4a4c9/src/libssc-sensor-accelerometer.c#L113-L169) 先断开测量监听，再经 finish/sync 传播 GError。上次“只发送”不精确。这个应答不是 DSP 已停采的证明。
2. **同一 Control 应答**还有 [可选 result](https://github.com/qualcomm/sensinghub/blob/32d44975332769f62cd6ce068a4a3add66f324e3/core/qshQmiIDL/sns_client_api_v01.h#L134-L152)，[编号 0x11](https://github.com/qualcomm/sensinghub/blob/32d44975332769f62cd6ce068a4a3add66f324e3/core/qshQmiIDL/sns_client_api_v01.c#L42-L57)。libqmi 1.36.0 的 `qmi-ssc.h:433–447` 提供 `qmi_message_ssc_control_output_get_response()`（布尔值表示字段是否存在，状态取输出参数）。[Qualcomm QMI 参考实现](https://github.com/qualcomm/sensinghub/blob/32d44975332769f62cd6ce068a4a3add66f324e3/core/sessionImpl/src/qmiSession.cpp#L655-L680) 区分 disable 响应，移除回调表项，并在两个可选字段均有效时交给保存的 response callback；[接口注释](https://github.com/qualcomm/sensinghub/blob/32d44975332769f62cd6ce068a4a3add66f324e3/session/1.0/inc/ISession.h#L64-L76) 说明 0 成功、非零失败。不能不加验证把状态码套用为 130 的枚举。
3. **独立 Report** 的 [130 载荷](https://github.com/qualcomm/sensinghub/blob/32d44975332769f62cd6ce068a4a3add66f324e3/apis/proto/sns_std.proto#L150-L154) 只有错误码，[外层](https://github.com/qualcomm/sensinghub/blob/32d44975332769f62cd6ce068a4a3add66f324e3/apis/proto/sns_client.proto#L149-L175) 也没有原请求标识。查到的 [disable 定义](https://github.com/qualcomm/sensinghub/blob/32d44975332769f62cd6ce068a4a3add66f324e3/apis/proto/sns_client.proto#L36-L43) 未规定另一个必到的成功事件。与 [open 等配置或首样本](https://codeberg.org/xuqianhui/libssc/src/commit/3b90734dfee3207632d0450d044b8e5aecd4a4c9/src/libssc-sensor.c#L516-L559) 不同，等 130 会让正常 close 无从结束；短暂等待也会漏掉晚到的事件、误认先前的错误。可独立讨论运行期诊断/通知，不能回改已完成的 GTask。

## 真机复测（2026-12-28 08:14:16 +08:00）

[现态](artifacts/libssc-pr143-close-20261228/on-device/who.txt) · [二进制与脚本身份](artifacts/libssc-pr143-close-20261228/on-device/identity.txt) · [逐请求应答](artifacts/libssc-pr143-close-20261228/on-device/wire.tsv) · [微秒时间线](artifacts/libssc-pr143-close-20261228/on-device/windows.txt) · [原始 trace 哈希](artifacts/libssc-pr143-close-20261228/on-device/traces.sha256)。12 个独立进程，4 组 × 3 轮；只有宿主 QEMU 用 mock，平板直连 SSC。每个 disable 应答后继续跑主循环 1.5 s。在 SSCClient 的 report 信号上独立计同 SUID 的 1025 和所有 130，不以加速度计子类断开监听后“无回调”判定停流。

| 每轮操作 | 3 轮合计 msg 10 | 结果 |
|---|---:|---|
| 连续打开，预热 0.5 s，不另发请求，观察 3 s，close 后重发 disable | 6 | 对照窗测量 75 / 75 / 75；关闭后均 0 |
| 仅完成 discovery，不 open 就 close，再对另设的测试 UID 发 disable | 6 | 每轮两次均成功应答；不证明固件验证了 UID |
| 连续打开，0.5 s 后追加不支持的 514，观察 3 s 再 close | 3 | 预热每轮 13 个样本；追加后每轮 0803 → 0802、0 个样本，两条错误均先于 close |
| 连续打开后发带非空 payload 的 disable，再正常 close | 6 | 三轮均无 130；第三轮有 1 条在途 1025，见下 |

- 12 次公共 API 调用 + 9 次独立附加 msg 10（同 UID 重发、测试 UID、带 payload 各 3 次）。公共调用耗时 262–928 µs（含跟踪），无 GError。每一条 msg 10 都核对了请求/应答事务号、0x02 和 0x11 的值。不能把全零应答解释成 DSP 已经物理停采，或推断所有固件不可能拒绝关闭。
- 3 次 514 都是 Control 事务 5，随后 130 的 Report 事务为 19、20，后来的 disable 才是事务 6。0x11=0 并不排除后续传感器错误。数据支持的是**追加请求后的 3 秒内本客户端未收到新测量**，不证明永久停流、130 本身的因果作用或无请求自发错误。
- 第三轮带 payload 的请求：本地原始 `3-payload.log` L813–825 已接收 1025 所在的 indication，L828 开始 disable，L855 才派发该测量，L887 才看到应答。不能将这一条算为应答后新样本。
- [实验前](artifacts/libssc-pr143-close-20261228/on-device/pre.txt) 与 [实验后](artifacts/libssc-pr143-close-20261228/on-device/post.txt) 逐字节一致：两个服务 PID 不变、重启数均 0，原有 5 个 ssccli、无探针残留，系统库和 CLI SHA256 未变，屏幕 Off。[tmpfs 清理读回](artifacts/libssc-pr143-close-20261228/on-device/cleanup.txt)。

### 测试方法

[设备探针](../scripts/libssc-pr143-close/device-probe.c) 直接链接 PR 对象文件，链接期 wrap 只读观察真实 libqmi 应答并原样交还，不合成返回值。上机前同一可执行文件先跑 [6 项 QEMU 对照](artifacts/libssc-pr143-close-20261228/device-qemu.txt)。[持锁入口](../scripts/libssc-pr143-close/run-locked.sh) 用 device-ctl put/get 校验传输，在新建的 tmpfs 子目录中执行[设备脚本](../scripts/libssc-pr143-close/device-run.sh)。原始日志和压缩包仅存本机，核验入口见下。

## 本地验证（非真机）

[QEMU 逐轮结果](artifacts/libssc-pr143-close-20261228/mock-close.txt)；[探针](../scripts/libssc-pr143-close/close-probe.c) 调用原库，用 [QRTR mock](../scripts/libssc-pr143-close/mock-close.py) 只控制应答与事件时序。每轮单独 open，再 close；早/晚事件与应答间隔 100 ms，返回后额外泵主循环 350 ms 仅为观察。断言刻画现行为，不是希望保留错误的回归要求。

| 注入到 disable 的内容 | close_sync 实测（每项 3/3） |
|---|---|
| QMI 成功，0x11 缺失 / 为 0（两项） | TRUE，无错 |
| QMI 失败 Internal | FALSE，QMI GError 3 |
| QMI 成功，0x11 为 1 | TRUE，无错；**遗漏** |
| 130 早于成功应答 / 晚于成功返回（两项） | 均 TRUE，无错；两种顺序均在客户端看见 130 |

建议后续独立测试：不变更 API，先限定 disable 的应答检查，保留原 QMI 错误；0x11 缺失兼容、0 成功、非零返回带数值的错误。另测 QMI 失败和重复完成；不要把所有请求统一改成非零即结束而不处理 discovery/open 的事件与应答竞争。**真机 disable 非零 0x11 未证实**。若维护者希望同 PR，另做独立提交，不加固定延时。

## 复核与复跑

整理时离线复核：12/12 份原始日志通过 SHA256 校验，重新解析的 `wire.tsv` 与归档逐字节相同。用原构建树复跑 QEMU，公共 API 的 18 项结果与设备探针的 6 项结果分别与归档一致；探针 SHA256 也与上传件一致。另在临时副本中分别改动旧样本数、514 后计数、阶段名、清理标志、应答状态和 mock 结果，6/6 均被检查拒绝。未再次操作设备。

以下从仓根执行。前两条只读归档，不需要 SSH、源码或交叉工具链。用 [归档检查](../scripts/libssc-pr143-close/check-report.py) 对照观察窗、样本数、错误码和清理结果；加 `--raw` 时还会校验 12 份原始日志的哈希，并用 [TLV 解析器](../scripts/libssc-pr143-close/verify-device.py) 重新生成逐请求表比对。

~~~bash
sc=sensors-userspace/scripts/libssc-pr143-close
python3 "$sc/check-report.py"         # 仅需仓内摘要
python3 "$sc/check-report.py" --raw   # 另需本机 on-device/*.log
~~~

[复跑脚本](../scripts/libssc-pr143-close/replay.sh) 需要设置 `LIBSSC_SRC`（PR 源树）、`LIBSSC_BUILD`（对应 Meson debugoptimized 交叉构建目录，含生成的 mock 和 .o）、`QEMU_SYSROOT`（Debian arm64 sysroot）。需要 aarch64-linux-gnu-gcc、qemu-aarch64、宿主 QRTR 和 libqrtr，不能同时跑其他 SSC mock。使用 PR `3b90734dfee3207632d0450d044b8e5aecd4a4c9`，宿主交叉环境 GLib 2.84.4、libqmi 1.36.0；平板 GLib 2.90.2、libqmi 1.38.0。最初公共 API mock 的 libssc.so.2 SHA256 为 `6aff4333f382c26e304c0397454b21ed976917643d9574183e33662256cb63a9`，真机探针另见上面的身份记录。

~~~bash
bash "$sc/replay.sh"   # 仅宿主：公共 API 6×3 + 设备探针 6×1
~~~

**只有显式传 `--device` 才会上机**：`bash "$sc/replay.sh" --device "${OUT:?新目录}"`。先跑上述 QEMU 对照，再持锁跑 3 轮真机并生成新目录下的 `wire.tsv`；不覆盖既有证据。历史数字仅用于核对本次归档，不作为新固件必须复现的结果。
