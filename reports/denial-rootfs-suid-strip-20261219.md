# Denial rootfs setuid/setgid 被 `chown -R` 吃掉：sudo 不可用（2026-12-19）

> 设备：TB322FC / elden（SN `HA2EXB0E`），Denial Mobile（vk212 + Debian 13 trixie，LUN0 `denial`）。
> 触发：用户报「设备平板的 root 的 setid 有问题」；复现 = `xuqianhui1001@192.168.7.1` 执行 `sudo -n true` 报
> `sudo: /usr/bin/sudo 必须属于用户 ID 0(的用户)并且设置 setuid 位`（rc=1）。

## 0. 结论（数字）

- **根因**：`scripts/denial-rootfs-build.sh` 的 `do_fixown` 用 `chown -R root:root "$R"` 全树改属主；
  `chown(2)` 会清掉非目录文件的 SUID/SGID 位与 `security.capability`（设备上实测：root 对 `root:root` 文件
  `chown root:root` 也把 `4755` 清成 `0755`），并盖掉系统属组（shadow/mail/utmp/_greetd/…）。
- **证据**：出镜像前的归档 `out/denial-rootfs/elden-rootfs-20261218.tar.zst`（21:20，chown 前）含 **18 个**
  setuid/setgid 文件；21:27 生成的镜像里 `debugfs stat` 只剩 `0755`，设备上 `find / -xdev -perm /6000 -type f`
  仅 **1** 个（`pkexec`）。
- **已修设备**：按 tar 基线恢复 **38** 项（18 个 s 位文件 + 属主/属组 + `/init`），另恢复 `gst-ptp-helper`
  `cap_sys_nice,cap_net_bind_service,cap_net_admin+ep`、落 `ping_group_range` sysctl drop-in；
  验收：`sudo -n id` uid=0、`ping -c1` rc=0、suid 文件 **19** 个、`systemctl --failed` **0**。
- **已修脚本/镜像**：`scripts/denial-rootfs-build.sh` 改安全 chown + 加出镜像门（20 项属性检查）；
  `rootfs/debian/build-rootfs.sh` 补 `rsync --chown=root:root`；`out/denial-rootfs/rootfs-denial-trixie-20261218.ext4.img`
  （sha `5d7af0fc…`）与 `.sparse.img`（sha `c4f32992…`）已用 debugfs 按同一清单修补并逐项复核。

## 1. 根因链（实测）

1. 21:20 `build-rootfs.sh` 归档 `elden-rootfs-20261218.tar.zst`：tar 清单里有 18 个 `s` 位条目
   （`sudo/su/passwd/mount/umount/chsh/chfn/gpasswd/newgrp/fusermount3/lxc-user-nic/polkit-agent-helper-1/ssh-keysign`
   4755 root:root；`chage/expiry/unix_chkpwd` 2755 root:shadow；`ssh-agent` 2755 root:_ssh；
   `dbus-daemon-launch-helper` 4754 root:messagebus）。
2. 21:27 `denial-rootfs-build.sh finish` → `do_fixown()` 执行 `chown -R root:root /opt/elden/denial-rootfs`。
3. 同批 `mke2fs -d` 出镜像；镜像与设备根里全部 s 位消失，属组清成 root:root（`/etc/shadow` 变 `640 0:0`、
   `/var/mail` 变 `2775 0:0`、`/var/lib/greetd` 变 `0:0` 等）。
4. 连带损失：`libgstreamer1.0-0.postinst` 设的 `gst-ptp-helper` file caps 被 `chown` 清掉；
   `linux-sysctl-defaults` 未装导致非 root `ping` 本来就缺 `net.ipv4.ping_group_range`（顺手补 drop-in）。

## 2. 修复落点

| 面 | 改动 | 判据/读数 |
|---|---|---|
| 设备（live） | 按 tar 基线脚本修 38 项（POSIX sh，`scp /tmp` 后 `sh`）；补 gst-ptp-helper cap；写 `/etc/sysctl.d/99-elden-ping.conf` | `find / -xdev -perm /6000 -type f` = **19**（含 pkexec）；`sudo -n id` = uid=0；`ping` rc=0；`systemctl --failed` = 0 |
| 构建脚本 | `scripts/denial-rootfs-build.sh`：新增 `chown_keep_bits()`（快照 s 位模式 + `getcap`，chown 后恢复）；`do_build`/`do_fixown` 不再全树 chown，只把 overlay 带进来的 uid/gid 1000 改回 root:root；`do_postinstall` 落 ping sysctl drop-in；`do_image` 加属性门（sudo/su/passwd/…/shadow/mail 共 20 项模式+属主/属组，失败即 FATAL） | `bash -n` 通过；镜像按同一清单复核 20/20 |
| 根构建 | `rootfs/debian/build-rootfs.sh`：rsync overlay 行补 `--chown=root:root`（注释本来就要求，原实现漏了） | `bash -n` 通过 |
| 镜像 artifact | `out/denial-rootfs/rootfs-denial-trixie-20261218.ext4.img`（sha **`5d7af0fc617ddaed…`**）与 `out/denial-rootfs/rootfs-denial-trixie-20261218.sparse.img`（sha **`c4f3299244282b1f…`**）用 debugfs 按 tar 基线写 inode mode/uid/gid + 加 sysctl drop-in | debugfs 复核：sudo 04755/0:0、chage 02755/0:42、ssh-agent 02755/0:104、dbus helper 04754/0:997、shadow 0640/0:42、mail 02775/0:8、sysctl.conf 0644 |

## 3. 未做 / 注意

1. **主机 `/opt/elden/denial-rootfs` 树仍需 root 修**：本会话非交互 sudo 被拦，无法改 root 所有的树；
   `out/` 镜像已修补，但下次 `scripts/denial-rootfs-build.sh image` 会命中新加属性门而 FATAL（预期，不再静默出坏镜像）。
   修复入口（已备）：`sudo bash /tmp/fix-host-denial-rootfs.sh`（同样的 37 项 + cap + sysctl + man 属主），
   或重跑 `sudo bash scripts/denial-rootfs-build.sh all`（完整重建）。
2. 镜像内未写 `security.capability`（`gst-ptp-helper` 的 cap；debugfs 设 xattr 未做）——
   若从旧镜像重刷，GStreamer PTP helper 暂不带 cap（设备 live 已带）；`ping` 走 sysctl drop-in 不受影响。
3. 设备上的 `pkexec`（镜像/主机树没有，后续 postinstall 装的）live 已是 4755，已纳入恢复清单。
