# 设备 apt 升级已执行（A 档「安全优先」推荐方案，2026-11-29 晚，父代理）

> 用户裁决：**允许 apt 升级，按推荐做**。推荐档 = A（先补 `trixie-updates` + `trixie-security` 两行，再 `apt upgrade`）。
> 可行性评估底稿 = `archive/20261219-reports-old/apt-upgrade-feasibility-20261129.md`（含三档与六类交叉风险）。

## 0. 结果（先数字）
| 项 | 读数 |
|---|---|
| `apt-get -y upgrade` | **RC=0**，`升级了 116 个软件包，新安装了 0 个，要卸载 0 个，0 未升级` |
| 复跑 dry-run | `Inst` **0**、`Remv` **0** ⇒ 已无残留可升 |
| 包状态 | `^ii` 1659 → **1657**，差额 **恰好** = `phosh` + `phosh-common` 因**本轮新加 hold** 从 `ii` 转 `hi`（`comm` 比对确认无一包消失） |
| 自编件 | `libgallium-26.1.6-1~bpo13+1.so` sha `f01a463e…`、`libvulkan_freedreno.so` `a723c69b…` **升级前后一致**（divert 3 处仍在） |
| 内核 | `uname -r` 升级前后同为 `7.3.6-…-ga6726a2def8f`（vk199 未受影响） |
| hold 清单 | 8 项：`libgl1-mesa-dri libgmobile0 mesa-libgallium mesa-vulkan-drivers phoc phosh phosh-common phosh-osk-stub` |
| 大跳落点 | `libwebkit2gtk-4.1-0` / `libjavascriptcoregtk-4.1-0` **2.54.3-1~deb13u1**；`openssl` **3.5.9-1~deb13u1**；`libc6` **2.41-12+deb13u5**（同 ABI）；`gnome-settings-daemon` 仍为本地 **49.1-0elden1**（未被冲） |
| 功能判据（升级后现查） | `phoc`=1 / `phosh`=2、`grim` **516 126 B**、cell `Android is ready` + `adb 10.177.0.2` 在线、`systemctl --failed` **0**、`iio-sensor-proxy` active、声卡 **2**、`card0-DSI-1` **connected** |

## 1. 执行步骤（可复跑）
1. 预检（只读、lists 重定向到 `/tmp`）：`Inst 113 / Remv 0`；阴性判据 = 无 `Remv phoc|phosh|phosh-osk-stub|libgmobile0|mesa*`、无 `Inst linux-image*`。
2. 快照 → `/root/apt-pre-upgrade-20261129-201821/`：`hold.txt`、`dpkg-l.txt`、`divert.txt`、`sources.md5`、`sources.list.bak`、`mesa-pre.sha`、`kernel.txt`、`pkgcount.txt`。
3. `/etc/apt/sources.list` 追加两行（**原文件已备份**）：
   `deb https://mirrors.ustc.edu.cn/debian trixie-updates main contrib non-free`
   `deb https://mirrors.ustc.edu.cn/debian-security trixie-security main contrib non-free`
4. `apt-get update`（`packages.mozilla.org` 不可达 → W 级，走旧索引；不影响 Debian 包）。
5. `apt-mark hold phosh phosh-common`（评估报告的建议项：phosh 此前只靠本地版本号顶住，不是 hold）。
6. `DEBIAN_FRONTEND=noninteractive apt-get -y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold upgrade`。
7. 全程在 `scripts/device-lock.sh` 里跑（与其它设备 lane 串行）。

## 2. 回滚口径（若需）
- 逐包：`apt-get install --allow-downgrades <pkg>=<旧版本>`，旧 deb 取自 `/var/cache/apt/archives`（**执行前未 autoclean**；升级前计数在 `archives-count.txt`）。
- 配置：`/etc/apt/sources.list` 有 `sources.list.bak`；把两行删掉 + `apt-get update` 即回旧索引。
- 自编件不受影响（divert + hold），若确要回发行版件：`mv *.dpkg-dist` 回原位 + `dpkg-divert --remove`。
- 无整机快照（根 = ext4），最坏兜底仍是整机镜像。

## 3. 遗留（未做，非阻塞）
- `apt autoremove` 现在会删 **5** 个包（升级后残留的旧依赖）；本轮**未执行**，等一次无事窗口再单独跑并复核。
- `packages.mozilla.org` 不可达（外部网络面），Firefox 走该源的话本轮不会更新。
- 未做全量人工回归（仅脚本判据）；`webkit2gtk 2.52.6→2.54.3` 建议下次有人用浏览器时顺手目视一次。

## 4. 升级的真实副作用（当场发现并处理）
- **`wireless-regdb` 2026.09.03-1~deb13u1** 在本次 116 包里被升 —— 它替换了设备上 4 个我们记账的固件文件：
  `/lib/firmware/regulatory.db{,-debian,-upstream}`、`regulatory.db.p7s{,-debian,-upstream}`。
  check-doctor §36「设备固件台账漂移」当场变红（4 条 sha 不一致），**这是门的正确行为**，不是升级坏了。
- 处置 = **重定基**（不是回滚）：`versions/firmware-manifest.tsv` 四行更新为新 sha（`regulatory.db*` = `7e236cae…`/6348 B、
  `.p7s-debian` = `a9917847…`/1118 B、`.p7s-upstream` = `50332f0d…`/1085 B），note 注明来源包与 `-debian`/`-upstream` 现同内容
  （`/etc/alternatives/regulatory.db` → `-debian`）。重跑 doctor §36 = 绿。
- 教训（值得记住）：**apt 升级会动 `dpkg -S` 之外的"手工拷贝"名字**（`-debian`/`-upstream` 后缀是项目自造的并列副本），
  所以「apt 只碰包管文件」这个假设对本机固件目录不成立；升级后必跑 §36。
