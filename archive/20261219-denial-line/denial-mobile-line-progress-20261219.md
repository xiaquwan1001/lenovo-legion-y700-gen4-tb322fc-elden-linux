# Denial Mobile 线进度总账（2026-12-19 收束记录）

> 性质：**进度记录 / 收束台账**（只整理既有报告与实测读数，零设备写动作、零外发）。
> 口径：2026-12-19 17:3x CST 现查（设备在机核验见 §0；主机资产 sha 本轮 `sha256sum` 重算）。
> 线起止：2026-12-18 用户指令「先走 denial 线：把本地驱动、内核等按 Denial Mobile 的形状跑通，能提 issue/PR 设备支持的尽量提」→ 2026-12-19 17:0x 用户指令「把 denial mobile 线的进度记录，然后我们继续走完整 mobian+phosh」。
> 总路线：`archive/20261219-denial-line/denial-line-elden-plan-20261218.md`（G-D1…G-D4 / S1–S5）。

## 0. 现状快照（数字）

| 项 | 读数 | 证据 / 判据 |
|---|---|---|
| 设备状态 | **在机 Linux 可用**：SSH `elden-root` 通；`uname -r`=`7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（vk212）；`/etc/debian_version`=13.8 | 2026-12-19 17:2x 本轮实测；r139 记录 `reports/trials/20261219T084456Z-denial-step2-rollback-vk212-r139.json` |
| 根分区 | LUN0 `denial` 386.11 GiB ext4（LABEL=`linux`），已用 **22 G / 可用 344 G**（`df -BG /`） | 本轮设备实测；布局 `archive/20261219-denial-line/denial-layout-20261218.md` |
| 根内容 | Debian 13 trixie + Denial Mobile 0.7.4（`deniald`/`greetd`）+ 12-18 夜补回能力（Droidloom 67 / fcitx5+Rime / 传感器 / Vulkan 修复 / Steam 通道） | §2；`archive/20261219-denial-line/denial-mobile-elden-20261218.md` 等 8 篇 |
| `boot_b` | 回滚件 vk212 sha **`d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41`**（100,663,296 B） | r139 设备 `dd` 读回 = 主机回滚件同 sha |
| `systemctl --failed` | **1**（`kdump-load.service`：需在 boot cmdline 有 `crashkernel=` + 重装 `scripts/kdump-load.sh --deploy`；12-18 夜曾 =0） | 本轮实测（`● kdump-load.service loaded failed`） |
| 内核上游端口（G-D2） | `~/src/denial/linux-perpetua` 分支 `elden-port` **25 commits**，HEAD `232ef1ad5`，**未 push / 未开 PR**；Step2 首启 **FAIL（挂死）**，二分停在 r138 | `archive/20261219-denial-line/denial-k1-port-20261219.md`、`archive/20261219-denial-line/denial-step2-r138-20261219.md` |
| 整机/设备上游（G-D3） | phonewave `devices/elden/` 草稿 5 件在本地 `~/src/denial/phonewave`（tests 全绿）；**未 push** | `archive/20261219-denial-line/denial-k1-port-20261219.md` §6 |
| 外发（G-D4） | denial 生态 **issue 7/7 已提**（denial #460/#461/#462、denial-apps #16/#17/#18、website #5；均过 `upstream-gate` rc=0 + receipt + records.tsv）；device PR / phonewave PR **0 投递**（Step2 通过前禁止） | `archive/20261219-denial-line/denial-issues-20261219.md` |
| 线状态 | **已收束 / 暂停推进**：设备回 vk212 留在 Debian 根；Denial 专属工作保持本地未 push；主线经验已提炼（10 条逐条核验） | `archive/20261219-denial-line/denial-mainline-lessons-20261219.md` + 复核 `archive/20261219-denial-line/review-denial-mainline-lessons-20261219.md` |

## 1. 阶段进度（S1–S5 / G-D1…D4）

| 目标 | 状态 | 已完成读数 | 未完成 / 阻塞 |
|---|---|---|---|
| **G-D1 设备可用** | ✅ 达成（vk212 + Debian trixie/Denial 根） | LUN0 GPT 16 项定稿（主表 `3c158ad6…` / 备表 `dfe2768d…`，写前回退 = `backup/HA2EXB0E-16+512/edl-apply-readback-20261218-204510/rollback/`）；`denial` 分区根镜像 6,442,450,944 B sha `5d7af0fc…`；12-19 09:0x 修 38 项 suid/属组 | `kdump-load.service` failed（待重部署）；WiFi 凭据/物理动作属人项；Steam 登录属人项 |
| **G-D2 内核端口** | 🟡 端口/构建/检查完成，**Step2 首启未过** | 25 commits；`Image` 50,153,984 B、0 warning；`devices/check` 42 ok / 1 FAIL（identity vs erhai）/ 5 skip（r136 后口径）；`devices/handoff/test` 本机×fixture rc=0；checkpatch 0 error / 0 warning（5 MAINTAINERS advisory）；Step2 release `out/denial-step2-20261219/releases/devices-1-elden/`（77 M） | Step2 上机挂死：已排除 handoff 全段、pstore/early-gadget、arm-smmu preserve-boot-mappings 单独；下一刀 = 整枚 revert `cbe971771`（clk orphan reparent/aw99706/coresight/mc-entity）或 DTS mdss `0ff1c720f` 或 commit 组粗二分；**禁止 push/PR** |
| **G-D3 整机形状** | 🟡 设备侧已等价落地，上游形态备料完成 | 设备：LUN0 `denial` 根 + LUN4 `boot_b`/`init_boot_b`；phonewave `devices/elden/` 草稿 5 件 | phonewave PR 等 linux-perpetua device PR 先合；`init_boot_b` 现态未核（prep §4.2 未证实项） |
| **G-D4 上游件** | 🟡 issue 7/7 已提，PR 未投 | 7 条 issue + receipt 入 `~/.pi/agent/state/upstream-gate/records.tsv`；PR 草稿 `out/denial-pr-20261219/pr-linux-perpetua.md` + receipt rc=0 | linux-perpetua device PR（Step2 过前禁投）；phonewave PR；`denial` 只收 issue 已满足 |

## 2. Denial Mobile 能力实测（2026-12-18 夜，vk212 + Debian trixie 根）

| 能力 | 结论 | 报告 |
|---|---|---|
| 会话/硬件基线 | `greetd` active；`Outputs 1/1 active` 1904×3040@165 Hz；触控 NT36536、音频 Speaker+mic、双马达 `aw86927`、WiFi 扫描/已连、kdump `kexec_crash_loaded=1`；`systemctl --failed`=0（当夜） | `archive/20261219-denial-line/denial-mobile-elden-20261218.md` |
| 中文输入法 | fcitx5 + rime-luna-pinyin + profile；uinput 真键盘 `nihao` → `你好`（`e4 bd a0 e5 a5 bd 0a`）；加固入口 `scripts/denial-ime-harden.sh [apply|check]` | `archive/20261219-denial-line/denial-ime-20261218.md` |
| 传感器/自动旋转 | `HasAccelerometer/HasAmbientLight/HasProximity` 全 true；`ssccli` 连续出值（199 samples/8 s）；`elden-sensorspd` active NRestarts=0；防回滚 pref + hold；自动旋转端到端**未证实**（旋转锁开 + 无物理动作） | `archive/20261219-denial-line/denial-sensors-20261218.md` |
| droidloom 67 | 9/9 判据 PASS；`droidloomctl status` = Android is ready；adb `10.177.0.2:5555 device`；`com.android.settings` 启动成功 | `archive/20261219-denial-line/denial-droidloom-20261218.md` |
| x86 / Steam | box64 0.3.4 跑 x86-64 busybox；Steam ARM64 到 `WaitingForCredentials`（登录=人工门）；截图 318,854 B | `archive/20261219-denial-line/denial-x86-20261218.md` |
| Vulkan 段错误根治 | Turnip lazy-memory + `VK_EXT_device_memory_report` 空指针；backport 补丁 `patches/userland/mesa-turnip-lazy-memory-report-20261218/`；上机 `vulkan_frames=100 gles_frames=0`、`Outputs 1/1 active`、`session.conf` 去 `DENIAL_NO_VULKAN=1` | `archive/20261219-denial-line/denial-vulkan-fix-20261218.md`（前序 `denial-vulkan-20261218.md`） |
| 生态/PR 政策 | `denial` 只收 issue；`linux-perpetua`/`phonewave` 收 PR；官方无 TB322FC 设备表，最相似 `iceland` | `archive/20261219-denial-line/denial-ecosystem-findings-20261218.md` |

## 3. Step2 内核挂死取证链（2026-12-19，r135–r138）

| 轮次 | 变更 | 结果（观察窗） | 结论 | 报告 |
|---|---|---|---|---|
| r135 | 官方 Step2（perpetua/v7.3 + 25 枚）首启 | 6 min 无 USB 枚举，仅背光 | 首启 FAIL | `archive/20261219-denial-line/denial-step2-r135-20261219.md` |
| r135 | `nohandoff` 对照件 `e5b67321…` | 253 s 零枚举 | handoff own_tree 换树路径非因（残余例外 `fdt_handoff_check` 非 NOTFOUND 循环） | 同上 |
| r136 | `ARM64_FDT_HANDOFF=n` 对照件 `fb4c0978…` | 181 s 零枚举 | **handoff 全段排除** | `archive/20261219-denial-line/denial-step2-r136-20261219.md` |
| r137 | pstore-fixed `cbedab39…`（`PSTORE_BLK=y`+PARTLABEL=pstoreblk+best_effort=Y） | 180 s 零枚举，early gadget 未出 | 挂点早于 `late_initcall`/early gadget；pstore 路径非因 | `archive/20261219-denial-line/denial-step2-r137-20261219.md` |
| r138 | 二分 s1：回退 `arm-smmu` 3 文件（+5/-103）→ `a22fbf08…` | 114 s 无屏/无 USB | **arm-smmu 新码非单独充分原因** | `archive/20261219-denial-line/denial-step2-r138-20261219.md` |
| r139 | 刷回滚件 `d7265948…` 回 vk212 | 14 s SSH 上线，读回 sha 一致 | 设备恢复可观测；离开 Denial Mobile | `archive/20261219-denial-line/denial-mainline-lessons-20261219.md` §4 |

**下一步（重开 Denial 线时按序，每次一次物理恢复预算）**：
1. 切 2：整枚 revert `cbe971771`（9 文件）；仍挂 ⇒ 排除整枚；
2. 切 3：DTS 对照（`0ff1c720f` mdss iommus/GDSC、q6apm 静态 GPR）；
3. 切 4：commit 组粗二分（DTS 组 / 驱动组 / 配置组）+ 基线 7.3.7 vs 7.4-rc6 通用早期差。

## 4. 资产清单（主机侧，本轮重算 sha256）

| 件 | 大小 (B) | sha256 |
|---|---|---|
| `out/denial-rootfs/rootfs-denial-trixie-20261218.ext4.img` | 6,442,450,944 | `5d7af0fc617ddaedf78d9d0c9b5c8bf095366a791e012fe9ba5a59276c90353c` |
| `out/denial-rootfs/elden-rootfs-20261218.tar.zst` | 794,921,194 | `f42ab2359265f516f978afa389eb5449374a42e879b8d9242468174f17463e17` |
| `out/kernel-r102/boot-elden-adsp-heap-nomap.img`（vk212 未签启动件） | 86,257,664 | `1718a8fe202389c42ed19ecc3f5e8bb9663610b33d1379980cdba519c697d1f4` |
| `out/denial-step2-20261219/boot_b-rollback-vk212.img`（签名回滚件） | 100,663,296 | `d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41` |
| `out/denial-step2-20261219/boot_b-elden-step2-signed.img`（Step2 首证件） | 100,663,296 | `e17853d0…`（见 r135 报告） |
| `out/denial-step2-20261219/boot_b-elden-step2-s1-signed.img` | 100,663,296 | `a22fbf0898df3740e15461f831f873ed687e881cb383533a5882bd236d873667` |
| 上游 series 本地分支 | — | `~/src/denial/linux-perpetua` `elden-port` `232ef1ad5`（25 commits）；bisect 分支 `bisect-s1-arm-smmu` `6685ad535` |
| 7 条已提 issue | — | `archive/20261219-denial-line/denial-issues-20261219.md`（receipt 在 `~/.pi/agent/state/upstream-gate/receipts/20261219T0*Z-github-issue.json`） |

> ⚠ 备份缺口（`reports/phosh-mobian-return-prep-20261219.md` §2.2）：主机 `elden-rootfs-20261218.tar.zst` 为 12-18 21:20 版，**不含** 12-18 23:5x 之后设备侧增量（Vulkan 根治 / IME / 传感器 / droidloom 67 / x86-Steam / 12-19 09:0x suid 修复与现有 `/etc/denial` 等）。收束后第一步 = 从设备只读拉增量备份（见 §6）。

## 5. 收束决策（2026-12-19 17:0x）

- **停止 Denial 线推进、保持未 push**：设备恢复 vk212（`d7265948…`）并留在 Debian 13 trixie + Denial 根（LUN0 `denial`），不刷回/不重排分区、不外发 PR。
- **带走的部分**：主线 Linux 可复用经验 10 条逐条核验（直接成立 2 / 需改述 8；Denial 私有契约单列不带走）→ `archive/20261219-denial-line/denial-mainline-lessons-20261219.md` + 复核 `archive/20261219-denial-line/review-denial-mainline-lessons-20261219.md`（PASS-WITH-NOTES P0=0/P1=4/P2=7/补漏 16 已并入）。
- **保留的本地产物**：`~/src/denial/linux-perpetua`（`elden-port` 25 commits + `bisect-s1-arm-smmu`）、`~/src/denial/phonewave` 草稿、`out/denial-*` 全部取证/产物。
- **重开条件**：① 有设备窗口做 Step2 下一刀二分（§3）；② 或上游 linux-perpetua 对 issue #61/设备端口有响应。

## 6. 交接到 phosh+mobian

- 下一步路线 = `reports/phosh-mobian-return-prep-20261219.md`（只读备料，17 条未收口 + 设备分区前置 + 离线备料 P1–P6）。
- 本记录落盘后立刻按该备料执行：**先备份 Denial 根设备增量面**（任何覆盖写 `denial` 之前必须；判据 = 主机回读 sha + 关键件抽样逐字节一致）→ 主机侧重建 phosh+mobian 根（`rootfs/debian/build-rootfs.sh`，`ROOTSPEC=LABEL=linux`）→ 在役件 manifest 对账 → 写盘需 L1 收口 + 用户授权（本记录只记进度，不授权写盘）。
- 记录位置：`INDEX.md` §0 + `TASKS/README.md` 指针（§7 上游化不变）。

## 7. 证据（kept 源）

- 本线报告：`archive/20261219-denial-line/denial-line-elden-plan-20261218.md`、`denial-layout-20261218.md`、`denial-mobile-elden-20261218.md`、`denial-ime-20261218.md`、`denial-sensors-20261218.md`、`denial-droidloom-20261218.md`、`denial-x86-20261218.md`、`denial-vulkan-20261218.md`、`denial-vulkan-fix-20261218.md`、`denial-ecosystem-findings-20261218.md`、`denial-rootfs-suid-strip-20261219.md`、`denial-issues-20261219.md`、`denial-pr-prep-20261219.md`、`denial-k1-port-20261219.md`、`denial-step2-r135/r136/r137/r138-20261219.md`、`denial-mainline-lessons-20261219.md`、`review-denial-mainline-lessons-20261219.md`。
- trial records：`reports/trials/20261219T0*Z-denial-step2-*.json`（含 r139 恢复归档）+ `reports/trials/index.tsv`。
- 本轮现查：`ssh elden-root 'uname -r; cat /etc/debian_version; df -BG /; systemctl --failed'`（17:2x CST）；`sha256sum` 对上表 5 件；`~/src/denial/linux-perpetua git log origin/perpetua/v7.3..elden-port | wc -l` = 25、HEAD `232ef1ad5`。
