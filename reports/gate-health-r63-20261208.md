# 第六十三轮 · 门禁体检（只读，2026-12-08）

> 角色：reviewer（只读 lane）。**本轮零写入**：除本文件外未改任何脚本/文档/台账，未 `git commit`，
> 未外发，未碰设备（`ssh 192.168.7.1` / `adb` / `fastboot` 均未由本人发起）。
> 全部命令套 `timeout -k 60 <上限>`；原始日志落 `/tmp/r63-*.log`（临时目录，非仓库）。
> 判据口径：`check-doctor.sh` 只看子门输出的 `  [ok]/[FAIL]/[warn]` 行，退出码不参与。

---

## 0. 结论行

| 门 | 命令（可复现） | 读数 | rc |
|---|---|---|---|
| 本仓门禁 **FAST** | `timeout -k 60 1800 bash scripts/check-doctor.sh --fast` | **FAIL=0 / WARN=1**，墙钟 3.885s（预算 单门 5s / 总 6s） | 0 |
| 本仓门禁 **ALL** | `timeout -k 60 1800 bash scripts/check-doctor.sh` | **FAIL=0 / WARN=15**，墙钟 13.716s（预算 单门 16s / 总 20s；外部实测 14.03s） | 0 |
| 全局文档体检 | `~/.pi/agent/bin/docs-health --brief` | **0 FAIL / 0 WARN / 0 NOTE · 184 个文档 · 16 个项目** ⇒ 「0 FAIL 才可收尾」**满足** | 0 |
| 文档资产 | `bash scripts/check-doc-assets.sh` | `checked=2089 missing=0 skipped=49 files=227` → **PASS** | 0 |
| 本轮 lane gate（**基线**） | `bash .pi/plans/2026-12-08-第六十三轮/gate.sh` | **rc=1**：4 条 FAIL = 四份报告缺（G-A/G-B/G-C/G-D，**预期**）；边界 OK；`msg-style-check --selftest` 通过（137 行输出） | 1 |
| 进度数字自检 | `bash scripts/check-progress-counts.sh --selftest` | `G1 36/38`、`G2 10/13` 封账快照未漂 | 0 |

**一句话**：三道常驻门的**判据面全绿**（FAIL=0），但本轮查出**一条门禁静默失效**（两条已登记子门因权限位 644
从来没跑过，doctor 对此报绿）—— 见 §1-B。WARN 15 条的归因 = 存量豁免 9 / 需设备 5 / 本轮可自主修 1。

---

## 1. check-doctor ALL：逐条 FAIL / WARN

**FAIL：0 条。**

**WARN：15 条**（FAST 档只有第 11 条 §38 那一条，其余 14 条都在全量专有子门里）。

| # | 子门 | 原始输出一行（截断，`/tmp/r63-doctor-all.log` 行号） | 归类 |
|---|---|---|---|
| 1 | §5d | `[warn] 源树不可核（geekidos-linux/ 不在盘…）：23 行身份暂不可核…逐行登记 versions/kernel-src-archive.tsv`（L25） | 存量豁免（已登记台账） |
| 2 | §5d | `[warn] 账本已登记的例外（理由见 vk-ledger-known-issues.tsv）：736-chipid(uts_dup4) … vk200(uts_dup4)`（L26，31 项） | 存量豁免（`versions/vk-ledger-known-issues.tsv`） |
| 3 | §5d | `[warn] 无版本号构建拷贝 1 个（build-boot.sh 默认产物，不拦构建；收口时改名或删）：boot-elden.img`（L27） | 存量豁免（门自述「不拦构建」） |
| 4 | §5d | `[warn] 云盘归档 109 件（本地已删…）… 台账 versions/offsite-archives.tsv`（L29） | 存量豁免（`versions/offsite-archives.tsv`） |
| 5 | §5d | `[warn] 内核身份表降级一致（C=2）：源树 geekidos-linux/ 不在盘…`（L31） | 存量豁免（与 #1 同因） |
| 6 | §5f | `[warn] build/daily/vmlinux 无 .BTF 段（该树未开 CONFIG_DEBUG_INFO_BTF）⇒ struct device.of_node 偏移未核`（L41） | 存量豁免（非缺陷，树配置决定） |
| 7 | §20 | `[warn] 夹具 /init 与真源已漂移（夹具 34584 B md5 01d9f620… vs 真源 35461 B md5 3ef91b48…）⇒ 属预期`（L112） | 存量豁免（门自述属预期） |
| 8 | §29 | `[warn] out/d23-kdump-20261201：记录指向不存在的 out/boot-elden-vk199.img（SHA256SUMS.tsv）`（L203） | **本轮可自主修（P2）** |
| 9 | §36 | `[warn] SKIP：设备不可达（elden-root）——本次未核，不当 PASS`（L244） | 需人（需设备机补核） |
| 10 | §38 | `[warn] 该行待重审（主线线性前进，非漂移）：wt/t84-rotation-suggest 表=b75fd7952234 现查=e4a99e265a07`（L254） | 存量豁免（门头 §38 明写此分诊口径） |
| 11 | §42 | `[warn] SKIP 全量 --self-test（13.9 s…）⇒ 要跑：FORCE=1 scripts/doctor/42-send-preflight.sh`（L290） | 存量豁免（预算决定，有 `FORCE=1` 出口） |
| 12 | §43 | `[warn] SKIP 设备离线（不判 PASS）：…rc=255 ssh: connect to host 192.168.7.1 port 22: Connection timed out`（L297） | 需人（需设备机补核） |
| 13 | §46 | `[warn] SKIP 设备不可达（不判 PASS）：rc=255 ssh: connect … timed out`（L374） | 需人（需设备机补核） |
| 14 | §47 | `[warn] SKIP 设备不可达（不判 PASS）`（L395） | 需人（需设备机补核） |
| 15 | §49 | `[warn] A3/A4 设备串口 /dev/ttyACM0 不在：跳过日志判据（诚实 SKIP）`（L417） | 需人（需设备机补核） |

> 设备面说明：§36/§43/§46/§47/§49 各自发一次**只读** ssh 到 `192.168.7.1` 并全部 `Connection timed out`
> ⇒ 这 5 面本轮**确实未核**（门已按口径标 SKIP，不当 PASS，不判 FAIL）。

---

### §1-B 本轮查出的门禁缺陷（不是 WARN，是「门没跑却被算绿」）

**P0｜`scripts/doctor/59-mail-ledger.sh` 与 `scripts/doctor/60-no-send-claim.sh` 因权限位 644 从未执行过。**

- 证据 1（模式位）：`ls -l scripts/doctor/59-mail-ledger.sh scripts/doctor/60-no-send-claim.sh` →
  `-rw-rw-r--`（61-firmware-swap.sh 是 `-rwxrwxr-x`）；`git ls-files -s` → `100644` / `100644`（**入库即非可执行**）。
- 证据 2（调度器直执）：`scripts/check-doctor.sh:229` `( cd "$ROOT" && { timeout "$SEC_TIMEOUT" "$f"; … } )` —— 直接 exec，不看解释器。
- 证据 3（输出残迹）：`/tmp/r63-doctor-all.log:543-544` 两行 `timeout: failed to execute process: Permission denied (os error 13)`，
  FAST / ALL 两档**各恰好两行**；且 `grep -n '^== 59\.\|^== 60\.' /tmp/r63-doctor-all.log` = **0 命中**
  ⇒ §59/§60 的段头/判据行在报告里根本不存在，只有这两行 stderr。
- 证据 4（为何没被兜住）：调度器只在 `[ ! -s "$out" ]`（输出文件为空）时才印「子门无输出」WARN；
  这两门各自输出了 1 行 stderr ⇒ 文件非空 ⇒ 判绿。exit code / `[ok]` 缺失都不参与判定。
- 证据 5（判据本身是好的）：手跑 `bash scripts/doctor/59-mail-ledger.sh` / `…/60-no-send-claim.sh`，
  两门**全绿**（`59` A1–S2 + X 全 ok；`60` A1–S3 + X 全 ok）⇒ 缺的只是模式位，判据无需改。
- 影响：§60 正是 `.pi/AGENT-OPS.md` §7 外发闸的**事后**判据（「自称零外发 ⇒ 正文无实发痕迹」），§59 是通信台账阈值门。
  两门自 2026-12-07/08 建门起**一次都没跑过**，其间每轮「doctor FAIL=0」都把它们算作绿。
- 最小修法：`chmod +x scripts/doctor/59-mail-ledger.sh scripts/doctor/60-no-send-claim.sh`（git 会记录 100755），
  再给调度器补一条 `[ -x "$f" ]` 否则 `[FAIL] 子门不可执行` 的判据（埋在 `check-doctor.sh:218` 那段 `if [ ! -f "$f" ]` 旁），防止同类静默复现。

---

## 2. docs-health（`~/.pi/agent/bin/docs-health --brief`，rc=0）

```
docs-health: 0 FAIL / 0 WARN / 0 NOTE · 184 个文档 · 16 个项目
```

逐条：**无条目**。收尾判据「0 FAIL」**满足**。

## 3. check-doc-assets（rc=0）

```
checked=2089  missing=0  skipped=49  files=227
PASS: 文档引用的资产路径全部存在
```

逐条：**0 条 missing / 0 条 warn**。

## 4. 与上一轮的差集

对照件 = **`archive/20261219-reports-old/doc-health-list-20261130.md`**（`ls -t reports | grep -i -E 'doctor|health'` 里唯一同类；
它记录的基线 `FAIL=0 / WARN=5`、收尾 `FAIL=2 / WARN=6`）。本轮为**干净基线**（并发 lane 只落 1 个新报告，
未污染 reports/ 索引：§31 现查 [ok]「reports/README.md 是最新的（1299 篇）」）。

| 项 | 2026-11-30 | 2026-12-08（本轮） | 差 |
|---|---|---|---|
| doctor FAIL / WARN（ALL） | 0 / 5（基线）· 2 / 6（收尾） | **0 / 15** | WARN **+9**（对基线）／+9（对收尾）；FAIL **−2**（§31/§33 已消） |
| docs-health | 0/0/0 · 170 文档 · 14 项目 | 0/0/0 · **184** 文档 · **16** 项目 | 文档 +14、项目 +2，全绿不变 |
| check-doc-assets | `checked=883 missing=0 skipped=7 files=59` | `checked=2089 missing=0 skipped=49 files=227` | 覆盖面 +1206 检查项，仍 0 缺 |
| 进度数字 | G1 36/37 · G2 10/13 | G1 **36/38** · G2 10/13（封账快照，`--selftest` rc=0） | 分母 37→38（取消 2 / 未完成 2），已由 `--selftest` 钉住 |

**消掉的（−1 条 WARN）**：上轮第 6 条 WARN = §8f 粗筛点了上轮报告自身（孤儿）。本轮 §33 判绿、
§8f 未出声 ⇒ 该类噪音消失（`reports-orphan-check` 现查 0 孤儿，§33 [ok]）。

**新增的（+10 条 WARN，逐条对上 §1 表）**：
- §29 陈旧 sha 账（1 条，上轮无此门 WARN）；
- §36 / §43 / §46 / §47 / §49 设备面 SKIP（5 条）——上轮报告时设备在线（或这些门尚未全接）；
- §5d「云盘归档 109 件」「内核身份表降级一致（C=2）」（2 条）——11-30 之后的归档/身份表增长引入，同属存量类；
- §42 「SKIP 全量 --self-test」（1 条，预算口径）；
- §38 `wt/t84-rotation-suggest 待重审`（1 条，门头已登记为「非漂移」，属预期噪音）。
- （§59/§60 静默失效**不计入 WARN**，是本轮新发现，见 §1-B。）

**持平（5 条）**：§5d 源树不可核 / 账本例外 / 无版本号拷贝、§5f 无 BTF、§20 夹具漂移。

**新增覆盖**：`scripts/doctor/59/60/61` 三门是 11-30 之后才建的（61 正常可执行、本轮 [ok]），
其中 59/60 的**模式位缺陷**是本轮新发现（见 §1-B）。

## 5. 建议派工顺序（只排序，不动手）

1. **P0｜修 §59/§60 的模式位 + 给调度器补 `[ -x ]` 判据**（`chmod +x` 两文件 + `check-doctor.sh` 一处 3 行判断）。
   判据本体两门手跑已全绿，属零风险修复；改完必须复跑 ALL 档确认 WARN 计数不变、§59/§60 段头出现。
2. **P2｜清 §29 陈旧 sha 账**：`out/d23-kdump-20261201/SHA256SUMS.tsv` 第 2/3 行（`out/boot-elden-vk199-crashkernel.img`、
   `out/boot-elden-vk199.img`）指向已不在盘的文件（门只点名第 3 行）。
   先确认 `90bbd750…` 在 `versions/vk-kernel-identity.tsv:99`（vk199 = `missing`）与
   `archive/20261219-reports-old/d23-kdump-prep-20261201.md:68` 有账，再删/标状态两行 —— 不要动第 1 行（现存 crashkernel 的 sha 记录）。
3. **需人｜设备面 5 面补核**（§36 / §43 / §46 / §47 / §49）：本轮按边界禁设备，5 条全是**诚实 SKIP、不当 PASS**。
   需在有设备的机器上跑一次全量 doctor 才能判。
4. **收尾必做（本轮产物自身引起）**：本报告落盘后
   - `python3 scripts/reports-index.py` 重生 `reports/README.md` —— **已实测必红**：落盘后 `bash scripts/doctor/31-reports-index.sh`
     现查 `[FAIL] reports/README.md 过期（rc=1）`（见 §6）；
   - 在任一角度层文档补 1 行指针指向本报告（§33 目前仍 `[ok]` 0 孤儿，但并发 lane 继续往 `reports/` 落件后需复核）。
5. **不急｜存量 9 条豁免**：已各有登记处（`versions/kernel-src-archive.tsv`、`vk-ledger-known-issues.tsv`、
   `offsite-archives.tsv`、§38 门头分诊、§42 `FORCE=1` 出口），**不要为本轮去消**；
   若要收敛只做一件事：把 §5d 的 5 条压成 1 条汇总行（现每轮 5 行噪音，会淹掉真 WARN）。

---

## 6. 落盘后即时复核（本文件写入之后，同一轮内）

| 命令 | 读数 | 归因 |
|---|---|---|
| `gate.sh`（落盘后复跑） | **G-D OK**（`reports/gate-health-r63-20261208.md`，11355 B）；G-B OK；G-A/G-C 仍缺 | 本 lane 交付面已就位 |
| `gate.sh` 边界段 | **FAIL 越界改动: `versions/bot-review-handled.tsv`** | **非本 lane**：并发 lane 同时改了 `versions/bot-review-handled.tsv`（`git status` 现查 ` M`） |
| `gate.sh` A 段 | **FAIL `msg-style-check --selftest` 未过** | **非本 lane**：并发 lane 正在改 `scripts/msg-style-check.py`（`git status` 现查 ` M`），selftest 跑了半成品 |
| `scripts/doctor/31-reports-index.sh` | **`[FAIL] reports/README.md 过期（rc=1）`** | 本报告新增 1 篇 ⇒ 需 `python3 scripts/reports-index.py` 重生（§5-4） |
| `scripts/doctor/33-reports-orphan.sh` | `[ok] reports/ 无孤儿（100.0% / 0 篇）` | 本报告暂不孤儿 |

> 结论同前：**doctor 的判据面本身 0 FAIL**；落盘后新增的两处红（§31、lane gate 边界/A 段）分别由本文件与**并发 lane 的未完成改动**引起，
> 都不是本轮只读检测得出的存量欠账。收尾方须在并发 lane 全部落定后复跑一次 `gate.sh` 与全量 doctor。
