# H2-C1 专用 lockdep 无关告警复核（2027-01-01）

## 结论先行

1. **QRTR：未解，但已有可审的最小实验补丁；未上游化、未部署。** `0004-qrtr-irqsave-prereq.patch` 将 `qrtr_tx_resume()` 对 `resume_tx.lock` 的 plain `spin_lock()` / `spin_unlock()` 改为 `spin_lock_irqsave()` / `spin_unlock_irqrestore()`。该锁的等待路径本来就使用 `spin_lock_irq()`，而 C1 现场在 QRTR/MHI hardirq 路径复现了 `IN-HARDIRQ-W -> HARDIRQ-ON-W`。补丁通过 `checkpatch.pl`（0 errors/warnings/checks），在干净的 Linux `v7.4-rc3` worktree 上以 arm64 配置独立编译 `M=net/qrtr modules` 通过。当前上游 master 的 `net/qrtr/af_qrtr.c` 仍保留同一 plain-lock 代码，未见该修复进入上游。
2. **devfreq/QoS：未解；归因已足够明确，属于上游长期存在的锁序/lockdep 图问题，不是 H2/DWC3 代码。** 现场完整栈是 `dev_pm_qos_update_request -> freq_qos_apply -> blocking_notifier_call_chain -> qos_min_notifier_call -> mutex_lock(&devfreq->lock)`，并且调用方持有全局 `dev_pm_qos_mtx` 与 `(c->notifiers)->rwsem`。lockdep 还报告 `&devfreq->lock -> subsys mutex#3 -> &(c->notifiers)->rwsem` 的反向链，形成 `&devfreq->lock -> ... -> notifier rwsem -> &devfreq->lock`。这与公开的 devfreq/PM-QoS 历史报告（2020、2023、2025）同构；当前上游相关 `devfreq.c` / `drivers/base/power/qos.c` 仍保留相同的回调和全局 mutex 结构。没有足够证据安全地在本仓修一个通用锁序；不能把“可能是 false positive”写成已修复或可忽略。
3. **C1 边界保持不变：** `gpu-devfreq-tune.service` 只允许作为 C1 专用 lockdep 实验的运行时隔离项；mask 后的 C1 只能声称“已执行的单口 held 路径保持 `debug_locks=1`”，不能声称整核 lockdep 干净。QRTR 补丁仍是 lab-only prerequisite，不作为生产件或上游提交。

## QRTR 证据与回归

### 现场证据

- 首次 C1 RAM boot 的 [原始 dmesg](artifacts/dwc3-v19-h2-c1-20261229/failed-boot1/ram-dmesg.log) 在 `33.593599 s` 报 `WARNING: inconsistent lock state`：
  `inconsistent {IN-HARDIRQ-W} -> {HARDIRQ-ON-W} usage`。
- 锁为 `&flow->resume_tx`，调用链为 `qrtr_endpoint_post -> qrtr_tx_resume`，再向下是 `qcom_smd_qrtr_callback -> qcom_glink_native_rx -> qcom_glink_smem_intr -> __handle_irq_event_percpu`；lockdep 明确记录 hardirq 路径使用了 `_raw_spin_lock`。
- 同一源文件的 `qrtr_tx_wait()` 和 `qrtr_tx_flow_failed()` 已使用 `spin_lock_irq()`。因此 `qrtr_tx_resume()` 的 IRQ-safe 版本是最小且与现有锁语义一致的实验修复，不改变数据结构或唤醒逻辑。

### 上游核对

- 本仓构建基线的源树是 `aebb72744764`（Linux `v7.4-rc3`）；基线 `net/qrtr/af_qrtr.c` SHA-256：
  `a4c27974417b4fb2dcbcab25a9f8e69cbc3bad3b424104a3b5ef4a81ed13f138`。
- 2027-01-01 从 kernel.googlesource 的 Torvalds `master` 读取同一文件，相关文件 SHA-256 仍为上述值，且 `qrtr_tx_resume()` 仍是：

  ```c
  spin_lock(&flow->resume_tx.lock);
  flow->pending = 0;
  spin_unlock(&flow->resume_tx.lock);
  ```

- 可检索的 QRTR 上游变更（包括 2026 年 MHI/节点 ID 工作）未包含该锁修复；因此当前决策是**保留补丁作为 C1 试验前置，不外发、不提交上游**。若后续要上游，应另开 netdev 评审，补充 hardirq/tasklet 入口证明和真实 QRTR 回归，不把 H2 实验 patch 直接改成正式提交。

### 独立回归

在 `/tmp/elden-qrtr-regress-20270101` 的干净 detached worktree 上：

```text
base: v7.4-rc3 / aebb72744764
apply: kernel/usb/patches/h2-held-c/0004-qrtr-irqsave-prereq.patch
checkpatch: total 0 errors, 0 warnings, 0 checks (13 lines checked)
prepare: olddefconfig + prepare + modules_prepare PASS
build: make ARCH=arm64 CROSS_COMPILE='ccache aarch64-linux-gnu-' \
       O=/tmp/elden-qrtr-regress-20270101-out M=net/qrtr modules -j4 PASS
```

该回归证明补丁可应用、可编译，**不等于真机 QRTR 中断压力或全局 lockdep 已通过**；真机独立回归仍未上机。

## devfreq/QoS 证据与最小复现

### 现场栈

[原始 dmesg](artifacts/dwc3-v19-h2-c1-20261229/failed-lockdep-devfreq/ram-dmesg.log) 在 `52.174602 s` 报告：

```text
held:     &(c->notifiers)->rwsem       blocking_notifier_call_chain
acquire:  &devfreq->lock               qos_min_notifier_call
held:     dev_pm_qos_mtx               dev_pm_qos_update_request
chain:    &devfreq->lock -> subsys mutex#3 -> &(c->notifiers)->rwsem
```

当前任务是 `gpu-devfreq-tun/4320`，用户态写入 `/sys/class/devfreq/.../min_freq`。完整关键路径为：

```text
gpu-devfreq-tune
  -> min_freq_store
  -> dev_pm_qos_update_request
  -> __dev_pm_qos_update_request
  -> apply_constraint
  -> freq_qos_apply
  -> pm_qos_update_target
  -> blocking_notifier_call_chain   [c->notifiers->rwsem]
  -> qos_min_notifier_call
  -> qos_notifier_call
  -> mutex_lock(&devfreq->lock)
```

同一专用核的另一路 lockdep 历史来自 UFS devfreq monitor：

```text
devfreq_monitor
  -> devfreq_update_target
  -> devfreq_set_target
  -> ufshcd_devfreq_target
  -> ufshcd_devfreq_scale
  -> mutex_lock(&shost->scan_mutex)
```

该 warning 在执行任何 H2 fault 之前触发，且任务名、sysfs 写入点、UFS devfreq 目标路径都与 USB held 状态无关。它使 `debug_locks=0`，所以 C1 gate 选择 mask 服务，而不是把该轮算入 lockdep 结果。

### 源码归因

当前上游 `drivers/devfreq/devfreq.c` 仍有：

```c
static int qos_notifier_call(struct devfreq *devfreq)
{
        mutex_lock(&devfreq->lock);
        err = update_devfreq(devfreq);
        mutex_unlock(&devfreq->lock);
        ...
}
```

当前上游 `drivers/base/power/qos.c` 仍在 `dev_pm_qos_update_request()` 持有全局 `dev_pm_qos_mtx`，并在 `freq_qos_apply()` 中同步调用 blocking notifier chain；notifier 回调因此在 QoS 全局锁和 notifier rwsem 语境中进入 `qos_min_notifier_call()`。这足以重建现场的最小锁图：

```text
路径 A（QoS 更新）： dev_pm_qos_mtx
                      -> notifier rwsem
                      -> devfreq->lock

路径 B（devfreq/初始化或设备回调中学习到的顺序）：
                      devfreq->lock
                      -> ...
                      -> dev_pm_qos_mtx / notifier rwsem
```

公开历史材料与本次现场同构：

- 2020 年 PM/devfreq QoS 设计讨论已明确指出：PM QoS notifier 在全局 `dev_pm_qos_mtx` 下执行且需要 `devfreq->lock`，注册路径也会触及同一锁；
- 2023 年 drm/msm devfreq lockdep 讨论再次报告 `&devfreq->lock -> dev_pm_qos_mtx -> &(c->notifiers)->rwsem`，并将部分报告视为需要审慎处理的 false warning；
- 2025 年 UFS clkscale 讨论仍出现同类 `devfreq->lock` 与 notifier rwsem 反向依赖。

因此，最小复现已经由**现场真实 sysfs 写入 + lockdep 完整栈**给出；它不是推测性的 grep 归因。另一方面，现有材料不能区分“可真实死锁的锁序”与“由初始化/回调跨层持锁造成的 lockdep 保守图”，也没有证明一个本仓局部改动能安全消除所有调用方。决策：**不在 H2 分支私修 devfreq/QoS，不把 warning 归因给 USB，不继续扩大真机实验；保留隔离和残余风险声明。**

## C1 报告更新与验收边界

- 主 C1 报告 `dwc3-v19-h2-c1-20261229.md` 的 A2/A3 已链接本报告；原始 failed-boot 与 failed-lockdep-devfreq 证据仍保留原位。
- A1/F0/F1 因果报告继续引用同一 C1 QRTR 前置和 `systemd.mask=gpu-devfreq-tune.service`，不把 mask 写成修复。
- 不部署、不刷写、不启用 timeout1、不开放双伙伴或物理换路。

验收：

```sh
perl kernel/cache/build/elden-tree/scripts/checkpatch.pl --no-tree --no-signoff \
  kernel/usb/patches/h2-held-c/0004-qrtr-irqsave-prereq.patch
  # total: 0 errors, 0 warnings, 0 checks, 13 lines checked

# 独立 QRTR 编译回归已在 /tmp 完成；临时 worktree/output 已清理
sha256sum kernel/usb/patches/h2-held-c/0004-qrtr-irqsave-prereq.patch
```

## 观测截止与残余风险

- QRTR：补丁编译通过；**未上机、未部署、未上游化，真机独立回归未解**。
- devfreq/QoS：现场归因和最小锁图已完成；**通用修复未解，C1 仍只在运行时 mask 后观察，整核 lockdep 干净未证实**。
- 主 H2-C1 的 fenced 重启/回生产结论不因本报告改变；仍以 A1 因果报告的 F0/F1 证据边界为准。
