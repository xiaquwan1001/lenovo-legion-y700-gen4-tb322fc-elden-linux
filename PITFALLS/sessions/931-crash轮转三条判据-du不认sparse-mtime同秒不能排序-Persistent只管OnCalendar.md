# #931 `/var/crash` 轮转的三条判据陷阱：`du` 不认 sparse、mtime 同秒不能排序、systemd timer 的 `Persistent=` 只管 `OnCalendar`

**背景（2026-12-14，T134 ② kdump 欠账①：`/var/crash` 无自动轮转）**：每次 panic 在 `/var/crash`
落一组 ~190 MB 的 dump（`dmesg-kdump-<ts>.txt` 0.23 MB + `kdump-<ts>.meta` + `vmcore-kdump-<ts>` ≈190 MB），
此前只能人工清理。离线件 = `packaging/elden-userland/extra/usr/local/sbin/elden-crash-rotate.sh`
（双判据：保留最新 N 组 + 目录表观总量上限）+ `extra/usr/lib/systemd/system/elden-crash-rotate.timer`。
写 selftest 时踩到下面三条，都是「判据口径错 ⇒ 结论静默假绿」类。

**三条陷阱**

- **`du` 只算已分配块，sparse 夹具的 190 MB 在它眼里是 0**
   - 现象：用 `truncate -s 199229440` 造的假 vmcore，`du -k` 报 ~0 KB；若按 `du` 判总量/单件大小，
     「超限该删」永远不触发、selftest 也测不出释放量。
   - 真因：`du` 统计的是**已分配块**（sparse 空洞不计）；`st_size`（`wc -c` / `stat -c %s`）才是表观大小。
   - 判据/做法：轮转的「占多少」一律按**表观大小** `wc -c <file` / `stat -c %s`；`du` 只在要看真实磁盘占用时用。
     selftest 里用 `truncate`/`dd seek` 造 sparse 夹具，正是为了让「表观 190 MB、真占 0」——这恰好检验了这一点。

- **mtime 同秒时无法给多组 dump 排序 ⇒ 只能用文件名里的 TS token**
   - 现象：selftest 一次 `mkdir` 建多组，各组 mtime 常常落在同一秒；按 `ls -t` / `find -printf %T@`
     排序会拿到不稳定顺序，于是「删最老」的实际对象随机。
   - 真因：dump 名里已带 `TS=$($BB date -u +%Y%m%dT%H%M%SZ)`（`scripts/make-kdump-initrd.sh`），
     该 token 字典序 = 时间序且**唯一**；mtime 是冗余且可撞的。
   - 判据/做法：按**文件名里 TS** 降序（`sort -ur`）排组；同名 dmesg/meta/vmcore 归一组同删。不碰 mtime。

- **systemd timer 的 `Persistent=true` 只对 `OnCalendar`（墙钟）补跑，对 `OnBootSec` 无效；
  且 `render.py` 会清空 `out/units/systemd/`，手写 timer 不能放那里**
   - 现象/结论：`Persistent` 的语义是「关机期间错过的 `OnCalendar` 触发，开机后补一次」；
     `OnBootSec=5min` 是「从 kernel boot 起算的单调计时」，与 `Persistent` 无关，也不会因错过而补。
     另外本仓 `out/units/systemd/*.service`、`enable.tsv` 全由 `render.py` 从 `services.tsv` 生成，
     且 `render.py` **每次都先清空** `out/units/systemd/` ⇒ 手写 `.timer` 放进去会被删（实测）。
   - 判据/做法：service 走 `services.tsv`（render 生成，含 enable.tsv 行）；timer 是**手写件**，落
     `extra/usr/lib/systemd/system/`（render 不碰 extra，先例 = `extra/usr/lib/systemd/user/elden-vosk-bridge.service`）。
     `ConditionPathIsDirectory=/var/crash` 渲染器不支持 ⇒ 改由**脚本内判据**（目录不存在 rc=0 即退）等价实现。
     装机后要单独 `systemctl enable --now elden-crash-rotate.timer`（render 不写 timer 的 enable）。

**同类通用结论**：轮转/保留类脚本的判据都要能「在不连真设备、用 sparse 夹具」时**红得出来**：
非法参数必须非零退出且零删除（本仓 selftest 例 d）、阴性目录零改动（例 c）、超限只能按最老优先删（例 b）。

**指针**：`packaging/elden-userland/extra/usr/local/sbin/elden-crash-rotate.sh`（`--selftest` 四例）·
`reports/crash-rotation-20261214.md` · `scripts/make-kdump-initrd.sh`（TS 命名）· 同族 `#929`（kdump 机制）、`#930`（取证脚本自伤）
