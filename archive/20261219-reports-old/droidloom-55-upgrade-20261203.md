# droidloom 54→55 上机（T94，2026-12-03 设备窗）

- 性质：设备窗（父代理手跑；无人值守轮，用户不在场。设备 = 本机平板 TB322FC，`ssh root@192.168.7.1`）。
- 脚本：`scripts/droidloom-55-upgrade.sh`（`--check/--dry-run/--apply/--rollback`）。
- 物料：`/tmp/droidloom-55/`（`host-bins/` 8 件 30 MB，`runtime/` 34 MB，`image/` 1.2 GB），rsync 整目录下发（`rsync -a`，两次全量各 ~1–2 min）。
- 结果：**升级成功，八判据 8/8 PASS**；会话重启后复跑 `--check` 仍 8/8。过程中揪出 **3 个真问题**（1 个环境、2 个脚本判据），另遇到 **1 次硬复位**（无 panic 落地）。

## 1 时间线（原始日志在设备 `/root/dl55-apply*.log`，均已取回要点）

| 时刻 | 动作 | 结果 |
|---|---|---|
| 06:02 | 基线 | `droidloomctl status` = stopped、`droidloomd` inactive、`package.json release=54`、adb 空 |
| 06:05 | 物料 rsync + `--dry-run` | 物料齐、helper 004 件 OK |
| 06:06 | `--check`（第 1 次） | 判据 1/2/5/6 FAIL = 预期（服务停着、release 仍是 54）；**判据 7 `grim` 挂死**（无合成器时 grim 无限等） |
| 06:10 | `--apply` 第 1 次 | cell 起不来：`droidloomctl: validate direct host Android storage: unsafe Android storage parent: /` → 判据失败 → 自动回滚成功（release 回 54） |
| 06:13 | 修 `/` 后 `--apply` 第 2 次 | cell 起来、`droidloomctl status` = ready；判据 2/6 FAIL（见 §2） |
| 06:15:36 | `--apply` 第 3 次 | **06:15:41 设备硬复位**（上一 boot journal 在 Android 服务枚举处**直接断尾**、无 panic、`/sys/fs/pstore` 空），`/tmp` 被清 ⇒ 物料与日志丢失，`/usr/bin/droidloom*` 留下一批 **0 字节**件（`install` 建于复位瞬间） |
| 06:18 | 重新 rsync + 修脚本后 `--apply` 第 4 次 | **8/8 PASS**：`droidloomctl status` ready / adb `10.177.0.2 device` / journal 干净 / `--failed` 空 / `release=55` / wayland 进程在 / `grim 90429 B` / helper 004 在位 |
| 06:19–06:24 | 独立复核 + 期间两次会话重启（phoc/stevia 上机实验） | 复核：`release=55`、`droidloomctl applications` = **17 个应用**、adb device、`systemctl --failed` 空 |
| 06:26 | 会话重启后复跑 `--check` | **8/8 PASS**（`grim 87506 B`）⇒ 升级与自启在重启后仍成立 |

## 2 三个真问题（都已在脚本/环境侧修掉，逐条给判据）

### 2.1 `unsafe Android storage parent: /` = `/` 权限 0775（环境，已修）

- 现象：cell 每 2 s 重启一次，最后 `start-limit-hit`；`droidloomctl: validate direct host Android storage: unsafe Android storage parent: /`。
- 真因：`host_storage::check_parent()` 要求 data_dir 全部祖先 `uid==0 && mode&0o022==0`。设备 `/` 是 `drwxrwxr-x root root`（**0775**，forky 迁移遗留；`PITFALLS #819` 当时只 `chown root:root` 没管 mode）。
- 修：`chmod 755 /`（Debian 标准，无副作用）；随后 `stat -c '%a %U:%G %n' / /var /var/lib /var/lib/droidloom/users/1001/data` = `755 root:root … 700 root:root`。
- 判据：修前 cell `status=1/FAILURE` + 上述报错；修后 `droidloomctl status` = `Android is ready`。

### 2.2 判据 6 「wayland 进程在」恒假 = `comm` 15 字符截断（脚本 bug，已修）

- `ps -eo comm | grep -cx droidloom-wayland` 永远 0：进程真名被内核截成 **`droidloom-wayla`**（15 字符），与 `PITFALLS #821` 同一类坑。
- 修：`scripts/droidloom-55-upgrade.sh` 改前缀匹配 `grep -cE '^droidloom-wayla'`（已在脚本内注明原因）；修后设备实测 `= 1`。

### 2.3 判据 2 「adb 在线」= 宿主 adb 身份不匹配（环境，已对齐 + 记录）

- 现象：`10.177.0.2:5555 unauthorized`（cell 侧无授权弹窗可点）。
- 取证：Android 侧 `…/data/misc/adb/adb_keys` 里存的 pubkey 首段 = `QAAAAGNg1PK1…`，与 `/home/xuqianhui1001/.android/adbkey.pub` **一致**，与 `/root/.android/adbkey.pub`（`QAAAAKGwW46f…`）**不一致** ⇒ root 的 adb server 用的是 root 自己的 key，而设备只授权过桌面用户那把。
- 修：`/root/.android/adbkey{,.pub}` 备份为 `*.bak-20261203` 后换成桌面用户那把；`adb kill-server/start-server` ⇒ `10.177.0.2:5555 device`。
- **纪律**：这台设备上 root 侧 adb 要跟桌面用户的 key 对齐，否则判据 2 假红（脚本不改：判据本身没问题，改的是环境）。

## 3 硬复位（06:15:41，未定因，按现场记录到此为止）

- 现场：`--apply` 正在 `install_new`（拷贝 1.2 GB `vendor.raw.img` + 8 个宿主件）时整机复位；上一 boot 的 journal **在 Android 服务枚举处直接断尾**，`/sys/fs/pstore` 空、本次 boot `journalctl -k -p warning` 只有既有的 fastrpc/pmic-glink 老告警。
- 后果（已全部修掉）：`/tmp` 清空（物料需重下）、`/usr/bin/droidloom*` 留下 0 字节件（下次 `--apply` 前必须从备份/物料重装 —— 本次直接重跑 `--apply` 即自愈）、`/var/log/journal` 的 user journal 报 unclean。
- 判据：`journalctl -b -1 -o short | tail` 断在 06:15:41 且之后无任何 shutdown 记录 = 硬复位（不是 `reboot`/`poweroff`）。
- 归类：与 `PITFALLS #609–#613`（msm_dpu 显式同步长时稳定性）和 Q28 同源嫌疑，但**本项无证据**，不据此改结论；重跑一次即稳定，按「偶发」记录（项目纪律：稳定复现才按代码查，偶发优先怀疑产物/硬件）。
- 下次窗口建议：`--apply` 期间不要同时让 Android cell 跑（本次第 3 次 apply 时上一个 cell 仍在跑）。

## 4 交付读数（可复跑）

```console
$ ssh root@192.168.7.1 'grep -o "\"release\": [0-9]*" /usr/share/droidloom/package.json'
"release": 55
$ ssh … 'sha256sum /usr/bin/droidloom-package-helper /usr/lib/droidloom/droidloom-package-helper'
43d78a56798d88658850fc72d110ab1ea7119a99e2f7aa6e7ed7e4931503aae1  /usr/bin/droidloom-package-helper
43d78a56798d88658850fc72d110ab1ea7119a99e2f7aa6e7ed7e4931503aae1  /usr/lib/droidloom/droidloom-package-helper
$ ssh … 'sh /tmp/droidloom-55/droidloom-55-upgrade.sh --check'   # 会话重启后
判据1..8 全 PASS（grim 87506 B）
$ ssh … 'droidloomctl applications'  → listed 17 Android applications
```

备份（保留，`ls -d /root/droidloom-backup-55-*` 现查）：`…-061027`（= 升级前 54 状态）、`…-061325`（第 2 次 apply 的 55 状态）、`…-061536`（第 3 次 apply 前，即 55 完好件）、`…-061843`（第 4 次 apply 前，即复位后 0 字节件状态）；
回滚一条命令：`sh /tmp/droidloom-55/droidloom-55-upgrade.sh --rollback`（回滚到最新备份）。

宿主侧日志取回：`out/t94-verify-20261203/verify.log`。
