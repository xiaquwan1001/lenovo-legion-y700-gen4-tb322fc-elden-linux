## #898 `flash-b.sh --reboot` 先重启、后拍启动指纹 ⇒ `wait_reboot` 的换代判据恒假，白等满 180 s（现象 = 「reboot 已成功，命令还在跑」）

**症状（2026-12-10，vk202 写 boot_b 那轮）**

`scripts/flash-b.sh out/boot-elden-vk202.img --reboot` 打完后设备**确实重启并起来了**（`uname -r` 已是新内核、`boot_id` 换新），
但命令迟迟不返回，被人工中断；总耗时远超预期。

**机制**

`scripts/lib-wait.sh` 的换代判据需要「重启**前**的启动指纹」：

```text
wait_boot_capture   # 拍 DEV_BOOT_ID / DEV_UPTIME
wa_boot_changed     # 只认 boot_id 变了（退化路径要求两台 uptime 都可读）
```

而 `flash-b.sh` 的顺序是：`sysrq-b` **先重启** → 再 `. lib-wait.sh` → `wait_reboot wa_ssh_alive 180` → `wait_reboot` 内部才 `wait_boot_capture`。
此时设备已在下电/重启，SSH 拍回来是**空**（`DEV_BOOT_ID=""`、`DEV_UPTIME=0`）⇒ `wa_boot_changed` 恒返回 1
⇒ `wait_until` 白跑满 `tmo=180 s`，然后才走"降级为可达性"那条路放行。

**修法（2026-12-10 已落地，两处）**

- **①** `scripts/flash-b.sh`：把 `. lib-wait.sh` + `wait_boot_capture` 提到 `sysrq-b` **之前**；
- **②** `scripts/lib-wait.sh` 的 `wait_reboot`：**只在调用方没预拍指纹时**才拍；拍不到就**不要**跑 `wa_boot_changed`（恒假），
   直接降级成 `wait_fresh_boot`（`uptime < tmo` 的新鲜度判据 —— 它才是"拿不到重启前指纹"时的正确判据）。

**判据（复跑实测）**：`flash-b --reboot` 墙钟 **34 s**（改前 >180 s 不归），日志出现
`[wait] captured boot_id=… uptime=…` → `[wait] 换启动完成（boot_id 变化） ok`；`boot_id` 前后不同、`uname -r` 为新内核。

**同族**：#288（soft-reboot 会挂起，故只能用 sysrq-b）、`lib-wait.sh` 头注释里的三条旧缺陷（先睡再判/固定间隔/判据太弱）。

**指针**：`reports/lts-738-s1-20261210.md` §3.1。
