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
