# aw86927 v5 备料（2026-12-07 用户点名登记）

**触发**：用户 2026-12-07 看到线程回复，要求登记；台账原条目 = `.pi/pending/ledger.jsonl` **B11**，人工闸 = `TASKS/HUMAN.md` **H18**。

## 线程现状（截至 2026-12-07T09:3xZ 现查）

| 时间 | 人 | 内容 | 证据 |
|---|---|---|---|
| 2026-11-24T04:50Z | 我方 | v4 六枚投出，7 封 250；cover MID `<20261124045040.559317-1-xiaqinghuan@mail.ustc.edu.cn>` | `../aw86927-v4-prep-20261124/SENT.md` |
| 2026-12-07T04:33Z | Zeknes `<zeknes0202@163.com>` | **实测两条寄存器差异 + 内联 revised 5/6 补丁**；问「合入 v5 还是 follow-up」；Give TB323FU 实测读数 | UID 10963，MID `<179661800997.426268.14973275805120373288@163.com>`（`mail-10963-zeknes.eml`） |
| 2026-12-07T05:40Z | Joonhoe Kim `<26rote@gmail.com>` | **独立复现同一现象**（Lenovo Y700 Gen 5 / TB323FU / Kaanapali / 两颗 AW86937）；v4 vs v4+patch 四行寄存器表 + 时长读数；给 `Tested-by: # Lenovo Y700 Gen 5 (TB323FU)` | UID 11013，MID `<20261207054033.1189-1-26rote@gmail.com>`（`mail-11013-joonhoe.eml`） |

**技术结论（可复核）**：v4 5/6 把 AW8693x 的 `AUTO_BST` 写成 `BIT(2)` 是错的 —— AW86937/38 的 AUTO_BST 仍在 `BIT(4)`，`BIT(2)` 是 `BRK_BST_MD`；`VBATCTRL` bit6 在 AW8693x 上与 AW86927 同义（清 0 = software VBAT）。两位测试者的读数互相独立且一致：

| 读数 | v4 | v4 + revised 5/6 |
|---|---|---|
| PLAYCFG3 while playing | 0x14 | 0x10 |
| PLAYCFG3 after playback | 0x17 | 0x13 |
| VBATCTRL after playback | 0x40 | 0x00 |
| 500 ms rumble 实测时长 | 522–560 ms | 508–521 ms |
| 10 ms effect 实测时长 | 33–37 ms | 10–14 ms |

## 已登记产物

- `0005-revised-zeknes-20261207.patch` — 从 UID 10963 正文逐字抽出（CRLF → LF，仅此一处归一化；13+/14−，`index 782ce3634..909451022`）。
- `mail-10963-zeknes.eml` / `mail-11013-joonhoe.eml` — 原始邮件（BODY.PEEK 只读取件，未置 \Seen）。

## 建议形态（待用户批）

**合入 v5**，不做 follow-up：修订的就是 v4 同系列的 5/6，先合一个已知错误的 5/6 再补 follow-up 会把「AUTO_BST 没开」的窗口留在上游历史里，也不是维护者想要的收口形状。v5 = v4 六枚 + 5/6 换成 revised 版 + 5/6 末尾加 `Tested-by: Joonhoe Kim <26rote@gmail.com> # Lenovo Y700 Gen 5 (TB323FU)`（Zeknes 未明确给 Tested-by 标签，回信时问一句；他的 TB323FU 读数可作为 `Tested-by` 的支撑但需本人同意，不能代签）。

## 剩余动作（agent 可自主备料，外发须 `send-approval --request` → 用户 `--approve`）

1. 在 v4 落树基线（upstream input tree + v4 0001–0006）上 `git am` revised 5/6，重跑 v4 的四道门（checkpatch `--strict` / `W=1` + `-Werror` build / `dt_binding_check` 本系列 3/6 不受影响）。
2. 生成 v5 六枚 + cover（cover 里写明「v5 只改 5/6：AUTO_BST 位、BRK_BST_MD、software VBAT；附两位测试者的实测口径」）。
3. 回信草稿：逐条答 Zeknes 的两点 + Joonhoe 的复现表；明确选 v5 合入并感谢 Tested-by；开头按 §7 披露 AI 辅助。
4. `send-approval --request` 后等用户放行（**H18**）。

**不做的**：不在本目录改驱动代码；不动 `build/daily`（下游树，与上游 5/6 基线不同，`git apply --check` 不通过是预期的）。

---

## 2026-12-07 晚：v5 已出件（`send-approval` 待用户批准）

- 出件：`v5-0000-cover-letter.patch` + `v5-0001..0006`（`git format-patch -6 --cover-letter --subject-prefix='PATCH v5'`）。
  只有 5/6 与 v4 不同（AUTO_BST 位、BRK_BST_MD、software VBAT），提交信息按**正确**寄存器语义重写；5/6 带 Joonhoe 的 Tested-by。
- 门（全跑，读数见 `GATES-v5.md`）：6 枚 `git am` rc=0；出件树与端到端重放树 tree sha 相同（`bd2e5ea5…`）；
  `checkpatch --strict` **0 ERROR**（1/6、2/6 的 `Unknown commit id` 是本机 replay 树历史压缩所致，Fixes sha 已用 GitHub API 证实）；
  `W=1 KCFLAGS=-Werror` 编译 rc=0 零 warning；`SEND.sh` dry-run 通过（7 封，收件人 = v4 + Cc 两位测试者）。
- 回信草稿：`reply-testers.txt`（同线程答 Zeknes/Joonhoe，请 Zeknes 确认是否要给 Tested-by）。
- 外部动作（需批准）：① `bash SEND.sh --yes` 发 v5 七封；② 发 `reply-testers.txt`（同线程）。
  `dt_binding_check` 未重跑（3/6 与 v4 逐字相同，v4 已 rc=0）。

## ★2026-12-10 r72：v5 的 8 条 sashiko 结论已判读登记（= v6 待办）

`bot-review-check.py --series-dir patches/upstream --cache-ttl 1800` 复跑后**未处理 0**（8 条均已 `--record`），
判词与证据 = `reports/aw86927-v5-bot-triage-r72-20261210.md`。**v6 必改清单（6 条 true-open）**：

1. `b53bf164e9b658b6` P1 — `aw86927_shutdown()` 补 `disable_irq()`（`i2c_device_shutdown()` 只在 `driver->shutdown==NULL` 时兜底）。
2. `707fca1609ba983c` P1 — shutdown 取 `input_dev->mutex` 并置 `suspended`，`close()` 见标志即返回（否则持 fd 进程可并发 close iales I2C）。
3. `a894a811c262cad7` P2 — 2/6 并入 5/6（2/6 单独零功能：mask 唯一使用点在 5/6），删「bootloader 残留 bit6」句。
4. `7e9527945d350b5f` P2 — 5/6 提交信息删 VBATCTRL / 「per model」句（该处 base 与 v5 逐字相同）。
5. `53eb4798ea8aa01a` P2 — 核实 `git log -S AW8693X_PLAYCFG3_PLAY_MODE_STOP` 后给 5/6 补 `Fixes:`。
6. `80e8485beb75fe75` P3 — 3 处多行注释改 `/*` 独立一行 + ` * `（文件内既有做法）。

**只写 cover 回应、不改代码（2 条 design-note）**：`72d32247791ed43b`（resume/restore 共用是 `.rst` 认可做法）、
`ed3a8174ebb42c12`（`aw86927_stop()` 末行直返风格自洽，bot 自述非 bug）。
