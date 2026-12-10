# r72 收口声明独立审计（只读，2026-12-10）

VERDICT: GREEN — 八组声明逐条独立复核通过（HEAD=877f343a67、工作区 clean、门禁 FAIL=0 WARN=22、dpkg -V 六件静默、三类报告与补丁集齐备、零外发）；唯一 cannot-verify = 设备侧 `systemctl --user list-jobs`（总线端点连不上），已用进程启动时刻给出等价证据；另有 3 条 P2 文档读数不准（不影响结论）。

- 审计面：`/home/xuqianhui/y700-elden` @ `877f343a674bfd6444ddb8cee5633a63bfc5b50b`；设备 `root@192.168.7.1`（USB-NCM，Linux/Alpine-Debian rootfs）。
- 全部命令一次性只读：仓库面 `timeout -k 5 <n> <cmd>`，设备面 `timeout -k 5 60 ssh -o ConnectTimeout=8 root@192.168.7.1 '<cmd>'`。未在设备上写任何文件、未 `dpkg -i`、未重启任何 unit。
- 审计本身不脏工作区：本报告落在 `.pi/sessions/subagent-artifacts/…`（`.gitignore:107 /.pi/sessions/` 命中，`git check-ignore -v` 已验）。

## 1. 声明 → 实测读数

| # | 声明 | 实测读数（命令见末列） | 判定 |
|---|---|---|---|
| A1 | `dpkg -V phosh phoc phosh-osk-stevia phosh-mobile-settings phosh-tour libgmobile0` 无输出、rc=0 | 无任何输出，`RC=0` | PASS |
| A2 | `dpkg -l phosh phosh-common` 均 `0.59.0-1+b1+elden2` | `hi  phosh 0.59.0-1+b1+elden2 arm64` / `hi  phosh-common 0.59.0-1+b1+elden2 all`（版本正确；状态位是 `hi` 不是 `ii`，见 §3.1） | PASS |
| A3 | `/usr/libexec/phosh` sha256 = `261ca8ea…3465d` | `261ca8eabd6cf92edd2e9d0c74c4640425fb6be94489611fe040b7ae6ea3465d  /usr/libexec/phosh` | PASS |
| A4 | 会话未因换 .deb 重启（`pgrep -c -x phosh`=1） | `ps -eo comm \| grep -cx phosh` = **1**；`phoc` PID 307773 / `phosh` PID 307892，`lstart` = 10:40:35 / 10:40:36，**早于** `dpkg.log` 的 10:50:55 与 10:51:16 两次 `dpkg -i` ⇒ 进程未被重拉 | PASS |
| A5 | `systemctl --user list-jobs` 为空 | `XDG_RUNTIME_DIR=/run/user/1000 systemctl --user --machine=user@.host list-jobs` ⇒ `Failed to list jobs: 传输端点尚未连接`（该会话 user manager 不可达，无法列出 job） | CANNOT-VERIFY（按任务口径不计失败；A4 的 PID/启动时刻已独立给出「未重启」证据，且 `dpkg --audit`=0 行 ⇒ 无半装/待配置 job） |
| B | `scripts/check-doctor.sh` 汇总行 `FAIL=0`，记 WARN 数 | 末行 `== 汇总: FAIL=0  WARN=22  墙钟=11.298s（预算：单门 16s / 总 20s，只 WARN） ==`，`exit=0`；整轮在 61 s 轮询内结束（远低于 5 min，无门挂住）。WARN 逐条 22 条，全在 C 类存量面（源树不可核 23 行、vk 台账例外、无版本号构建拷贝 1 个、云盘归档 109 件、fixture 漂移、`HISTORY/days` 落后 HEAD、4 条已登记 divert、白名单遗留 1 件、A4 自最近开流无重启、`/tmp` 32 棵树未 take、6 条未登记 worktree 等） | PASS（FAIL=0，WARN=**22**） |
| C | `python3 scripts/reports-orphan-check.py --check` 0 孤儿 + CHECK OK | `[all] TOTAL=1390 REFERENCED=1390 ORPHAN=0 (100.0%)`；`CHECK OK: all 刻度 0 孤儿（1390 篇全部有角度层合规指针）`，`exit=0` | PASS |
| D1 | `reports/aw88461-marco-triage-r72-20261210.md` 存在且非平凡 | 81 行/6177 B；含其被引的关键数：10 枚补丁、3 封回信、`dt-validate` 改前 4→改后 0（与 `gates-lane-0001-0005.log` G5b 的 4 条诊断逐行一致）、checkpatch 0E/0W、`git diff --shortstat` = 3 files/194+/170−、基线 `f8943fa8851c` | PASS |
| D2 | `reports/phosh-repack-deb-r72-20261210.md` 存在且非平凡 | 137 行/9250 B；关键数逐条对上设备：`261ca8ea…`（A3）、`elden2`（A2）、`dpkg -V` 空（A1）、`phosh.md5sums` 55 行（设备 `/var/lib/dpkg/info/phosh.md5sums` = 55 行）、PID 307773/307892（A4）、`apt-mark showhold` 含 `phosh`（设备实测含 `phosh`/`phosh-common`/`phoc`/`phosh-osk-stevia`）、`dpkg.log` 时间线 10:50:55/10:51:15/10:51:16 与设备日志一致 | PASS |
| D3 | `reports/phosh-alt-tab-r72-20261210.md` 存在且非平凡 | 185 行/14566 B；含 `phosh_overview_focus_active_activity()`（`src/overview.c` +30）、`focus_app_search`→`focus_app_switcher`（+16−6、合计 +41−6/3 文件）、`usr/libexec/phosh` = 10,703,568 B 且 sha256 `261ca8ea…`（与 A3 一致）、§5 MRU 循环剩余项 | PASS |
| E1 | `patches/upstream/aw88461-followup-20261210/` = 10 枚编号补丁 + cover + 3 封回信 + `claims.tsv` + README + SHA256SUMS | `0000-cover-letter.patch` + `0001…0010`（10 枚非-cover）、`reply-marco-{cover,binding,driver}.txt`（3 封）、`claims.tsv`(3776 B)、`README.md`(8148 B)、`SHA256SUMS`(1456 B)；另有 `series.diff`、`gates-lane-0001-0005.log`（README:56/83 有登记，非多余件，见 §3.2） | PASS |
| E2 | `sha256sum -c SHA256SUMS` 通过 | 12/12 全 `OK`（cover + 10 枚 + `series.diff`），`exit=0` | PASS |
| E3 | `patches/upstream/aw88461-v4-20261210/` 只剩 redirect README | 该目录只有 `README.md`(927 B)，正文即「已并入 followup…旧路径名『v4』作废，唯一真源 = `../aw88461-followup-20261210/`」，无任何 `.patch` | PASS |
| F | `git status --porcelain` 空 + 末三提交为 phosh .deb / aw88461 / r72 文档 | porcelain 无输出；`877f343a67 docs(r72): 第七十二轮收口——T114–T124 状态回填 + H33/H34 + INDEX §0 + PITFALLS #891`、`0ea78db29d docs(aw88461): Marco Giunta 三封评审判读 + 10 枚增量补丁 + 3 封回信草稿（未发）`、`b8e3517d54 fix(phosh): 自编 phosh 重打成 .deb（elden2），dpkg -V 六件清零` | PASS |
| G1 | T114 状态 | `TASKS/next/T114.md:14` = 本机已修并上机，`/usr/bin/phoc` = `345d1e64…`；设备 `sha256sum /usr/bin/phoc` = `345d1e643a7aebeb69b33fce4d255f92a80c84b6c93d0eae398770ab11e82ac6`（一致），`dpkg-divert --list \| grep -c phoc` = 1（divert 未破）；引用 `patches/upstream/phoc-osk-activate-intent-20261210/`（存在）、`reports/phoc-t114-tap-r72-20261210.md`、`reports/ux-ime-line-r72-20261210.md`（均存在） | PASS |
| G2 | T115 状态 | `TASKS/next/T115.md:14` = 已修 + 已换 .deb（`0.59.0-1+b1+elden2`、`dpkg -V` 六件空、会话未重启）；A1–A4 全部对上；引用 `reports/phosh-repack-deb-r72-20261210.md`（D2）、`reports/phosh-alt-tab-r72-20261210.md` §5（D3）、`reports/ux-input-shell-r72-20261210.md`、`scripts/ux-keybindings.sh`（均存在） | PASS |
| G3 | T119 状态 | `TASKS/next/T119.md:14` = 已收口，删掉未受管的 `/usr/share/applications/bettbox.desktop`、备份在 `/root/bak-ux-r72/`；设备 `ls` 该路径 = 没有那个文件，`/root/bak-ux-r72/bettbox.desktop.r72` 在位（备份名带 `.r72`，见 §3.3）；引用 `reports/ux-shell-apps-r72-20261210.md`（存在） | PASS |
| G4 | T121 状态 | `TASKS/next/T121.md:14` = 已收口（电源键链路 H30 用户验收 + H32 后 S5 自动旋转转绿，遗留仅 `AccelerometerOrientation` 属性面）；引用 `reports/ux-device-forensics-r72-20261210.md`（存在）。注：本条判据本质是用户人肉验收，审计面只能核「报告在 + 措辞与 H30/H32 一致」，不能替代验收 | PASS（口径受限） |
| G5 | T123 状态 | `TASKS/next/T123.md:8` = 已收口，真因 `gnome-session-init-worker` 撞 systemd `TransactionIsDestructive` ⇒ SIGABRT ⇒ greetd 重拉循环（`PITFALLS #889`），3 app×5 路径 0/3 复现；引用 `reports/session-abort-forensics-r72-20261210.md`（存在） | PASS |
| G6 | T124 状态 | `TASKS/next/T124.md:8` = **未结项**（事故内核 7.3.1；在机 7.3.6 上 4 种压力 ~7 min hangcheck 0 次；`DSI-1 atomic commit EBUSY` 90 s 内 7 次）；引用 `reports/t124-gpu-hang-repro-r72-20261210.md`（存在）。与「未结项」口径自洽，未虚报收口 | PASS |
| H | 无任何「aw88461 series 已发」的声称 | `grep 'aw88461-followup' versions/` ⇒ **0 命中**（`versions/send-log.tsv` 只有 `aw88461-20261201`(序号 26) 与 `aw88461-20261201-v3`(序号 27) 两条历史行）；`grep -rn 'aw88461-followup' patches/upstream/aw88461-followup-20261210/` ⇒ 仅 1 条自指（README.md:10 命名理由），`grep -riE '已发\|已投递\|sent-2026\|send-approval\|git send-email'` 在该目录 ⇒ **0 命中**，README:3 明写「**只备料，未投递**」；`out/**` 命中均为 prep 台账且自述未发（`out/host-queue/20261210T111534/bot-review-all.log:13`「未投递 … 自述『未发』」、`out/aw88461-marco-r72/INDEPENDENT-VERIFY.md`、`lane-L-alternate/README.md`） | PASS |

旁证（未列入声明，顺手复核并全部对上）：`python3 scripts/msg-style-check.py patches/upstream/aw88461-followup-20261210/` ⇒ `VERDICT: GREEN`（封面 + 10 枚全 OK）；三封回信 `--reply` ⇒ 3/3 `GREEN`（各「自有正文 12 行 / 引用 0 行」）；`gates-lane-0001-0005.log` 内 checkpatch 5 枚均 `total: 0 errors, 0 warnings, 0 checks`，G4 `rc=0`，G5b 改前正好 4 条诊断。

## 2. 结论

- 声明集与实测**无一条相反**：唯一不能坐实的是 A5（设备 user manager 总线不可达），已用 PID 启动时刻（10:40:3x < 10:50:55 首次 `dpkg -i`）+ `dpkg --audit` 0 行替代，且任务口径本就允许记 cannot-verify。
- 收口事实面（`dpkg -V` 静默 / `elden2` 成对在版 / 二进制 sha 未变 / 会话未重启）四点互相独立且全部自洽，是本轮最强的一组证据。
- 补丁集「零外发」可核：发送台账无 `aw88461-followup` 行，目录内无任何 send 痕迹，README 首行自称未发。

## 3. 文档读数不准（均为 P2，改正即可，不阻塞）

1. `reports/phosh-repack-deb-r72-20261210.md:59` —— `dpkg -l phosh phosh-common` 记作「两行均 `ii … 0.59.0-1+b1+elden2`」，实测状态位是 **`hi`**（`phosh`/`phosh-common` 在 `apt-mark showhold` 里，hold 位使 `i`→`h`）。版本号无误，只是状态位写错；建议改成「两行均 `hi`（已 hold）… 0.59.0-1+b1+elden2」，与同报告 §6.1「`apt-mark showhold` 含自编件 phosh phosh-common」自洽。
2. `patches/upstream/aw88461-followup-20261210/README.md:13` —— 标题写「逐条判词（**10 组**，含取舍理由）」，紧接的表格实际 **11 行**（#1–#11，末行是「两天内 3 个系列太快」流程项）。而 `reports/aw88461-marco-triage-r72-20261210.md:21` 与 `INDEX.md:23` 都写「11 组」⇒ README 的组数少算一项。最小修法：只改标题为「11 组」。
3. `out/aw88461-marco-r72/lane-L-alternate/README.md:6` —— 「唯一真源 = `../aw88461-followup-20261210/`」是**断链**（相对该目录解析成 `out/aw88461-marco-r72/aw88461-followup-20261210/`，`ls` 确认不存在）；该文件正文与 `patches/upstream/aw88461-v4-20261210/README.md` 逐字相同（v4 redirect 文本被复制到 lane L 目录，连「本目录只剩这一行说明」「本目录 5 枚」都搬了过来）。最小修法：把该行改成 `../../../patches/upstream/aw88461-followup-20261210/`，或把本文件换成本线程自己的说明（本目录 5 枚 + `reply-marco-cover-compliance.txt`）。

另记两条**已有文档记录、无需本轮改**的开放项（不是虚假声明，但发前必须处理）：
- 三封回信草稿的 AI 披露段在正文**末尾**（`reply-marco-driver.txt` 尾部 `---` 之后那段 `*** AI-assistance disclosure ***`），与 `AGENTS.md`「三件前提 ①开头如实披露」以及 `.pi/AGENT-OPS.md` §7 的顺序要求相反；替换版 `out/aw88461-marco-r72/lane-L-alternate/reply-marco-cover-compliance.txt` 已存在。`reports/aw88461-marco-triage-r72-20261210.md` 的「附」段自己已点出这条（§附 ①），所以属于「本报告已认账的待改」，不发就不算事故。
- `patches/upstream/aw88461-followup-20261210/README.md:56` 声明门禁日志只覆盖 0001–0005、0006–0010 由父代理同口径复跑；`gates-lane-0001-0005.log` 内部引用的路径仍是旧名 `patches/upstream/aw88461-v4-20261210/00xx…`（历史日志，非活指针，README 已解释合并过程）。

## 4. 复现（全部只读，可直接粘贴）

```sh
cd /home/xuqianhui/y700-elden
# F
timeout -k 5 20 git rev-parse HEAD; timeout -k 5 20 git status --porcelain; timeout -k 5 20 git log --oneline -3
# C
timeout -k 5 60 python3 scripts/reports-orphan-check.py --check
# B（约 1 分钟，末行应为 "== 汇总: FAIL=0  WARN=22 …"）
timeout -k 10 400 bash scripts/check-doctor.sh | tail -1
# E
cd patches/upstream/aw88461-followup-20261210 && timeout -k 5 30 sha256sum -c SHA256SUMS; ls ../../../patches/upstream/aw88461-v4-20261210/
# H
cd ../../.. && grep -c aw88461-followup versions/send-log.tsv   # 期望 0
# A（设备，只读）
timeout -k 5 60 ssh -o ConnectTimeout=8 root@192.168.7.1 \
  'dpkg -V phosh phoc phosh-osk-stevia phosh-mobile-settings phosh-tour libgmobile0; echo RC=$?; \
   dpkg -l phosh phosh-common | tail -2; sha256sum /usr/libexec/phosh /usr/bin/phoc; \
   ps -eo pid,lstart,comm | grep -E "ph(osh|oc)"; grep phosh /var/log/dpkg.log | tail -3; dpkg --audit | wc -l'
```

## 5. 审计守则遵守

- 未运行任何改变设备状态的命令（无 `dpkg -i`/`apt`/`systemctl restart`/`install`/写文件）；只做 `sha256sum`/`ls`/`dpkg -V`/`dpkg -l`/`ps`/`grep`/`dpkg --audit`/`apt-mark showhold`（只读）/`loginctl list-sessions`/`systemctl --user list-jobs`（失败即止，未重试改路径写操作）。
- 仓库面只读：未 `git commit`/`git add`/改任何 tracked 文件；`check-doctor` 与 `msg-style-check` 只读运行（`check-doctor` 输出落 `/tmp/r72-doctor.log`，仓外）。
