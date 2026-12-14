# extra/ — 仓库新增的文件（设备上**不存在**，或只以内联形式存在）

规则：`files/` 是设备副本（逐字、sha 比对、禁止手改）；`extra/` 是我们从内联 initd / local.d
里**剥离**出来的独立脚本，以及为「换 init」新增的包装。`verify.sh` 对 extra 只做
「路径与 exec 对应、语法可解析」检查，不与设备比对。

**单源硬线（2026-12-14 T135 余项 ③）**：同一个 `dst` 只允许有一个源 —— 要么在 `files/`（MANIFEST 行），
要么在 `extra/`；两处都有即 `verify.sh` A2 段 FAIL。那 5 件从内联件剥离的脚本（`elden-powerlog-mark.sh`、
`pstore-catch.sh`、`elden-bt-alias.sh`、`elden-bootlog.sh`、`gunyah-modprobe.sh`）已在 MANIFEST 里作为
期望路径登记，`files/` 有逐字副本且与这里当时的旧副本**逐字相同** ⇒ 本目录里的副本已删，单源 = `files/`
（部署也从那里取）。详见 `TASKS/next/T135.md` §「还没做的」③。

| 文件 | 来源 | 为什么剥离 |
|---|---|---|
| `usr/local/bin/elden-app-uninstall` | 2026-11-30 新增（设备上无） | phosh 应用网格长按菜单的「卸载」在没有 gnome-software 的镜像上无法工作：本脚本把 desktop id → dpkg 包名（保护名单 + 移除条数阈值 + zenity 确认 + `sudo -n apt-get remove`），由 `patches-userland/phosh-appmenu-20261130/` 的 phosh 补丁调用 |
| `etc/tmpfiles.d/hexagonrpc.conf` | 2026-11-27 新增（设备上无） | `hexagonrpcd -O` 的 overlay 目录必须在服务启动前存在且对 `fastrpc` 可写，否则写侧**静默关闭**（`reports/hexagonrpcd-overlay-hexagonfs-20261127.md` §3） |
| `usr/local/sbin/elden-crash-rotate.sh` · `elden-abl-dump.sh` · `usr/local/bin/{elden-voice-input,elden-kbd-settings,elden-vosk-bridge}` · `usr/lib/systemd/{system/elden-crash-rotate.timer,user/elden-vosk-bridge.service}` · `usr/share/applications/*.desktop` | 2026-11~12 新增（设备上无） | 部署入口在 `scripts/deploy-desktop-shell.sh`（本目录是它们的唯一源；设备上落位后若被 sync 采回 `files/`，按上一条单源规则二选一，不得两存） |

## 已知缺口（本目录暂不能补的）

- **`/usr/local/bin/ffrumble` 无源**：仓库里只有 `scripts/elden-hapticd.c`（bridge daemon）与
  `/usr/local/bin/vibrate`（调用 ffrumble 的封装），ffrumble 本体源码从未入库。
  取证价值明确（`reports/motor-haptics-vk127-20261017.md` 用它做阳性对照：`ffrumble /dev/input/event2 900 0xffff`）。
  补齐有两条路：① 从设备反推参数后重写成 ~60 行 EV_FF 客户端（推荐，行为已知且简单）；
  ② 若主机还有构建残留（`out/`、旧 `/tmp`）则回收 source。**未做，先登记在 `sources.tsv` 的 missing 行。**
- `waydroid-sensord` / `waydroid-sensord-udp`：源码在 `patches-userland/waydroid-sensord-udp/`，
  但构建依赖 gbinder/glibutil 开发包，`sources.tsv` 里给的是「在设备/debootstrap 环境内 make」，
  宿主交叉编译 recipe 未写。
