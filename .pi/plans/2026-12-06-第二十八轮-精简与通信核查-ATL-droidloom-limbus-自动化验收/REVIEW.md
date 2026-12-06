# 第二十八轮 父代理复核清单（L0 用，不写进 gate）

> 口径：子代理自报成功不可信；**L0 只做 4 个廉价锚点 + 独立重跑 gate**，数字必须能指回命令。
> 每条 lane：① `gate.sh --lane x` 独立复跑；② 抽 2 件产物回查原始读数；③ 检查越界写入（`git status` 白名单外）；④ 设备 lane 另加「设备现态回读」。

## 通用锚点（每 lane 都跑）

```bash
cd /home/xuqianhui/y700-elden
git status --porcelain | tee /tmp/r28-status.txt
bash .pi/plans/2026-12-06-第二十八轮-精简与通信核查-ATL-droidloom-limbus-自动化验收/gate.sh --lane <x>; echo rc=$?
```

越界判据：除本 lane 白名单（PLAN §1）+ `reports/README.md`（生成器）+ `versions/*.tsv`（a/b 授权）外，
不得出现 `TASKS/README.md`、`INDEX.md`、`PITFALLS/*`、`DEVICE/*`、`RESOURCES/*` 的改动；
不得出现 `out/mail-*/SENT.md` 或 `send-approval` 状态变化（外发禁区）。

## a 仓库精简

```bash
awk -F'\t' '{s+=$2} END{printf "reclaim=%.0f MB\n", s/1048576}' out/repo-slim-r28-20261206/reclaim.tsv
df -h / | tail -1
du -sh out reports/artifacts 2>/dev/null
python3 scripts/reports-index.py --check && python3 scripts/reports-orphan-check.py --check
~/.pi/agent/bin/docs-health --brief | tail -1
```
- 抽 2 行 reclaim.tsv：`ls -l` 原路径/归档路径是否与 action 一致；`sha256sum` 是否与 evidence 对得上。
- 重点查：**没有删/改 git 跟踪文件**（`git status` 里不能有 ` D `）；没有动 `backup/official-rom-*`、`bootslot-b/`、`out/boot-elden-vk18*`。

## b 邮件频率与收件人防重

```bash
python3 scripts/send-rate.py --self-test | tail -1
python3 scripts/mail-rcpt-dedup.py --self-test | tail -1
python3 scripts/mail-rcpt-dedup.py --check out/mail-20261209/ping-*.txt; echo rc=$?
python3 scripts/mail-draft-check.py --quiet out/mail-20261209/ping-*.txt; echo rc=$?
head -5 out/mail-audit-20261206/rate/reconcile.tsv
```
- 抽 1 条「补记」：`grep <series> versions/send-log.tsv` 是否真有一行，且可在 `sent-*.txt`/`SENT.md` 找到对应。
- 外发锚点：`git log --oneline -5` 与 `ls out/mail-20261206* 2>/dev/null` 均无 `SENT.md`。

## c 邮件投递目标复核（只读）

```bash
awk -F'\t' 'NF>=4{print $1}' out/mail-audit-20261206/targets/targets.tsv | sort | uniq -c
awk -F'\t' 'NF>=4 && ($2==""||$4==""){print}' out/mail-audit-20261206/targets/targets.tsv
```
- 抽 3 个个人地址：报告里给的 `MAINTAINERS:file:line` 亲手 `grep -n "<addr>" MAINTAINERS`（无本地树则用报告声明的来源复核一次）。
- 抽 1 封信：报告 To/Cc 集合与草稿 `sed -n '1,40p' out/mail-20261209/ping-0X*.txt` 逐字对照（含折行）。
- 查「只读」：`git diff --stat out/mail-20261209 patches/upstream` 必须为空（草稿/SEND.sh 未被改）。

## d ATL GLES

```bash
awk -F'\t' 'NF>=3{print $1"\t"$2"\t"$3}' out/atl-r28-20261206/summary.tsv
bash scripts/atl-sandbox.sh --self-test | tail -2
grep -n 'ROOTCAUSE:' reports/atl-gles-r28-20261206.md
```
- 抽 `gles3jni` 的原始日志：`out/atl-r28-20261206/` 下该 APK 的 atl.log/raw 行，与 summary 归因对照。
- `:0` 隔离锚点：`grep -c 'vscreen\|REFUSE' reports/atl-gles-r28-20261206.md`；再抽一次 `vscreen list` 确认用的是 headless profile。

## e limbus（设备）

```bash
awk -F'\t' '{print $1}' out/limbus-r28-20261206/matrix.tsv | sort | uniq -c
find out/limbus-r28-20261206 -type f | wc -l
timeout -k 5 60 scripts/device-ctl who
timeout -k 5 60 ssh root@192.168.7.1 'systemctl --failed --no-legend | wc -l; adb -s 10.177.0.2:5555 get-state 2>/dev/null'
```
- 抽 `.hkr` 原件：`grep -a 'Root_Detection\|20059' <证据文件>` 与报告数字一致。
- 回滚锚点：报告给的 supervisor sha 与设备现件 `sha256sum /usr/bin/droidloom-supervisor` 一致（改前值）。

## f droidloom（设备）

```bash
awk -F'\t' 'NF>=4{print $1"\t"$4}' out/droidloom-r28-20261206/generations.tsv
timeout -k 5 60 ssh root@192.168.7.1 'droidloomctl status 2>&1 | tail -5; systemctl --failed --no-legend | wc -l'
```
- 若报 PASS：独立 `adb -s 10.177.0.2:5555 shell getprop sys.boot_completed`（=1）复核。
- 若报 ROOTCAUSE：抽 1 条判据工具缺陷，看报告给的 `file:line` 是否真存在。

## g 自动化验收

```bash
bash scripts/acceptance-automation.sh --self-test | tail -3; echo rc=$?
cat out/acceptance-r28-20261206/run.tsv
git diff --stat scripts/device-ctl
```
- 抽 touch：同一坐标连点两次 + 阴性空白点，读数落盘文件是否两跑一致。
- 抽 audio：`verdict.tsv`/RMS 原始值与阈值行（AUDIBLE_RMS）对照，NEG 档必须 < 阈。
- 设备复原：`ssh root@192.168.7.1 'gsettings get org.gnome.desktop.session idle-delay; systemctl --failed --no-legend | wc -l'` = 300 / 0。
