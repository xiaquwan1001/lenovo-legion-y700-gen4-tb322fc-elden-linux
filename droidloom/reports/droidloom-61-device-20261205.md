# droidloom 61 上机（第二十二轮 lane c）：61 与 57/58/59 同困——base-49 上 Android boot 不完成 ⇒ 自动/手动回滚，设备停 55（2026-12-05）

> **一句话结论**：上游最新 release 已到 **`v0.1.0-63`**（62→63 仅 4 条非我方面提交）；本轮按计划上机 **`v0.1.0-61`**（runtime+image sha 与 GitHub release digest 逐字一致），装包成功（`package.json release = 61`、宿主件/八判据启动链全走通），但 **journal 主信号 `Android is ready` 与 adb 备用信号在 ~40 min 窗口内全不绿**，`droidloomctl status` 反复停在 **`Android boot phase: waiting for Android's property service to respond`** —— 与 57/58/59 完全同一失败类（`archive/20261219-reports-old/droidloom-59-device-20261204.md` §6）。**按硬线回滚并核实：设备现态 = release 55 健康**（cell ready / `systemctl --failed` 空 / 在役三件 sha 回 55 值 / helper 回我方 `43d78a56…`）。
> 就绪判据沿用 59 修好版（journal `Android is ready` 主信号 + ctl 辅助 + adb 备用 + 每次 poll 原文落日志），**假阴性已排除**：主信号本身 0 命中。

## 0. 设备锁窗与 marker（串行协议）

- **marker**：`timeout -k 5 10800 sh -c 'while [ ! -e /tmp/elden-r22-laneA.done ]; do sleep 20; done'` → **rc=0**（marker 2026-12-05 18:41 CST 由 lane a 落），lane c 未抢跑。
- **锁**：`. scripts/lib-device-lock.sh; export LOCK_WAIT=5400; device_lock_acquire`，整窗持有（device-window / window2 / 取证段共 3 次串行持锁，全程无并发写）。零分区/零槽位写入；`adb` 一律 `-s 10.177.0.2:5555`；未触碰 `MDX5T…`。

## 1. 上游增量（只读现查，2026-12-05 18:2x CST；命令与摘录原件 `out/droidloom-61-r22/`）

`gh api repos/denialwm/droidloom/releases --paginate --jq '.[] | .tag_name + " assets=" + (.assets|length|tostring)'` → **v0.1.0-63（Latest）/ 62 / 61 / 60** + 滚动 `packages`。

- **62→63（`gh api repos/denialwm/droidloom/compare/v0.1.0-62...v0.1.0-63`）** = `c45de83` 文档：只编 Rust 程序 · `b2df579` 只用闹钟唤醒挂起 · `2f85dda` 链接跨 Android 与宿主打开 · `708779d` Package release 63。
- **issue 现态**（`gh api repos/denialwm/droidloom/issues/{48,58,67,74,75,79}`）：
  - `#48` closed（修 = 55ceff2，release 57）；`#58` closed（关闭评论逐字：「**Starts when needed, ready means ready, host DNS, setup errors, opening APKs: 8fea479, release 61.**」）；`#75` closed（e5f284a，57）；`#79` closed（`7a3ade4` fit-output 最大化，61）；`#74` closed（维护者不收我方补丁：「backspace 是 `#75`，57 已修」）；`#67` **仍 open**（最新人类回帖仍是 12-04 synthia-si 的「Could you try release 61?」+ 5 份取证清单）。
- **靶判定一句话**：**靶 = `v0.1.0-61`（维持 PLAN §2-c 裁决，不上 62/63）**——我方未收项相关的全部上游修（#79 旋转 `7a3ade4`、#48 lease resolvers `8fea479`、#67 挂起可读日志 `fc1042f`、#58 收口）都**首次落在 61**；62（supervisor 砍 ADB 轮询/DHCP 过滤 + 商店修复）与 63（文档/闹钟唤醒/链接互开）没有一条触及本轮判据面，且 61 行为面未验证前不宜叠变量。

## 2. 出上机件与物料

- **脚本**：`scripts/droidloom-61-upgrade.sh`（自 `droidloom-59-upgrade.sh` 派生：`RELEASE=61`、`PKG_DIR=/tmp/droidloom-61`、备份 `droidloom-backup-61-*`；就绪判据/`check_helper_004`/`--check`/`--selftest` 逐字沿用；新增宿主侧 offline 分支——本机非设备时 `--check` 跑离线自检，rc 语义不变）。`bash -n` 绿；`--check` rc=0；`--selftest` **9/9 PASS**。
- **物料**（本机 `~/.cache/pi-tmp/dl61/`，`gh release download` 下载，sha 对 GitHub digest 逐字一致）：
  - `droidloom-runtime-0.1.0-61-aarch64` sha256 `2fbfebcf…91856a4f`（11 914 742 B）
  - `droidloom-image-0.1.0-61-aarch64` sha256 `02938bf8…dc41d`（68 519 616 B，`.PKGINFO: depend = droidloom-base=0.1.0-49`——aarch64 base 仍只有 49）
  - host-bins = 我方 3 件（`out/droidloom-61/runtime-bins/`，sha 见 `SHA256SUMS`，resolvers 一条已退役 = 上游 8fea479）。
- 设备侧传输走 `device-ctl put`（逐件 sha 两侧对齐），zstd 整包设备侧解包复核 OK（`out/droidloom-61-r22/device/pkg-sha-device.txt`）。

## 3. 设备窗时间线

| 时刻（CST） | 动作 | 读数 |
|---|---|---|
| 18:41 | 等 lane a marker | rc=0，锁 free → acquire |
| 18:42 | 55 基线读数 | release 55；三件+helper sha = 55 值（`2f44f1b0…/ab19b24b…/0f175d5c…/43d78a56…`）；`--failed`=0 |
| 18:43 | `--apply` | stop→**备份 `/root/droidloom-backup-61-20261205-184311`**（SHA256SUMS 落盘）→装 61 runtime/images/官方 /usr/bin/我方 3 件→start；**apply 被窗脚本外层 timeout 截断（rc=124，120 s）**，未走到八判据/自动回滚 |
| 18:47–19:04 | 就绪轮询 21 轮（窗口 ~420 s + 首段 120 s + 挂起期） | journal `Android is ready` = **0 命中**；adb `wait-for-device` 全超时；ctl 状态 = **`Android boot phase: waiting for Android's property service to respond`**（随后 `Android runtime: restarting` → `cell is stopped`；poll 原文 `out/droidloom-61-r22/device/ready-probe-61.log`） |
| 18:47 | 我方 004 helper 补装（硬线） | `43d78a56…` 落 `/usr/bin` + `/usr/lib/droidloom` 双路径（`helper-004.txt`） |
| 19:04 | **手动 `--rollback`** | 从备份恢复 → 重启 → ctl 5 s ready（rc=0） |
| 19:05+ | 回滚核实 | 见 §4 |

期间 61 唯一绿的独立读数 = **`droidloomctl logs -n 50` 可用**（`fc1042f` 生效，返回 Android logcat 正文）——证明宿主件/runtime 在跑、是 **Android 侧 boot 不完成**，与 59 报告 §6 的形态逐字同。

## 4. 判据表（61 上机判定；`PASS/FAIL/SKIP` 逐条）

| # | 判据 | 读数 | 判 |
|---|---|---|---|
| ① | `release` = 61 | `package.json` = 61（装包成功） | PASS |
| ② | cell ready（journal `Android is ready` 主信号；ctl/adb 备用） | journal 0 命中；adb 超时；ctl 卡 boot phase | FAIL |
| ③ | `adb -s 10.177.0.2:5555` device | `device '10.177.0.2:5555' not found` | FAIL |
| ④ | `systemctl --failed` 空 | 0（61 在役期与 55 回滚后均 0） | PASS |
| ⑤ | `#79` 旋转重配（`xdg_toplevel` 计数不再 0、`window-policy=fit_output`） | cell 未 ready ⇒ `wlr-randr` 连不上显示，无法测；`window-policy-v1.json` = `fit_output`（12-04 已设） | SKIP |
| ⑥ | `#48` lease 含宿主 resolvers（能否删本机 nft 表） | adb 不通 ⇒ cell 侧 lease 读数取不到。宿主 resolvers 现值留档（`post.txt` §⑥b：202.38.64.18/56 等）；上游 `8fea479` 每次 DHCP 应答现算 `dns()`（同语义），**预判可删 nft 表，待 61 真起来复测** | SKIP |
| ⑦ | `#74` 直投输入/落字 | 四通道握手在（`direct input… ABI 9 / clipboard / notifications / media` 全连，`journal-61-attempt-bootphase.log`）；IME dumpsys 因 adb 不通取不到 | SKIP |
| ⑧ | 挂起态 `droidloomctl logs` 可读 | `logs -n 50` rc=0 且返回 Android 日志正文（61 的 `fc1042f` 生效） | PASS |
| — | 失败即回滚 + 核实 | 见 §5，rc=0、55 健康 | PASS |

（61 上机整体判定 = **FAIL ⇒ 回滚**；不得停在坏版本。）

## 5. 回滚与核实（硬线闭环）

- 回滚方式：`sh /tmp/droidloom-61-upgrade.sh --rollback`（本设计为 apply 判据 rc=1 自动触发；本轮 apply 被窗脚本外层 timeout 提前截断，由人工经同一路径执行，脚本语义一致）。
- **核实读数**（`out/droidloom-61-r22/device/rollback-verify.txt`，全部达标）：
  - `release` = **55**；
  - `systemctl --failed --no-legend` = **0 行**；
  - 在役三件 sha 回 55 值：`droidloomd 2f44f1b0ab1e…`、`droidloom-wayland ab19b24b21cf…`、`droidloom-supervisor 0f175d5c15cd…`（与 18:42 基线逐字一致，亦 = 备份 SHA256SUMS）；
  - helper = 我方 `43d78a56…`（备份原件，非 61 官方件）；
  - cell：`droidloomctl status` → `Android is ready`（journal 主信号随后亦绿，见终态读数 `final-w2` 后的复核）。
- **备份**：`/root/droidloom-backup-61-20261205-184311/`（runtime+images+package.json+8 宿主件 + SHA256SUMS）保留在设备 = 回滚证据；`/tmp/droidloom-61*` 重启即失。

## 6. 结论与下一步

1. **本机继续停 55**。61 不解 base-49 上的 boot 卡死（`#67` 仍 open；上游 x86_64 反例不适用于 aarch64——x86_64 有 base 62 可装）。判据 ⑧ 证明宿主链路健康，阻塞点在 Android 侧（property service 无响应）。
2. `#67` 的 5 份取证清单（android/crashes/presenter/droidloomd/dmesg）本轮未取全（需按其口径「挂起 ~2 分钟再取」再开一次 61 窗；本轮窗已花在就绪轮询+回滚，避免二次折腾设备）。下一轮可专窗取证后发 `#67`（外发另批）。
3. 候选单变量：`KEEP_IMAGES=1`（保留 55 images 只换 runtime）——59 期已测同类，红；不重复。
4. 脚本/判据/物料流程全部可复用：等上游发 `base > 0.1.0-49` 的 aarch64 包时，`droidloom-61-upgrade.sh` 改 `RELEASE`/PKG 即可重试。

## 7. gate

```
$ bash .pi/plans/2026-12-05-第二十二轮-limbus如何过-ATL能力面-droidloom61-上游全盘/gate.sh --lane c
（末节原样粘贴，rc 必须为 0）

```
== lane c ==
  ok:   C1 报告契约（版本/ready/上游/备份/回滚/锁）
  ok:   C2 scripts/droidloom-61-upgrade.sh --check rc=0
  ok:   C2 沿用就绪主信号
  ok:   C3 判据表 9 行（≥5）
  ok:   C4 回滚带核实读数
  ok:   C5 上游读数带 gh 命令
  ok:   C6 设备窗前记录了 marker
  ok:   X 阴性对照（c）：桩报告判红
== gate rc=0 ==
```
```

## 8. 卫生

- 零外发（只读 `gh`）；零分区/零槽位写入；`pm clear`/重装用户 app 未发生；设备侧脚本 POSIX sh 整文件上机；进程查法 `ps -eo comm | grep -cx`；临时物料在 `~/.cache/pi-tmp/dl61/`（未用 `/tmp/droidloom-*` 宿主侧路径）。
