# USB HS mux H2：DWC3 / UDC 真实生命周期宿主夹具（2026-12-29）

**51 个 C 夹具用例全部符合预期，GCC/Clang 输出逐字节一致；同时旧 H2 离线模型 39/39、S1 回归 45/45 + 10/10、旧 H2 见证 diff 为空。H2 仍未解，未上机，未改内核、v19、S1 或 DTS，未外发。** 这批是**真实 S1 函数文本 + 合成寄存器/PM/IRQ/锁桩**的离线实验，不是内核补丁、硬件时序或电气验证。

结论先说：**控制器停止不能用缓存的 `pullups_connected`、`usb_gadget_disconnect()` 返回 0、`gadget->connected` 或 `drivers` 的 `disconnect()` 回调来证明。** 实测到的基线反例比旧 Python 模型更具体：HLT 超时后重试会绕过硬件确认；启动失败被丢弃并反向置位缓存；PM suspend/resume、error recovery、UDC deactivate/activate、vbus work、bind/unbind 和 sysfs `soft_connect` 都能在已经停止的基线上重新拉起 `RUN_STOP`，或在启动失败后报告成功。

## 1. 新夹具与固定版本

- 提取/编译/运行脚本：[hs-mux-h2-dd-interface.py](../../../usb/scripts/hs-mux-h2-dd-interface.py)
- 宿主 C 夹具：[hs-mux-h2-dd-interface.c](../../../usb/scripts/hs-mux-h2-dd-interface.c)
- 原始输出（含 51 条 `CASE`、6 个 BLOB、校验和错误计数）：[interface.txt](../../../usb/reports/artifacts/dwc3-v19-h2-dd-interface-20261229/interface.txt)
- 源码固定：`/tmp/dwc3-v19-sashiko` 的 S1 `d369dafbe5e4a262f19df396cfe648a32e539383`
- 编译器：GCC 15.2.0-16ubuntu1、Clang 21.1.8；Python 3.14.4；两编译器输出 `cmp` 无差异
- 提取自固定 commit 的 **38 个函数原文**（每段在生成目录中标有源文件与函数名；脚本只读 `git show`，未改树）：
  - `drivers/usb/dwc3/gadget.c`：`dwc3_stop_active_transfers`、`dwc3_ep0_reset_state`、`dwc3_gadget_run_stop`、`dwc3_gadget_soft_disconnect`、`dwc3_gadget_soft_connect`、`dwc3_gadget_pullup`、`__dwc3_gadget_start`、`dwc3_gadget_start`、`dwc3_gadget_stop`、`dwc3_gadget_suspend`、`dwc3_gadget_resume`、`dwc3_err_recovery_work`
  - `drivers/usb/dwc3/core.c` 与 `core.h/gadget.h`：`dwc3_pre_set_role`、`dwc3_pre_run_stop`、`dwc3_gadget_dctl_write_safe`、`dwc3_core_soft_reset`、`dwc3_set_prtcap`、`__dwc3_set_mode`、`dwc3_suspend_common`、`dwc3_resume_common`
  - `drivers/usb/dwc3/dwc3-qcom.c`：`dwc3_qcom_vbus_override_enable`、`dwc3_qcom_set_role_notifier`、`dwc3_qcom_run_stop_notifier`
  - `drivers/usb/gadget/udc/core.c`：`usb_gadget_connect_locked`、`usb_gadget_disconnect_locked`、`usb_gadget_deactivate`、`usb_gadget_activate`、`usb_udc_connect_control_locked`、`vbus_event_work`、`usb_udc_vbus_handler`、`usb_gadget_udc_start_locked`、`usb_gadget_udc_stop_locked`、`usb_gadget_udc_set_speed`、`usb_gadget_enable_async_callbacks`、`usb_gadget_disable_async_callbacks`、`gadget_bind_driver`、`gadget_unbind_driver`、`soft_connect_store`

**明确是合成桩/假设的部分**：`struct dwc3/usb_gadget/usb_udc` 等 ABI 是简化结构；寄存器文件、`DSTS.DEVCTRLHLT` 与 `DCTL.CSFRST` 的时序、PM 返回值/挂起状态、IRQ、workqueue、锁、driver 回调、QCOM scratchpad 读写和 `to_dwc3_qcom` 是桩。`dwc3_gadget_init/exit`、`dwc3_host_init/exit`、`dwc3_event_buffers_setup/cleanup`、`dwc3_core_init_for_resume/core_exit`、`dwc3_gadget_start_config`、`__dwc3_gadget_ep_enable/disable`、`dwc3_gadget_setup_nump`、`dwc3_ep0_out_start/stall/end_control`、`dwc3_disconnect_gadget_sleepable`、`usb_gadget_set_state`、`request_threaded_irq/free_irq` 等是合成计数桩，不能算作这些被调函数的真实行为证据。没有线程/并发、内存序、IRQ 线程、PHY、VBUS、真实 HLT 延迟、USB 协议或线缆模型。

## 2. 可复核的本地反例（先看数字）

| 用例 | 真实代码路径 | 观察到的结果（合成寄存器/PM 模型） |
|---|---|---|
| A4/A5 | `dwc3_gadget_pullup` → `soft_disconnect` → `run_stop(false)` → UDC `disconnect_locked` | HLT 初设为超时：`soft_disconnect` 已在轮询前置 `pullups_connected=false`；`run_stop` 返回 `-ETIMEDOUT`，但 `soft_disconnect` 仍调用 `__dwc3_gadget_stop` 并置 `NOTATTACHED`。UDC 层仍在 pullup 返回错误后调用 `driver->disconnect`（C 源码 787–794 行）；`gadget->connected` 保持 true。第二次 disconnect 直接返回 0，`DCTL` 写 0 次、HLT 轮询 0 次，HLT 仍为 0；API 成功但硬件未确认停止。 |
| A6/A7 | `pullup(1)` → `soft_connect` → `run_stop(true)` | 启动等待 HLT 清除超时（模型轮询 2000 次）返回 `-ETIMEDOUT`，但 `run_stop(true)` 在轮询前已置 `pullups_connected=true`；重试 `connect_locked` 因缓存相等直接返回 0，事件缓冲/启动配置/starts/poll 均为 0 次，UDC 令 `connected=1`，HLT 仍为 1。 |
| A8–A9c | 真实 `__dwc3_gadget_start` + 真实 `soft_connect` | `__dwc3_gadget_start` 在 `start_config` 失败返回 `-EIO`（EP0/EP1 各自失败也返回非 0，EP1 失败会 disable EP0）；`soft_connect` **丢弃该返回值**并继续 `run_stop(true)`，UDC connect 返回 0，RUN_STOP=1、HLT=0，尽管 EP0 尚未启动。 |
| A10–A12 | `dwc3_gadget_pullup` 的 PM 分支 + UDC disconnect | `pm_runtime_suspended=true` 时 pullup 提前返回 0，DCTL 0 次写、`pullups_connected` 仍 true、gadget 状态仍 CONFIGURED，而 UDC 已清 `connected` 并回调 driver disconnect。`pm_runtime_get_sync` 返回 `-EIO` 时同样无 DWC 停止操作，但 UDC 仍调用 disconnect 回调；返回 0 的“已恢复/回调处理”路径也无本地停止动作（具体 resume 回调是桩，不能当作真实挂起硬件状态）。 |
| A13 | EP0 wait timeout 分支 | EP0 等待超时（返回 0）会告警并走 `dwc3_ep0_reset_state`/stall reset；随后 HLT 正常时 disconnect 返回 0。EP0 超时本身不向上返回错误，仍须 HLT 的独立确认。 |
| B4 | 真实 `__dwc3_set_mode` + 真实 QCOM `pre_set_role` | 当前 D、desired 仍为 D、请求 NONE pending：QCOM 按旧 role `D→NONE` **清 HS/SS override 位**后，模式相同直接退出；`gadget_exit/init` 全 0、DCTL 0 次写、RUN_STOP 仍 1、glue role=NONE。即 NONE 经真实 glue 清位不等于 gadget 停止，D 也没有重新被禁止。 |
| B5/B6 | 真实 `__dwc3_set_mode`、`dwc3_core_soft_reset` | D→H 时 host init 返回 `-EIO` 只在内部记错，最终 `current_dr_role=H`；H→D 时 `dwc3_core_soft_reset` 的 CSFRST 超时被忽略（`udelay` 1000 次、告警 1 次），仍调用 event setup 与 `dwc3_gadget_init`（其 `-ENOMEM` 也被忽略），最终 `current_dr_role=D` 且 DCTL CSFRST 仍置位。 |
| B7 | 真实 `dwc3_suspend_common` + `dwc3_resume_common` | autosuspend 经真实 `dwc3_gadget_suspend` 停掉 RUN_STOP/HLT=1，但 **`dwc->softconnect` 仍为 true**；resume 经 `dwc3_gadget_resume` 自动重新 reset/start/run_stop，RUN_STOP=1、HLT=0。普通 `pullup(0)` 路径才把 softconnect 清 false，B14 的 `gadget_resume` 因而不重启。 |
| B8–B10 | `dwc3_gadget_suspend` 的失败恢复与 `resume_common` | stop 超时 `ret=-ETIMEDOUT` 后，因 softconnect=true 立即调用 `soft_connect`（忽略其返回）并返回 `-EAGAIN`；若 reconnect 成功则 RUN_STOP 变 1/HLT=0（停止失败被重新拉起）。若 reconnect 的 soft reset 也超时，仍返回 `-EAGAIN`，留下 CSFRST 置位/RUN_STOP=0/HLT=0；`resume_common` 更直接忽略 `dwc3_gadget_resume` 的错误并返回 0。 |
| B11–B13 | 真实 `dwc3_err_recovery_work` | 已停止且 `pullups_connected=false`，只要 `softconnect=true`，error recovery 的 `soft_disconnect` 早退后仍会 `soft_connect` 重启（count=1，RUN_STOP=1/HLT=0），不要求 `connected`/pullup；计数超过 3 才进入 UNRECOVERABLE 并不重启；`softconnect=false` 才不重启。 |
| C1–C6、C9–C11 | 真实 UDC 生命周期入口 | `deactivate` 成功断开后故意保存 `connected=true`，`activate` 自动重新连接；deactivate 期间保存的 connect intent 会被 activate 消耗并重启；vbus handler 排 work 后 work 自动连接；bind 成功自动 connect；bind 超时清理后再 bind 返回成功（耗时/硬件写 0），HLT 仍为 1；sysfs `disconnect/connect` 可正常停下再拉起；sysfs `connect` 在 `udc_start` 失败时仍返回写入长度 8，UDC `started=false` 且保存 `connected=true`，硬件无动作；sysfs `disconnect` 在 HLT 超时时仍返回 10 并清掉 UDC driver/stop UDC，HLT 仍 0。 |
| C7/C8 | 真实 `gadget_unbind_driver` | 正常 unbind 停硬件并清状态；disconnect HLT 超时则忽略 disconnect 错误继续 unbind/stop UDC，`gadget->connected` 仍 true，HLT=0，driver 已摘除。 |
| D1–D5 | 真实 QCOM notifier / vbus override | `run_stop(false)` 不写寄存器直接返回；`run_stop(true)` 无条件置 HS `VBUS_VALID|SW_SESSVLD_SEL` 与 SS `LANE0_PWR_PRESENT`；启动 HLT 超时后这两位仍置位。role notifier：旧 role `D→N/H` 清位，旧 role `H/N→其他` 置位，**`NONE→DEVICE` 也会置位**（旧值非 D 即走 else），相同 role 早退不访问 PM；PM resume 失败直接返回，role/位不变且调用方无法知道。 |

对应的真实源码锚点（本 S1）：`gadget.c:2678–2751`（run_stop 及返回）、`:2758–2830`（soft_disconnect 的提前置位/停止与 NOTATTACHED）、`:2832–2849`（soft_connect 忽略 `__dwc3_gadget_start` 结果）、`:2851–2902`（pullup 的 PM 早退与缓存短路）、`:143–159`（EP0 reset）、`:2977–3081`（__start 错误点）、`:4832–4881`、`:5032–5058`；`core.c:164–189`（set_prtcap）、`:191–322`（__set_mode 忽略 reset/init 错误）、`:371–422`、`:2613–2692`、`:2694–2765`；`dwc3-qcom.c:119–132,644–688`；UDC `core.c:709–906,1152–1195,1229–1277,1317–1352,1651–1746,1813–1846`。旧 Python 报告中的 39 例仍在 [dd-model-20261229](dwc3-v19-h2-dd-model-20261229.md)；本报告不重复把它们当作 Linux 事实，B4 等已由真实 C 函数重新复核。

## 3. 对 held / prepare 的具体约束

1. **停止完成判据必须绑定真实 HLT/寄存器确认和独立错误传播。** 不能把 `pullups_connected=false`、`__dwc3_gadget_stop`、`NOTATTACHED`、UDC `connected` 或 driver disconnect 回调当作完成。重试必须先检查是否有未完成的停止确认；当前 `pullups_connected == is_on` 快路会吞掉失败（A5/A7/C6）。EP0 超时只能作为诊断/回收步骤，不能替代 HLT。
2. **held 门不能只放在 `dwc3_gadget_pullup`。** 至少覆盖 `soft_connect`/`soft_disconnect`、`dwc3_gadget_resume`、`dwc3_err_recovery_work`、`dwc3_suspend_common/resume_common`、`__dwc3_set_mode`/gadget init/exit，以及 UDC 的 `connect_locked`、`disconnect_locked`、`activate`、`vbus_event_work`、`gadget_bind/unbind`、sysfs `soft_connect`。只在 mux 或 pullup 入口加锁无法挡住 C1–C11 的内部路径。
3. **启动失败必须留在 fencing/失败态，不得自动置 `pullups_connected=true` 或继续 `run_stop(true)`。** 真实 `dwc3_event_buffers_setup` 返回值在 `soft_connect` 也被忽略（源码 2846 行，本轮未单独注入）；`__set_mode` 同样丢弃 core reset/gadget init 错误。任何 prepare/commit 应在确认成功后才发 commit，启动失败或 PM/IRQ/EP0/HLT 超时保持停止并记录未知，不能回滚成“已连接”。
4. **PM/重绑/故障恢复都需尊重保持意图。** `dwc3_gadget_suspend` 保留 `softconnect=true` 导致 resume 自动重启；error recovery 也可在停止后重启。保留 `softconnect` 原意图是对的，但 held 期间必须暂停该恢复路径并在取消/提交时显式恢复，不能把 `softconnect` 当成实时硬件状态。`resume_common` 隐藏 `dwc3_gadget_resume` 错误，不能只检查 PM callback 返回 0。
5. **QCOM `NONE`/glue bits 不是 VBUS 关断或 gadget 停止证明。** `NONE→DEVICE` 会置位、`__set_mode` D→D + requested NONE 会清位但 gadget 仍在运行、run_stop(false) 什么都不做且 pre_run_stop 失败无回滚。候选 held/commit 必须把“控制器已停且禁止启动”和“QCOM 电源/路选状态”分开验证；电源状态仍需硬件证据。

**未证实/未覆盖（不要把离线结果外推）**：没有并发调度、锁序、IRQ 中断竞态或 UDC/Sysfs/PM 回调重入；`struct` 布局、寄存器地址和 QCOM 低层读写是合成桩；没有验证真实 `dwc3_gadget_init/exit`、`host_init/exit`、event buffer 失败、`dwc3_gadget_async_callbacks`、driver `disconnect()` 回调内重入或 `dwc3_runtime_resume` 的 pending_events；没有上机、PHY/GPIO/SEL/OE/BBM、两路 VBUS 防反灌、SS 隔离、对端断开或新枚举证据。旧结论仍成立：长边 SS 独立路径、GPIO29 两态开关和 VBUS 电源安全未证实，不能据此开展双伙伴在线交接；下一步优先把 held 状态机接到真实 PM/UDC/DC 生命周期并先复核本节 5 个失败点，若仍无法证明 HLT 与电源/线路隔离则保持 S1 拒绝换路。

## 4. 复跑（仓根，临时比较不覆盖证据）

```bash
set -euo pipefail
KDIR=/tmp/dwc3-v19-sashiko
rev=d369dafbe5e4a262f19df396cfe648a32e539383
a=kernel/usb/reports/artifacts
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
HOST_CC=cc python3 kernel/usb/scripts/hs-mux-h2-dd-interface.py \
  --tree "$KDIR" --rev "$rev" > "$t/cc.txt"
HOST_CC=clang python3 kernel/usb/scripts/hs-mux-h2-dd-interface.py \
  --tree "$KDIR" --rev "$rev" > "$t/clang.txt"
cmp "$t/cc.txt" "$t/clang.txt"
cmp "$t/cc.txt" "$a/dwc3-v19-h2-dd-interface-20261229/interface.txt"
grep -c '^CASE ' "$t/cc.txt"          # 51
tail -1 "$t/cc.txt"                  # SUMMARY failures=0
# 当前 DD 模型 / S1 回归（12 月 29 日旧日志不含 dd_capable）
python3 kernel/usb/scripts/hs-mux-h2-dd-model.py --output "$t/model.txt"
python3 -O kernel/usb/scripts/hs-mux-h2-dd-model.py --output "$t/model-O.txt"
cmp "$t/model.txt" "$t/model-O.txt"
cmp "$t/model.txt" "$a/dwc3-v19-h2-dd-model-20261230/cases.txt"
python3 kernel/usb/scripts/hs-mux-test.py "$KDIR" --rev "$rev"
for cc in cc clang; do
  HOST_CC="$cc" python3 kernel/usb/scripts/hs-mux-h2.py --tree "$KDIR" --rev "$rev" \
    --trace "$a/dwc3-v19-hwtest-window-20261229/device" \
    | diff -u "$a/dwc3-v19-h2-20261229/witnesses.txt" -
done
```

DD 复跑以[现行模型 58 例](../../../reliability-next/usb-recovery/reports/dwc3-v19-h2-dd-model-20261230.md)为准。以下保留 12 月 29 日实际结果：新夹具 `cases=51`、`SUMMARY failures=0`；新夹具 GCC/Clang diff 为空；旧模型普通/`-O` 均 `SUMMARY passed=39 failed=0 total=39` 且与归档 `cases.txt` 无差异；S1 `core: 45/45 passed`、`retry/reverse: 10/10 passed`；旧 H2 两编译器见证 diff 为空。未修改 v19/S1，未上机，未外发。
