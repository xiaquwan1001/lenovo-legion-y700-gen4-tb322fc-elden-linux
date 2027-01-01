# Limbus droidloom cell 1.122.0：20059 判定链定位（静态逆向 + 运行期内核直接确认）与 E8-F v3 备料 — 2026-12-30

- 来源/续作：用户「继续调查这条线。可以派子代理」；承接 `integrity/reports/limbus-droidloom-uprobe-20261230.md` §5（E8-F 优先、零写取证可选）。
- 设备（仅窗 3 上机）：TB322FC/elden，Linux 槽 `_b`（`device-ctl who` 在线（Linux），kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`）；boot_id 窗内 `cf3d63cd-371b-47f1-abb7-2af636c68095` 不变（与前两窗 `33fd6cfa…` 不同：设备在其间由并行的内核 USB 实验重启过，非本任务）。
- 边界：**4 个 host-only 子代理**（静态逆向、ZUXOS 文件基线、E8-F 备料、E9/E10 对比）+ **1 个零写设备窗**（窗 3：tracefs 临时 uprobe 11 个内部地址 + 1 次基线 launch；持 `device-lock.sh` 整窗单次锁；未改 supervisor/cell.json/属性/GPT/分区/boot/固件；不 ptrace/Frida/LD_PRELOAD；`.sealing_reports` 只读哈希/取样）。**未构建 aarch64、未部署、未改在役 droidloom、未 commit/push、零外发**。
- 证据：`integrity/evidence/cell-uprobe3-20261230/`（窗 3）；静态/基线/备料草稿 4 份在 `integrity/drafts/`；E8-F v3 补丁在 `droidloom/local-patches/patches/droidloom-e8f-20261230/`。

## 0. 结论（数字先行）

1. **20059 发射链已钉死为单分支（静态）**：`libcovault-appsec.so`（sha256 `ddc0a18a…f2a4`）中 20059 唯一发射点 `0x977fc: mov w2, #0x4e5b`；唯一前驱 `0x9f7f8: b 0x97744`（门 = 配置字节 `+628 ≠ 0`）；进入共享处理器 `0x9f7a4` 的 **5 条入边全部来自 SELinux stat 检查块 `0x9734c–0x97740`**，唯一干净出口 `0x97740 → 0x97910`。cell 命中第 1 条：`stat("/sys/fs/selinux/load")` 失败 → `0x9f784`（`w23=-1, w22=0`）。
2. **窗 3 运行期直接确认（零写，6 条 uprobe 事件 / 300 µs）**：Thread-3（tid 21329，`467.146782–467.147082`）依序命中：
   `u_cov_sel_enter 0x9734c` → `u_cov_load_fail 0x9f784`（146793）→ `u_cov_handler 0x9f7a4`（146806）→ `u_cov_report 0x97744`（146809）→ `u_cov_emit 0x977fc`（146816）→ `u_cov_sel_skip 0x97910`（147082，报告后继续/返回）。
   其余 6 个探针（nsec_ne / atime_win / enf_fail / enf_gt2 / clean …）全 **0 命中**。⇒ 静态推断的路径逐跳实证。
3. **窗 3 基线仍红并且与判定链同窗**：logcat `Kill Process [20059]` **1 条**（12:49:53.571）；主进程 pid 1741 于 12:49:56.626 `has died`（signal 14 Alarm clock，+3.28 s）；uid 10105 `first_seen_ms=131 dead_ms=7129 alive_at_end=0`；`.so.hkr` 正文 `ErrCode=20059` + msg 尾部 **`-1 / 0`**（与 `0x9f784` 的 `w23=-1,w22=0` 逐值一致）；`.ro` 正文 `ErrCode=20061` + `Error - -3 / 0`。
4. **干净出口条件（静态）**：`stat("/sys/fs/selinux/load")` 成功 ∧ `st_atime_nsec == st_mtime_nsec` ∧ `st_atime ∉ [3, 86400]`，且 `stat("/sys/fs/selinux/enforce")` 成功 ∧ `st_atime ≤ 2`（即 epoch 0 时间戳）。任一 stat 失败或时间戳落入其它范围 → 仍进 `0x9f7a4` → 仍报 20059。⇒ 任何「只造文件不管时间戳」的占位都会假阴性。
5. **ZUXOS 文件基线（host 只读）**：a 槽 stock 15.10.259 镜像层根目录 38 项**无 `/selinux_version`**（`init_boot`/`vendor_boot` ramdisk 亦无；仅 `plat_file_contexts` 标签）；`/sys/fs/selinux` selinuxfs 已挂载（12-25 collect mounts L6，1/1 行；Enforcing）⇒ `/sys/fs/selinux/{load,enforce}` 存在为「挂载实证+内核语义推断」（运行态时间戳**未证实**，P0-1 只读 stat 即可闭合）。
6. **E8-F v3 备料完成（未上机/未部署）**：`droidloom/local-patches/patches/droidloom-e8f-20261230/0001-e8f-selinux-file-appearance.patch`（sha256 `4e3457d9fc7cabd433cd4e272ab99edc1aa41c02628b18c049497ab6710c6bc8`，+72/-1，只改 `development.rs`）：在 `/sys` remount ro 之前建 `/sys/fs/selinux/{load,enforce}`（0444 空文件，`atime=mtime=UNIX_EPOCH`），**不建** `/selinux_version`（对齐 ZUXOS 基线）；宿主单测 `selinux_file_appearance_creates_read_only_placeholders_once` **1 passed**（断言 `accessed()==modified()==UNIX_EPOCH`）；static check **PASS**（与 E1/E2 可同树 apply）；**未构建 aarch64**（宿主 `device/out/sysroot-trixie-arm64` 不存在）。
7. **E9/E10 对比备料（未上机）**：mounts cell **340 行** vs ZUXOS **154**（droidloom 串行 94 = 61 源字段 + 33 目标路径；`/dev/sda17` 98；`seclabel` 0 vs 134；hwasan bind 1 行）；maps cell **4,506 行** vs ZUXOS **3,457**（hwasan 3 段、overlay apk+idmap 3 行、敏感关键词 0）。12-30 ftrace 的判定末尾 `openat("/proc/self/mounts")` 成功（2309.550906）⇒ mounts 检查在 20059 判定之后/同时，不是首触发强候选。
8. **窗 3 收尾读数**：`.sealing_reports` 精确集合对账 前 35 → 后 36：`new=2`（本窗自建 `.ro` 20061 + `.so.hkr` 20059）、`removed=1`（Window 2 旧 `2026-12-30AM112952.so.hkr`，app 侧自行清理，非本任务删）、`changed=0`；`screen_teardown=PASS`（drm_dpms=Off/bl_power=4/fb_blank=4）；`TMP_REMAINING=0`；tracefs 复原 `buffer_size_kb=7 tracing_on=1 kprobe=0 uprobe=0`；boot_id 窗内不变。
9. **状态总账**：20059 触发点已被静态+运行期双向钉死为 **`stat("/sys/fs/selinux/load")` ENOENT → `0x9f784` 单分支**（**已实证**）；修复因果 **未上机**（E8-F v3 待构建+批准）；ZUXOS 为何不触发（`st_atime` 实测/`+628` 门/`ALL_DEVICE` 表/`state` 前置字节）**未证实**；E8-F/E9/E10/E3 **未上机/未部署**；本轮零常驻改动、未 commit。

## 1. 20059 判定链（静态，摘自 `integrity/drafts/libcovault-appsec-1.122-rootdet-static-20261230.md`）

| 分支 | 条件 | `w23` | 窗 3 命中 |
|---|---|---:|---:|
| `0x9f784` | `stat("/sys/fs/selinux/load")` 失败 | -1 | **1**（cell 命中） |
| `0x9f790` | stat 成功但 `st_atime_nsec != st_mtime_nsec` | 1 | 0 |
| `0x976c8` | stat 成功且 `st_atime ∈ [3, 86400]` | 2 | 0 |
| `0x9f79c` | `stat("/sys/fs/selinux/enforce")` 失败 | -2 | 0 |
| `0x9f7a0` | enforce stat 成功且 `st_atime > 2` | 3 | 0 |
| `0x97740 → 0x97910` | **唯一干净出口**：load stat 成功、`atime_nsec==mtime_nsec`、`atime ∉ [3,86400]`；enforce stat 成功、`st_atime ≤ 2` | — | 0（`u_cov_clean=0`） |

- 路径串构造：`/sys/fs/selinux/load` @`0x975bc`、`/sys/fs/selinux/enforce` @`0x97640`（`0x80948` 立即数字符组装 helper；`.so` 明文无 `selinux`）。
- 报告块 `0x97744–0x97808`：`snprintf("%d / %ld", w23, w22)` + `mov w2,#0x4e5b` (20059) + msg `0xc369`；随后 `mov w0,#0xe` 间接调用 ⇒ 与 `Kill Process [20059]` + signal 14 一致。
- 未证实：`+628` 配置字节写入点（`.text` 无 `strb ... #628`）；`/selinux_version` 的静态代码点未定位（`.so` 无 `selinux` 字节串，另一套字符串构造/解密机制未解；ZUXOS 镜像层同样缺该文件）。
- 邻近检查（同函数 `0x92fc0–0x9f8e4`，窗内只有 SELinux/mounts/maps/属性/root 路径被执行）：maps (`Root check from maps (%d)` @`0x94670`)、mounts @`0x98f08`、`:jit-cache`/20061 @`0x967b0`/`0x96bb0`、Shamiko @`0x97db4`、`/data/adb/modules` @`0x99094`、`/proc/net/unix` @`0x9cfe8`、boot props @`0x95618`…、PM hook @`0x9e808`、app_process @`0x9f01c`、包名 @`0x948e0`。这些在 12-30 窗内未观测到执行（未证实是未执行还是被前置门跳过）。

## 2. 窗 3（零写运行期确认）：`integrity/evidence/cell-uprobe3-20261230/`

- 探针组：`libcovault-appsec.so`（app 映射同 inode 598019，sha256 核对 `ddc0a18a…`）11 个内部地址：`0x9734c`(sel_enter)、`0x97910`(sel_skip)、`0x9f784`、`0x9f790`、`0x976c8`、`0x9f79c`、`0x9f7a0`、`0x97740`、`0x9f7a4`、`0x97744`、`0x977fc`。路径 `/proc/4189/root/data/app/~~JXw5XxtQhLfWNpgBjVrOPA==/com.ProjectMoon.LimbusCompany-NW7RkNN7vIqtgPilJhtYOw==/lib/arm64/libcovault-appsec.so`。
- trace 全量 6 条（条目 6/6，buffer 16384 KB）：

```
Thread-3-21329  467.146782: u_cov_sel_enter  (0xff10c909834c)
Thread-3-21329  467.146793: u_cov_load_fail  (0xff10c90a0784)
Thread-3-21329  467.146806: u_cov_handler   (0xff10c90a07a4)
Thread-3-21329  467.146809: u_cov_report    (0xff10c9098744)
Thread-3-21329  467.146816: u_cov_emit      (0xff10c90987fc)
Thread-3-21329  467.147082: u_cov_sel_skip  (0xff10c9098910)
```

- cell 现态：droidloomctl `cell u1001 is running from /etc/droidloom/cell.json; Android is ready`；Limbus 1.122.0/514 arm64-v8a 3 splits；cell init pid 4189。
- launch：t0 `2026-12-30T04:49:53.305641203Z`；`first_seen_ms=131 dead_ms=7129 loop_end_ms=7143 alive_at_end=0`；logcat `Kill Process [20059]` 1、`appsealing_lines=13`。
- 证据索引：`scripts/{cell-uprobe3.sh,run-window.sh}`；`device-results/{trace-raw.txt,pids.tsv,launch.txt,cell-uprobe3.log,logcat/,sealing*,sealing/new-contents.txt}`；`logs/`、`restore/screen-teardown-cell-uprobe3.txt`。

## 3. 本轮四份 host-only 草稿（均在 `integrity/drafts/`，未上机结论）

| 文件 | 内容要点 |
|---|---|
| `e8f-selinux-surface-20261230/zuxos-selinux-files.md` | ZUXOS a 槽 15.10.259 镜像只读解析：根目录 38 项无 `/selinux_version`；`mounts.txt` L6 selinuxfs 已挂载；12-25 collect 全量检索 `selinux_version` 0 条（ZUXOS 侧） |
| `libcovault-appsec-1.122-rootdet-static-20261230.md` | 20059 唯一发射点/前驱/5 入边/干净出口；`.ro` 20061 字符串同形；11 个未触发检查点；覆盖边界（另一套字符串构造未解） |
| `e9-e10-prep-20261230/README.md` | E9/E10 数字对照与单变量投臂设计（mounts 340 vs 154；maps 4506 vs 3457；maps 文本不可用户态改写，只能改映射路径或去掉 LD_PRELOAD 预载） |
| `droidloom/local-patches/patches/droidloom-e8f-20261230/` | E8-F v3 补丁 + README + 静态自检（宿主单测 1 passed；static check PASS；未构建/未上机/未部署） |

## 4. 下一步（全部 **未上机 / 未部署 / 需批准**）

1. **P0-1（零写，只读上机 ZUXOS）**：在 a 槽 ZUXOS 只读 `stat` `/sys/fs/selinux/load`、`/sys/fs/selinux/enforce`、`/selinux_version`（记 `st_atime`/nsec/mtime），闭合「ZUXOS 为何不触发」分叉（若 `st_atime=0` 或走前置门）。当前设备在 `_b`，需切槽重启，未做。
2. **P1-1（E8-F v3 构建+部署）**：宿主当前缺 `device/out/sysroot-trixie-arm64`，先 `droidloom/scripts/sysroot-add-droidloom-deps.sh` 备 sysroot → 交叉编 release 74+E8-F 同源 pair → 按 README §3 备份/部署/读回（关键读回：`load`/`enforce` `stat` 成功且 atime=mtime=1970-01-01；mounts 行数仍 340；`getenforce` 仍 Disabled）→ fg 三判据 + bg 阴性对照 + 回滚演练。
3. **P1-2（静态续）**：解 `+628` 配置字节写入点与 `ALL_DEVICE` 表语义（E11-628）；若 E8-F fg 仍红且 `w23` 走干净出口，这是下一分叉。
4. **P2**：E9 mounts / E10 maps / E3 属性组按各自备料单变量投臂（E9 优先级因「判定末尾才 open mounts」下调）。
5. **可选**：若继续追 `/selinux_version` 的调用方，可在窗内对 `openat` 加 `stacktrace` trigger 抓返回地址（本轮未做）。

## 5. 复跑入口

```sh
cd <repo-root>
# 窗 3（零写，~15 s；须持设备锁）
LOCK_WAIT=600 device/scripts/device-lock.sh -w 600 bash integrity/evidence/cell-uprobe3-20261230/scripts/run-window.sh
# 宿主校验
sh droidloom/local-patches/patches/droidloom-e8f-20261230/droidloom-e8f-static-check.sh
cd /tmp/e8f-edit && RUSTUP_TOOLCHAIN=1.93.0 cargo test -p droidloom-supervisor --offline \
  --target-dir /tmp/droidloom-74-e8f-target selinux_file_appearance
```

> 未 commit/push（与前两窗及工作区既有未提交改动并存）。设备侧 `/tmp` 已清（`TMP_REMAINING=0`），tracefs 已复原（`7/1/0/0`）。

## 6. 后续更新（2026-12-30 05:00–05:20Z：ZUXOS 运行态取样 + E8-F aarch64 构建）

> 依据用户“E8-F v3 待构建+批准——允许；ZUXOS 为何不触发——择时间回到 zuxos 再次取样，都允许；现在有 peer、需要 Linux、我们不抢锁”。

1. **ZUXOS 运行态 stat 实测（闭合 P0-1，已实证）**：证据 `integrity/evidence/zuxos-selinux-stat-20261230/`（raw 原始件）、草稿 `integrity/drafts/e8f-selinux-surface-20261230/zuxos-runtime-stat.md`。a 槽 ZUXOS 15.10.259（kernel `6.6.118-android15-8-g350f378eb496-ab14943902-4k`，`getenforce=Enforcing`）读数：
   - `stat("/sys/fs/selinux/load")` **rc=0**（mode 0600、inode 3），`Access=Modify=Change = 1970-01-01 08:00:00.267999999 +0800`（UTC **sec=0, nsec=267,999,999**）；
   - `stat("/sys/fs/selinux/enforce")` **rc=0**（mode 0644、inode 4），同时间戳（**sec=0, nsec=267,999,999**）；`cat enforce` = `1`；
   - `/selinux_version` **ENOENT**（`stat`/`ls` rc=1）——与镜像层解析一致；
   - 代入静态块：`stat(load)` 成功 ∧ `atime_nsec(267999999)==mtime_nsec(267999999)` ∧ `atime_sec=0 ∉ [3,86400]` ∧ `stat(enforce)` 成功 ∧ `enforce atime_sec=0 ≤ 2` ⇒ **命中唯一干净出口 `0x97740→0x97910`**，不进 `0x9f7a4`、不报 20059。**“ZUXOS 为何不触发”已实证为 clean exit 时间戳条件**（不需要再假设 `+628`/`ALL_DEVICE`/state 门）。E8-F v3 占位 `atime=mtime=UNIX_EPOCH(sec 0, nsec 0)` 同样满足（`0==0` 且 `0≤2`），与 ZUXOS 同一出口。
   - 窗尾：`slot-switch.sh b --reboot` 已把设备切回 Linux `_b`（boot_id `80558b2c-c7d4-49a3-a333-2b45193de9b7`，uid 在线），屏态 `drm_dpms=Off bl_power=4 fb_blank=4`。末尾 `❌ boot_b 未确认 BOOT_SUCCESSFUL` 是 `mark_successful` 的 `slot-attr.py`（缺 `partlun.py`）匹配失败，`qbootctl -m b` 实际打印 already/marked successful ⇒ boot_b succ 状态**待复核**。
2. **E8-F v3 aarch64 已构建（已构建 / 未上机 / 未部署）**：`device/out/droidloom-74-e8f/runtime-bins/`（同源最小 pair，PITFALLS #630）：
   - `droidloom-supervisor` 3,246,144 B sha256 `c0d79c587f94f2337781d380a516b932613bb41751cbe3b373571a0e1e926c24`
   - `droidloomd` 6,388,600 B sha256 `d3178ca39643445c489d44120e528fae5ada788b409e672e80cf33a45e2681f6`
   - 构建记录 `device/out/droidloom-74-e8f/BUILD-INFO.txt`、`droidloom/local-patches/patches/droidloom-e8f-20261230/BUILD.md`；pristine 74 + 仅 E8-F 单补丁（`development.rs` 6d14ce99…）；宿主单测 1 passed、static check PASS；A/B 符号面仅新增 `provide_selinux_file_appearance`/`create_read_only_placeholder`/`File::set_times`；max GLIBC 2.39 ≤ 设备 2.41；产物目录新建未覆盖 `device/out/droidloom-74/`。
3. **锁纪律**：取样完成时取得过设备锁的 `device-lock-zuxos-sample` 子代理被停止；停止时设备已回到 Linux `_b`、锁已释放（现 free）。按用户“现在有 peer、需要 Linux、不抢锁”，本轮**不再取锁、不做 E8-F 部署**；部署留待安静窗口或用户指示。设备 `/tmp` 可能有该窗临时脚本残留（**未上机核实**，下次持锁窗顺手清）。

### 状态总账（更新）

- 20059 因果链：**已实证**（静态判定点 + cell 窗 3 运行期路径 + `.so.hkr` 正文 `-1 / 0` + ZUXOS clean-exit 时间戳读数）。
- E8-F v3：**已构建**、**未上机**、**未部署**（待安静窗口部署 + fg 三判据 + bg 阴性对照）。
- 其余：`+628` 字节写入点/语义、`/selinux_version` 调用方代码点、boot_b succ 复核、设备 `/tmp` 残留：**未证实/待复核**。E9/E10/E3：**未上机/未部署**。

> **2026-12-30 晚更新（设备窗已执行）**：E8-F v3 单变量上机窗已完成（部署/读回/fg/回滚/bg/收尾，整窗持锁、已回滚、无 commit），结果见 `integrity/reports/limbus-droidloom-e8f-device-20261230.md`（数字先行：cell 读回 PASS（`load`/`enforce` stat rc=0、0444、atime=mtime=epoch 0）、fg `Root_Detection=1`/`ErrCode=20063`（20059 消失、msg 无 `-1 / 0`）/`Kill Process[20063]=1`/`kill_20059=0`/`dead_ms=3552`/`alive_at_60s=0`；回滚 READY + 读回 ENOENT；bg `Root_Detection=1`/`20059`/`-1 / 0`/`kill_20059=1`/`dead_ms=6704`；`.sealing_reports` 37→42 零写零删；`TMP_REMAINING=0`；屏态 PASS）。本文件以上数字未改。
