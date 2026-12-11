# PLAN — 第七十四轮（2026-12-11）：S2 上机（7.4-rc6）+ 两条 host 侧并行 lane

立 2026-12-11 09:5x。承接 `.pi/plans/s2-74/HANDOFF.md`（待办 3–6）与
`reports/divergence-convergence-20261211.md` / `reports/upstream-replacement-inventory-20261211.md`。
读数 SSOT = `reports/lts-74-s2-20261210.md`；**不重做**已绿的三条编译/dtbs 门。

## 开局事实（现查）

| 事 | 读数 |
|---|---|
| 设备 | 在线（Linux），`uname -r` = `7.3.8-debug-vk189-suspend-gab2e0847dca6` = **vk202** 在 boot_b |
| 7.4 树 | `~/elden-cache/wt/lts-74` HEAD `7a20e3cc0`；`Image.gz` 21 242 164 B、dtb 153 380 B、`vmlinux` 在位 |
| vk 账尾 | vk202（s1-738） |
| 频门（12-11） | `send-rate --check --from-send-sh …/aw88461-followup-20261210/SEND.sh` 9 键全 clear |
| 批准台账 | aw88461 系列 = **no-approval**（回信已发，系列未发）⇒ 今日只到「申请单 + 摘要」，**不实发** |
| 负载 | `host-load`：可用 -j23、内存可申请 23471 MB、槽位 0/26 |

## lane 表

| lane | 谁 | 边界（只碰这些） | gate | 依赖 | 资源槽 |
|---|---|---|---|---|---|
| **a 打包** | L0 | `versions/vk-registry.tsv`（alloc 追加）+ `out/boot-elden-vk<新>.{img,manifest}` | `gate.sh --lane a` | 7.4 树已编（已绿） | 无（不重编内核） |
| **b 上机** | L0（设备独占） | 设备 `/lib/modules/<新UTS>`、`fastboot boot` 零写盘、`flash-b --reboot` 冷启 | `gate.sh --lane b` + 四判据原始日志 | a | **dev-lease + device-lock** |
| **c aw88461 申请** | worker 子代理 | 只写 `out/mail-r74/**` + 由脚本追加 `versions/send-approvals.tsv`；**零外发** | `gate.sh --lane c` | 无 | 无 |
| **d GMU 地址证据** | researcher 子代理 | 只写 `reports/gmu-addr-r74-20261211.md`；只读（备份 DTB / 上游树 / 设备 DT 只读） | `gate.sh --lane d` | 无 | 无（不持 dev-lease，只读设备走 L0 快照） |
| **f iris/相机复验** | L0 或 子代理（b 之后） | `reports/iris-framemd5-s274-20261211.md` + 相机抽检读数 | `gate.sh --lane f` | b | dev-lease（第二窗口，串行） |

## 顺序与串行约束

1. a（打包，~5 min）→ b（设备窗口，零写盘先验，过完再写 boot_b 冷启）。
2. c、d 与 a/b **并行**（host 侧、互不碰同文件）；c 产出只是「申请单 + 摘要」，等用户一句批准才发。
3. b 绿后开 f；f 与「收尾（doctor / 身份表 / ledger / 报告终读数）」串行于同一设备窗口。
4. 设备同一时刻只有一个持有者：a 不碰设备；b 持 `device-lock`；d 若要设备上的 `/proc/device-tree` 快照，
   只许 L0 在 b 之前的只读窗口内 dump 一次给 d（避免抢锁）。

## 已知风险（上机首选怀疑对象）

1. **GMU 地址**：上游 7.4 引入 `gmu@3d6c000`，设备现役 DT 是 `3d37000` ⇒ probe 失败就改回并对照原厂 DTB。
   lane d 的目的 = 在 b 之前把「谁对」用原厂 DTB 证据定下来，减少一次返工。
2. **a830 chip id 降级 `0x44050000`**（设备 Mesa 26.2.8-2）：已随 0013 进树，不改。
3. **ramdisk**：必须 `out/ramdisk-vk181-working.cpio.gz`（sha `3282ae6c…`）；manifest 里看到 slim/busybox ⇒ 假阴性（#897）。
4. **LOCALVERSION**：不传 env（`.config` 自带），否则 UTS 双写（#896）。
5. **打包副作用**：`build-boot.sh` 会重生 `out/boot-elden.img` 与 `out/dtbo-dummy.img`，收尾必须删（divergence §9）。
6. **iris 0004 零冲突 ≠ 语义对**：必须 `framemd5`；相机 pad ops 签名本轮新改，编译过 ≠ 出图对。

## 轮末收口（L0）

- `check-doctor` FAIL=0；`versions/kernel-src-archive.tsv` 登记 `lts-74`；`versions/kernel-local-ledger.tsv`
  加 a830 chip-id 降级件；`reports/lts-74-s2-20261210.md` §7/§8 补终读数；`TASKS/UPSTREAM.md` 指针行；
  `INDEX.md` §0「核对日期」刷新；工作区 clean。
- 人工门：aw88461 系列**批准**（c 产出摘要后由用户一句话）；设备物理动作留用户。
