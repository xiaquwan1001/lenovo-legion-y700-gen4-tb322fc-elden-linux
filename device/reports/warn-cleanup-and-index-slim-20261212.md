# WARN 清账（20 → 16）+ 入口管理层精简（INDEX 66 KB → 30 KB）— 2026-12-12 主会话

> **性质**：用户指令「清理 warn，精简管理层」的一次性执行轮。写面 = 本文件 + 下表列出的实体改动。
> **零设备写**（只读 SSH 一次取现态）、**零外发**、**零内核/镜像构建**。
> 口径沿用 `reports/warn-triage-r90-20261212.md`（三态：本轮修 / 已登记豁免 / 状态性）。

---

## 0 现查读数

| 量 | 改动前 | 改动后 | 命令 |
|---|---|---|---|
| `check-doctor` 全量 | **FAIL=0 / WARN=20 / rc=0**（r90 基线 19 + 1 抖动） | **FAIL=0 / WARN=16 / rc=0**（墙钟 11.5 s） | `timeout -k 10 600 bash scripts/check-doctor.sh` |
| `INDEX.md` 体量 | 424 行 / **65 965 B** | 257 行 / **30 573 B**（**−35 392 B / −53.7%**） | `wc -lc INDEX.md` |
| `INDEX.md` §0 段数 | 20 段 ★ + 3 块无星摘要 | **4 段 ★**（全部 2026-12-12）+ 1 行下沉指针 | `grep -c '^> \*\*★' INDEX.md` |
| `check-doc-assets.sh` | PASS（263 文件） | **PASS**（263 文件 / checked 2554 / missing 0） | `bash scripts/check-doc-assets.sh` |

---

## 1 WARN 逐条清账（4 条已清，逐条带复核）

| # | 门 | 原 WARN | 处置 | 复核（改后门输出） |
|---|---|---|---|---|
| 3 | §5d | `无版本号构建拷贝 1 个：out/boot-elden.img` | 删件。**判据 = 与 `out/boot-elden-vk206.img` md5 逐字节相同**（`52113a66…59f59`，两件都 86 257 664 B，`out/boot-elden-vk206.manifest` 记 `image_sha256=6fd3d574…66ac6e`）；vk206 原件在盘 ⇒ 零信息损失。人肉 `fastboot boot` 仍可用 vk206 路径 | 该行消失 |
| 7 | §8 | `PITFALLS 索引 #286/#287 正文只在专题报告` | **根因 = 文件序号 vs 条目号错位**：`sessions/286-*.md` 的 H1 写成 `# 286 —`、定义写 `## #650`，`pitfalls-index.py` 因此同时抽出 286 与 650 两条 ⇒ 索引里 543/544 两行是**老号残迹**（同一正文已由 289/290 行 `#650`/`#651` 登记）。修法 = ① 两个文件 H1 改为 `# 650 —` / `# 651 —`（旧文件名前缀在正文首行注明）；② 删索引 543/544 两行；③ `pitfalls-index.py --write` 重排首列（序号 = 行号，151 行纯机械 diff） | §8 全绿（含 `PITFALLS 索引条目均有 sessions 正文`、`索引表可由 sessions/ 重建出同一张表`） |
| 9 | §29 | `out/d23-kdump-20261201：记录指向不存在的 out/boot-elden-vk199.img` | 删 `SHA256SUMS.tsv` 里那一行。**判据 = 该 sha（`90bbd750…f97f`）另有两条账**：`versions/vk-registry.tsv` vk199 行 + `out/boot-elden-vk199.manifest` | 该行消失 |
| 10 | §10 | `HISTORY/days 落后 4 条` | `bash scripts/gen-history.sh`（生成 75 个日文件） | `--check` = `OK: 对账一致`（days 2508 / HEAD 2474，含回填分支） |

**顺带修掉的一处文档漂移（不是 WARN，是更正错）**：`DEVICE/README.md` §1.1 首条现态停在 **vk205**（2026-12-11 实测），而设备实测在机 = **vk206**。
本轮只读 SSH 现查：`uname -r` = `7.4.0-rc6-debug-vk189-suspend-rustbinder-g06781135fc2d`、`boot_b` sha = `f7eb919e…d959be`、`systemctl --failed` = 0
⇒ §1.1 新增 ★现态（vk206，压过下面全部），原 vk205 条降为 ★历史现态。
**这条同时消掉了本轮新引入的 §15 WARN**（INDEX §0 下沉后 `在机 vkNN` 一句被搬走 ⇒ 跨文档比较取不到号）：§0 补一行「设备现态（vk206）」后 §15 全绿（`跨文档一致：INDEX §0 与 DEVICE §1.1 首条都指向 vk206`）。

## 2 未清的 16 条（归类见 r90，本轮无新增口径）

| 类 | 条数 | 条目 |
|---|---|---|
| 已登记豁免（台账有行 + 到期/触发条件） | 7 | 源树不可核 29 行（`kernel-src-archive.tsv`）、账本例外（`vk-ledger-known-issues.tsv`）、云盘归档 109 件（`offsite-archives.tsv`）、本地 divert ×2 + 白名单 `.mo` ×1（`local-bins.tsv`，到期 2027-03-31）、`/tmp` 树 26 棵（到期 **2026-12-20**，aw88461 v2 发完清） |
| 诚实未核 / SKIP | 5 | `build/daily/vmlinux` 无 BTF、夹具 `/init` 漂移（历史快照）、订阅台账 `linux-firmware@kernel.org` unknown、§42 `--self-test`（预算原因默认 SKIP）、§44 树不在机 ×2 |
| 状态性（设备/环境现态） | 3 | 在机 UTS 命中 vk205/vk206（同提交）、`hci0` Powered=no（BT 未上电）、未登记 worktree 22 条（同 `/tmp` 到期日） |
| 性能抖动 | 1 | §5f 子门墙钟 15–17 s 跨单门 16 s 预算边界（时有时无） |

> `/tmp` 26 棵与 worktree 22 条**本轮故意不删**：其中 `aw88461-v2*`/`aw88461-fu-*` 是 aw88461 v2（2026-12-20 投递）的在飞工作树；r90 已登记「到期 = 2026-12-20，处置 = 登记或删」。

---

## 3 「精简管理层」= 入口文档层（INDEX §0）下沉

### 3.1 做了什么

`INDEX.md` §0「现在一页」已膨胀到 **424 行文件里的 192 行、20 段 ★ + 3 块摘要**（同一入口里叠着 12-09→12-12 四天的逐轮叙事）。

下沉范围 = **原第 35–192 行 + 第 194–205 行（170 行，24 555 B）逐字搬运** →

- 目标件：`TASKS/sessions/2026-12-12-INDEX-s0轮次下沉.md`（180 行；头部 = 来源 sha、口径声明、Hxx 声明）
- 原位保留：**最近 4 段 ★（全部 2026-12-12）** + 1 行指针 + §0 底部两条口径行（`TASKS/HUMAN.md` 指针、12-02 §0 沿革指针）
- 新增一行「设备现态 vk206」补 §15 判据所需 token

### 3.2 零丢失复核（可复跑）

```bash
git show HEAD:INDEX.md > /tmp/orig_index.md     # 搬运前的已提交版本
python3 - <<'PY'
o=open('/tmp/orig_index.md').read().split('\n')
exp='\n'.join(o[34:192])+'\n\n'+'\n'.join(o[193:205])+'\n'
d=open('TASKS/sessions/2026-12-12-INDEX-s0轮次下沉.md').read()
print(d[d.index('---\n\n')+5:]==exp)          # True
PY
```

实测输出 **`identical: True`**（两边都 24 555 B）。搬前 `INDEX.md` sha256 = `e0b56ef739edef156517c223645998c56f632ba072a1554c5409865e68bf6bbf`（下沉件头部已记）。

### 3.3 接线（正文离开 INDEX 后资产路径不失校验面）

`scripts/check-doc-assets.sh` 的 `default_files()` 增一行（同 2026-12-08 两件的既有口径）：
`TASKS/sessions/2026-12-12-INDEX-s0轮次下沉.md` ⇒ 扫描面 263 文件、`checked=2554 missing=0`。
顺带把 `scripts/linux-state-audit.sh` 头注里的 `INDEX.md:239,260,358` 改成章节式引用（`§1`/`§3`），避免行号随下沉失效。

---

## 4 复跑命令（全只读）

```bash
timeout -k 10 600 bash scripts/check-doctor.sh          # 期望 FAIL=0 / WARN=16 / rc=0
timeout -k 10 180 bash scripts/check-doc-assets.sh      # 期望 PASS: missing=0
timeout -k 5 120 python3 scripts/pitfalls-index.py --check   # 期望 OK（697 行一致）
timeout -k 5 120 bash scripts/gen-history.sh --check    # 期望 OK: 对账一致
timeout -k 5 60 bash scripts/check-doctor.sh --only 15  # 期望 FAIL=0 / WARN=0（vk206 两处一致）
```

## 5 遗留与下一步

- `/tmp` 26 棵 + worktree 22 条 → **2026-12-20（aw88461 v2 发完）** 清，处置见 r90 #19/#20。
- §42 `--self-test` 若本轮之后改过 send 链 ⇒ 必须 `FORCE=1 scripts/doctor/42-send-preflight.sh` 复核。
- 入口层进一步精简（可选下一步）：`INDEX.md` 头部仍有 4 条"历次下沉说明"引用块（12-07 第三十九轮等），可再合并成一条"历次下沉索引"；`TASKS/NEXT.md` 指针区逐轮追加，也可按同样口径滚动下沉。
