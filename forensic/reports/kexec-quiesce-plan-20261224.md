# kexec 退出链接入 iris/PAS quiesce 的实现方案（调研，2026-12-24）

> taskboard `t-20261224-756996`（board `y700-elden-bfe91ed6`）· 只调研，未改内核代码/未碰设备/未刷盘/未发上游
> 上游对照树：`kernel/cache/wt/lts-74`（HEAD `573185765`，基点 `3ea99c849`）；日常线 `kernel/general/patches/current-tree` → `pristine-7.3.6`（iris 同样无 `.shutdown`）

## 0. 一页结论

1. **接入点：给 `qcom_iris` 平台驱动加 `.shutdown`**（`iris_probe.c:461-468` 增 `.shutdown = iris_shutdown`，实现 = `cancel_delayed_work_sync(sys_error_handler)` + `iris_core_deinit(core)`）。理由：kexec（非 preserve_context）退出链已走 `kernel_kexec() → kernel_restart_prepare() → device_shutdown()`（`kernel/kexec_core.c:1209`、`kernel/reboot.c:110-116`、`drivers/base/core.c:4877`），`device_shutdown()` 只调驱动 `.shutdown`；iris 只定义了 `.remove`（`iris_probe.c:463`），**这是唯一缺口**。同门驱动 `venus` 已有同形 `.shutdown`（`venus/core.c:630-638` + `:1261`）可照抄形状。
2. **必须同时落一枚前置补丁（否则 `.shutdown` 会把 kexec 卡死）**：本树 `iris_vpu_power_off()` 在 `core->lock` 内调 `disable_irq()`（`iris_vpu_common.c:243`，调用者在 `iris_core.c:14-34` 持锁）→ 等 `iris_hfi_isr_handler()` 完成，而该 handler 自己抢 `core->lock`（`iris_hfi_common.c:100-107`）→ 死锁（本机已实测到 `__synchronize_irq ← disable_irq ← iris_vpu_power_off ← iris_core_deinit ← iris_remove` 的 D 态栈）。**上游正在修这枚**（Vishnu Reddy `media: qcom: iris: Fix IRQ synchronization during power-off`，v1→v4；含 `Tested-by: Joonhoe Kim # Kaanapali`，同族 Lenovo Y700 Gen 5 复现同一 `__synchronize_irq` 死锁）。最小等价改动 = `disable_irq → disable_irq_nosync`（见 §2 P1）。
3. **验证判据**：QEMU 只能判「编译/启动/`.shutdown` 被调到」（QEMU 无 VPU/TZ/XPU），**语义必须上机**；真机 PASS = 旧核 iris 会话存活（`/dev/video*` 已 open 过）→ `kexec-boot.sh` 暖启 → 新核 `modprobe qcom_iris` rc=0 + 显式 `open /dev/video*` rc=0 + 存活 ≥5 s（建议 30 s）+ 无新 `/var/crash` + 无 external abort；**必须带阴性对照**（同 Image 去掉 `.shutdown` 必须复现 `run9` 的 abort；连续 ≥10 轮，单次样本无效）。
4. **未证实项（不得写成已解决）**：a/b 实验的 a 是完整 `rmmod`（= `iris_fw_unload` + `iris_vpu_power_off` + `iris_hfi_queues_deinit`），**没有把「只走 `qcom_pas_shutdown`」与「VPU 下电」分离过**；被拒层级（TZ/XPU vs PAS/IOMMU 所有权）未定位、未测 `qcom_scm_assign_mem`/unprotect；D 态已由上游代码分析解释但本机未抓 live 栈验证修后不再 D。

---

## 1. ① quiesce 可用接入点（`file:line` 证据）

### 1.1 退出链实际调用序列（lts-74 源码）

```
kernel_kexec()                                   kernel/kexec_core.c:1155
  └─ if (!preserve_context) liveupdate_reboot()  kernel/kexec_core.c:1166-1169  → 直接 return 0（见 1.3-E）
  └─ kernel_restart_prepare("kexec reboot")      kernel/kexec_core.c:1209       → kernel/reboot.c:110-116
        ├─ blocking_notifier_call_chain(reboot_notifier_list, SYS_RESTART)      reboot.c:112
        ├─ usermodehelper_disable()                                            reboot.c:114
        └─ device_shutdown()                                                   reboot.c:115 → drivers/base/core.c:4877
              └─ 逆序遍历 devices_kset，调 dev->driver->shutdown（存在时）      core.c:4886-4893
  └─ syscore_shutdown()                          kernel/kexec_core.c:1211
  └─ machine_shutdown()                          kernel/kexec_core.c:1221
  └─ machine_kexec()
```

- `device_shutdown()` 遍历方向 = **后注册先关**（`core.c:4886-4893` 取 `devices_kset->list.prev`）。`qcom_scm` 是 `subsys_initcall`（`qcom_scm.c:2910-2913`），`qcom_iris` 是 `module_platform_driver`（`iris_probe.c:471`，设备侧为 `qcom-iris.ko`）⇒ iris 设备更晚入表 ⇒ **iris 的 `.shutdown` 先于 `qcom_scm_shutdown`**。这一条是「`.shutdown` 里调 `qcom_pas_shutdown` 能拿到有效 `ops_ptr`」的前提（见 §4 未证实 #4 的兜底要求）。

### 1.2 候选接入点对照（已评估，非全部推荐）

| # | 候选点 | 位置 | 判定 |
|---|---|---|---|
| A | **`qcom_iris_driver.shutdown`** | `iris_probe.c:461-468`（增 `.shutdown`） | **推荐**。upstream 形状（`venus/core.c:630-638` + `:1261`、`adreno_device.c:293-296/413`、`ath12k/ahb.c:553/1169` 同形）；在 `device_shutdown()` 内、`syscore_shutdown()` 之前，进程上下文可睡、可拿锁、可跑 runtime PM |
| B | iris 内 `register_reboot_notifier()` | `kernel/reboot.c:128`；回调在 `reboot.c:112`，**早于** `device_shutdown()` | 可行且更早（设备/时钟/PM 全在），但不是驱动退出链常规形状；需 `unregister` 配对 + 只在 `SYS_RESTART` 生效；作为 A 的「hang 时的退路」备选 |
| C | `qcom_scm_shutdown()` | `qcom_scm.c:2874-2879`（`.shutdown` 在 `:2902`） | **否**。它只做 `qcom_scm_set_download_mode(NODUMP)` + `qcom_pas_ops_unregister()`，**不含任何按 PAS 的 shutdown**；且它跑在 iris 之后（先关设备先跑），unregister 之后 `qcom_pas_shutdown()` 立即 `-ENODEV`（`qcom_pas.c:231-238`） |
| D | `syscore_shutdown()` / `machine_shutdown()` | `kexec_core.c:1211/1221` | **否**。此时中断/部分子系统已关，不要在此做 `mutex`/runtime PM/SCM 调用 |
| E | `liveupdate_reboot()` | `kexec_core.c:1166-1169` → `luo_core.c:220-234` | **否**。`!liveupdate_enabled()` 即 `return 0`（`luo_core.c:224-225`）；`luo_file.c:435` 的「final opportunity to quiesce device」是 LUO 文件 handler 的 `.freeze()`，只对已 preserve 的 handover 文件生效，与本路径无关 |
| F | `kernel_kexec()` 里直接调导出符号 | 仓库先例 vk153 `gic_its_quiesce_for_kexec()`（`kernel/build/versions/vk-registry.tsv:257`） | 仅作**实验探针**，不作长期方案：改公共代码、要导出符号、与 `device_shutdown()` 重复，不如 A 可上游化 |

### 1.3 iris 侧「quiesce 等价路径」现状（=rmmod 链路，逐行）

```
iris_remove(pdev)                     iris_probe.c:246-266
  cancel_delayed_work_sync(&core->sys_error_handler)      :253
  iris_core_deinit(core)                                  :255   ← 核心
  video_unregister_device(vdev_dec/vdev_enc)              :257-258   （shutdown 不需要）
  v4l2_device_unregister(&core->v4l2_dev)                 :260       （shutdown 不需要）
  iris_unreserve_iova_region(dev, iova_state)             :262       （shutdown 不需要）
  mutex_destroy(&core->lock)                              :264       （shutdown 不需要）

iris_core_deinit(core)                iris_core.c:14-34
  pm_runtime_resume_and_get(dev)                          :18   → 失败仅置 ret，不 return
  mutex_lock(&core->lock)                                 :20
  if (state != IRIS_CORE_DEINIT) {
      iris_fw_unload(core)                                :22   → 返回值被丢弃！（见 §2 P2 说明）
      if (!ret) iris_vpu_power_off(core)                  :24-25
      iris_hfi_queues_deinit(core)                        :27
      state = IRIS_CORE_DEINIT                            :28
  }
  mutex_unlock(&core->lock)                               :30
  if (!ret) pm_runtime_put_sync(dev)                      :32-33

iris_fw_unload(core)                  iris_firmware.c:258-261 → return qcom_pas_shutdown(IRIS_PAS_ID /*9*/)
iris_vpu_power_off(core)              iris_vpu_common.c:235-244
  iris_opp_set_rate(dev, 0)                               :237
  vpu_ops->power_off_hw(core)                             :238  → iris_vpu_power_off_hw :226
  vpu_ops->power_off_controller(core)                     :239  → 含 LPI 握手 poll（有超时上限）
  iris_unset_icc_bw(core)                                 :240
  if (!iris_vpu_watchdog(core, core->intr_status))
      disable_irq(core->irq)                              :241-243  ← 死锁源（P1）
iris_hfi_queues_deinit(core)          iris_hfi_queue.c:292-317（dma_free_attrs）
```

- `qcom_pas_shutdown()` 分发：`qcom_pas.c:231-238` → `ops_ptr->shutdown(...)`；`ops_ptr == NULL` ⇒ `-ENODEV`。
  SCM 后端：`qcom_scm.c:934-961`（`QCOM_SCM_SVC_PIL / QCOM_SCM_PIL_PAS_SHUTDOWN`，`args[0]=pas_id`），注册在 `qcom_scm.c:984-993`（`.shutdown = qcom_scm_pas_shutdown`）。
  TEE 后端：`qcom_pas_tee.c:398-407`（`.shutdown = qcom_pas_tee_shutdown`）。
- `iris_fw_load()`：`iris_firmware.c:225-255`：`iris_load_fw_to_memory()`（`:204 memremap(MEMREMAP_WC)` + `:210 memset(mem_virt,0,res_size)` —— **就是 run9 的 fault 点**）→ `qcom_pas_auth_and_reset(IRIS_PAS_ID)`（`:236`）→ 逐条 `qcom_scm_mem_protect_video_var(...)`（`:244`，失败时 `qcom_pas_shutdown` 回退 `:250`）。
- **iris 没有任何 unprotect 调用**：全树 `mem_protect_video_var` 的调用者只有 `iris_firmware.c:244` 与 `venus/firmware.c:258`（SCM 定义在 `qcom_scm.c:1207-1229`）；`qcom_scm_assign_mem` 不在 iris 路径上。

---

## 2. ② 改动面与最小补丁草案

> 只给设计与草案，不改代码。落点：`kernel/cache/wt/lts-74/drivers/media/platform/qcom/iris/`。

### P1（前置必需）IRQ 同步修复 —— 先消灭 `disable_irq` 死锁

本树现状：`iris_vpu_power_off()` 在 `core->lock` 内调 `disable_irq()`（`iris_vpu_common.c:243`），必需修；否则 `.shutdown` 会把**整个 kexec 挂在 D 态**（比现在更糟：现在只是暖启新核 panic，而 shutdown 死锁会让 kexec 永不到达 `machine_kexec`，只能 sysrq-b/断电）。

- 方案 P1-a（最小，与上游 1/3 同义）：
  ```diff
  --- a/drivers/media/platform/qcom/iris/iris_vpu_common.c
  @@ void iris_vpu_power_off(struct iris_core *core)
     if (!iris_vpu_watchdog(core, core->intr_status))
  -      disable_irq(core->irq);
  +      disable_irq_nosync(core->irq);
  ```
  已知副作用：`iris_hfi_isr()`（`iris_hfi_common.c:93-98`）自己在 hard handler 里 `disable_irq_nosync`、threaded handler 里 `enable_irq`（`:115-116`）⇒ 改成 nosync 后 disable 深度可能不平衡 —— 这正是上游 2/3 要解决的点。
- 方案 P1-b（推荐，跟上游整套 v4/3 枚）：`1/3` revert `disable_irq`；`2/3` 改 `IRQF_ONESHOT` + 去掉 hard handler + watchdog 中断改寄存器 mask（`iris_probe.c:314-320`、`iris_hfi_common.c:93-119`、`iris_vpu_common.c:135-145/249`）；`3/3` 断电后 IRQ handler 不再碰寄存器。
  上游现状：`[PATCH v4 2/3] media: qcom: iris: Fix IRQ disable depth imbalance on watchdog interrupt`（2026-12-03，含 `Reviewed-by: Bryan O'Donoghue`，同族 Y700 Gen 5 60/60 通过）。**本树仍是 pre-fix 代码**（`iris_vpu_common.c:243` 为 `disable_irq`）。

### P2（主改动）`iris` 加 `.shutdown`

```diff
--- a/drivers/media/platform/qcom/iris/iris_probe.c
+++ b/drivers/media/platform/qcom/iris/iris_probe.c
@@ static int iris_probe(struct platform_device *pdev)
...
+static void iris_shutdown(struct platform_device *pdev)
+{
+	struct iris_core *core = platform_get_drvdata(pdev);
+
+	if (!core)
+		return;
+
+	cancel_delayed_work_sync(&core->sys_error_handler);
+	iris_core_deinit(core);
+}
+
 static struct platform_driver qcom_iris_driver = {
 	.probe = iris_probe,
 	.remove = iris_remove,
+	.shutdown = iris_shutdown,
 	.driver = { ... },
 };
```

设计要点（草案口径）：
1. **只做 quiesce，不做 unregister**：不调 `video_unregister_device`/`v4l2_device_unregister`/`iris_unreserve_iova_region`/`mutex_destroy`（`device_shutdown()` 之后就是 `machine_kexec()`，没人再用这些；照 `venus_core_shutdown` 的形状：`pm_runtime_get_sync → venus_shutdown → venus_firmware_deinit → pm_runtime_put_sync`）。
2. **幂等**：`iris_core_deinit()` 有 `state != IRIS_CORE_DEINIT` 门（`iris_core.c:21`），重复调用无害；`cancel_delayed_work_sync` 也可重复。
3. **返回值别吞**：`iris_core_deinit()` 把 `iris_fw_unload()` 的 rc 丢了（`iris_core.c:22`）。建议在 P2 里（或单独一枚）改成捕获并 `dev_warn/dev_err`：
   `rc = iris_fw_unload(core); if (rc) dev_err(core->dev, "PAS shutdown failed: %d\n", rc);`
   —— 否则 `qcom_pas_ops_unregister` 抢先（§4 #4）或 TZ 拒答时会**静默失败**，而症状要等到新核 panic 才知道。
4. **顺序风险（需上机确认，不改设计）**：`iris_core_deinit()` 是 **先 `qcom_pas_shutdown`（TZ 停 remote）再 `iris_vpu_power_off`（HLOS 写 VPU 寄存器 + LPI poll）**（`iris_core.c:22-25`）。rmmod 路径实测 rc=0（对照 a），但 `.shutdown` 语境下（`device_shutdown` 于 `usermodehelper_disable()` 之后、genpd/icc/opp 的 provider 尚未关）应等价；LPI 握手有 poll 上限（`iris_vpu_power_off_controller` 内 200×2000 µs 量级），不会无限等。
5. **不引入 `qcom_scm_mem_protect_video_var` unprotect**：a/b 实测（见 §3 引用）在**无 unprotect** 的情况下暖启正常 ⇒ 现阶段不加；若上机 SUSPECT 失败再单独立项调查 SCM unprotect/assign_mem（§4 #2）。
6. **可选的通用化（不推荐现在做）**：在 `qcom_pas.c` 加「已注册 PAS 客户端的 shutdown 回调列表」，让 `qcom_scm_shutdown` 统一关停 —— 现无客户端注册表、也无上游先例（`qcom_pas.c:279-300` 只有单个 `ops_ptr`），超范围。

改动面计数：P2 = 1 文件 +≈18 行（新增 2 个函数/1 个字段）；P1-a = 1 行；P1-b = 5 文件 +17/-15（上游 v4 2/3 实测统计）。

---

## 3. ③ 验证判据

> 仓库硬规则：要烧设备/`fastboot`/人肉看屏的验证，先写一条 QEMU 对照（`device/scripts/qemu-full-chain-smoke.sh`，单轮 ~35 s）；QEMU 判不了的面显式写「需上机」；禁止无设备证据写「已修复」；间歇性故障单次样本无效。

### 3.1 QEMU 对照（能判 / 不能判）

- **能判（PASS 判据）**：
  - `KDIR=… kernel/build/scripts/build-kernel.sh Image modules` rc=0（P1/P2 后 0 warning，符号守卫 OK）。
  - `qemu-full-chain-smoke.sh` rc=0：内核启动到用户态；dmesg 出现已加的一次性探针（建议 P2 内 `dev_info(core->dev, "iris shutdown quiesce state=%d\n", ...)` 或 `pr_info`，只在 `.shutdown` 里打一次）——需用**可触发 device_shutdown 的路径**（`reboot -f` / `kexec -e` 到空 initrd）来证明 `.shutdown` 被调到。
  - `.shutdown` 无 D 态/无 lockdep splat/无 WARN（`CONFIG_PROVE_LOCKING` 下 `iris_vpu_power_off` 的锁序）。
- **不能判（必须写「需上机」）**：
  - 真实 VPU/TZ/PAS/XPU 行为（QEMU 无 `qcom_iris` 设备、无 SCM/PAS）；
  - `qcom_pas_shutdown` 是否真被 TZ 接受（`res.result[0]`）；
  - 暖启新核 `memset(video@9c300000)` 是否还会 external abort（事故本体）。

### 3.2 真机 PASS 判据（一轮）

前置：设备现态按 `device/scripts/device-ctl who` 判（平板恒在 Linux，`ssh 192.168.7.1`）；旧核冷启且 `qcom_iris` 已加载绑定，并**已 open 过 `/dev/video*`**（保证旧核跑过 `iris_fw_load`：`qcom_pas_auth_and_reset(9)` + `qcom_scm_mem_protect_video_var`）。

- **P1（旧核退出侧）**：`kexec-boot.sh`（`kernel/power/scripts/kexec-boot.sh --image … --dtb … --initrd device/out/ramdisk-vk181-working.cpio.gz --command-line "<旧核 cmdline> kexec_target=1"`）在**无 `rmmod`、无 blacklist** 的前提下完成；旧核 dmesg/pstore 有 `.shutdown` 探针行且无 `synchronous external abort`；kexec→新核的时间预算不劣化（对照无补丁时的 `kexec→panic→kdump→回旧核 ≈24 s`，`run9-run.log`；`.shutdown` 单次耗时建议记 `ktime` 或看 dmesg 时间戳差）。
- **P2（新核暖启侧）**：`modprobe qcom_iris` rc=0；显式 `open` 新建的 `/dev/video*` rc=0（照 `run11-irisprobe.sh` 的形状，别只靠 udev `v4l_id`）；`survived_5s` 出现（建议 ≥30 s）；`/var/crash` **无新增条目**；新核 dmesg 无 `external abort`/`Internal error`；`/proc/modules` 有 iris、driver 绑定=`qcom-iris`。
  （判据取自对照 a/b 的成功读数：`run10a-irisprobe.log` `survived_5s uptime=15.13`、`run11b-irisprobe.log` `open_rc=0 @10.48`/`survived_5s uptime=15.49`。）
- **P3（不回归 rmmod）**：`rmmod qcom_iris` rc=0 且**不再卡 D**（`ps -eo comm | grep -cx` 与 `/proc/<pid>/status` State 检查；P1-a 或 P1-b 生效后必须验证）。
- **P4（轮次）**：连续 ≥10 轮（建议 20 轮）「旧核加载 iris → kexec → 新核 modprobe+open」全过才可结「已修复」；上游同族设备的同类回路是 4/20 复现、修后 60/60，故单次 PASS 无效。

### 3.3 阴性对照（必跑，否则不算因果）

| 对照 | 设置 | 期望 |
|---|---|---|
| N1（**主阴性**） | 同 `lts-74` 树、同 dtb/initrd/cmdline，**去掉 P2**（或 P2 内 `if (0)` 提前 return）重编 Image | **必须复现** `run9` 形状：`modprobe qcom_iris` rc=0 后 ~11 ms 出 `synchronous external abort`，栈 `__pi_memset_generic ← iris_fw_load ← iris_core_init ← iris_open ← v4l2_open`，`x25=0x9c300000` |
| N2（P1 阴性） | 只在 P2（保留原 `disable_irq`）上机 | 期望 `.shutdown` 挂 D 态 / kexec 不落地（证实 P1 是必需前置：`__synchronize_irq ← disable_irq ← iris_vpu_power_off ← iris_core_deinit`） |
| N3（a/b 复现，已有基线） | 旧核 `rmmod qcom_iris` 或 `blacklist qcom_iris` + 不做 `.shutdown` 改动 | 仍 PASS（`run10a/run11b`），确认「残留源 = 旧核 iris/PAS 会话」定义未漂移 |
| N4（模块未加载） | 旧核 `blacklist qcom_iris`（`.shutdown` 无设备可调） | 暖启 PASS，`.shutdown` 探针不出现（证明探针不是噪声） |

判据口径：N1 必须 FAIL（abort）、N3/N4 必须 PASS。

---

## 4. ④ 未证实项（显式列出，不得写成结论）

1. **「rmmod 只走 `qcom_pas_shutdown` 为何足够」——表述本身不成立 / 未隔离。**
   - 对照 a 的 `rmmod` 走的是完整 `iris_core_deinit()`：`iris_fw_unload`（= `qcom_pas_shutdown(9)`）+ `iris_vpu_power_off`（VPU 硬件下电 + OPP/icc/disable_irq）+ `iris_hfi_queues_deinit`（`iris_core.c:14-34`）。`forensic/reports/kexec-warm-boot-panic-test-20261222.md:189` 写「退出侧 `qcom_pas_shutdown` 已足以…」是**推断，不是隔离证据**。
   - 要证实「PAS shutdown 单独就够」，需一枚隔离实验：`.shutdown`（或临时模块）只调 `iris_fw_unload(core)` 不调 `iris_vpu_power_off()`，看暖启是否仍 PASS。
   - 反之也可能「VPU 下电（关 PD/时钟/LPI）」才是让 `video_mem` 可写的关键 —— 这两种假设都未被区分。

2. **被拒/被保护的层级未定位（TZ/XPU 保护 vs PAS/IOMMU 所有权）。**
   - 事实层面：fault 是 CPU（`v4l_id`/`__pi_memset_generic`）写 `video@9c300000`（DT `no-map` 预留 8 MiB）被拒绝（`0x96000010`）。
   - 未测：`qcom_scm_assign_mem`、任何 unprotect（全树除 `mem_protect_video_var` 外无 iris 侧 MP 调用）；未测「暖启前把 `video_mem` 的保护清掉」是否等价于 `qcom_pas_shutdown`；未确认 `QCOM_SCM_PIL_PAS_SHUTDOWN` 是否顺带让 TZ 归还 XPU/MPU 权限（`qcom_scm.c:934-961` 只看得到 SCM 调用本身，其内部语义不可见）。
   - 因此**不能断言**「只需 PAS shutdown 不需 unprotect」；只能断言「a/b 实测形状（含 VPU 下电）下不需要」。

3. **一次 `rmmod` 卡 D 态的原因：已由上游解释，本机未抓栈验证修后行为。**
   - 本机观测（`…panic-test-20261222.md:170`）：`__synchronize_irq ← disable_irq ← iris_vpu_power_off ← iris_core_deinit ← iris_remove`，sysrq-b 恢复。
   - 上游解释（direct evidence，commit message）：`iris_vpu_power_off()` 持 `core->lock` 调 `disable_irq()`，threaded handler `iris_hfi_isr_handler()` 需 `core->lock` 才能推进 ⇒ `disable_irq()` 的 `__synchronize_irq()` 等 handler、handler 等锁 = 死锁；上游 1/3 与 2/3 即为此；同族设备 `Tested-by: Joonhoe Kim # Kaanapali`（Lenovo Y700 Gen 5，TB323FU）报「rmmod waits in `__synchronize_irq()`, IRQ thread in `iris_hfi_isr_handler()` waits for `core->lock`；round 4 of 20；修后 60/60」。
   - 仍未证实：本机那一次是否**唯一**原因（如是否叠加残留 IRQ 态/`intr_status` 陈旧）；P1-a（仅 `disable_irq_nosync`）在本机是否不再 D 且不引入 disable 深度失衡（需 P3 实测）。

4. **`.shutdown` 与 `qcom_scm_shutdown()` 的相对次序未在设备上验证。**
   - 推演（researcher inference）：`device_shutdown()` 逆序遍历 ⇒ 晚注册的 iris 先关，scm 后关 ⇒ `ops_ptr` 有效。
   - 若实测相反（如 iris 被编成 built-in 排在 scm 之后、或 DPM 表顺序异常），`qcom_pas_shutdown()` 得到 `-ENODEV`（`qcom_pas.c:231-238`）且当前会被静默；需靠 §2 P2 要点 3 的 `dev_err` 抓出。

5. **`.shutdown` 语境下 runtime PM / genpd / icc / OPP 是否仍可用。**
   - `iris_core_deinit()` 先 `pm_runtime_resume_and_get()`（`iris_core.c:18`）再 `pm_runtime_put_sync()`（`:32-33`）；`venus_core_shutdown` 同形（`venus/core.c:630-638`），但本机设备侧该序被哪些 provider 关掉、`iris_opp_set_rate(dev, 0)`/`iris_unset_icc_bw` 会不会因 provider 已下电而报错，未验证。

6. **暖启新核无串口 / `kexec-boot.sh` 判据等旁支未修**（本任务外，但影响取证）：`i2c@a94000` geni_i2c tx DMA `-5` → `a600000.usb` deferred → 无 `ttyGS0`；`kexec-boot.sh` 假绿回退判据与 `/var/tmp/kexec-$$` 残留（`…panic-test-20261222.md:171/223`）。

---

## 5. 证据与指针

- 本机事故与 a/b 对照：`forensic/reports/kexec-warm-boot-panic-test-20261222.md` §7（run9 栈，L83-149）、§8.2（判定/异常观察，L165-171）、§8.5（a/b，L178-191）、§9（结案，L206-226）；artifacts `device/reports/artifacts/kexec-warm-test-20261222/{run9-dmesg-kdump.txt,run10a-*.log,run11b-*.log,run11-irisprobe.sh}`。
- pitfalls：`device/pitfalls/sessions/952-kexec-暖启-iris-external-abort-根因-旧核-iris-PAS-会话未-quiesce-rmmod-或旧核启动禁-iris-后暖启正常.md`。
- [后继实测](../../kernel/reliability-next/iris-shutdown/reports/iris-kexec-quiesce-20261227.md#L54-L66)：独立冷→暖 10/10，不代签连续暖启；4 次串联均在第二次过渡后回生产。
- 内核源码（`kernel/cache/wt/lts-74`；日常线 `pristine-7.3.6` 同样无 `.shutdown`）：
  - `drivers/media/platform/qcom/iris/iris_probe.c:246-266`(`iris_remove`)、`:268-275`(`iris_sys_error_handler`)、`:314-320`(threaded IRQ)、`:461-468`(driver 结构，**:463 `.remove`**)、`:471`(`module_platform_driver`)
  - `drivers/media/platform/qcom/iris/iris_core.c:14-34`(`iris_core_deinit`)、`:53+`(`iris_core_init`)
  - `drivers/media/platform/qcom/iris/iris_firmware.c:16`(`IRIS_PAS_ID 9`)、`:204/210`(memremap+memset)、`:225-255`(`iris_fw_load`，`:236` auth_and_reset、`:244` mem_protect_video_var)、`:258-261`(`iris_fw_unload`)
  - `drivers/media/platform/qcom/iris/iris_vpu_common.c:126`(`iris_vpu_watchdog`)、`:138`(`iris_vpu_prepare_pc`)、`:226`(`iris_vpu_power_off_hw`)、`:235-244`(`iris_vpu_power_off`，**:243 `disable_irq`**)
  - `drivers/media/platform/qcom/iris/iris_hfi_common.c:93-98`(`iris_hfi_isr`)、`:100-119`(`iris_hfi_isr_handler`，`:107` `mutex_lock(&core->lock)`)
  - `drivers/media/platform/qcom/iris/iris_hfi_queue.c:292-317`(`iris_hfi_queues_deinit`)
  - `drivers/firmware/qcom/qcom_pas.c:170-238`(`qcom_pas_auth_and_reset`/`qcom_pas_shutdown`)、`:279-300`(`ops_register/unregister`)
  - `drivers/firmware/qcom/qcom_scm.c:934-961`(`qcom_scm_pas_shutdown`)、`:984-993`(`qcom_pas_ops_scm`)、`:1207-1229`(`qcom_scm_mem_protect_video_var`)、`:2874-2879` + `:2900-2910`(`qcom_scm_shutdown` + `.shutdown` 挂载)、`:2910-2913`(`subsys_initcall`)
  - `drivers/media/platform/qcom/venus/core.c:630-638` + `:1261`(`venus_core_shutdown` 参照）、`venus/firmware.c:230-290`(`venus_shutdown` / `venus_firmware_deinit`)
  - `kernel/kexec_core.c:1155`(`kernel_kexec`)、`:1166-1169`(liveupdate_reboot)、`:1209/1211/1221`；`kernel/reboot.c:110-116`、`:128`；`drivers/base/core.c:4877-4893`(`device_shutdown`)
  - `kernel/liveupdate/luo_core.c:220-234`（`liveupdate_reboot` 未启用即 return 0）
- 上游（web，direct evidence）：
  - `[PATCH v2 1/3] Revert "media: qcom: iris: use disable_irq() during power-off"` — https://patchew.org/linux/20261111-fix-disable-irq-safely-v2-0-8e13f68c2ef9@oss.qualcomm.com/20261111-fix-disable-irq-safely-v2-1-8e13f68c2ef9@oss.qualcomm.com/ （commit message 给出死锁机理与 `Fixes: b9c2215bdedc9c`）
  - `[PATCH v4 2/3] media: qcom: iris: Fix IRQ disable depth imbalance on watchdog interrupt` — https://patchew.org/linux/20261203-fix-disable-irq-safely-v4-0-2774a9e036b2@oss.qualcomm.com/20261203-fix-disable-irq-safely-v4-2-2774a9e036b2@oss.qualcomm.com/ （`IRQF_ONESHOT` 方案，`Reviewed-by: Bryan O'Donoghue`）
  - `Re: [PATCH 2/2] media: qcom: iris: Wait for threaded IRQ completion during power-off` — https://lkml.iu.edu/2611.0/04480.html （Joonhoe Kim，Lenovo Y700 Gen 5 / TB323FU / Kaanapali，同死锁 4/20→修后 60/60）
- 检索口径：`git grep`（排除 `kernel/cache`）；未在仓根对 `.` 跑 `find`/`grep -r`。
