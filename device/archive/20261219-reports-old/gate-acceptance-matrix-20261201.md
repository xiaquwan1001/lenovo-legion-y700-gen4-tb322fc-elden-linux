# 门禁分级验收矩阵 + 待办台账漂移复验（2026-12-01）

> 工单：① 仓库门禁分级（FAST/STANDARD/FULL）以缩短等待时间；② 「待办台账漂移」审计落地复验。
> 实测真源 = `reports/gate-matrix-20261201.tsv`（35 项 ×冷/热 2 轮，2026-12-01 串行实测，工具 `scripts/gate-matrix.py`）。
> 数字口径：本报告每个数字可由 `python3 scripts/gate-matrix.py --plan`（读上述 TSV）或文中标注的命令复现。

---

## ① 三档定义与成员清单

| 档 | 串行预算 | 场景 | 语义 |
|---|---|---|---|
| **FAST** | ≤30 s | 日常必跑（每轮会话开头 / 每次 commit 前） | 全部 35 项实测中 34 项，累计串行总时长（max(cold,warm) 口径）= **24.92 s** |
| **STANDARD** | ≤3 min | 投递 / 构建前必跑 | FAST 全体 + 本档新增 **1 项**（05f-abi，冷 26.02 s）；累计 = **50.94 s** |
| **FULL** | ≤15 min | 收尾与投递前 | = 已实测全体 35 项；累计 = **50.94 s**（现机器状态下与 STANDARD 同集） |

档位为**累进**关系（STANDARD ⊇ FAST，FULL ⊇ STANDARD）。分档算法：按每项保守成本 max(cold_s, warm_s) 升序贪心纳入，不超本档预算；阴性对照由 `--selftest` 覆盖（超阈值判 FAST ⇒ rc=1）。

**FAST 档成员（34 项，按实测 max(cold,warm) 升序）**：
04-retired(0.03) · 11-hooks(0.03) · 37-board-dts-pure-upstream(0.04) · 10-history(0.05) · s16-tasks-counts(0.06) · 30-tasks-routing(0.06) · 15-timeline(0.07) · 12-modular(0.09) · 18-flashpkg-geometry(0.10) · 34-apk-install(0.10) · 31-reports-index(0.11) · 09-sessions(0.15) · 35-sysroot-lock(0.19) · 14-layout(0.20) · 19-slotattr-selftest(0.20) · 06-hygiene(0.25) · 22-desktop-chain(0.25) · 28-soft-bl-selftest(0.25) · 13-assets(0.30) · 20-rootfs-image(0.30) · 25-out-status(0.32) · 05e-manifest(0.36) · 21-write-precheck(0.39) · 17-shell-hygiene(0.44) · 05f-abi(warm 0.50，冷 26.02 ⇒ STANDARD) · 23-out-manifest(0.55) · 05-vk(0.72) · 24-scripts-index(0.80) · 26-vbmeta-b-chain(1.09) · s07-08-docs(1.32) · 36-firmware-manifest(1.33) · 32-userland-mirror(1.74) · 27-bootimg-cmdline(2.76) · 33-reports-orphan(3.33) · 29-out-candidate-sha(5.01)。（括号 = warm 秒；05f 冷跑单列）

**STANDARD 档新增**：`05f-abi.sh`（§5f ABI 一致性；冷 26.02 s 一项就占 FAST 预算 87%，热跑 0.50 s —— 缓存失踪时归 STANDARD，热态可留在 FAST）。

**FULL 档**：现状态下全部实测项都已进 STANDARD（累计 50.94 s ≪ 15 min），FULL 的价值在**回归兜底**：任何单项超 STANDARD 预算（180 s）或 SKIP 未复测的项自动落 FULL。

## ② 「等待时间从哪来」量化

- **全量门并不慢**：35 项串行 warm 合计 **23.49 s**、保守（含冷）合计 **50.94 s** —— check-doctor 并发跑全量实测墙钟 11–15 s（脚本头注释），等待痛点不在「跑一遍」。
- **真正的等待来源**（按实测排序）：
  1. `05f-abi` **冷跑 26.02 s**（pahole 核 vmlinux，冷缓存时一项 = FAST 预算 87%）；
  2. `29-out-candidate-sha` 5.01 s、`33-reports-orphan` 3.33 s、`27-bootimg-cmdline` 2.76 s —— 三项合计 11.1 s = FAST 预算 37%；
  3. `05-vk` 冷 1.36 s（热 0.72 s，warn=3 为存量口径，见 §末「存量红」）。
- **可并行项**（deps=只读，与任何其他门无共享状态，check-doctor 本身就全并发）：**29/35 项**。**必须串行或单跑**（6 项）：05-vk（镜像扫描重CPU）、05f-abi（pahole 重CPU）、12-modular（make olddefconfig 重CPU）、20-rootfs-image（镜像解包重IO）、25-out-status（du 全量 out/）、36-firmware-manifest（ssh 设备只读，勿并发打设备）、24-scripts-index（全量重建索引）、32-userland-mirror（verify.sh --offline）。
- **串行 vs 并行差**：FAST 档若把 6 个重件串行、其余并发，预估墙钟 ≈ max(重件之和, 只读件之和) ≈ 30 s 内（对比纯串行 24.92 s，并行收益在本机 I/O 已饱和场景有限；收益主要在冷缓存时）。

## ③ 三态语义与诚实 SKIP 规则

- **ok / fail / skip 三态**（TSV note 列逐项落字）：
  - `ok`：子门 JSON `fail=0`（warn 数照记，不吞）；
  - `fail`：JSON `fail>0` 或无 JSON 输出（rc 原样记录）；
  - `skip`：仅两种合法来源 —— `timeout -k 5 300` 命中（rc=124）或进程无法启动。**禁止估数**：SKIP 项不计入任何档的串行总时长，tier 列留 `SKIP`，note 必须带原因与责任人（哪条 lane 何时复测）。
- 单项门超时不判 FAIL 判 SKIP：门本身可能只是设备不可达（如 §36 rc=77 诚实 SKIP 为 warn 的既有口径），把环境问题记成门红会制造假警报。

## ④ 新增检查的接入流程

1. **命名**：新子门落 `scripts/doctor/NN-*.sh`（或 `.py`），编号取 `scripts/check-doctor.sh` 头注释清单的下一个空号；文件首行注释必须写「NN-xxx.sh — §N 一句话描述」，`gate-matrix.py` 的 name 列自动取自这一行。
2. **档位登记**：在 `check-doctor.sh` 的 `ALL` 串登记；只有当该门纯 host、单跑实测 <1 s 时才同时进 `FAST` 串（现行 fast 总预算 6 s，加一件就挤占，见 2026-11-27 §33 不进 fast 的先例）。
3. **`--selftest` 要求**：带自检的子门必须自带 `--selftest`/夹具反例（现行 §18/§19/§22/§27/§28/§30/§34/§35 模式），并在头注释给出实测耗时；接入后跑一次 `python3 scripts/gate-matrix.py --measure --out reports/gate-matrix-<date>.tsv` 落基线计时。

## ⑤ check-doctor.sh 档位登记缺口（只建议，不改本体）

ALL-only 且实测便宜（warm <1.2 s、纯 host、当前绿）的门，可考虑纳入 fast 档：`04-retired`(0.03) · `05e-manifest`(0.36) · `06-hygiene`(0.25) · `12-modular`(0.09，注意 2026-11-05 审计曾刻意把 §12 剔出 fast——当时因 3.2 s olddefconfig；现在实测单跑只 0.09 s，判据前提已变，值得父代理复裁) · `26-vbmeta-b-chain`(1.09) · `37-board-dts-pure-upstream`(0.04)。合计 +1.8 s，fast 档 6 s 预算装得下。**不建议**纳入：24/31/33（当前存量红）与 36（需 ssh 设备，fast 档保持纯 host）。

## ⑥ A 部分：漂移 9 条落地复验（全部已落地，本轮零改台账）

清单 §1 的 9 条在 2026-11-30 23:05 CST 轮「台账漂移 24 行修正」（INDEX §0 有账）及其后续轮**已全部落盘**；本轮逐条对文复验，无需再改，也无 INDEX §0 并发冲突（工作区干净，仅 2 个未跟踪 plan 文件）：

| # | 位置 | 清单原句（漂移） | 现句（已落地） | 证据 |
|---|---|---|---|---|
| 1 | NEXT.md:102 T81 | `⬜ 立项：…` | `✅ 2026-11-30 20:36 结项：…四处全切；deploy --check MISS=0…` | TASKS/NEXT.md:102 |
| 2 | NEXT.md:99 T72 | `🟡 规避已过…正解 = -Dxwayland-path=…` | `✅ 2026-11-30 收口：正解 = wrapper 加 WLR_XWAYLAND=…（phoc 0.59 无 xwayland-path meson 选项）` | TASKS/NEXT.md:99 |
| 3 | NEXT.md:87 T29 | `🟡 六件已起草；余 = 设备窗…` | `✅ 2026-11-30 收口（U1 已投 gmobile !131 …U3/U4 pending_accept=48 设备 px 已取齐…）` | TASKS/NEXT.md:87 |
| 4 | NEXT.md:104 T74 | `🟡 凭据已核；余 = 回帖渠道` | `🟡 凭据已核（三面 200）；fd.o #343 实质回复已投出（note 3818137 + 3818229，07:37Z…）` | TASKS/NEXT.md:104 |
| 5 | NEXT.md:100 T79 | `🟡 已落地 3/4…余 = 投递` | `🟡 5 件已落地…投递已由用户手工完成并复核（p-m-s#143、stevia!344 closed 搬 #127、phosh!2005…）` | TASKS/NEXT.md:100 |
| 6 | UPSTREAM.md:42 M3-DTS | 状态列 `🟡 v9 已投` | `🟡 v10 已投（2026-11-26T05:20:57Z，3/3 Result: 250；lore 三封全命中）；v11 = cover 备料、不可发` | TASKS/UPSTREAM.md:42 |
| 7 | UPSTREAM.md:40 M2 | 无 v3 记录 | 行尾 `★2026-11-29 09:19Z：A2 v3（rebase 到 v7.4-rc4）已实投（Result: 250，MID <20261129091917.1324744-1-…>…）` | TASKS/UPSTREAM.md:40 |
| 8 | INDEX.md:23 §0 核对日期 | `16:1x CST` | `核对日期：2026-12-01 14:2x CST（…aw88461 v2 已实发…）`（后被后续轮继续推进，无冲突） | INDEX.md:23 |
| 9 | T69.md:13 「未投递」 | `③ dwc3 v17 …未投递` | `已于 2026-11-30T01:26Z 实投（4×250，cover <20261130012603.189458-1>…）；上机…仍待一次 fastboot boot 窗口` | TASKS/next/T69.md:13 |

## ⑦ 存量红（实测 FAIL，非本轮引入，交父代理处置）

`--measure` 中 4 项 FAIL：**14-layout**(fail=1) · **24-scripts-index**(fail=2) · **31-reports-index**(fail=1) · **33-reports-orphan**(fail=1)。结合工作区只有 2 个未跟踪 plan 文件，初步判断为 reports/README.md 生成索引/孤儿门的存量漂移（新增报告未重生成索引）；父代理收尾轮跑全量门后重生成 `reports/README.md` 即可核销。

## ⑧ Verify 原始输出

见本轮对话回执；命令与 rc：
- `python3 scripts/gate-matrix.py --selftest` → PASS rc=0（阈值 4 + 阴性对照 2 + 贪心分档 3 断言）
- `python3 scripts/gate-matrix.py --plan` → rc=0（FAST 34 项 24.92 s / STANDARD +1 项累计 50.94 s / FULL 全体 50.94 s）
- `python3 scripts/gate-matrix.py --measure` → rc=0，35 项 ×2 轮，无 SKIP，串行 ~2 min（远低于 15 min 上限）
- `bash scripts/check-progress-counts.sh --selftest` → `G1 完成 36/在范围 38；G2 完成 10/在范围 13` rc=0
- `python3 scripts/doctor/30-tasks-routing.py` → 5 行 [ok] rc=0

交付路径：`scripts/gate-matrix.py`、`reports/gate-matrix-20261201.tsv`、本报告。
