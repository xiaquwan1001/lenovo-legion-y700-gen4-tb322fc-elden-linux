# #927 ramoops 在本机跨复位不保内容（实测 131 072 B 里 34 % 字节被改坏）⇒「pstore 空」不能推「没 panic」；且 `dump_mem_sz = 0` 时 dmesg 区根本不建

**现象（2026-12-14，T134 ②）**

- 注入 `echo c > /proc/sysrq-trigger`（`panic=15` 自动重启）后：`/sys/fs/pstore` 空、`/var/log/pstore` 空、
  `pstore-catch.service` 报 `pstore empty (no previous crash)`。宿主 console relay 只抢到 `sysrq: Trigger a crash` 一行，
  panic 正文/backtrace 全丢（随后 30 s 断流）。
- 直接读物理区（`scripts/ramoops-forensics/pstore_probe.ko`，ioremap `0xc2000000`）：
  - 三个 zone 的 `sig` 都还在（`DBGC`）；
  - **dmesg 区 `start=0 size=0`，但数据区留着 dump 头**：`=%9=1797221856.1%0368\rC`（源码里应为 `====`）+ deflate 载荷；
  - 载荷 `zlib` / raw-deflate 都解不开（`invalid code lengths set`）。

**机制（两件，都要记住）**

- **旧 DT 的 dump 区是 0 字节**：`console-size 2 MiB + pmsg-size 2 MiB` 正好吃掉 4 MiB 区 ⇒
   `ram.c: dump_mem_sz = size - console - ftrace - pmsg = 0` ⇒ `ramoops_init_przs()` 里 `*cnt = 0` 直接返回
   ⇒ `cxt->dprzs == NULL` ⇒ `ramoops_pstore_write()` 对 `PSTORE_TYPE_DMESG` 立刻 `-ENOSPC`。
   所以「pstore 空」在旧件上**结构上不可能有 panic 记录**，与「缓冲区 8 KiB 被冲掉」是两回事。修法 = 给 dump 区留 ≥1 个 `record-size`。
- **该物理区跨复位不保内容**：受控实验（`pstore_pat.ko`：往 region+0x340000 写 131 072 B LCG 图案 → `systemctl reboot` → 读回）：
   **`badbytes=44723`（34.1 %）、`badbits=57506`、`first_bad_off=1`**。ABL logfs 同轮读数 =
   `PM: Reset by PSHOLD` / `Reset Type: Hard Reset` / `sbl1_ddr_init, Start` / **`ddr_init = 1 cold boot`**
   ⇒ 每次复位都走 DDR 初始化，`0xc2000000` 这块不在 System RAM 里的 no-map 区被改写。

**判据 / 处置**

- **不要再把 ramoops 当跨复位的取证介质**（本机）：可以当「同一 boot 内的 console ring」用，跨复位记录一律视为不可信。
- 同理：**装置端 `/dev/pmsg0` 心跳也不能用来补 console 断流**（pmsg 区同在这 4 MiB）。
- 读 `pstore` / `pmsg` 的导出判据前，先确认 `cat /sys/module/ramoops/parameters/record_size` **非 0**；
  为 0 时「没记录」不携带任何信息。
- panic 现场要落地只能写 UFS（`pstore/blk` + 专用小块区，或 BL 侧日志区），见 `TASKS/next/T134.md` ②。
- 取证时**不要**为了读这块内存去关 `CONFIG_STRICT_DEVMEM`：`/dev/mem` 在这台机上是 `EINVAL`、`/proc/kcore` 不存在，
  用 `scripts/ramoops-forensics/` 的只读 ioremap 模块（`insmod` 即可，无副作用）。

**指针**：`reports/ramoops-panic-20261214.md` §4 · `scripts/ramoops-forensics/{README.md,pstore_probe.c,pstore_pat.c}` ·
`out/kernel-r98/ramoops-region-postpanic.bin` · 同族 `#926`（复位取证的顺序与 PSHOLD 三行无区分力）· `TASKS/next/T134.md`
