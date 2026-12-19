# #800 `device-ctl ssh '<cmd>'` 不转发 stdin ⇒ `cat > 文件` 会**静默写空文件**

**结论**：用 `device-ctl ssh` 往设备写文件时，**必须用 `scp`**（或 `ssh` 直连并给 stdin）。
`device-ctl ssh` 只把参数当远端命令串（`ssh -n …`），**stdin 不转发**；`cat > f` 于是读到 EOF，造出 **0 字节文件**，
并且 `cat`/`mv`/`chmod` 全部 rc=0 ⇒ 看起来「成功」。

**实测（2026-11-30，elden）**

```
$ bash scripts/device-ctl ssh 'cat > /tmp/x && chmod 755 /tmp/x' < 本地文件      # 期望 11 KB
$ bash scripts/device-ctl ssh 'sha256sum /tmp/x'
e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855  /tmp/x   # = 空文件 sha256
```

同一次操作被我用在 `/usr/local/bin/elden-keyboard-settings` 上（先 `cat > ….new` 再 `mv`），**把设备上的**
**键盘设置程序换成了空文件**；靠 `cp -a` 备份（`/root/elden-keyboard-settings.bak-20261130`）才恢复。

**判据 / 正确做法**

- 写文件：`scp -o BatchMode=yes <src> root@…:<dst>.new` → 设备侧 `python3 -m py_compile`/`sha256sum` 校验 → `mv` → `chmod`。
- 判据不是「命令没报错」，而是**字节数 + sha256 对齐仓内**（`sha256sum` 两处相等）。
- 若确实要走 `device-ctl ssh` 传内容：改用 `ssh -T` 直连（不经 `-n`），或在设备侧用 `base64 -d`（内容仍需从 argv 传，注意 shell 元字符）。

**同族**：`PITFALLS #790`（`wl-copy --paste-once` 无消费者立即退出 ⇒ 剪贴板空）—— 都是「命令 rc=0 但什么都没发生」。

**工具已封装**：2026-11-30 起写/读设备文件走 `scripts/device-ctl put|get`（空源 rc=2 → `scp` 到 `<dst>.dctl-new` → 两侧 `sha256sum` 对齐 → `mv -f` → 再复核；见 `archive/20261219-reports-old/device-ctl-20261130.md` §10）。
