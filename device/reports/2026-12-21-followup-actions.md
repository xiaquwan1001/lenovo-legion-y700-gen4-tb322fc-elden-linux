# 2026-12-21 用户交办 9 项收口记录（父会话执行部分）

> 时间：2026-12-21 16:0x–16:5x CST；设备访问均经 `device/scripts/device-ctl` / `device-lock.sh`。
> 子代理部分（aw88461 sashiko 修复、B34 补丁分析、P2 维护压力下一轮）另落各自报告。

## 1. 今日邮件（elden-dts v13）已实发

- `send-gate.sh check --base ca0eb21c2777` → `VERDICT: OK` / `PREFLIGHT_OK`（receipt `device/reports/artifacts/send-gate/elden-dts-v13-20261209-20261221T081321Z.txt`；5 键 clear）。
- `request` 指纹 `9574d72f…` → `approve --by user`（用户 2026-12-21「今日邮件可以发送」）→ dry-run → `send --yes`。
- 实发 1/1：MID `<20261221081350.822168-1-xiaqinghuan@mail.ustc.edu.cn>`，`Result: 250`；发送日志 `device/reports/artifacts/send-gate/logs/elden-dts-v13-20261209-sent-20261221T081350Z.txt`；`send-log.tsv` 已记 2026-12-21T08:13:50Z 行。
- lore 复核：`lore-fetch-raw.py all <MID>` 取回 1 封 6,215 B，Subject 相符；`ARC-Authentication-Results` = dmarc=pass / spf=pass / dkim=pass。
- `SENT.md` 已按 stdout 回填。

## 2. iio-sensor-proxy #441 原文核对

- 用户 web 拉取的原文（issue body + Sicelo 维护者回复）已入 `kernel/sensors/patches/iio-sensor-proxy-20261128/SENT-441.md`；本轮核对：
  - issue 正文完整含 Summary / Root cause / Fix / Verification / Patch；
  - 维护者 Sicelo 回复：建议加 SSH key 解除 MR 的 projects_limit 限制；
  - 草稿 `reply-441-20261221.md` 引用的行号与本地 3.9 源（`/tmp/iio39src`）逐条一致：`drv-ssc-{accel,light,compass}.c` 87/117/129、71/95/105、71/98/108。
- 状态仍为**未发出**（gitlab.freedesktop.org token 401 只读；凭据/权限人工门）。

## 3. D22 传感器「重开需用户裁决」已过时 → 结项

- 来源链核对：`TASKS/dim/D22.md` 顶行（12-08 挂起）+ 12-20 复核补记；但同文件下条已记阶段二 **2026-12-20 15:25–15:34 CST 实跑 PASS**（sensorspd enabled/active、三属性 true、ssccli Z≈-9.45），遗留仅 B34。
- 专项报告：`kernel/sensors/reports/d22-closure-20261221.md`。结论：D22 不再有开放人工门（`TASKS/` 已按用户指示从备份删除；原口径已固化到该报告）。

## 4. 设备侧 B34 取证 disarm（armed 是什么 / 已收）

- armed 内容：`kernel.core_pattern=|/usr/lib/systemd/systemd-coredump…`、`iio-sensor-proxy` 的 `LimitCORE=infinity` drop-in、`elden-iio-b34-monitor.timer`（每 10s 采样）与 `/var/lib/iio-b34` 状态目录；目的是等自然 SEGV 落 core。
- 按用户裁定（不再等自然 SEGV）执行：
  - `kernel/sensors/scripts/iio-b34.sh disarm --yes` → timer inactive、unit 文件已移除、`/var/lib/iio-b34` 证据保留；
  - 删除 `/etc/systemd/system/iio-sensor-proxy.service.d/10-b34-core.conf`、`daemon-reload`、恢复 `core_pattern`（= ARMED 原值 systemd-coredump）、移除 `/usr/local/sbin/iio-b34-{monitor,snapshot}`；
  - 重启 `iio-sensor-proxy` 恢复基线：active、三属性 true、`systemctl --failed=0`（`LimitCORE=infinity` 为基线默认值，ARMED 原记录 orig_limit_core=infinity）。

## 5. droidloom 67 重装（设备新 sid 根）

- 收口前设备已是 67（`/usr/share/droidloom/package.json` release=67、host bins sha 与 `runtime-bins/SHA256SUMS` 一致、cell ready）；仍按用户授权执行**整包重装**验收：
  - `device/out/droidloom-67/stage-and-apply.sh` 修正分仓后路径（`device/out/...`、`droidloom/scripts/...`）；
  - 锁内 `collect before` → stage/dry-run/apply → `collect after`，`APPLY_RC=0`、八判据 **8/8 PASS**（ctl ready / adb 10.177.0.2 / journal 干净 / failed 0 / release=67 / droidloom-wayland 在 / wlr-randr 拓扑 / helper runuser）；
  - 备份 `/root/droidloom-backup-67-20261221-161901`；`boot_id` 全程不变；宿主三件 sha 保持 `0838a0f3…`/`95bc2bc5…`/`04da4fb7…`。
  - 原始读数：`device/out/droidloom-67/{before,after}-baseline.txt`、`02-stage.txt`、`03-dryrun.txt`、`04-apply.txt`。

## 6. 五条 E 门退役 + 仓库治理移除件删除

- 五条 E 门（GPT-COVERAGE / BACKUP-SUFFICIENCY / RC-PROPAGATION / POST-STATE / HIGHRISK-REGISTRY）按用户裁定「不需要」移除：
  - `git rm`：`device/reports/artifacts/android-gates-20261219/`（5 脚本 + selftest 日志）、`device/reports/android-gates-registration-20261219.md`、`device/reports/android-line-gate-drafts-20261219.md`；
  - `device/reports/README.md` android 段条目 14→12；
  - `~/cross-project-gate/config/gates.json` 移除 5 条 `project=y700 family=E` 登记：gates **37→32**；`cpg gates audit` = **32/32 PASS fails=0**。
- 仓库治理移除件（12-21 分仓时移至 `~/backup/y700-meta-20261221` 的 TASKS/SESSIONS/HISTORY/scripts-doctor/.pi 等 1.2G；以及 `~/backup/y700-elden-pre-reorg-20261221.bundle` 981M）按用户「都可以删除」执行删除；同步删除 `.pi/sessions` 软链；`kernel/build/versions/cache-ledger.tsv` 的 `.pi/sessions/` 行标 `0（已删）`；`device/scripts/cache-audit.sh --check` = **PASS（20 条）**。
- 保留未动：`~/backup/y700-elden-pre-split-20261218.bundle`（571M，12-18 另一份快照）、`~/backup/sessions-20261211`、`~/backup/y700-armlinux-6-tablet-20261218.tgz`。

## 7. 未在父会话执行/后续

- 子代理交付：`kernel/audio/reports/aw88461-v2-sashiko-triage-20261221.md` + `kernel/audio/drafts/aw88461-v3-20261221/`（如产出）；`kernel/sensors/reports/iio-b34-fix-analysis-20261221.md` + `kernel/sensors/patches/iio-sensor-proxy-20261128-v2/`；`device/reports/maintenance-pressure-next-20261221.md`（待子代理完成合并）。
- 仍待人工：iio #441 回帖需要 gitlab.freedesktop.org 写权限（401）；外发新补丁前仍需 send-gate 三闸。
