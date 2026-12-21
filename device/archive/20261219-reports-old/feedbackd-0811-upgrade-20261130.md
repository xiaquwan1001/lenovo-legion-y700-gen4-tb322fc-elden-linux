# 设备 feedbackd 0.8.2 → 0.8.11 升级：删掉我们的 aw86927 udev workaround（2026-11-30，设备写操作）

> 触发 = D18 上游化评估（`archive/20261219-reports-old/d18-upstream-eval-20261130.md`）的结论：Debian sid `feedbackd 0.8.11-1`
> 已自带 `ATTRS{name}=="aw86927-haptics"`，我们那条 `/etc/udev/rules.d/99-elden-haptics.rules` 是 trixie 0.8.2 的 workaround。

## §0 一页结论

| 项 | 改前 | 改后（实测） |
|---|---|---|
| 包版本 | `feedbackd 0.8.2-1` + `feedbackd-common 0.8.2-1`（trixie） | **`0.8.11-1` + `0.8.11-1`**（sid 件，本地装） |
| 上游规则 | `/usr/lib/udev/rules.d/90-feedbackd.rules`（1702 B，**aw86927 = 0**） | `/usr/lib/udev/rules.d/72-feedbackd.rules`（**5103 B，aw86927 = 1**） |
| 本机规则 | `/etc/udev/rules.d/99-elden-haptics.rules`（在役） | **已移除**（备份在 `/root/feedbackd-backup-20261130/`） |
| `udevadm info event2` | 靠本机规则给 `FEEDBACKD_TYPE=vibra` | **由包内规则给**：`FEEDBACKD_TYPE=vibra` + `TAGS=:uaccess:`（event3 同样） |
| feedbackd 持有设备 | 2 个 event fd | 仍持有 `/dev/input/event2` + `event3`（`ls -l /proc/<pid>/fd`） |
| 触发链 | `ffrumble event2 …`（需手填相对名） | `ffrumble /dev/input/event2 200 0x8000` → `rumble ON id=0`；`fbcli -E button-pressed` 无报错 |

**结论：升级成功，本机 workaround 已可退役**。依赖面干净（`apt-get -s install` 只升级这两件，0 卸载、0 新装）。

## §1 执行与判据

```bash
# 0) 主机下载三个件（trixie 回滚件 + sid 升级件）
curl -O https://deb.debian.org/debian/pool/main/f/feedbackd/feedbackd_0.8.11-1_arm64.deb
curl -O https://deb.debian.org/debian/pool/main/f/feedbackd/feedbackd-common_0.8.11-1_all.deb
curl -O https://deb.debian.org/debian/pool/main/f/feedbackd/feedbackd_0.8.2-1_arm64.deb        # 回滚
curl -O https://deb.debian.org/debian/pool/main/f/feedbackd/feedbackd-common_0.8.2-1_all.deb    # 回滚
# 1) 依赖模拟（必须 0 卸载）
apt-get -s -q install ./feedbackd_0.8.11-1_arm64.deb ./feedbackd-common_0.8.11-1_all.deb
#   ⇒ 升级 2 / 新装 0 / 卸载 0
# 2) 备份
mkdir -p /root/feedbackd-backup-20261130 && cp /tmp/feedbackd*0.8.2-1*.deb /root/feedbackd-backup-20261130/
cp -a /etc/udev/rules.d/99-elden-haptics.rules /root/feedbackd-backup-20261130/
# 3) 安装
apt-get -q -y install ./feedbackd_0.8.11-1_arm64.deb ./feedbackd-common_0.8.11-1_all.deb
# 4) 移走本机规则并重触发，验证「包内规则自己够用」
mv /etc/udev/rules.d/99-elden-haptics.rules /root/feedbackd-backup-20261130/99-elden-haptics.rules.moved
udevadm control --reload-rules && udevadm trigger --subsystem-match=input
udevadm info /sys/class/input/event2 | grep FEEDBACKD_TYPE    # ⇒ FEEDBACKD_TYPE=vibra
```

回滚（一条命令，件已备份）：
```bash
apt-get -q -y install /root/feedbackd-backup-20261130/feedbackd_0.8.2-1_arm64.deb \
  /root/feedbackd-backup-20261130/feedbackd-common_0.8.2-1_all.deb
cp -a /root/feedbackd-backup-20261130/99-elden-haptics.rules.moved /etc/udev/rules.d/99-elden-haptics.rules
udevadm control --reload-rules && udevadm trigger --subsystem-match=input
```

## §2 仓内同步（已做）

- `scripts/deploy-haptic-sound.sh` §1：先在设备上 `grep -qs aw86927-haptics /usr/lib/udev/rules.d/72-feedbackd.rules`，
  命中则 **SKIP 本机规则并 `rm -f` 旧件**（判据看包内文件内容，不看版本号字符串），随后照旧 `check_rule`。
  `--check` 实跑仍全绿（`rule OK: event2 FEEDBACKD_TYPE=vibra` / `uaccess`；`feedbackd` 持有 event2/3）。
- `PITFALLS #791` 附录更新为「workaround 已退役（2026-11-30）」并给出删除判据。

## §3 诚实边界

- 装的是 **sid 件进 trixie 系统**：`apt-cache policy` 里它显示为 `local-deb`，不会自动升级；trixie 以后若发
  `0.8.2-2` 也不会覆盖（版本更低）。代价 = **不走 trixie-security 通道**，属已知取舍（0.8.11 本身含 sid 的修复）。
- 只验到「规则生效 + feedbackd 持有设备 + `ffrumble`/`fbcli` 无报错」；**手感**（震动强度/按键音）仍需真人（已延后项）。
- `feedbackd-common` 与 `feedbackd` 必须**成对**升（`feedbackd` 依赖 `feedbackd-common (>= 0.8.11-1)`）。
