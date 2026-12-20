# #928 不要在 pstore console 前端（printk 路径）里打印：一行 pr_err 自激成 boot 循环；同类根因还有「best-effort 块设备在 IRQs-off 时不写盘 ⇒ panic 记录留不住」

**现象（2026-12-14，T134 ② 收尾时的自伤事故）**

- 新增一棵内核（r99，pstore/blk on `pstoreblk` 分区）后开机进入**循环重启**：
  `ping` 时有时无、**22 端口从未打开**（userland 起不来）、serial gadget 每 ~20–30 s 消失一次。
- 宿主串口日志里同一时刻 `[20.679]` 起成千上万条：
  `pstore_blk: psblk write refused: in_interrupt=0 irqs_disabled=1 in_panic=0` +
  `** 1 printk messages dropped **`；整晚累计 `psblk write refused` **33 393 006 行**，
  `/var/log/elden-serial/ttyACM0.log` 涨到 **4.27 GB / 75 088 207 行**，USB 枚举/断链各 50 次。
- 远程全不可达 ⇒ 只能**人肉**长按断电 + 音量下+电源进 fastboot（`fastboot boot` 换成 revert 后的件）才救回。

**机制（因果链，单变量对照已做）**

- `pstore/blk` 的 console 前端把自己注册成一个 printk console（`printk: legacy console [pstore_blk-1] enabled`）。
- 它的写回调 → `psz_zone_write()` → `psblk_generic_blk_write()`；后者在 `in_interrupt() || irqs_disabled()` 时
   返回 `-EBUSY`（console 写绝大多数发生在 IRQs-off 上下文 ⇒ 实测**每次都被拒**）。
- 我为了查原因，在**拒绝分支里加了一条 `pr_err(...)`** —— 它本身又是 console 输出 ⇒ 递归自激。
- 同 UTS 对照（同镜像、同 modprobe.d、同 8 MiB 分区）：
   `…-gb75308db5991`（含那条 pr_err）= 4.4 万行/s 风暴、SSH 无窗口、需物理救回；
   `…-gecf6cff7cb06`（revert 该提交）= attach 后**无风暴**，uptime 47 s 已在跑 droidloom。

**判据 / 处置**

- **禁止**在 `fs/pstore/**` 的写路径/拒绝分支里引入任何 `pr_*`。机检（`out/kernel-r99/gate.sh` G6）：
  `git diff <base>..HEAD -- fs/pstore | grep -cE '^\+.*\bpr_(err|info|warn|debug|notice)\('` **必须为 0**；
  阴性对照 = 对着含该提交的版本跑 ⇒ 2（能红）。
- 要诊断 pstore 写入，只能：①一次性 ratelimited 且仅在 `oops_in_progress` 时打；②或者别打印，直接读分区/记录本身。
- 被拒 ≠ 丢数据（**非 panic**）：`psz_zone_write()` 在 `-EBUSY` 且 `!is_on_panic()` 时会把 zone 标 dirty 并
  `schedule_delayed_work(psz_cleaner, 500 ms)` 补写 ⇒ console 前端实测每 boot 有 ~218–224 KiB 记录（上一 boot 的 console）。
  **panic 时 workqueue 跑不起来** ⇒ panic 记录不落盘（见下一条）。

**同一根因的第二面：best-effort 块设备留不住 panic**

- 即使把 `zone.panic_write` 指向 generic write（本地补丁 `patches/local/pstore-blk-panic-write-20261214/`），
  panic 上下文 IRQs 关 ⇒ 仍被 `psblk_generic_blk_write()` 拒；实测 panic 后：
  无 `dmesg-pstore_blk-0`、8 MiB 分区的 kmsg 区（20×256 KiB）**全零**、console 记录止于 panic 前最后一条（uptime 73.5 s）。
- 结论：**panic 现场要么走 kdump/kexec-on-panic（panic 后不进 panic 上下文写盘），要么给 UFS 自研 panic_write（轮询完成）**；
  单纯换更大的分区/加 `record-size`/加 `panic_write` 别名都不解决。

**指针**：`reports/pstore-blk-partition-20261214.md` §4/§5 · `reports/pstore-blk-console-storm-20261214.md`（旁观会话独立取证）·
`out/kernel-r99/gate.sh` G6 · `patches/local/pstore-blk-panic-write-20261214/` · 同族 `#927`（ramoops 跨复位不保内容）
