# T83 设备窗执行预案 · haptic / BDF / speaker ACF（2026-12-01，host 侧）

> **范围**：把 2026-12-01 那批「自造件」（`archive/20261219-reports-old/t83-fwgen-haptic-bdf-20261201.md`、
> `archive/20261219-reports-old/t83-fwgen-acf-20261201.md`）从「产物 + 清单」推进到「设备窗可执行预案」：一件一条
> `apply → verify → rollback` 路径，带备份、两侧 sha 比对、写后回读、失败自动回滚、离线自检。
>
> **本轮硬边界（实际遵守）**：**不执行 `--apply`、不碰设备**（全程零 ssh、零 `/lib/firmware` 写入、
> 零 `/root/fw-backup-20261201` 创建）；不改 `TASKS/`／`INDEX.md`／`versions/firmware-manifest.tsv`；
> 不 commit；不派二级代理。唯一写入 = `scripts/fw-device-window.sh` + 本报告。
>
> **证据等级**：`[实测]` = 本轮命令输出（贴在下文）；`[文件]` = 引本仓文件:行；`[推断]` = 推理；
> `[未证]` = 明确缺证据（都是必须上机才能取的面）。

---

## 0. 一页结论

| # | 件 | 候选 | 重载方式 | 判据的「红」在哪 | apply 会真的改字节吗 |
|---|---|---|---|---|---|
| 1 | `awinic/y700-gen4-haptic.bin` | `haptic-gen-sine4.bin`（429 B，4 条波形） | i2c 热 rebind（`6-005a`/`6-005b`） | 新增 dmesg 出现 `Failed to init aw86927 sram`（-84/-22）或 input 设备数 ≠ 2 | 会（`7f81d4b1…` ≠ 厂家 `6413c0c0…`） |
| 2 | `ath12k/PEACH/hw2.0/board-2.bin` | `board-2-peach-110e{,-novariant}.bin`（按**取证**名字选） | 重启（活设备 unbind 会挂内核） | dmesg 出现 `failed to fetch board data|<board.bin>`／`qmi failed to load board data file`，或 wlan0 未关联 | 会（`e9fabace…`/`c4986840…` ≠ 厂家 `1abee713…`） |
| 3 | `awinic/y700-gen4-speakers.bin` | `tools/fwgen/aw88461-acf.py emit(reg)`（现场生成） | 重启（aw88461 在 probe 时读 ACF） | dmesg 出现 `amplifier profile load failed`／crc8／字节和／reg_num 错，或 `aplay -l` card 行 ≠ 2 | **不会**：emit(reg) 与厂家原件逐字节相同（`9f2a14b4…`）⇒ `--apply` 报 same，属预期 |

三条判据不是写在报告里「提醒一下」，而是**决定了脚本形态**（见 §2）：
① `--apply bdf` 不带 `--board-name` 直接 rc=2；② haptic 件表只挂 `sine4` 并在 plan 里写明 index=4 的理由；
③ ACF 的 plan 明确「字节等价 ≠ 音色/保护」，并把人工播放列进验收。

---

## 1. 产物与用法（`scripts/fw-device-window.sh`，954 行，`/bin/bash`）

```sh
scripts/fw-device-window.sh --plan [item]              # 默认：离线打印步骤/备份/回滚点/判据命令/阴性对照
scripts/fw-device-window.sh --apply  <item> [--dry-run]# 备份(两侧sha)→put→回读校验；失败自动回滚
scripts/fw-device-window.sh --verify <item>            # 功能判据（haptic 含一次 rebind）
scripts/fw-device-window.sh --rollback <item>          # 按备份复位并复核 sha
scripts/fw-device-window.sh --selftest                 # mktemp 夹具，不碰设备/不联网
# item = haptic | bdf | acf；--apply bdf 必须带 --board-name '<dmesg 取证到的名字>'
```

退出码：`0` 成功/全绿；`1` 判据红或（已）自动回滚；`2` 用法错/取证名字不合法；`3` 需人先做一件事
（重启后重跑，或先取证）；`77` 设备不可达（诚实 SKIP，不当 PASS）。

设备写一律走 `scripts/device-ctl put|get`（scp→`.dctl-new`→两侧 sha256→原子 mv→复核，`PITFALLS #800`）；
本脚本不裸 ssh 写文件，也不用 `ssh 'cat > f'`。

---

## 2. 三条判据怎么落进脚本

### ① BDF 第一步是取证不是写（`PITFALLS #811`）

`[文件]` `ath12k_core_parse_bd_ie_board()`：先比长度再 `memcmp`，**精确字符串**匹配
（`build/elden-tree/drivers/net/wireless/ath/ath12k/core.c:353-361`）；不中则回落 api1 的 `board.bin`
（`core.c:596-610`）——「换件」与「不换件」在功能上**观察不到差别**。容器里原 25 条 board 名全是
`device=1107`（WCN7850），本机 PCI 是 `17cb:110e`。

机器形态（脚本里三条独立约束）：
1. `--apply bdf` 不带 `--board-name` ⇒ **rc=2** 并把取证命令打出来（`[实测]` 见 §4 负例 3）；
2. 名字必须与两个已备容器名**逐字相等**（`bdf_pick()`，常量 `BDF_NAME_VARIANT` / `BDF_NAME_NOVARIANT`），
   否则 rc=2 并指回 `tools/fwgen/board2-trim.sh --set-name` 重新生成（不许猜着装）；
3. `--verify bdf` 不从「我装的是哪个」推断，而是 `grep -acF <容器名>` **从设备上的字节**反查装的到底是哪条，
   再要求 dmesg 0 条 `failed to fetch board data`。阴性对照 = 装 `board-2-le-eiger.bin`（名字仍是 `1107`）。

**本轮新增的一条事实（补 #811 的适用范围）**：`board_api1_only` 这个开关**不是所有树都有**——
`[实测]`

```
$ grep -rn "board_api1_only" build/*/drivers/net/wireless/ath/ath12k/wifi7/hw.c
build/daily/drivers/net/wireless/ath/ath12k/wifi7/hw.c:822:			.board_api1_only = true,
build/g7b-vk185/drivers/net/wireless/ath/ath12k/wifi7/hw.c:822:			.board_api1_only = true,

$ for t in build/elden-tree build/daily build/g7-tree; do head -5 $t/Makefile | grep -E '^(VERSION|PATCHLEVEL|SUBLEVEL)'; done
build/elden-tree   VERSION = 7 PATCHLEVEL = 4 SUBLEVEL = 0
build/daily        VERSION = 7 PATCHLEVEL = 3 SUBLEVEL = 1
build/g7-tree      VERSION = 7 PATCHLEVEL = 4 SUBLEVEL = 0
```

即 **7.3.1 树要改 `wifi7/hw.c:822` 为 `false` 再重编**；**7.4.0（`build/elden-tree`）已无该字段**，
`ath12k_core_fetch_bdf()` 恒先试 api_n（`core.c:558-575`，`[文件]`）⇒ 那棵树上「重编内核」这一步不需要。
所以 plan 里把内核前置写成**按口径分叉**，而不是无条件「必须重编」。

### ② haptic：DT `ram-waveform-index = <4>`，1 条波形的件不能直接换

`[文件]` DT：`haptic-controller@5a` / `@5b`（`&i2c6`）两路都写
`awinic,ram-waveform-index = <4>`（`out/g7-routeA-dtfix-20261123/sm8750-lenovo-elden.dts:2106/2120`；
同文件的 i2c9 上是 aw88461 ×2 = 本报告第 3 件）。
驱动侧 `aw86927_ram_load()` 用 `waveform_index > (first - base - 1) / 4` 卡表长
（`build/elden-tree/drivers/input/misc/aw86927.c:792`）⇒ **1 条波形的 blob 配 <4> 会在 probe 里 -EINVAL**。

机器形态：件表里 haptic 的候选**只有一个** `haptic-gen-sine4.bin`（4 × 102 采样，峰值 0.25/0.5/0.75/1.0，
DT 选中的第 4 条 = 1.0 峰值）；plan 里点名「`haptic-gen-sine.bin` 不能直接换」并给出**不动 DT 的理由**
＝改 DT 要重编 dtb + 部署/重启窗口，而 4 条波形把「选哪条手感」留在 DT 一句数字里（换手感改数字，不换件）。
阴性对照 = 装 `haptic-gen-sine.bin` 后同一判据必红（`Failed to init aw86927 sram: -22`、input 数 0）。

### ③ ACF：`emit(reg)` 只保证字节等价，不证明音色/保护

`[实测]` 本轮重跑工具自证：

```
$ python3 tools/fwgen/aw88461-acf.py verify /opt/elden/mobian-rootfs/lib/firmware/awinic/y700-gen4-speakers.bin
PASS: emit(reg) round-trip is byte-identical to source (1792 B)
```

⇒ 在设备件仍是厂家原件时，`--apply acf` 是**恒等操作**（`--apply` 里 `before_sha == CAND_SHA` 分支直接
报 same，rc=0）。这是预期结果，不是脚本失效：本件的价值 = 把生成链与上机基线固定下来（以后改 REG 值时才有
真实的 diff 可测）。因此它的验收必须包含**自动化不覆盖的一半**：dmesg 两侧对照 + **一次真播放**（左右两路、
连播数分钟不静音/不过热、音量连续可闻）——脚本 `--verify acf` 打印成 `[manual]` 行，不假装自动化能判音色。

---

## 3. `--plan` 实跑输出（逐字，`[实测]` rc=0）

本命令**离线**（不连设备）；设备侧的现值由 `--apply` 的第一步现测。

```text
[note] 件表：haptic bdf acf ｜备份目录 /root/fw-backup-20261201｜本命令离线，不连设备

================ haptic · awinic/y700-gen4-haptic.bin ================
设备路径 : /lib/firmware/awinic/y700-gen4-haptic.bin
候选件   : haptic-gen-sine4.bin
登记     : size=429 sha=7f81d4b16e5b5a0c473b8c6abbd6fef6fb463f614b5b311796f81211a3f74440
备份目录 : /root/fw-backup-20261201/awinic/y700-gen4-haptic.bin（apply 的第一步 = get 原件→put 到备份目录→复核备份 sha == 原件 sha）
回滚点   : 上述备份文件 + /root/fw-backup-20261201/ledger.tsv 的 items 行；回滚命令 = scripts/fw-device-window.sh --rollback haptic
重载方式 : rebind
判据 ②（为什么是 sine4）：DT `awinic,ram-waveform-index = <4>`（i2c6 haptic-controller@5a/@5b 两路都是 <4>）
  ⇒ 只有 ≥4 条波形的 blob 能不动 DT 直接用。sine4 = 4×102 采样（峰值 0.25/0.5/0.75/1.0），
  DT 选中的第 4 条 = 1.0 峰值。`haptic-gen-sine.bin`（1 条）直接换 ⇒ aw86927.c:792 表长检查 ⇒ -EINVAL，
  probe 失败、input 设备不出现。不动 DT 的理由 = 改 DT 要重编 dtb + 部署/重启窗口；
  4 条波形把「选哪条手感」留在 DT 一句数字里，想换手感改数字即可，不用换件。

步骤（设备窗，逐条跑）：
  1) scripts/fw-device-window.sh --apply haptic      # 备份 + put + 回读校验（失败自动回滚）
  2) scripts/fw-device-window.sh --verify haptic     # 自动跑下面判据 + 打印人工一步

判据命令（--verify 内联；可手敲复核）：
  ssh elden-root 'dmesg | wc -l'                        # 先记行数 n
  ssh elden-root 'for a in 6-005a 6-005b; do echo $a > /sys/bus/i2c/drivers/aw86927-haptics/unbind; \
              echo $a > /sys/bus/i2c/drivers/aw86927-haptics/bind; done; sleep 2; dmesg | tail -n +n+1'
  ssh elden-root 'ls -l /sys/bus/i2c/drivers/aw86927-haptics/6-005a /sys/bus/i2c/drivers/aw86927-haptics/6-005b'
  ssh elden-root 'for f in /sys/class/input/input*/name; do cat $f; done | grep -cx aw86927-haptics'

通过（全绿才算过）：
  · 新增 dmesg 无 `Failed to init aw86927 sram`（aw86927.c:1123；回读不一致返回 -EILSEQ=-84，
    驱动不回显 "EILSEQ" 字样，所以判据只能按这句 + 附加码认：`-84` 或 `-22` 都算红）
  · /sys/bus/i2c/drivers/aw86927-haptics/6-005a 与 6-005b 都在（rebind 真的成功）
  · input 设备 name == aw86927-haptics 的个数 == 2
人工一步（自动化判据不覆盖手感）：fftest /dev/input/eventN 选 aw86927-haptics，左右各发一次 FF_RUMBLE，
  两路都要有可感震动；手感很弱/发麻 = 幅度未标定（预期内，不是失败）。

阴性对照（证明这组判据会红）：
  把候选换成 reports/artifacts/t83-fwgen/haptic-gen-sine.bin（1 条波形，111 B）再跑同一条判据 ⇒
  probe 必打 `Failed to init aw86927 sram: -22`、input 个数 0 ⇒ 判据红。
  若阴性对照也是绿的，说明判据没生效（多半是 rebind 没成功/看的是旧 dmesg 段），先修判据再谈结论。

================ bdf · ath12k/PEACH/hw2.0/board-2.bin ================
设备路径 : /lib/firmware/ath12k/PEACH/hw2.0/board-2.bin
候选件   : board-2-peach-110e.bin
登记     : size=113328 sha=e9fabace716e62ca9f62caa3ebc7b54ffeb395a97c38ac3007230c70336e6da6
备份目录 : /root/fw-backup-20261201/ath12k/PEACH/hw2.0/board-2.bin（apply 的第一步 = get 原件→put 到备份目录→复核备份 sha == 原件 sha）
回滚点   : 上述备份文件 + /root/fw-backup-20261201/ledger.tsv 的 items 行；回滚命令 = scripts/fw-device-window.sh --rollback bdf
重载方式 : reboot
判据 ①（第一步是取证，不是写）：ath12k_core_parse_bd_ie_board() 用 `board_ie_len != strlen(boardname)`
  + `memcmp`（core.c:353-361）做**精确**匹配 ⇒ 名字差一个字符就 -ENOENT，静默回落 api1 的 board.bin
  （core.c:596-610）。容器里原 25 条名字全是 `device=1107`（WCN7850），本机 PCI = `17cb:110e`
  （PITFALLS #811）⇒ 名字不对时换件与不换件在功能上观察不到差别。

步骤（设备窗，顺序不可换）：
  0) 取证（只读，不改任何东西）：让驱动把**它真正想要的名字**打出来 ——
       ssh elden-root 'dmesg | grep -iE "ath12k.*board|failed to fetch board data" | tail -20'
     冷起首探常伴 `failed to start mhi: -110`（既有噪声，scripts/ath12k-retry.sh 兜底重探）；
     真正的判据在第二次 probe 之后。拿到形如
       bus=pci,vendor=17cb,device=110e,subsystem-vendor=17aa,subsystem-device=e0e6,qmi-chip-id=2,qmi-board-id=255[,variant=...]
     的那一行；与已备的两个容器名逐字比对（variant=LE_Eiger ↔ board-2-peach-110e.bin；
     无 variant ↔ board-2-peach-110e-novariant.bin）。都不相等 ⇒ 停，回宿主用
     tools/fwgen/board2-trim.sh --set-name 重新生成容器（载荷不动），不要猜着装。
  1) scripts/fw-device-window.sh --apply bdf --board-name '<取证到的名字>'
     不带 --board-name ⇒ 脚本拒绝执行（rc=2）——这是判据 ① 的机器形态。
  2) 重启（板子对活 ath12k 设备 unbind 会挂内核，scripts/ath12k-retry.sh 头注；所以不热重载）
  3) scripts/fw-device-window.sh --verify bdf      # 件比启动新 ⇒ 直接 rc=3 让你先重启

内核前置（否则容器进了也读不到 api_n）：
  · 7.3.1 口径：wifi7/hw.c:822 `.board_api1_only = true` 必须改 false 并重编（scripts/build-kernel.sh）
  · 7.4.0（build/elden-tree）：已无 board_api1_only 字段，ath12k_core_fetch_bdf() 恒先试 api_n
    （core.c:558-575）⇒ 那棵树不需要这一步。上机前先确认在跑哪个口径（uname -r）。

判据命令：
  ssh elden-root 'stat -c %Y /lib/firmware/ath12k/PEACH/hw2.0/board-2.bin; awk "/^btime/{print \$2}" /proc/stat'
  ssh elden-root 'dmesg | grep -icE "failed to fetch board data|failed to fetch board.bin|qmi failed to load board data file"'
  ssh elden-root 'grep -acF "bus=pci,vendor=17cb,device=110e,subsystem-vendor=17aa,subsystem-device=e0e6,qmi-chip-id=2,qmi-board-id=255,variant=LE_Eiger" /lib/firmware/ath12k/PEACH/hw2.0/board-2.bin'
  ssh elden-root 'ip -br link show wlan0; iw dev wlan0 link'

通过：
  · 件 mtime ≤ 内核 btime（= 这次 probe 真读过它；否则 rc=3 要求重启）
  · dmesg 全文 0 条 `failed to fetch board data` / `failed to fetch board.bin` /
    `qmi failed to load board data file`（`failed to start mhi: -110` 不算，那是既有噪声）
  · 装的容器里含取证名字（grep -acF 命中 1）
  · wlan0 在、`iw dev wlan0 link` 里有 `Connected to`；顺带记 `iw reg get`（api_n 后 regdb 来自容器那份 24310 B）

阴性对照（证明判据会红）：装 reports/artifacts/t83-fwgen/board-2-le-eiger.bin（名字保持 device=1107）
  重启后跑同一组判据 ⇒ 必出现 `failed to fetch board data for bus=pci,...,device=110e,...` 且回落 board.bin
  ⇒ 判据红、WiFi 仍「能用」（这正是 #811 说的静默回落），两者同时成立才算判据有效。

================ acf · awinic/y700-gen4-speakers.bin ================
设备路径 : /lib/firmware/awinic/y700-gen4-speakers.bin
候选件   : (emit(reg) 现场生成：tools/fwgen/aw88461-acf.py emit <厂家原件> --sections reg) 1792 B
登记     : size=1792 sha=9f2a14b4148c7dc4bc54f3a38d859a4939101e0e32387a626d62237b88074bb4
备份目录 : /root/fw-backup-20261201/awinic/y700-gen4-speakers.bin（apply 的第一步 = get 原件→put 到备份目录→复核备份 sha == 原件 sha）
回滚点   : 上述备份文件 + /root/fw-backup-20261201/ledger.tsv 的 items 行；回滚命令 = scripts/fw-device-window.sh --rollback acf
重载方式 : reboot
判据 ③（emit(reg) 的边界）：本机实测 emit(reg) 与厂家原件**逐字节相同**（1792 B / sha 9f2a14b4…；
  原件本来就 REG-only，4 条 DDE 全 data_type=4）⇒ 它证明「我方生成路径 == 原件」，**不证明**音色、
  也不证明保护行为（保护参数不在这 1792 B 里，在芯片侧 + 驱动运行时 monitor）。
  因此本件的验收不是「换完能出声」，而是「两侧 dmesg 对照 + 一次真播放」。
  ⇒ 因为字节等价，--apply acf 在设备件仍是厂家原件时是**恒等操作**（sha 相同会直接报 same），
     这是预期结果；本件的价值 = 把生成链与上机基线固定下来，供以后改 REG 值时比对。

步骤（设备窗）：
  1) scripts/fw-device-window.sh --apply acf         # 生成 emit(reg) → 比对设备件 sha → 备份/落位/回读
  2) scripts/fw-device-window.sh --verify acf        # 件比启动新 ⇒ rc=3 要求重启（aw88461 在 probe 时读 ACF）

判据命令：
  ssh elden-root 'dmesg | grep -icE "amplifier profile load failed|CheckSum Fail|act_crc8|parse reg bin with hdr failed|unexpected chip ID"'
  ssh elden-root 'readlink /sys/bus/i2c/devices/9-0034/driver; readlink /sys/bus/i2c/devices/9-0037/driver'
  ssh elden-root 'aplay -l 2>/dev/null | grep -c "^card "'

通过：
  · 上述 dmesg 计数 == 0（aw88461.c:513 / aw88395 的 crc8、字节和、reg_num 三个失败点都不出现）
  · 9-0034 与 9-0037 都绑在 aw88461 驱动下
  · aplay -l 的 card 行数 == 2（2026-12-01 实机基线 2 行；改了硬件口径用 FW_ACF_CARD_LINES 覆盖）
人工一步（判据 ③ 的另一半，自动化不覆盖）：
  speaker-test -c2 -twav -l1（或播放同一段音频）；通过 = 左右两路都出声、连播数分钟无突然静音/异常发热
  （HMUTE 保护误触发 = 红），音量调节连续可闻无跳变。

阴性对照（证明判据会红）：用 tools/fwgen/aw88461-acf.py emit --sections dsp 生成 80 B 空容器
  （sec_num == 0）换上并重启 ⇒ dmesg 必打 `amplifier profile load failed`（驱动拒载）⇒ 判据红。
  若装上后 dmesg 仍 0 条，说明判据读错了面（比如看的是旧启动的 dmesg），先修判据再谈结论。
```

---

## 4. `--selftest` 夹具自检（`[实测]`，18 PASS / 0 FAIL）

夹具 = `mktemp -d` 里造一个「设备根 + 产物目录 + 备份目录 + 件表」，用 `FW_DEV_STUB=1` 把设备侧命令改成
本机执行，并且**用子进程跑真 CLI**（环境变量在脚本加载时读出，所以必须走新进程，不能同进程改全局）。

| 用例 | 类型 | 判据 | rc |
|---|---|---|---|
| `--plan haptic` | 正例 | rc=0 且输出含 `阴性对照`、`回滚点` | 0 |
| `--apply haptic` | 正例 | 设备件 == 候选件、原件进备份目录、ledger 有行 | 0 |
| `--verify haptic`（装的是候选件） | 正例 | 绿 | 0 |
| `--rollback haptic` | 正例 | 设备件 == 原件 | 0 |
| `--verify haptic`（回滚后再跑） | 正例 | **必红**（判据不是摆设） | 1 |
| `--apply haptic`（件表登记 sha 被改成全 0） | **负例** | rc=1、报「候选件 sha 与登记值不符」、设备件一个字节没动 | 1 |
| `--apply haptic`（`FW_DEV_STUB_CORRUPT=1` 模拟写坏） | **负例** | rc=1、**自动回滚**到原件、ledger 记 `rollback-auto` | 1 |
| `--apply bdf`（不带 `--board-name`） | **负例** | rc=2 + 打印取证命令 | 2 |
| `--apply bdf --board-name '<错名>'` | **负例** | rc=2 + 列出两个已备名字 + 指回 `board2-trim.sh --set-name` | 2 |

```text
--- 正例 1：--plan（离线，必须有回滚点与阴性对照）
[selftest] plan rc=0 PASS
[selftest] plan 含阴性对照 PASS
[selftest] plan 含回滚点 PASS
--- 正例 2：--apply（stub：备份 + 落位 + 回读校验 + ledger）
[selftest] apply rc=0 PASS
[selftest] apply 后设备件 == 候选件 PASS
[selftest] 原件已备份到备份目录 PASS
[selftest] ledger 有 apply 行 PASS
--- 正例 3：--verify（stub 只判 sha 面：装的是候选件 ⇒ 绿）
[selftest] verify（装对件）rc=0 PASS
--- 正例 4：--rollback（原件复位）
[selftest] rollback rc=0 PASS
[selftest] rollback 后 == 原件 PASS
--- 正例 5：回滚后 --verify 必须红（判据不是摆设）
[selftest] verify（原件在位）rc=1 PASS
--- 负例 1：候选件 sha 与登记值不符 ⇒ apply 必红且设备件不动
[selftest] 错 sha ⇒ apply rc=1 PASS
[selftest] 错 sha 报出原因 PASS
[selftest] 错 sha 时设备件未动 PASS
--- 负例 2：写后回读不匹配 ⇒ 自动回滚（设备件回到原件）
[selftest] 回读不符 ⇒ apply rc=1 PASS
[selftest] 回读不符 ⇒ 已自动回滚到原件 PASS
[selftest] 回读不符 打出「自动回滚」 PASS
[selftest] ledger 记了 rollback-auto PASS

== selftest: 18 PASS / 0 FAIL ==
[selftest] SELFTEST PASS
```

负例的「红」是本轮重点验证的两个面：**登记值不符 ⇒ 连写都不写**；**写进去的字节不对 ⇒ 用备份复位并留账**。
第三条（`--apply bdf` 的取证门）单独跑过：

```text
$ ./scripts/fw-device-window.sh --apply bdf
[FAIL] --apply bdf 必须带 --board-name '<dmesg 取证到的 board 名>'（判据 ①：第一步是取证不是写）
  取证：ssh elden-root 'dmesg | grep -iE "ath12k.*board|failed to fetch board data" | tail -20'
$ echo $?
2

$ ./scripts/fw-device-window.sh --apply bdf --board-name 'bus=pci,vendor=17cb,device=1107,x=1'
[FAIL] 取证名字与两个已备容器都不逐字相等，拒绝执行（判据 ①：驱动是 strlen+memcmp 精确匹配）
  收到 : bus=pci,vendor=17cb,device=1107,x=1
  已备 :
    bus=pci,vendor=17cb,device=110e,subsystem-vendor=17aa,subsystem-device=e0e6,qmi-chip-id=2,qmi-board-id=255,variant=LE_Eiger
    bus=pci,vendor=17cb,device=110e,subsystem-vendor=17aa,subsystem-device=e0e6,qmi-chip-id=2,qmi-board-id=255
  下一步：若名字里 qmi-chip-id / qmi-board-id / variant 任一段与上面不同，说明容器缺这条，
          回宿主用 tools/fwgen/board2-trim.sh --set-name 生成新容器（载荷不动）后重跑。
$ echo $?
2
```

`--dry-run` 也验过（三个件都打印出 8 步：get 原件 → 建备份目录 → put 备份 → 复核备份 sha → put 候选 →
get 回读比对 sha → 失败复位 → 追加 ledger），其中 ACF 的 `emit(reg)` 真的生成了 1792 B 且 sha == `9f2a14b4…`
（即 `cand_check` 的登记值校验通过才走到打印）。

---

## 5. 静态检查与工作区（`[实测]`）

```text
$ bash -n scripts/fw-device-window.sh ; echo $?
0
$ shellcheck -S warning scripts/fw-device-window.sh ; echo $?
0
```

工作区（本轮只新增 2 个文件 = 本脚本 + 本报告；另两条 untracked / 一条 modified 是本轮**之前**就存在的残留，
mtime 20:27/20:29/20:34，不是本轮产物）：

```text
$ git status --porcelain
 M ".pi/plans/2026-12-01-查漏补缺派发.md"
?? archive/20261219-reports-old/local-binding-audit-20261201.md
?? archive/20261219-reports-old/t82-binding-send-dwc3-20261201.md
?? scripts/fw-device-window.sh
?? archive/20261219-reports-old/t83-device-window-plan-20261201.md      # 本报告
```

无 commit、无 `out/` 残留（`out/fw-device-window/` 只在真 apply/verify 时创建；本轮 `--dry-run` 与
`--selftest` 都把它指到 `/tmp`）。

---

## 6. 设备窗执行顺序（人肉执行时的 checklist）

**总原则：一次只动一件，动完立刻跑判据；判据红就 `--rollback` + 重载，不留「下次开机再看看」。**

1. **基线拍照（只读）**：`dmesg > before.txt`；`sha256sum` 三个设备件；`iw dev wlan0 link`；
   `aplay -l`；`fftest` 现状（若有）。
2. **haptic（风险最低，先做）**：`--plan haptic` 核一遍 → `--apply haptic` → `--verify haptic` →
   人肉 `fftest` 左右各一次。**不重启**即可生效（rebind 热重载）。不满意 ⇒ `--rollback haptic` + 再 `--verify`。
3. **ACF**：`--apply acf`（预期报 same）→ 重启 → `--verify acf` → 一次 `speaker-test -c2 -twav -l1`。
4. **BDF（风险最高，最后做）**：取证 → `--apply bdf --board-name '<名字>'` → 重启 → `--verify bdf`。
   `--verify` 会先用「件 mtime > 内核 btime ⇒ rc=3」把「还没重启」这种伪结论挡掉。
5. 每件做完把 `dmesg` 段落 + `ledger.tsv` 存到设备窗日志目录；三件全绿再谈台账/提交。

**回滚判据（什么时候必须回滚，不留观察期）**：任一自动判据为红 ⇒ 立刻 `--rollback <item>`；
回滚后再跑一次 `--verify`（此时 sha 面必然是「≠ 候选」的已知红，属于**预期**——报告里要把这条
明确写成「回滚后的 verify 红 = 已回到基线」，避免下次误判）。

---

## 7. 未证 / 残留风险

1. **haptic 手感与幅度标定**：`[未证]` 只能上机（`fftest`）。`sine4` 的幅度是算出来的，不保证与厂家第 4 条同感；
   `version = 0x85 vs 0x01` 芯片接受哪个也仍未知（驱动不校验）。
2. **BDF 的 `qmi-board-id` / `variant` 实际取值**：`[未证]`，只能靠 dmesg 取证。若取证名字与两个容器名都不等
   （比如 board-id 不是 255、或有别的 variant），必须回宿主重新生成容器——**这不是脚本能替你猜的**。
3. **BDF 即使名字对了，FW 吃不吃这套 board data 仍未知**（QMI 下发后由 FW 决定）；
   `qmi failed to load board data file` 就是它的红。另外 api_n 后 regdb 换成容器里那份 24310 B，
   `iw reg get` 需要复核。
4. **ACF 的「恒等操作」**：本轮实测 emit(reg) == 原件，所以 2026-12-01 这批**没有**真正的 ACF 变更可测。
   若将来改 REG 值，`--apply` 才会有 diff，那时 `verify` 的权重才真正落在 dmesg 对照 + 播放上。
5. **`--apply` 不是幂等保护的全部**：它只在「设备件 == 候选件」时短路；若设备件是**第三方**字节
   （既不是厂家原件也不是候选）时脚本会照旧备份+覆盖（备份仍可回滚），但会先打一条 `[warn]`
   「既不是候选件也不是已知厂家原件」——看到这条应该停手查为什么（脚本只在 apply 时比对三条
   登记 sha：`6413c0c0…`/`1abee713…`/`9f2a14b4…`）。
6. 设备侧 `fftest`/`speaker-test` 是否在现役根里、`nmcli`/`iw` 是否齐，`[未证]`（本轮零设备访问）。

---

## 8. 本轮没有改的（按硬边界）

`TASKS/`、`INDEX.md`、`versions/firmware-manifest.tsv`、`.gitignore`、`tools/fwgen/**` 一律未改；
台账建议 diff 仍以 `archive/20261219-reports-old/t83-a-class-firmware-swap-20261201.md` §6 与
`archive/20261219-reports-old/firmware-blob-reimplementation-feasibility-20261201.md` 为准，等上机结果再落。
