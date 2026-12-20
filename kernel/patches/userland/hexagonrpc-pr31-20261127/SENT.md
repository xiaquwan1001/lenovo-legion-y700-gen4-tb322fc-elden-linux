# SENT — hexagonrpc PR #31 打磨外发（2026-12-20）

- 上游仓：`linux-msm/hexagonrpc`，PR **#31**（open）
- PR URL：https://github.com/linux-msm/hexagonrpc/pull/31
- fork 分支：`xiaquwan1001/hexagonrpc:writable-overlay`（HEAD `096dcab32c5b2b4a6602e34eccdd008063b5d270`，7 提交，基于 upstream main `3702396`）
- 推送：`git push origin pr-polish:writable-overlay --force-with-lease=writable-overlay:a23886a...` → `+ a23886a...096dcab (forced update)`

## 本次动作与回读

1. **PR 描述替换**（`gh pr edit 31 --body-file pr-body.md`）：
   - 回读逐字节一致：`got_len=1194 exp_len=1194 match=True`（`gh pr view 31 --json body`）
   - sha256 `9bb28d6c299c2fc034ab02c3cc9b382eb0e5432b1185ac5ecdc0b8c271e67667`
   - `upstream-gate check`：**rc=0 / PASS=18 WARN=3 FAIL=0**（WARN: U1 落点措辞 / U4 既有线程 / U10 无 SoB）
2. **回复 beebono**（`gh pr comment 31 --body-file reply-beebono-20261220.md`）：
   - URL：https://github.com/linux-msm/hexagonrpc/pull/31#issuecomment-7879353442
   - 回读逐字节一致：`got_len=680 exp_len=680 match=True`
   - sha256 `1471100dea83ca67811890266bc25d73891b9693966e5519629feaf30f72dc20`
   - `upstream-gate check --kind reply --thread beebono 评论`：**rc=0 / PASS=19 WARN=3 FAIL=0**（U13 mail-style-audit 绿）
3. **回读 PR head**：`headRefOid=096dcab32c5b2b4a6602e34eccdd008063b5d270`，与本地 HEAD 一致。

## 投前证据

- `upstream-gate probe` → 本目录 `receipts/probe-linux-msm-hexagonrpc.json`（repo 非归档、issues/pulls enabled）
- `upstream-gate dedup` → 本目录 `receipts/dedup-linux-msm-hexagonrpc.json`（state=all、issues+pulls+branches、7 命中：#31/#29/#19/#21/#27/#26/#13；含 files_fetched+pulls 文件级）
- `upstream-gate flood` → 本目录 `receipts/flood-linux-msm-hexagonrpc.json`（`my_merged_total=0 / prs_24h=0 / comments_24h=0`）
- gate receipts：本目录 `receipts/20261220T025627Z-github-pr.json`、`receipts/20261220T025627Z-github-reply.json`（TTL 至 `2026-12-20T06:56:27Z`）

## 边界与未做

- 本轮**未上机、未重启设备、未改任何设备文件**；两处复核修以单测覆盖，PR 描述已注明 "unit-tested only"。
- 本地验证：`meson test` 5/5；7 枚提交逐枚编译+测试全绿；aarch64 交叉 46 目标 0 warning。
- 无凭据写入仓库；无其他上游投递。


## 2026-12-20 硬件复核后修订描述（cst 11:0x–11:1x）

- 上机验证：见 `reports/hexagonrpc-pr31-hardware-verify-20261220.md`；新静态件 sha `42ebf2a56d38045873a9ccea461408d09a387bdf878db966ad3d9b476a391d1a`（PR head `096dcab`）。
- 结果：空 overlay + `-R` 移走 `DIR`/`sns_reg_version` 后单次手工 attach：**无复位**；journal `Could not open .../sns_reg_version`=0、`.../parsed_file_list.csv`=0、`.../DIR for writing`=0；overlay 自动建目录并写 `DIR 3 B`、`sns_reg_version 9 B`、`cam_registry_dump.txt 18628 B`、`parsed_file_list.csv 15719 B`、`fstempfile 15719 B`；三属性 true、ssccli Z≈9.7、failed=0。测试窗口后由外部/并发会话发生一次干净 `systemd-reboot`（无 PDM/crash/panic）；boot 0 已恢复基线（旧二进制 `55ac86a0…`、旧 -R 树 manifest 140/140、旧 overlay 4 件、sensorspd disabled/inactive、hexagonrpcd masked）。
- **PR 描述已再编辑**（`gh pr edit 31 --body-file pr-body.md`）：1188 字符 / 8 行；替换 `unit-tested only` 句為 2026-12-20 上机验证；sha256 `70bf419fd560f2e359df42846aef2ea3a2938aa5789ae413f774607d8cff91fa`；gate rc=0（PASS=18 WARN=3 FAIL=0）。
- **回帖已编辑**（`gh api --method PATCH .../issues/comments/7879353442 -F body=@reply-beebono-20261220.md`，同一 URL）：836 字符 / 8 行；sha256 `afd4bd0dc4d4b01554004372ba2717da39b0f9f822ba92600049d2df2321587d`；gate rc=0（PASS=19 WARN=3 FAIL=0）。
- 两条均回读逐字节一致；新 receipts 存本目录 `receipts/20261220T031252Z-github-{pr,reply}.json`。
