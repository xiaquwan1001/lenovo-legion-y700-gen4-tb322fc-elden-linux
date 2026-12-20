# 独立复核：forensic-channel pstore 检测口径修复 — 2026-12-20

- 被审对象：commit `1559d2dd56`（`scripts/forensic-channel.sh` + `versions/scripts-inventory.tsv`）
  + `reports/forensic-channel-pstore-fix-20261220.md` + `reports/artifacts/forensic-pstore-20261220/`
- 复核者角色：产出方之外的独立 reviewer；**不信 worker 自报**，下述每条判据均由本 reviewer 在本机自己重跑。
- 边界：只读复核；未外发、未 push、未改任何被审文件；本文件是唯一写入物（`reports/review-forensic-pstore-20261220.md`）。
- 复核时点：2026-12-20，仓 `/home/xuqianhui/y700-elden`，HEAD = `1559d2dd56`。

## 0. 结论

| 项 | 结果 |
|---|---|
| **总判定** | **PASS-WITH-NOTES** |
| P0 | **0** |
| P1 | **0** |
| P2 | **6**（全部为洁净度/文档精度类，不阻断合并） |
| 假红是否修好 | **是**：`dmesg` 环回绕（`attached_dmesg=0` + `attached_journal=1`）现在判 `[ok]` 并显式注明「dmesg 环已回绕(0)，以 journalctl -k -b 补证」 |
| 判据是否变弱/恒 PASS | **否**：6 个夹具 + 3 个本 reviewer 自造边界夹具全部 fail-safe——真缺失红（rc=1）、挂载在但两面无 attach 且 journal 可读红（rc=1）、journal 不可读或证据面全空 SKIP（rc=3，不判绿）、坏值归零后仍红 |
| 改动面 | commit 只动 14 个文件：`scripts/forensic-channel.sh`、`versions/scripts-inventory.tsv`、`reports/forensic-channel-pstore-fix-20261220.md`、`reports/artifacts/forensic-pstore-20261220/`（11 件）。工作树对这批文件 `git diff HEAD` 为空（无夹带未提交改动） |

---

## 1. commit 与 diff 审阅（复核项 1）

命令与结果：

```
$ git show --stat 1559d2dd56
 scripts/forensic-channel.sh                        | 195 +++++++++++++++++++--
 versions/scripts-inventory.tsv                     |   2 +-
 reports/forensic-channel-pstore-fix-20261220.md    | 139 +++++++++++++++
 reports/artifacts/forensic-pstore-20261220/*       |  11 files
 14 files changed, 500 insertions(+), 15 deletions(-)

$ git show --numstat --format= 1559d2dd56 | tail -3
181	14	scripts/forensic-channel.sh
1	1	versions/scripts-inventory.tsv
139	0	reports/forensic-channel-pstore-fix-20261220.md

$ git show --name-status --format= 1559d2dd56      # 14 行：11×A(reports/artifacts/…)、A 报告、M 脚本、M inventory

$ git diff HEAD --stat -- scripts/forensic-channel.sh versions/scripts-inventory.tsv \
      reports/forensic-channel-pstore-fix-20261220.md reports/artifacts/forensic-pstore-20261220
（空输出，rc=0）
```

- **未动别的文件**：`--name-status` 只出现上列 14 条；无 `TASKS/`、`INDEX.md`、`.pi/pending/ledger.jsonl`、`SENT.md` 等 SSOT/外发面改动。
- 工作树里 `M TASKS/…`、`?? reports/artifacts/send-gate/…` 等条目属**其他 lane**（与 `1559d2dd56` 无关，`git status` 时间早于/独立于本 commit），不计入本次改动面。
- diff 本体（读 `git show 1559d2dd56 -- scripts/forensic-channel.sh` 全文）：
  - `DEV_STATE_CMD` 新增 `journalctl_ok` / `attached_dmesg` / `attached_journal` / `sysfs_pstore_n`，旧 `attached=` 行删除；
  - 新增 `judge_pstore()`（三态 OK/FAIL/SKIP，stdout `<状态>\t<读数>`，rc 0/1/3）；`check_device` 改用它并把 SKIP 折成 rc=3；`cmd_check` 新增「串口绿 + 设备 3 ⇒ `VERDICT: SKIP` rc=3」分支；新增 `--selftest`；`-h|--help` 改 awk 打印头注；未知参数提示串补 `--selftest`。
  - `--arm` / `--collect` / `rssh` / `check_serial` / 判据文档指针**未改**（无副作用面）。

## 2. `bash -n` 与 `--selftest`（复核项 2，核数不看退出码）

```
$ bash -n scripts/forensic-channel.sh ; echo rc=$?
rc=0

$ bash scripts/forensic-channel.sh --selftest ; echo rc=$?
  ok    好样本 → 通道绿（rc=0）
  ok    好样本读数非空：含 backend
  ok    好样本读数非空：含 attach 计数
  ok    好样本读数非空：含归档份数
  ok    好样本判绿行是 [ok]
  ok    回绕夹具（dmesg=0/journal=1）→ 绿（rc=0）
  ok    回绕夹具判 [ok]
  ok    回绕夹具注明环已回绕
  ok    真缺失夹具（未挂载/无 backend）→ 红（rc=1）
  ok    真缺失判 [FAIL]
  ok    无 attach 且 journal 可读 → 红（rc=1）
  ok    无 attach 判 [FAIL] 并说明真未 attach
  ok    journal 不可读 → SKIP（rc=3，不判 PASS）（rc=3）
  ok    journal 不可读判 [skip]
  ok    journal 不可读不是 [ok]
  ok    空夹具 judge → SKIP（rc=3）（rc=3）
  ok    空夹具 judge 判 SKIP
  ok    空夹具 check_device 非 PASS（rc=1）
  ok    空夹具 pstore 行是 [skip]
  ok    坏值夹具（非数字 attach）→ 红，不误绿（rc=1）
selftest: 20/20 ok
rc=0
```

- **逐行核数**：`ok` 行 = 20，`FAIL` 行 = 0，末行 `selftest: 20/20 ok` ⇒ 与 commit message / 报告 §3 声称的「20/20 ok」**一致**（不是空跑 0 条的假 20/20：`chk`/`has` 各计一次 `n_all`，且 20 条断言均打印了 `ok`）。
- 与 `reports/artifacts/forensic-pstore-20261220/selftest.txt`（22 行 = 20 ok + 汇总 + rc 行）**逐行一致**。

其它子命令回归（未受改动破坏）：

```
$ bash scripts/forensic-channel.sh --help | head -3     # rc=0，头注正常打印（awk NR>1 … /^set -uo pipefail/）
$ bash scripts/forensic-channel.sh --bogus
[forensic] 未知参数 --bogus（--check | --selftest | --arm <label> | --collect <label>）   rc=2
```

## 3. 阴性对照夹具自行重跑（复核项 3）

全部经**真实入口**（未设 ssh 侧改动）：

```
$ FORENSIC_DEV_STATE_FILE=reports/artifacts/forensic-pstore-20261220/fixtures/<name>.kv.txt \
    bash scripts/forensic-channel.sh --check
```

| 夹具 | 我实测的 pstore 行（关键） | 我实测 rc / VERDICT | 期望 | 报告声称 | 一致？ |
|---|---|---|---|---|---|
| `missing` | `[FAIL] pstore: mounted=0 blkdev=none attached(dmesg=0 journal=0) sysfs_files=0 /var/log/pstore=0（挂载或 backend 缺失…）` | **rc=1** / `VERDICT: FAIL` | 真缺失 ⇒ 红 | `[FAIL] pstore: mounted=0 blkdev=none …` rc=1 | ✅ |
| `noattach-journal-ok` | `[FAIL] pstore: mounted=1 blkdev=/dev/disk/by-partlabel/pstoreblk 但 attach 命中 dmesg=0 且 journalctl -k -b=0（本 boot journal 完整可读 ⇒ 真未 attach…）` | **rc=1** / FAIL | 两面 0 + journal 可读 ⇒ 红 | 同 | ✅ |
| `journal-unavailable` | `[skip] pstore: mounted=1 blkdev=… 但 attach 命中 dmesg=0 且 journalctl -k -b 不可读（dmesg 环可能已回绕 ⇒ 无从判定，未判绿）` | **rc=3** / `VERDICT: SKIP（有证据面不可判定，未判绿；见 [skip] 行）` | 不判绿 | `[skip] …` `VERDICT: SKIP` rc=3 | ✅ |
| `empty`（0 字节） | `[skip] pstore: 设备状态证据面为空/不可读（无 pstore_mounted/blkdev/attach 读数）`；另 `[FAIL] kdump: kexec_crash_loaded=? crash_size=?` | **rc=1** / FAIL | 非 PASS（SKIP 不判绿） | `[skip] pstore: …`，kdump 亦缺 ⇒ FAIL rc=1 | ✅ |
| `wrap-healthy` | `[ok]   pstore: 挂载 ok / backend=/dev/disk/by-partlabel/pstoreblk / attach 命中 dmesg=0 journalctl -k -b=1 / sysfs_files=0 / 归档 8 份（最新 20261220-111142-console-pstore_blk-0）；dmesg 环已回绕(0)，以 journalctl -k -b 补证` | **rc=0** / `VERDICT: PASS` | rc=0 且注明回绕 | 逐字相同 | ✅ |
| `good` | `[ok]   pstore: 挂载 ok / backend=/dev/disk/by-partlabel/pstoreblk / attach 命中 dmesg=1 journalctl -k -b=1 / sysfs_files=0 / 归档 8 份（最新 20261220-153141-console-pstore_blk-0）` | **rc=0** / PASS | 读数非空（含 journal 面与归档数） | 逐字相同 | ✅ |

- **对照 `negative-controls.txt`**：我这次重跑的 6 条 VERDICT 行与 rc 与已提交的 `negative-controls.txt` **逐条一致**（唯一差异是串口行里的日志字节数/新鲜秒数，属现态读数）。
- **额外自造反例（本 reviewer，非 worker 提供；写在 `/tmp`，未污染仓库）**，确认不是「恒 PASS」：

| 自造夹具 | pstore 行 | rc |
|---|---|---|
| 只有 `blkdev=/dev/x`（缺 `pstore_mounted`、两面 0） | `[FAIL] pstore: mounted=? blkdev=/dev/x attached(dmesg=0 journal=0) sysfs_files=? /var/log/pstore=?` | 1 |
| `pstore_mounted=0` + `attached_dmesg=1` + `journalctl_ok=1` | `[FAIL] … mounted=0 …（挂载或 backend 缺失…）`（硬前提先判） | 1 |
| `pstore_mounted=1` + `blkdev=/dev/x`、两面字段**整体缺失**（`journalctl_ok` 也不在） | `[skip] … journalctl -k -b 不可读 … 无从判定，未判绿` | 3 |

- 判据「不恒 PASS」的关键结构确认（读 `judge_pstore`，脚本 L111–L164）：硬前提（挂载 + 非 `none` backend）在最前；attach 绿只在 `attached_dmesg>=1 || attached_journal>=1`；两面 0 且 `journalctl_ok=1` 落 FAIL；两面 0 且 `journalctl_ok=0` 落 SKIP；非数字字段先 `isnum` 归零（坏值不可能被当成命中）。`printf 'OK\n'` 之类无 rc 的短路路径不存在——每个分支都 `return 0|1|3`。

## 4. `FORENSIC_DEV_STATE_FILE` 边界 + 静态门（复核项 4）

- **只是夹具入口**（`scripts/forensic-channel.sh` L177–L183）：`if [ -n "${FORENSIC_DEV_STATE_FILE:-}" ]; then out=$(cat …); elif ! out=$(rssh "$DEV_STATE_CMD" …); then … fail`。未设变量 ⇒ 走原来的 `rssh`（`device-lock.sh -w … ssh`）路径，**没有**任何「跳过 ssh / 跳过硬前提」的旁路；变量为空串同样走 rssh。夹具读不到 ⇒ `[FAIL] device: 夹具 … 不可读` rc=1（不静默绿）。
- **未设变量时设备路径实测仍真连 ssh**（只读，无设备写）：

```
$ scripts/device-ctl who
  状态 : 在线（Linux）  内核=7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb  host=elden     rc=0

$ bash scripts/forensic-channel.sh --check            # 未设 FORENSIC_DEV_STATE_FILE
  [ok]   pstore: 挂载 ok / backend=/dev/disk/by-partlabel/pstoreblk / attach 命中 dmesg=1 journalctl -k -b=1
                 / sysfs_files=0 / 归档 8 份（最新 20261220-153141-console-pstore_blk-0）
VERDICT: PASS（三通道就绪；ramoops 按设计禁用）        rc=0
```
  ⇒ 与报告 §2.2 / `check-after.txt` 的读数**一致**（同 boot：`attached_dmesg=1`、`attached_journal=1`、归档 8 份、最新 `20261220-153141-…`）。
- **静态门**（`static-scan.py` 不接路径参数，跑全量）：

```
$ python3 scripts/static-scan.py --human scripts/forensic-channel.sh
static-scan.py: 未知参数 scripts/forensic-channel.sh          （该脚本不吃位置参数；下述为有效跑法）
$ python3 scripts/static-scan.py --human
BASHISM  -
DEAD     -
（脚本 393 个 / 语料 6142 个文件）                             rc=0
```
  ⇒ 无 BASHISM / DEAD，与报告 §0 声称一致。
- **inventory 校验入口**：`versions/scripts-inventory.tsv` 的唯一生成者 = `scripts/static-scan.py --inventory`（`SELF_OUTPUT` 里登记；`check-doctor.sh` 未消费它）。重生成比对：

```
$ python3 scripts/static-scan.py --inventory | diff - versions/scripts-inventory.tsv
0a1,5
> # versions/scripts-inventory.tsv — 可执行入口清单（机器生成，勿手改）  (+ 4 行注释块)
diff rc=1            # 仅 tsv 头 5 行注释块差异；正文逐行相同

$ python3 scripts/static-scan.py --inventory | grep forensic-channel
scripts/forensic-channel.sh	.sh	398	21340	0	0	UNREFERENCED      # 与已提交行一致
$ wc -l scripts/forensic-channel.sh ; wc -c scripts/forensic-channel.sh
398 / 21340
```
  ⇒ inventory 那一行**是**生成器真实输出（231/12087 → 398/21340 准确），且 commit 只改这一行（`--numstat` `1 1`；`git show -- versions/scripts-inventory.tsv` 仅此一行）。
- 附带（不作为本单问题）：`python3 scripts/gen-scripts-index.py --check` ⇒ `OK scripts/README.md 结构最新（616 个入口）` rc=0；`scripts/check-doctor.sh --fast` ⇒ rc=1，但 2 条 FAIL 均与本次改动无关（`TASKS/UPSTREAM.md` L66 行长 616>600、S3「零外发」自述门——均属工作树其他 lane 的文档改动，commit 未触 `TASKS/`）。

## 5. 设备只读复核（复核项 5）

- 已做且**只做只读**：`scripts/device-ctl who`（在线 Linux，rc=0）+ `bash scripts/forensic-channel.sh --check`（只发 `DEV_STATE_CMD` 的 grep/cat/ls/journalctl/dmesg，全只读；经 `device-lock.sh`）。
- **未做**：`--arm`（会向 `/dev/kmsg` 写一行——不建议、本轮未做）、任何 `scp`/写盘/服务状态变更。设备侧无写入。
- 本次未验证 `--arm`/`--collect` 的端到端行为（改动没触这两条路径的代码，且 `--arm` 属设备写，超出只读复核边界）。

---

## 6. Findings

### P0：0
### P1：0

### P2（报告级/洁净度，不阻断合并）

1. **P2 — `check_device` 里 3 个赋值已成死码**
   位置：`scripts/forensic-channel.sh` L178–L180（`mounted=$(kv pstore_mounted); blkdev=$(kv blkdev)` / `archive_n=$(kv archive_n)`）。
   证据：`sed -n '166,197p' scripts/forensic-channel.sh | grep -n mounted` 只有 `local` 声明行与赋值行，此后 check_device 体（L184–L197）只消费 `pv/prc/kexec_loaded/crash_size/ramoops_status`；pstore 读数已由 `judge_pstore` 直接从 `$out` 出。
   最小修法：把 `mounted/blkdev/archive_n` 从 `local` 与赋值里删掉（纯删除，无行为变化）。

2. **P2 — 报告 §4 的行数口径与实际不符**
   `reports/forensic-channel-pstore-fix-20261220.md` §4 写「`scripts/forensic-channel.sh`（+167 行…）」；实测 `git show --numstat` = `181 14`（+195 改动行）。输出来源的中转文本（`.pi/sessions/subagent-artifacts/77b34a01-…`）又写「+195/-15」。三处数字互不一致。
   最小修法：报告 §4 改成 `+181/−14`，或不写具体行数。

3. **P2 — 判据真源文档 §3.2 未随口径更新（陈旧示例）**
   脚本头注 L36 明写「判据 = `reports/forensic-channel-serial-ramoops-20261219.md` §3」，但该文件 §3.2 仍只给旧输出样式 `[ok] pstore: … attached 命中 1 次 / 归档 3 份`，全文无 `journalctl -k -b` 面、无 `rc=3`/`VERDICT: SKIP` 语义（`grep -n journalctl reports/forensic-channel-serial-ramoops-20261219.md` 只命中 §4 的 `journalctl -b -1`）。
   影响：读 §3.2 的人会以为 `[ok]` 行还有 `attached 命中 N 次` 字样，且不知道新增 rc=3；不影响脚本行为。报告 §边界声明不改别的文件，故这是**记录在案的未同步**，建议后续小改 §3.2 加一行口径指针。

4. **P2 — 夹具入口无「正在用夹具」的显式标注**
   `FORENSIC_DEV_STATE_FILE` 若因环境残留被设置，`--check` 会读本地 kv 并可能给出 `VERDICT: PASS`，读输出的人看不到这是夹具数据（只在头注里写了用途）。
   最小修法：命中夹具分支时额外 `echo "  [info] device: 夹具读数（FORENSIC_DEV_STATE_FILE=$FORENSIC_DEV_STATE_FILE，未走 ssh）"`。不影响现有 selftest 断言。

5. **P2 — FAIL 分支对「journal 完整」的假设方向安全但仍是假设**
   `judge_pstore` L157 用 `journalctl_ok=1` ⇒ 「本 boot kernel journal 完整可读」⇒ 判真未 attach 红。若某 boot 上 journald 未采 kmsg（如 `ReadKMsg=no` / 本 boot journal 被截断但 `journalctl` 仍 rc=0），会退化成**假红**而非 SKIP。
   证据与边界：本机现态 `journalctl_ok=1` 且 `attached_journal=1`（journal 确在采 kmsg），故当前不触发；且方向是「宁可红不误绿」，**不削弱判据**。仅作残留风险登记；若要更稳，可再取一行 `journal_kmsg_lines=$(journalctl -k -b --no-pager | wc -l)` 并在 `=0` 时降级 SKIP。

6. **P2 — `journal-unavailable` 夹具的 `VERDICT: SKIP` 依赖串口段为绿**
   报告 §3 表格把该夹具的期望写成「SKIP rc=3」；`cmd_check`（L205–L212）里 SKIP 只在 `a=0 && b=3` 时成立，串口红时同一夹具给 `VERDICT: FAIL` rc=1（仍是「非 PASS」，但 rc 不是 3）。复核时本机串口段为绿，故复现出 SKIP rc=3；切换串口状态即得 rc=1。
   最小修法：报告 §3 表格加脚注「前提：串口段绿；串口红时同夹具为 FAIL rc=1（worst-wins）」。

## 7. 复现命令（本复核全部判据）

```sh
cd /home/xuqianhui/y700-elden
git show --stat 1559d2dd56 && git show --numstat --format= 1559d2dd56
git diff HEAD --stat -- scripts/forensic-channel.sh versions/scripts-inventory.tsv \
    reports/forensic-channel-pstore-fix-20261220.md reports/artifacts/forensic-pstore-20261220

bash -n scripts/forensic-channel.sh                      # rc=0
bash scripts/forensic-channel.sh --selftest              # 20 ok 行 / 0 FAIL / "selftest: 20/20 ok" / rc=0
bash scripts/forensic-channel.sh --help | head -3        # rc=0
bash scripts/forensic-channel.sh --bogus                 # rc=2

for f in missing noattach-journal-ok journal-unavailable empty wrap-healthy good; do
  FORENSIC_DEV_STATE_FILE=reports/artifacts/forensic-pstore-20261220/fixtures/$f.kv.txt \
    bash scripts/forensic-channel.sh --check; echo "rc=$?"
done
# 期望：1 / 1 / 3 / 1 / 0 / 0

python3 scripts/static-scan.py --human                   # BASHISM - / DEAD - , rc=0
python3 scripts/static-scan.py --inventory | diff - versions/scripts-inventory.tsv   # 仅头 5 行注释块
python3 scripts/gen-scripts-index.py --check             # rc=0
scripts/device-ctl who                                   # 在线（Linux）
bash scripts/forensic-channel.sh --check                 # 真设备只读：PASS rc=0
```

## 8. 回执

- **结论**：PASS-WITH-NOTES（P0=0 / P1=0 / P2=6）；假红已修（回绕夹具 `dmesg=0` + `journal=1` ⇒ `[ok]` 并注明环回绕），判据未变弱（真缺失、无 attach 且 journal 可读、坏值、证据面全空 4 类反例全部 fail-safe，无非 PASS 变 PASS 的路径）。
- **产物**：`reports/review-forensic-pstore-20261220.md`（唯一写入物）。
- **关键数字**：commit 14 文件 / 脚本 `181+ 14-`；`--selftest` **20/20 ok**（逐行数过）；夹具 rc = `missing 1 / noattach-journal-ok 1 / journal-unavailable 3 / empty 1 / wrap-healthy 0 / good 0`（与 `negative-controls.txt` 逐条一致）；自造 3 条反例 rc = 1/1/3；inventory 行 `398 21340` 与重生成一致；`static-scan --human` BASHISM-/DEAD-；真设备 `--check` rc=0（`attached_dmesg=1 attached_journal=1 归档 8`）。
- **复现**：见 §7 命令块（全部只读；唯一会碰设备的命令是 `--check`，未做 `--arm`/任何设备写）。
