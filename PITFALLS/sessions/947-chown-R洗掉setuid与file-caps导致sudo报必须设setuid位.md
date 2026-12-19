# #947 治属主的批量 `chown -R` 会静默洗掉 setuid/setgid 位和 file caps：sudo 在但报「必须设置 setuid 位」（与 #689 缺 sudo 配置区分）

- **场景**：2026-12-19 Denial rootfs 重建（`scripts/denial-rootfs-build.sh`）。`do_fixown` 为把宿主 overlay 的 uid 1000 改回 root，对整棵树跑 `chown -R root:root /opt/elden/denial-rootfs`，随后 `mke2fs -d` 出镜像并上机。设备上网（SSH/root 都通）但普通用户 `sudo -n true` 报：`sudo: /usr/bin/sudo 必须属于用户 ID 0(的用户)并且设置 setuid 位`（rc=1）。
- **机制（实测）**：`chown(2)` 对非目录文件会清 `S_ISUID/S_ISGID`（root 对同主同组的 `chown root:root` 也清：4755 → 0755），并触发 `ATTR_KILL_PRIV` 删 `security.capability`；目录的 s 位不丢但非 root 属组会被盖成 root:root（`/etc/shadow`、`/var/mail`、`_greetd` 等）。
- **判据/数字**：chown 前归档 `out/denial-rootfs/elden-rootfs-20261218.tar.zst` 有 **18** 个 s 位文件；出镜像后 `debugfs stat /usr/bin/sudo` = 0755，设备 `find / -xdev -perm /6000 -type f` 只剩 **1**（`pkexec`，之后装的）。`getcap gst-ptp-helper` 空；修复后 = **19**（含 pkexec）/ `sudo -n id` uid=0 / `ping` rc=0。
- **修法（2026-12-19）**：任何 chown 前先快照 `find -perm /6000` 模式与 `getcap -r`，chown 只打 uid/gid 不匹配的路径，再恢复模式/caps；`do_image` 加 20 项属性门（sudo/su/passwd/… 的 s 位 + shadow/mail 等属主属组，Fail 即 FATAL）；镜像用 pre-chown tar 基线按 inode 修补。账 = `archive/20261219-denial-line/denial-rootfs-suid-strip-20261219.md`。
- **与 #689（2026-11-19「重建最小根丢非包状态」）的比较**：
  - **#689 = 缺配置/缺成员**：重建根只恢复包+桌面，`~xuqianhui1001/.ssh` 不存在、用户不在 sudo 组、`/etc/sudoers.d/` 空 ⇒ 症状是 `ssh elden` Permission denied（root 兜底仍通），`sudo` 二进制本身 4755 正常。修法 = 幂等重建文件/组 + `deploy-desktop-shell.sh --check §3b`。
  - **#947（本次）= 元数据被破坏**：SSH/公钥/组/sudoers 都在，文件也在且属主是 root，但 mode 丢了 s 位（+cap 丢了）⇒ 症状是 sudo 自身拒 uid 0/setuid 检查。修法 = 保留 s 位/caps 的安全 chown + 构建后属性门。
  - **共性（失败模式）**：① 发生在「重建根/出镜像」后处理，不是装包失败；② root 兜底入口一直正常，掩盖到普通用户特权路径才暴露；③ 收尾门原先只验「能起/包齐/能登（部分）」，没验**端到端特权路径**与**文件元数据不变量**。
  - **统一防法**：收尾同时验 `su -s /bin/sh <user> -c 'sudo -n true'`（端到端）+ `find -xdev -perm /6000` 与 `getcap -r` 对照变更前快照（元数据）；绝不拿 `chown -R` 当属主治具。
