# H2-C1 A4.B1：C1 早期回退与同镜像到 SSH 的启动对照（2027-01-01）

**1 次生产只读窗口，7/7 个目标启动仍可读，35,358 条系统 journal。两次 C1 都进入了真实根上的 systemd，只有 1 次留下 SSH 公钥认证和有序关机记录。** 回退轮 `df67ec67…` 的可见尾部是 **8.628183 s 的 journald 刷盘统计**，并非 random-seed 的启动行。下一次生产启动同时有根文件系统恢复和 journal 非正常关闭提示；同镜像到 SSH 后的下一次生产启动两者都没有。证据支持回退轮未正常收尾，**复位时刻、触发者和机制未证实**。不能把这次启动中断计为 USB 隔离后的关机挂死。

## 两条启动链

按[原执行者的真机记录](dwc3-v19-h2-c1-a4-c-device-20270101.md#真机记录)选取 UUID，在本次 `--list-boots` 中各唯一匹配，再按完整 32 位十六进制 ID 导出。表内只列前 8 位。箭头表示相邻的**有 journal 的启动**，不排除经过引导器或没有留存日志的启动。两条链之间另有 3 个可见启动，不能拼成连续健康对照。

| 本次核对 | C1 #1 回退 | C1 诊断到 SSH |
|---|---|---|
| 生产 → UFS2 → 生产 | `363323d8` → `df67ec67` → `95498e7a` | `7bd24d50` → `bcf466a1` → `634a94c2` |
| 同一 journal 序列域：前轮末号 → RAM 首至末号 → 后轮首号 | 4632010 → 4632011–4633712 → 4633713 | 4665615 → 4665616–4669891 → 4669892 |
| 两端生产各自 `Journal stopped`（本轮单调秒） | 前 107.265114，后 501.732560 | 前 63.366049，后 528.312154 |
| RAM 留存 | 1,702 条，1 份 `.journal~`，头状态 `ONLINE` | 4,153 条，1 份 `.journal`，`ARCHIVED` |
| RAM 可见关机路径 | 无 logind 重启请求、PID 1 的 reboot.target、`systemd-shutdown`、`Journal stopped` 或同 UUID 的 `CLEAN-STOP` | 21.739802 logind 记录 systemctl 请求；31.184476 plymouth-reboot Started；46.475777 reboot.target，46.572067 开始同步，46.598296 `Journal stopped`；`CLEAN-STOP` uptime=46 |
| 下一生产启动早期 | `sda17` 恢复完成；journald 报旧文件异常并更名 | 同一根文件系统直接挂载；只见时钟回拨轮转，无上述两条 |

[覆盖、序号和原件 SHA-256](artifacts/dwc3-v19-h2-c1-a4-boot-evidence-20270101/coverage.tsv)另列已归档的 C0 #2 `4a860e6c`，其下一次生产正是 `363323d8`。四个生产启动均为 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，均有自己的关机记录。尤其 `95498e7a` 在 **485.747338 s** 收到的重启请求属于它自己，不是 `df67ec67` 的复位请求。

**实测身份。** 7 份日志各自只有一个 `_BOOT_ID`，机型、启动参数中的序列号与租约目标一致，槽后缀均为 `_b`。3 次 RAM 的 `Linux version` 消息相同，UTS 均为 `7.4.0-rc7-h2-c1-ufs2+`。两次 C1 第 116 行的 `Kernel command line` 消息逐字相同，各有且仅有 1 个独立 `plymouth.ignore-serial-consoles`；前 269 字节与候选 v2 镜像参数相符，去掉新增空格及 token 后与 C0 #2 实测逐字相同。两次 C1 都仍有内核启用 `ttyGS0`，参数针对 Plymouth，不能由此推定它在断尾前执行了什么。

本次新生成 C1 与旧 `failed-C1-boot-1/candidate.img` 逐字节相同，SHA-256 `3d9261e4…` 对上旧窗口；窗口的起止生产 UUID、诊断 `diag.txt` 的起点与 RAM UUID 均与本次日志相符。诊断采用同镜像依据原轮记录；journal 能独立核对 UTS 和实参，不能反算当时执行镜像的全量摘要。原轮的 67 s 是[宿主发完 RAM 启动后等到新 NCM 身份](../scripts/hs-mux-h2-ufs-healthy.sh#L381-L385)的整数秒，看到的是 `95498e7a`，不是回退轮的 uptime。

## 最后共同记录与最早可比差异

[脱敏时间线](artifacts/dwc3-v19-h2-c1-a4-boot-evidence-20270101/events.tsv)以各 JSONL 的行号（从 1 起）和十进制序号定位，`journal_us` 是 `__MONOTONIC_TIMESTAMP`，`source_us` 是 `_SOURCE_MONOTONIC_TIMESTAMP`（没有则为 `-`）。日志的 `seq` 来自 `__SEQNUM`，7 轮 `__SEQNUM_ID` 一致。表中关机时间取 J；来源时间有时略晚于收录时间，例如诊断轮倒数第二条 journald 收 SIGTERM 是 46.598150 J、46.601134 S。两列不能混排后用最大值代替文件尾时刻。早期 kmsg 是批量收录的，首条来源时间均为 0，不能把 journal 首条的 8 秒多看成内核启动时间。下表 S 用来源时间，J 用 journal 时间，均为各次启动内的秒；横线表示本次导出没有该记录。

| 里程碑 | 回退 `df67ec67` | 诊断 `bcf466a1` | C0 #2 `4a860e6c` |
|---|---:|---:|---:|
| S 执行 `/init` → 切根 sda17 | 6.092366 → 6.726586 | 5.937690 → 6.575361 | 5.860329 → 6.460476 |
| S gadget 绑定 → systemd 263-1 | 7.982726 → 7.998930 | 7.816522 → 7.839583 | 7.987506 → 8.079417 |
| J `Journal started` | 8.600591 | 8.456099 | 8.746088 |
| J udhcpd `sending ACK` | 8.624345 | 8.642016 | 8.746682 |
| J random-seed Starting | 8.625856 | 8.515910 | 8.811997 |
| J journald 首次 flush 统计 | **8.628183，末条** | 8.518821 | 8.814511 |
| J pstore / random-seed / journal-flush Finished | — / — / — | 8.646381 / 8.646505 / 8.647795 | 8.939160 / 8.939220 / 8.972069 |
| J udevd Started → sysinit.target | — | 8.673176 → 10.715889 | 9.058265 → 11.007843 |
| J ssh.service Started → 首次公钥认证 | — | 19.945587 → 20.656979 | 20.378560 → 20.939183 |

- **启动顺序先有差别，不等于失败。** 截至各自首条 flush 统计（含），`SYSLOG_IDENTIFIER=systemd` 的 76 条 `MESSAGE` 三轮按内容及重数相同。两次 C1 从这个子序列第 67 条起有 4 条次序不同：回退轮先见 FUSE 挂载、sysctl 和早期 tmpfiles 完成，再见 journald Started；诊断轮先见 journald Started。DHCP 发送 ACK 也不等于 SSH 可达。
- **没有回退轮独有的高优先级报错。** 同一段内按 `(PRIORITY, _TRANSPORT, MESSAGE)` 原文及重数比较，优先级 0–3 分别为 48、51、49 条，回退轮的 48 条均见于另外两轮。诊断轮反而多两条服务通告/包处理失败（1.702516、1.702596 S）和一次电源 `current_max` 超时（3.298432 S）。三轮各有 8 条 clk、6 条 DRM vblank WARNING，均有 `pkcs8_key_parser` 找不到；不能用这些共有告警单独解释回退。
- **记录到这里为止。** 回退轮最后一条 `SYSLOG_IDENTIFIER=kernel` 消息是 8.597721 S 的根重挂载；经 kmsg 收到的 systemd `Started systemd-journald` 来源时间为 8.604951 S。最后一条 PID 1 记录是 8.627839 J 的 sysusers 跳过；下一条即 journald 的 `87.615ms for 1701 entries`。诊断轮对应 `99.535ms for 1703 entries`，**同一 J 时间戳**下一序号还有 `System Journal` 空间统计，随后可见服务完成。C0 也有空间统计。回退轮没有这条及后文，只能定位留存边界，不能推算复位发生在两次写日志之间，或推断 flush、pstore、random-seed 故障。

## 断尾、轮转与复位线索

1. 两次启动列表均为 96 项，从 `e246474f…`（2026-12-30 16:49:12）到 `298bffb2…`（2027-01-01 17:10:14 最后一次列表），只有当前启动末时变化。虽指定 `--utc`，列表实出 `CST`，这里按原标签记录。`363323d8` 末时 16:12:12，后两次首时都显示 16:11:50。**不用墙钟排序、相减或推算停机时长。**
2. 对 `--header` 的 164 份文件头按完整 boot ID 和序列域匹配，目标共 9 份；逐份核首末序号、尾部单调微秒、条数，均与导出一致。唯一 `.journal~` 属于 `df67ec67`，头尾含端点连续 1,702 条，尾时 `0x83a7d7` 微秒。`ONLINE` 是残留文件头状态，不是说该启动还在运行。没有目标整轮被轮转丢失的迹象；也不能证明未持久化尾部、损坏页或日志源本身没有丢数据。`bcf466a1` 在第 2,530 行（19.200281 J）后才首次跳号，共 26 段跳过 123 个序号；本次只取系统 journal，不能把序号空隙直接算成丢页。两次后继生产均保留两段轮转文件。
3. `95498e7a` 第 802 行有 `EXT4-fs (sda17): recovery complete`（8.088250 S），第 930 行有 `system.journal corrupted or uncleanly shut down, renaming and replacing: Device or resource busy`（9.156332 S）。四个生产启动中仅它有这组记录，且上轮文件确实留下异常后缀。`634a94c2` 第 927 行是时钟回拨轮转；两次后继都另有 `Time jumped backwards`，不能把正常轮转和异常更名混用。文件系统恢复不能区分内核崩溃、外部复位或掉电，也不证明介质损坏。
4. 两后继第 477–478 行 PON reason1–3、warm_reset、fault1–2、s3_reset 均为 0，`poff:unknown`，前置生产也相同。两 C1 都只见 NMI 支持不足和 hard watchdog 禁用提示；`panic=15` 是配置。7 份导出未见可归属的 kernel panic、Oops、lockup、看门狗复位或内核 `reboot: Restarting system` 原行。复核时忽略大小写搜 `Oops:` 会误中 3 次 RAM 第 273 行的 `ramoops: using`，按 `\bOops:` 词界复核为 0。无记录不能排除硬件看门狗或断尾后的 panic，成功轮也不能补严格 LINE。
5. 两次 UFS2 C1 启动注册了 ramoops，而两次后继生产早期 systemd-pstore 都因目录条件不满足跳过，稍后都注册 **pstore_blk** 并记录归档 `console-pstore_blk-0`，不能据文件名归给上次 UFS2。只读窗口当前 `/sys/fs/pstore` 0 项、`/var/lib/systemd/pstore` 2 项也不代表历史内容。按完整 UUID 核[关机标记](../../../distro/packaging/elden-userland/files/usr/local/sbin/elden-powerlog-mark.sh)，其余 6 轮各 1 条，回退轮 0 条；缺标记本身不是死机证明。

## 下一步先保全，不补启动

两个后继 journal 分别在第 1170、1116 行记录[自动归档器](../../../distro/packaging/elden-userland/extra/usr/local/sbin/elden-abl-dump.sh)写出 8 MiB。**另获只读窗口时优先查 `/var/log/elden-abl/` 下 `1798791100-95498e7a` 和 `1798792840-634a94c2` 两组 `.meta` / `.img`**，按元数据完整 UUID 与 UTS 核归属，再只比有效 UEFI 日志的 reset / PON 行。[写出记录不保证文件仍保留](../../../device/pitfalls/sessions/935-ABL-dump裁剪按全路径排序-t-被目录名连字符切开-留下最旧删掉新件.md)；本卡没有读取设备上的 ABL 存档、裸盘或寄存器。不要取当前启动原因替代，也不要把相同的 [PSHOLD / Hard Reset 当作触发者](../../../uefi/pitfalls/sessions/577-ABL-logfs只留最近一次启动-复位取证不可回溯.md)。

若归档无区分力，仅在另行准入的健康轮建议补一条独立于 journal 和 USB 的早期见证：带 boot ID、单调时间、序号，覆盖 flush 前后、udevd、SSH 就绪及 panic/重启入口，与宿主 NCM 断连/再枚举时间对齐。若见证越过 journal 尾部可判日志先失；若有 panic 或主动重启标记才可细分路径，两路同断仍不能指定复位源。本次没有复现、部署、ARM/GO、故障注入或新增健康配对。

## 采集与复核

- [本次窗口、释放记录与 SHA-256](artifacts/dwc3-v19-h2-c1-a4-boot-evidence-20270101/window.txt)。从 `kernel/usb` 运行 [离线准备](../scripts/hs-mux-h2-ufs-healthy.sh#L31-L51) `scripts/hs-mux-h2-ufs-healthy.sh --prepare C1 "$private_parent"`，父目录先取绝对路径。17:06:42–59 用同包 `Image`、`readback/ramdisk` 新跑[全链](../../../device/scripts/qemu-full-chain-smoke.sh) **4/4**（15 s）。只验证 EFI 交接、内核、`/init` 和帧缓冲；不执行 Android 镜像参数，不能判断真机复位。
- 17:10:10–15（UTC+8），`dev-lease devices --json` 和 `dev-lease status -s elden --json` 空闲后，仅一次 `dev-lease run elden:B1-ddc295 -s elden --mode read -- bash -c …`。同一前台进程核[仓库锁路径](../../../device/scripts/lib-device-lock.sh)、`/proc/$$/fdinfo/9` 的 `FLOCK ADVISORY READ` 和同一租约，前后运行 [device-ctl who](../../../device/scripts/device-ctl#L920) 均为 vk189、active `_b`，机型与租约序列号、cmdline 槽、生产 UUID `298bffb2…`、NCM 接口/端口均一致。严格校验 SSH 主机密钥，`-T -n`，禁用 who 的 fastboot 回退。退出 rc=0 后 `free=1 leased=0 queue=0`，`flock -xn "$(device_lock_path)" true` 独占探测成功即释放。未下发文件、开设备串口、变更屏态、清 pstore 或接管旧轮。
- **窗口内只读查询**如下，`id` 来自当次列表而非索引；另以 `awk` 从 `/root/powerlog.txt` 仅选中这 7 个完整 UUID 的 `CLEAN-STOP`，只计两个 pstore 目录项数。私有原件在本机 `device/logs/h2-a4-b1-20270101-ddc295/`（0700，Git 忽略），含逐条 `.cmd`、stderr、原始 JSONL 与 70 项 `SHA256SUMS`，可在该目录离线 `sha256sum -c SHA256SUMS`；入库仅为脱敏摘要和时间线。

```sh
journalctl --system --no-pager --utc --list-boots --quiet
journalctl --system --no-pager --boot="$id" --quiet -a -o json \
  --output-fields=_BOOT_ID,_TRANSPORT,_PID,SYSLOG_IDENTIFIER,MESSAGE,PRIORITY,_SYSTEMD_UNIT,UNIT,_SOURCE_MONOTONIC_TIMESTAMP,MESSAGE_ID
journalctl --system --no-pager --header
```
