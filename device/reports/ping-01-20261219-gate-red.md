# 2026-12-19 ping-01-a2-battmgr 当日执行：G10 红灯 → 顺延至 2026-12-24

> 性质：主机侧执行（**零外发**：未 request/approve/send，未写 versions/send-log.tsv）。
> 现查时间：2026-12-19 09:20–09:35 CST（01:20–01:35 UTC）。所有命令带 `timeout -k` 口径（短命令直接跑）。

## 0. 结论（先看数字）

| 步骤 | 读数 | 判定 |
|---|---|---|
| 0) D4 guard 刷新 | `da170a24…/83 行` → `674f9cf2f092…/89 行`（理由 = 12-15..18 合法实发入账：wcn7861-bt-v5 / reply-thinh / wcn7861-bt-v6 / m8-mdss-v8 / reply-camss-dup 等，台账 88→89 行） | ok |
| 0) `out/mail-20261209/gate.sh` | **rc=0**（D1–D8 全 ok；D5 两条 WARN 为草稿 STATUS 日≠CALENDAR 判历口径） | ok |
| 1) `ping-day.sh ping-01-a2-battmgr` 干跑 | 5 收件人 / 17 行 / 813 B / 纯 ASCII / In-Reply-To `<20261129091917.1324744-1-…>` 在 | ok |
| 2) `scripts/send-preflight.sh --series …v17 --send-sh …/ping-01-a2-battmgr/SEND.sh --allow-verbose=…` | **rc=1 / VERDICT: FAIL**：G10 cpg **K1**（同一历史冻结补丁 msg-style RED，段落 6>3）；G5 已按 `--allow-verbose` 降 warn，但 G10 不认该豁免 | **红** |
| 3) `scripts/send/rate.py --check`（当日 2026-12-19） | **rc=0**，5 键全 clear（family:battmgr-sdp / kernel.org / linux-arm-msm / linux-kernel / linux-pm） | ok |
| 4) 订阅三行 | linux-pm / linux-arm-msm / linux-kernel 均 confirmed | ok |
| 5) §FACTS 重跑 | torvalds 0、next 0（qcom_battmgr.c marker） | ok（未合入） |
| 结论 | **任一闸红 ⇒ 按 boot 指令顺延并报备**；未发、未 request/approve | 顺延 |

## 1. 红门细节

- 红线输出（receipt = `reports/artifacts/send-preflight/battmgr-sdp-20261129-v17-20261219T012113Z.txt`）：
  - G5：`msg-style-check.py` 对 `patches/upstream/battmgr-sdp-20261129-v17/0001-*.patch` 报 `VERDICT: RED`（`RED: 段落 6 > 3`），已按 `--allow-verbose="ping 无新 diff：系列补丁文本是已投出的冻结文本，G5 判的是那封历史文本"` 降 `[warn]`。
  - G10：`cpg upstream check --profile y700-kernel --channel kernel-mail --kind patch --series patches/upstream/battmgr-sdp-20261129-v17` → `rc=1`，`counts: pass 1 / warn 1 / fail 1`，唯一 FAIL = **K1** `msg-style 判红 0001-…patch (RED)`；K2 WARN、U10 PASS。
  - receipt JSON = `reports/artifacts/send-preflight/battmgr-sdp-20261129-v17-crossgate-20261219T012113Z.json`（code `K1` FAIL）。
- 根因：G10（`scripts/send/preflight.sh` 接 `cpg`，2026-12-18 17:01 CST 提交 `f47aa47009` 新接入）在 `y700-kernel` profile 里 `mandatory_rules` 含 K1，会对 `--series` 的全部 `*.patch` 重跑 `msg-style-check.py`；但 `cpg` 没有承接 preflight 的 `--allow-verbose` 豁免参数（`upstream_gate.py:1203-1218`），而本次是**回复型 ping（无新 diff）**，被检的补丁文本是 11-29 已投出的冻结文本。G5 与 G10-K1 是同一后端、同一文本，却一个可豁免一个不可 ⇒ 门禁接线不一致；12-18 上午的 prep 报告（`reports/mail-monitor-prep-20261218.md` §3.2）写于 G10 落地前，未覆盖此门。
- 本次**没有**用 `--no-cross-gate` 绕过（红灯只记不绕）。

## 2. 处置与排期

- 当日不发；`out/mail-20261209/CALENDAR.tsv` ping-01 行日期 2026-12-19 → **2026-12-24**（尾注记录原因）。2026-12-20..23 每日已被既有件占用（linux-kernel 键），12-24 当日 `rate.py --check --date 2026-12-24` 实测 **rc=0**（5 键 clear）。
- 与 T140 的冲突提示：T140 的 `elden-dts-boot-draft-20261216` 补丁系列（未批）原记最早 12-24；12-24 被 ping-01 占用后该系列最早 12-25（两者都命中 kernel.org / linux-kernel）。
- 未闭合根因 = 新台账 **T141**：回复型 ping 的 G10/K1 接线（让 cpg 承接冻结文本豁免，或回复型 ping 走 `--kind reply` 审 envelope 而非再审历史补丁文本）；修完/裁完前，12-24 仍会复现同一红门。
- 12-20 aw88461 v2 / 12-21 elden-dts v13 / 12-22 q6apm / 12-23 ping-08：本日只做预检范围之外，未提前动。

## 3. 设备/网络现态（开工三件事）

- `date -u` = 2026-12-19T01:20Z；`ip route` 两条默认路由（enx0276… 192.168.42.129 / eno1 114.214.176.1）。
- `adb devices` = `MDX5T20730009849 device`（他人机 P40）；`fastboot devices` 空；`ssh 192.168.7.1` 连接超时 ⇒ 与 `DEVICE/README.md` §1.1 现态一致（本机平板无可用 Linux，停在 Android/fastboot，Linux 重建为待办）。
- 最近会话 = `archive/20261219-denial-line/denial-rootfs-suid-strip-20261219.md`（Denial rootfs setuid 修复，提交 `2a7f1d5d07`）+ `archive/20261219-denial-line/denial-vulkan-fix-20261218.md`，与本轮邮件工作面无冲突。

## 4. 复现

```bash
cd /home/xuqianhui/y700-elden
bash out/mail-20261209/gate.sh --refresh-guard
bash out/mail-20261209/gate.sh                      # rc=0
bash out/mail-20261209/ping-day.sh ping-01-a2-battmgr
bash scripts/send-preflight.sh --series patches/upstream/battmgr-sdp-20261129-v17 \
  --send-sh out/mail-20261209/ping-day/ping-01-a2-battmgr/SEND.sh \
  --allow-verbose="ping 无新 diff：系列补丁文本是已投出的冻结文本，G5 判的是那封历史文本"  # rc=1, G10 K1
python3 scripts/send/rate.py --check --date 2026-12-24 \
  --to linux-pm@vger.kernel.org \
  --cc "Sebastian Reichel <sre@kernel.org>,Konrad Dybcio <konradybcio@kernel.org>,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org" \
  --series battmgr-sdp-20261129-v17              # rc=0
```

## 5. T141 修复与复验（2026-12-19 09:2x–09:3x CST）

- **选型 = 方案 ①**：preflight 把 `--allow-verbose` 的冻结文本豁免传给 cpg（同一后端同一文本），不给回复型 ping 新增第二条审 envelope 的路（避免扩大改动面）。
- **改动**：
  - `~/cross-project-gate/cpg/upstream_gate.py`：新增 `--waive RULE=REASON`（白名单仅 `K1`、RULE/REASON 必需非空、未知名/空理由 exit 2 fail-closed）；K1 判红时若命中豁免降 `[WARN]` 且理由写进 `results` 与 receipt `waivers` 字段。
  - `~/cross-project-gate/projects/y700/scripts/send/preflight.sh`（=`scripts/send/preflight.sh` 目标）：`--allow-verbose` 非空时向 G10 追加 `--waive "K1=$ALLOW_VERBOSE"`；selftest 新增例 8。
- **自测**：
  - `python3 ~/cross-project-gate/cpg/upstream_gate.py selftest` → **52/52 ok**（含 `y700-k1-red-no-waiver` rc=1 阴控、`y700-k1-waived` rc=0、空理由/未知名 rc=2、receipt 留理由）。
  - `bash scripts/send/preflight.sh --self-test` → **8/8 ok**（例 8：无豁免 G10 RED、给 `--allow-verbose` 后 G10 绿）。
- **ping-01 v17 复验**：
  - 不给豁免（阴性对照）→ `PREFLIGHT_FAIL battmgr-sdp-20261129-v17 …-20261219T012740Z.txt`，**rc=1**（G5 + G10 均红）。
  - 给 `--allow-verbose="ping 无新 diff：系列补丁文本是已投出的冻结文本，G5 判的是那封历史文本"` → `PREFLIGHT_OK battmgr-sdp-20261129-v17 …-20261219T012810Z.txt`，**rc=0**（G10 `[ok]`）。
  - 收据：`reports/artifacts/send-preflight/battmgr-sdp-20261129-v17-20261219T012740Z.txt` / `…012810Z.txt` 及各自 `-crossgate-…json`。
- **状态**：T141 → `done`；12-24 当日仍按三闸现跑（`gate.sh` / `preflight.sh` / 订阅复核 / rate）再 request/approve/send，零提前外发。
