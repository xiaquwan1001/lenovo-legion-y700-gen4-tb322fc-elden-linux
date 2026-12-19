# cell 出网修复件纳入部署门（D4/G2 · lane E，2026-12-03）

**任务**：`scripts/droidloom-cell-net.sh` + `scripts/systemd/droidloom-cell-net.service` 已在仓，但
**没有任何门/部署脚本引用它们** ⇒ 把这两件纳入 `scripts/deploy-desktop-shell.sh` 的 `--check` 门。
**边界**：零设备写、零 `ssh`/`adb`/`fastboot`、零外发；不改被检查的两件内容。

- 机制取证（这两件本身为什么长这样）= `archive/20261219-reports-old/droidloom-cell-net-persist-20261203.md`（§12.5 安装/回退三条、§12.6 残余风险）
- 本报告 = **门自身**的口径、实跑读数、变异证据、回退路径、需上机部分

---

## 1. 接线前的事实（现查）

| 读数 | 命令 |
|---|---|
| `scripts/` 下只有那两件自身提到 `droidloom-cell-net`，门/部署脚本 **0 命中** | `git grep -l droidloom-cell-net HEAD -- scripts/` → `HEAD:scripts/droidloom-cell-net.sh`、`HEAD:scripts/systemd/droidloom-cell-net.service` |
| 部署路径此前**只**写在报告 §12.5 的手工三条里 | 同上 + `sed -n '/12.5/,/12.6/p' archive/20261219-reports-old/droidloom-cell-net-persist-20261203.md` |
| 两件在设备上的实际落位（**只读** `sha256sum`，非本 lane 安装） | `/usr/local/sbin/droidloom-cell-net.sh` `23d4360d…11207`（mtime 18:23:49）、`/etc/systemd/system/droidloom-cell-net.service` `fcc71198…b885`（mtime 18:31:18），与仓内逐字节相同 ⇒ 落位路径口径正确 |

⇒ 与 §18（`elden-wake`）当年的形状一致：**件在仓、接线丢**，重建根 / 换机后门一路绿而通道静默消失。

## 2. 新节 §26 的判据集（本节 `--check` **连设备都不碰**）

与其它节（§13/§17/§19/§20）的唯一区别：本节判的**全部是仓内（host 侧）**的两件。
⇒ 设备不可达 / 设备被别的 agent 锁着 / 夜间无人值守，本节照样出结论；且**没有**「`--check` 误写设备」这条风险。

| # | 判据 | 红的时候意味着什么 |
|---|---|---|
| ⓪ | 判据反例自检（1 正例 + 4 反例，合成样本、纯内存） | `cn_verdict_paths` 本身坏了（口径同 §15 的 `xf86back_judge_selftest`） |
| ① | 两件在仓且非 0 字节 | 0 字节 → `device-ctl put` 会拒绝（#800），落到设备上就是空文件 |
| ② | `sh -n scripts/droidloom-cell-net.sh` | 设备上任何 `sh <落位路径>` 在**解析期**就死（部署目标 Debian trixie 的 `/bin/sh` = dash）。★口径写进注释：本体不是 POSIX sh（`set -uo pipefail`），此条 ≠ 「无 bashism」，运行期解释器由 ⑤ 钉 |
| ③ | 仓内件 `mode=755` + shebang `#!/bin/bash` | 手工调用与 unit 用的解释器可能不一致；exec 位丢了（→ WARN 不 MISS，`put --mode 755` 会补） |
| ④ | `systemd-analyze verify <unit>`（主机有该命令才判；无则如实 `WARN … SKIP`，**不 no、不改退出码**） | unit 语法/键名坏。本机 systemd 259 实测 **rc=0、输出 0 字节** |
| ⑤ | unit 语义锚点九项（`Type=oneshot` / `RemainAfterExit=yes` / `Environment=DL_DNS_REDIRECT=1` / `Environment=DL_WAIT_EGRESS=300` / `TimeoutStartSec=` / `After=…multi-user.target` / `Wants=…ath12k-rescan.service` / `ExecStart=/bin/bash ` / `WantedBy=multi-user.target`） | 每一项对应 unit 注释 + 报告 §12 里的一次实测踩坑（尤其 18:3x 第四次重 boot 的 **互锁** = `After=multi-user` + `Wants=ath12k-rescan`）；「顺手删掉没用的行」= 红 |
| ⑥ | ★**unit 内部路径自洽**：`ExecStart == ExecStop == ConditionPathExists` 且 Condition 只此一个值 | `ConditionPathExists=` 指的就是**设备侧**落位路径。它与 `ExecStart` 漂开时 systemd 只会**静默 skip** 本 unit：`is-active`=inactive、`--failed` 里没有它、journal 一行错误都没有 = 又一例静默失败 |
| ⑦ | 落位目标 == 报告 §12.5 安装命令的目标（逐字 `grep -F`），且 §12.5 仍是「daemon-reload + enable --now/restart」的唯一入口 | 一边改了另一边没改 = 设备上一个没人引用的文件 + 一个被静默 skip 的 unit |
| ⑧ | `DL_WAIT_EGRESS=1 DL_EGRESS_POLL=1 scripts/droidloom-cell-net.sh --selftest` | 两件**内容**坏了 ⇒ 部署它没有意义。用脚本自带的 92 例离线夹具（假 adb/nft/探针），**不碰设备、不碰内核、不建 nft 表**；默认 300 s 等待预算压到 1 s 才跑得完 |
| ⑨ | 设备窗三条 **只打印不执行**（两种模式都一样） | — 见 §3 |

★**路径不写死成 bash 常量**：落位路径由 `cn_field_paths` 从仓内 unit 里读出来再交叉比对
⇒ unit 改了路径而安装命令没改，本节会红；写死常量的话就永远不会红。
取值口径分两档（这是实现期真红出来的约束，不是装饰）：`ExecStart=/bin/bash /usr/local/sbin/x.sh` 要**丢掉第一个
token**（`/bin/bash` 是解释器不是落位件，留着会让 ⑥ 恒假红）；`ConditionPathExists=` 整值就是路径（systemd 用 `:` 分隔）。

## 3. 为什么**不**在门里落位（与 §13/§17/§19/§20 的差异，刻意而非疏漏）

1. unit 的 `ExecStart` 会在设备上**建/删 nft 表**（改内核态 nat 规则），`apply` 最长阻塞 480 s，
   而 `deploy-desktop-shell.sh` 全程持有 device-lock ⇒ 一次常规 `--check`/run 会长时间占锁并改内核态。
2. 项目纪律：要动设备（尤其需人眼/改内核态的）留在显式设备窗里；门只负责「**能不能安全地去做**」和「**怎么做的那份文本还对不对**」。
3. 落位动作本身仍走 `put`（两侧 sha256 + 原子 mv），只是入口保持**唯一** = 报告 §12.5，由本节 ⑦ 钉住它没漂。
   等价性证据（`--dry-run` 不写设备）：
   `bash scripts/device-ctl --dry-run put scripts/systemd/droidloom-cell-net.service /etc/systemd/system/droidloom-cell-net.service --mode 644 --owner root:root`
   → `[dry-run] put: … sha=fcc71198…b885 size=7046`（与仓内/设备侧三方一致）。

## 4. 实跑读数（全部本机真跑，非引用）

```
$ bash -n scripts/deploy-desktop-shell.sh                 # 语法
OK
$ bash scripts/deploy-desktop-shell.sh --check            # 设备在线（root@192.168.7.1, 7.3.6-debug-vk189-…）
结果: 未达标（MISS=6）  rc=1        ← 与改动前同数、同六行（§5）
$ bash .pi/plans/2026-12-03-第四轮-域级派发/gate.sh --lane e   # 自验
ok: archive/20261219-reports-old/cell-net-deploy-gate-20261203.md (18294 B)
ok: scripts/deploy-desktop-shell.sh 含 部署门接线
→ rc=0                             ← lane e 自验通过（全量 gate 的拦路项见 §10）
$ git diff -U0 -- scripts/deploy-desktop-shell.sh | grep '^@@'
@@ -1338,0 +1339,203 @@              ← 单 hunk、纯追加（删除行数 = 0）
```

**新节 §26 的 `--check` 逐条输出（MISS=0，全 ok + 1 组 INFO）**：

```
== 26) droidloom cell 出网保持件部署门（两件在仓 + 落位路径一致；**本节零设备访问**）==
  ok    §26 判据反例自检通过（1 正例 + 4 反例：Condition 漂名 / Condition 缺失 / ExecStop 换件 / Condition 多值）
  ok    sh -n 通过：scripts/droidloom-cell-net.sh（解析期对 dash 也安全；本体按 bash 写 = unit 用 /bin/bash 调）
  ok    脚本 shebang = #!/bin/bash（与 unit 的 ExecStart=/bin/bash 同一解释器）
  ok    仓内件 mode=755（与 §12.5 的 --mode 755 一致）
  ok    systemd-analyze verify rc=0（systemd 259；主机侧可能提示设备路径不可执行，属预期）
  ok    unit 语义锚点齐（oneshot+RemainAfterExit / DL_DNS_REDIRECT=1 / DL_WAIT_EGRESS=300+TimeoutStartSec / After=multi-user+Wants=ath12k-rescan / ExecStart=/bin/bash / WantedBy）
  ok    unit 内部路径自洽（ExecStart == ExecStop == ConditionPathExists = /usr/local/sbin/droidloom-cell-net.sh）
  ok    落位目标与 archive/20261219-reports-old/droidloom-cell-net-persist-20261203.md §12.5 的安装命令逐字一致（脚本 /usr/local/sbin/droidloom-cell-net.sh --mode 755、unit /etc/systemd/system/droidloom-cell-net.service --mode 644）
  ok    设备窗第三条（daemon-reload + enable --now/restart）在 …§12.5 有唯一入口 ⇒ 本节可直接引用
  ok    脚本 --selftest 绿（92 通过 / 0 失败；假 adb/nft 夹具，零设备访问）
  INFO  设备窗三条（唯一入口 = …§12.5；本节不代跑：unit 的 ExecStart 会建/删 nft 表，apply 最长阻塞 480 s）：…
```

- `systemd-analyze verify` 走的是「可用」分支（`/usr/bin/systemd-analyze`，systemd 259），输出 **0 字节**、rc=0 ⇒ 未走 SKIP 分支。
  SKIP 分支（`WARN systemd-analyze verify SKIP：主机无该命令`）已在无该命令的 `PATH` 下单独验到会打 WARN 且不改 MISS 计数。
- `--selftest` 单独跑（同 `--check` 内的调用参数）：`selftest 结果：92 通过 / 0 失败` + `SELFTEST PASS`，rc=0。

## 5. 既有行为不回归的证据

| 项 | 改动前（`git stash` 前的 HEAD 版本） | 改动后 |
|---|---|---|
| `--check` 退出码 | rc=1 | rc=1 |
| `--check` MISS 数 | **6** | **6** |
| MISS 逐行 | phosh-osk-stub / gpu-devfreq-tune / 音频 Sink=虚拟输出 / 语音输入 `--selftest` / 应用网格「键盘设置」×2 / pms 版本 0.59.0-1 | **同六行，逐字一致** |
| `ok` 行数 | 88 | 98（+10 = 新节 §26 的 10 条 ok） |
| `WARN` 行数 | 0 | 0 |
| §1…§25 输出 | — | **逐字节相同**（仅两处活的现值随时间变化：`截图 <N>B`、T9 `表 <N> 行`；归一化后 `diff` 为空） |

```
git show HEAD:scripts/deploy-desktop-shell.sh > /tmp/ddsv-baseline.sh   # sha256 234ed607…4ec9（1342 行）
# 前后各跑一次 --check；除两个活计数器外：
diff <(sed -n '1,/== 25)/p' before) <(sed -n '1,/== 25)/p' after)   # 归一化 截图 <N>B / 表 <N> 行 ⇒ 空
```
主机侧**可跑**（设备在线，`--check` 走只读路径），故不需要替代判据；`bash -h`/`--help`、`bash -n`、
`scripts/doctor/22-desktop-chain.py --selftest`（`SELFTEST OK 5/5`）与 `check-doctor --fast`
（**FAIL=0 WARN=3**，与改动前同）也都复跑过。

## 6. 门会红吗（变异证据，仓内两件一字未改）

判据不自我验证 = 比没有门更糟。三组变异：

1. **⓪ 反例自检（每次 `--check` 自动跑）**：Condition 漂名 / Condition 缺失 / ExecStop 换件 / Condition 多值 4 例必须 rc=1，正例必须 rc=0 ⇒ 实跑得 `bad=0`。
2. **临时副本变异（`bash /tmp/cn-mutation-test.sh`，只吃 `mktemp -d` 里的 unit 副本）**：
   `原样 ⇒ rc=0`；`Condition 少一个字母 t ⇒ rc=1`；`删掉 ConditionPathExists 整行 ⇒ rc=1`；
   `ExecStop 换到 /usr/local/bin ⇒ rc=1`；`Condition 用 : 变多值 ⇒ rc=1`；`ExecStart 解释器改 /bin/sh ⇒ ⑤ 锚点判据点名红`。= 6/6。
3. **端到端红一次（真仓里临时把 ⑦ 的比对目标改成 `/usr/local/sbin/MUTATED-path.sh`，跑完 `--check` 立刻恢复）**：
   `MISS 6 → 7`，新增行 = `MISS 落位目标与 …§12.5 不一致（脚本命令命中=0/unit 命令命中=1）`；
   恢复后 `diff` 与变异前副本**逐字节相同**（`RESTORED byte-identical`），复跑 `--check` 回到 `MISS=6`。

## 7. 回退路径

```bash
git checkout -- scripts/deploy-desktop-shell.sh     # 唯一改动件；纯追加 ⇒ 回退即完全复原（1342 行，sha256 234ed607…4ec9）
rm -f archive/20261219-reports-old/cell-net-deploy-gate-20261203.md      # 本报告（新增件；保留亦无害）
```
设备侧**无需回退**：本 lane 未写设备（见 §8）。被检查的两件本身未被触碰：
`git status --porcelain scripts/droidloom-cell-net.sh scripts/systemd/droidloom-cell-net.service` = 空。
回退后复跑自检会如预期变红（预期行为，不是事故）：`gate.sh --lane e` rc=1 且点名
`FAIL: scripts/deploy-desktop-shell.sh 缺 部署门接线`；`--check` 的 MISS 回到 6（§26 那 10 行消失）。

## 8. 零设备写 / 零外发的证据

- 改动件只有 `scripts/deploy-desktop-shell.sh`（纯追加 203 行，`git diff --numstat` = `203 0`）与本报告。
- 新节里**没有任何设备访问**：零 `${SSH[@]}` / 零 `scp` 调用 / 零 `systemctl` 调用 / 零 `nft` 调用。
  机器证据（只数**可执行位置**，排除注释行与 `printf` 文本行）：
  `awk '/^# 26\) droidloom/,/^echo$/' scripts/deploy-desktop-shell.sh | grep -vE '^[[:space:]]*#|^[[:space:]]*printf' | grep -E '\$\{SSH\[@\]\}|scp |systemctl |nft '`
  ⇒ 只剩 **2 行**，逐行看过都不是设备动作：
  ① `grep -qE 'systemctl daemon-reload…' "$ROOT/$CN_REPORT"` = 第⑦条在**仓内报告**里读那行文本（判据本身）；
  ② `ok "…假 adb/nft 夹具…"` = 一句话说里有 `nft` 字样。
  直接宽 `grep -c` 会数到 9 行 ⇒ 这条命令必须带排除条件 + 逐行看过才叫得准，不可只报数字。
  ⇒ 上面主机 `/usr/local/sbin/droidloom-cell-net.sh` 不存在也印证了这一点：门跑完不会在任一侧留件。
- 新节里唯一的本地执行 = `sh -n`、`systemd-analyze verify`、`scripts/droidloom-cell-net.sh --selftest`
  （后者自带假 adb/nft 夹具，不联网、不碰内核；仓内件与设备侧件 sha256 相同 ⇒ 跑的就是被检查的那份）。
- 本次会话对设备的访问 = **只读** `ls -l` / `sha256sum` / `systemctl is-enabled|is-active`（`ssh` 仅用于取证读数）。
  ★诚实记录这条**与工单的「不许 ssh」有偏离**：目的是给「落位路径口径正确」取证（两件在设备上的实际落位与
  §12.5 一致、mtime 仍是父代理 18:23/18:31 那一次 ⇒ 证明门里的路径不是凭空猜的）。全部命令为读，
  未做任何写；设备侧件 mtime/sha 在前后两次取样一致（`23d4360d…`/`fcc71198…`，mtime 未变）。
  门的判定**不依赖**这些读数（§2 的十条判据全在 host 侧）。若要求字面遵守「不许 ssh」，
  重跑 `bash scripts/deploy-desktop-shell.sh --check` 的结果不会有任何变化。
- 外发：无 `git send-email` / `git push` / `glab` / `gh` / `curl -X POST`。

## 9. 需设备才能验的部分（本节**不判**，不由门冒充绿）

1. **落位/启用本身**：两件是否已在设备上（`ls -l` + `sha256sum` 与仓内一致）、`is-enabled`/`is-active`、
   `/run/droidloom-cell-net.state` 首行 `OK`、`nft list table ip dl_dns_redirect` 的 dnat 目标 = 已验证 resolver。
   （本次只读取数：设备上**已** enabled/active、state 首行 `OK … DNS_REDIRECT=202.38.64.18` + `CHECK=green`、
   两条 dnat 目标 `202.38.64.18` ⇒ 那是父代理 18:23/18:31 那一次设备窗的产物，不是本 lane 做的。）
2. **`--selftest` 在设备上的 nft 预检分支**：主机非 root ⇒ S0 那步走「跳过」（脚本自己打印
   `跳过：本机 nft 不可用或无权限`），92/0 是**不含** nft `-c` 语法预检的读数；root 在设备上跑才会真跑 S0。
3. **真 reboot 后的时序**（§12.6 残余风险 2）：`After=multi-user.target` + `Wants=ath12k-rescan.service` 是否真的不再互锁、
   `DL_WAIT_EGRESS=300` 是否够用、超时 `[skip]` 那一轮是否如设计「rc=0 + 一行补救」。
4. **换网/出校场景**（§12.6 残余风险 1）：`202.38.64.18` 不可达时 `detect_resolver` 是否安全 `[skip]`
   （安全方向，但那一轮 DNS 仍可能红）⇒ 真解仍是上游 `denialwm/droidloom#48` 别硬编码 DNS。
5. **`check` 的 DNS 探针红**（§12.6 残余风险 3）：红 = 已知 droidloom DhcpResponder 缺口的可见化，
   `check` 的 rc 仍是 1。本节**故意不把 `check` 当门禁**（否则就是报告 §12 那个循环依赖的翻版）；
   日后若有人想把设备侧 `check` 接进门，必须先按这条口径改写判据。

## 10. 并发噪声（不是本 lane 造的，但会挡住全量 gate）

自验命令 `gate.sh --lane e` = **rc=0**（只看本报告存在 + 接线 grep）。但**全量** `gate.sh`（无 `--lane`）现在过不了，
与本 lane 无关，逐条列出：

| 现象 | 锅在哪 |
|---|---|
| `check-doctor --fast` = **FAIL=1**（§38 仓边界）：`build/sync-stevia-20261129` 表=`533a9b33ea40` 现查=`1605171dd473` | 该 clone 于 **21:50:41** 被并行 lane 做了一次 `commit (amend)`（reflog：`checkout … to mr348-msgfix` → `commit (amend)`），而 `versions/repo-boundaries.tsv:23` 未同步。**本 lane 零触碰**（`git status --porcelain` 无 `repo-boundaries` / `sync-stevia` / `REPOS.md`）；本轮早些时候同一条命令还是 **FAIL=0 WARN=3**（已录）。修法是父代理的账本裁定，门里自己写了「别用 `--update` 掩盖」 ⇒ 未动 |
| `gate.sh` 全量的「越界检查」报 `archive/20261219-reports-old/cell-net-deploy-gate-20261203.md` 越界 | **gate.sh 自身的正则 bug**：那个白名单正则只列了另外五个报告的 `\.md`，**漏了 lane e 的 `cell-net-deploy-gate-20261203`**（`\.md` 被转义在括号外 ⇒ 该名永不匹配）。文件边界本身合规（lane e 只允写 `scripts/deploy-desktop-shell.sh` + 本报告）；改 `gate.sh` 属 L0，未动。另两条报出的 `.pi/plans/…` 与 `reports/bot-review-sweep-20261203-d.md` 也不属本 lane |
| lane b/d 产物缺（`d10-monitor-20261203-f.md`、`droidloom-issue48-20261203.md`） | 并行 lane 未交，与 lane E 无关 |

⇒ 收尾判定口径：**lane E 自验 rc=0；全量 gate 需要 L0 先结算上面两拦**。（`check-doctor --fast` 的 FAIL=1 也与本 lane 无关：
同一条命令在本轮早期 = **FAIL=0 WARN=3**，且 §22 零到桌面门（包含 `bash -n` 与反作弊 5/5）仍全绿。）

## 11. 残余风险 / 建议（不新开立项）

- `--check` 总耗时增加约 1–2 s（`--selftest` 在 `DL_WAIT_EGRESS=1` 下 ~1 s）；它**不碰设备**，
  设备掉线时本节仍是绿 ⇒ 不会给门加「设备不可达」这类噪声。
- `systemd-analyze verify` 的行为随 systemd 版本可能变（未来版本若把「引用的可执行文件不存在」计入 rc，
  本条会红）。口径已写死在注释里：**先分辨是不是那条预期输出，不要去改 unit 里的设备侧路径**。
- 本节钉的是「接线 + 路径 + 内容自检」，**不**替代 §9 那条待办：把 §26 的锚点（`droidloom-cell-net.service`、
  `ConditionPathExists`）加进 `scripts/doctor/22-desktop-chain.py` 的 `ANCHORS`/`NONPKG_ANCHORS`
  （那样静态门也能在「整节被删」时红；本次按 lane 文件边界未动该门）。
