# H2-C1 B18：生产根 SCSI 缓存实读（2027-01-02）

**1 窗、2/2 对缓存逐字相同、合格 LU NAA 0 个。生产根有 EUI 类型标识，不能按现行 B17 继续 B7.HW。** [原判据](../scripts/h2_early_root.py#L124)首错 `unsupported identifier`（检查器 rc=10），不是 SSH 或读取失败。没有重发、补读或换标识。三启动同根仍 **0 组**，RAM 未上机，不计健康配对，不执行 A4，不改变 STOP。

## 生产窗口（UTC）

- 父会话 01:09:32–44 按 [B01](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/B01/identity.tsv) 核 IMAGE、SLIM，[全链对照](../../device/scripts/qemu-full-chain-smoke.sh) J1–J4 4/4。不是生产核等同性或用户态证据，缓存需上机。
- 01:20:24.784–01:20:26.191（含申请和退出 **1.407 s**）。单次前台 exclusive；`y700`、`elden`、仓库 SSH 目标解析与租约一致，fd 9 为 WRITE flock，路径与去除覆盖后[仓库锁](../../device/scripts/lib-device-lock.sh)一致。首个设备命令 [who](../../device/scripts/device-ctl#L920)：TB322FC/elden、在线 Linux、active `_b`、UTS 同[旧 D00](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/D00/window-baseline.tsv)（vk212，末尾 `g0c176e8fd5eb`；`vk189` 是版本串内旧标签）。离线预检发现 D00 槽字段为 `b`，与 who 的 `_b` 分开判。
- 再用一次 `device-ctl ssh`。前后实读 DT 为 elden/SM8750，UTS 同 D00，boot 相同，DSI DPMS/背光电源均 **Off/4**。`stat(/).st_dev` 与当前挂载视图唯一 `/` 的设备号、D00 根源块节点 `st_rdev` 一致，整根 ext4；从 `/sys/dev/block/<设备号>` 解链接，核分区 `dev`、编号和父盘 `device`，要求回拼分区路径完全一致、板载 UFS 控制器下 host/target/LU 链正确、普通 LUN、SCSI type 0。前后挂载编号、设备号、规范路径和父盘正数 `diskseq` 相同。只证本窗口，未打开块设备，不等于切根前见证或跨启动身份。

| 同一 LU 的缓存 | 第一笔 | 第二笔 | 判定 |
|---|---:|---:|---|
| `vpd_pg83` | 16 B | 16 B | 整页一致；1 个描述符，关联 0（LU）、类型 2（EUI）、长度 8 B；不是类型 3 NAA |
| `wwid` | 21 B | 21 B | 含换行逐字一致，`eui` 类；不作第二来源 |

[检查器](../scripts/check-b18-cache.py)在设备进程内存调用原 `lu_naa`，不生成身份摘要。上表只报告类型、长度、计数和一致性，不声称解码核过 EUI 值。前后状态相同，未主动改变设备配置、屏幕、服务、引导或存储；无设备临时文件、上传下载或其他盘查询。退出 `dev-lease status -s y700 --json`：`leased=0 free=1 queue=0`，本轮占用 0，含外部锁探测。

## 读取前的依据与上限

[生产源账](../../kernel/build/versions/kernel-src-archive.tsv#L177-L210)指向 [7.4-rc6 基线](../../kernel/build/patches/replay-20261210-74/README.md)加本地栈。[原树缺口](../../kernel/build/reports/vk214-daily-gap-20261230.md#两条路线)仍在，本地未取到 `0c176e8fd5eb` 原对象，不声称逐字重建。核归档重放 16 枚和 PON、pstore-blk、ADSP 补丁无 `drivers/scsi`、`drivers/ufs` 或 `block/` 改动；其余登记为 GPU、板级 DTS 等。再核本地 `v7.4-rc3`、`d369dafbe5e4`（rc7）、`v7.4` 三点：`drivers/scsi/scsi_sysfs.c` SHA-256 前缀均 `b25037b8fa1e`，`scsi_lib.c` 从 `static unsigned char designator_prio` 至 `EXPORT_SYMBOL(scsi_vpd_lun_id);` 均 `902b6ded7c8c`（含末行 LF，4071 B；初查 awk 括号转义错误多取了后文，复核改按起止字节截取），整文件差异只涉及请求清理。以此及 [B17 轨迹与源码](h2-c1-early-root-20270101.md#b17-缓存-vpd-与主动查询)判定这两个入口为缓存读取，不把邻版当生产二进制。

- `scsi_sysfs.c:879–911,1040–1053`：二进制属性从 RCU 页复制（声明长度 0 不等于空），文本从同页选 LU；`block/genhd.c:1152–1158` 只读盘代次。发现期填充缓存与本次读取不同。UFS 字符串入口涉及 runtime PM、READ DESCRIPTOR；本轮不读 serial、不发查询、不重扫、不用 sg、块读或 udev 触发。未测真机控制器命令数、唤醒或早期延迟。
- 预限每项每笔一次无缓冲读，页/文本各请求至多 4097/1025 B，触顶拒收，最多两对；前后短属性各次上限 128 B，挂载表各限 256 KiB 加一字节探界。查询内 5 s alarm，SSH 9 s（强停宽限 5 s），宿主等查询至多 16 s。缺页、权限、漂移或异常即停。正常双读完成后才判 B17 类型。

## 下一步与复核

[原卡范围](../../device/reports/experiments-review-20261224.md#usb-与取证早期晚期和健康配对分开12-张) `t-20270101-906553` 交父会话回填。生产观察不能倒填为独立预期；没有事先独立绑定到本机、该 LU 和分区的可信清单。若另议 EUI，须先独立评审格式、关联、歧义与克隆反例、独立预期来源及早期扰动预算，另做离线对照；不能在 B17 下放宽。观察器、单次账和三启动验证均不由本窗放行。

离线复核：仓根 `python3 -B forensic/scripts/test-h2-early-vpd.py` 仅回放模型，不复原真机内容。真机复跑须另开授权窗口、新核对 QEMU 和上述源码边界；不可在本轮补跑。按[准入](../../device/reports/unattended-device-decision-20261231.md)先核别名配置，禁输出原始调度信息：

```sh
ulimit -c 0; umask 077
dev-lease run elden:B18-cache -s y700 --mode exclusive --wait 10 --ttl 10m -- python3 -B forensic/scripts/check-b18-cache.py 2>/dev/null
rc=$?; printf 'run_rc=%s\n' "$rc"
dev-lease status -s y700 --json 2>/dev/null | python3 -B -c 'import json,sys; d=json.load(sys.stdin); print(d["leased"],d["free"],len(d["queue"]))'
```
