# cpg y700 收录验证记录（2026-12-29）

- 收编来源：`~/.pi/agent/tools/upstream-gate/` → 仓内 `kernel/upstream/cpg/`（cpg 作为对外发送门 upstream 的机检后端收编）。
- 软链：`~/.pi/agent/bin/cpg -> ~/y700-elden/kernel/upstream/cpg/bin/cpg`；
  `~/.pi/agent/bin/upstream-gate -> ~/y700-elden/kernel/upstream/cpg/bin/upstream-gate`。
- 未删除 `~/.pi/agent/tools/upstream-gate`；未改 `preflight.sh`/`gate.sh`；未发信；未 git commit。

## 1. 入口与自测（2026-12-29T01:48:35Z 实跑）

| 命令 | rc | 原始读数 |
|---|---|---|
| `which cpg` | 0 | `/home/xuqianhui/.pi/agent/bin/cpg` |
| `readlink -f ~/.pi/agent/bin/cpg` | 0 | `/home/xuqianhui/y700-elden/kernel/upstream/cpg/bin/cpg` |
| `readlink -f ~/.pi/agent/bin/upstream-gate` | 0 | `/home/xuqianhui/y700-elden/kernel/upstream/cpg/bin/upstream-gate` |
| `cpg selftest` | 0 | `upstream-selftest rc=0 selftest: ok (54/54)`；wiring/gates 阴控全 OK；`[SKIP] npm-gate-selftest（cpg/npm_gate.py 未收录：本仓 y700-only vendoring）`；`[OK] oracle-lock ok=True`；`cpg selftest: ok fails=0 skips=1` |
| `cpg gates audit` | 0 | `[PASS] y700-send-selftest` / `y700-preflight` / `y700-gate`；`3/3 PASS fails=0` |
| `cpg wiring audit --project y700` | 0 | `W-Y700-1` / `W-Y700-2` / `W-Y700-3` 全 `[PASS]` |
| `cpg differential` | 0 | `oracle_sha_ok=True cases=9 skipped=3 total_diffs=3 registered=3 unexpected=0 missing=0`；y700-camss/aw88461/m8 均 WARN↔WARN；y700-wl-archive WARN→FAIL、y700-wl-stub ERROR_NO_VERDICT→FAIL（均为 EXPECTED_DIFFS 已登记）；gopeed-1287 / gopeed-1754 / pili-commit-no-trailer 为 skipped（`non-y700 fixture not vendored`） |
| `cpg fixtures verify` | 0 | `fixtures verify: hits=0` |
| `cpg npm-gate selftest` | 2 | 打印「cpg npm-gate 未收录（y700-only vendoring 不含 cpg/npm_gate.py）…」 |

oracle sha256 校验（与 `oracle/ORACLE.lock.json` 一致，未重算）：
- `oracle/upstream-gate.bak` `a1ab2bc0d420…`
- `kernel/upstream/scripts/upstream-clean-check.py` `54bb4fca4826…`
- `kernel/upstream/scripts/msg-style-check.py` `e14f6ed234b9…`
- `kernel/upstream/scripts/mail-style-audit.py` `41101adf5e64…`

## 2. v19 系列单次 cpg 门禁

命令：
```
cpg upstream check --profile y700-kernel --channel kernel-mail --kind patch \
  --exit-style cpg --json --receipt-file /tmp/cpg-v19-vendor.json \
  --series kernel/dwc3/usb/drafts/dwc3-v19-20261229
```
读数：**rc=0**，JSON 摘要 `counts={'pass': 6, 'warn': 1, 'fail': 0, 'skip': 0}`：
- `PASS K1 msg-style 绿` ×4（v19-0000 cover + v19-0001..0003）
- `WARN K2 clean-check 仅 WARN（narr 缺项；不判红）`
- `PASS U23 多枚系列有 cover（4 枚）`
- `PASS U10 全部补丁含 Signed-off-by`
- receipt：`/tmp/cpg-v19-vendor.json`（同时落 `~/.pi/agent/state/upstream-gate/receipts/`）

## 3. send-gate check（G10 接线验证）

命令：
```
bash kernel/upstream/scripts/send-gate.sh check \
  --series kernel/dwc3/usb/drafts/dwc3-v19-20261229 \
  --tree /tmp/dwc3-v19-base --base 190437dbf86ed6ae20b8d57d45f9c559c49abfe9
```
实跑时间 `2026-12-29T01:46:50Z`，`rc=1`（整门），关键行：
- `[ok]   G10 cross-project-gate 绿`（G10 通过，走 `/home/xuqianhui/.pi/agent/bin/cpg` 软链）
- `cross_gate: …/device/reports/artifacts/send-preflight/dwc3-v19-20261229-crossgate-20261229T014651Z.json 5c78050d6ad8…`
- `VERDICT: OK（全部门绿，可进入 SEND 流程）`
- 但 gate 后续频率层拒发：`PACE-BLOCKED family:dwc3`、`❌ 拒发：1 个频率键在 2026-12-29 已用满（family:dwc3）`
  （同族 `dwc3-v18-20261216` 发于 `2026-12-27T02:00:47Z`，间隔 ≥2 天窗口到 `2026-12-29T02:00:47Z` UTC；
  本次运行早于窗口，属预期剩余红项，未用 `--override-reason` 绕过）。
- G9 clean-check 仅 WARN（narr 缺项）；G8/G11 均 rc=2 未判定（不计 verdict，人工复核）。
- 产物新 receipt：`device/reports/artifacts/send-gate/dwc3-v19-20261229-20261229T014650Z.txt`。
- 收尾已执行 `git -C /tmp/dwc3-v19-base clean -fd`（清理验证树工作区）。

## 4. 剩余红项 / 未完成项

- send-gate check 整体 rc=1 仅因 G8 `family:dwc3` pace 窗口（2026-12-29T02:00:47Z 后复跑可望转绿；未在窗口后复跑）。
- `cpg npm-gate` 子命令在本仓返回 rc=2（未收录 `npm_gate.py`，按 y700-only 边界刻意如此）。
- `cpg differential` 的 gopeed/pili 非 y700 用例为 skipped（未拷 fixtures）。
- `extensions/upstream-gate.ts` 已收录但未安装到 `~/.pi/agent/extensions/`（按需安装，README 已写）。
