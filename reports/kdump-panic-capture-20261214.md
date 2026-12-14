# T134 ② 最后一公里：kdump / kexec-on-panic —— panic 现场第一次真正落盘（vk210，2026-12-14）

> 结论先行：**panic 现场已经能取证了**。注入 `sysrq-c` 之后，崩溃内核在**正常中断环境**下把
> panic dmesg（**227 877–228 862 B / 2 234–2 245 行**，含 `Kernel panic - not syncing: sysrq triggered crash`）
> 与完整 vmcore（**189 661 128 B**，kdump-compressed 头 `KDUMP   `）写进 `/var/crash/`。
> vk209 那次的对照（同一注入方式、`pstore/blk` 后端）是**零 dump 件**。
>
> 路线选择 = `TASKS/next/T134.md` ② 的 **(A) kdump**；**(B) 自研 UFS `panic_write` 未做**（不做也不阻塞本判据）。
> 计划 = `.pi/plans/2026-12-14-kdump-panic-capture.md`（S0–S6 与结果表同源）；坑 = `PITFALLS #929`（机制）/`#930`（取证脚本自伤）。

## 0 判据与阴性对照（一页）

| 判据 | 读数（本轮实测） | 阴性对照 |
|---|---|---|
| **J1 预留生效** | `crash_size = 1 207 959 552 B`（1024 MB @ `0xbbe000000-0xbfe00000` + 128 MB low @ `0xe8c00000-0xf0c00000`）；`/proc/iomem` 两段 `Crash kernel`；`MemTotal` 14 870 → **14 048 MiB** | 去掉 `crashkernel=` 的同一内核（QEMU）：`kexec_crash_size = 0`、iomem 无 `Crash kernel` 行（`scripts/qemu-kdump-crashkernel.sh`，rc=0） |
| **J2 崩溃内核能起（非 panic 空跑）** | 真机 `kexec -e` 进同一 initrd ⇒ `/var/crash/.kdump-rehearse-19700128T155519Z`（138 B，内容含崩溃内核 UTS `…-gecf6cff7cb06`）⇒ 自己重启回正常启动 | 同一 initrd 不带 `elden_kdump_rehearse=1` ⇒ 盘里**没有任何件**（QEMU `scripts/qemu-kdump-initrd-rehearse.sh` 5/5，真机同向） |
| **J3 panic 现场落盘（主判据）** | 4 次注入全部产出 `/var/crash/dmesg-kdump-*.txt`：`grep -c 'Kernel panic' = 1`、2 234–2 245 行、227 877–228 862 B；最后一轮同时产出 `vmcore-kdump-…` **189 661 128 B**、`vmcore_rc=0` | **vk209**（无 `crashkernel=`）：同法注入 panic ⇒ `/var/crash` 无任何 dump 件、`pstoreblk` kmsg 区全零（`reports/pstore-blk-partition-20261214.md` §S6） |
| **J4 不伤正常启动** | `systemd --failed` = **0**；`kdump-load.service` = enabled/success；正常 `systemctl reboot` 后 dump 件数**不增**（5 = 4 dmesg + 1 vmcore）；`/lib/modules/$(uname -r)` 在位 | — |
| **J5 回滚** | 回滚件 = `out/boot-elden-vk209.img`（boot_b 上一件）；本 lane 只改 boot.img cmdline，内核字节相同（`kernel_sha256=4001ae5c…`） | — |

## 1 做了什么（S 步与出件）

| 步 | 结果 | 读数 / 指针 |
|---|---|---|
| **S0 QEMU 预检** | ✅ | `scripts/qemu-kdump-crashkernel.sh`：正例 `QEMU-CRASHKERNEL=1073741824` + `Crash kernel` iomem 行；负例 `0` + 无 iomem 行；脚本 rc=0。日志 `out/kdump-20261214/qemu/serial-with{out}-crashkernel.log` |
| **S1 重打镜像 vk210** | ✅ | `out/kernel-r100/{make-boot-img.sh,gate.sh}`（`obj/`、`wt/` 是指向 r99 的符号链接，**内核不重编**，只加 `crashkernel=1024M`）；件 `out/kernel-r100/boot-elden-kdump.img` **86 257 664 B**、sha256 `a2d12541…df052534`（O_DIRECT）；门 **PASS=7 FAIL=0**（G1 内核 sha 与 r99 相同 / G2 镜像内 cmdline 含 crashkernel / G3 其余 cmdline 逐字不变 / G4 dtb+ramdisk+尺寸同 r99 / **G5 阴性对照**：无 crashkernel 的镜像必须让 G2 判红） |
| **S2 上机 + 预留读数** | ✅ | `scripts/flash-b.sh … --reboot`，签名件 sha `b7c5383c…`（boot_b 100 663 296 B）；读 J1 |
| **S3 崩溃内核就位** | ✅ | 崩溃内核 = 未压缩 `Image`（`kexec_file_load` 只吃 Image，`KEXEC_FILE=y` 且**无** `CONFIG_KEXEC`⇒必须 `--kexec-file-syscall`）；capture initrd = `scripts/make-kdump-initrd.sh` → `out/kdump-20261214/initrd-kdump.cpio.gz` **1 052 305 B** sha `007d906f…`（静态 busybox 1.38 + 一份 `/init`，**不跑 systemd**）；设备侧 `scripts/kdump-load.sh --deploy/--load/--status`，装载后 `kexec_crash_loaded = 1` |
| **S4 注入 panic** | ✅ | `echo c > /proc/sysrq-trigger`（同 boot 内先 `kexec -p`）；崩溃内核落盘后 `reboot -f`，约 30–40 s 回到正常启动 |
| **S5 固化** | ✅ | 设备真源进 `packaging/elden-userland/`：`services.tsv` 增 `kdump-load`（oneshot，`multi-user.target`）+ `files/usr/local/sbin/elden-kdump-load.sh`（逐字采自设备）+ `files/etc/default/kdump-tools`（`USE_KDUMP=0`，说明为何不用 kdump-tools）；`render.py` 出 unit 并已在设备 enable（`systemctl is-enabled kdump-load` = enabled，`Result=success`）；`tools/verify.sh --offline` **FAIL=0 WARN=0** |
| **S6 收尾** | ✅ | 本报告 + `PITFALLS #929/#930` + vk 账 vk210 + `TASKS/next/T134.md` ② 改写；`check-doctor` / `shipcheck` 读数见 §5 |

## 2 关键设计选择（为什么不是「装个 kdump-tools 就完了」）

1. **崩溃内核不跑发行版 dump 流程**。kdump-tools 的 dump 侧要起 systemd（`systemd.unit=kdump-tools-dump.service`）；
   dump 环境起不来 ⇒ 机器停在**没有 ssh 的崩溃内核**里 ⇒ 只剩用户长按电源键一条路（本日已因 `#928` 付过一次物理救回）。
   我们的 `init` 只做四件事：挂 pseudo-fs → 找根（`findfs LABEL=linux`，退 `/dev/sda17`）→ 落盘 → **无条件 `reboot -f`**，
   连 reboot 失败都留了「60 s 让串口带出最后几行 + 无限重试」的兜底。
2. **落盘内容分两层**：`makedumpfile --dump-dmesg`（小、快，判「是不是内核 panic」够用）+ 完整 vmcore（`-c -d 31`，189 MB）。
   dmesg 这一层是关键：即使 vmcore 那条路线将来再坏，panic 正文仍然拿得到。
3. **每次开机重装**：`kexec -p` 的镜像只活在当前 boot 的预留区里 ⇒ `kdump-load.service`（oneshot）在 `multi-user.target` 之后跑一次；
   预留为 0（老 boot.img）时**跳过而不报错**，不把正常启动拖成 failed unit。
4. **`kdump-tools` 明确停用**（`/etc/default/kdump-tools` 的 `USE_KDUMP=0` + 说明），避免两套装载器抢同一个 crashkernel 槽。

## 3 代价（可回收的东西要写清）

- **常驻吃掉 ~822 MiB RAM**（MemTotal 14 870 → 14 048 MiB）：预留 = 1024 MB high + 128 MB low。
  **✅ 2026-12-14 已收（vk211）**：`crashkernel` 1024M → **640M**，`MemTotal` 14 048 192 → **14 441 408 kB（+384 MiB）**，
  panic 现场仍能落盘且 `makedumpfile` 两层 rc=0 ⇒ 见 `reports/crashkernel-640m-r101-20261214.md`（QEMU 预检 + gate PASS=9 + 上机读数）。
- 设备侧新增 **66.7 MB**（`/var/lib/kdump/Image-<UTS>` 65 364 480 B + initrd 1 052 305 B）。
- `/var/crash` 里每次 panic 会新增 ~190 MB（vmcore）+ ~0.23 MB（dmesg）；**✅ 2026-12-14 已自动化**：
  `packaging/elden-userland/extra/usr/local/sbin/elden-crash-rotate.sh` + `elden-crash-rotate.{service,timer}`（`KEEP=5`、`CAP_MB=2048`，
  默认 dry-run / 服务 `--apply`），上机 dry-run 读到 2 组真实 dump（161 369 135 + 189 890 258 B，均 keep），账 = `reports/crash-rotation-20261214.md`、坑 = `PITFALLS #931`。

## 4 本轮踩到的坑（都进 PITFALLS）

1. `#929`：`kexec_file_load` only / 未压缩 Image / 预留只在 boot cmdline / 崩溃内核别跑 systemd；
   另有 `makedumpfile 1.8.0` 对 7.4.0-rc6 的 `-F -c -d 31` **静默 rc=1**（去掉 `-F` 正常，189 MB）。
2. `#930`：取证脚本三类自伤——`RDEV=$(findroot)` 把日志吞进设备名、`LOG` 变量撞名把证据文件截断成 32 B、
   最小 initramfs 里 `busybox --install -s /bin` 不生效导致 `sync/sleep/reboot` 全 not found。
   这三条都是**先在 QEMU（`qemu-kdump-initrd-{smoke,rehearse}.sh`）复现**才定位的：真机上每次假红 = 一次 panic 注入 + 冷启动。
3. 工具面的坑：`packaging/elden-userland/tools/sync-from-device.sh` **不是幂等全量同步**——它按固定清单采集，
   设备上不存在（或根画像不同）的条目会被**从 `files/` 删掉**（本轮误跑一次，`git checkout` 全量回退，改用手工补两行 MANIFEST）。
   ⇒ 该工具只能在它本该跑的根画像下跑；新件要么先加进它的 `TEXT_PATHS`（本轮已加两行），要么按本报告的做法手工落 `files/` + MANIFEST。

## 5 收尾读数（每条可指回命令）

```
bash out/kernel-r100/gate.sh                      # PASS=7 FAIL=0
bash scripts/qemu-kdump-crashkernel.sh            # rc=0（正例 1073741824 / 负例 0）
bash scripts/qemu-kdump-initrd-smoke.sh           # PASS=7 FAIL=0，2–3 s
bash scripts/qemu-kdump-initrd-rehearse.sh        # PASS=5 FAIL=0（with-flag 写 marker / no-flag 不写）
bash scripts/kdump-load.sh --status               # crash_size=1207959552, crash_loaded=1, 件在位, makedumpfile 在位
bash packaging/elden-userland/tools/verify.sh --offline   # FAIL=0 WARN=0
```

## 6 剩余 / 下一批

- **vmcore 轮转**：**✅ 已收（2026-12-14）**——`packaging/elden-userland/extra/usr/local/sbin/elden-crash-rotate.sh`（双判据：保留最新 `KEEP=5` 组 + 表观总量 `CAP_MB=2048`）+ `elden-crash-rotate.timer`（每日 + 开机 5 min）；已上机 enable，dry-run 读到 2 组真实 dump 均 keep，`systemctl --failed=0`。账 = `reports/crash-rotation-20261214.md`、坑 = `PITFALLS #931`。
- **640M 预留**：**✅ 已收（vk211）**——`crash_size` 805 306 368、`MemTotal` +384 MiB、panic 现场落盘、`makedumpfile` 两层 rc=0、`systemctl --failed=0`；QEMU 预检先绿。账 = `reports/crashkernel-640m-r101-20261214.md`。
- **T134 ⑤ 单变量复现**：**`cell` 启停已做（10 轮 0 复位 / 0 空转）+ 静置 65 点 0 复位**；剩充电插拔 / USB-C 角色切换 / 触控手势（前两项物理动作归人）。账 = `reports/t134-reset-repro-20261214.md`。
- **人工门**：`TASKS/HUMAN.md` H55（长按电源键样本）等，未重试。
