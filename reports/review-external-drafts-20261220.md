# 外发文稿独立审核记录（2026-12-20）

> 性质：**只审稿 + 直接改文字**。零外发（未开 issue/MR、未评论、未 push、未发邮件）、零设备动作、未 commit。
> 权威口径：`upstream-contribution-gate`（U1–U26）、`upstream-pr-etiquette`（World/Phosh/*）、`upstream-kernel-style`（短/人话/不 chatbot）。
> 机检：`~/.pi/agent/bin/upstream-gate check --no-receipt --offline`（不落 receipt、不真发）+ `python3 tools/redline-check.py`。

## 0 结论

| 项 | 结果 |
|---|---|
| 审核件数 | **9 个文件**（ATL 3 + Phosh 6） |
| 直接改了 | **9 个文件**（6 份草案/清单 + 3 份报告；详见 §2） |
| 全部仍未外发 | 是：所有草案头 `NOT SENT` / `NOT PUSHED` 保持；本轮零投递命令 |
| 机检结论 | 逐份 `upstream-gate check --no-receipt`：**无正文级 FAIL**（改后）；余下 FAIL 全属「投递前必须补的 check 参数」（U4 查重证据、U19 偏好证据） |
| 红线 | 两仓 `python3 tools/redline-check.py` → **rc=0**（ATL `REDLINE OK: 43 files / 95 hits`；Phosh `REDLINE OK: 188 files / 845 hits`） |
| 机型词 / 本机路径 | 外发正文 grep = **0**；内部清单只剩 1 处公开 fork 远端 `…:xuqianhui1001/phosh.git`（非本机路径，留）与报告 1 处「零 y700 写入」（内部件，留） |
| IME 新草案 | `armlinux-ime:patches-userland/zh-ime-pipe-selection-20261220/` **尚不存在**（`ls` → No such file or directory）；本轮 **未生成**，未审 |

## 1 规范读数（审核时现读，判据出处）

- `upstream-gate` 长度硬线（`cpg/upstream_gate.py:350` `LENGTH_LIMITS`）：`gitlab/issue` soft 1600 / hard 3200 字符、40 / 80 行；`gitlab/reply` **12 / 22 行**。
- `U24` 升级（`data/escalation.tsv:5`）：`world/phosh/phosh` 的 **U7 = strikes 2 → FAIL** ⇒ 该仓任何长度/噪声 WARN 都会被抬成 FAIL。
- `U9` 披露（`DISCLOSURE_REQUIRED_REPOS`）：`world/phosh/*` 强制 `Assisted-by:` 行，**散文句不算**（`RE_ASSISTED` 要 `^Assisted-by:` 行）。
- `U18` 超前承诺正则含 `follow[- ]?up`、`will also`、`后续`、`计划`。
- 真人偏好（`data/preferences.tsv`）：`world/phosh/phosh` = style；`world/phosh/stevia` = route（先 pin down design）；`world/phosh/gmobile` = naming。

## 2 已直接改的文件（改前 → 改后）

### A) ATL（`/home/xuqianhui/projects/armlinux-atl`）

| 文件 | 改动 |
|---|---|
| `patches-userland/atl-resources-sdk-issue-20261220/DRAFT.md` | ① 披露行 `Assisted-by: pi coding agent (LLM)` → `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`（human in the loop：作者校对/编辑，coding agent = pi）；② `via EarlyPackageParser.parseTargetSdkInt()` → `(a new EarlyPackageParser.parseTargetSdkInt())`（上游只有 `parseMinSdkInt`，原话会被读成既有 API）；③ `lives to timeout` → `ran to the 60 s timeout`（与 r74 的 `-t 60` / `atl_rc=124` 对齐）；④ 压缩措辞把正文从 1194 控回 **1196 字符 / 12 行**（仍 ≤1200） |
| `patches-userland/atl-resources-sdk-issue-20261220/EVIDENCE.md` | 同步 @125/@127：长度 1194 → **1196**，披露行写全 human-in-the-loop 口径 |
| `reports/atl-resources-sdk-draft-20261220.md` | §0/§1/§3 的 1194 → 1196；§4 加一行「独立审核已改 3 处，其余待审点未关闭」 |

### B) Phosh（`/home/xuqianhui/projects/armlinux-phosh`）

| 文件 | 改前 | 改后 | 触发规则 |
|---|---|---|---|
| `patches-userland/external-drafts-20261220/phosh-gcc-panels-issue-draft.md` | 正文 **34 行 / 1862 字符**；无 `Assisted-by:` 行；有 `Hi,` 开场与重复的结尾 Background 段 | **27 行 / 1521 字符**；尾部 `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`；删 `Hi,` 与重复段；事实/行号/前后读数/提问一字未减 | 1862 > 1600 软线 → U7；`world/phosh/phosh` U24 把 U7 抬成 FAIL；U9 缺 `Assisted-by:` |
| `patches-userland/external-drafts-20261220/stevia-350-design-reply-draft.md` | 正文 **37 行 / 1819 字符**；含 `follow-up`；无锚点 | **19 行 / 1138 字符**；去 greeting；`follow-up` → `separate topic`；补 #72 URL 锚点；六问编号 1–6 逐条对应 guido 13:42 的六问 | U7 回帖硬线 **22 行**（37 行 = FAIL）；U18 `follow-up`；U8 无锚点 |
| `patches-userland/external-drafts-20261220/pms-26-link-comment-draft.md` | `Assisted-by: pi coding agent (LLM)` | 补 `; reviewed and edited by the author.`（3 行 / 180 字符） | 与本批披露措辞统一 |
| `patches-userland/external-drafts-20261220/wayland-343-readonly-checklist.md` | 待审点 6 只说「plain disclosure」 | 写明统一措辞与位置（commit 尾 + MR 描述各一行，不写段落） | 同上 |
| `patches-userland/external-drafts-20261220/phosh-2005-rebase-checklist.md` | 硬件型号测试行「留人工决定」 | 加一条：rebase 本来就要重写两枚 commit，顺手 scrub 无额外代价；披露行措辞固定 | 外发前止损 |
| `reports/phosh-external-drafts-20261220.md` | — | 追加 §6「独立审核后修订」表 + 机器读数 | 记录 |

## 3 逐件审核判读（改后读数）

| 草案 | 落点 | 查重/贡献要求 | 长度（改后） | 披露 | 证据锚点 | 机型词/本机路径 |
|---|---|---|---|---|---|---|
| ATL `DRAFT.md` | `api-impl`（ATL 资源层）✓ | 见 §4 P2-1（`state=all` 查重 130 issues / 377 MR / 8 branches，无同题；无 `CONTRIBUTING*`、issue 无 CI 门） | 12 行 / 1196 字符 ✓（etiquette ≤1200） | `Assisted-by:` + 作者校对 ✓ | `Build.java:134-153`、`Build.java:144`、`AssetManager.java:130`、`android_content_res_AssetManager.c:139-145`、`0x7f07009a`、前后读数 ✓ | 0 / 0 ✓ |
| phosh gcc-panels issue | phosh（Wi-Fi 状态页 → `phosh_util_open_settings_panel`）✓，且保留三选一背景 | **待补**：本仓无该 issue 的 `state=all` 查重记录（见 §4 P1-1） | 27 行 / 1521 字符 ✓（<1600 软线） | `Assisted-by:` ✓ | `wifi-status-page.ui:83-84`、`util.c:938-967`、`top-panel.c:366-375`、`meson.options:17`、`ms-application.c:325-326`、before/after 实测 ✓ | 0 / 0 ✓ |
| stevia !350 reply | stevia（先 pin down design，prefs=route）✓ | reply 挂在既有 MR 线程（attach），不另起件 ✓ | 19 行 / 1138 字符 ✓（<22 硬线，>12 软线 WARN） | `Assisted-by:` ✓ | #72 URL、`src/layouts/us-split.json`、`src/pos-input-surface.c`、`!351` ✓ | 0 / 0 ✓ |
| pms #26 评论（可选） | phosh-mobile-settings ✓ | 挂在既有 #26，点向 Draft !418 ✓ | 3 行 / 180 字符 ✓ | `Assisted-by:` ✓ | MR URL ✓ | 0 / 0 ✓ |
| wayland-343 清单 | wayland-protocols（协议层）✓ | 只读清单、不复制正文、不催不 ping ✓ | 内部件（不适用） | 待审点 6 已写明措辞 | 9 文件、两 XML sha256、scanner 五模 | 0 / 0 ✓ |
| phosh !2005 rebase 清单 | phosh/phosh ✓ | `approved=true` + `need_rebase`；只动 `src/monitor/monitor.c`；range-diff 两枚 `=`；有回滚 ✓ | 内部件 | §2.3 写明披露行 | push 命令标 `DO NOT RUN` ✓ | 1（公开 fork 远端 URL）/ 0 |

## 4 未关闭项（不改正文，留给外发门/父会话）

### P1（投递前必须做，否则门禁红）

1. **`World/Phosh/phosh` issue 缺 `state=all` 全量查重记录**：本仓 `reports/phosh-external-drafts-20261220.md` §1–§3 只写了「关联 `!1952` / `da1c0ea1`」，没有 `upstream-gate dedup` 或 `scripts/upstream-context-mining.py --project World/Phosh/phosh --find "…, …, …"` 的读数（同义词 ≥3、issue+MR 双面、不限时间）。
   最小的修：投递前跑一次 dedup 并给 `--attach-decision`（若撞 #26 / 旧 issue，改在那件里追加；`pms #26`、`phosh` 历史「Wi-Fi 设置」类件要一起扫）。
2. **两份 check 参数必须在真投时给**（我这轮是离线审稿，SKIP/FAIL 不代表正文有问题）：
   - `--dedup-evidence /tmp/ug-dedup.json`（每仓一次，TTL 4h）；
   - `--preference-evidence /tmp/ug-prefs.json`：`world/phosh/phosh` 要 `style` 维、`world/phosh/stevia` 要 `route` 维（`upstream-gate prefs --repo …` 现读）；
   - `--channel-evidence`（probe）、`--flood-evidence`（flood）、`--reviewed-by`。
3. **ATL 查重证据未留盘**：`EVIDENCE.md` §3 写明「全量 JSON 仅落临时目录，不入本仓」⇒ 真投前必须重跑（`/tmp/ug-dedup.json` 等现为 gopeed 的旧件，不能复用）。

### P2（记录 / 建议）

1. **ATL issue 是否加一句「已读 `#44`」**：现正文 1196/1200 只余 4 字符；加任何字都要先删等量内容。判读已写在 `EVIDENCE.md` §3，建议**不加**（那件是 `SDK_INT` 过低的老讨论，不是同题）。
2. **行号是 12-19/12-20 的读数**：phosh 五处 `file:line`（`wifi-status-page.ui:83-84` 等）来自设备仓 t138 备料，本轮未联网复核；投递前按上游 `main` 现查一遍（行号漂移是最常见的「不实锚点」）。
3. **`#82` 引用已删**：原 stevia 稿写 `automatic use of wide layouts on wide screens (cf. #82)`，本仓只有 `reports/stevia-upstream-prep-20261215.md:109` 把 #82 列为 landscape 相关 issue，**无标题原文**；为避免挂错号，改成 `automatic wide layouts on wide screens is a separate topic`（#72 URL 保留）。要恢复引用先现查 #82。
4. **stevia 回帖 19 行 > 12 行软线**：硬线 22 行过了，软线是 WARN；六问逐条答完很难压进 12 行。若 guido 再嫌长，可改成「一句结论 + 指向 MR 描述里的设计段」。
5. **`phosh !2005` 提交信息里的硬件型号行**：已在清单 §6 标出——rebase 本来重写两枚 commit，顺手 scrub 零成本，建议人工裁一次。
6. **`phosh !2005` 的 AI 披露行措辞**：现为 `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`（r83 那轮已写过 `reviewed and edited` 口径），rebase 勿改。
7. **pms #26 那条是可选件**：一句话 + AI 行，3 行。若 #26 已有同样指针或用户不想多一条评论，**不发**（不催不 ping）。
8. **`wayland-343` 清单的 `README.md`/`mr-description.md` 哈希漂移**：清单已把它列为待核，本轮未裁决（需读设备仓现有件，本轮只读主机侧）。

## 5 复现命令与读数

```bash
# 1) 红线棘轮（两仓）
cd ~/projects/armlinux-atl   && python3 tools/redline-check.py   # REDLINE OK: 43 files / 95 hits   rc=0
cd ~/projects/armlinux-phosh && python3 tools/redline-check.py   # REDLINE OK: 188 files / 845 hits  rc=0

# 2) 抽正文（PASTE-BEGIN…END 或 ```text 块）再逐份过门禁（--no-receipt，不落 receipt、不外发）
sed -n '/---PASTE-BEGIN---/,/---PASTE-END---/p' \
  patches-userland/atl-resources-sdk-issue-20261220/DRAFT.md | sed '1d;$d' > /tmp/atl-body.md
# → 12 行 / 1196 字符；check rc=1 FAIL=1(U4 缺 dedup 证据) WARN=2(U10,U15) SKIP=2(U6,U12)

awk '/^```text/{f=1;next} /^```$/{f=0} f' \
  patches-userland/external-drafts-20261220/phosh-gcc-panels-issue-draft.md > /tmp/ph-issue-body.md
# → 27 行 / 1521 字符；U7 PASS（改前 34 行 / 1862 字符 = U7 WARN → U24 抬成 FAIL）、U9 PASS（改前 FAIL）

awk '/^```text/{f=1;next} /^```$/{f=0} f' \
  patches-userland/external-drafts-20261220/stevia-350-design-reply-draft.md > /tmp/stevia-body.md
# → 19 行 / 1138 字符；U7 WARN(>12 软线，未越 22 硬线)、U8 PASS、U18 已清（改前 37 行 = U7 FAIL + U18 follow-up FAIL）

awk '/^```text/{f=1;next} /^```$/{f=0} f' \
  patches-userland/external-drafts-20261220/pms-26-link-comment-draft.md > /tmp/pms-body.md
# → 3 行 / 180 字符；U7/U8/U9 PASS

# 3) 机型词 / 本机路径
grep -rniE 'elden|TB322FC|Lenovo|/home/|/Users/|xuqianhui|y700' \
  ~/projects/armlinux-atl/patches-userland/atl-resources-sdk-issue-20261220/ \
  ~/projects/armlinux-atl/reports/atl-resources-sdk-draft-20261220.md          # 0 命中（rc=1）
grep -rniE 'elden|TB322FC|Lenovo|/home/|/Users/|xuqianhui|y700' \
  ~/projects/armlinux-phosh/patches-userland/external-drafts-20261220/ \
  ~/projects/armlinux-phosh/reports/phosh-external-drafts-20261220.md
# 2 命中：phosh-2005-rebase-checklist.md:18（公开 fork 远端 xuqianhui1001/phosh.git）
#          reports/phosh-external-drafts-20261220.md:116（内部句「零 y700 写入」）

# 4) IME 新草案是否存在
ls ~/projects/armlinux-ime/patches-userland/zh-ime-pipe-selection-20261220/   # No such file or directory
```

## 6 边界

- 本轮**未**：开 issue/MR、评论、改 MR 描述、push、发邮件、碰设备、`git commit`、写 `SENT.md`。
- 改动的 9 个文件全部留在**未提交**工作区（ATL 3 个 M、Phosh 6 个 M），由父会话统一收尾。
- 未碰 `~/y700-elden` 里同轮其他脏文件。
