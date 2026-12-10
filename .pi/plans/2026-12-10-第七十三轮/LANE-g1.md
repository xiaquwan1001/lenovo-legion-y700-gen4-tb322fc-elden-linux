# LANE-g1 — OSK 复现诚实复盘（干净基线 vs T98 vs T114）— 2026-12-10

状态：**面 A 矩阵未完成（SKIP），设备已交还总管接手**（17:41）。报告 =
`.pi/sessions/subagent-artifacts/outputs/524e5a11-1e46-4cdd-b964-70bf04f41f5a/reports/osk-repro-stock-r73-20261210.md`（自包含）。
硬事实已锁死：面 A 跑在发行版原件上（phoc `0f2b6bd8…`=deb 包内件，三源一致，无 T98/T114 任何一行）。
未能出矩阵的原因链（都是设备侧环境坑，已逐个修但未跑完）：dash local 展开序、pkill -f 自杀、fifo 0644、
helper 多实例、phoc 死 inode、旋转屏坐标（Transform 270，实际逻辑 1013×634）、「0.2281=锁屏」判据错
（LockedHint=no，会话从未锁）、phosh.session 打包漂移。注入器 `scripts/osk-retrigger-probe.sh --selftest` PASS。
派工 = L0（第五次 steering 后定三构建面）。授权 = 每面 `systemctl restart greetd`
重拉一次会话（上限 4 次，L0 批复 2026-12-10；实际用掉 #1 #2 + 总管 #3）。

## 关键事实（决定实验设计）

- 上游 `v0.59.0`/`main` 的 `src/cursor.c` **没有** `im_activate` 调用；「按下即 activate」
  是本地补丁 **T98**（`patches-userland/phoc-t98-20261203/0001-input-method-activate-on-press.patch`）加的
  ⇒ issue #436 的「拖拽滚动时 OSK 反复弹起」预期只在「发行版 + T98」上复现。
- r72 的 divert「备份」`/root/bak-ux-r72/phoc-82c0c595-20261203` sha = `82c0c595…` =
  **T98 自编件本身**，不是发行版原件 ⇒ 基线必须取自 deb 包内件。
- 运行中的 phoc 不读磁盘新二进制 ⇒ 每面必须重启会话（L0 批复；不重启则换包无行为意义）。

## 三构建面

| 面 | phoc | phosh/phosh-common | stevia | 预期（收起 OSK 后拖 3 屏） |
|---|---|---|---|---|
| A | deb 包内件 sha `0f2b6bd8…` | `0.59.0-1+b1` / `0.59.0-1`（deb） | `0.59.0-1`（在役即发行版，先 `dpkg -V` 核） | **保持隐藏**（= guidog 反例成立） |
| B | T98 自编 `82c0c595…`（`out/phoc-t98-20261203/phoc`） | 同 A（stock） | 同 A | **弹起**（上报现象的真实来源；注：T98 件基于 v0.59.0+在役 7 commit，非纯 pristine，报告里写明） |
| C | T114 自编 `345d1e64…`（r72 在役件） | 恢复 `+elden7` | 同 A | 保持隐藏（T114 = 修 T98 副作用） |

## 基线取证清单（每面每包各采一次）

1. `dpkg-query -W` 版本串；2. 安装件 sha（`/usr/bin/phoc`、`/usr/libexec/phosh`、`/usr/bin/phosh-osk-stevia`）；
3. `dpkg -V phoc phosh phosh-common phosh-osk-stevia`（期望 A 面全空；B/C 面 phoc 故意红）；
4. `apt-cache policy` 四包；5. `dpkg-divert --list \| grep phoc` + `apt-mark showhold`；
6. `systemctl --user list-jobs`（重启前必须空）；7. 会话进程 PID + 启动时刻 + `phoc -v` 版本串。

## 复现矩阵

| 场景 | 客户端 | 前置动作 | 期望读数（A 面） | 证据 |
|---|---|---|---|---|
| s1 主 | gnome-text-editor（备选 gtk4-demo） | 聚焦文本区→OSK 弹→**Escape 收起**→拖拽 3 屏（3 段链式，每段 ~0.8 屏高，50 步×16 ms） | 拖拽期 Visible 恒 false | readings.log + vis-s1.log（0.15 s 稠密采样）+ 每段前后截图 + journal 片段 |
| s1b 阴性 | 同上 | 聚焦→OSK 弹→Escape 收起→**再 tap 同一输入框** | Visible false ⇒ 「点击请不出 OSK」缺口成立 | 同上（phase=retap） |
| s2 对照 | 同上 | 不聚焦输入框直接拖拽 | 恒 false | 同上 |
| s3 对照 | 同上 | 收起后等 60 s 再拖 | 恒 false | 同上 |
| s4 可选 | firefox | 同 s1 | 对照（文本输入路径不同） | 同上（缺 firefox 则 SKIP） |

判据真值 = `sm.puri.OSK0 Visible`；`--check`/`--selftest`（造红/造绿）在
`scripts/osk-retrigger-probe.sh`（selftest 已在本机 PASS）。

## 会话重启记录

`out/osk-repro-r73/session-restarts.log`（时刻/从哪面到哪面/重启前 jobs/重启后 pid+sha/成败）。
重启后闸：phoc PID 存在且 sha=刚装件、grim 出图、Visible 可读，任一不到即回滚。

## 收尾安全态

恢复 = phosh/phosh-common `+elden7`（debs 在 `out/phosh-t120-r73/pkg-elden7/`）+
phoc = T114 件 `345d1e64…`（divert/hold 原样保留）→ 重启一次 → `dpkg -V` + 双 sha 对比测试前读数。
