# 局部小门禁 / 路径断链收敛报告（主题重构后，2026-12-26）

> 范围：host-only，只读/离线；未触碰设备、未 git commit/push/外发。
> 前置已完成（不计入本轮）：`device/pitfalls/PITFALLS-INDEX.md` 断链修复、`device/scripts/guard/build-sanity.sh`
> 恢复（含 `kernel/build/scripts/kbuild-sanity.sh` 相对软链指向它）。
> 说明：工作区同时存在并行会话改动（`atl/TRAJECTORY.md`、`atl/webview/scripts/atl-webview-dialogs.sh`、
> `gaming/TRAJECTORY.md`、`ime/TRAJECTORY.md`、`device/pitfalls/PITFALLS-INDEX.md`、`device/scripts/guard/` 等），
> 本报告只登记本轮改动。

## 0. 数字结论

| 项 | 结果 |
|---|---|
| 上游跟进清单：合法 topic 数 / 清单行数 | `TOPICS` 8 → **15**；manifest 31 → **36** 行（+5 行登记 sensors-userspace 21 件、Android/patches 1 件、integrity/patches 2 件） |
| `upstream-watch.py --validate` / `upstream-retire-check.py --check` | **rc=0 / rc=0**（`VALIDATE OK rows=36`；`registered=86 unregistered=0 retirable=4`） |
| 上游两脚本离线 selftest | watch **13/13 PASS** rc=0；retire **10/10 PASS** rc=0 |
| 重构断路径修复（脚本） | **10** 个脚本文件（根目录深度 `../..`→`../../..` 等），`bash -n`/入口自检/静态路径核对全过 |
| 重构断路径修复（文档） | **4** 篇活跃文档（3 处错路径 + 1 处边界描述） |
| 盘点并运行的离线小门禁/selftest | **50+ 项**（详见 §2 表；全部 rc=0，除 2 项下列既有红/超时） |
| 活跃文档 markdown 链接扫描 | 检查 735 条相对链接；断链 **1**（上游 verbatim `CONTRIBUTING` 副本内链，故意不改） |
| 活跃文档行内代码路径扫描 | 188 个 distinct 未解析仓库路径（多数为迁移说明/历史/runtime/上游源码引用，清单见 §3） |
| 软链静态扫描 | 4 条断软链：3 条 waydroid OTA 绝对路径（按任务要求不动）+ 1 条 kernel/camera vendor 副本（§3） |
| 未解/未跑 | `check-coupling.sh` 既存 FAIL=12（非重构所致，§3）；`gate-upstream-dtbs.sh --self-test` 150s 超时；`check-pkgmap.sh --list` 30s 超时；设备脚本只做 `bash -n`/静态检查 |

## 1. 上游清单修复（task 1）

- `upstream/scripts/upstream-watch.py`：`TOPICS` 对齐仓库主题目录（新增 `sensors-userspace, integrity, android, distro, uefi, forensic, hostnet`；顶层 `Android/` 在清单写作小写 `android`）。
- `upstream/README.md`、`upstream/DESIGN.md`：同步合法 topic 文档。
- `upstream/versions/upstream-watch.tsv`：新增 5 行
  - `sensors-iio-claim-interval-378-383`（`sensors-userspace/drafts/iio-sensor-proxy-upstream-20261224`，state=`upstream-pending`，review_after=2027-01-22；notes 记录 #378/!383 已发、claim-25s 草稿被 U12 拦未发）
  - `sensors-iio-claim-race-441`（`sensors-userspace/drafts/iio-sensor-proxy`，state=`watch`，#441 已判重复不再外发）
  - `sensors-libssc-message130-141`（`sensors-userspace/drafts/libssc-upstream-20261224`，provider=`manual`（Codeberg 非 GitLab），state=`upstream-pending`，#141 已开）
  - `android-patches-index`（`Android/patches`，state=`device-only`）
  - `integrity-limbus-risk-probe-20261225`（`integrity/patches/limbus-risk-droidloom-20261225`，state=`device-only`）

## 2. 离线门禁 / selftest 运行结果

### 2.1 上游 / 投递 / 内核 / 发行版门

| 命令 | 结果 |
|---|---|
| `python3 upstream/scripts/upstream-watch.py --validate` | rc=0 `VALIDATE OK rows=36` |
| `python3 upstream/scripts/upstream-retire-check.py --check` | rc=0 `registered=86 unregistered=0 retirable=4` |
| `python3 upstream/scripts/upstream-watch.py --selftest` | rc=0 `SELFTEST pass=13 fail=0` |
| `python3 upstream/scripts/upstream-retire-check.py --selftest` | rc=0 `SELFTEST pass=10 fail=0` |
| `bash kernel/upstream/scripts/send/selftest.sh` | rc=0 `pass=20 fail=0` |
| `bash kernel/upstream/scripts/send-gate.sh selftest` | rc=0 `pass=20 fail=0` |
| `python3 kernel/upstream/scripts/mail-style-audit.py --selftest` | rc=0 PASS |
| `python3 kernel/upstream/scripts/msg-style-check.py --selftest` | rc=0 PASS |
| `python3 kernel/upstream/scripts/upstream-clean-check.py --selftest` | rc=0 PASS |
| `python3 kernel/upstream/scripts/upstream-dup-check.py --selftest` | rc=0 `6 ok, 0 FAIL` |
| `python3 kernel/upstream/scripts/gate-upstream-series.py --selftest` | rc=0 `PASS=36 FAIL=0` |
| `python3 kernel/upstream/scripts/mail-ledger-check.py --selftest` | rc=0 `18/18 PASS` |
| `python3 kernel/upstream/scripts/mail-rcpt-check.py --selftest` | rc=0 PASS |
| `python3 kernel/upstream/scripts/mail-sub-check.py --selftest` | rc=0 PASS |
| `python3 kernel/upstream/scripts/mail-rcpt-dedup.py --self-test` | rc=0 `PASS=13 FAIL=0` |
| `python3 kernel/upstream/scripts/mail-draft-check.py --self-test` | rc=0 `PASS=11 FAIL=0` |
| `python3 kernel/upstream/scripts/style-calibration.py --selftest` | rc=0 `13/13` + 3 negative caught |
| `python3 kernel/upstream/scripts/upstream-context-mining.py --selftest` | rc=0 ok |
| `bash kernel/upstream/scripts/check-series-selfcontained.sh --self-test` | rc=0 `SELF-TEST: PASS` |
| `bash kernel/upstream/scripts/gate-upstream-dtbs.sh --self-test` | **timeout 150s（rc=124）**：未完成（非重构断链，正样本跑 `gate-upstream-series.py` 耗时） |
| `bash kernel/upstream/scripts/send/preflight.sh --selftest` | rc=2 `unknown arg: --selftest`（该脚本无此开关；未跑预检） |
| `bash kernel/build/scripts/cache-audit.sh --check` | **rc=0 PASS**（修复后：20 条已核对；cache zone 5 项） |
| `bash kernel/build/scripts/assert-kernel-sane.sh /nonexistent` | 路径修复后正常走到 ABI 门 `[ok] 27 项`，再按预期报缺镜像 rc=1 |
| `python3 kernel/build/scripts/vk-identity.py --selftest` | rc=0 `selftest OK` |
| `python3 kernel/build/scripts/replay-stable-merge-gate.py --selftest` | rc=0 `4/4 PASS` |
| `bash kernel/build/scripts/check-modular-config.sh --self-test` | rc=0 正/负向全过 |
| `bash kernel/build/scripts/patch-claim-check.sh --self-test` | rc=0 `all 12 cases OK` |
| `bash kernel/build/scripts/check-abi-config.sh` | rc=0 `ABI 敏感项与参考一致（27 项）` |
| `python3 kernel/build/scripts/payload-kconfig-coverage.py --selftest` | rc=0 PASS |
| `bash distro/scripts/check-init.sh` | rc=0 全绿（2 条预期 WARN：start-desktop/time-sync 由 overlay 提供） |
| `bash distro/scripts/test-init-preflight.sh` | rc=0 `PASS=9 FAIL=0` |
| `python3 distro/scripts/rootfs-image-check.py --selftest` | rc=0 `SELFTEST OK` |
| `bash distro/packaging/elden-userland/tools/verify.sh --offline` | rc=0 `FAIL=0 WARN=1`（WARN=G 段未能解析 `build-rootfs.sh` helper 白名单，见 §3） |
| `bash distro/packaging/elden-userland/tools/check-coupling.sh` | **rc=1 FAIL=12 MENTION=33 豁免=19**（既存红，非本轮重构；见 §3） |
| `bash distro/rootfs/debian/tools/check-pkgmap.sh --list` | **timeout 30s（rc=124）**：apt-cache 索引读取慢，未完成 |

### 2.2 设备 / 桌面 / IME / ATL / gaming / integrity / hostnet / Android 离线门

| 命令 | 结果 |
|---|---|
| `bash device/scripts/device-ctl-selftest.sh` | rc=0 `102/102 PASS` |
| `bash device/scripts/device-regression-selftest.sh` | rc=0 `49/49 PASS` |
| `bash device/scripts/env-build-slot-selftest.sh` | rc=0 `16/16 PASS` |
| `bash device/scripts/fb-boot-selftest.sh` | rc=0 `4/4 PASS` |
| `sh device/scripts/hide-android-partitions-selftest.sh` | rc=0 `ALL PASS` |
| `bash device/scripts/test-lib-wait.sh` | rc=0 `ALL PASS` |
| `bash device/scripts/firmware-audit.sh --selftest` | rc=0 PASS |
| `bash device/scripts/preinstall-soname-check.sh --selftest` | rc=0 `SELFTEST OK 2/2` |
| `bash device/scripts/zero-to-desktop-check.sh --list` | rc=0（8 步列表正常） |
| `kernel/audio/scripts/audio-alsa-init-selftest.sh` | rc=0 `6/6 PASS` |
| `bash kernel/wifi-bt/scripts/test-bt-guard.sh` | rc=0 全用例通过 |
| `python3 ime/scripts/check-split-kbd-geometry.py`（默认 + `--selftest`） | rc=0 PASS（6 几何负控制全红） |
| `ime/stevia-formal-ime/scripts/ime-pipe-proto-selftest.sh` | rc=0 `RESULT: PASS`（POS 7/7 NEG 8/8） |
| `ime/stevia-formal-ime/scripts/stevia-formal-ime-proto-selftest.sh` | rc=0 `RESULT: PASS` |
| `bash ime/stevia-formal-ime/drafts/zh-ime-pipe-selection-20261220/selftest.sh` | rc=0 同 pipe selftest PASS |
| `bash phosh/shell/scripts/rotate-suggest-test.sh` | rc=0 `23 checks, 0 failures` |
| `bash phosh/stevia/scripts/osk-flows-selftest.sh` | rc=0 `62/62 PASS` |
| `bash phosh/ux/scripts/gesture-apk-flows-selftest.sh` | rc=0 `177/177 PASS` |
| `bash atl/webview/scripts/atl-webview-dialogs.sh --self-test` | rc=0 `SELF-TEST PASS: 81/81` |
| `bash gaming/limbus/scripts/limbus-rootcap/run-selftests.sh` | rc=0 `OVERALL PASS`（6 脚本全 PASS） |
| `python3 integrity/scripts/limbus-probe-analyze.py --self-test` | rc=0 PASS |
| `bash hostnet/scripts/net-mtu-blackhole-lab.sh --self-test` | rc=0 `SELF-TEST PASS` (5/5) |
| `python3 Android/scripts/gpt-preflight.py --selftest` | rc=0 `selftest OK` |
| `python3 Android/scripts/elden-gpt-guard.py --self-test` | rc=0 `selftest: PASS` |
| `bash -n` 全部活跃 `.sh`（702 个，排除 archive/reference/external） | rc=0 无语法错 |
| `python3 -m py_compile` 关键门禁 py（Android/device/distro/kernel upstream 抽样） | rc=0 |

未跑（非 host 离线可判）：`phosh/shell/scripts/check-phosh-fork-syntax.sh`（需 `/opt/elden/arm64-sid` build tree 的 compile_commands）、
`kernel/upstream/scripts/gate-board-dts-pure-upstream.sh --self-test`（需内核树 + 20–40s DTB 重建）、
所有设备侧脚本（只做 `bash -n`/静态路径核对，未连接设备）。

## 3. 修复清单与代码改动要点

### 3.1 重构后根目录深度断链（`db783f6900` 等移动造成）

`device/scripts/` → `kernel/build/scripts/`、`kernel/power/scripts/` 后仍按 `../..` 取仓根，实际解析到
`<repo>/kernel`，导致 `$ROOT/device/...`、`$ROOT/kernel/...` 全部不存在。统一改为 `../../..`：

- `kernel/build/scripts/assert-kernel-sane.sh`（`ROOT`）
- `kernel/build/scripts/cache-audit.sh`（`cd`）
- `kernel/build/scripts/rebuild-vk64-image.sh`（`ROOT` + `ODIRECT_SHA` 两处）
- `kernel/power/scripts/kexec-boot.sh`
- `kernel/power/scripts/make-kdump-initrd.sh`
- `kernel/power/scripts/qemu-kdump-crashkernel.sh`
- `kernel/power/scripts/qemu-kdump-initrd-rehearse.sh`
- `kernel/power/scripts/qemu-kdump-initrd-smoke.sh`
- `uefi/mu-silicium/scripts/uefi-repack-v2aligned.py`（Python `ROOT` 少一级；修后 `ROOT=<repo>`，`DEFAULT_BASE=<repo>/uefi/reports/artifacts/uefi-posctrl-20261103/boot_b-live.img`，该基线图本机未入库）
- `gaming/steam-x86/scripts/win-x86-rootfs.sh`（`HERE` 改为仓根；该脚本头部已标 STALE，`pkgs-x86/` 本机不在）

验证方式：`bash -n` + 逐脚本静态解析 `ROOT` 确认 `device/` `kernel/` 存在 + `cache-audit --check PASS` +
`assert-kernel-sane` 实跑进入 ABI 门。

### 3.2 活跃文档断链/错路径（本轮共 2 处错路径 + 1 处边界描述 + 1 处补后缀）

- `device/docs/DEVICE/README.md`：`Android/scripts/linux-gpt-apply.sh` → `device/scripts/linux-gpt-apply.sh`（文件实际落点）。
- `device/docs/RESOURCES/README.md`：`upstream-patch-baseline.tsv` → `upstream/versions/upstream-patch-baseline.tsv`。
- `sensors-userspace/README.md`：边界段把已迁入本主题的两份上游草稿仍写成 `phosh/drafts/...`，改为
  `sensors-userspace/drafts/{iio-sensor-proxy-upstream-20261224,libssc-upstream-20261224}/`。
- `gaming/limbus/reports/limbus-rootcap-route-20261225.md`：`device/docs/DEVICE/README` → 补 `.md`。

### 3.3 断软链

- 3 条 `waydroid/ota/**/lineage-20.0-20260927-*.zip` 绝对路径软链指向 `/home/xuqianhui1001/下载/...`：按任务要求**不动**（冷备历史件）。
- 1 条 `kernel/camera/dl-cam/libcxx/src/__cxxabi_config.h -> ../../libcxxabi/include/__cxxabi_config.h`：
  目标不在仓（vendor 子集缺 `libcxxabi/include`），属上游/厂商形状，**未改**，留作未解项。

## 4. 剩余未解清单

1. **文档 markdown 链接（1 条，不改）**：
   - `phosh/gtk/gtk-10837/drafts/gtk-10837-rework-20261226/CONTRIBUTING-gtk-main-20261226.md:175`
     `./docs/CODEOWNERS`：GTK 上游 CONTRIBUTING verbatim 副本内链，非本仓链接，保持原文形状。
2. **活跃文档行内代码路径未解析（188 个 distinct；多为历史/迁移说明、runtime 产物、上游源码引用，非真断链）**：
   - 迁移/删除说明里的旧路径（故意保留）：`atl/README.md`（`atl/drafts/...`）、`ime/README.md`（`ime/patches/wayland-protocols-nav-20261203/`）、
     `droidloom/README.md`（`MOVED-TO-...`）、`distro/README.md`（`device/rootfs|initramfs|packaging` 旧路径等价说明）、
     `hostnet/README.md`（`device/scripts/...` 旧路径等价）、`integrity/README.md`（`gaming/... → integrity/...`）、
     `sensors-userspace/README.md` 迁移来源表。
   - 旧重构前路径仍留在草稿/报告（部分脚本同样受影响，属独立后续任务）：
     `phosh/phoc/osk/drafts/phoc-osk-activate-intent-20261210/check.sh` / `check-r73.sh` 仍找 `$REPO/scripts/msg-style-check.py`（实跑 8 PASS/2 FAIL，非本轮路径）；
     `phosh/phoc/osk/patches/phoc-t98-20261203/verify.sh --patch-only` 仍找旧 `patches-userland/...`（实跑 rc=1，2 FAIL，非本轮路径）；
     `ime/phoc-ime/patches/phoc-ime-popup-20261129/probe/build.sh` 的 `REPO=$(cd ../../..)` 仍指 `ime/phoc-ime`（非门禁）；
     若干 `kernel/*/drafts` README 引用已删/改名旧版本目录。
   - runtime/未跟踪输出或设备日志路径：`device/out/*`、`device/logs/*`、`device/v4-*.log`、`device/versions/upstream-gate/records.tsv`（原外部工具 state 已清）。
   - 上游源码符号路径（指上游树，不属本仓）：`phosh/src/*.c`、`kernel/reboot.c`、`kernel/kexec_core.c`、`kernel/liveupdate/luo_core.c` 等。
3. **`distro/packaging/elden-userland/tools/check-coupling.sh` 既存红（非重构造成）**：
   `FAIL=12`：`openrc-enable.sh` 的 waiver 行号 71/72/73/93 与现文件 75/76/77/97 差 4 行，`q28-watchdog.sh`/`verify.sh` 的
   `/etc/local.d` 行未豁免。文件自 `36fec06ad9` 起未再改动（可复核 `git log -3 --`），故按「只修重构断链」不改其业务/豁免内容；
   `--self-test` S0/S2 因主门既存红随之 FAIL（且整轮跑多次主扫描 >120s）。
4. **`verify.sh --offline` WARN=1**：G 段解析 `distro/rootfs/debian/build-rootfs.sh` 的 `for s in ...` helper 白名单失败
   （脚本结构已无该段），属既存 WARN，非重构断链。
5. **未跑完的离线门**：`kernel/upstream/scripts/gate-upstream-dtbs.sh --self-test`（150s 超时）、
   `distro/rootfs/debian/tools/check-pkgmap.sh --list`（30s 超时，apt-cache 慢）；
   需内核树/ chroot 的 `gate-board-dts-pure-upstream.sh --self-test`、`check-phosh-fork-syntax.sh` 未跑。
6. **vendor 断软链**：`kernel/camera/dl-cam/libcxx/src/__cxxabi_config.h`（目标 `../../libcxxabi/include/__cxxabi_config.h` 不存在）。
7. **设备/上机面**：所有 `device/scripts/*` 与各主题设备侧脚本仅做 `bash -n`/静态检查，未上机、未验证真外设行为。

## 5. 收尾更新（2026-12-26，用户裁决）

- **聚合旧门退役/改主题内快门**（用户授权「可删改原来的聚合大门禁，过渡到主题内小门禁」）：
  1. `distro/packaging/elden-userland/tools/check-coupling.sh`：既存 FAIL=12 清零（`openrc-enable.sh` 豁免行号 39→43 / 71–73→75–77 / 93→97；`q28-watchdog.sh` 加入 `debian-exclude.tsv` 并补 skip 豁免；`verify.sh` 自指行改引号模式 + 2 条 message 豁免）⇒ **FAIL=0 / rc=0**。
  2. `distro/packaging/elden-userland/tools/verify.sh`：删除已失效的旧「build-rootfs.sh helper 白名单 ⊆ MANIFEST」聚合段（G 段）⇒ `--offline` **FAIL=0 WARN=0 / rc=0**。
  3. `distro/rootfs/debian/tools/check-pkgmap.sh --list`：`--list` 走快路径不再查 apt 索引（0.05s 返回 151 行）⇒ 超时消除。
  4. `kernel/upstream/scripts/gate-upstream-dtbs.sh --self-test`：默认快速模式（只跑 G1/G2 正/反样本，11s，`SELF-TEST PASS`），`GATE_DTBS_SELFTEST_FULL=1` 才连 G3/G4 内核 make 真跑 ⇒ 超时消除。
- **其它收尾裁决**：D1 设备 5 处状态差异已确认为 Android+gaming 混合路线授权动作；stevia 在役件确认为平板 agent 过渡自写件；人工设备批次暂不做（均已在对应报告标注）。
