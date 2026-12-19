# T82 0004 dwc3 `usb-psy-name` binding 投递报告（2026-12-01）

## 1. 任务与结果

单枚投出 `patches/upstream/board-dts-conformance-20261201/0004-dt-bindings-usb-snps-dwc3-document-usb-psy-name.patch`（dt-bindings: usb: snps,dwc3: document usb-psy-name），Subject 不带 N/M（PITFALLS #812 纠正上批三枚 `1/3..3/3` 误编号）。

- **状态：已发送并被 lore 归档 ✓**
- MID：`<20261201123018.2965784-1-xiaqinghuan@mail.ustc.edu.cn>`
- 发送记录与门禁全文：`out/mail-20261201/SENT.md`

## 2. 三门（逐门实跑，改前 + 改后各一遍，全绿）

| 门 | 读数 |
|---|---|
| `git apply --check`（/tmp/t82send4/wt @ 41f5cbb1b pristine v7.3.6） | rc=0（改前/改后） |
| `checkpatch.pl --strict --no-tree --no-signoff`（stdin） | 0 errors / 0 warnings / 0 checks，ready for submission |
| `make O=/tmp/t82send4/build dt_binding_check DT_SCHEMA_FILES=usb/snps,dwc3-common.yaml` | rc=0（logs/dtbc-{orig,modified}.log） |

## 3. 修改内容（A 案口径，diff 本体零改动）

1. `Subject: [PATCH 4/4]` → `Subject: [PATCH]`（任务显式授权：单枚不带编号）。
2. 原有 tearline `---` 后插入 AI 披露块（逐字复用 `out/mail-20261202/patches/0001` 体例）。
- 改前 sha256 `55589d78535efcec…`（`out/mail-20261201/orig/`）；改后 `c04473eb2c9167c7…`（`out/mail-20261201/patches/`）。

## 4. 收件人与死地址预检

- 上游树 `get_maintainer.pl --no-git-fallback`（树根 /tmp/t82send4/wt）：To gregkh；Cc robh/krzk+dt/conor+dt/balbi/linux-usb/devicetree/lkml。
- `scripts/mail-rcpt-check.py`：OK=1 / **REJECTED=0** / UNKNOWN=7（全部为探针源被封或超时的非判据类；无下游抄来的厂商死地址，#808 口径满足）。

## 5. 发送与归档复核

- `git send-email`（USTC smtp），`Result: 250` ×1（`out/mail-20261201/logs/sent-0004-dwc3.txt`）。
- 发送后 ~4 min lore raw 全文取回（lore-query.py 过 Anubis）：归档 Subject 无 N/M、spf/dkim/dmarc 全 pass、披露块在、diff 完整。归档全文 = `out/mail-20261201/logs/lore-raw-full.txt`。

## 6. 边界遵守

未 commit；未改 `TASKS/`、`INDEX.md`、`patches/upstream/board-dts-conformance-20261201/`；写入仅 `out/mail-20261201/**` + 本报告；未派二级代理；出网走 `timeout -k` + 默认代理。`git status --porcelain` 仅含本轮之前已存在的两项（`.pi/plans/2026-12-01-查漏补缺派发.md` 改动与 `archive/20261219-reports-old/local-binding-audit-20261201.md` 未跟踪件），非本子代理所写。

## 7. 残留风险

1. balbi（in-file 条目）大概率不回应；实际审阅人预期是 gregkh（USB 树）。
2. 若 linux-next 已有同款补法，需让位撤回。
3. kernel.org 个人地址的 SMTP 探针超时（UNKNOWN 非判据），未获正面 2xx 证据；但四人均为高频活跃维护者。
