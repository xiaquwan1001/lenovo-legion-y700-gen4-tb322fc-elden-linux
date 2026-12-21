# receipt — r111 lane A 独立复核（2026-12-15）

## 1. 结论

- **整体 PASS**（5/5 gate 满足；独立解析二进制复现；无假绿；零设备写）。
- gate 判定：① PASS（§1 19 行时间线表，五列齐）；② PASS（LUN0 18 行 + LUN4 78 行，字段 label/start..end/sectors/size/type/unique/attrs × stock、11-18成功、11-20 22:08、现态；`tables.md` 重跑 sha `894292b0` 同）；③ PASS（§0/§3/§4 直接结论+逐条证据；含 3 处 P2 文字需订正）；④ PASS（§5 十条边界 + §6 N1-N5 动作/判据/回退）；⑤ PASS（脚本仅 `dd if=`/`qbootctl -a`/`cat`，设备读数 `Active slot: _b`、boot_id `b6eabae0…` = r110 收尾态；lane A git 足迹仅白名单，`out/` 被忽略）。
- **需父会话修（P2，不推翻核心结论）**：① 报告 §3 D1 / §1#4「`pstoredump` 改名 `pstoredu`」不实——实测 dump `985be289` idx14 label 仍为 `pstoredump`；② §2.2 举例「11-20 22:08 `boot_a 0x77`」实为 `0x82`（`0x77` 是 stock），`boot_b 0x37` 对；③ §1#2 文件名 `gpt_before-esp-20261108_primary` 漏 `-0934`（sha `4c01d222` 对）；可选：头注「三次 dd if=」实为 6 次、§2.1 pstoredump 现态 start..end 未列。
- 复核时刻 `git status` 有 2 个白名单外已跟踪文件（`reports/android-a-slot-r110-20261215.md`、`versions/send-log.tsv`）被改，mtime 17:50:45 晚于 worker 收尾（17:46），内容 = r110:26 的 r111 订正 + 无关 send-log 行 ⇒ 父会话并发收口，非 lane A 越界。

## 2. 关键数字 + 复现命令

- 现态 LUN4（`verify/lun4-primary.bin` sha `e91b5bff…`）：`boot_a.type == abl_a.type == 77036cd4…`（a 非法），`boot_b.type=20117f86… ≠ abl_b.type=bd6928a1…`（b 合法）；stock/11-18 成功/11-20 22:08 则 a 合法、b 非法；翻点在 11-20 22:08→22:35。
- LUN0：`super 90504..5857671`（22.0 GiB）/`metadata 5857704..5874087` 全程未变；`userdata 5972392..123871226`（449.748 GiB）→ 11-18 20:09 起 `5972392..73277434`（256.748 GiB）；label 未变。LUN4 stock vs 现态 = 64 项差，type GUID 22 项 = 11 对纯交换。
- 反假绿：worker `gptcmp.py` 同件 0 差 / 异件 64 差（与自写 parser 一致）；`diffall.py` 重跑 == `gpt-diff-matrix.txt`；6 个 artifact 副本 == `out/` 原件 sha；报告 sha `53e1179c…`。
- 证据：`reports/artifacts/review-r111-android-20261215/{review_gpt.py,check1_lun4_guids.txt,check2_lun0_geom.txt,check3_diffs.txt,check4_evidence_refs.txt,check5_footprint.txt}`；复核报告 `reports/review-r111-android-20261215.md`。

```sh
cd /home/xuqianhui/y700-elden
D=reports/artifacts/review-r111-android-20261215
sh $D/check1_lun4_guids.sh
sh $D/check2_lun0_geom.sh
python3 $D/review_gpt.py diff backup/official-rom-15.10.259/gpt_main4.bin out/android-gpt-audit-r111-20261215/verify/lun4-primary.bin
python3 out/android-gpt-audit-r111-20261215/diffall.py
python3 out/android-gpt-audit-r111-20261215/mktables.py
```
