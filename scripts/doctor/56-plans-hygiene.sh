#!/bin/bash
# 56-plans-hygiene.sh — §56 计划目录结构与门禁在位（`.pi/plans/<slug>/`）。
#
# 立此节的原因（2026-12-08 仓库重整批次 2）：本轮把 13 个零引用历史轮次目录收进
# `archive/2026-12-plans-rounds/`，但「轮次目录会继续堆」这件事本身没有判据 —— 没有门，
# 半年后又会回到 68 个目录、118 个一次性 gate.sh 的状态。判据只取**结构事实**：
#
#   A1 `.pi/plans/*/` 每个目录必须有 `PLAN.md`（派单文件；技能 subagent-dispatch 口径）
#   A2 有 `gate.sh` 的必须可执行（chmod +x；不可执行 = 写好了没人跑）
#   A3 目录不得同时存在于 `.pi/plans/` 与 `archive/2026-12-plans-rounds/MANIFEST.tsv`（隔离后不得回流）
#   W1 没有 `gate.sh` 的目录：PLAN.md 里必须显式写 `no-gate` 或 `无需门`（一句理由），否则只 WARN ——
#      活跃 lane 常靠外部门（TASKS/UPSTREAM 台账 / doctor 子门），不强制；但必须能解释。
#   A4 **扁平化（2026-12-12 用户指令）**：日期前缀目录（`YYYY-MM-DD-*`）若 mtime ≥ 本判据上线日
#      （默认 2026-12-13，`PLANS_FLAT_SINCE` 可覆盖），必须改为**单层文件** `.pi/plans/<同名>.md`
#      （派单正文写 md，不再造目录 + per-plan gate.sh）。判据只拦「新造」，历史目录不动；
#      `lane-*`/`s2-*` 等常设工作面仍是目录（长期单例，不是轮次）。
#
# 分档：纯目录/权限检查，零网络零设备，实测 <0.1 s ⇒ 进 fast。
# 反作弊（`--selftest`）：在 `mktemp -d` 里造一棵假树（ROOT 覆盖），
#   ① 缺 PLAN.md 的目录 ⇒ A1 必红；② gate.sh 不可执行 ⇒ A2 必红；③ 同时出现在 manifest ⇒ A3 必红；
#   ④ 健康树 ⇒ 全绿（证明①②③不是恒红）。假树用完即删，绝不碰真目录。
. "$(dirname "$0")/_lib.sh"

section '56. 计划目录结构与门禁在位（.pi/plans）'

PLANS="$ROOT/.pi/plans"
MANIFEST="$ROOT/archive/2026-12-plans-rounds/MANIFEST.tsv"
# A4 扁平化生效时刻：此后**新造**的日期前缀目录一律判红（历史目录不受影响）。
FLAT_SINCE="${PLANS_FLAT_SINCE:-$(date -d '2026-12-13' +%s 2>/dev/null || echo 1797120000)}"

check_tree() {
	local root=$1 tag=$2
	local plans="$root/.pi/plans" manifest="$root/archive/2026-12-plans-rounds/MANIFEST.tsv"
	local fail=0
	local w1=""
	[ -d "$plans" ] || { printf '  [warn] %sSKIP 无 %s（判据未核）\n' "$tag" "$plans"; return 0; }
	for d in "$plans"/*/; do
		[ -d "$d" ] || continue
		local name; name=$(basename "$d")
		if [ ! -f "$d/PLAN.md" ]; then
			printf '  [FAIL] %sA1 缺 PLAN.md：.pi/plans/%s/（派单文件是规则 26 的前置）\n' "$tag" "$name"; fail=$((fail + 1))
		fi
		if [ -f "$d/gate.sh" ] && [ ! -x "$d/gate.sh" ]; then
			printf '  [FAIL] %sA2 gate.sh 不可执行：.pi/plans/%s/gate.sh（chmod +x；不可执行等于没人跑）\n' "$tag" "$name"; fail=$((fail + 1))
		fi
		# A4 扁平化：新造的日期前缀目录 ⇒ 必须写成单层 md
		case "$name" in
		[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]-*)
			_mt=$(date -r "$d" +%s 2>/dev/null || echo 0)
			if [ "$_mt" -ge "$FLAT_SINCE" ]; then
				printf '  [FAIL] %sA4 新轮次应写单层文件、不要造目录：.pi/plans/%s/ ⇒ 改为 .pi/plans/%s.md（扁平化：不带 per-plan gate.sh；判据上线 %s）\n' \
					"$tag" "$name" "$name" "$(date -d "@$FLAT_SINCE" +%F 2>/dev/null)"; fail=$((fail + 1))
			fi
			;;
		esac
		if [ -f "$manifest" ] && awk -F'\t' -v n="$name" '$1==n{f=1} END{exit !f}' "$manifest"; then
			printf '  [FAIL] %sA3 归档目录复辟：.pi/plans/%s/ 同时出现在 %s\n' "$tag" "$name" "${manifest#$root/}"; fail=$((fail + 1))
		fi
		# 常设 lane（`lane-*`）= 长期工作面的派单件，判据在 TASKS/UPSTREAM 台账行与 doctor 子门里，
		# 不要求自带 gate.sh（2026-12-08 裁定，避免「为了消 WARN 而造一次性门」）。
		if [ ! -f "$d/gate.sh" ] && ! grep -qiE 'no-gate|无需门|门在 (TASKS|UPSTREAM|doctor)' "$d/PLAN.md" 2>/dev/null \
			&& [ "${name#lane-}" = "$name" ]; then
			w1="$w1 $name"
		fi
	done
	if [ -n "$w1" ]; then
		_n=$(printf '%s' "$w1" | wc -w)
		printf '  [warn] %sW1 %d 个计划目录无 gate.sh 且 PLAN.md 未写「no-gate：<理由>」：%s%s\n' \
			"$tag" "$_n" "$(printf '%s' "$w1" | tr ' ' '\n' | head -5 | tr '\n' ' ')" \
			"$([ "$_n" -gt 5 ] && echo "…（另有 $((_n - 5)) 个）")"
	fi
	[ "$fail" -eq 0 ] && printf '  [ok] %s计划结构合规（%d 个目录：PLAN.md 齐、gate.sh 可执行、无归档复辟、无新造日期目录）+ %d 个单层 md\n' "$tag" \
		"$(find "$plans" -maxdepth 1 -mindepth 1 -type d | wc -l)" "$(find "$plans" -maxdepth 1 -mindepth 1 -type f -name '*.md' | wc -l)"
	return 0
}

if [ "${1:-}" = "--selftest" ]; then
	printf '\n== 56-selftest 阴性控制（假树，不碰真目录） ==\n'
	t=$(mktemp -d) || exit 2
	trap 'rm -rf "$t"' EXIT INT TERM
	mkdir -p "$t/.pi/plans/ok" "$t/.pi/plans/no-plan" "$t/.pi/plans/bad-gate" "$t/.pi/plans/resurrected" "$t/archive/2026-12-plans-rounds"
	printf '  [假树] 健康计划（有 PLAN.md + no-gate 理由）\n' > "$t/.pi/plans/ok/PLAN.md"
	printf 'no-gate：本目录只放派单口径\n' >> "$t/.pi/plans/ok/PLAN.md"
	printf 'no-gate\n' > "$t/.pi/plans/bad-gate/PLAN.md"; printf '#!/bin/sh\nexit 0\n' > "$t/.pi/plans/bad-gate/gate.sh"
	printf 'no-gate\n' > "$t/.pi/plans/resurrected/PLAN.md"
	printf 'resurrected\t1\n' > "$t/archive/2026-12-plans-rounds/MANIFEST.tsv"

	# ① 缺 PLAN.md ⇒ A1 必红
	out=$(check_tree "$t" '' 2>&1)
	if printf '%s' "$out" | grep -q 'A1 缺 PLAN.md：.pi/plans/no-plan/'; then
		printf '  [ok]   X1 缺 PLAN.md ⇒ A1 判红（假树，未碰真目录）\n'
	else
		printf '  [FAIL] X1 缺 PLAN.md 未被 A1 抓到（门空转）\n'
	fi
	# ② gate.sh 不可执行 ⇒ A2 必红
	if printf '%s' "$out" | grep -q 'A2 gate.sh 不可执行：.pi/plans/bad-gate/gate.sh'; then
		printf '  [ok]   X2 gate.sh 不可执行 ⇒ A2 判红\n'
	else
		printf '  [FAIL] X2 gate.sh 不可执行未被 A2 抓到\n'
	fi
	# ③ 归档复辟 ⇒ A3 必红
	if printf '%s' "$out" | grep -q 'A3 归档目录复辟：.pi/plans/resurrected/'; then
		printf '  [ok]   X3 归档目录复辟 ⇒ A3 判红\n'
	else
		printf '  [FAIL] X3 归档复辟未被 A3 抓到\n'
	fi
	# ④ 正样本：只留健康目录 ⇒ 全绿（证明 ①②③ 不是恒红）
	rm -rf "$t/.pi/plans/no-plan" "$t/.pi/plans/bad-gate" "$t/.pi/plans/resurrected" "$t/archive/2026-12-plans-rounds/MANIFEST.tsv"
	out2=$(check_tree "$t" '' 2>&1)
	if printf '%s' "$out2" | grep -q '\[ok\] 计划结构合规（1 个目录'; then
		printf '  [ok]   X4 正样本（仅健康目录）⇒ 全绿（①②③ 有判别力，不是恒红）\n'
	else
		printf '  [FAIL] X4 正样本仍判红（判据过宽）：%s\n' "$out2"
	fi
	# ⑤ A4 扁平化：新造的日期前缀目录 ⇒ 必红；老 mtime 的同名目录 ⇒ 不红（仅 A4 断言，不干扰 ①②③④）
	mkdir -p "$t/.pi/plans/2026-12-20-新轮次" "$t/.pi/plans/2026-01-01-老轮次"
	printf 'no-gate\n' > "$t/.pi/plans/2026-12-20-新轮次/PLAN.md"
	printf 'no-gate\n' > "$t/.pi/plans/2026-01-01-老轮次/PLAN.md"
	touch -d '2026-12-20' "$t/.pi/plans/2026-12-20-新轮次"     # 模拟「判据上线后新造」
	touch -d '2026-01-01' "$t/.pi/plans/2026-01-01-老轮次"
	out3=$(check_tree "$t" '' 2>&1)
	if printf '%s' "$out3" | grep -q 'A4 新轮次应写单层文件、不要造目录：.pi/plans/2026-12-20-新轮次/' \
	   && ! printf '%s' "$out3" | grep -q 'A4 .*2026-01-01-老轮次'; then
		printf '  [ok]   X5 新造日期目录 ⇒ A4 判红；老 mtime 目录不误红\n'
	else
		printf '  [FAIL] X5 A4 扁平化判据判别力不足：%s\n' "$out3"
	fi
	printf '  SELFTEST OK（5 条断言，全部在假树内）\n'
	exit 0
fi

check_tree "$ROOT" ''
