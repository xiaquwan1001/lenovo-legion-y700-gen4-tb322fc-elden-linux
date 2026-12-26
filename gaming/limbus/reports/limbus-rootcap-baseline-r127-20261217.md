# LIMBUS-ROOTCAP 主机侧基线/预备（r127 lane E，2026-12-17）

> 性质：**纯主机侧基线复核 + 备料**（零设备动作：未 ssh / adb / fastboot / qdl / device-lock / launch / 重启；外部命令套 `timeout -k 5`）。
> 上位：`TASKS/next/T57.md`（r108–r121 段 / U1–U6 / 推翻条件）、`reports/limbus-rootcap-plan-20261215.md`、`reports/limbus-rootcap-kit-20261215.md`、`reports/limbus-rootcap-host-r121-20261217.md`、`reports/limbus-appsealing-static-r49-20261208.md`、`gaming/archive/2026-12-21-decisions/limbus-verdict-r69-20261209.md`、`reports/limbus-intel-r96-20261213.md`。
> 写面（白名单）：`out/limbus-rootcap-r127-20261217/**`、`patches-userland/limbus-rootcap-r127-20261217/**`（新）、本报告、`reports/artifacts/r127/LIMBUS-ROOTCAP-BASELINE/**`。
> **未写** `scripts/limbus-rootcap/**`、`TASKS/**`、`INDEX.md`、`PITFALLS/**`、`versions/**`、`AGENTS.md`；未 git commit/push。
> 证据分级：**[实测-本轮]**（本轮主机命令/解包/自测，原始日志 `out/limbus-rootcap-r127-20261217/logs/`）/ **[既有实证]**（本仓已判词）/ **[需上机]**（待 root 目标上线后采）。

---

## 0. 结论（一行）

**主机自检全绿（r109 套件 6/6 脚本 89/89 PASS、r121 设备包 4/4、runblocks 5/5、新 U3/U4/U5 分类器 22/22 含坏值必红）；stock 259 真值补齐（default.prop / system+vendor build.prop / recovery.fstab / libc sha+7 偏移 / libbinder sha / init.rc，均从仓内官方 ROM 与 r121 recovery 拉取件只读解出）；U3/U4/U5 判读矩阵与 R0–R4/runblock/裁定总表落盘；本 lane 零设备，U3/U4/U5 的运行期采样仍需 root Android 目标上线后按 `u345-sample-blocks.sh` 执行。**

---

## 1. 主机自检与校验数字表（①，[实测-本轮]）

| 项 | 命令 | 结果 | 原始日志 |
|---|---|---|---|
| r109 套件全量自测 | `sh scripts/limbus-rootcap/run-selftests.sh out/limbus-rootcap-r127-20261217/logs` | **OVERALL PASS**，6/6 脚本，**89/89 PASS / 0 FAIL**（ftrace 19 + mem-dump 17 + r1-readonly 18 + parse-trace 16 + diff-props 12 + scan-strings 7） | `out/limbus-rootcap-r127-20261217/logs/r127-selftest-run.log`、`selftest-summary.tsv`、`*.selftest.log` |
| r121 设备脚本自测 | `sh patches-userland/limbus-rootcap-r121-20261217/device-{preflight,window-sampler}.sh --self-test` | **14/14 PASS** + **21/21 PASS** = 35/35 | `logs/r121-device-scripts-selftest.log` |
| r109 设备包校验 | `( cd patches-userland/limbus-rootcap-20261215 && sha256sum -c SHA256SUMS )` | **20/20 OK** rc=0 | `logs/package-sha-and-syntax.log` |
| r121 设备包校验 | `( cd patches-userland/limbus-rootcap-r121-20261217 && sha256sum -c SHA256SUMS )` | **4/4 OK** rc=0 | 同上 |
| r121 runblocks 语法 | `for f in out/limbus-rootcap-r121-20261217/runblocks/*.sh; do bash -n "$f"; done` | **5/5 OK**（r0-deploy/r1/r2/r3/r4） | 同上 |
| 新分类器（本 lane） | `python3 patches-userland/limbus-rootcap-r127-20261217/host-u345-classify.py --self-test` | **22/22 PASS**（含 11 项坏值必红：空/畸形/缺文件 → RED rc=2） | `logs/u345-classify.selftest.log` |
| 新包/采样块语法 | `sha256sum -c` + `bash -n u345-sample-blocks.sh` | 新包 2/2 OK；采样块 bash -n OK | `logs/r127-diffs-and-syntax.log` |
| stock libc 偏移独立重算 | `fetch-stock-libc-offsets.sh --workdir /tmp/limbus-r127-stock --out-tsv …/stock-259-libc-offsets.tsv --out-spec …/probes-stock-r127.spec` | rc=0；libc sha `62aaee6b…c970` 与 r121 一致；7 偏移与 r121 逐值一致（tsv/spec 仅 provenance 行不同） | `logs/stock-rom-extract.log`、`logs/r127-diffs-and-syntax.log` |

---

## 2. stock 259 基线真值表（②，[实测-本轮] 主机只读解出；完整表 `out/limbus-rootcap-r127-20261217/stock-259-baseline-facts.tsv`）

| # | 件 | 真值 | 来源 / sha256 |
|---|---|---|---|
| S01 | `default.prop`（recovery 视角，31408 B） | `ro.product.model/device/name=TB322FC`；`ro.build.display.id=TB322FC_S200001_2606110623_260611_PRC`；`ro.build.fingerprint=Lenovo/TB322FC_PRC/TB322FC:15/…/ZUXOS_1.5.10.259_260611_PRC:user/release-keys`；`ro.secure=1` `ro.debuggable=0` `ro.adb.secure=1` `ro.treble.enabled=true` `ro.build.ab_update=true` | `backup/android-aslot-root-r121-20261217/post-a-recovery/pull/_default.prop` `62208f81…f010c` |
| S02 | `system/build.prop`（350 行） | `ro.build.display.id=TB322FC_CN_OPEN_USER_Q00041.1_W_ZUXOS_1.5.10.259_ST_260611`（**含 `ZUXOS_1.5.10.259` ⇒ RUNBOOK G0.5 谓词成立**）；`ro.build.flavor=qssi_64-user`；`type=user` `tags=release-keys`；`ro.secure=1` `ro.debuggable=0`；无 `ro.build.fingerprint` 行（init 派生） | 官方 ROM `super→system_a→/system/build.prop`；副件 `out/…/stock-dumps/system-build.prop` `94990531…ecda0` |
| S03 | `vendor/build.prop`（327 行） | `ro.vendor.build.fingerprint=Lenovo/TB322FC_PRC/TB322FC:16/…/ZUXOS_1.5.10.259_260611_PRC:user/release-keys`；`ro.build.ab_update=true` | 官方 ROM `vendor_a→/build.prop`；副件 `out/…/stock-dumps/vendor-build.prop` `7e8f3ea6…fdf66` |
| S04 | bionic `libc.so` | 1 226 152 B，BuildID `85a16771…`；7 偏移 `find 0x8cf20 / get 0x8cf6c / read_callback 0x8cf50 / read 0x8cf34 / foreach 0x8d01c / find_nth 0x8d008 / serial 0x8cfc4` | sha `62aaee6b74567fcb6c9e604bc3ef5f8b287f15b91fde33a3cbd8a1060a47c970`；`stock-259-libc-offsets.tsv`、`probes-stock-r127.spec` |
| S05 | `libbinder.so`（`/system/lib64`） | 772 424 B；品牌串命中 `DROIDLOOM_CELL=0 droidloom=0 u:r:droidloom_unconfined=0 kernelsu=0 magisk=0` | sha `3b2fb3da9932ad0c30550a9cb747be99ce25692fde5d7aae475e6a2f49f7e696`（`/tmp/limbus-r127-stock/dump/system-libbinder.so`，可删/可重取） |
| S06 | `system/etc/init/hw/init.rc` | 59 422 B；`droidloom/kernelsu/magisk` 命中 0 | sha `82e4c103…062e1` |
| S07 | `recovery.fstab`（4150 B） | `metadata`/`userdata` f2fs（`fileencryption=ice,wrappedkey,checkpoint=fs`）；system/system_ext/product/vendor/odm logical+avb+slotselect；by-name label 驱动、无大小依赖 | `…/pull2/_etc_recovery.fstab` `f3372489…4bec6` |
| S08 | recovery `selinux/enforce` | `1` | `…/pull2/_sys_fs_selinux_enforce` `6b86b273…75b4b`（recovery 态；userspace 值需上机） |
| S09 | recovery `/proc/mounts` | 17 行，仅 rootfs/tmpfs/functionfs，**无 `/system` `/data` `/metadata`** | `…/pull2/_proc_mounts` `ba2a0622…2c470` |
| S10–S13 | **需 root 目标上线后采** | 运行期全量 `getprop`（`ro.boot.slot_suffix`/`ro.boot.veritymode` 等）；app `/proc/self/environ`（U3）；app `/proc/self/mountstats`（U5）；root 目标 `/proc/modules`+`/proc/kallsyms`+`/sys/module`（U4） | 采样命令见 `out/limbus-rootcap-r127-20261217/u345-sample-blocks.sh`（G0/U4/U3U5）；判据见 §3 |

> 注：S01 是 recovery ramdisk 拉取值（r121 lane B），不等于 Android userspace `getprop`；S02/S03 是官方 ROM 静态真值。三者互证：`ro.product.model/device=TB322FC` 一致，`ro.build.display.id` 两口径不同（recovery 版无 ZUXOS 串、system 版有）⇒ G0.5 必须以 **system build.prop/运行期 `getprop`** 为准。

---

## 3. U3 / U4 / U5 单变量判读表（③，详表 `out/limbus-rootcap-r127-20261217/u345-baseline-matrix.tsv`）

| 面 | 现态（r127） | 怎么采（root 目标上线后 / 只读） | 分类器判定 | 阳性预期 | 阴性对照 | 命中则推翻 T57 哪条 |
|---|---|---|---|---|---|---|
| **U3** `/proc/self/environ` | **未测**（cell 从未采 app environ；r49 静态 `.so` `environ` 明文 0；外证 strace 读到 `/proc/self/environ`，两边留）；stock 真值：default.prop/build.prop/libc/libbinder 品牌串全 0 | R4 同窗：`device-window-sampler.sh --run` → `snapshot/environ`（或 `u345-sample-blocks.sh U3U5`）→ `host-u345-classify.py u3-environ` | `entries/token_hit_entries/ld_preload_values/cell_env_keys/verdict` | stock 目标预期 **CLEAN**（无 `DROIDLOOM_CELL`/`LD_PRELOAD=*droidloom*`/su 类 env）；单变量 R5e（注一个 env）若 `Root_Detection` 0→1 则命中 | 空/非 KEY=VALUE/缺文件 → **RED rc=2**（22/22 自测）；R5e 撤销回 0 且基线仍 kill | 推翻 **T57 第四十轮收口（🟢 无可行过法）** 与 **r49 表行 #9「environ 须重建 image」**（单变量命中 ⇒ 降级为 droidloom 环境修，档 A） |
| **U4** `/proc/modules`+`kallsyms`+`/sys/module` | cell **已关闭**（r108/r116：modules 52 行、kallsyms 320577–320578 行、地址全零、`/sys/module` ENOENT、品牌 token 全 0）；stock root 目标**未采**；stock 真值：libc/libbinder/build.prop/init.rc 品牌 0 | **零写、免 launch**：`u345-sample-blocks.sh U4`（shell+su 的 `/proc/modules`、`su -c cat /proc/kallsyms`、`su -c ls /sys/module`）→ `host-u345-classify.py u4-kernel` | `modules_lines/addr_zero/token_hits`、`kallsyms_lines/addr_zero/token_hits`、`sysmodule_entries/token_hits/verdict`；**勿裸 grep `rust`**（trust 污染，`PITFALLS` 记录） | root 目标（KSU-Next+SUSFS）预期 **HIT**（kernelsu/sukisu/susfs 模块或符号名）；若该目标上 limbus 亦被 kill，则构成内核名可见面阳性关联（非单变量因果） | cell 侧 CLEAN 复现；空/畸形 modules/kallsyms → **RED**；R5f 只读对照两目标 | 推翻把 T57「内核串面全阴性」（只测 `CONFIG_LOCALVERSION`）外推为「无内核名面」；确认 root 隐藏是 root 目标前置而非 droidloom 修 |
| **U5** `/proc/self/mountstats` 内容 | **未测**（R1 只洗 `mounts` 文本 92→31 仍杀；r24 kprobe 见判定线程读 mountstats；r49 行 #8 记「架构性不可达」） | R4 同窗 `snapshot/mountstats` → `host-u345-classify.py u5-mountstats`；单变量 R5c = 只改一处 mount source/device 字段（`mounts` 文本不变） | `device_headers/token_hits/verdict` | stock 目标预期 **CLEAN**；cell 若 device/mount 含 droidloom/elden token → **HIT**；R5c 单变量翻 1 ⇒ 命中 | 空/无 `device … mounted on …` 行 → **RED**；R1 历史（mounts 文本切片仍 kill）作对照；改无关项仍 kill | 推翻 **T57 r1（2026-11-30）「mounts 文本被排除」** 若被外推为「mounts 家族结案」；也推翻 **r49 行 #8「架构性不可达」**（若命中 ⇒ 环境侧 mount-source 可改） |

---

## 4. 检测点 / runblock 总表（④，详表 `out/limbus-rootcap-r127-20261217/rootcap-run-master.tsv`）

时间线（[既有实证]）：判定 **+47–132 ms**（r108 语料 `hackingDetectedTimeFromLaunch` 36–89 ms）；判定线程 +~0.10 s 起读；**内存 dump 窗 +0.2…+2.8 s**；`signal(14)+alarm` 杀在 **+3.1–3.9 s**；完整 `.hkr` 落盘 ~+60 s。

| 序 | 步骤 | 手段/面 | runblock / 命令 | 前置门 | 判据 / 阴性对照 | 回滚/清理 | 需裁定 |
|---|---|---|---|---|---|---|---|
| 0 | T0 时间锚 | — | 只读参考 | — | 用 +0.2…+2.8 s 窗、+60 s 落盘 | — | 否 |
| 1 | **G0** 身份闸 | R0 身份 | `r0-deploy.sh` step 0 | device-lock + serial 自动认领（仅 TB322FC；vivo/P40 永不传 adb） | `model=TB322FC` ∧ `slot_suffix=_a`（不符 rc=4）；`veritymode=disabled` WARN；`display.id` 含 `ZUXOS_1.5.10.259`（S02 真值） | 无（只读） | 否 |
| 2 | **R0** 部署+自测 | 设备包 | `r0-deploy.sh` | G0 过 | 4 个设备 `--self-test` 全 rc=0（19/17/14/21） | 收尾删 `/tmp/limbus-rootcap` | 否 |
| 3 | **R1** 只读基线 | M7 + 只读 20+16 条 | `r1.sh` | `su -c id`=uid0；tracefs 3 文件在位；`libc sha==62aaee6b…`；`buffer_size_kb≤65536` | su uid0、getenforce、模块栈、limbus 是否已装；BLOCKED rc=3 / su 失败即停 | 无（零 launch） | KSU 授权点屏（人，非新决策） |
| 4 | **U1/U2/U6** 复跑 | M7 只读 | 并入 R1/R4 | `.sealing_reports` 只读（app 有 inotify watch，**永不写/删**） | r108/r116 cell 值已关闭（466 件无明文；139 包严格命中 0；90 status 非零 TracerPid=0）；root 目标上重采 | 只读 copy out | 否 |
| 5 | **U4** 只读 | U4 内核面 | `u345-sample-blocks.sh U4` → `host-u345-classify.py u4-kernel` | R1 过 | CLEAN（stock）/HIT（预期 KSU/SUSFS） | 无 | 否 |
| 6 | **R2** limbus 基线 | 无单变量 B1 | `r2.sh` | APK 在位（否则 rc=3；`INSTALL_APK=1` 用仓内 base `32cbf497…` + split `ce2c8ca3…`）；`resolve-activity` 可解析 | **PASS** = Kill=0 ∧ 存活>60 s ∧ 新 `.hkr Root_Detection=0`；**FAIL** = 被 kill 或 `Root_Detection=1`（如实记录，NeoZygisk #110 提示 KSU 可能被检出） | 若我方装的 APK → `adb uninstall`；`.sealing_reports` 不动 | **INSTALL_APK=1 用哪份 APK → 父确认** |
| 7 | **R3** ftrace 读取集 | M1 kprobe + M2 uprobe + sys_enter | `r3.sh` + `probes-stock-r127.spec`（与 r121 偏移一致） | `PREFLIGHT_OK`；`WRITE_PROBE_OK`（SELinux 写探针拒 → **停+回报，不自行 `setenforce 0`**）；`--cleanup`→`--plan/--place` | 环缓 2048 KiB/CPU（硬上限 4096，`PITFALLS #843`）；`verdict=OK` ∧ `in_window>0` ∧ `non_app>0`；`TRACE_CLEANED` + kprobe/uprobe 字节 0 + `tracing_on=0`；空 trace-rcap → RED | `device-ftrace-rootcap.sh --cleanup`；删 `/tmp/limbus-rootcap` | **SELinux 挡 tracefs 写 → 父裁定**（KSU sepolicy vs `setenforce 0` vs 弃面） |
| 8 | **R4** 内存 dump+sealing 枚举+U3/U5 | M4 非 ptrace `/proc/<pid>/mem` + M7 + U3/U5 | `r4.sh` + `device-window-sampler.sh --run` + `host-scan-memory-strings.py` + `host-u345-classify.py u3-environ/u5-mountstats` | `PREFLIGHT_OK`；`TracerPid=0`；`WINDOW_OK`（≤2.8 s） | sampler rc=0、WINDOW_OK、TracerPid=0、regions 非空（≤256 MiB）、u3/u5 verdict、明文报告问句、前后枚举只新增不删改；TracerPid≠0 → 样本作废 rc=5 | 只读 copy out；`rm -rf /tmp/limbus-rootcap`；**不 ptrace/gcore/Frida/LD_PRELOAD** | **SELinux 挡 `/proc/<pid>/mem` → 父裁定** |
| 9 | **R5a–R5f** 单变量注入 | props/mounts/mountstats/包名/environ/modules | 见 `reports/limbus-rootcap-plan-20261215.md` §4 | **必须已有 PASS-baseline**；逐项父/用户批准 | 注入 `Root_Detection` 0→1 ∧ Kill 出现 ∧ 存活变短；撤销回 0 | resetprop revert / `umount` / `adb uninstall` / reboot | **全部需父/用户批准** |
| 10 | **R6** droidloom 环境修 | 档 A 环境修 | T57 推翻条件 | 父/用户批准 + `resolve-activity` 前置 + 在役件可复现（`0f175d5c…`） | 三判据 + 阴性对照仍 kill | 逐字节 sha 回滚 | **需父/用户批准** |
| 11 | **R7** 未 root 对照 | B0 | 切 a 槽 stock 未 root 装 limbus launch | 父/用户批准 + 物理切槽（Linux b 不可用） | Kill=0 ∧ 存活>60 s | 切回 b（C1 放行） | **需父/用户批准** |
| 12 | **R8** KSU 刷入 | EDL/fastboot | `android-ksu-flash.sh --backup-only --apply` | 父/用户批准 + 写前备份 + `boot_a` UNBOOTABLE 检查 | `veritymode=disabled`、`verifiedbootstate=orange`、`su -c id=uid0` | `revert/*` + 切回 b，逐字节 sha 核 | **需父/用户批准**；r121 只到 recovery（H57/E2 wipe data 未决） |

---

## 5. 诚实边界

- **零设备**：本轮未调用 `ssh`/`adb`/`fastboot`/`qdl`/`device-ctl`/`device-lock`，未 launch、未刷写、未重启；未触碰任何设备。
- **未上机**：U3/U4/U5 的运行期采样未执行（root Android 目标仍未上线——r121 a 槽落在 recovery 且无 shell）；r127 的 U3/U4/U5 结论只是「基线真值 + 判读表 + 采样命令」，不是实测判词。
- **r108/r116 的 U1/U2/U4/U6 判词未改变**（本轮不重推、不改变）。
- **临时解包工作区**：`/tmp/limbus-r127-stock`（~42 GB）为官方 ROM 解包件，非仓内；`out/limbus-rootcap-r127-20261217/stock-dumps/` 只留 2 份小文本（build.prop 25 KB）；libbinder sha 由可复跑命令重取。本轮未在仓内重写大文件。
- **r121 文件只读**：`out/limbus-rootcap-r121-20261217/**` 仅被读取；r127 重新生成的 tsv/spec 只写入 r127 目录（与 r121 逐值一致，仅 provenance 行不同，见 `logs/r127-diffs-and-syntax.log`）。

## 6. 待裁清单（本 lane 不自行决定）

1. **R5a–R5f** 单变量注入（设备写）：须父/用户逐项批准，且先有 R2 PASS-baseline。
2. **R6** droidloom 环境修（T57 推翻条件）：须父/用户批准。
3. **R8** a 槽 KSU 刷写 / **R7** 纯 stock 对照：须父/用户批准；且 H57/E2（物理按键 wipe `/data`）仍开。
4. **SELinux 阻挡 tracefs 写或 `/proc/<pid>/mem` 读的处置**：KSU sepolicy vs `setenforce 0`（会改检测面）vs 弃面 —— 遇阻即停并回报。
5. **KSU Manager 授权 shell / 首启点屏**：需人在屏上点（非新决策）。
6. **R2 若未装 limbus 是否 `INSTALL_APK=1`**（仓内 base+split APK）。
7. SSOT 更新（`TASKS/next/T57.md`、`INDEX.md` 等）交父会话；本 lane 未写。

## 7. 复现（主机只读，零设备动作）

```sh
cd /home/xuqianhui/y700-elden
sh scripts/limbus-rootcap/run-selftests.sh out/limbus-rootcap-r127-20261217/logs      # 89/89 PASS
sh patches-userland/limbus-rootcap-r121-20261217/device-preflight.sh --self-test      # 14/14
sh patches-userland/limbus-rootcap-r121-20261217/device-window-sampler.sh --self-test # 21/21
python3 patches-userland/limbus-rootcap-r127-20261217/host-u345-classify.py --self-test  # 22/22
( cd patches-userland/limbus-rootcap-20261215 && sha256sum -c SHA256SUMS )            # 20/20 OK
( cd patches-userland/limbus-rootcap-r121-20261217 && sha256sum -c SHA256SUMS )       # 4/4 OK
( cd patches-userland/limbus-rootcap-r127-20261217 && sha256sum -c SHA256SUMS )       # 2/2 OK
for f in out/limbus-rootcap-r121-20261217/runblocks/*.sh; do bash -n "$f"; done       # 5/5 OK
bash -n out/limbus-rootcap-r127-20261217/u345-sample-blocks.sh                        # OK
# stock 真值重取（需 ~42 GB /tmp，~2 min）：
sh out/limbus-rootcap-r121-20261217/fetch-stock-libc-offsets.sh --workdir /tmp/limbus-r127-stock \
   --out-tsv out/limbus-rootcap-r127-20261217/stock-259-libc-offsets.tsv \
   --out-spec out/limbus-rootcap-r127-20261217/probes-stock-r127.spec
```

## 8. 产物索引

| 路径 | 内容 |
|---|---|
| `out/limbus-rootcap-r127-20261217/u345-baseline-matrix.tsv` | U3/U4/U5 单变量判读表（现态/怎么采/阳性预期/阴性对照/推翻哪条/裁定） |
| `out/limbus-rootcap-r127-20261217/rootcap-run-master.tsv` | G0+R0–R8 检测点/runblock/门/回滚/裁定总表 |
| `out/limbus-rootcap-r127-20261217/stock-259-baseline-facts.tsv` | stock 259 真值表（S01–S13） |
| `out/limbus-rootcap-r127-20261217/stock-259-libc-offsets.tsv` / `probes-stock-r127.spec` | 独立重算的 libc 偏移/spec（与 r121 逐值一致） |
| `out/limbus-rootcap-r127-20261217/stock-dumps/{system,vendor}-build.prop` | 官方 ROM 解出的 build.prop 副件 |
| `out/limbus-rootcap-r127-20261217/u345-sample-blocks.sh` | U3/U4/U5/G0 采样命令块（未执行；bash -n OK） |
| `out/limbus-rootcap-r127-20261217/logs/` | 本轮全部原始日志 |
| `patches-userland/limbus-rootcap-r127-20261217/` | `host-u345-classify.py`（--self-test 22/22）+ `README.md` + `SHA256SUMS` |
| `reports/artifacts/r127/LIMBUS-ROOTCAP-BASELINE/` | 回执 + 关键件/日志副本 |
