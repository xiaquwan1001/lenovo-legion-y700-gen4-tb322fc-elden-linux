# STATUS（2026-12-05 23:1x CST）— 第二十四轮**已收口**（6 lane 全绿）

> 权威判据 = `PLAN.md` §2 + `gates/_common.sh` + `gate.sh --lane <x>`（已填实；空/壳产物必红）。
> 开工实测：HEAD `fc3645a0e8` clean；设备在线 Linux、cell ready（55）、锁 free；`MDX5T…` 禁碰。

## 0. 派发表

| lane | 工单 | workflow / run | 产物 |
|---|---|---|---|
| a | limbus 非属性通道 / syscall 面（唯一设备窗） | wf `d6391bbd-8254-4b23-8cf9-85884eb75604` | `reports/limbus-syscall-r24-20261205.md`、`out/limbus-syscall-r24-20261205/`、marker `/tmp/elden-r24-laneA.done` |
| b | ATL 音频真出声（`slCreateEngine` + 播放后端） | wf 同上 | `scripts/atl-opensles-shim.sh`、`reports/atl-audio-r24-20261205.md`、`out/atl-audio-r24-20261205/`、`patches-userland/atl-opensles-audio-20261205/` |
| c | droidloom 61/base 差异取证（只读） | wf `fce2ab2d-f94f-41f3-ae41-9a72cb41853b` | `reports/droidloom-61-base-diff-20261205.md`、`out/droidloom-61-base-diff-20261205/` |
| d | T82 binding 分批修第一刀 | wf 同上 | `patches/upstream/binding-fixes-r24-20261205/`、`reports/t82-binding-batch-r24-20261205.md`、`out/t82-binding-r24-20261205/` |
| e | D10 通信 + bot 全扫（只读） | wf 同上 | `reports/d10-monitor-20261205-e.md`、`reports/bot-review-sweep-20261205-r24-c.md`、`out/d10-r24-20261205/` |

## 1. 设备协议

只有 a 动设备（整窗锁，`LOCK_WAIT=1800`）；收尾必 `touch /tmp/elden-r24-laneA.done` + 释放锁。
c 若需设备只读查询：先等 marker（≤60 min），等不到写 SKIP，不得自行开锁。

## 0b. lane 回报（父代理独立复核）

| lane | 复核读数 | 结论 |
|---|---|---|
| c | `gate.sh --lane c` **rc=0**（7 小节；清单件 51 行）；抽锚点 `servicemanager b02cda0f…` 137288 B 在 manifest 与报告逐字一致 | 四态 = **差异面定位到 X（候选集合级）**：`droidloom-android-init`（`cdaa2fe4…`）与 `servicemanager`（`b02cda0f…`）55/59/61 逐字节同 ⇒ property service 本体无包内差异；真差异收在 vendor.raw 内 dylib/HAL 重建 + services.jar/oat + surfaceflinger/composer3 + 新增 installd/libgui.so + overrides build.prop 3 行。`#67` 的 health-interface 修**未进任何发布包**；aarch64 base 仍只有 0.1.0-49；单文件判定需真机 #67 口径（清单已给，本轮设备侧 SKIP = lane a marker 600 s 未落，rc=124）。⚠ 框架层报 `Output path changed after it was claimed`（**非产出问题**，产物与 gate 均已独立复核） |
| a | `gate.sh --lane a` **rc=0**（报告 22.4 KB / syscall 表 32 行 / raw `syscall-run3-head.txt` 2002 行）；**L0 抽锚点**：`channels.tsv` 的 `maps_open_read 19`、`sys_ptrace 3`、`sys_inotify_init1/add_watch 各 1` 与报告逐条一致；设备收尾 = 锁 **free**、`systemctl --failed` **0**、cell **`Android is ready`**、adb `10.177.0.2:5555 device`、内核未变 `7.3.6-debug-vk189…` | 四态 = **「未观测通道命中」**：静态清单四通道里三者在 syscall 面直接观测到（`/proc/self/maps` openat **19** + fd 复读 **1130**；`ptrace` **3**（自瞄 fork 子进程）；`inotify` 1+1），`/system/build.prop` **0**（属性走 `/dev/__properties__` 86 事件）；另命中属性面覆盖不到的 `unshare(CLONE_NEWNS)` 2 + `mount` 15 + `/proc/self/mounts` 读 + `/proc/self/fd` 全表枚举（3270 readlinkat）。阴性对照：同窗同 filter 的 phoc = **0 行**。边界已写：通道命中 ≠ 判据，不给「哪条触发 20059」的结论 |
| e | `gate.sh --lane e` **rc=0**（报告 17624 B / 9631 B）；抽锚点：Junk `241`✓、Sent `512`/末 UID `1723786625`✓；INBOX 现查 `10874` vs 报告 `10871`（差 3 = 其窗口终点 12:43Z 之后新到的 bluez bot 件，非漂移） | 窗 ≈ 3 h 47 min；**关键前提更正：keyring 本轮可读 ⇒ IMAP 实读不是 SKIP**（唯一 SKIP = salsa PAT 401）；窗内人类增量 **0**（Junk 1 封为 dri-devel 他人件）、17 对象人类增量 0、patchwork 12 系列 26 枚 comments 全 0；**唯一真增量 = bluez.test.bot 在 WCN7861 v2 2/2 的 CI**（CheckPatch/GitLint/SubjectPrefix FAIL，其余 9 PASS）⚠ 同属框架层 `Output path changed` 噪声 |
| f | `gate.sh --lane f` **rc=0**；diff 越界 0（`scripts/mailctl.py` +145/−28 + 报告 8674 B）；`gates/f.sh` 与 a–e 同形（仅注释差） | 根因：IMAP `OR` **二元**运算符，旧代码多词拼成 `OR k1 k2 k3` ⇒ 单词缺操作数被服务端判 BAD（`search` 整个不可用）。修复 = `imap_or_kw()` 左嵌套 `OR OR k1 k2 k3` + `imap_quote()` 转义 `\\`/`"` + `imap_kw_wellformed()` 发送前括号/引号自检；新增 `--field subject|from|any`。读数：单 `bluetooth` 6 行 / `wcn7861` 3 行 / 多词 `qca wcn7861` 17 行 / 阴性 `zzznosuchwordqq` 0 行 rc=0 / `inbox` 回归 rc=0；selftest 9→**23/23**（含 3 NEG + 1 正对照）。⚠ **更正派单说法**：多词旧代码不是 BAD 而是被服务端当**隐式 AND**（`(qca OR wcn7861) AND wcn7861`）⇒ 静默漏检 |
| d | `gate.sh --lane d` **rc=0**（6 枚 patch / ledger-triage 50 行）；**L0 独立复跑真树**：`git -C build/daily apply --check -p4` 6/6 rc=0 | 产物 = `patches/local/binding-desc-r24-20261205/`（BASELINE.tsv 首行「不进上游，只证不回归」，含 kernel commit `4da9a8b69fc85`/台账行/前后 sha/before_hits）+ 6 枚 `examples:` 属性排序补丁（内核自带 `dt-check-style --mode=strict`：14 条 → 0）+ 台账重分档 45 行（in-flight 18 / wontfix-binding 9 / fix-dts 7 / draft-ready 6 / upstream-dep 4 / artifact 1）。语义不变证据 = example DTB 结构指纹 6/6 相同、派生 schema JSON 5790/5791 逐字节同。⚠ **补丁路径带 `out/…/baseline/` 前缀**（为让工程根 `git apply --check` 可跑），投真树必须 `git apply -p4`，报告 §96-97 已写明 |

## 2. 收口清单（lane 回来后）

1. 父代理独立重跑 `gate.sh --lane a..e`（L0 四锚点：越界 diff / gate 退出码 / 产物+哈希 / 抽样）。
2. 抽锚点：a 抽 2 条 syscall 读数回查原始 trace；b 亲跑一次 `atl-audio-probe.sh`；c 抽 2 个 sha 回查包；d 抽 2 枚补丁 `git apply --check`；e 抽 2 条读数现查。
3. 设备安全态：`device-ctl who`、cell ready、锁 free、记最终 release。
4. SSOT：`INDEX.md` §0 加第二十四轮块；`TASKS/NEXT.md` 轮块；`TASKS/next/T57.md`（syscall 面结论）；`TASKS/next/T105.md`（音频三态）；`TASKS/next/T82.md`（binding 台账）；`TASKS/dim/D24.md`（61 差异面）。
5. 生成器：`python3 scripts/reports-index.py`、`python3 scripts/gen-scripts-index.py`；必要时 `versions/out-artifacts.tsv`。
6. `bash scripts/close-txn.sh --commit --push --all -m "…"`，收 `check-doctor` FAIL=0（WARN 逐条归类）。

## 3. 收口读数（父代理，2026-12-05 23:1x CST）

| 项 | 读数 | 命令 |
|---|---|---|
| gate | `--lane a..f` **全 rc=0**（`--all` 一次跑完，b 的 self-test `PASS=14 FAIL=0`） | `bash .pi/plans/…/gate.sh --all` |
| doctor | **FAIL=0 / WARN=18**（全 C 类存量，与上一轮同；本轮新增 1 条已修：`out/atl-audio-r24-20261205` 258 MB 已登记 `versions/out-artifacts.tsv`） | `bash scripts/check-doctor.sh` |
| progress | G1 **36/38** · G2 **10/13**（`--selftest` 未变） | `scripts/check-progress-counts.sh --selftest` |
| reports | **1172 篇 / 孤儿 0**（新 8 篇全部有指针） | `scripts/reports-index.py`、`scripts/reports-orphan-check.py --check` |
| scripts | 490 入口（`mailctl.py`、`atl-opensles-shim.sh` 变更已入索引） | `scripts/gen-scripts-index.py` |
| 设备 | cell `Android is ready`、`--failed`=0、锁 free、release **55**、内核 `7.3.6-debug-vk189…` | `device-ctl who`、`device-lock.sh --status` |
| 外发 | **0**（零发送/零回帖/零 patchwork state） | — |

## 4. 交下一轮（不依赖人）

- **T108**：ATL 输入事件 ABI（`libandroid/input.c`，24B → ≥44B 超集），判据 = tunnel 注入后 `Enqueue` 出现且 `atl-audio-probe.sh` = `audible`；需新建 wrap 前缀整链重编。
- **`atl-audio-probe.sh` 默认前缀**：现在复跑必须手设 `ATL_PREFIX=$HOME/.local/atl-wrap-20261205`，否则得 `native_symbol` 假阴性（#841）⇒ 应把前缀探测写进 probe 或 `atl-sandbox.sh`。
- **WCN7861 v3**（未发，待批）：只需 1/2 subject 改 `Bluetooth: dt-bindings: …` + cover 加 MAINTAINERS 说明。
- **12-09 四项 ping**：明早 08:00 pi-auto 预约（`sch-20261205-236ac9`）已覆盖。
