# 第二十九轮 父代理复核清单

> 每条 lane：`gate.sh --lane x` 独立复跑 + 抽 2 件产物 + 越界写入检查。外发锚点单独查。

## 通用
```bash
cd /home/xuqianhui/y700-elden
git status --porcelain | tee /tmp/r29-status.txt
bash .pi/plans/2026-12-06-第二十九轮-通信收尾-精简二刀-supervisor复现/gate.sh --lane <x>; echo rc=$?
```
越界：`TASKS/README.md`、`INDEX.md`、`PITFALLS/*`、`DEVICE/*`、`RESOURCES/*`、`TASKS/NEXT.md` 不得出现改动；
`out/mail-*/SENT.md` 不得新增；`send-approval` 状态文件不得变。

## a 通信收尾
```bash
cat out/mail-close-r29/send-targets.tsv
cat out/mail-close-r29/baseline.tsv
python3 scripts/mail-draft-check.py --self-test | tail -3
git diff --stat patches/upstream | tail -5
git diff patches/upstream/*/SEND.sh | grep -E '^[+-](To|Cc):' | head -20
```
- 抽 1 个系列：改后 To/Cc 与 `reports/mail-target-review-20261206.md` 的「应含收件人」逐项对；确认正文/Subject 没动。
- 抽 1 个 BASELINE.tsv：`tree_ref` 指向的树在 `versions`/报告里有出处。
- 外发锚点：`find out -name SENT.md -newermt '2026-12-06 11:00'` 应为空。

## b 精简二刀
```bash
awk -F'\t' '{s+=$2} END{printf "reclaim2=%.0f MiB\n", s/1048576}' out/repo-slim2-r29/reclaim2.tsv
du -sh reports/artifacts reports 2>/dev/null
git status --porcelain | grep '^ D ' | head
python3 scripts/reports-orphan-check.py --check | tail -2
```
- 抽 2 件压缩件：`sha256sum <件>` 与旁边 `.sha256` 一致；还原命令可执行（dry-run 即可）。
- 确认没有删被 `INDEX/TASKS/PITFALLS` 引用的篇：`grep -r <基名> INDEX.md TASKS PITFALLS | head`。

## c supervisor 可复现
```bash
cat out/droidloom-supervisor-repro/build/sha256.txt
bash scripts/droidloom-supervisor-repro.sh --self-test | tail -3
sed -n 1,20p out/droidloom-supervisor-repro/build/diff.tsv 2>/dev/null
grep -n 'ROOTCAUSE:' reports/droidloom-supervisor-repro-r29-20261206.md
```
- 亲自 `sha256sum` 产物与 `sha256.txt` 对；逐字节复现则与设备在役 `0f175d5c…` 比（不写设备，只读 sha 从 28 轮报告取）。
- 抽 `diff.tsv` 两行，看报告解释是否落到具体段/符号/工具链版本。

## 收口（父代理）
1. 两轮 gate 全绿后：`reports-index.py` 重生成 → `orphan --check` 0 → `docs-health` 0 FAIL。
2. `scripts/check-doctor.sh --fast`：基线（12:2x）= **FAIL=0 WARN=3**，不得新增 FAIL。
3. SSOT 同步：TASKS/NEXT 开放项、D10/D6/T57/T105 指针、本轮 PLAN §6 结果。
4. 设备收尾回读：`device-ctl who`、`systemctl --failed`、cell `Android is ready`、OSK 单元 active。
5. 工作区 clean 后一次 commit（父代理执行）。
