# cpg 跨项目门禁恢复记录（2026-12-29）

> **后续（同日 09:46Z）**：y700 所需部分已收编进仓库 `kernel/upstream/cpg/`，
> `~/.pi/agent/bin/{cpg,upstream-gate}` 已改指向仓内；`~/.pi/agent/tools/upstream-gate` 仅待 host 删除，
> 不再是真源。现状与验证读数见 `cpg-vendor-20261229.md` 与 `kernel/upstream/cpg/README.md`。
> 本文件只保留当时恢复过程的历史记录。

## 根因

`~/.pi/agent/bin/cpg`、`~/.pi/agent/bin/upstream-gate` 及其实体树
`tools/upstream-gate/` 原本以「pi-configs 持有实体 + `~/.pi/agent/bin/*` 软链」形态存在：

- 实体路径：`/home/xuqianhui/agent-utility/pi-related/pi-configs/tools/upstream-gate/`
- 入口软链：`~/.pi/agent/bin/cpg -> pi-configs/tools/upstream-gate/bin/cpg`
  （依据：回收站内 `pi-configs/AUDIT.md` §2 与 `install.sh` 的 `managed_bin_names`/`managed_bin_source`；
  旧 receipt `device/reports/artifacts/send-gate/aw88461-v3-20261221-20261222T123144Z.txt:245`
  实际调用路径为 `/home/xuqianhui/.pi/agent/bin/cpg`。）

`~/.local/share/Trash/info/pi-configs.trashinfo` 显示：
`Path=/home/xuqianhui/agent-utility/pi-related/pi-configs`，
`DeletionDate=2026-12-27T14:22:46`。即 2026-12-27 清理时整个 `pi-configs` 被移入回收站，
`~/.pi/agent/bin` 下指向它的 `cpg`/`upstream-gate` 软链随之消失（`bin/` 中现仅余上游/原生项）。
查遍本机（排除 Trash）无第二份 `upstream_gate.py` 或 `cpg` 实体，Trash 内 `tools/upstream-gate`
与 `pi-configs` git HEAD 一致（`git diff HEAD -- tools/upstream-gate` 为空），确认它是唯一且权威的源。
因此 v19 preflight 报 `[FAIL] G10 找不到 cpg（跨项目门禁未安装/不在 PATH）`。

## 恢复位置与命令

按授权边界只动 `~/.pi/agent/{bin,tools}`，不恢复整个 pi-configs 回收站、不动其它项目工具：

```sh
SRC=/home/xuqianhui/.local/share/Trash/files/pi-configs/tools/upstream-gate
DST=/home/xuqianhui/.pi/agent/tools/upstream-gate
mkdir -p /home/xuqianhui/.pi/agent/tools
cp -a "$SRC" "$DST"
rm -rf "$DST/cpg/__pycache__"
chmod +x "$DST/bin/cpg" "$DST/bin/upstream-gate"
ln -sfn "$DST/bin/cpg"           /home/xuqianhui/.pi/agent/bin/cpg
ln -sfn "$DST/bin/upstream-gate" /home/xuqianhui/.pi/agent/bin/upstream-gate
```

- 实体：`~/.pi/agent/tools/upstream-gate/{cpg,config,data,oracle,fixtures,extensions,bin}`
- 入口：`~/.pi/agent/bin/cpg`、`~/.pi/agent/bin/upstream-gate`（软链回实体 `bin/`，保留原薄 wrapper 形态；
  wrapper 用 `readlink -f "$0"` 定位 `../cpg/cli.py`，软链下正常解析到实体树）
- 依赖：仅系统 `python3`（3.14.4）+ 标准库，无需 venv/额外 pip 包；`config/projects.json` 内
  `y700-kernel` 后端指向 `~/y700-elden/kernel/upstream/scripts/{msg-style-check.py,upstream-clean-check.py,mail-style-audit.py}`，
  恢复后全部 `exists: true`。运行态 state 目录 `~/.pi/agent/state/upstream-gate/` 未受影响。

## 验证读数

1) 入口可用：

```
$ which cpg
/home/xuqianhui/.pi/agent/bin/cpg
$ cpg --help   # rc=0，列出 upstream/wiring/projects/gates/npm-gate/differential/fixtures/selftest
```

2) v19 单命令自测（与 preflight G10 同口径）：

```
cpg upstream check --profile y700-kernel --channel kernel-mail --kind patch \
  --exit-style cpg --json --receipt-file /tmp/cpg-v19-selftest.json \
  --series kernel/dwc3/usb/drafts/dwc3-v19-20261229
```

- rc = **0**
- receipt：`schema=upstream-gate/receipt/1`，`engine=cpg`，`profile=y700-kernel`，
  `series_sha256=b971537561e83ab0bf3567624257cbd108e0e9a7f9c9b3fb53ded1fe593986ea`
- `counts`: pass=6, warn=1, fail=0, skip=0
- 唯一 warn：`K2 clean-check 仅 WARN（narr 缺项；不判红）`
- K1 四枚 patch（cover-letter + 0001..0003）全部 msg-style PASS

3) send-gate 复跑：

```
bash kernel/upstream/scripts/send-gate.sh check \
  --series kernel/dwc3/usb/drafts/dwc3-v19-20261229 \
  --tree /tmp/dwc3-v19-base --base 190437dbf86ed6ae20b8d57d45f9c559c49abfe9
```

- `/tmp/dwc3-v19-base` 已存在且 HEAD=190437dbf（干净 shallow 树），跑后已 `git clean -fd` 清回干净。
- preflight 阶段 `VERDICT: OK（全部门绿，可进入 SEND 流程）`，script_sha256
  `7680d5b18406570aa9e0e762102bb2024e2150f945a4b19f0bb99d2c1976410f`。
- receipt：`device/reports/artifacts/send-gate/dwc3-v19-20261229-20261229T013017Z.txt`
  - 第 116-130 行 G10 段：`[ok]   G10 cross-project-gate 绿`
  - 全文件无 `[FAIL] G10`、无「找不到 cpg」（grep 计数 0）
  - `cross_gate` receipt：`device/reports/artifacts/send-preflight/dwc3-v19-20261229-crossgate-20261229T013017Z.json`
    sha256 `05354fae81187b8e4416c1981e6f7acbbec2547059445ce0d0053604f83dfadc`
- send-gate 整体 rc=1，红项与 cpg 无关：G8 send-rate 节奏层
  `family:dwc3 PACE-BLOCKED`（同系列族 dwc3-v18-20261216 已发于 2026-12-27T02:00:47Z，
  两版间隔需 ≥2 天，当前 2026-12-29 尚未满窗）。按边界未触碰 pace，未使用 `--no-cross-gate`。

## 残留风险

1. `~/.pi/agent/tools/upstream-gate` 是从 Trash 拷贝的非 git 实体副本；原 `pi-configs` 已进回收站，
   今后若从上游 `pi-configs` 仓同步/重装，可能与本副本产生双源分歧（建议后续明确唯一权威源，
   或清理回收站后统一由安装器管理）。
2. `pi-configs/install.sh` 仍指向旧路径 `~/agent-utility/pi-related/pi-configs`；若有人重跑旧安装器，
   可能重建错误软链或报阻塞（本次未改该回收站文件）。
3. G8 `family:dwc3` 节奏门仍红，属预期（需等 2026-12-29 之后满 2 天窗口或由有权限者按规则处理）。
4. send-gate 复跑生成了新的 preflight/send-gate 证据文件（`device/reports/artifacts/` 下）
   与修改了 `device/reports/artifacts/send-preflight/latest.json`，为工具正常产物，未手工改动其它文件。
