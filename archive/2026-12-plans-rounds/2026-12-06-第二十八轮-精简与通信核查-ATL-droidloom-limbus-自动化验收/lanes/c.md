# lane c — 邮件投递目标复核（零外发，只读）

对象 = `out/mail-20261209/ping-01..04` + 在飞 `patches/upstream/{elden-dts-v10-delta,wcn7861-bt-v3,aw88461-v3,m8-mdss-v6}/SEND.sh`（dwc3-v17 与 ping-04 目标面同，合并计）。

## 命令（全部只读；无 SMTP、无发信）

```
perl build/elden-tree/scripts/get_maintainer.pl --no-git --no-rolestats -f <file>     # 已有文件
perl build/elden-tree/scripts/get_maintainer.pl --no-git --no-rolestats < patch       # 新增文件（git-mode）
grep -n '^POWER SUPPLY CLASS\|^QUALCOMM CAMERA\|^DRM DRIVER for Qualcomm display\|^DESIGNWARE USB3\|^USB SUBSYSTEM\|^BLUETOOTH DRIVERS\|^QUALCOMM BLUETOOTH\|^SOUND$\|^OPEN FIRMWARE.*BINDINGS\|^ARM/QUALCOMM SUPPORT' out/upstream-targets-20261205/02-MAINTAINERS-master.txt
awk -F'\t' '{print $1,$2,$3}' out/mail-audit-20261206/targets/targets.tsv            # 逐地址表
bash <本轮>/gate.sh --lane c
```

## 原始读数

| 项 | 读数 |
|---|---|
| MAINTAINERS 副本 | `build/elden-tree/MAINTAINERS` 31 038 行（7.4-rc3 aebb72744764）／`out/upstream-targets-20261205/02-MAINTAINERS-master.txt` 31 011 行（2026-12-05 现取） |
| get_maintainer 原文 | `out/mail-audit-20261206/targets/get_maintainer.txt` 116 行（18 文件 + 4 系列 git-mode） |
| 逐地址表 | `targets.tsv` 69 数据行 / 8 系列（每系列 5–12 行），每行有 addr + `MAINTAINERS:行号` 类 source |
| 4 封 ping | 错配 = 0／缺收件人 = 0／多发列表 = 0（17 地址 + 10 列表位） |
| 在飞 SEND.sh | 错配 0／缺收件人 3（elden-dts 缺 Abel、m8-mdss 缺 Rob Clark + freedreno）／多发列表 1（aw88461 的 alsa-devel）／地址规范 5 |
| 无地址命中（阴性对照） | `grep Felipe MAINTAINERS` 两副本 0 命中，get_maintainer 仍输出他 ⇒ 来源 = binding YAML `maintainers:` 字段 |
| gate | `--lane c` rc=0（c1–c9 全 ok） |

## 判据

- 个人地址必须有 `source`：MAINTAINERS `M:/R:` 行号，或明确写出「MAINTAINERS 无此地址、来源 = binding YAML / 历史线程」。
- 列表地址必须属于该补丁子系统（`L:` 行号给证）；umbrella 段与 `K:` 正则段不计缺收件人。
- 基线：`BASELINE.tsv` 有则记 `tree_ref`，无则用 README/cover 的实测 sha，并标出 `send-preflight.sh:199-203` 会 rc=2。

## 回滚

只新增 3 个文件（`reports/mail-target-review-20261206.md`、`out/mail-audit-20261206/targets/{targets.tsv,mismatch.tsv,get_maintainer.txt}`）：
`rm -r out/mail-audit-20261206/targets && rm reports/mail-target-review-20261206.md` 即净；未改草稿、未改 `SEND.sh`、未 commit。
