# limbus `/system/etc/hosts` 内容面判死（第五十轮 lane C，2026-12-08）

> **性质：只读取证。零写盘（设备侧全程未写任何文件）、未 launch、未重启 cell、未触碰 `MDX5T…`（P40pro 他人机）。**
> 整笔持锁 `scripts/device-lock.sh -w 600`（三次独立取证窗口，每次均在锁内）；`adb` 未使用（cell 未运行，无从 `-s 10.177.0.2:5555`）。
> 收口 r49 表 #19 的最后缺口（`reports/limbus-appsealing-static-r49-20261208.md` #19 =「缺内容比对，未否证」）。

---

## ① 结论（先给）

**`/system/etc/hosts` 在 cell 镜像里是 AOSP 原版，未改。r49 #19 的「Payment Bypass 位」就该面判否证：该行的可达性从「须重建 image / 未否证」降为「已阴性」。**
⇒ 按同报告 ⑤-1 的推翻条件原文：**「若 hosts 与镜像逐字节相同 ⇒ 该位排除，`Root_Detection` 的候选面进一步收缩到『密文载荷 + environ 类』」**——本轮正是该推翻条件的成立证据，`Root_Detection` 只剩 #9（environ，须重建 image）与密文载荷两个不可静态达的面。

## ② 用了哪条路径（现场现态决定）

- **cell 未运行**（`ssh` 后 `ps -eo comm | grep -cx droidloom-supervisor` = **0**），路径 ① 不可走。
- 走**路径 ②（image 只读解包）+ 路径 ③（与 AOSP 原版内容对照）**：
  1. 镜像现态定位：`/usr/lib/droidloom/images/images/{system,system_ext,product}.img`（959066112 B 等；droidloom-image release **61**，`/usr/share/droidloom/package.json` `"release": 61`）。
  2. **设备侧零写盘的第一次尝试**：`debugfs -R "cat /etc/hosts" system.img` → 判定 `system.img contains a erofs file system`（debugfs 不适用，只读失败，原始输出 = `out/limbus-hosts-r50-20261208/device-debugfs.txt`）。设备侧无 7z/erofs 工具（`command -v` 全 no，仅 python3）。
  3. 改在**主机侧**解包：`scp`（锁内）把 system.img 只读拉到主机（23 s），主机 `erofsfuse system.img mnt`（erofs-utils 1.9.1，只读挂载）→ `mnt/system/etc/hosts` 存在 → `sha256sum` + `wc -lc` + 内容副本落 `out/…/hosts-from-image.txt` → **`fusermount -u mnt` 卸载**（卸载证据 = 卸载后 `ls mnt` 报空/目录删除成功，见 manifest）。
  4. `cell.json` 现值核对：live cell json（`/root/droidloom-celljson-20261206T063930Z.json`）与 `/usr/share/droidloom/cell-template.json` 里 `grep hosts` 均 **0 命中**（51 条 `android_file_overrides` 无 hosts）；`/usr/lib/droidloom/runtime/` 下 `find -name hosts` 0 命中 ⇒ 运行期也不会被 runtime 侧覆盖。

## ③ 读数（判据 C-①）

| 侧 | sha256 | 行数 | 字节数 |
|---|---|---|---|
| **镜像侧** `system.img::/system/etc/hosts`（即 cell 运行值，无任何 override 路径） | `425c3e713d5b`…（全 `425c3e713d5bae19b031bc8639c20c6a23e311a54647ba1824cbf45969a11ff4`） | **2** | **56** |
| **AOSP 原版**（system/core/rootdir/etc/hosts 的内容，两行标准 localhost 条目） | 与上**逐字节相同** | 2 | 56 |

**逐字节差异 = 0 行（diff 为空）**；内容全文（`xxd` 见 `out/…/manifest.txt` 同目录）：

```
127.0.0.1       localhost
::1             ip6-localhost
```

（这正是 AOSP 上游 hosts 的原文，56 B；无任何域名劫持/Payment 网关行。）镜像文件指纹：主机复算 sha256 = `7f55209f19dcad75f68e86322484b6c63a389d2b9e6a911ecec4515113644327`（959066112 B）。

## ④ 零写盘 / 未 launch 声明与清理证据（判据 C-②③）

- **设备侧零写盘**：设备上执行过的命令全集 = `ls / md5sum / debugfs(只读 open 失败) / find / command -v / ps / grep / pacman 无`；无 `>`、无 `tee`、无 scp 上行；文件传输方向仅 设备→主机。因 erofs 路线走主机解包，设备上**连 /tmp 临时文件都没落**。
- **未 launch / 未重启**：supervisor 进程数 0（取证前后两次确认），无任何 `droidloomctl`/`droidloomd` 调用；无 `pm clear`/重装/改文件。
- **未写 image**：system.img 仅被 scp 读出与 `erofsfuse` 只读挂载；image 的 959 MB 主机副本核对完 sha 后**已删除**（省盘，sha 已记录），out/ 只留 56 B hosts 副本与原始输出。
- **挂载/卸载证据**：`erofsfuse system.img mnt`（日志行 `erofs: system.img mounted on mnt with offset 0`，在 `device-debugfs.txt` 与本轮命令记录）→ 读数 → `fusermount -u mnt` 成功、`mnt` 目录已删（`ls` 不复存在）。
- **设备纪律**：全部外部命令套 `timeout -k`；三次取证均在 `scripts/device-lock.sh` 锁内（每次输出首行 `[lock] acquired`）。

## ⑤ 对 r49 台账的回写建议（给 L0）

- 表 #19：可判词 **未否证 → 已阴性**（判据 = 本文件 §③ 逐字节 diff = 0 + 无 override 路径）；「须重建 image」计数 3 → 2（#9、#23）。
- 运行期 `open/fopen` 25 次读 hosts 的语义不变（读的是这两行原版内容），与 Payment Bypass 判定无关的「内容脏」假设排除；若 2.35.1 仍置位，只能来自密文载荷内部状态（与静态面无矛盾）。

## ⑥ 局限（诚实口径）

- 严格说取的是「镜像值 + 无 override ⇒ 运行值」的推理，而不是运行中的 cell 现值（cell 未运行；为对齐「零 launch」红线不起它）。若未来 cell 在跑时可顺手 `adb shell sha256sum /system/etc/hosts` 做一次 30 秒的运行值复核（与本报告互为对照）。
- `system_ext.img`/`product.img` 未逐一扫 hosts 重复项（AOSP 布局 hosts 只在 system；且 25 次 open 的路径是 `/system/etc/hosts`）。
