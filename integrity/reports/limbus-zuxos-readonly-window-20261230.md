# Limbus/ZUXOS 只读窗口：app Seccomp/proc status + /system/etc/seccomp_policy + /odm precompiled policy + APK sha — 2026-12-30

- 任务：taskboard `t-20261230-63a8e7`（`[device] ZUXOS 下一只读窗口`），前置 `t-20261230-ba9e9f`（host-prep 报告 `integrity/reports/limbus-zuxos-readonly-window-host-prep-20261230.md` + `integrity/scripts/zuxos-readonly-pull.sh` sha256 `6bf28c292aa225a6923665d4b63f10df32bc339819de1126aa58542a6161e42c` 未改）。
- 设备：TB322FC/elden，ZUXOS a 槽 adb 序列号 `HA2EXB0E`（所有设备命令均 `-s HA2EXB0E`）；窗口前/后 Linux `_b`；P40（`MDX5T20730009849`）仅出现在 `adb devices -l` label 记录里，未发任何命令；未碰 cell/vivo。
- 窗口时间：`2026-12-30T11:28:27Z`–`11:32:35Z`（持 `device/scripts/device-lock.sh` 锁，holder pid 495782）。
- 边界：全部遵守——slot a 零写（仅 `exec-out` 读 / `ls` / `getprop` + 一次 app launch 与 force-stop）；**不写不读不删 `.sealing_reports`**；不碰 GPT/boot/固件/运行时配置；不 commit/push/stage；新证据落新目录，未覆盖 h0 目录。
- 证据根：`integrity/evidence/zuxos-readonly-20261230/`（`raw/`、`logs/`、`pull/`、`status/`、`restore/`、`scripts/`、`host-sepolicy-verify.txt`、`final-state.txt`）。

---

## 0. 结论（数字先行）

1. **只读窗口执行完成（单窗，已回 Linux `_b`）**：`slot-switch a` rc=0（`_a` + ZUXOS fingerprint + `sys.boot_completed=1`）→ 一次 Limbus launch（`am start` rc=0，12.04 s 后主进程 **pid 6512**、子进程 6535）→ `zuxos-readonly-pull.sh pull --package com.ProjectMoon.LimbusCompany` rc=0 → `slot-switch b` 已回 Linux `_b`（`slot_switch_b_rc=1` 为已知 `slot-attr.py` 缺 `partlun.py` 误判，`qbootctl -c=_b`、`-n b` successful、who 在线）→ 屏态 blank PASS → 锁 free。
2. **manifest：18 行 = 17 ok + 1 error**（9 字段齐全、状态枚举合法；`ok` 行 artifact 全部存在；非 `ok` 行 artifact 均 `-`；`artifacts/` 无 `cat:`/`Permission denied` 错误文本）。
   - `/odm/etc/selinux/precompiled_sepolicy` = **ok**，bytes=expected=**1,372,733**，sha256 `5027ac0684b1894378049a8d8e6aed2ed497990d79b2cde691631c770a293880`；
   - 3 个 `/odm/etc/selinux/precompiled_sepolicy.*_sepolicy_and_mapping.sha256` = **ok**（各 65 B）；`/system/etc/selinux/plat_sepolicy_and_mapping.sha256` = **ok**（65 B）；`/system/etc/selinux/plat_sepolicy.cil` = **ok**（2,339,518 B，sha `3eb752b1…b960` 与 h0 拉取件**逐字节相同**）；
   - `/system/etc/seccomp_policy` 目录 = **ok**（`files=7`），7 个文件逐项 **ok**；
   - APK 3 项（base + `split_UnityDataAssetPack` + `split_config.arm64_v8a`）全部 **ok** 且真 sha256；
   - `/proc/6512/status` = **error**（`size_mismatch expected=0 got=1111`）——**脚本 procfs 缺陷**（远端 `stat -c %s /proc/<pid>/status` 返回 0，脚本要求字节数==expected），非设备拒绝；完整 1111 B status 已读到并落 `pull/logs/proc__6512__status.rejected.txt`，其中 **`Seccomp: 2`、`Seccomp_filters: 1`**（见 §4，ERRATA）。
3. **host 侧 `/odm` 预编译策略核对（H1 loaded 二进制面）= PASS（已实证与 CIL 源码一致）**：用非 root 本地解包的 setools 4.6.0（`apt-get download` + `dpkg-deb -x`，未安装系统包）解析 Policy Version 30 策略：
   - `untrusted_app ∈ netdomain`（`seinfo -a netdomain -x` 命中）；
   - `allow untrusted_app untrusted_app:netlink_route_socket { append connect create getattr getopt lock nlmsg_read read setattr setopt shutdown write }` — 含 `create`/`write`/`nlmsg_read`，无 `nlmsg_write`；
   - `--dontaudit -s untrusted_app -c netlink_route_socket` 与 `-s netdomain` 均 0 行。
   - 与 h0 CIL 源码面（`plat_sepolicy.cil:818/:23554`）一致；`/sys/fs/selinux/policy` 运行期直读仍受 root 门（**未证实**运行期同一性）。
4. **app Seccomp（C3 证据）**：ZUXOS Limbus 主进程 pid 6512 `Seccomp: 2`（FILTER）、`Seccomp_filters: 1`，与 cell 侧 Limbus status 同值（`Seccomp: 2` / `Seccomp_filters: 1`）；`/system/etc/seccomp_policy/` 只有 7 个系统文件（code_coverage×2、crash_dump×2、gppservice、mediacodec、mediaextractor），其中仅 `gppservice.policy` 有一条 `socket: arg0 == AF_UNIX`，**无 AF_NETLINK 放行**（app 的 seccomp filter 内容本身不可读，**未证实**其 syscall 列表；C3 未解）。
5. **APK 同一性数据已取（ZUXOS）**：`base.apk` 34,559,864 B `27ebaf490ddf2a7f3b68744afbdbc957ae698d208d12a170787b1947d6a439df`；`split_UnityDataAssetPack.apk` 1,450,719,451 B `36bb68e0b6a80bb063e2fd5454c23339c230319492a7a711dd4d9ba62d84114c`；`split_config.arm64_v8a.apk` 70,592,496 B `a37db6006e3055071b39c6ae8f503bca43651d4d8fbc4f2f838b6662837d4c18`。cell 侧同项 APK sha 尚无证据（**未证实**，需 cell 侧另窗）。
6. **收尾硬断言全过**：锁 free；Linux `_b` 在线（who、`qbootctl -c=_b`、`-n b/a` 均 successful、boot_id `d89290a3-d9b2-42d1-85f5-d5fa69eb7610`）；屏态 `drm_dpms=Off bl_power=4 fb_blank=4` PASS；Android `/data/local/tmp/zuxos-*`=0，Linux `/tmp/zuxos*`/`/tmp/droidloom-*`=0（窗口前 15 项陈旧遗留已清理并记录）；未 commit/push。

---

## 1. 窗口时间线（`logs/00-state.txt` + `logs/*.log`）

| UTC | 事件 | 结果 |
|---|---|---|
| 11:28:27 | 取 `device-lock`（`DEVICE_LOCK_HELD=1`） | acquired，holder pid 495782 |
| 11:28:27–28 | 01 preflight（Linux `_b`，只读） | who 在线 Linux `_b`，`qbootctl -c=_b`，`-n b` successful，`-n a` successful；adb 仅见 P40 label；`/tmp/zuxos*`+`/tmp/droidloom-*` 既存 15 项（历史遗留，见 §6） |
| 11:28:28–11:29:5x | 02 `slot-switch.sh a --reboot` | rc=0；adb HA2EXB0E 上线 ~21 s；`current-slot: a` |
| 11:29:57 | 03 身份/状态（`raw/zuxos-identity.txt`） | `slot_suffix=_a`，`boot_completed=1`（iters=1），fingerprint `Lenovo/TB322FC_PRC/TB322FC:16/BQ2A.250610.001-BP2A.250605.031.A3/ZUXOS_1.5.10.259_260611_PRC:user/release-keys`，sdk 36，model TB322FC，boot_id `6d5863a3-8c14-450b-a5ef-a58c70ec71dd`，uname `6.6.118-android15-8-g350f378eb496-ab14943902-4k`，`getenforce=Enforcing`，`enforce=1`，shell uid=2000，`su: inaccessible or not found` |
| 11:30:06 | 03b 目录只读 ls（`raw/zuxos-dirs-ls.txt`） | `/odm/etc/selinux`: precompiled_sepolicy 1372733 + 3×65 B sha 文件；`/system/etc/selinux`: plat_sepolicy.cil 2339518 + plat_sepolicy_and_mapping.sha256 65 B 等；`/system/etc/seccomp_policy`: 7 个普通文件；`/data/local/tmp/zuxos-*`=0 |
| 11:30:06 | 04 一次 Limbus launch | component `com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity`，`am start` rc=0；12.04 s 后 `ps -A`：pid **6512**（主）、6535（子） |
| 11:30:18–11:31:26 | 05 `zuxos-readonly-pull.sh pull --out pull --package …` | rc=0，ok=17，non_ok=1 |
| 11:31:26 | 05b 补采 `status --out status --pid 6512`（因 pull 中 proc_status 非 ok/denied 且 app 仍存活） | 同样 error（同一 procfs expected=0 缺陷） |
| 11:31:2x | 06 `am force-stop com.ProjectMoon.LimbusCompany`；Android tmp 检查 | `tmp_android_remaining=0` |
| 11:32:0x–11:32:29 | 08 `slot-switch.sh b --reboot` | rc=1（已知 `slot-attr.py` 缺 `partlun.py`）；Linux ssh 上线 ~29 s |
| 11:32:32–33 | 09 postcheck（Linux `_b`，只读） | who 在线 Linux `_b`；boot_id `d89290a3-d9b2-42d1-85f5-d5fa69eb7610`；`qbootctl -c=_b`、`-n b`/`-n a` 均 successful；adb 仅 P40 label |
| 11:32:33–35 | 10 `fixture-screen-teardown.sh --mode blank` | `screen_teardown=PASS`：`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`、`actual_brightness=1024` |
| 11:32:35 | 11 final-state | 写完 `final-state.txt`；driver 退出后 `device-lock --status` = **free** |

---

## 2. manifest 核查（`pull/manifest.tsv`）

自检（host python3）：header 9 字段；行数 18（17 ok + 1 error）；无字段数异常；`ok` 行 artifact 全部存在（13 个 `artifacts/` 文件 + `seccomp_policy.ls.txt` + `apk-sha256.txt`）；non-ok 行 artifact 恒 `-`；`artifacts/` 错误文本命中 0。

| 项 | status | bytes / expected | sha256 / 内容 |
|---|---|---|---|
| `/odm/etc/selinux/precompiled_sepolicy` | **ok** | 1372733 / 1372733 | `5027ac0684b1894378049a8d8e6aed2ed497990d79b2cde691631c770a293880` |
| `/odm/etc/selinux/precompiled_sepolicy.plat_sepolicy_and_mapping.sha256` | **ok** | 65 / 65 | 文件内容 `4ad0bdeeb8b7ca1216e5d652eefee1191a7a9abf3aec32652899f69a391b3fbb` |
| `/odm/etc/selinux/precompiled_sepolicy.product_sepolicy_and_mapping.sha256` | **ok** | 65 / 65 | 内容 `4daf729c2506dbae84d923922fd8923382fc92458df2ff1e8b06d428a460d6c5` |
| `/odm/etc/selinux/precompiled_sepolicy.system_ext_sepolicy_and_mapping.sha256` | **ok** | 65 / 65 | 内容 `486cdaa64a65b3b8997432f476679a1bd4408dec41e981147b45026fe88a717f` |
| `/system/etc/selinux/plat_sepolicy_and_mapping.sha256` | **ok** | 65 / 65 | 内容 `4ad0bdeeb8b7ca1216e5d652eefee1191a7a9abf3aec32652899f69a391b3fbb`（= odm plat 侧文件内容） |
| `/system/etc/selinux/plat_sepolicy.cil` | **ok** | 2339518 / 2339518 | `3eb752b1540f0371dd1b50a68814552e9f43fe1fce2e146216b7effe6957b960`（与 h0 件同） |
| `/system/etc/seccomp_policy`（目录） | **ok** | files=7 | `seccomp_policy.ls.txt` 7 行，与 manifest 逐文件行一致 |
| 7 个 seccomp_policy 文件 | **ok** ×7 | 68/70/559/600/1473/1281/1280 均等于 expected | 见 manifest / artifacts |
| `base.apk` | **ok** | 34559864 / 34559864 | `27ebaf490ddf2a7f3b68744afbdbc957ae698d208d12a170787b1947d6a439df` |
| `split_UnityDataAssetPack.apk` | **ok** | 1450719451 / 1450719451 | `36bb68e0b6a80bb063e2fd5454c23339c230319492a7a711dd4d9ba62d84114c` |
| `split_config.arm64_v8a.apk` | **ok** | 70592496 / 70592496 | `a37db6006e3055071b39c6ae8f503bca43651d4d8fbc4f2f838b6662837d4c18` |
| `/proc/6512/status` | **error**（ERRATA） | 1111 / 0 | —（原始内容在 `pull/logs/proc__6512__status.rejected.txt`） |

`run-meta.txt`：serial=`HA2EXB0E`、package=`com.ProjectMoon.LimbusCompany`、`pid_candidates=6512 6535`、`pid_selected=6512`；`apk-sha256.txt` 3 条真 sha 行；`status/manifest-status.tsv` 1 行同 error。

---

## 3. host 侧 `/odm` 预编译策略核对（`host-sepolicy-verify.txt`）

- host 仍无 `sepolicy-analyze`/`sesearch`/`seinfo`/`secilc`/`checkpolicy`；**未 sudo 安装系统包**，改用 `apt-get download setools python3-setools` + `dpkg-deb -x` 到 `/tmp/zxpol-tools`（用完删除），PYTHONPATH 跑 host Python 3.14.4 + setools 4.6.0（host `libsepol.so.2` 可解析 Policy Version 30）。
- 结果：Policy Version 30（MLS），Types 3306 / Attributes 379 / Allow 71963 / Dontaudit 2139 / Booleans 0；
  - `seinfo -a netdomain -x <POL> | grep -w untrusted_app` → 命中 `untrusted_app`；
  - `sesearch -A -s untrusted_app -t untrusted_app -c netlink_route_socket <POL>` → `allow untrusted_app untrusted_app:netlink_route_socket { append connect create getattr getopt lock nlmsg_read read setattr setopt shutdown write };`；
  - `-p create,write,nlmsg_read` 同规则命中；无 `nlmsg_write`；
  - `--dontaudit -s untrusted_app -c netlink_route_socket` 0 行；`-s netdomain` 0 行。
- ERRATA：备料报告 §2.2 写 `sesearch -D`，setools 4.6 中 `-D` 是 `--default`（报错）；实际用 `--dontaudit`。
- 判读：**磁盘预编译策略（H1 loaded 二进制面）与 CIL 源码面一致 = PASS**；`/sys/fs/selinux/policy` 运行期直读仍 root 门（**未证实**运行期同一性）；运行期 app netlink 探针结果仍**未证实**（无 root/不能 uprobe）。

---

## 4. Seccomp / proc status / seccomp_policy / APK

- **proc status（ERRATA）**：脚本远端 probe 用 `stat -c %s /proc/<pid>/status` 得到 0（procfs 动态文件），`pull_item` 因此判 `size_mismatch expected=0 got=1111` → status=error、artifact=`-`；但 1111 B 完整 status 已抓到 `pull/logs/proc__6512__status.rejected.txt`，host 抽取行（`raw/proc-status-seccomp-extracted.txt`）：`Name: n.LimbusCompany`、`Pid: 6512`、`Uid/Gid: 10263`、`TracerPid: 0`、**`Seccomp: 2`**、**`Seccomp_filters: 1`**。因任务要求单窗且「脚本失败不重试改写、保留 logs 与 manifest」，**未改脚本、未二次上机重跑**；manifest 保留 error 原样，不伪造 ok。下一版脚本修法建议：procfs 路径（`/proc/` 前缀）忽略 expected=size 校验或改 `wc -c` / 不校验 size。
- **seccomp_policy 7 文件**：无 app 专用 policy；`gppservice.policy` 有 `socket: arg0 == AF_UNIX`；`mediacodec`/`mediaextractor` 仅 @include crash_dump/code_coverage；其余无 socket 行；**无 AF_NETLINK**。app 实际 filter 程序内容需 root（**未证实**）⇒ C3 未解。
- **APK sha**：3 项均 ok（见 §2）；用于补「同 app」前提的 ZUXOS 一侧；cell 侧 APK sha 仍缺（**未证实**）。
- 与 cell 对照：cell 侧 Limbus status（`integrity/evidence/droidloom-e1e2-20261228-device/device-results/baseline-pre-e1/app/2338241-1000/status`）同为 `Seccomp: 2` / `Seccomp_filters: 1`；cell 侧 `/system/etc/seccomp_policy` 与 APK sha 无既有证据（不在本窗设备范围，**未证实**）。

---

## 5. 收尾硬断言（逐条）

1. **持锁**：整窗 `DEVICE_LOCK_HELD=1`（device-lock holder pid 495782），收尾 `device-lock.sh --status` = **free**。
2. **slot a 零写**：只读命令（`getprop`/`ls`/`cat` 经脚本 probe+exec-out/`ps`/`uptime`/`getenforce`）；只一次 `am start` + 退出 `am force-stop`；无 push、无 `/data/local/tmp` 落文件（0）；无分区/GPT/boot/固件/props 写；**未读/写/删 `.sealing_reports`**（App 自身行为不属本窗操作）。
3. **改前备份**：无设备写操作 ⇒ 不涉及。
4. **回 Linux `_b`**：postcheck who 在线（Linux）`_b`；boot_id `d89290a3-d9b2-42d1-85f5-d5fa69eb7610`；uname `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；`qbootctl -c=_b`、`-n b`/`-n a` 均 successful；`slot_switch_b_rc=1` 系已知 partlun 误判。
5. **屏态 blank**：`restore/screen-teardown-zuxos-readonly.txt`：`drm_dpms=Off bl_power=4 fb_blank=4`，`screen_teardown=PASS`。
6. **`/tmp` 0 残留**：Android `/data/local/tmp/zuxos-*`=0；Linux `/tmp/zuxos*`+`/tmp/droidloom-*`=**0**（窗口前既存 15 项陈旧遗留——12-25 `zuxos-readonly.txt`、12-26..28 `droidloom-74-*`/`droidloom-android-init`/`droidloom-selftest.log`、12-30 05:13Z `droidloom-74-e8f*{,-build,-target,...}`，无进程 cwd/fd 占用，已清；`/tmp/fixture-*` 2 项为工具自带夹具，单列不算）；本窗 `zxpol-tools` 临时解包已删。
7. **原件不覆盖**：新目录 `integrity/evidence/zuxos-readonly-20261230/`；未动 `zuxos-cil-h0-20261230/`、既有报告、脚本（脚本 sha 未变）。
8. **manifest 自证**：字段/枚举/artifact 规则实证通过（§2）；`final-state.txt` 记 ok/non_ok 计数。
9. **零外发/零 git**：未 commit/push/stage、未外发消息。

---

## 6. 未证实 / 仍人工门与 ERRATA

- **未解**：C3（ZUXOS app seccomp filter 实际 syscall 规则不可读，仅证 `Seccomp:2`/`filters:1` 与系统 policy 目录内容）；ZUXOS 不报 20063 的机制。
- **未证实**：运行期实际 loaded policy 与 `/odm` 文件同一性（`/sys/fs/selinux/policy` 仍 root 门）；cell 侧 `/system/etc/seccomp_policy` 与 APK sha 对照；`cfg+628/629`、`.sealing_reports` 读（仍 root 人工门）；运行期 netlink 探针结果。
- **ERRATA**：
  1. `zuxos-readonly-pull.sh` procfs status 误判 `error`（`expected_bytes=0` 来自 procfs `stat -c %s`）；原始 1111 B 内容已保留在 `pull/logs/proc__6512__status.rejected.txt`，派生片段 `raw/proc-status-seccomp-extracted.txt`；manifest 未改写。
  2. 备料报告 §2.2 的 `sesearch -D` 在 setools 4.6 应为 `--dontaudit`。
  3. 窗口前 Linux `/tmp` 有 15 项跨任务陈旧遗留（非本窗产生）已清理；`/tmp/fixture-*` 2 项工具自带保留。

---

## 7. 证据索引

- `integrity/evidence/zuxos-readonly-20261230/final-state.txt`（终态总账）
- `raw/zuxos-identity.txt`、`raw/zuxos-state.txt`、`raw/zuxos-dirs-ls.txt`、`raw/launch-meta.txt`、`raw/am-start.txt`、`raw/launch-after.txt`、`raw/proc-status-seccomp-extracted.txt`
- `pull/manifest.tsv`、`pull/run-meta.txt`、`pull/apk-sha256.txt`、`pull/seccomp_policy.ls.txt`、`pull/artifacts/`（13 文件）、`pull/logs/`（含 `proc__6512__status.rejected.txt`）
- `status/manifest-status.tsv`、`status/run-meta.txt`
- `host-sepolicy-verify.txt`（setools 4.6.0 非 root 核对记录）
- `logs/00-state.txt`、`logs/01-preflight.log`、`logs/02-slot-switch-a.log`、`logs/03-zuxos-verify.log`、`logs/03b-dirs-ls.log`、`logs/04-launch.log`、`logs/05-pull.log`、`logs/05b-status.log`、`logs/08-slot-switch-b.log`、`logs/09-postcheck.log`、`logs/10-screen-teardown.log`、`logs/11-who-final.log`
- `restore/screen-teardown-zuxos-readonly.txt`
- `scripts/{preflight.sh,run-window.sh,postcheck.sh}`
- 前置：`integrity/reports/limbus-zuxos-readonly-window-host-prep-20261230.md`、`integrity/scripts/zuxos-readonly-pull.sh`（sha256 `6bf28c292aa225a6923665d4b63f10df32bc339819de1126aa58542a6161e42c`）
