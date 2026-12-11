# 第七十九轮一页读数（2026-12-11 18:5x–19:5x CST）

> 用户交办：① H43 可以关；② H41 立项本身复核（同 H42）；③ 今天处理**下游分叉 + 抬基线**；④ 邮件交给子代理（USTC 有回信）。
> 本文件 = 一页读数与指针；过程细节在每个分项报告里。**零新增下游功能补丁**（唯一设备写操作 = 把 phosh 降回更少的补丁面）。

---

## 0 一页数字

| 项 | 读数 | 指针 |
|---|---|---|
| **H43 关闭** | phoc#436：回帖 note **2963638**（`2026-12-11T11:03:47Z`，回读逐字相等，sha16 `773d32fdd1e95e33`）+ `state=closed`（`11:03:54Z`） | `out/gitlab-r79/SENT.md` |
| **H41 作废** | 两枚补丁都判「立项本身有问题」：docked = 上游语义包（`docked-manager.c:300-311`）；swipe-away = 与已作废 T126-A 同族且**对手指也生效**（拖 25% 松手即关窗） | `reports/h41-review-r79-20261211.md`、`PITFALLS #906` |
| **在役件减面** | phosh/phosh-common `0.59.0-1+b1+elden8` → **`+elden7`**；`/usr/libexec/phosh` = `573e57e1…`；`dpkg -V` 空；1×phoc+1×phosh；greetd active；hold 已补回 | 同上 §3 |
| **邮件分诊** | 窗口 785 封；**新信 16**（>10:20Z）；人类新信 **2**（Konrad，`oss.qualcomm.com`）；**需回 1 线程 / 2 封**（m8-mdss v6 的 1/3、2/3）；bot 新 1（非我方） | `reports/mail-triage-20261211-d.md` |
| **M8 回信已发** | `2026-12-11T11:32:27Z`（合并回两封；To = `konrad.dybcio@oss.qualcomm.com`，Cc 收窄到原线程三人 + arm-msm + dri-devel，理由 = 今日 devicetree/LKML 答复已达自定上限）；lore **dri-devel 5458 B / arm-msm 6209 B 两处命中**，正文 sha256 四处相同；`send-log.tsv` 已补记（否则明天频门少算 1 封） | `reports/m8-reply-r79-20261211.md`、`out/mail-r79/SENT.md` |
| **上游事实更新（已升格）** | 内容级复核通过：板 DTS `ca0eb21c2777` + board binding `65f5541efa94` + ADSP non-secure `6b032524be16` **都在 Bjorn `qcom-arm64-for-7.5-2` 的历史里** ⇒ **M3-DTS = 合入✅（维护者树取件）**；**v13 仍照投 12-21**（初判「作废」当日复核推翻：上游板文件无 `&iris`，且 blob `73f4452…` = v13 pre-image 逐字节同 ⇒ 零 rebase） | `reports/m3-dts-merged-check-r79-20261211.md` §4、`PITFALLS #908` |
| **频门修好** | `send-rate.py` 答复 3 封/天上限曾是**死代码**（拦截值没并进 `blocked_all` + 拒发分支缺 `return 1`）⇒ 已修，selftest **42 → 47 PASS / 0 FAIL**（新增走真实 CLI 的接线用例） | `PITFALLS #907` |
| **抬基线（今日实做）** | `versions/kernel-local-ledger.tsv` 加 **§2b M 档桶 33 行**，覆盖 7.4 树上 **132 个 M 文件**（此前只登记 4 行、且**没有任何门调用该台账**）⇒ 新门 **doctor §63**，A/M 双覆盖 0 缺 | `scripts/doctor/63-local-ledger.sh`、`scripts/kernel-local-ledger.py` |
| **门禁** | `check-doctor` **FAIL=0 / WARN=17**（收口前连跑 6 次全绿；§63 单跑 ≈0.14 s；`--staged-fast` FAIL=0） | 本节末命令 |
| **间歇红（待观察，非本轮引入）** | 收口中途出现过 1 次 `FAIL=2`（§42 的 `--help 缺 G3` + `X1 副本删 lib 引用后 A4 仍绿`），**单独跑 §42 = FAIL=0**、随后 6 次全量全绿 ⇒ 与 r78 记的「doctor 51 S1 负载下假红」同类（并发/临时目录面），记一笔不立新坑 | 本节 |
| **设备 idle ⇒ §49 A3 假红（环境面）** | 收尾时 `A3 日志不新鲜（ttyACM0.log 最后写入 19:53，阈值 600 s）`：fanout 进程活着（pid 1754）、写 `/dev/kmsg` 后日志立刻增长（**87431 → 87490 B，mtime 20:05:14**）⇒ 通道是通的，只是设备空闲时没有 printk。处置 = 收尾前发一条 kmsg 探针验证通道活性（只读探针，不写设备状态）；**不建议为此改门**（§49 守的是串口取证的静默假阴性），下一轮如需常驻绿可考虑「设备可达 + A4 绿时 A3 降 WARN」的立项 |

---

## 1 下游分叉 + 抬基线（今天的主线）

### 1.1 补上的缺口：M 档（上游已有文件上的改动）没有任何机检

- 事实：`git -C ~/elden-cache/wt/lts-74 diff --name-status v7.4-base..HEAD` = **158 文件（A 26 / M 132）**；
  `versions/kernel-local-ledger.tsv` 的 §2 只有 **4 行** symbol 级条目，而脚本头注释明写「M 档不在本门覆盖范围」，
  且全仓 `grep -rn kernel-local-ledger scripts/` **只命中它自己**（台账无门调用、可静默漂移）。
- 做法：① `scripts/kernel-local-ledger.py` 新增 **C5 M 档覆盖门**（§2 的 path 与 §2b 的 glob 双通道，
  `fnmatch` 匹配，§2b 为空则诚实 SKIP）；② 台账加 **§2b 按域 33 行 glob**（每行带 class + 为什么这域归这一类）；
  ③ 新门 `scripts/doctor/63-local-ledger.sh` 接进 `ALL` + `FAST`；④ glob 判别力自检（0 命中的 glob 打 WARN）。
- 自证（三层，全部实跑）：
  - `--selftest` **5/5**（含新增两例：§2b 命中 ⇒ 绿、§2b 漏 ⇒ 必红）；
  - 真实 7.4 树：`§1=26 §2=17 §2b=33 A覆盖缺=0 过期=0 M:覆盖缺=0`；
  - **负例**（把 `drivers/clk/*` 两行从副本台账删掉）⇒ **恰 5 个 FAIL**（`clk.c` + 4 个 `clk/qcom/*`）。
- 为什么值得做：每一次抬基线（S1 7.3.8 → S2 7.4-rc6 → S3 7.5）都要靠这份台账判「哪些件该删、哪些要按上游新形状重贴」；
  台账错一行 = 抬完基线功能回退（先例 `arm-smmu` 测宽补丁只活在临时 worktree，靠 check-doctor 才抓回）。

### 1.2 抬基线现态（本轮未改树）

- 在机 = **7.4-rc6 重贴件**（`7.4.0-rc6-debug-vk189-suspend-g06781135fc2d` = 树 `~/elden-cache/wt/lts-74` HEAD），S2 已上机并进 `boot_b`（`reports/s2-74-device-20261211.md`）。
- 下一步照方案：S3（7.5 发布后清 `wl2868c` / fastrpc non-secure / M6 若已取件）→ S4（永久本地台账 + 高危 hold 上游化）。
  本轮把 S4 的「台账可机检」与 S3 的「清件一条命令」都做完了：
  `scripts/baseline-cleanup-check.py`（K1 wl2868c / K2 ADSP fastrpc / K3 M6 DSI-PHY，四态
  可删/须留/无本地件/SKIP，B 侧参照可给工作树或 `repo@ref`——**不建 2 GB worktree**）。
  实测：7.4-rc6 上三件全「须留」（= 与方案一致，7.4 白送不了）；构造一个只含 wl2868c 的假上游 ⇒ K1「可删」且 **rc=1**（该动手了）。

---

## 2 设备与在役件（本轮唯一写操作）

| 件 | 变更前 | 变更后 | 判据 |
|---|---|---|---|
| `phosh` / `phosh-common` | `0.59.0-1+b1+elden8` | **`+elden7`** | `dpkg-query -W`；`/usr/libexec/phosh` sha `573e57e1…`；`dpkg -V` rc=0 |
| hold | phosh 两件 hold **丢失**（降级副作用） | 已 `apt-mark hold` 补回（7 件 hold） | `apt-mark showhold` = 7 行 |
| 其它 | phoc `acfd3d9e` / stevia `55a7aba7` | **未动** | gate 全局段 |

判据门同步：`43-desktop-baseline.py` 的注册版本从 `+elden8` 改 `+elden7`（含 selftest 夹具 19→18/18 PASS）。

---

## 3 待办（下一会话从这里起）

1. ~~M3-DTS 内容级复核~~ ✅ 已做（本轮）：三条提交都进了 `qcom-arm64-for-7.5-2`，台账已改 `合入✅`。
   **v13 结论 = 照投 12-21**（二次复核推翻「作废」：上游板文件无 `&iris`、blob 与 v13 pre-image 逐字节同）。
2. ~~m8-mdss v7 件~~ ✅ 本轮已备料 = **`patches/upstream/m8-mdss-v6-20261220/`**（4 枚全集 = cover + 1/3..3/3）：
   1/3 改 yaml 描述为 `second MDSS core reset (DISP_CC_MDSS_CORE_INT2_BCR)`；2/3 两行合一（84 列）+ 删安抚句；
   3/3 与 v5 逐字节同（保留三个 R-b）。基线 v7.3-rc7、`git am` 3/3 rc=0（tree `686de4bcbc10…`）、
   checkpatch 三枚 0E/0W/0C、msg-style 1/3+2/3 GREEN、`SEND.sh` dry-run **4 封**全过；**12-20 实发**。
   旧 `m8-mdss-v6-20261202/`（2 枚只改 message、未投）已 SUPERSEDED。
3. **S3 清件**：判据已就绪（`scripts/baseline-cleanup-check.py`，见 §1.2），7.5 发布后跑
   `--upstream <7.5 树或 repo>@v7.5` ⇒ 期望 K1/K2 转「可删」；7.4 上三件都「须留」是正确读数（不是门坏）。
4. **12-12 ping-06 已预演**（`reports/ping06-preflight-r79-20261211.md`）：信封 sha `0d72963d…` 与 r78 预演一致；
   `gate.sh` 因今天合法补记 M8 回信（send-log +1 行）D4 红 ⇒ 已 `--refresh-guard`（`346666a5…/75 → 919ff7ab…/76`），重跑 **rc=0**；
   **runbook 步 3 已更正**：`--send-sh` 只接 SEND.sh 脚本，ping 类不跑 `send-preflight`（原命令 rc=2 usage）。

---

## 4 命令（可复跑）

```sh
# H41 判据
python3 scripts/msg-style-check.py out/gitlab-r79/reply-guidog-h43.md      # GREEN
# 台账门
python3 scripts/kernel-local-ledger.py --selftest                         # 5/5
python3 scripts/kernel-local-ledger.py --check --tree ~/elden-cache/wt/lts-74 --base v7.4-base
bash scripts/doctor/63-local-ledger.sh
# 清件判据（S3）
python3 scripts/baseline-cleanup-check.py --selftest                              # 7/7
python3 scripts/baseline-cleanup-check.py --upstream ~/elden-cache/wt/lts-74@v7.4-base   # 三件须留，rc=0
# 反作弊（应恰 5 个 FAIL）
grep -v -E '^drivers/clk/' versions/kernel-local-ledger.tsv > /tmp/ledger-neg.tsv
python3 scripts/kernel-local-ledger.py --check --tree ~/elden-cache/wt/lts-74 --base v7.4-base --tsv /tmp/ledger-neg.tsv
# 频门
python3 scripts/send-rate.py --self-test                                   # 47 PASS / 0 FAIL
bash scripts/check-doctor.sh                                               # FAIL=0
```
