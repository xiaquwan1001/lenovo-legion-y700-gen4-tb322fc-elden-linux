# forensic-channel pstore 检测口径修复 — 2026-12-20

> 目的：修 `forensic/scripts/forensic-channel.sh --check` 的 `pstore attached=0` 假红（dmesg ring buffer 回绕导致），
> 判据兼容 `journalctl -k -b`，并保持诚实三态（OK / FAIL / SKIP），不变成恒 PASS。
> 边界：只改 `forensic/scripts/forensic-channel.sh` 与 `versions/scripts-inventory.tsv`（生成物刷新一行）；
> 不改 TASKS/INDEX/ledger；不做设备写（设备访问只读，先 `device/scripts/device-ctl who` 确认在线 Linux）；
> 未外发、未 push；本地 commit。
> 原始证据：`reports/artifacts/forensic-pstore-20261220/`。
> 历史依据：`reports/hw-route3-exec-20261220.md` §1.4（假红读数 + 等价证据）、
> `forensic/reports/forensic-channel-serial-ramoops-20261219.md` §3.2（pstore 判据原口径）。

## 0. 一页结论

| 项 | 结果 |
|---|---|
| 根因 | `attached=$(dmesg | grep -c "pstore_blk: attached")` 只读 dmesg 环；长 boot 环回绕后开机期 attach 行被冲掉 ⇒ 假红 |
| 修法 | attach 证据改为 **dmesg 环 ∪ `journalctl -k -b`（本 boot 完整 kernel journal）**；挂载 + `blkdev` 为硬前提；`/sys/fs/pstore` 文件数、`/var/log/pstore` 归档数与最新归档作读数一并输出 |
| 诚实三态 | 两面有命中 ⇒ `[ok]` rc=0；两面皆 0 且 journal 可读 ⇒ `[FAIL]` rc=1（真未 attach）；两面皆 0 且 journal 不可读（dmesg 环可能回绕）⇒ `[skip]` rc=3（VERDICT: SKIP，未判绿）；设备状态证据面全空 ⇒ `[skip]` rc=3 |
| 阴性对照 | 真缺失夹具 rc=1 红；「挂载在但两面无 attach、journal 可读」rc=1 红；journal 不可读夹具 rc=3 SKIP 不 PASS；空夹具 SKIP（judge rc=3）且整体非 PASS；非数字坏值夹具不误绿 |
| 自证 | `bash -n` OK；`--selftest` **20/20 ok** rc=0；`static-scan.py --human` 无 BASHISM/DEAD |
| 设备只读复核 | `device/scripts/device-ctl who` = 在线（Linux）；现 boot（G5 重启后，uptime 1295 s，dmesg 2305 行未回绕）`--check` = PASS rc=0；raw kv：`pstore_mounted=1` / `blkdev=/dev/disk/by-partlabel/pstoreblk` / `attached_dmesg=1` / `attached_journal=1` / `archive_n=8` |

## 1. 根因与判据口径

### 1.1 原实现（会假红）

```sh
attached=$(dmesg 2>/dev/null | grep -c "pstore_blk: attached")
if mounted>=1 && blkdev!=none && attached>=1; then ok else FAIL
```

`dmesg` 是环形缓冲；长 boot 后回绕，开机期 `pstore_blk: attached` 行被后续日志冲掉，
`attached=0` ⇒ 即使挂载、backend、`/var/log/pstore` 归档、pstore-catch 全部健康，仍判 FAIL
（2026-12-20 15:21 实测：dmesg 2737 行、首条 ts=579 s、`grep pstore`=0，而 `journalctl -k -b` 4 条 pstore 行俱在）。

### 1.2 新实现（`judge_pstore`，`forensic/scripts/forensic-channel.sh`）

设备侧 kv 增加字段：

| kv | 取法（设备，只读） |
|---|---|
| `pstore_mounted` | `grep -cw pstore /proc/self/mounts` |
| `blkdev` | `/sys/module/pstore_blk/parameters/blkdev`（缺省 `none`） |
| `journalctl_ok` | `journalctl -k -b --no-pager` 退出码（0 ⇒ 本 boot kernel journal 完整可读） |
| `attached_dmesg` | `dmesg | grep -c "pstore_blk: attached"` |
| `attached_journal` | `journalctl -k -b --no-pager | grep -c "pstore_blk: attached"` |
| `sysfs_pstore_n` | `ls -1 /sys/fs/pstore | wc -l`（`/sys/fs/pstore` 证据面） |
| `archive_n` / `archive_last` | `/var/log/pstore` 份数 / 最新一份（既有字段） |

判据（`judge_pstore`，非数字字段一律归零/置空）：

1. 证据面全空（`pstore_mounted`/`blkdev` 缺失且两面无命中）⇒ `SKIP` rc=3（空夹具绝不判绿）。
2. 硬前提：`pstore_mounted >= 1` 且 `blkdev` 非空非 `none`；不满足 ⇒ `FAIL` rc=1。
3. `attached_dmesg >= 1` 或 `attached_journal >= 1` ⇒ `OK` rc=0；若仅 journal 命中，注记
   `dmesg 环已回绕(0)，以 journalctl -k -b 补证`。
4. 两面皆 0 且 `journalctl_ok=1`（boot 级完整）⇒ `FAIL` rc=1（真未 attach）。
5. 两面皆 0 且 `journalctl_ok=0` ⇒ `SKIP` rc=3（无从判定，**未判绿**）。

`--check` 汇总：全绿 ⇒ `VERDICT: PASS` rc=0；仅证据不足（`check_device` 返回 3 且串口绿）⇒
`VERDICT: SKIP（有证据面不可判定，未判绿；见 [skip] 行）` rc=3；其余红项 ⇒ `VERDICT: FAIL` rc=1。
（`--check` 原有 rc=0/1 语义在健康/真缺失时不变，新增 rc=3 专表 SKIP。）

### 1.3 主机夹具入口

新增环境变量 `FORENSIC_DEV_STATE_FILE=<kv 文件>`：设置后 `check_device` 从该文件读设备侧 kv、不走 ssh
（仅主机夹具/自证用；未设置时行为与原先一致）。`--selftest` 用它对 `check_device` 做端到端断言。

## 2. 前后读数

### 2.1 修复前（历史实测，`reports/hw-route3-exec-20261220.md` §1.4，2026-12-20 15:21）

```
  [FAIL] pstore: mounted=1 blkdev=/dev/disk/by-partlabel/pstoreblk attached=0（pstore-catch.service 没跑成？）
VERDICT: FAIL（红项见上）  rc=1
```

等价证据（同报告 §1.4）：`journalctl -k -b` 里 `pstore_blk: attached … (8388608)`；`/sys/fs/pstore` 挂载 ok；
`pstore-catch.service` 本 boot 归档 console；`/var/log/pstore` 有本 boot 归档。

### 2.2 修复后（本轮只读实测）

`device/scripts/device-ctl who` = 在线（Linux，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`）。
注意：G5 软重启后现 boot uptime 仅 1295 s、dmesg 2305 行且首条为 `[ 0.000000] Booting Linux`（**尚未回绕**），
故旧脚本此刻也能读到 `attached=1`（`check-before.txt`：旧口径 PASS rc=0）；回绕假红由夹具 `wrap-healthy.kv.txt`
复现（`attached_dmesg=0`，其余与 15:21 实测量一致）。新脚本实测（`check-after.txt`）：

```
  [ok]   pstore: 挂载 ok / backend=/dev/disk/by-partlabel/pstoreblk / attach 命中 dmesg=1 journalctl -k -b=1 / sysfs_files=0 / 归档 8 份（最新 20261220-153141-console-pstore_blk-0）
  [ok]   kdump: kexec_crash_loaded=1 / crash_size=805306368 B（panic 落盘通道已装载；真落盘=重启级操作）
  [ok]   ramoops: DT status=disabled（按设计禁用；物理区跨复位 34% 字节被改坏，见 reports/ramoops-panic-20261214.md）
VERDICT: PASS（三通道就绪；ramoops 按设计禁用）
rc=0
```

设备侧 raw kv（`device-state-raw.txt`，只读经 device-lock）：
`pstore_mounted=1`、`blkdev=/dev/disk/by-partlabel/pstoreblk`、`attached_dmesg=1`、`attached_journal=1`、
`sysfs_pstore_n=0`、`archive_n=8`、`archive_last=20261220-153141-console-pstore_blk-0`、`dmesg_lines=2305`、`uptime=1295`。

## 3. 阴性对照（主机夹具，`negative-controls.txt` + `--selftest`）

全部经真实入口 `FORENSIC_DEV_STATE_FILE=<夹具> bash forensic/scripts/forensic-channel.sh --check`（串口段读宿主只读现态）：

| 夹具（`reports/artifacts/forensic-pstore-20261220/fixtures/`） | 模拟状态 | 期望 | 实测 |
|---|---|---|---|
| `good.kv.txt` | 挂载+backend+dmesg=1+journal=1+归档 8 | PASS rc=0 | `[ok]` 读数含 backend/两计数/归档份数，PASS rc=0 |
| `wrap-healthy.kv.txt` | **回绕假红场景**：dmesg=0、journal=1（15:21 实测同形态） | PASS rc=0 且注明回绕 | `[ok] … attach 命中 dmesg=0 journalctl -k -b=1 …；dmesg 环已回绕(0)，以 journalctl -k -b 补证`，PASS rc=0 |
| `missing.kv.txt` | 未挂载/无 backend，两面 0 | FAIL rc=1 | `[FAIL] pstore: mounted=0 blkdev=none …`，FAIL rc=1 |
| `noattach-journal-ok.kv.txt` | 挂载在但两面 0、journal 完整可读 | FAIL rc=1（真未 attach） | `[FAIL] … 本 boot journal 完整可读 ⇒ 真未 attach …`，FAIL rc=1 |
| `journal-unavailable.kv.txt` | 两面 0 且 journal 不可读 | SKIP rc=3，不 PASS | `[skip] … 无从判定，未判绿`，`VERDICT: SKIP` rc=3 |
| `empty.kv.txt` | 0 字节空夹具 | 非 PASS（SKIP） | `[skip] pstore: 设备状态证据面为空/不可读 …`；kdump 行亦缺 ⇒ `VERDICT: FAIL` rc=1 |

`bash forensic/scripts/forensic-channel.sh --selftest`（`selftest.txt`）：**20/20 ok** rc=0，覆盖上述 6 态 +
好样本读数非空（backend/两计数/归档份数逐项断言）+ 坏值夹具（`attached_dmesg=abc`、`attached_journal=???`
归零后判红，不误绿）+ `judge_pstore` 空夹具直测 rc=3。

## 4. 改动文件 / 回滚

- `forensic/scripts/forensic-channel.sh`（+167 行：`judge_pstore`、`check_device` 三态、`cmd_check` SKIP、`--selftest`、
  `FORENSIC_DEV_STATE_FILE` 夹具入口、头注判据口径；`DEV_STATE_CMD` 新增 journalctl/sysfs 字段）。
- `versions/scripts-inventory.tsv`：按生成命令刷新一行（`231/12087` → `398/21340`，`python3 scripts/static-scan.py --inventory` 全量与现表仅此一行差，未动其他行）。
- 新增 `forensic/reports/forensic-channel-pstore-fix-20261220.md` 与 `reports/artifacts/forensic-pstore-20261220/`
  （`check-before.txt`、`check-after.txt`、`device-state-raw.txt`、`negative-controls.txt`、`selftest.txt`、`fixtures/*.kv.txt`）。
- 回滚：`git checkout -- forensic/scripts/forensic-channel.sh versions/scripts-inventory.tsv && rm -rf reports/artifacts/forensic-pstore-20261220 forensic/reports/forensic-channel-pstore-fix-20261220.md`（脚本为纯检测口径改动，无设备侧持久改动，无需设备回滚）。

## 5. 复现命令

```sh
cd /home/xuqianhui/y700-elden
bash -n forensic/scripts/forensic-channel.sh
bash forensic/scripts/forensic-channel.sh --selftest                      # 期望 20/20 ok, rc=0
device/scripts/device-ctl who                                            # 只读；确认在线 Linux
bash forensic/scripts/forensic-channel.sh --check                          # 期望 PASS rc=0（现 boot）
# 回绕假红复现（主机夹具，不碰设备）
FORENSIC_DEV_STATE_FILE=reports/artifacts/forensic-pstore-20261220/fixtures/wrap-healthy.kv.txt \
  bash forensic/scripts/forensic-channel.sh --check                        # 期望 PASS rc=0 + 回绕注记
FORENSIC_DEV_STATE_FILE=reports/artifacts/forensic-pstore-20261220/fixtures/empty.kv.txt \
  bash forensic/scripts/forensic-channel.sh --check                        # 期望 pstore [skip]，非 PASS
python3 scripts/static-scan.py --human                            # 期望 BASHISM - / DEAD -
```
