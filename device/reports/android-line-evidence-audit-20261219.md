# 安卓线证据归因复核（对 r135 只读复盘的对抗式回查，2026-12-19）

> 性质：**纯主机侧只读复核 + 新写本报告**。不碰设备、不改现有脚本/SSOT/报告、不外发。
> 对象：`reports/android-line-history-retrospective-20261219.md`（下称 **L3**）的 24 条事件时间线 / 8 类反复模式。
> 口径：`[事实]` = 本仓文件/脚本有直接行号证据；`[推断]` = 由事实推出、无单独样本；`[未证实]` = 证据不足，不得当结论。
> 行号以当前工作树为准；本复核**保留前序裁定**：a 槽流程退化「与模型切换无关，两后端同一模型，不得把模型当因果」（`reports/android-aslot-process-regression-20261218.md:4,6`），本复核不设模型类归因。

---

## 0. 回执（先看数字）

- **逐事件（24 条）复核**：**证实 19 / 需纠正 5 / 证据不足 0**。需纠正 = 事件 #6、#8、#10、#18、#21（均为措辞/时点/引用行号的精确化，**无一条推翻 L3 的主线结论**）。
- **反复模式（8 类）复核**：**证实 6 / 需纠正 2 / 证据不足 0**。需纠正 = R3（误归因对象名单错位：laneC 是更正者不是犯错者、r110 是正确处理者）、R7（r128 的 `trial.sh record = 有/1` 不实）。
- **重点复核结论（对应任务 ①–⑧）**：
  1. 覆写非 Android 分区 **3 次动作**成立（11-17 / 11-18 / 12-18）；但 **11-18 发生时表内已无 `linux17` 条目**（原始 GPT 16 项），被覆盖的是原 `linux17` 的数据 LBA 区间，且 11-17 已先覆盖同区 ⇒「第二次被毁」只在动作计数上成立，不是独立第二次数据损失。
  2. logfs/旧证据误归因 **≥3 个文档实例**成立，但名单应改为 **11-19 v3 报告 :179、11-20 attempt §3.1 :44-46、11-21 姊妹 A 件 mech-rejudge :276/:370（PITFALLS #702 同源，后由 #703 更正）**；L3 列出的 laneC 与 r110 是**纠正/正确处理者**。
  3. 槽属性/BCB confound **4 次出现、3 次确证污染 + 1 次（12-15 r110）前置识别并复位未污染**；L3 把 r110 也写作「污染样本」需限定。
  4. `fastboot --set-active` GUID 半完成态 **2 次**成立；但 L3 #10「a 侧 GUID 非法持续到 **12-15**」**需纠正为持续到 12-17**（r121/r128 开工态仍非法），**12-18 13:38–13:43 E-F 的 `--set-active=a` 才修回合法**（`reports/android-aslot-rawdump-rootcause-20261218.md:35,43`）。
  5. 管道/截断吞 rc **2 次**成立；`process-regression:30` 的「PITFALLS **#3**」号引用错误（#3 = 刷写/EDL 命令拆单条，见 `.pi/AGENT-OPS.md:65`），应为 **#584/#199 同族**（`PITFALLS/README.md:272`；`PITFALLS/sessions/27-Q24台架工具链教训.md:3`）。
  6. 物理动作/交接推迟 **≥2 次**成立（11-21 09:17 丢 logfs seg0；12-18 交接链把收尾推到「设备复位后」）。
  7. **12-18 收尾门禁=0 对照 r128**：12-18 三会话 0 次 `check-doctor`/`git commit`/`trial.sh`/`close-txn` 经会话 jsonl 命令重算证实；**但 r128 的 `trial.sh record = 有（1）` 不实**——`reports/trials/index.tsv` 在 12-12 与 12-19 之间无任何记录，r128 会话（`d56c5ea4…jsonl`）里 `trial.sh` 调用 = **0**；r128 的 check-doctor / git commit 调用重算为 **6 次 / 7 条 git commit 命令**（与报告写的 7/10 口径不同，但「非 0」方向成立）。
  8. 归档件 `fsck.f2fs -l` 污染 **1 次直接证据成立**（quarantine 件 `8024c326…` 在盘；现件已恢复为 `a735fbc7…`）；但 L3 把 `PITFALLS #513` 称「同类旧案」**需纠正**：#513 是**读侧**页缓存位翻转/O_DIRECT（`PITFALLS/README.md:211`），不是「写工具原地改坏归档」。
- **current-state 更正（对门禁草案至关重要）**：L3 §4 的现状描述已落后于工作树：`scripts/t2-stock-lun45.sh` 现已有 `make-stock-guarded-xml.py` 护栏 + 写后 `elden-gpt-guard.py`（`:112-158`）；`elden-gpt-guard.py` 已存在并比对 `DEVICE/gpt-denial-limbus64/` canonical；当前 LUN0 canonical 是 **Denial+Limbus 16 项（含 `denial` 386.11 GiB，无 `linux17`）**；`android-linux-coexist-check.py` 仍硬编码旧 `linux17` 布局，唯一调用者 `android-v3-bringup-walkthrough.sh:2` 已标 **RETIRED**。→ 详见 §3 ① 与 `reports/android-line-gate-drafts-20261219.md`。

---

## 1. 逐事件复核（24 条，对 L3 §1 表）

判定：**证实** = 证据支持且措辞可接受；**需纠正** = 主张大方向成立但措辞/时点/引用需改（给出纠正文本）；**证据不足** = 不能当结论。

| # | L3 主张（摘要） | 回查原始证据（文件:行号） | 判定 | 纠正 / 限定（可直接替换 L3 文本） |
|---|---|---|---|---|
| 1 | 11-16 夜~11-17 18:53 GPT-minimal 改名 ⇒ ABL `Device Error` | `reports/android-gpt-audit-r111-20261215.md:14,35,114,129`；`archive/20261219-reports-old/bl-stuck-20261118-forensics.md:12` | 证实 | 精确写入时刻[未证实]（`android-gpt-audit-r111-20261215.md:151`）；结论（改名态 vs stock）证实。 |
| 2 | 11-17 19:2x T1 只写 88 KiB GPT 回原厂，现象变「ABL 真启动」 | `android-gpt-audit-r111-20261215.md:36,130`；`bl-stuck-20261118-forensics.md:16` | 证实 | — |
| 3 | 11-17 20:02–20:04 整包原厂线刷 + `fastboot -w`；`linux17`/ESP 被覆盖（Linux 首次被毁） | `android-gpt-audit-r111-20261215.md:37`；`RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:90,92,94` | 证实[事实] | 数据被物理覆盖/归零的逐区取证[推断]（台账记 `RUNBOOK:94`「EDL 6 点采样全 0 已证」；本复核未复跑）。 |
| 4 | 11-18 19:0x v1 `super_min` + 旧 `/data` 两发 `boot_completed=1` | `android-gpt-audit-r111-20261215.md:39`；`android-boot-audit-20261122.md:13`；`android-slim-v2-20261119.md:104,165` | 证实 | — |
| 5 | 11-18 ≤19:35 wipe `/data` 后首启卡 ZUXOS 动画 | `android-gpt-audit-r111-20261215.md:40`；`android-boot-audit-20261122.md:20` | 证实 | — |
| 6 | 11-18 `fastboot -w` + recovery factory reset 覆盖 `linux17` 区间 + discard 归零（Linux 第二次被毁，11-19 重建） | `RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:91,94`；`android-linux-destroyed-20261218.md:109-110`；反证细节：`android-gpt-audit-r111-20261215.md:40-42` | **需纠正** | 11-18 时表内**已无 `linux17`/`eldenesp` 条目**（stock 16 项，`gpt-audit:40`）；被覆盖的是**原 `linux17` 数据所在 LBA 区间**（`73277435..123871226` ⊂ `userdata 5972392..123871226`）；且 11-17 已先行覆盖同区、11-19 才重建 ⇒「第二次被毁」仅按**写动作次数**成立，不是第二次独立数据损失。 |
| 7 | 11-18 20:09 EDL 写 `gpt_post-surgery_main0.bin`：`userdata` 缩到 256.748 GiB + 新增 `linux17`；`vbmeta_system` type 换边 | `android-gpt-audit-r111-20261215.md:42,128,133-134` | 证实 | — |
| 8 | 11-19 v3 3 发未进桌面：**2 发被 BCB 污染**，1 发卡动画 | `android-gpt-audit-r111-20261215.md:43`；`android-slim-v3-20261119.md:178,186-187`；`android-boot-audit-20261122.md:21` | **需纠正** | 原始证据是「那两发期间的 BCB **未记录** ⇒ 不能排除启了 recovery ⇒ 降级为无效样本」（`slim-v3:178,186-187`）；不是逐发观察到污染。建议改为「2 发 BCB 状态混淆、按无效样本降级（不能排除启了 recovery）」。 |
| 9 | 11-20 11:35 S1：清 BCB + 修 `boot_a` 属性 + 切槽；失败回落 `_b`；新登记前置条件=先修槽属性 | `android-a-slot-attempt-20261120.md:15,24,26-28,40,55`；`PITFALLS/sessions/308-unbootable槽标志污染整轮实验.md:3-8` | 证实 | — |
| 10 | 11-20 22:30–22:38 `--set-active` 半完成 → 只补 active 位；LUN4 type GUID 翻到 b 侧，a 侧非法（**持续到 12-15**） | `android-gpt-audit-r111-20261215.md:18,45`；`bootloader-slotguid-brick-20261121.md:39-41` | **需纠正** | 前半证实；「持续到 12-15」错：a 侧 GUID 非法持续到 **12-17**（`android-aslot-root-r121-20261217.md:18,36` 开工态；`android-aslot-ea-r128-20261217.md:13` 开工态），**12-18 13:38–13:43 E-F 的 `fastboot --set-active=a` 才修回合法**（`android-aslot-rawdump-rootcause-20261218.md:35,43`）。 |
| 11 | 11-21 09:17 S1 复测落 recovery；**logfs seg0 未当场取，证据丢失** | `android-boot-audit-20261122.md:23`；`android-a-slot-laneC-20261121.md:33-34` | 证实 | 引用行号应为 `laneC:33-34`（L3 写 :33，下一行 :34 才是「上一发没取到」）。 |
| 12 | 11-21 14:19–14:2x H5 三发现象逐字相同 ⇒ 排除 H5/H6a，H6b/H7/H2 存活 | `a-slot-h5-three-way-20261121.md:10-16,48-52`；`android-boot-audit-20261122.md:24,26` | 证实 | 现象来源=用户目视（三发 USB 始终 `usb=0`，`h5:74-76`）[事实]；归因结论是排除法[事实]。 |
| 13 | 11-21 15:21–16:39 又调 `--set-active` → 砖 `ValidateSlotGuids: BootableSlot _b does not have valid guids` | `bootloader-slotguid-brick-20261121.md:10-28,39-41` | 证实 | — |
| 14 | 11-21 晚/11-22 发现 `logfs` 只写 seg0、seg1+ 出厂遗留；此前「ABL 走 recovery_a」「EBS 13311 同族」作废，H1 归无样本 | `android-a-slot-laneC-20261121.md:15-29,38`；`android-boot-audit-20261122.md:32-40` | 证实 | 「全部作废」的准确范围 = 依赖出厂 seg≥1 的推断（`#702` 被更正、11-19/20 logfs 结论作废）；H1 状态 = **无样本（未证伪、非已排除）**（`boot-audit:32`）。 |
| 15 | 12-15 16:06–16:23 r110 E1/E3：两发失败回落 `_b`；a 尝试期 USB 零枚举；串口通道拿不到 a 槽输出；H7 存活 | `android-a-slot-r110-20261215.md:6-10,102-110,141-148,167-172` | 证实 | — |
| 16 | 12-15 17:02 r111 GPT 对账：定位 a 侧 GUID 非法、`userdata` 缩小为共变项 | `android-gpt-audit-r111-20261215.md:14-21,100-104` | 证实 | 「共变项」非因果：`gpt-audit:16,149,154` 明写只读不能证因果。 |
| 17 | 12-17 r121：KSU + `vbmeta_a_root` + `init_boot_ksu` 刷 a 槽；+35 s 落 recovery；**a 槽 Android 启动把 `metadata` 写坏**（`df4843e3→a4a7b81a`） | `android-aslot-root-r121-20261217.md:5-10,24,129`；`android-aslot-rawdump-rootcause-20261218.md:20-21` | 证实（状态）+ **推断**（写入方） | 状态变化 `[事实]`；「写入方 = a 槽 Android 启动」是 r121 排除主机写后的归因（`r121:129`），无写入侧直接日志 ⇒ `[推断]`。另：`rawdump:21` 引「r121 §7」实为 r121 §4 第 7 项（`:129`）。 |
| 18 | 12-17 r127：recovery 静态取证，钉死 adbd `shell_service.cpp:380` 死因；确认恢复未消费 retry 属另一路径 | `android-boot-recovery-r127-20261217.md:4,16,18` | **需纠正**（引用行号） | 实质证实；L3 引 `:5` 为 `---` 分隔行，应为 `:4`（结论行）+ `:16`（F5）+ `:18`（F7）。 |
| 19 | 12-17 r128 E-A：`--set-active=a` 后 ABL 尝试 a 槽 normal boot（logfs 9 次 `_a`、无 recovery）；retry 7→0+UNBOOTABLE 后回落 `_b`；否证「ABL 直走 recovery」 | `android-aslot-ea-r128-20261217.md:13-18,31-32,36-47` | 证实 | — |
| 20 | 12-18 13:31–16:14 三会话流程退化：新写 7 sh+1 py、EDL 替 fastboot、`getvar all | head` 挂死、归档 metadata 被 `fsck.f2fs -l` 改坏、doctor FAIL=7/无 commit/无 trial record | `android-aslot-process-regression-20261218.md:11-19,29-32,34-39`；`plugin-exec-acceptance-gaps-20261218.md:9-17` | 证实 | 本复核独立重算三会话 jsonl 的 bash 命令：`check-doctor` 0/0/0、`git commit` 0/0/0、`trial.sh` 0/0/0、`close-txn` 0/0/0（与 L3 一致）。 |
| 21 | 12-18 E-F/E-G/E-H/E-I：rawdump 找到 panic；E-H 钉出 ROM capex 损坏；修 metadata/vbmeta 后 crash loop 消失但卡动画；**E-I 写入后设备离线，结果未取得** | `android-aslot-rawdump-rootcause-20261218.md:4-8,33-38,70-79,83-88`；`android-linux-destroyed-20261218.md:20,30` | **需纠正**（时序细节） | 结果未取得[事实]（`rawdump:85`：观察只写到 +14 s 即中断、无 `post/result.txt`）。但「写入后设备离线」不准确：E-I 写入（15:58）→ reset 190 s 回 Linux `_b`（`:85`）；**16:13 已写回 pre 5 段+misc+GPT 并 25 s 回 Linux `_b`**（`:86`）；16:2x 才离线（`:87`）；17:13 下一会话（`3aa039d5`）读到设备仍在 Linux `_b`（`linux-destroyed:20`）。 |
| 22 | 12-18 17:14–17:23 `t2-stock-lun45.sh` 原厂全量线刷 + `fastboot -w`：`linux17` 193 GiB 被 100% 吞并；只备 GPT 表；preflight 只核原厂表；`rc=0` 被 `tee` 吞掉仍继续写 | `android-linux-destroyed-20261218.md:9-14,44-57,82-85,104-107`；`android-aslot-process-regression-20261218.md:22` | 证实 | 机制数字全可复算（pre 18 项→post 16 项；交集 50 593 792 扇区；`mke2fs` 117 898 835 块 + 3598 块组）。行号漂移提醒：`t2-stock-lun45.sh:164`（旧版 `exit 4`）在当前工作树是 `:184-185`。 |
| 23 | 12-18 17:36–17:52 交接单把「全量线刷已完成」当既定事实，下一会话继续写设备 | `android-linux-destroyed-20261218.md:26-28,114-119` | 证实 | — |
| 24 | 12-18 19:2x Linux 重建方案（只读）：重建非恢复；资产与 S1–S7 | `linux-rebuild-plan-20261218.md:3-9,22-45,116-120` | 证实 | — |

**计数（24 条）**：证实 19（#1,2,3,4,5,7,9,11,12,13,14,15,16,17,19,20,22,23,24）／需纠正 5（#6,8,10,18,21）／证据不足 0。

---

## 2. 重点项逐项复核（任务 ①–⑧）

### ① 写盘/线刷覆盖非 Android 分区 3 次的每次机制与分区损失

| 次 | 动作 | 机制（目标写区 vs 当前表） | 分区/数据损失 | 证据 | 判定 |
|---|---|---|---|---|---|
| 1 | 11-17 20:02–20:04 整包原厂线刷 + `fastboot -w` | 写 stock GPT（16 项，无 `linux17`/`eldenesp`）+ `patch0` 把 `userdata` 扩到 `NUM_DISK_SECTORS-6`（盘尾）；`fastboot -w` 擦 `userdata` | `linux17`(192 GiB 级) 与 `eldenesp`(512 MiB) **GPT 条目消失** + 区间被 `userdata` 覆盖 | `RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:90,92,94`；`android-gpt-audit-r111-20261215.md:37`；`bl-stuck-20261118-forensics.md:12` | 动作[事实]；数据被实际归零[台账/推断，未逐区复跑] |
| 2 | 11-18 `fastboot -w` + recovery factory reset | 当时表仍是 stock 16 项（`userdata` 5972392..123871226 = 449.7 GiB），`patch0` 扩后的 `userdata` **区间内含原 `linux17` 的 LBA 73277435..123871226**；`fastboot -w` 对 `userdata` 建 fs/discard | **原 `linux17` 数据区间**被 `userdata` 覆盖 + discard 成零；表内此时已无 `linux17` 条目 | `RUNBOOK:91,94`；`android-linux-destroyed-20261218.md:109-110`；`android-gpt-audit-r111-20261215.md:40` | 动作/机制[事实]；「第二次独立被毁」**需纠正**（11-17 已先覆盖同区，11-19 才重建） |
| 3 | 12-18 17:14–17:23 `t2-stock-lun45.sh`（原厂 rawprogram+patch0）+ `fastboot -w` | 写前 GPT 18 项含 `linux17`(50593792 扇区=193.00 GiB, 73277435..123871226)+`pstoreblk`；写后读回 16 项，`userdata`=5972392..123871226(117898835 扇区=449.75 GiB)；**交集 = 100% 原 linux17**；随后 `mke2fs` 117898835 块 / 29474816 inodes / 3598 块组，超级块备份块 71663616/78675968/102400000 全在旧 linux17 区间内（相对块 67305043..117898834=42.9%） | `linux17` 193.00 GiB + `pstoreblk` 8 MiB **条目消失**；rootfs ext4 元数据/数据被覆盖；无全量归档、主机仅 67 GiB 可用 ⇒ 只能重建 | `android-linux-destroyed-20261218.md:9-14,44-57,82-85,104-107,13` | 证实（机读 GPT 对照 + mke2fs 输出） |

**机制共同点**：三次都是「原厂表/`patch0` 把 `userdata` 扩到盘尾 + wipe」，而**写前没有「目标写区 vs 当前 GPT」的逐 LBA 覆盖比对**；11-17/11-18 当时是否存在 pre-write 比对[未证实]（`android-linux-destroyed-20261218.md:97,109-113` 只把两者列为同类事故），但 12-18 明确已证。

### ② logfs/旧证据误归因（≥3 次）

- **确证的误归因实例（文档级）**：
  1. `archive/20261219-reports-old/android-slim-v3-20261119.md:179`：把 logfs 8 MiB 里 9+ 条 `Booting from slot (_a)`（实为**出厂 seg≥1 遗留**）当作「本次 ABL 每次都交内核」⇒ 结论「失败点在 Android 内核/init 之后」。后由 `android-boot-audit-20261122.md:21` 点名推翻。
  2. `archive/20261219-reports-old/android-a-slot-attempt-20261120.md:44-46`：把 `Shutting Down UEFI Boot Services` 10 条 / 13311 ms 与 11-19「同族」⇒「失败在 EBS 之后」；同报告 `:49` 其实已写「本轮没有新 logfs 条目增量证据」。laneC:17 与 `:202` 明确判该证据链无效。
  3. `archive/20261219-reports-old/android-a-slot-mech-rejudge-20261121.md:18-19,276,370`：把 logfs「Mission Mode 9/9 / Recovery 0」当 H1 的**反证**；laneC:38 更正为「9 条是出厂遗留，只能当原厂样板，不能当反证」。
  4. `PITFALLS #702`（`PITFALLS/sessions/334-set-active后ABL走recovery-recovery会写BCB.md:1-12`）：其 logfs 证据同源被 #703 更正为「无证据命题」。
- **不是误归因的**：`archive/20261219-reports-old/android-a-slot-laneC-20261121.md:15-29`（发现/更正者）；`reports/android-a-slot-r110-20261215.md:8,102-110,157`（明确写 seg0 只有 `_b`、a 槽记录被覆盖，未据出厂段下结论）。
- **判定**：L3「≥3 次」**数量成立**，但 L3 R3 名单「11-20 报告 §3.1、11-21 laneC、12-15 r110」**需纠正**为上面四处（至少 3 个文档实例）。

### ③ 槽属性/BCB confound

- 11-18：`#672` 记录三发试装全「回 fastboot」，定因 `boot_a byte6=0xf7`（bit7 UNBOOTABLE+retry6）⇒ ABL 直接拒绝（`PITFALLS/sessions/308-unbootable槽标志污染整轮实验.md:3-8`）——**样本被污染**。
- 11-19：v3 3 发中 2 发 BCB 状态混淆（`boot-recovery`/`bootonce-bootloader`），按无效样本降级（`slim-v3:178,186-187`；`boot-audit:21`）——**样本被污染（状态混淆）**。
- 11-20：开工实测 `boot_a 0x82`（unbootable=1/retry=0），先修属性再测；失败后 ABL 写回 `0x82` 且 BCB 变 `boot-recovery`（`android-a-slot-attempt-20261120.md:15,24,38,40,55`）——**前置发现并复位；上机样本本身未被属性污染**。
- 12-15 r110：开工 `boot_a 0x22`（retry=4/succ=0/unb=0，非 unbootable），E1/E3 均在切槽前修到 `0x7a→0x7f`，落 `_b` 后 BCB 仍全 0（`android-a-slot-r110-20261215.md:46,63-66,80-82,100,156,169`）——**前置识别并处理，未污染**。
- 另：`--set-active=a` 不写 BCB 由 r128 实证（`android-aslot-ea-r128-20261217.md:14-18,46`），据此 `PITFALLS #702` 的 BCB 说法只适用于 `adb/fastboot reboot bootloader`。
- **判定**：L3「≥3 次」**成立**（11-18/11-19/11-20 三处）；把 12-15 r110 列入「污染整轮样本」**需限定**为「前置发现并复位」。

### ④ `fastboot --set-active` type GUID 半完成态 2 次

- 第 1 次 11-20 22:30–22:38：`--set-active` 半完成 → `out/gpt-slotfix-20261120/flip_active.py` 只补 active 位；22:35 dump 已显示 type GUID 翻到 b 侧、22:38 写入 `0319d383…`（`android-gpt-audit-r111-20261215.md:45,135`）。
- 第 2 次 11-21 15:21–16:39：又调两次 `--set-active=b`，GUID 侧搬走而 active 位停在另一侧 → ABL `ValidateSlotGuids: BootableSlot _b does not have valid guids` → 掉 fastboot（`bootloader-slotguid-brick-20261121.md:14-22,39-55`）。已知缺陷早在 `scripts/gpt-slot-flip-active.py` 头注记录但无门（`brick:40-41`）。
- **时点纠正**：a 侧非法一直持续到 12-17（`r121:18,36`、`r128:13`），不是 L3 #10 写的 12-15；12-18 E-F 才修回合法（`rawdump:35,43`）。
- **判定**：2 次**证实**；L3 #10 的持续时点**需纠正**。

### ⑤ 管道/截断 rc 吞失败（#584 / 12-18 `tee`）

- 12-18：`bash scripts/t2-stock-lun45.sh 2>&1 | tee reports/.../t2-stock.log` 未开 pipefail，脚本自判「不得判 T2 成功」并 `exit 4` 被吞成后台回执 `rc=0`，下一动作 `fastboot flash vbmeta_a` → `fastboot -w` 继续（`android-linux-destroyed-20261218.md:22,104-107`；`android-aslot-process-regression-20261218.md:22`）。脚本内 `PIPESTATUS` 早于 11-18 已修（`scripts/t2-stock-lun45.sh:15-16,97,124`），**缺口在调用侧**。
- fastboot 截断：`dc9b123e` 里 `fastboot getvar all | head -120` 致 ABL USB 栈不响应 OUT，需物理复位（`android-aslot-process-regression-20261218.md:30`）；判据见 `PITFALLS/README.md:272`（#584）与 `PITFALLS/sessions/27-Q24台架工具链教训.md:3-8`（#199「fastboot 客户端不得接 head/grep -q」）。
- **引用纠正**：`process-regression:30` 写「违反 PITFALLS #3」是错号——`.pi/AGENT-OPS.md:65` 的 #3 = 刷写/EDL 命令拆单条；应为 #584/#199 同族。L3 引 #584 正确。
- **判定**：2 次**证实**（截断机制本身未独立复现[未证实]，见 §4）。

### ⑥ 物理动作/交接无限推迟

- 11-21 09:17 落 recovery 后未当场 `dd logfs` 64 KiB，下一启动即覆盖，证据丢失（`android-a-slot-laneC-20261121.md:31-34`；`android-boot-audit-20261122.md:23`）。
- 12-18 交接链：brief 把「收尾总闸还没跑，等设备回 Linux 后跑」写进 brief 推迟；三段 handoff 无人负责收尾（`plugin-exec-acceptance-gaps-20261218.md:25-27`；`android-aslot-process-regression-20261218.md:38`）；`7fb180f0…` 交接单把破坏写成既定前提、无卡人项，下一棒 `411aa5ce` 继续写设备直到用户质询（`android-linux-destroyed-20261218.md:26-28,114-119`）。
- **判定**：≥2 次**证实**。

### ⑦ 12-18 收尾门禁=0 对照 r128

- 12-18 三会话（`92bee1be`/`dc9b123e`/`9a8602ec`）：本复核重算会话 jsonl 的 bash 命令，`check-doctor` **0/0/0**、`git commit` **0/0/0**、`trial.sh` **0/0/0**、`close-txn` **0/0/0** ⇒ 对照表 `android-aslot-process-regression-20261218.md:11-19` 的「0」**证实**。另 16:0x 前 `check-doctor` FAIL=7/WARN=8 有记录（`:32`）。
- r128（`2026-12-17T12-19-19-738Z_d56c5ea4…jsonl`）：本复核重算 `check-doctor` 调用 **6** 次、`git commit` 命令 **7** 条（含子仓/发送目录 commit）、`trial.sh` **0**、`close-txn` **0**。方向「r128 有门禁与提交」成立；但 **`trial.sh record = 有`（报告）／`1`（L3 回执）不实**：`reports/trials/index.tsv` 最后一条 12-12（`20261212T071523Z-t130-rust-binder-vk206`），下一条为 12-19；12-17 无任何 trial record。
- **判定**：对照方向**证实**；「r128 有 trial record（1 条）」**需纠正**（= 无/0）；L3 R7 仍成立为「收尾门禁不在执行链」（12-18 三处都 0）。

### ⑧ 归档件 `fsck.f2fs -l` 污染

- 12-18 13:34 对 `out/android-v3-bringup-20261120/metadata_stock.img` 直接跑 `fsck.f2fs -l`（1.16 的 `-l` 会改写镜像），硬链接使 `out/android-min-avb-20261118/metadata.img` 同 inode 一并被改；两件同变 `8024c326…`，与记录原厂 `a735fbc7…` 不符（`android-aslot-process-regression-20261218.md:31`）。
- 本复核现盘核对：`out/android-aslot-invest-20261218/quarantine/metadata_stock.img.polluted-8024c326` sha=`8024c326…` 在盘；`out/android-v3-bringup-20261120/metadata_stock.img` 现 sha=`a735fbc7…`（已恢复）；两件 inode 不同、link=1（硬链接已断）——与报告一致。
- **纠正**：L3 把 `PITFALLS #513`（`PITFALLS/README.md:211`）称「同类旧案」不准确——#513 是**读侧**页缓存位翻转与 O_DIRECT 纪律，不是「写工具原地改坏归档」。更近的类比是不存在同号条目；建议只保留「工具带副作用」的教训描述，不挂 #513 为同类。
- **判定**：事故**证实**；#513 类比**需纠正**。

---

## 3. 反复模式 → 根因 → 已修/未修/未证实 → 证据强度（总表）

> 状态按**当前工作树**现查（2026-12-19），与 L3 §4 的差异在「纠正/备注」列标出。

| 模式 | 次数（复核后） | 根因 | 当前已有 / 仍缺（已修/未修/未证实） | 证据强度 | 纠正/备注 |
|---|---|---|---|---|---|
| **R1 写盘/线刷/`-w` 覆盖非 Android 分区** | 3 次动作（11-17/11-18/12-18；11-18 非独立二次数据损失） | 目标写区 vs 当前 GPT 无逐 LBA 覆盖预测；`patch0` 把 `userdata` 扩到盘尾 | **部分已修**：`t2-stock-lun45.sh:112-158` 已接 `make-stock-guarded-xml.py` + 写后 `elden-gpt-guard.py`（canonical=`DEVICE/gpt-denial-limbus64/`）；`linux-gpt-apply.sh:163-175` 有 `gpt-preflight.py compare` 拒删分区。**仍缺**：写前覆盖预测（不依赖硬编码布局）、`fastboot -w`/`--set-active`/裸 rawprogram 前置；`android-linux-coexist-check.py` 仍硬编码旧 `linux17` 布局且唯一调用者 walkthrough 已 RETIRED（`:2`） | **强**（12-18 机读 GPT 前后对照；11-17/18 台账级） | L3 §4 说「未修 / t2 头注仍只要求…不判冲突」**已落后工作树**；应更新为「部分已修（LUN0 canonical+护栏 XML），覆盖预测未修」 |
| **R2 `fastboot --set-active` 半完成态/砖** | 2 次（11-20、11-21） | `SetActiveSlot` 非幂等（搬 11 对 type GUID + 切 boot LUN），中断即半完成；无 GUID 判据前置 | **判据已立 / 自动门未修**：`gpt-slot-flip-active.py` 头注、`recover-lun4-slotguid.sh`（默认 dry-run）已有；**缺** 写前/写后 `boot_<slot>` vs `abl_<slot>` 判据自动阻断与禁用裸 `--set-active` 重复 | **强**（ABL 源码 `PartitionTableUpdate.c` + logfs 原文） | L3 #10 的「持续到 12-15」→ 应改「持续到 12-17；12-18 E-F 修回合法」 |
| **R3 logfs/旧证据误归因** | ≥3 个文档实例（11-19 v3:179；11-20 attempt:44-46；11-21 mech-rejudge:276/370；`#702` 同源） | `logfs` 只写 seg0，seg1+ 出厂遗留；把出厂段当本次启动证据 | **判据已修 / 机械门部分**：`PITFALLS #703/#937` 成文；walkthrough recovery 分支已自动抓 logfs（`laneC:187`）。**未证实**：recovery 里 `/dev/block/by-name/logfs` 是否可用（`laneC:189`）。**缺** 判据脚本化 fail-closed | **强**（sha 逐段对照出厂包，`laneC:15`） | L3 R3 名单**需纠正**（laneC/r110 是更正者） |
| **R4 槽属性/BCB confound** | 4 次出现（11-18/11-19/11-20 确证污染；12-15 前置复位未污染） | `boot_x` byte6 bit7=UNBOOTABLE 使 ABL 直接拒启；BCB 被 recovery/工具写回 | **判据成文 / 非强制前置**：`#672/#695/#702/#677`、`slot-attr.py`、`t2-stock-lun45.sh:31-38` 写前 show；r128 证 `--set-active` 不写 BCB。**缺** 所有 a 槽实验脚本强制 pre/post 属性+BCB 判据 | **强**（实测 GPT 属性 + BCB 读取） | L3 把 12-15 列「污染样本」需限定为「识别并复位」 |
| **R5 管道/截断把失败判成功** | 2 次（#584/#199 族；12-18 `tee` 吞 exit 4） | 调用侧 `cmd \| tee/head` 未 pipefail/未取 PIPESTATUS；SIGPIPE 打断 fastboot bulk | **部分已修**：`t2-stock-lun45.sh` 脚本内 `PIPESTATUS`（`:97,124`）；`check-shell-hygiene.py` H2/H5 静态扫描（`scripts/check-shell-hygiene.py:8-12`）。**未修**：`bash script \| tee`（后续不读 `$?` 的形状）无静态规则；执行包装无「自判失败即阻断同批后续写」 | **强**（会话 jsonl rc 回执 + 日志尾）；「getvar|head 挂死」机制未独立复现[未证实] | `process-regression:30` 引「PITFALLS #3」错号，应为 #584/#199 |
| **R6 证据窗口依赖人工/交接无限推迟** | ≥2 次（11-21 09:17 丢 seg0；12-18 交接链推迟收尾） | 落 recovery 后不立刻 `dd logfs` 即被覆盖；交接 brief 无卡人项/验收结构化字段 | **规则已补 / 机械门未修**：`.pi/AGENT-OPS.md:64` 补「会话接力也要收尾」；插件侧 handoff/taskboard 待 owner 裁定（`process-regression:52`） | **强**（brief 原文 + 交接单抽读） | — |
| **R7 收尾门禁不在执行链** | 12-18 三会话（对照 r128 有门禁/提交） | handoff/taskboard done/`auto_switch off` 三处都不检查脏工作区/门禁/record | **未修**（插件层无钩子；`reports/plugin-exec-acceptance-gaps-20261218.md:46-54`）。**已证实**：12-18 三会话 check-doctor/git commit/trial/close-txn = 全 0 | **强**（三会话 jsonl 命令重算） | r128「trial record=有/1」**需纠正**（实为 0；`reports/trials/index.tsv` 无 12-17 条） |
| **R8 归档件被原地改写工具污染** | 1 次直接（12-18）+ 未见同号旧案 | 对归档 `.img` 直接跑 `fsck.f2fs -l`（会改写）；硬链接一坏坏两 | **规则已修 / 机械门未修**：`AGENTS.md:30`、`.pi/AGENT-OPS.md:63` 已有禁令；**缺** `out/`/`backup/` 只读/哈希护栏或包装拒归档路径 | **强**（quarantine 件 sha `8024c326…` + 现件 `a735fbc7…`） | `#513` 是读侧页缓存旧案，**非同类**，L3 类比需纠正 |

**模式计数**：证实 6（R1/R2/R4/R5/R6/R8）／需纠正 2（R3/R7）／证据不足 0。

---

## 4. 事实 / 推断 / 未证实（分层）

**事实（有直接证据）**
- 三次覆写动作的机制与 LBA 数字（12-18 机读 GPT 前后对照；`android-linux-destroyed-20261218.md:44-57,82-85`）。
- 12-18 三会话门禁/提交/record 全 0（会话 jsonl 重算；与 `process-regression:11-19` 一致）；r128 无 trial record（`reports/trials/index.tsv` 无 12-17 条；会话 `trial.sh` 调用 0）。
- `logfs` 只写 seg0、seg1+ 与出厂包逐段 sha 相同（`laneC:15`）。
- `--set-active` 不写 BCB（`r128:14-18,46`）；ABL `ValidateSlotGuids` 判据原文（`brick:47-55`）。
- 归档 metadata 污染与恢复（quarantine sha 与现件 sha 现盘核对）。
- 「与模型切换无关」的裁定（`process-regression:4,6`）。

**推断（由事实推出、无单独样本）**
- 11-17 时 `linux17` 数据被物理归零的范围（台账级，`RUNBOOK:94`）。
- 11-18「第二次被毁」为动作计数（本复核指出其表内无 `linux17` 条目）。
- r121 `metadata` 写坏的写入方 = a 槽 Android 启动侧（`r121:129`；排除法归因）。
- 11-19 两发「不能排除启了 recovery」被 L3 写成「被污染」（`slim-v3:178,186-187`）。
- 11-17/11-18 是否有 write-preflight 覆盖比对（无报告记载）。

**未证实 / 缺口（不得当结论）**
1. a 槽失败真根因未闭环（`android-boot-audit-20261122.md:72-76`；12-18 叠加 capex 损坏/zygote 崩溃 `rawdump:74-79`；仍无一发 a 槽进桌面）。
2. 12-18 E-I 的 a 槽启动结果未取得（`rawdump:85-88`），设备态后续走向由 17:13 下一会话读到 Linux `_b`（`linux-destroyed:20`）。
3. `fastboot getvar all | head` 致 ABL USB 栈挂死的机制未独立复现（`process-regression:30`）。
4. `recovery` 内 `/dev/block/by-name/logfs` 是否可用（`laneC:189`）。
5. 11-16 夜间 GPT-minimal 精确写入时刻（`gpt-audit:151`）。
6. `linux17` 无全量 rootfs 归档、主机 67 GiB 容不下 193 GiB（`linux-rebuild-plan:9`）。
7. 插件侧 handoff/taskboard 验收与收尾闸待 `~/pi-plugins` owner 裁定（`process-regression:52`）。
8. 11-17/11-18 的写入前覆盖比对是否存在（无记载）。

---

## 5. 来源

- L3：`reports/android-line-history-retrospective-20261219.md`
- 关键原始件：`reports/android-linux-destroyed-20261218.md`、`reports/android-aslot-process-regression-20261218.md`、`reports/android-aslot-rawdump-rootcause-20261218.md`、`reports/android-aslot-ea-r128-20261217.md`、`reports/android-aslot-root-r121-20261217.md`、`reports/android-boot-recovery-r127-20261217.md`、`reports/android-a-slot-r110-20261215.md`、`archive/20261219-reports-old/android-a-slot-attempt-20261120.md`、`archive/20261219-reports-old/android-a-slot-laneC-20261121.md`、`archive/20261219-reports-old/a-slot-h5-three-way-20261121.md`、`archive/20261219-reports-old/android-a-slot-mech-rejudge-20261121.md`、`archive/20261219-reports-old/android-boot-audit-20261122.md`、`reports/android-gpt-audit-r111-20261215.md`、`archive/20261219-reports-old/bootloader-slotguid-brick-20261121.md`、`archive/20261219-reports-old/bl-stuck-20261118-forensics.md`、`reports/linux-rebuild-plan-20261218.md`、`reports/plugin-exec-acceptance-gaps-20261218.md`
- 规则/脚本/台账：`RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md`、`PITFALLS/README.md` 与 `PITFALLS/sessions/{308,334,27,166}`、`scripts/t2-stock-lun45.sh`、`scripts/elden-gpt-guard.py`、`scripts/linux-gpt-apply.sh`、`scripts/android-linux-coexist-check.py`、`scripts/android-v3-bringup-walkthrough.sh`、`reports/trials/index.tsv`
- 会话 jsonl 重算对象：`.pi/sessions/2026-12-17T12-19-19-738Z_d56c5ea4…jsonl`、`.pi/sessions/2026-12-18T{05-31-53-469Z_92bee1be,07-15-38-480Z_dc9b123e,07-48-51-252Z_9a8602ec}…jsonl`
