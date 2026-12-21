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

## 7. 子代理交付（已完成两项）

- **aw88461 sashiko 整改**：`kernel/audio/reports/aw88461-v2-sashiko-triage-20261221.md` + `kernel/audio/drafts/aw88461-v3-20261221/`（cover+11 共 12 件）：3 封邮件 4 条 finding **4/4 成立**（Medium 的软复位清 SYSST 硬件机制断言仍标未证实）；v3 本地门 `git am` 11/11、checkpatch 12/12 0E/0W/0C、W=1 编译 rc=0、msg-style 12/12 GREEN；最早可发 2026-12-22T03:05:39Z 之后；未外发。
- **B34 分析与补丁**：`kernel/sensors/reports/iio-b34-fix-analysis-20261221.md` + `kernel/sensors/patches/iio-sensor-proxy-20261128-v2/`（2 枚，重建 `iio-sensor-proxy_3.9-4elden_arm64.deb` 47,472 B / sha256 `8e2017…`）+ `kernel/sensors/patches/libssc-20261221/`（3 枚：UAF/丢 GError/自旋 may_block=TRUE；交叉编+ASAN 复现；未产 deb）。结论：12-20 自然 SEGV 无 core **无法唯一归因**；已修可证的 L-1/L-2/L-3/I-1/I-2；未上机部署。
- **P2 维护压力下一轮**：已由子代理在独立 worktree 完成并 cherry-pick 入 main（`a2cbaf2b3e`）；报告 = `device/reports/maintenance-pressure-next-20261221.md`。归档 22 件 226,664 B（`device/archive/2026-12-21-maintenance-next/`，逐件 sha256 MANIFEST）＋ 6 件 kbuild 副产删除（806 B）＋ 20 个 archive 加 `.ignore`（默认检索可见 1,622→91）；在役 `.sh/.py` 入口 483→481（LIVE 406 / HIST 73 / ZERO 2）；`bash -n` 656 个全过；`cache-audit --check` PASS。

## 8. 仍待人工/后续

- iio #441 数据回帖**已发出**（2026-12-21T09:13:28Z，note id `3870789`，HTTP 201）。fork 已由用户申请成功（`xuqianhui/iio-sensor-proxy` id 29553），但核查后**判为已重复：不开 MR、不再发新评论**——#441 已附等价的 4 hunks/+21/-4 最小补丁（h4rm00n），MR !415（+40/-35，D-Bus 延后到发现后，维护者偏好）仍 open；我们的 `v2/0002`（+19/-3 叠 0001）无独立差异。外发新补丁（aw88461 v3 / iio v2 / libssc）前仍需 send-gate 三闸。
- B34 补丁上机部署（iio deb + 重打 libssc deb）未做，需设备窗/放行。
