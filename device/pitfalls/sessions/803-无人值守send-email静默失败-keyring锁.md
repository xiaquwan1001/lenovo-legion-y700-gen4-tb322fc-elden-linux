## #803 无人值守 `git send-email` 的失败形态是**静默**：keyring 锁 → 只打印 3 行文件名，`Result:` 一行都没有

**现象（2026-12-01 06:12，真）**：aw88461 v2 三封在 `SEND.sh --yes` 里跑完后，
`logs/sent-20261201-061233.txt` 只有 **152 B / 3 行**（三个 `.patch` 文件名），没有 `OK. Log says:`、没有 `Result: 250`。
脚本当时写的是 `timeout … "${CMD[@]}" | tee logs/sent-*.txt` —— **没有 `2>&1`**，而失败原因（`fatal: could not read Password …` +
`credential fill: command returned error: 128`）全在 stderr 里被丢掉。看起来像"发成功了但没回执"，实际是**一封都没发**。

**根因**：`git send-email` 需要 SMTP 密码，凭据经 `credential.helper = git-credential-keyring`（GNOME Secret Service）。
当前主机**只有 `gdm-greeter` 会话**（`loginctl list-sessions` = 1 条 greeter、无用户会话）⇒ login keyring 锁定：

```bash
timeout 10 python3 -c 'import keyring;print(keyring.get_password("smtp","xiaqinghuan@mail.ustc.edu.cn"))'
# keyring.errors.KeyringLocked: Failed to unlock the collection!
```

`git-credential-keyring` 自带 5 s 硬超时（`PITFALLS #670` 的教训），超时当"取不到"退出 0 ⇒ git 报 128。
**与 v1 的差别**：v1（2026-11-30T23:28）发出时用户会话在，keyring 是开的；同一脚本、同一配置，只是会话状态不同。

**判据（发信前必跑，10 s 内出答案）**：

```bash
timeout 10 python3 -c 'import keyring;print(bool(keyring.get_password("smtp","xiaqinghuan@mail.ustc.edu.cn")))'; echo rc=$?
# rc=124 或 KeyringLocked ⇒ 别发，直接报"需用户登录"
```

或者更便宜：`loginctl list-sessions --no-legend | grep -v gdm-greeter` 非空。

**处置（已落地）**：

- `patches/upstream/aw88461-20261201-v2/SEND.sh` 的真发一步改 `… 2>&1 | tee`；建议所有 `SEND.sh` 一并加。
- 读完 `tee` 的日志必须 `grep -c 'Result: 250'` == 封数才算真发；`--dry-run` 打印的是 **`Dry-OK … Result: OK`**，
  两者格式不同，正好可用来区分"干跑"与"真发"（v1 的 `logs/sent-*.txt` 与 `logs/dry-run-*.txt` diff 一下就能看出来）。
- 另一条纪律：**别在锁 keyring 的会话里反复重试**。`git send-email` 认证失败会走 `git credential reject`
  （`PITFALLS #218`），可能把 keyring 里的人手存条目删掉 ⇒ 重试不仅无效，还会把「用户登录后一条命令就能发」变成
  「用户得重新输入密码」。

**关联**：`PITFALLS #670`（无桌面会话里 keyring 无限阻塞）、`#218`（send-email 认证失败会 reject 凭据）、
技能 `upstream-mail-ustc` §5、本轮现场 = `out/mail-20261201/SENT.md` §7、`patches/upstream/aw88461-20261201-v2/README.md`。

**2026-12-04 已解除前提**：凭据不再只有 keyring 一条路 —— `~/.config/pi-auto/tokens.env`（0600，`pi-cred sync` 维护）
存 `USTC_MAIL_PW`，全局 `credential.helper` 首位是 `~/bin/git-credential-pifile`（读该文件、**完全不碰 keyring**），
所以 `git send-email` 与 IMAP 工具**无图形会话也能跑**。发前判据改为 `pi-smtp-check`（0=可取）；
本文档保留的是「故障形态与别重试」的纪律，不再是「必须等用户登录」。判据：
`DBUS_SESSION_BUS_ADDRESS=/nonexistent pi-smtp-check` rc=0 且 `read-mail-ustc.py --days 1` 能列头。
