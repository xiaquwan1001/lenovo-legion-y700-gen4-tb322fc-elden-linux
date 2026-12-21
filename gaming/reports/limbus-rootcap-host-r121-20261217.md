# LIMBUS-ROOTCAP-HOST：Limbus root 捕获套件主机侧对齐与 R1–R4 执行预备（r121 lane C，2026-12-17）

> 性质：**主机侧对齐 + 备料**（本 lane **零设备动作**：未 ssh / 未 adb / 未 fastboot / 未 qdl / 未 launch / 未重启 / 未改任何设备文件）。
> 上位：`.pi/plans/2026-12-17-r121.md` lane C、`reports/limbus-rootcap-plan-20261215.md`（r108）、`reports/limbus-rootcap-kit-20261215.md`（r109）、`out/limbus-rootcap/experiment-matrix.tsv`。
> 写面（白名单）：`out/limbus-rootcap-r121-20261217/**`、`patches-userland/limbus-rootcap-r121-20261217/**`（新）、本报告、
> `reports/artifacts/limbus-r121-host-20261217/**`、`reports/artifacts/r121/LIMBUS-ROOTCAP-HOST/receipt.md`。
> **未改**：`TASKS/**`、`versions/**`、`INDEX.md`、`scripts/limbus-rootcap/**`（只读）、既有 `reports/limbus-*`、`patches-userland/limbus-rootcap-20261215/**`（只读）；未 git commit/push。
> 证据分级：**[实测-本轮]**（主机命令/解包/自测，日志在 `out/limbus-rootcap-r121-20261217/logs/`）/
> **[既有实证]**（本仓已判词，不重推）/ **[设计-待上机]**（须在 B lane 把 a 槽 root 目标带上线后取证）。

---

## 0. 结论（先看 8 行）

1. **r109 套件主机自测重跑 = 6/6 脚本、89/89 PASS（0 FAIL）**：`ftrace-rootcap` 19、`mem-dump` 17、`r1-readonly` 18、`parse-trace` 16、`diff-props` 12、`scan-strings` 7（每脚本含坏值必红 NEG）。r109 设备包 `SHA256SUMS` 20/20 OK；`scripts/` 与 `patches/` 两个设备脚本逐字节相同；r121 新设备包 4/4 OK。[实测-本轮]
2. **stock 6.6.118 GKI 的 bionic libc.so 符号偏移 = 已实测拿到（不编数字）**[实测-本轮]：从仓内官方 ROM `backup/official-rom-15.10.259/super_{3,4,6,7}.img.zst`（4 段 sha256 全部对上 `COMPRESS-MANIFEST.tsv`）→ 组装 super（8 段，base-lba 90504）→ 解 `system_a` → `/system/apex/com.android.runtime.apex` → `apex_payload.img` → `/lib64/bionic/libc.so`
   **sha256 `62aaee6b74567fcb6c9e604bc3ef5f8b287f15b91fde33a3cbd8a1060a47c970`、1 226 152 B、BuildID `85a1677149dd58c9bc79f641cb77adea`**；
   7 个 `__system_property_*` 入口偏移（PT_LOAD 2，`file_off==st_value`）：`find 0x8cf20 / get 0x8cf6c / read_callback 0x8cf50 / read 0x8cf34 / foreach 0x8d01c / find_nth 0x8d008 / serial 0x8cfc4`。**与 droidloom 那版（`0x9e230/0x9e290`，libc sha `ca50882f…`）不同 ⇒ 不可混用**（r109 的警告成立）。已脚本化 `out/limbus-rootcap-r121-20261217/fetch-stock-libc-offsets.sh`（含 `--from-libc` 重算模式），生成 `probes-stock-r121.spec` 并通过离线 `--plan` 校验。
3. **R1–R4 执行单落地**：`out/limbus-rootcap-r121-20261217/RUNBOOK.md`（每 R 的 gate / 命令清单 / 判据 / 阴性对照 / 清理 / 回滚 / 不做边界 / 需裁定项）+ 可执行命令块 `out/limbus-rootcap-r121-20261217/runblocks/r{0-deploy,1,2,3,4}.sh`（`bash -n` 全 OK）。
4. **设备侧补两个新脚本（POSIX sh，放 `patches-userland/limbus-rootcap-r121-20261217/`）**：
   - `device-preflight.sh`（R3/R4 只读前置门 + `--probe-write` 探 SELinux 写 tracefs）：host `--self-test` **14/14 PASS**；
   - `device-window-sampler.sh`（R4 设备侧**窗内**采样 `--run`；另有 `--family-tids`（R3）/`--wait-death`（R2））：host `--self-test` **21/21 PASS**。
   合计 35 项新检查，全含坏值必红/反回归（无 ptrace/gcore/Frida、不碰 `.sealing_reports`）。[实测-本轮]
5. **r109 套件在「新 a 槽 root 目标」上的假设核对（12 条，详见 §4）**：**成立 4 条**（serial 自动认领 / 环缓 ≤2–4 MiB / 探针文件布局 / `host-r1-readonly` 无白名单）；
   **已修或已解 5 条**（bionic 偏移已有真数字、kprobe 参数位 `$arg1`→`$arg2`、`--app-match` 默认会漏、syscall trace 行格式不兼容、`pidof` 截断）；
   **需上机核 3 条**（`su` 路径/PATH 与 KSU 授权、`/sys/kernel/tracing` 挂载与 SELinux 可写、SELinux 对 `/proc/<pid>/mem` 的 ptrace 权限）——后两者列为本轮**新增机上门**，遇阻即停并回报父会话（不自行 `setenforce 0`）。
6. **判词（哪些 B 成功后可直跑）**：**R0/R1/R2/R3/R4 可直跑**（R2 若目标未装 limbus，默认停在 `APK_NOT_INSTALLED`，需 `INSTALL_APK=1` 或父会话确认用仓内 APK 件）；
   **R5a–R5f（单变量注入）、R6（droidloom 环境修）、R7/R8 需父/用户裁定**；SELinux 遇阻的处置（KSU sepolicy / `setenforce 0`）与 KSU 授权点屏列为需人项。
7. **仓内 APK 来源已定位**（化解 r109 开放项）：`out/limbus-howto-20261205/{base.apk,split.arm64_v8a.apk}`（split APK，sha `32cbf497…d22da` / `ce2c8ca3…f4f4e8aa`，与 `40-apk-sha.txt` 一致；cell 在役 `versionName 1.118.0`）；`r2.sh` 的 `INSTALL_APK=1` 路径先校 sha 再 `install-multiple -r`。[实测-本轮]
8. **零设备动作自证**：本轮未调用 `ssh`/`adb`/`fastboot`/`qdl`/`device-ctl`/`device-lock`，未 launch、未刷写；全部读写仅在主机（仓内白名单 + `/tmp` 临时解包工作区，收尾可删）。

---

## 1. 主机自测重跑 + SHA256SUMS（①）

| 项 | 命令 | 结果 |
|---|---|---|
| r109 套件全量自测 | `sh scripts/limbus-rootcap/run-selftests.sh out/limbus-rootcap-r121-20261217/logs` | `OVERALL PASS`；6/6 PASS；**89/89 检查项 PASS**（19+17+18+16+12+7），原始日志 `out/limbus-rootcap-r121-20261217/logs/*.selftest.log` |
| r109 设备包校验 | `( cd patches-userland/limbus-rootcap-20261215 && sha256sum -c SHA256SUMS )` | 20/20 OK（rc=0） |
| r109 双份一致性 | `diff -q scripts/limbus-rootcap/device-*.sh patches-userland/limbus-rootcap-20261215/` | 2/2 逐字节相同 |
| r121 新设备包校验 | `( cd patches-userland/limbus-rootcap-r121-20261217 && sha256sum -c SHA256SUMS )` | 4/4 OK（rc=0） |
| r121 新设备脚本自测 | `device-preflight.sh --self-test` / `device-window-sampler.sh --self-test` | **14/14 PASS** / **21/21 PASS** |

日志：`logs/r109-selftest-summary.txt`、`logs/r121-device-scripts-selftest.log`、`logs/package-sha-checks.log`。

---

## 2. stock 6.6.118 GKI bionic libc.so 符号偏移：获取步骤（已实测 + 脚本化）（②）

**来源（全部仓内，零设备）**：`backup/official-rom-15.10.259/` 的官方 `super` 8 分片 + `rawprogram_save_persist_unsparse0.xml`。

**流水线（`out/limbus-rootcap-r121-20261217/fetch-stock-libc-offsets.sh`，[实测-本轮] 全流程 1m45s）**

1. `zstd -d` `super_{3,4,6,7}.img.zst` → sha256 对比 `COMPRESS-MANIFEST.tsv`：**4/4 MATCH**（`super_3 9fa82c7f…`、`super_4 756f288d…`、`super_6 780e33b4…`、`super_7 9f3f4057…`）。
2. `python3 scripts/android-super.py assemble --xml … --label super --base-lba 90504` → `full-super.img` 15,607,586,816 B（8 段；`super_{1,2,5,8}` 直接软链，不复制）。
3. `python3 scripts/android-super.py extract … --partition system_a` → `system_a.img` 12,273,176,576 B（ext4）。
4. `debugfs -R "dump /system/apex/com.android.runtime.apex"` → `unzip apex_payload.img` → `debugfs -R "dump /lib64/bionic/libc.so"`。
5. `readelf -sW` + `readelf -lW`：取 `st_value` 并用 PT_LOAD 换算文件偏移（本件全部 `file_off == st_value`，均落在 PT_LOAD_2 `0x58000..0xea4f0`）。
6. 输出 `libc-symbol-offsets.tsv` + `probes-stock-r121.spec`；脚本末尾自动做离线 `--plan` 校验（`SPEC_VALIDATED plan_ok=1`，且不创建 TRACE_ROOT 路径）。

**偏移表（stock 259；`libc-symbol-offsets.tsv`）**

| 符号 | st_value | size | file_offset | 说明 |
|---|---|---|---|---|
| `__system_property_find` | `0x8cf20` | 20 | `0x8cf20` | r28 入口 1（`key=+0(%x0):string`） |
| `__system_property_get` | `0x8cf6c` | 24 | `0x8cf6c` | 入口 2（同上字段） |
| `__system_property_read_callback` | `0x8cf50` | 28 | `0x8cf50` | 入口 3（同上字段） |
| `__system_property_read` | `0x8cf34` | 28 | `0x8cf34` | 入口 4（无字段） |
| `__system_property_foreach` | `0x8d01c` | 24 | `0x8d01c` | 入口 5（无字段；T57 判据「foreach=0」用） |
| `__system_property_find_nth` | `0x8d008` | 20 | `0x8d008` | 入口 6（无字段） |
| `__system_property_serial` | `0x8cfc4` | 12 | `0x8cfc4` | 入口 7（无字段） |

> 注（r121 复核 P2 订正）：初版脚本对 readelf 的十进制 `Size` 误套 `h2d()`，导致 `size_bytes` 列写成 32/36/40/40/36/32/18；已改脚本为 `size = $3 + 0` 并重生成 tsv（真值 20/24/28/28/24/20/12）。`st_value`/`file_offset`（uprobe 实际用到的偏移）复核无变化。

**上机判据（不可省）**：`device-preflight.sh` 比对设备 `/apex/com.android.runtime/lib64/bionic/libc.so` 的 sha256 == `62aaee6b…c970`；
不符（例如 a 槽 super 与官方 259 不同）⇒ `adb pull` 该 libc 到主机 → `fetch-stock-libc-offsets.sh --from-libc <file>` 重算并重写 spec；**不得沿用旧偏移**。
对照（[既有实证]）droidloom cell libc：sha `ca50882f…`、1 362 528 B、偏移 `0x9e230/0x9e290/…` ⇒ 与 stock 259 完全不同（`logs/stock-259-identity.log`）。

---

## 3. R1–R4 RUNBOOK 与命令块（③）

- 执行单：`out/limbus-rootcap-r121-20261217/RUNBOOK.md`（§2 前置门 G0 / §3 R0 / §4 R1 / §5 R2 / §6 R3 / §7 R4 / §8 清理回滚 / §9 阴性对照 / §10 假设核对 / §11 七条「不做」 / §12 需裁定项 / §13 复现）。
- 命令块（可直接 `scripts/device-lock.sh -w 1800 bash -c "$(cat …)"`）：`runblocks/r0-deploy.sh`、`r1.sh`、`r2.sh`、`r3.sh`、`r4.sh`；全部 `bash -n` OK。
- 关键设计（与 r109 差异）：
  1. **R4 改设备侧窗内采样**：`device-window-sampler.sh --run` 在同一 `su` 调用内「等 pid → snapshot → dump-mem」，用 `/proc/uptime` 判 `WINDOW_OK`（≤2.8 s）/ `WINDOW_MISSED`(rc=4) / `SAMPLE_RED`(rc=5)。解决 r109 主机 2–3 次 adb 往返（每次 100–300 ms）可能错过活窗 + `pidof` 截断不可靠两个问题。
  2. **R3 前置门加 SELinux 写探针**：`device-preflight.sh --probe-write` 实写 `tracing_on=0`（`-w` 只看 DAC，不看 SELinux）；被拒 → 停、回报（不自行 `setenforce 0`）。
  3. **R2 存活观察改设备侧**：`--wait-death OUTFILE 85` 输出 `observed_s/survived_s/alive_at_end`；APK 在位闸 + `INSTALL_APK=1`（sha 钉死）。
  4. **R3 解析链修正**：先 `grep -E 'rcap_'` 过滤（`host-parse-trace.py` 的 `LINE_RE` 不认 `sys_openat(dfd: …)` 形状，会记 `malformed_rows` 把 verdict 打成 RED）；`--app-match 'com\.ProjectMoon|LimbusCompany|AppSealing'` + `--app-pid <tids>`（`--family-tids` 提供）。
  5. **每 R 都有清理/回滚**：R3 `--cleanup`（`TRACE_CLEANED` + 缓冲回 `16387` KiB/CPU）；`/tmp/limbus-rootcap` 删；R2 若我方新装 APK 则 `uninstall`；`.sealing_reports` 只读不写。

---

## 4. r109 套件在新 a 槽 root 目标上的假设核对（④；完整表见 RUNBOOK §10）

| # | 假设 | 结论 | 依据 |
|---|---|---|---|
| 1 | serial 自动认领（不按 SN 白名单） | **成立** | stock 解包：`model/device=TB322FC`、`name=TB322FC_PRC` ⇒ adb 行 `product:TB322FC_PRC model:TB322FC device:TB322FC`；`discover_serial` 子串谓词命中（`logs/serial-claim-check.log`）；只列 P40 时输出空 ⇒ `BLOCKED rc=3` |
| 2 | `su` 路径 = PATH 的 `su` | **需上机核** | 既有实证：2026-10-02 同机 a 槽 stock 259+KSU 曾 `adb shell su -c …` 成功（`archive/topics/ENV-PASS-2026-10-02.md:182`）；新风险 = KSU-Next v3.4.2 需 Manager 授权 shell/点屏；R1 现查 `which su`、`/data/adb/ksu/bin/{su,ksud}`、`/system/bin/su` |
| 3 | `/sys/kernel/tracing` 由 init 挂好且 root 可写 | **需上机核** | `device-preflight.sh`（目录 + 4 控制文件 + 3 个 syscall enable + `available_filter_functions` 符号）+ `--probe-write`（SELinux 写探针） |
| 4 | 环缓 ≤ 2–4 MiB（`PITFALLS #843`） | **成立（余量 128×）** | r109 默认 2048 KiB/**每 CPU**、硬上限 4096；`#843` 事故 = 单 CPU 256 MB、r24 跑完 = 64 MB/CPU；preflight 同时查 `buffer_size_kb`（每 CPU）与 `buffer_total_size_kb`（总量），超 65536 判 FAIL |
| 5 | bionic 偏移（r109 为空） | **已解（真数字）** | §2；上机门 = libc sha 比对 + `--from-libc` 重算 |
| 6 | kprobe 参数位 `+0($arg1)` | **有误 → 已修** | 6.6 `fs/open.c`：`do_sys_openat2(int dfd, const char __user *filename, …)`、`do_faccessat(int dfd, const char __user *filename, …)` ⇒ filename 是 `$arg2`；`vfs_statx(int dfd, struct filename *filename, …)` 是结构体指针 + 可能内联 ⇒ 注释备选 + `__arm64_sys_*`（`+8($arg1)`）备选 |
| 7 | `--app-match LimbusCompany` 默认 | **会漏 → 显式传** | stock 上 app comm 截成 15 字节 `com.ProjectMoon`；线程 comm 任意 ⇒ `--app-match` + `--app-pid` |
| 8 | trace 行格式（解析器只认 `event: args`） | **syscall 行不兼容 → 先过滤** | r24 实测 `sys_openat(dfd: …)` 无冒号；r3.sh 先 `grep rcap_`，syscall 行单独计数 |
| 9 | `pidof <全包名>` | **不可靠 → 换 /proc 扫描** | comm 截断；`device-window-sampler.sh` 扫描 `/proc/*/comm`（同 r24 poller） |
| 10 | APK 来源（r109 开放项） | **已定位仓内件** | `out/limbus-howto-20261205/{base.apk,split.arm64_v8a.apk}`，sha 与 `40-apk-sha.txt` 一致；`r2.sh` 钉 sha + `install-multiple -r` |
| 11 | R4 采样窗可达性 | **已改设备侧** | §3 差异 1 |
| 12 | SELinux 对 tracefs 写 / `/proc/<pid>/mem` 读 | **新增机上门（未取证）** | G3.2 `--probe-write`；R4 `mem-access-probe` + `SAMPLE_RED` → 停并回报 |

---

## 5. 判词：B 成功后可直跑 vs 需父/用户裁定（⑥）

**B 成功（a 槽 root 目标在线：`slot_suffix=_a` ∧ `model=TB322FC` ∧ `su -c id`=uid 0）后可直接执行**：
- R0（部署+自测+身份闸）、R1（只读基线）、R2（基线；APK 未装时默认停）、R3（两道门：`PREFLIGHT_OK` + `WRITE_PROBE_OK`）、R4（三道门：`PREFLIGHT_OK` + `TracerPid=0` + `WINDOW_OK`）。

**需父/用户裁定或人动手**：
1. R2 若目标未装 limbus：是否用仓内 APK 两 split 装（`INSTALL_APK=1`）；
2. R5a–R5f 单变量注入（`resetprop` 单键 / 单条 bind / mountstats / 装黑名单包 / environ / `/proc/modules` 只读对照）；
3. R6 droidloom 环境修（T57 推翻条件）；
4. KSU Manager 授权 shell / 首启点屏（人在屏上）；
5. **SELinux 挡住 tracefs 写或 `/proc/<pid>/mem` 读时的处置**（KSU sepolicy 规则 vs `setenforce 0`（改变检测面）vs 放弃该面）——遇阻即停，不自行试；
6. R7（纯 stock 未 root 对照）/ R8（再次刷写）；
7. SSOT 更新（`TASKS/next/T57.md`、`INDEX.md`、`reports/limbus-*` 重生成）交父会话。

---

## 6. 本轮发现/修正（都是主机可判的硬结论）

1. **r109 `probes-stock-template.spec` 的 kprobe 参数位错**：`do_sys_openat2`/`do_faccessat`/`vfs_statx` 全写 `path=+0($arg1)`，但 6.6 签名里 filename 是第 2 参数（`$arg1`=dfd）；r121 spec 改 `+0($arg2)` 并给备选（`vfs_statx` 的 `struct filename *`、`__arm64_sys_*` 的 `pt_regs+8`）。
2. **`host-parse-trace.py` 在 stock 上会漏 app**：默认 `--app-match LimbusCompany` vs stock comm `com.ProjectMoon`（15 字节截断）；且 app 线程 comm 任意 ⇒ 必须 `--app-pid <tids>`。脚本未改（白名单禁改），RUNBOOK/r3.sh 显式传参。
3. **`sys_enter_*` tracepoint 行不是 `event: args` 形状**（r24 实测 `sys_openat(dfd: …)`）⇒ 直接喂 `host-parse-trace.py` 会把 `malformed_rows` 打满、`verdict=RED`；r3.sh 先 `grep rcap_` 过滤。
4. **`pidof <全包名>` 不可靠**（comm 截断）；R2/R3/R4 的 pid 探测都换成设备侧 `/proc/*/comm` 扫描（`device-window-sampler.sh`）。
5. **R4 主机往返错窗风险**：改设备侧 `--run`；`WINDOW_OK/WINDOW_MISSED/SAMPLE_RED` 三态退出码（0/4/5）。
6. **SELinux 面 r109 未覆盖**：新增 `--probe-write`（DAC 之外的真写探针）与 `mem-access-probe`（读 `com.android.systemui` 的 `/proc/<pid>/mem` 1 页）；两者失败均走「停+回报」。
7. **droidloom vs stock 的 libc 是两套**（sha/大小/偏移全不同）；r109 的警告被实测证实。

---

## 7. 边界与零设备动作自证

- **本轮未**：`ssh` / `adb` / `fastboot` / `qdl` / `device-ctl` / `device-lock` / launch / 重启 / 写设备 / 改镜像。
- **本轮写**（全部在主机白名单内）：`out/limbus-rootcap-r121-20261217/**`（RUNBOOK、runblocks 5 件、fetch 脚本、tsv、spec、stock libc 副件、logs/）、`patches-userland/limbus-rootcap-r121-20261217/**`（4 件 + SHA256SUMS）、`reports/limbus-rootcap-host-r121-20261217.md`、`reports/artifacts/limbus-r121-host-20261217/**`、`reports/artifacts/r121/LIMBUS-ROOTCAP-HOST/receipt.md`。
- **临时工作区**（主机 `/tmp`，非仓内）：`/tmp/limbus-r121-libc`、`/tmp/limbus-r121-libc-run`（解压的 super 段/组装 super/system_a，约 40 GB；**可删**，`out/.../stock-259-bionic-libc.so` 已留 1.2 MB 副件，脚本可一键重生成）。
- **未取证（待上机）**：a 槽 root 目标是否在线 / 当前系统态；`su` 是否被 KSU 自动授权；tracefs 挂载与 SELinux 可写；SELinux 对 `/proc/<pid>/mem` 的 ptrace 授权；R1–R4 的任何真实设备读数；新设备脚本在 stock Android mksh/toybox 上的实跑（自测报文在 r0 会现跑）。
- **风险**：① 2 个新设备脚本只在主机合成夹具自测（35/35），设备侧实际 awk/toybox 行为以 `r0-deploy.sh` 的 4 个设备侧 `--self-test` 为准；② SELinux ptrace/tracefs 未知（最可能卡点，已列机上门）；③ 官方 ROM 的 `system_a` 与 a 槽实际内容可能不一致（r108 §6 矛盾 2：super 记载三处不一）→ libc sha 门 + R1 现查兜住；④ R2 基线可能 FAIL（NeoZygisk #110：KernelSU 被检出）→ 如实记录，不加 droidloom 变量前先查 root 隐藏。

---

## 8. 复现（主机只读，零设备动作）

```sh
cd /home/xuqianhui/y700-elden
sh scripts/limbus-rootcap/run-selftests.sh out/limbus-rootcap-r121-20261217/logs           # 89/89 PASS
sh patches-userland/limbus-rootcap-r121-20261217/device-preflight.sh --self-test          # 14/14 PASS
sh patches-userland/limbus-rootcap-r121-20261217/device-window-sampler.sh --self-test     # 21/21 PASS
sh out/limbus-rootcap-r121-20261217/fetch-stock-libc-offsets.sh \
   --workdir /tmp/limbus-r121-libc-run --reuse-workdir                                    # tsv + spec + plan 校验
TRACE_ROOT=/tmp/no-such-trace-root BUF_KB=2048 \
  sh scripts/limbus-rootcap/device-ftrace-rootcap.sh --plan out/limbus-rootcap-r121-20261217/probes-stock-r121.spec
( cd patches-userland/limbus-rootcap-r121-20261217 && sha256sum -c SHA256SUMS )            # 4/4 OK
( cd patches-userland/limbus-rootcap-20261215 && sha256sum -c SHA256SUMS )                # 20/20 OK
for f in out/limbus-rootcap-r121-20261217/runblocks/*.sh; do bash -n "$f" || echo FAIL $f; done
```

---

## 9. 产物索引

| 路径 | 内容 |
|---|---|
| `out/limbus-rootcap-r121-20261217/RUNBOOK.md` | R1–R4 执行单（gate/命令/判据/阴性对照/清理/回滚/不做边界/需裁定项/假设核对） |
| `out/limbus-rootcap-r121-20261217/runblocks/r{0-deploy,1,2,3,4}.sh` | 可执行命令块（`device-lock bash -c "$(cat …)"`） |
| `out/limbus-rootcap-r121-20261217/fetch-stock-libc-offsets.sh` | 官方 ROM → stock libc → 偏移 → spec（`--from-libc` 可重算） |
| `out/limbus-rootcap-r121-20261217/libc-symbol-offsets.tsv` | 7 个 bionic 入口偏移（stock 259） |
| `out/limbus-rootcap-r121-20261217/probes-stock-r121.spec` | R3 探针说明书（离线 `--plan` 已验） |
| `out/limbus-rootcap-r121-20261217/stock-259-bionic-libc.so` | 解包出的 stock 259 libc.so 副件（sha `62aaee6b…`） |
| `out/limbus-rootcap-r121-20261217/logs/` | 本轮日志：r109 自测汇总、新脚本自测、libc 提取、stock 身份、serial 谓词、plan 校验、包校验 |
| `patches-userland/limbus-rootcap-r121-20261217/` | 设备侧增量包：`device-preflight.sh`、`device-window-sampler.sh`、`probes-stock-r121.spec`、`README.md`、`SHA256SUMS` |
| `reports/artifacts/limbus-r121-host-20261217/` | 上述关键件的副本（日志 + tsv + spec） |
| `reports/artifacts/r121/LIMBUS-ROOTCAP-HOST/receipt.md` | 回执四段 |
