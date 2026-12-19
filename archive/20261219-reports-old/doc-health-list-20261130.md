# 文档/工具卫生清单 — 2026-11-30（只读巡检；**只出清单，未改任何其它文件**）

> 巡检角色：`doc-audit-lead`（只读 lane）。时间窗 **2026-11-30 09:33–09:42 CST**。
> **本文件自身在落盘瞬间也是一篇"孤儿报告"**（见 §1-10）——落盘时机 = 并发 lane 正在往 `reports/` 写新件（09:36 877 篇 / 09:38 879 篇），
> 所以**下文所有"篇数/孤儿数"都带时间戳**，复跑会变；判据命令都给了，按命令现查为准。
> 三档口径：**本轮必改** = 现在跑门就是红的，或同一事实在文档里有两种相反说法；**可延后** = 不影响门，但属真实欠账；
> **豁免** = 已登记的存量噪音，给出理由与登记处，**不要修**。

---

## 0. 本轮读数（基线 → 收尾）

| 项 | 命令 | 读数 |
|---|---|---|
| 全局文档体检 | `~/.pi/agent/bin/docs-health --brief` | `0 FAIL / 0 WARN / 0 NOTE · 170 个文档 · 14 个项目`（09:34 与 09:39 两次同值） |
| 本仓门禁（**基线**） | `scripts/check-doctor.sh` | **FAIL=0 / WARN=5**，墙钟 11.900s（09:33:5x）—— 此时 `reports/` 上还没有并发 lane 的新件 |
| 本仓门禁（**收尾**） | `scripts/check-doctor.sh` | **FAIL=2 / WARN=6**，墙钟 13.3s（09:42）。两条 FAIL = §31 / §33，**均由并发 lane 本轮新写的报告 + 本文件自身引起，非文档改动引入**（见 §1-4/5/6/10）；第 6 条 WARN = §8f 粗筛点了本文件名（与本文件同因） |
| 孤儿报告 | `python3 scripts/reports-orphan-check.py --check` | 09:36：877 篇 / 孤儿 **2**（99.8%）；09:38：879 篇 / 孤儿 **3**（99.7%）；09:42：孤儿 **4**（99.5%，含本文件与并发件 `comm-track-20261130-c.md`） |
| 索引新鲜度 | `scripts/check-doctor.sh --only 31` | **FAIL**（`reports/README.md` 过期） |
| 死链/资产 | `scripts/check-doc-assets.sh` | `checked=883 missing=0 skipped=7 files=59` → **PASS** |
| 进度数字 | `scripts/check-progress-counts.sh --tsv` | G1 36/37 · G2 10/13（与 §0 一致，未漂） |
| 章节路由 | `scripts/check-doctor.sh --only 30` | FAIL=0（7/7 路由、639 文件 94 处 §N 引用全命中） |

**`check-doctor` 的 6 条 WARN 归类**（前 5 条落 §3 豁免；第 6 条是本文件自身的副作用，随 §1 的指针消）：

| 门 | WARN 摘要 | 归类 |
|---|---|---|
| §5d 内核身份表 | 源树不可核 72 行（`geekidos-linux/` 不在盘） | 豁免（已登记 `versions/kernel-src-archive.tsv`） |
| §5d | 账本已登记例外（`uts_dup*` / `num_ne_tag`） | 豁免（`versions/vk-ledger-known-issues.tsv`） |
| §5d | 无版本号构建拷贝 1 个：`boot-elden.img` | 豁免（构建产物，门本身声明"不拦构建"） |
| §5f ABI | `build/daily/vmlinux` 无 `.BTF` 段 | 豁免（该树未开 `CONFIG_DEBUG_INFO_BTF`，非缺陷） |
| §20 磁盘根镜像门 | 夹具 `/init` 与真源漂移（34584 B vs 35461 B） | 豁免（夹具是历史快照，门自带说明"属预期"） |
| §8f 粗筛 | 点了本文件 `archive/20261219-reports-old/doc-health-list-20261130.md`（"报告无人引用"） | **非独立缺陷**：它就是 §33 的同一事实（本文件为孤儿）。随 §1-4/1-5/1-10 的指针一起消 |

---

## 1. 本轮必改（P1 × 10）

| # | 严重度 | 位置 | 现状（证据） | 一句修法 | 判据命令 |
|---|---|---|---|---|---|
| 1-1 | **P1** | `PITFALLS/sessions/619-自编phoc的Xwayland路径编成构建目录.md:36` | #787 正文"正解"仍写 **`-Dxwayland-path=/usr/bin/Xwayland`**（"若 phoc 支持运行期覆盖"），与同轮事实更正**相反**：phoc 0.59 **没有**该 meson 选项，`XWAYLAND_PATH` 编在 wlroots-0.20 subproject，运行期口子 = `WLR_XWAYLAND`（`archive/20261219-reports-old/phoc-xwayland-path-fix-20261130.md` §事实更正） | 把 :36 "正解"改为「wrapper 加 `WLR_XWAYLAND=/usr/bin/Xwayland`（零重编）+ 依赖节写 `xwayland` + `verify.sh` F3」，旧说法标 `作废（2026-11-30）` | `sed -n '30,40p' 'PITFALLS/sessions/619-自编phoc的Xwayland路径编成构建目录.md'` |
| 1-2 | **P1** | `PITFALLS/README.md:459`（#787 索引行，序号 419） | 索引行尾仍写「正解 = 重编给 `-Dxwayland-path=/usr/bin/Xwayland`（T72）」 | 同上改一句（索引只放一句话，把错误选项删掉） | `rg -n 'xwayland-path' PITFALLS/README.md` → 期望 0 命中 |
| 1-3 | **P1** | `TASKS/next/T72.md:22` vs `:10` | **同一文件自相矛盾**：:10「正解（2026-11-30 事实更正）= wrapper `WLR_XWAYLAND`」；:22 仍「仍欠：正解（重编 phoc 带 `-Dxwayland-path…`）」。而代码侧**已落地** `scripts/phoc-059-deploy.sh:125-126`（`exec env … WLR_XWAYLAND=/usr/bin/Xwayland`） | 删 :22 旧说法，改为「仍欠 = F3 判据进 `--offline` 基线 / 会话重启后回归一次」 | `rg -n 'xwayland-path' TASKS/next/T72.md` → 期望仅剩 :8 的根因描述 |
| 1-4 | **P1** | `archive/20261219-reports-old/phoc-xwayland-path-fix-20261130.md`（全篇） | **孤儿**：`rg -n 'phoc-xwayland' -g '!reports/**' <各角度>` = **0 命中** ⇒ doctor §33 FAIL | 在 `PITFALLS/sessions/619-…md` 末尾"指针"行加一句用途（≤4 文件名 + ≥8 字说明），如「处置全账（事实更正 + wrapper 落地 + F3 判据）= `archive/20261219-reports-old/phoc-xwayland-path-fix-20261130.md`」 | `python3 scripts/reports-orphan-check.py --check` |
| 1-5 | **P1** | `archive/20261219-reports-old/iris-rc5-adaptation-20261130.md`（并发 lane 09:3x 新落） | 孤儿（同上 0 命中）；`git status` = `?? archive/20261219-reports-old/iris-rc5-adaptation-20261130.md` `?? patches/upstream/iris-rc5-20261130/` | 该 lane 收口时在 `TASKS/next/T69.md`（或对应 dim）补一行指针；**不要**靠 `reports/README.md` 自证 | 同上 |
| 1-6 | **P1** | `reports/README.md`（整篇，124 688 B） | 生成器 ↔ 磁盘不一致 ⇒ §31 FAIL（`--only 31` 现查红） | `python3 scripts/reports-index.py` 重生成后提交（本 lane 只读，未跑写操作） | `scripts/check-doctor.sh --only 31` |
| 1-7 | **P1** | `TASKS/next/README.md`（表尾 :25，18 行） | 索引**缺 3 行**：文件有 `T71/T72/T73`、索引无（`TASKS/next/*.md` = 21 个 T 文件，索引 = 18） | 补 3 行，状态照 `TASKS/NEXT.md` §4.0a 抄（T71 ✅ / T72 🟡 / T73 🟡） | `ls TASKS/next/T*.md \| wc -l` vs `rg -c '^\| \*\*T' TASKS/next/README.md` |
| 1-8 | **P1** | `TASKS/next/README.md:15,19,20` 等（4 处） | 状态与权威表**相反**：T41 索引 `⏸ 外部审批（账号申请中）` vs NEXT.md `🟡 账号已批`；T60 索引 `🟡 分层升级未执行` vs NEXT.md **✅ 已收口**；T70 索引 `⬜ 未开工` vs NEXT.md **✅ 已收口**；T36 索引 `⏳ 需用户` vs NEXT.md `🟡 1/3 已过` | 4 行状态串逐条对齐 `TASKS/NEXT.md` §4.0a（索引是派发入口，反了会误导派工） | `python3 - <<'E'`（见 §4 脚本 ④） |
| 1-9 | **P1** | `INDEX.md:15`（§0 ⑪b） | 写死「`reports/` **796 篇 / 孤儿 0**（2026-11-29 收尾现查）」，现查 **879 篇 / 孤儿 3** ⇒ 状态数字漂 83 篇；且这是 §0 里**唯一没被门机器校验**的报告计数（`docs-health 0/0/0` 只在同一行，值仍对） | 该句改成"现查命令"式：`ls reports/*.md \| wc -l` + `reports-orphan-check --check`，或收尾时随 `reports-index.py` 一并重算 | `ls reports/*.md \| wc -l` vs `rg -n '796 篇' INDEX.md` |
| 1-10 | **P1** | `archive/20261219-reports-old/doc-health-list-20261130.md`（本文件） | 本文件落盘即孤儿（09:42 现查孤儿 4 篇，§8f 粗筛也点了它） | 总管合并时补 1 行指针，落 `TASKS/dim/D6.md` 的"文档与踩坑精简"行或 `TASKS/sessions/…`（`TASKS/dim/` 不在语料里，需落在 README/顶层 md/sessions/**） | `python3 scripts/reports-orphan-check.py --check` |

---

## 2. 可延后（P2 × 8）

| # | 位置 | 现状（证据） | 一句修法 | 判据命令 |
|---|---|---|---|---|
| 2-1 | `TASKS/NEXT.md:74`（另 `:33` 同文） | 聚合行「已收口 48 项（前批 29 + 本批 **19**）」但枚举只有 **18** 个 ID；下沉文件实为 **19 行**，漏的是 **T33** | 枚举里补 `T33`（或把 19 改成 18 并核对） | `rg -n '已收口 48 项' TASKS/NEXT.md` + `rg -c '^\| \*\*T' 'TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md'` → 19 |
| 2-2 | `TASKS/next/T55.md` + `TASKS/NEXT.md:75`（T55 行） | **同号两义**：T55 既在下沉文件（= droidloom `#65` 回帖，"已完成"），又是现役 🟡 行（= 真手指按 ⌫ 验收）⇒ 派工时看哪份都可能错 | 现役行改挂 `T55b`（或在行内明写「本行接续已收口 T55 的验收尾项」） | `rg -n '\*\*T55\*\*' TASKS/NEXT.md 'TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md'` |
| 2-3 | `PITFALLS/README.md:89/90`（序号 59 ×2）、`:100-102`（序号 69 ×3） | 索引**显示序号列**撞车 2 处、缺号 4 处（214/215/216/342）、非递增段多处（`:126-131`、`:339-346`、`:384`）。**`#NNN` 本身零重复、索引↔正文全命中**（§8 绿），故只是"列装饰"问题 | 一次性把序号列重排为 1..N（纯机械，不动 `#NNN` 与链接）；或在该列头注"仅为历史序号，身份看 `#NNN`" | `python3 - <<'E'`（见 §4 脚本 ⑤） |
| 2-4 | `INDEX.md`（96 791 B） | 11-27 `ca787f3fe` 精简到 **44 416 B**，3 天后回涨 **2.18×**（git 侧 `85f154361` 现 96 791 B），§0 已回到"读不完"体量 | 按既有范式把 ≥11-29 的 `★` 块逐字下沉 `TASKS/sessions/`，§0 只留结论 + 指针（`.pi/plans/2026-11-27-文档精简拆分归档.md` 同一口径） | `wc -c INDEX.md`（目标：回到 <50 KB 量级） |
| 2-5 | `PITFALLS/README.md`（156 485 B） | 11-27 瘦身到 127.7 KB，现 156.5 KB（+28.8 KB / 3 天）；仍是全仓最大 tracked md | 索引行"一句话主题"再压一遍：把判据/命令从索引行搬回 `sessions/` 正文（门 §8 已保证正文有定义，不丢信息） | `wc -c PITFALLS/README.md` |
| 2-6 | git 工作区（`git status --porcelain`） | 本轮改动**全部未提交**：`M scripts/phoc-059-deploy.sh`、`M scripts/deploy-desktop-shell.sh`、`M packaging/elden-userland/tools/verify.sh`、`?? archive/20261219-reports-old/phoc-xwayland-path-fix-20261130.md`、`?? archive/20261219-reports-old/iris-rc5-adaptation-20261130.md`、`?? patches/upstream/iris-rc5-20261130/` | 收口时一并 `git add` + 一条提交（文档/脚本同批，避免"设备已改、仓里没有"） | `git status --porcelain` |
| 2-7 | `packaging/elden-userland/tools/verify.sh:450-464`（新 F3 判据） | 新判据（Xwayland 基线）只写在**孤儿报告**里，角度文档（`RESOURCES/README.md` §5 脚本面、`DEVICE/CAPABILITIES.md`）零登记 | 在 `RESOURCES/README.md` §5 的 `verify.sh` 行补一句「F3 = Xwayland 基线（#787）」 | `rg -n 'F3' RESOURCES/README.md DEVICE/*.md` |
| 2-8 | `TASKS/dim/D10.md:73` | `reports/comm-track-20261130-b.md` 的**自然落点**（D10 维度行）不在孤儿门语料里（`TASKS/dim/` 被排除），现在只靠 `TASKS/sessions/2026-11-30-EGL平台修复与应用网格MR.md:25` 兜着 | 无需改指针（已合规），但**别人删归档时容易连带孤儿**：建议在 `TASKS/sessions/` 的常设 D10 段保留该行（现状已满足），本条只做提示 | `rg -ln 'comm-track-20261130-b' TASKS/sessions/` |

---

## 3. 豁免（给理由；**不要修**）× 7

| # | 项 | 理由（登记处） |
|---|---|---|
| 3-1 | §5d WARN：内核身份表 72 行"暂不可核" | `geekidos-linux/` 已清理，`versions/kernel-src-archive.tsv` 逐行登记；`TASKS/README.md` §0 运维行已明写口径。**是"核过没问题"与"没核"的区别，不是缺陷** |
| 3-2 | §5d WARN：账本已登记例外（`uts_dup2/12/14`、`num_ne_tag(vk184)`） | `versions/vk-ledger-known-issues.tsv` 内含理由；改这些会让 vk 身份表与真件脱节 |
| 3-3 | §5d WARN：`boot-elden.img` 无版本号 | 构建默认产物，门自身声明"不拦构建，收口时改名或删"；清 `out/` 时自然消失 |
| 3-4 | §5f WARN：`build/daily/vmlinux` 无 `.BTF` | 该树未开 `CONFIG_DEBUG_INFO_BTF`；struct 偏移本来就不该据此核（门自己给了 nm/dwarf 替代路径） |
| 3-5 | §20 WARN：夹具 `/init` 漂移 34 584 vs 35 461 B | 夹具是历史快照，门自带"属预期"；重采样要整块重建 fixture，收益 < 风险 |
| 3-6 | `check-doc-assets` 的 `skipped=7` | 7 条是**有意跳过**（生成物/外部树），`missing=0`；PASS 已覆盖 883 条引用 |
| 3-7 | `#NNN` 编号本身 | §8 现查：**索引 419 行、`#NNN` 零重复、索引↔正文全命中**（含 `archived=` 豁免 26 条）；#786/#787/#788 已对到索引 418/419/420 与正文 `sessions/618|619|620`。**编号制度健康**，2-3 只是序号列装饰 |

---

## 4. 复现命令（照抄可跑；只读）

```bash
# ① 全局体检 + 本仓门禁（基线/收尾同一条）
~/.pi/agent/bin/docs-health --brief
scripts/check-doctor.sh                       # 汇总行看 FAIL/WARN 计数
scripts/check-doctor.sh --only 31 --only 33   # 只看索引新鲜度 + 孤儿

# ② 孤儿 / 死链 / 体量
python3 scripts/reports-orphan-check.py --check
scripts/check-doc-assets.sh
git ls-files '*.md' | xargs -r wc -c | sort -rn | sed -n '2,16p'

# ③ TASKS 路由：文件集 ↔ 表行 ↔ 索引三者差集
ls TASKS/next/T*.md | sed 's#.*/##;s#\.md##' | grep -v README | sort -V
rg -o '^\| *\**T[0-9]+' TASKS/NEXT.md | rg -o 'T[0-9]+' | sort -u -V

# ④ next/README 状态漂移（与 NEXT.md 逐行比）
python3 - <<'E'
import re
nx=open('TASKS/NEXT.md',encoding='utf-8').read(); rw=open('TASKS/next/README.md',encoding='utf-8').read()
a=dict((m.group(1),m.group(0)) for m in re.finditer(r'(?m)^\|\s*\**?(T\d+)\**?\s*\|[^|]*\|[^|]*\|',nx))
b=dict((m.group(1),m.group(0)) for m in re.finditer(r'(?m)^\|\s*\**?(T\d+)\**?\s*\|[^|]*\|[^|]*\|',rw))
print("缺行:",sorted(set(a)-set(b),key=lambda s:int(s[1:]))); print("多行:",sorted(set(b)-set(a),key=lambda s:int(s[1:])))
E

# ⑤ PITFALLS 序号列对账（#NNN vs 显示序号）
python3 - <<'E'
import re
from collections import Counter
rows=[(i,int(m.group(1))) for i,l in enumerate(open('PITFALLS/README.md',encoding='utf-8'),1)
      if (m:=re.match(r'^\|\s*(\d+)\s*\|',l))]
s=[x for _,x in rows]; c=Counter(s)
print("rows",len(s),"max",max(s),"dup",[k for k,v in c.items() if v>1],
      "holes",[x for x in range(1,max(s)+1) if x not in c])
E
```

---

## 5. 最该先做（按"红了就误导人"排序）

1. **1-6** `python3 scripts/reports-index.py`（一条命令消掉 §31 FAIL）
2. **1-4 + 1-5 + 1-10** 三篇孤儿各补一行合规指针（另加并发件 `reports/comm-track-20261130-c.md` ⇒ 现查 4 篇）；补完 §33 / §8f 同时转绿
3. **1-3 → 1-1 → 1-2** T72 与 #787（正文/索引/待办）三处"正解"说法统一到 `WLR_XWAYLAND`，旧说法标作废
4. **1-7 + 1-8** `TASKS/next/README.md` 补齐 T71/T72/T73 并把 4 处状态对齐——它是派发入口，错了直接派错工
5. **1-9** `INDEX.md:15` 的 796 篇改成现查式，别让 §0 继续做漂移数字源
