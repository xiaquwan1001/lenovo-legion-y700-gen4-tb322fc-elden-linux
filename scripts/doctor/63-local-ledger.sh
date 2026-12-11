#!/bin/bash
# 63-local-ledger.sh — §63 内核本地件台账门（A 档新增文件覆盖 / M 档改动覆盖 / 台账自检）。
#
# 立此节的原因（2026-12-11 r79，reports/upstream-divergence-plan-20261210.md §4 S4）：
# `versions/kernel-local-ledger.tsv` 是「内核里哪些东西不是上游的、什么时候该删」的唯一真源，
# 但在此之前**没有任何门调用它**（`grep -rn kernel-local-ledger scripts/` 只命中自己）⇒ 台账可以静默漂移。
# 抬基线（S1 7.3.8 / S2 7.4-rc6 / S3 7.5）每一步都靠这份台账判「哪些件该删、哪些该重贴」，
# 台账错一行 = 抬完基线功能回退（先例：arm-smmu 测宽补丁只活在临时 worktree 里，见 divergence-convergence §8.1）。
#
# 判据（只读）：
#   ① `kernel-local-ledger.py --selftest` 必须 5/5 PASS（逻辑自证：覆盖缺必红 / 打字错必红 / M glob 漏必红）。
#   ② 对**在役基线树**跑 `--check`：A 档（新增文件）全覆盖 + M 档（上游已有文件上的改动）全覆盖。
#      树与 base 用 `ELDEN_LEDGER_TREE` / `ELDEN_LEDGER_BASE` 覆盖，默认 = 抬基线 worktree
#      `~/elden-cache/wt/lts-74` + tag `v7.4-base`（在机 vk205 = 该树 HEAD `06781135f`）。
#   ③ 树不存在 ⇒ **SKIP（[warn]，不当 FAIL）**：主机上没这个 worktree 是合法状态（别的机器/已回收）。
#   ④ `--check` 若打印 `WARN §2b glob ... 0 命中` ⇒ 提为 [warn]（glob 打错/过期，不判红）。
#   ⑤ 抬基线清件判据自证：`scripts/baseline-cleanup-check.py --selftest` 7/7（K1 wl2868c / K2 ADSP fastrpc /
#      K3 M6 DSI-PHY 三件「可删/须留/无本地件/SKIP」四态 + GitReader↔DirReader 同判）。
# 分档：selftest 秒级 + 一次 `git diff --name-status`（158 行）⇒ 进 fast 档。
. "$(dirname "$0")/_lib.sh"

TREE="${ELDEN_LEDGER_TREE:-$HOME/elden-cache/wt/lts-74}"
BASE="${ELDEN_LEDGER_BASE:-v7.4-base}"
TSV="${ELDEN_LEDGER_TSV:-$ROOT/versions/kernel-local-ledger.tsv}"
LEDGER="$HELPERS/kernel-local-ledger.py"
CLEANUP="$HELPERS/baseline-cleanup-check.py"

FAILS=0

section '63. 内核本地件台账（A 档覆盖 / M 档覆盖 / 台账自检）'

if [ ! -f "$LEDGER" ]; then
	bad "缺少 scripts/kernel-local-ledger.py"
elif [ ! -f "$TSV" ]; then
	bad "缺少台账 $TSV"
else
	# ---------------------------------------------------------------- ① 逻辑自证
	out="$(timeout -k 5 120 python3 "$LEDGER" --selftest 2>&1)"
	if printf '%s' "$out" | grep -q '== selftest 5/5 PASS =='; then
		ok "台账机检自证 5/5 PASS（覆盖缺/打字错/M glob 漏三类必红）"
	else
		bad "台账机检自证未过：$(printf '%s' "$out" | tail -3 | tr '\n' ' ')"
	fi

	# ---------------------------------------------------------------- ② 在役基线树覆盖
	if [ ! -e "$TREE/.git" ]; then
		warnf "SKIP 抬基线树不在本机（$TREE）⇒ 只跑自证，不做覆盖判定"
	else
		out="$(timeout -k 10 180 python3 "$LEDGER" --check --tree "$TREE" --base "$BASE" --tsv "$TSV" 2>&1)"
		rc=$?
		summary="$(printf '%s' "$out" | grep '^\[ledger\]' | head -1)"
		if [ "$rc" -eq 0 ]; then
			ok "A/M 档覆盖全绿：$summary"
		else
			bad "台账覆盖有缺口（$BASE..HEAD）：$(printf '%s' "$summary")"
			printf '%s' "$out" | grep '^  FAIL' | head -8 | while IFS= read -r l; do
				printf '  [FAIL] %s\n' "${l#  FAIL }"
			done
		fi
		# ④ glob 判别力：0 命中的 glob 只 warn（打错/过期）
		n_warn="$(printf '%s' "$out" | grep -c 'WARN §2b glob')"
		[ "$n_warn" -gt 0 ] && warnf "§2b 有 $n_warn 个 glob 在本次 diff 里 0 命中（打错或已过期）"
	fi
fi

# ---------------------------------------------------------------- ⑤ 清件判据自证（S3）
if [ ! -f "$CLEANUP" ]; then
	bad "缺少 scripts/baseline-cleanup-check.py（S3 清件判据）"
else
	out="$(timeout -k 5 180 python3 "$CLEANUP" --selftest 2>&1)"
	if printf '%s' "$out" | grep -q '== selftest 7/7 PASS =='; then
		ok "清件判据自证 7/7 PASS（可删/须留/无本地件/SKIP 四态 + 两条读取路径同判）"
	else
		bad "清件判据自证未过：$(printf '%s' "$out" | tail -2 | tr '\n' ' ')"
	fi
	# 在役树跑一次（只报「本地件在不在」，B 侧不给 ⇒ 诚实 SKIP）；可删 >0 时报 warn（该动手了）
	if [ -e "$TREE/.git" ]; then
		out="$(timeout -k 10 180 python3 "$CLEANUP" --tree "$TREE" 2>&1)"
		line="$(printf '%s' "$out" | grep '^\[cleanup\]')"
		if printf '%s' "$out" | grep -q '^== SKIP'; then
			ok "清件面（只判存在性，B 侧未给 ⇒ 诚实 SKIP）：$line"
		else
			warnf "清件面有件判「可删」：$line"
		fi
	fi
fi

exit 0
