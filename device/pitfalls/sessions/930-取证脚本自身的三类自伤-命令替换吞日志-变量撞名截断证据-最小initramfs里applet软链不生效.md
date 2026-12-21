# #930 取证脚本自身的三类自伤：`X=$(func)` 把日志吞进值、变量撞名把证据文件截断、最小 initramfs 里 `busybox --install` 不生效

**背景（2026-12-14，T134 ② kdump 的 capture initrd 调试）**：崩溃内核里**没有第二条可视通道**
（gadget 没起 ⇒ ttyGS0 看不到、根没挂上就写不了盘），所以「取证脚本自己的 bug」会被读成「机制不通」。
本轮连续三次假红，全是脚本自伤，且都在 QEMU 里复现后才定位（真机上每次假红 = 一次 panic 注入 + 冷启动）。

**三类自伤（各自的现象 → 真因 → 判据）**

- **`RDEV=$(findroot)` 把日志行吞进设备名**
   - 现象：`mount` 报 `mounting KDUMP-CAPTURE: rootdev=/dev/vda (waited 0 x 0.5s) /dev/vda failed: No such file or directory`
     —— 设备名变成了多行字符串；真机上等价于「挂根失败」，看起来像 UFS 没起来。
   - 真因：函数里既 `say()`（打 stdout）又 `echo` 返回值 ⇒ 捕获到的是两行。
   - 判据/做法：**状态走全局变量，stdout 只留给返回值**；或者日志一律写 stderr。函数的 stdout 是接口，不是日志面。

- **变量撞名把证据文件截断（`LOG` 同时被 say() 与落盘日志用）**
   - 现象：panic 之后 `makedumpfile` 的日志文件只有 **32 B**，内容是我们自己的
     `KDUMP-CAPTURE: rebooting (rc=0)`；于是「vmcore 为什么没产出」完全没有证据。
   - 真因：`say()` 里 `printf … >"$LOG"`（每次截断），而 `capture()` 把同一个 `LOG` 当成
     `/var/crash/.dmesg-<ts>.log` ⇒ 每条 say 都把自己的证据文件清一次。
   - 判据/做法：**设备的 kmsg 路径与落盘日志永远是两个变量**（本仓现用 `KMSG` / `CAPLOG`）；
     另外落盘日志用 `>>` 追加、并在 meta 里同时记 rc 与 `tail -4`（「rc 是判据、尾部是解释」）。

- **最小 initramfs 里 `busybox --install -s /bin` 不生效 ⇒ 除内建命令外全 "not found"**
   - 现象：串口打出 `KDUMP-CAPTURE: NO-VMCORE` / `rebooting`，随后
     `/init: line 66: sync: not found`、`sleep: not found` 无限刷 —— 即「打印对了但重启不了」。
   - 真因：这条 initrd 的 `/bin` 里只有 `busybox` 本体，`--install` 没建立 applet 软链（最小 rootfs 下不可靠）。
   - 判据/做法：**一律 `$BB <applet>` 调用**（`BB=/bin/busybox`），不依赖软链；
     QEMU 侧的判据要包含「`reboot: Restarting system` 真的出现」，否则只看到打印就以为通了。

**同类通用结论**：凡「一次性、不可重来」的现场取证脚本（panic/复位/刷机窗口），
① 先在有第二个可视通道的环境（QEMU + 真盘）把脚本跑到绿；② 判据分两层：
「主判据（rc/关键字）」+「解释层（tail/meta）」都要落盘；③ 阴性对照必须能红（本仓现用
`scripts/qemu-kdump-initrd-rehearse.sh` 的 with-flag / no-flag 两组；`scripts/qemu-kdump-initrd-smoke.sh` 的 J1–J7）。

**指针**：`scripts/make-kdump-initrd.sh`（init 正文里三处注释就地写了这三坑）·
`scripts/qemu-kdump-initrd-rehearse.sh` / `scripts/qemu-kdump-initrd-smoke.sh` ·
`reports/kdump-panic-capture-20261214.md` §4 · 同族 `#929`（kdump 机制面）、`#928`（不要在 printk 路径里打印）
