# B2-D · DPU 全局状态初始化错误（2026-12-31 UTC）

**1 枚[英文草稿](0001-drm-msm-dpu-check-global-state-init.patch)，1 个 C 文件，+5/−3；不加 bool。** 目标树已有失败回滚和重复 `fini` 保护。真正遗漏的是 `dpu_kms_hw_init()` 忽略私有对象初始化的错误码，可能让后续原子检查使用未初始化成功的对象。这里只把错误原样返回，不改正常销毁、DSC、IOMMU 或平台逻辑。未上机、未部署。

## 基线与离线查重

- 目标 `f69035c81d74357401522b7e4275fa6d7f482a85`，按提交提取文件，不使用工作树 HEAD。与 `8e6c3adc3a61` 对比，DPU KMS 的 C 文件和头文件、MSM KMS/驱动的 C 文件和头文件、DRM atomic 与 mode config 的 C 文件均无差异。
- [复核范围](../../../upstream/reports/vk216-downstream-review-20261231.md#四尚缺独立投稿或完整覆盖的工作)内，核对了 [H01 决策第 10–11 行](../../../build/reports/artifacts/daily-elden-20261230T044140Z/H01/decisions.tsv#L10-L11)和[日用组合补丁](../../patches/daily-elden-20261230T044140Z/H01/0003-msm-dsi-dpu-panel.patch)。`8e6c3adc3a61..69c52fc03802` 的 DPU KMS 两文件只加了 6 行：不检查返回值就置位，失败也会标为成功。试迁版 `9766fd32f903` 两文件与日用相同。**此稿替代这一小段，不叠加在日用补丁上。**
- 在本仓显示补丁、草稿、报告及上游报告和版本记录按 `drm_atomic_private_obj_init`、`dpu_kms_global_obj_fini`、`global_state_initialized` 等检索，看到组合件和历史重放件，未见同一返回值检查的独立稿。未联网核查维护者树、邮件列表或 Patchwork，是否已有在途修复未证实。

## 目标树上的控制流

以下文件名和行号均指上述目标提交。`msm_drm_init()` 先调用 `drmm_mode_config_init()` 建立私有对象链表；DPU 持有嵌入的 `global_state`，DRM helper 管理其链表节点、锁和名字，并回调 DPU 创建或销毁状态。模式配置的托管清理不替 DPU 调用这个对象的 `fini`。

| 阶段 | 责任与顺序 |
|---|---|
| 私有对象初始化失败 | `drm_atomic.c:1062–1108` 先清零对象、初始化链表节点和锁。`kstrdup()` 失败时尚未入链，直接销毁锁；已入链后 `dpu_kms_global_create_state()` 分配失败返回 `ERR_PTR(-ENOMEM)`（`dpu_kms.c:371–387`），核心先摘链、释放名字，再销毁锁。两路都返回 `-ENOMEM`，无需调用者再 `fini`。 |
| 草稿的早退 | `dpu_kms.c:1171–1189,1323–1359` 在获取 runtime PM 引用之前返回 `rc`。外层 `dpu_kms_init()` 禁用 runtime PM 后调用 `msm_kms_destroy()`，后者只清理定时器和工作队列（`msm_kms.h:205`），不调用 DPU `.destroy`。 |
| 对象成功，后续硬件初始化失败 | PM 获取失败直达 `err_global_obj_fini`；其余错误按已获取资源逐级回退，先按需清理自刷新、MMU、归还 PM 引用，再落到同一 `fini`（`dpu_kms.c:1307–1319`）。以上两类 DPU 初始化错误在 `msm_drm_kms_init()` 都走 `err_destroy_snapshot`，`msm_drm_init()` 走 `err_shrinker_cleanup`，不再走 KMS 销毁。 |
| DPU 初始化成功后失败或正常解绑 | 线程、vblank、IRQ 或初始状态建立失败才走 `err_destroy_event_threads`，清线程和快照后调 `.destroy`（`msm_kms.c:290–348`）。KMS 成功后的 DRM 注册失败、调试初始化失败或正常解绑则经 `msm_drm_kms_uninit()` 调 `.destroy`，已注册时先注销（`msm_drv.c:151–190,252–289`，`msm_kms.c:234–263`）。`dpu_kms_destroy()` 经 `_dpu_kms_hw_destroy()` 调 `fini`，随后清理基础 KMS、禁用 runtime PM（`dpu_kms.c:898–932`）。 |

**为什么不加标志：**上述回滚与正常销毁分支互斥。即使在尝试初始化之后重复调用，`drm_atomic_private_obj_fini()` 也先判 `list_empty()`，再用 `list_del_init()` 摘链，销毁状态、名字和锁（`drm_atomic.c:1118–1137`）。这不意味着可对从未初始化链表节点的零填充对象调用它。销毁后核心也不清空 `obj->state`，不能用该指针替代生命周期判据。

**为什么仍需早退：**原调用忽略错误，一次分配失败后其他初始化仍可能成功。失败对象不在链表里，`drm_mode_config_create_initial_state()` 只遍历在链对象（`drm_mode_config.c:349–363`），不会补建它。模式变化时 `dpu_crtc_atomic_check()` → `dpu_crtc_assign_resources()` → `dpu_kms_get_global_state()`（`dpu_crtc.c:1533–1570,1443–1461`；`dpu_kms.c:335–346`）仍会直接传入该对象。`drm_atomic_get_private_obj_state()` 首次取状态时尝试获取已清理的锁，若继续到复制回调，`kmemdup()` 的源 `obj->state` 为 NULL（`drm_atomic.c:1181–1202`；`dpu_kms.c:349–360`）。这是源码路径推断，不是已观测到的崩溃。

## 检查和缺口

- 目标文件副本与 `git show` 逐字节一致。`git apply --check`、实际应用、与预期文件 `cmp`、反向检查与反向应用、还原后 `cmp` 均为 0；再用 `git apply --whitespace=error --check` 与 `git apply --whitespace=error` 重贴并比对，均为 0。
- 两份临时文件间运行 `git diff --no-index --check`，无诊断，退出 1。Git 2.53.0 同命令对照：相同文件 0，仅内容变化 1，引入尾空格 3 且有诊断。未把退出 1 写成退出 0；未用共享索引。
- 目标提交的 `scripts/checkpatch.pl` 和配套 `type_macros.checkpatch`、`spelling.txt`、`const_structs.checkpatch`：`--no-tree --strict --no-signoff` 检查 14 行，0 errors / 0 warnings / 0 checks。[正文风格门](../../../upstream/scripts/msg-style-check.py) 返回 0、GREEN。无作者和签署，未过签字门；引入提交与 `Fixes:` 待核实，不能直接发信。
- 未编译、未做故障注入或运行验证。后续应分别令名字、初始状态分配失败，验证 `-ENOMEM` 传回绑定层、未取 PM 引用且未注册 DRM 设备；再对照对象成功后 PM 获取失败、较晚 KMS 失败和正常绑定/模式设置/解绑，核对每个成功初始化的对象只销毁一次，重绑可用。不能据此从日用清单撤件。
