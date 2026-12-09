# SENT — linux-firmware / SM8750 Lenovo Y700 Gen4 AudioReach tplg（2026-12-09）

## 1. 实发记录

| 项 | 值 |
|---|---|
| 发送时刻 | **2026-12-09T01:55:42Z**（CST 09:55:42） |
| 封数 | **1**（`Result: 250` ×1，rc=0） |
| MID | `<20261209015542.2776979-1-xiaqinghuan@mail.ustc.edu.cn>` |
| Subject | `[PATCH] qcom: add audioreach tplg for Lenovo Legion Y700 Gen4 (TB322FC)` |
| To | `linux-firmware@kernel.org` |
| Cc | `Srinivas Kandagatla <srinivas.kandagatla@oss.qualcomm.com>`, `linux-arm-msm@vger.kernel.org` |
| 原文日志 | `patches/upstream/linux-firmware-sm8750-tplg-20261208/logs/sent-20261209T015542Z.txt` |
| 频率台账 | `versions/send-log.tsv`（`send-rate.py --record` 自动写：2026-12-09T01:55:42Z，keys = family:linux-firmware-sm8750-tplg / kernel.org / linux-arm-msm@vger.kernel.org / oss.qualcomm.com） |

## 2. 三道门读数（真发前）

- **门 0 preflight**：`reports/artifacts/send-preflight/linux-firmware-sm8750-tplg-20261208-20261209T015509Z.txt`，
  `VERDICT: OK` / `PREFLIGHT_OK`，逐门：G1 apply rc=0（基线树 `/tmp/lf-baseline` = 上游 main 的 WHENCE 快照
  `545658 B`，sha256 `daee3610…`）、G3 checkpatch 无 ERROR、G4 rcpt 无 REJECTED、G5 msg-style GREEN、G8 频率键全 clear。
- **门 1 send-approval**：`--request` 出申请单 `out/mail-20261209/APPROVAL-REQUEST.md`，
  指纹 `94dd7ff5ee90e0992ba839b7aa2d6321cc5765e994f7f8d40264c7ecd30da6ce`；
  用户 2026-12-09 会话内批准（「本会话处理 1 投、2a、3 不加、4 诚实写」）⇒ `--approve --by "user(会话内 …)"`。
- **门 2 频率**：判定日 2026-12-09（UTC），4 收件人 / 5 键全 clear。

## 3. 内容与判据（逐条可复跑）

| 判据 | 命令 | 读数 |
|---|---|---|
| 载荷 sha256 | `sha256sum scripts/audio-tplg/out/Lenovo-Y700-Gen4-tplg.bin` | `c6fffdbc86fbc063d609ecbd8adddc232d07d246cbc00d15cfb466166b73eb42`（18236 B） |
| 设备件同 sha | `ssh elden-root 'sha256sum /lib/firmware/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin'` | 同值 |
| 补丁可打到上游 WHENCE | 在 `/tmp/lf-baseline` 副本上 `git apply` | rc=0 |
| 打完后载荷与设备件逐字节一致 | 上一步产物 `sha256sum` | 同值 `c6fffdbc…73eb42` |
| 阴性对照 | 把 WHENCE 的 `SM8750-QRD-tplg.bin` 改名后 `git apply --check` | **失败**（`error: 打补丁失败：WHENCE:10997`）⇒ 判据有判别力 |
| 风格门 | `python3 scripts/msg-style-check.py <patch>` | `VERDICT: GREEN`（正文 7 行 / 最长 72 列 / 3 段） |

## 4. 用户四条裁定（2026-12-09 会话内）

1. **投**：已投。2. **路径** = `qcom/sm8750/LENOVO/TB322FC/audioreach-tplg.bin`（选项 a）。
3. **不加我方版权行**：commit 只有 `Signed-off-by`，未加 `Copyright`。
4. **`Version:` 诚实写**：`WHENCE.draft` 与 commit message 都只写 commit id `993a17dcb…`，
   **不声称**它是某个 `v1.0.x` release tag（浅克隆 `git describe` rc=128 已记在 N4 报告 §5）。

## 5. 投递形态说明（与内核补丁不同的两处，已在 SEND.sh 头注明）

- 上游 `README.md` §Submission paths 允许「**git binary diff to `linux-firmware@kernel.org`**」，
  本件即按此形态发（`git format-patch -1 --binary`，4450 B，包含 `GIT binary patch` 段）。
- 基线树不是内核树：G1 在 `/tmp/lf-baseline`（上游 main 的 WHENCE 快照 + `scripts/checkpatch.pl`）上跑，
  `--base lf-main-20261209` 为该快照 tag。该临时树**已删**（§62 树地契门不留 `/tmp` 树）；
  要复跑 preflight 先按下面三行重建（WHENCE 快照 sha256 = `daee36107600614f…`，545658 B）：

  ```sh
  mkdir -p /tmp/lf-baseline/scripts && cd /tmp/lf-baseline && git init -q .
  curl -sS 'https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/plain/WHENCE?h=main' -o WHENCE
  cp /tmp/up-pristine-736/scripts/checkpatch.pl scripts/ && git add -A && git -c user.name=b -c user.email=b@l commit -qm base && git tag lf-main-20261209
  ```

## 6. 未核（诚实记录）

- **lore 归档未复核**：`lore.kernel.org` 对 curl/无 JS 请求返回 Anubis 挑战页（2026-12-09 实测 200 但正文是 bot 页），
  `linux-firmware@kernel.org` 在 `versions/mail-subscriptions.tsv` 记 `unknown`（非成员投稿会进 moderator hold，属该列表常态）。
  ⇒ 下一动作：**2026-12-16** 仍未进档/无回信就 ping（`TASKS/UPSTREAM.md` §7 N4 行）；复核成功即把订阅表该行改 `confirmed`。
- **首例风险**（N4 报告 §5 已记）：上游现有 qcom tplg 全由 Qualcomm/Linaro 提交，个人自建 tplg 无先例；
  若维护者要求走 vendor 通道，本件的可复现链（`993a17d` + m4 + alsatplg）就是我们能提供的全部证据。
