# Review — r111 lane A · ANDROID-GPT-AUDIT（独立复核，2026-12-15）

> 复核对象：`reports/android-gpt-audit-r111-20261215.md`（sha256 `53e1179c…`，与回执一致）、
> `reports/artifacts/r111/ANDROID-GPT-AUDIT/receipt.md`、`out/android-gpt-audit-r111-20261215/**`、
> `reports/artifacts/android-gpt-audit-r111-20261215/**`。
> 判据：`.pi/plans/2026-12-15-r111.md` §1 lane A「验收判据（gate）」①-⑤。
> 方法：**独立解析二进制 dump**（自写 parser `reports/artifacts/review-r111-android-20261215/review_gpt.py`，
> 不 import worker 代码；EFI 4096B 扇区，primary/backup 两种布局）+ 抽查 worker 脚本/证据行号/sha。
> 本复核只读、未 ssh、未设备写，只写复核产物目录。

## 1. 五条 gate 逐条判定

| gate | 判定 | 证据（命令 + 摘录落 `reports/artifacts/review-r111-android-20261215/`） |
|---|---|---|
| ① 历史时间线表（事件/时间/Android 结果/当时 GPT 状态/证据指针） | **PASS** | 报告 §1（:30-50）19 行表，列 = 时间/事件/Android 结果/当次 GPT 状态（LUN0/LUN4 sha8+描述）/证据指针；每行有指针。 |
| ② 逐分区差异表覆盖 LUN0+LUN4，含 label/start/end/size/type GUID/attrs，至少 stock、11-18/19 成功态、现态 | **PASS** | 报告 §2.1（LUN0 18 行）+ `reports/artifacts/android-gpt-audit-r111-20261215/tables.md`（LUN4 **78 数据行**，`awk` 实测）；列 = idx/label/start..end/sectors/size/type GUID/unique GUID/attrs×4 状态（stock、11-18成功、11-20 22:08、现态 17:31）；`mktables.py` 重跑输出与 artifact **sha 相同**（`894292b0…`）。11-19 无六 LUN dump 已在报告 §1#12/§5#2 明示，LUN0 以 11-21 forensics（`755609da…`）代表。 |
| ③ 对「是否 GPT 大小/label 改动」直接结论 + 逐条证据（sha/行号/命令） | **PASS（有 3 处文字需订正，见 §3）** | §0 #1-8 直接结论 + §3 D1-D7 + §4 E1-E16（sha/行号/命令）。独立复算核心数全部成立（见 §2）。 |
| ④ 未取证边界 + 下一步（动作/判据/回退） | **PASS** | §5 十条边界（含 11-19 dump 缺失、a 槽 cmdline 无样本、因果不可只读证明）；§6 N1-N5 每行有「动作/判据/代价·回退」，N5 给出 r110:26 纠错路径。 |
| ⑤ 零设备写 + 越界 diff | **PASS（附注）** | 脚本审计：`dump-live-gpt.sh`/`verify-live-gpt.sh` 仅 `dd if=`（无 `of=`）、`qbootctl -a`/`qbootctl`、`cat`；无 fastboot/reboot/set-active。设备读数 `Active slot: _b`、`_a 0/0/1`、`_b 1/1/1`、`boot_id b6eabae0…` = r110 收尾态。git 白名单：lane A 足迹仅报告+artifact+receipt+`out/`（`out` 被 `.gitignore:54 /out/*` 忽略）。**附注**：复核时刻 `git status` 另有 2 个已跟踪文件被改（`reports/android-a-slot-r110-20261215.md`、`versions/send-log.tsv`，mtime 17:50:45，晚于 worker 收尾 17:46）——是父会话并发收口（r110 N5 订正 + 无关 send-log 行 `reply-gjorgji-camss`），**非 lane A worker 越界**。 |

## 2. 独立抽样验数（不照抄 worker 自查）

1. **现态 LUN4 GUID 摆位**（自写 parser `check1_lun4_guids.txt`）：
   - 现态 `verify/lun4-primary.bin`（sha `e91b5bff…`，hdr/arr CRC OK，78 项）：
     `boot_a.type == abl_a.type == 77036cd4-03d5-42bb-8ed1-37e5a88baa34`（**相等=非法**）；
     `boot_b.type=20117f86… ≠ abl_b.type=bd6928a1…`（b 合法）。
   - 对照：stock `gpt_main4` / 11-17 T1 / 11-18 成功 / 11-20 22:08 均 **a 合法、b 非法**；
     11-20 22:35 起翻转为 **b 合法、a 非法**（r110 pre 与现态同）。翻点与报告 §0#5/§1#14 一致。
2. **LUN0 几何/label**（`check2_lun0_geom.txt`）：
   - `super` 90504..5857671（22.0 GiB）跨 stock→现态**未变**；`metadata` 5857704..5874087（16384）**未变**；
     `userdata` stock/11-18成功 `5972392..123871226`（449.748 GiB）→ 11-18 20:09 后及现态 `5972392..73277434`（256.748 GiB）；label 全程未改名；
     `linux17` 73277435..123871226（193.0 GiB）；12-14 后现态 `pstoredump` 缩为 5939624..5970343（120 MiB）+ `pstoreblk` 5970344..5972391（8 MiB）。
   - LUN0 11-18 成功 vs stock-512G = **0 差异**；11-18 成功 vs 11-18 20:09 写后 = 4 项（userdata 缩 + linux17 + vbmeta_system type/attrs 换边）。
   - LUN4 11-18 成功 vs stock = 仅 `boot_b` attrs `0xf3→0xf2`（1 项）。
   - LUN4 stock vs 现态 = 64 项不同，其中 **type GUID 22 项 = 11 对 `_a/_b` 纯交换**（abl/aop/boot/devcfg/dtbo/hyp/keymaster/modem/qupfw/tz/vbmeta），与报告 §2.2 一致。
3. **r110:26 矛盾**（`check4_evidence_refs.txt`）：`git show HEAD:reports/android-a-slot-r110-20261215.md` 的 :26 含 `boot_a` guid ≠ `abl_a` guid ✅；实测 dump 为**相等** ⇒ 原行确与实测矛盾。工作树已被父会话加 r111 删除线订正。
4. **fstab**：`vendor_boot_a-first-stage-fstab.qcom`（sha `0a14501a`，与 `out/vendor_boot_x/x/first_stage_ramdisk/` 同）含 17 行 `by-name/`、16 处 `slotselect`，无分区大小字段（仅 f2fs 选项 `reserve_root`/`reservedsize`）；`ramdisk.cpio` 内可见 `fstab.qcom`/`by-name/boot` 串 ⇒ 解包真实。
5. **反假绿**：worker `gptcmp.py` 同件 diff = 0 行、stock vs 现态 LUN4 = 64 行（与自写 parser 一致）；`diffall.py` 重跑与 artifact `gpt-diff-matrix.txt` **逐字节相同**；artifact 6 个副本与 `out/` 原件 sha 全同；报告 sha `53e1179c…` 与回执一致。
6. **证据行号抽查**：forensics :12/:37/:46/:84/:195-203/:209、slotguid-brick :1/:17/:40/:47/:51、pstore :12-13、G1:20、commit `ed8835a891`、r110:53 `block_count 67305043`、主备 sha（`813c7b97/bd68a833/e91b5bff/1c5ce31c`）均核实存在且内容相符。

## 3. 需父会话修的文字问题（P2，均不推翻核心结论）

1. **(P2) `pstoredu` 不实**：报告 §3 D1 与 §1#4 称「`pstoredump` 另名 `pstoredu`」。实测 GPT-minimal dump `985be289…`（idx14 label = **`pstoredump`**，未改名）；该文字沿自 `archive/20261219-reports-old/bl-stuck-20261118-forensics.md:12`。请改为「`pstoredump` 未改名（仅 `super`/`userdata` → `elden-super`/`elden-data`）」，或注明 forensics 原文有误。
2. **(P2) 归因示例数值错**：报告 §2.2「stock→11-20 22:08 attrs」括号举例「`boot_a 0x77`、`boot_b 0x37`」。实测 11-20 22:08 `boot_a` = **0x82**（unbootable，`0x77` 是 stock 值），`boot_b` = 0x37 正确；`tables.md` 该格正确显示 `tries=0,unbootable`。修文字示例即可。
3. **(P2) 文件名少后缀**：报告 §1#2 引 `backup/HA2EXB0E-16+512/gpt_before-esp-20261108_primary`；实际文件是 `gpt_before-esp-20261108-0934_primary.bin`（sha `4c01d222` 对）。补 `-0934`。
4. **(P2，可选) 读数计数措辞**：报告头（:4）「设备侧只做三次只读 `dd if=` 读取」；两个脚本合计 6 次 `dd if=`（dump 轮 2 次 + verify 轮 4 次）+ qbootctl/cat 查询。语义无害，建议改「两轮只读 dd if=（共 6 次）」。
5. **(P2，可选) pstoredump 现态几何**：§2.1 表 idx14 只以 `geom★（120 MiB）` 标注，未列现态 `start..end`（5939624..5970343 / 30720 扇区）；可补齐（主 table 为 stock 基准布局所致）。

## 4. 结论

**整体 PASS**：5 条 gate 均满足；核心结论（label 近 1 月未改、`userdata` 449.748→256.748 GiB 发生在 11-18 20:09、`super` 22.0 GiB/metadata 未变、现态 a 侧 `boot_a==abl_a` 非法、r110:26 矛盾）已由独立解析二进制复现，**无假绿**（diff/表/副本一致性均通过），零设备写。

**需父会话处理**：上列 3 条必改文字（pstoredu / boot_a 0x77 / 指纹文件名）+ 2 条可选措辞；以及收口时确认 r110:26 的 r111 订正与 `versions/send-log.tsv` 新增行是父会话预期改动（本复核确认其 mtime 晚于 worker 收尾）。

## 5. 复现命令

```sh
cd /home/xuqianhui/y700-elden
D=reports/artifacts/review-r111-android-20261215
sh $D/check1_lun4_guids.sh            # GUID 摆位（stock/成功/失败/现态）
sh $D/check2_lun0_geom.sh             # LUN0 userdata/super/metadata 等几何
python3 $D/review_gpt.py diff backup/official-rom-15.10.259/gpt_main4.bin \
    out/android-gpt-audit-r111-20261215/verify/lun4-primary.bin   # 64 项 / type 22 项
python3 out/android-gpt-audit-r111-20261215/diffall.py            # == gpt-diff-matrix.txt
python3 out/android-gpt-audit-r111-20261215/mktables.py           # == tables.md (sha 894292b0)
git show HEAD:reports/android-a-slot-r110-20261215.md | grep -n 'boot_a. guid'
```
