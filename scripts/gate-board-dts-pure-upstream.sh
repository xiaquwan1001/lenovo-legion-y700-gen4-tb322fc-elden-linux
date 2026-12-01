#!/usr/bin/env bash
# gate-board-dts-pure-upstream.sh — 纯上游 schema 下的板级 DTS 诊断数门（T82 第一件，2026-12-01）
#
# 为什么有这个：reports/driver-dt-upstream-conformance-20261201.md §2 证明日常线的
# 「dtbs_check 绿」是**自证**的 —— 树里自带的 6 个新 binding + 改过的 binding 把 44 条本该
# 出现的 schema 诊断兜住了。把 schema 换回上游原样后，真实差集是另一组数字（run C）。
# 那组数字当时是手敲三条脚本（/tmp/dtcon/run{,B,C}.sh）跑出来的，没有门：本地 binding 再
# 放宽一条、或多带一个私有 binding，现有门（scripts/gate-upstream-dtbs.sh G4）都不会响。
# 本脚本把那个三态跑法固化成一条命令，并把 run A / run C 两个数字写进
# versions/dt-pure-upstream-baseline.tsv，供「递减」用（数字只许往下走）。
#
# 用法:
#   scripts/gate-board-dts-pure-upstream.sh [--tree <内核树>] [--jobs N] [--keep]
#                                           [--expect N] [--self-test]
#   --tree <dir>   被检内核树（默认 build/replay-20261129/pristine-7.3.6），取其 HEAD 建 worktree
#   --jobs N       make -j（默认 4：门禁是后台活，预算见 build-slot）
#   --keep         worktree + obj 都留着（复跑省一次全量 schema 生成）
#   --expect N     run C 诊断数必须等于 N，否则 rc=1（显式接受/钉住一个新基线时用）
#   --self-test    自检：干净板 DTS 必须 rc=0；只加一个未声明属性必须 run C +1 且 rc=1
#
# 跑法（两个 run，同一份 obj，换了 schema 就强制重生成，PITFALLS #696）:
#   run A = 树内原样 binding                 （今天 = 自带 6 新增 + 改过的 binding）
#   run C = 纯上游 schema：把本地改过的 binding 逐个 `git checkout <基线 tag>` 回退，
#           再删掉本地新增的 6 个 binding（清单见下面两个数组，逐条可审）
#   每轮: rm -f $OBJ/Documentation/devicetree/bindings/processed-schema.json
#         make -j$JOBS -C $WT ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=$OBJ \
#              CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb
#   （W=1 与报告 §6 C4 同口径；dtc 的 `Warning (...)` 行不落进诊断计数，单列打印）
#
# 判绿口径（PITFALLS #696）:
#   - **rc 不作判据**：scripts/Makefile.dtbs 的 cmd_dtb_check 末尾带 `|| true`，rc 恒 0。
#   - 诊断 = `^arch/…\.dtb: ` 开头的行；续行（`\tfrom schema $id:`）不算。
#   - 构建失败 / dt-validate 崩溃（日志有 Traceback）不是「诊断」，判 rc=1 并说明。
#   - 门测的是**树 HEAD**（worktree add --detach HEAD），不是树的脏工作区。
#
# 判据（三态，不许含混）:
#   0 = 数字拿到且不高于基线（或首次记账）
#   1 = 门红：run C 数比基线/--expect 高，或 DTBS 构建/校验失败
#   2 = 输入/环境不满足（树不存在、基线 tag 不在仓库、缺工具），一门都没跑成
#   记账口径：TSV 一行/一个 (tree_sha, kernel_base_tag)。持平 → 刷新 date；下降 → 更新基线并
#   打印（好事，但基线要跟着走）；上升 → **不覆盖基线**，rc=1（修好，或 `--expect N` 显式接受）。
#
# 预算：一次完整跑（两个 run，冷 obj）≈ 1–2 min（schema 生成占大头，-j6）；带 --keep 复跑
#       只重建 dtb ≈ 20 s。selftest = 正反两例 ≈ 2–3 min（第二个例子复用同一个 obj）。
#
# 环境变量（自检/调用方用，正常使用不需设）:
#   GATE_PURE_TAG=<tag>           基线 tag，默认 v7.3.6-base（本树里 pristine linux-7.3.6 的标记名）
#   GATE_PURE_WT_ROOT=<dir>       worktree/obj/日志根，默认 /tmp/gtboard（日志目录恒留）
#   GATE_PURE_TSV=<file>          基线账本路径，默认 <repo>/versions/dt-pure-upstream-baseline.tsv
#   GATE_PURE_INJECT_BROKEN_DTS=1 只给 --self-test 用：往板 DTS 的 gpio-keys 节点插一个未声明属性
#
# 约束: 不联网；不改被检树（只在 /tmp 下建 worktree）；不 commit；写盘 = 上述 /tmp 目录 + TSV。

set -eu

SELF="$(readlink -f "$0")"
ROOT="$(cd "$(dirname "$SELF")/.." && pwd)"

TREE_DEFAULT="$ROOT/build/replay-20261129/pristine-7.3.6"
KERNEL_BASE_TAG="${GATE_PURE_TAG:-v7.3.6-base}"
BOARD_DTB=qcom/sm8750-lenovo-elden.dtb
CROSS=aarch64-linux-gnu-
WT_ROOT="${GATE_PURE_WT_ROOT:-/tmp/gtboard}"
TSV="${GATE_PURE_TSV:-$ROOT/versions/dt-pure-upstream-baseline.tsv}"

JOBS=4
KEEP=0
EXPECT=""
TREE=""
SELFTEST=0
INJECT="${GATE_PURE_INJECT_BROKEN_DTS:-0}"

# 本地改过的 binding：逐条 `git checkout <基线 tag> -- <file>` 回退到上游原样。
# 来源 = `git -C <tree> diff --name-status v7.3.6-base HEAD -- Documentation/devicetree/bindings`
# （报告 §6 C6 只逐条列了 6 个新增文件，对被改文件写的是「M 23 个」；本树实测是 **18 个 M**
#  —— 18 + 6 = 24 个 —— 报告里那个 23 与实测不符，以这里逐条的 18 个为准，见
#  reports/t82-pure-upstream-gate-20261201.md）。改 binding 后请同步这个数组。
LOCAL_MODIFIED_BINDINGS=(
	Documentation/devicetree/bindings/arm/qcom.yaml
	Documentation/devicetree/bindings/clock/qcom,sm8750-gcc.yaml
	Documentation/devicetree/bindings/display/msm/mdss-common.yaml
	Documentation/devicetree/bindings/display/msm/qcom,sm8650-dpu.yaml
	Documentation/devicetree/bindings/input/awinic,aw86927.yaml
	Documentation/devicetree/bindings/iommu/arm,smmu.yaml
	Documentation/devicetree/bindings/leds/qcom,spmi-flash-led.yaml
	Documentation/devicetree/bindings/net/bluetooth/qcom,wcn7850-bt.yaml
	Documentation/devicetree/bindings/net/wireless/qcom,ath12k.yaml
	Documentation/devicetree/bindings/pci/qcom,pcie-sm8550.yaml
	Documentation/devicetree/bindings/phy/nxp,ptn3222.yaml
	Documentation/devicetree/bindings/phy/qcom,dsi-phy-7nm.yaml
	Documentation/devicetree/bindings/regulator/qcom,qca6390-pmu.yaml
	Documentation/devicetree/bindings/soc/qcom/qcom,pmic-glink.yaml
	Documentation/devicetree/bindings/sound/awinic,aw88395.yaml
	Documentation/devicetree/bindings/sound/qcom,q6apm-dai.yaml
	Documentation/devicetree/bindings/sound/qcom,sm8250.yaml
	Documentation/devicetree/bindings/usb/snps,dwc3-common.yaml
)

# 本地新增（主线没有）的 binding：run C 里直接删掉，让那些 compatible 回到「无 schema」。
LOCAL_ADDED_BINDINGS=(
	Documentation/devicetree/bindings/input/touchscreen/novatek,nt36536-ts.yaml
	Documentation/devicetree/bindings/media/i2c/galaxycore,gc08a8.yaml
	Documentation/devicetree/bindings/media/i2c/giantec,gt9764.yaml
	Documentation/devicetree/bindings/media/i2c/samsung,s5kjns.yaml
	Documentation/devicetree/bindings/media/qcom,sm8750-camss.yaml
	Documentation/devicetree/bindings/regulator/willsemi,wl2868c.yaml
)

say() { printf '%s\n' "$*"; }
die_env() { say "ENV-FAIL: $*" >&2; exit 2; }
hr() { printf '%s\n' "----------------------------------------------------------------"; }

usage() {
	sed -n '3,52p' "$SELF" | sed 's/^# \{0,1\}//'
	exit 0
}

# ---------------------------------------------------------------- 环境预检

need_cmd() {
	command -v "$1" >/dev/null 2>&1 || die_env "缺命令 $1（本脚本不装依赖，请先补齐）"
}

preflight() {
	need_cmd git
	need_cmd make
	need_cmd timeout
	need_cmd awk
	need_cmd "${CROSS}gcc"
	# CHECK_DTBS 的外部工具：缺了 make 会报「校验器崩了」，那是环境不是门红
	need_cmd dt-doc-validate
	need_cmd yamllint
	[ -d "$TREE" ] || die_env "内核树不存在: $TREE（--tree 指定）"
	git -C "$TREE" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
		|| die_env "$TREE 不在 git 工作树里（worktree add 需要仓库）"
	git -C "$TREE" rev-parse --verify --quiet "$KERNEL_BASE_TAG^{commit}" >/dev/null \
		|| die_env "基线 tag $KERNEL_BASE_TAG 不在 $TREE 的仓库里（GATE_PURE_TAG 覆盖）"
	[ -f "$TREE/arch/arm64/boot/dts/${BOARD_DTB%.dtb}.dts" ] \
		|| die_env "树内无 arch/arm64/boot/dts/${BOARD_DTB%.dtb}.dts（该基线还没有这块板）"
}

# ---------------------------------------------------------------- worktree / obj

WT=""
OBJ=""
LOGDIR=""

cleanup() {
	[ -n "$WT" ] || return 0
	if [ "${KEEP}" = 1 ]; then
		say "保留 worktree=$WT obj=$OBJ（--keep，复跑省一次全量 schema 生成）"
		return 0
	fi
	git -C "$TREE" worktree remove --force "$WT" >/dev/null 2>&1 || rm -rf "$WT"
	git -C "$TREE" worktree prune >/dev/null 2>&1 || true
	rm -rf "$OBJ"
	return 0
}

common_abs() { ( cd "$1" && readlink -f "$(git rev-parse --git-common-dir)" ) 2>/dev/null; }

setup_worktree() {
	WT="$WT_ROOT/wt"
	OBJ="$WT_ROOT/obj"
	LOGDIR="$WT_ROOT/logs"
	mkdir -p "$WT_ROOT" "$LOGDIR"

	# 复用同一路径 worktree（--keep 复跑、selftest 两个例子）：
	# 主 worktree 的 git-common-dir 是相对路径（`.git`），链接 worktree 是绝对路径 ⇒ 两边都
	# 先 cd 到根再 readlink -f 才比得上，否则会把自家的 worktree 当「别人的」删掉。
	if [ -d "$WT" ] && \
	   git -C "$WT" rev-parse --is-inside-work-tree >/dev/null 2>&1 && \
	   [ "$(common_abs "$WT")" = "$(common_abs "$TREE")" ]; then
		say " worktree: 复用 $WT（回 HEAD 并 clean -xffd）"
		timeout -k 10 600 git -C "$WT" checkout --detach --force HEAD >>"$LOGDIR/worktree.log" 2>&1 \
			|| die_env "worktree 回 HEAD 失败（见 $LOGDIR/worktree.log）"
		timeout -k 10 600 git -C "$WT" clean -xffdq || die_env "worktree clean 失败"
	else
		[ -e "$WT" ] && rm -rf "$WT"
		git -C "$TREE" worktree prune >/dev/null 2>&1 || true
		say " worktree: 新建 $WT"
		timeout -k 10 900 git -C "$TREE" worktree add --detach "$WT" HEAD \
			>>"$LOGDIR/worktree.log" 2>&1 || die_env "worktree add 失败（见 $LOGDIR/worktree.log）"
	fi
}

# ---------------------------------------------------------------- 单轮 dtbs_check

DIAG=0		# 上一轮诊断行数
DTCW=0		# 上一轮 dtc `Warning (...)` 行数

# run_dtbs <日志路径>   →  DIAG/DTCW 赋值；返回 0=拿到数，1=构建/校验器失败
run_dtbs() {
	local log="$1" rc=0
	# 换了 binding 之后 processed-schema.json 不会被重建（PITFALLS #696）⇒ 每轮都删，强制重生成
	rm -f "$OBJ/Documentation/devicetree/bindings/processed-schema.json"
	timeout -k 10 3600 make -j"$JOBS" -C "$WT" ARCH=arm64 CROSS_COMPILE="$CROSS" O="$OBJ" \
		CHECK_DTBS=1 W=1 "$BOARD_DTB" >"$log" 2>&1 || rc=$?

	if grep -qE '^Traceback|TypeError' "$log"; then
		grep -E '^Traceback|^TypeError' "$log" | head -3 | sed 's/^/      /'
		return 1
	fi
	if [ "$rc" != 0 ]; then
		tail -10 "$log" | sed 's/^/      /'
		return 1
	fi
	DIAG="$(grep -cE '^arch/[^:]*\.dtb: ' "$log" || true)"
	DTCW="$(grep -cE 'Warning \(' "$log" || true)"
	return 0
}

show_diag_tail() {
	local log="$1"
	if [ "$DIAG" -gt 0 ]; then
		grep -E '^arch/[^:]*\.dtb: ' "$log" | head -12 | sed 's/^/      /'
		[ "$DIAG" -le 12 ] || say "      …（另 $((DIAG - 12)) 条，见 $log）"
	fi
}

# ---------------------------------------------------------------- run C 的 binding 回退

revert_bindings() {
	local f rc=0 missing=0
	for f in "${LOCAL_MODIFIED_BINDINGS[@]}"; do
		if ! git -C "$WT" diff --quiet "$KERNEL_BASE_TAG" HEAD -- "$f"; then
			timeout -k 5 120 git -C "$WT" checkout "$KERNEL_BASE_TAG" -- "$f" >>"$LOGDIR/revert.log" 2>&1 \
				|| { say "  回退失败: $f（见 revert.log）"; rc=1; }
		else
			missing=$((missing + 1))
			say "  注意: $f 在 HEAD 与 $KERNEL_BASE_TAG 之间无差异（清单过期？已跳过）"
		fi
	done
	for f in "${LOCAL_ADDED_BINDINGS[@]}"; do
		if [ -f "$WT/$f" ]; then
			rm -f "$WT/$f"
		else
			missing=$((missing + 1))
			say "  注意: 树内无本地新增 binding $f（清单过期？已跳过）"
		fi
	done
	say "  run C schema 来源: 回退 ${#LOCAL_MODIFIED_BINDINGS[@]} 个被改 binding + 删 ${#LOCAL_ADDED_BINDINGS[@]} 个本地新增（清单外漂移 $missing）"

	# 清单外漂移 = run C 会残留本地 schema ⇒ run C 数偏小（假绿）。按**基线 tag** 比（不是 HEAD：
	# 回退动作本身就让这些文件相对 HEAD 显示为改动），tracked 差集 + untracked 新文件两头都看。
	local drift untracked
	drift="$(git -C "$WT" diff --name-status "$KERNEL_BASE_TAG" -- Documentation/devicetree/bindings || true)"
	untracked="$(git -C "$WT" ls-files --others --exclude-standard -- Documentation/devicetree/bindings || true)"
	if [ -n "$drift" ] || [ -n "$untracked" ]; then
		say "  [warn] bindings 下还有清单外的改动（run C 数可能偏小，请更新脚本内数组）:"
		printf '%s\n%s\n' "$drift" "$untracked" | grep -v '^$' | head -20 | sed 's/^/      /' || true
	fi
	return "$rc"
}

# ---------------------------------------------------------------- 基线账本

# ledger_get <sha> <tag> → 打印该键的 run_c_diag（没有就打印空）
ledger_get() {
	[ -f "$TSV" ] || return 0
	awk -F'\t' -v s="$1" -v t="$2" '!/^#/ && NF>=5 && $1==s && $5==t {v=$3} END{if (v!="") print v}' "$TSV"
}

# ledger_put <sha> <run_a> <run_c>
ledger_put() {
	mkdir -p "$(dirname "$TSV")"
	[ -f "$TSV" ] || printf '# tree_sha\trun_a_diag\trun_c_diag\tdate\tkernel_base_tag\n' >"$TSV"
	local tmp="$TSV.tmp.$$"
	awk -F'\t' -v s="$1" -v t="$KERNEL_BASE_TAG" 'BEGIN{OFS="\t"}
		/^#/ {print; next}
		NF>=5 && $1==s && $5==t {next}
		{print}' "$TSV" >"$tmp"
	printf '%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$(date -u +%Y-%m-%d)" "$KERNEL_BASE_TAG" >>"$tmp"
	mv "$tmp" "$TSV"
}

# ---------------------------------------------------------------- 自检用：注入一个未声明属性

inject_broken_property() {
	local dts="$WT/arch/arm64/boot/dts/${BOARD_DTB%.dtb}.dts" n
	n="$(grep -c 'compatible = "gpio-keys";' "$dts" || true)"
	[ "$n" = 1 ] || die_env "selftest 注入点不唯一（gpio-keys 的 compatible 行命中 $n 次）⇒ 自检失效，先修脚本"
	# gpio-keys.yaml 是 `additionalProperties: false` ⇒ 插一个未声明属性必出 1 条诊断。
	awk '/compatible = "gpio-keys";/ {print; print "\t\tgate-selftest-undeclared-property;"; next} {print}' \
		"$dts" >"$dts.tmp" && mv "$dts.tmp" "$dts"
	say " [selftest] 注入: gpio-keys 节点加 gate-selftest-undeclared-property（期望 run C +1）"
}

# ---------------------------------------------------------------- 主流程

run_gate() {
	preflight
	local sha
	sha="$(git -C "$TREE" rev-parse HEAD)"
	setup_worktree
	trap cleanup EXIT

	[ "$INJECT" = 1 ] && inject_broken_property

	hr
	say "门禁: 纯上游 schema 下的板级 DTS 诊断数（$BOARD_DTB）"
	say " 树: $TREE"
	say "    HEAD $(git -C "$TREE" log -1 --format='%h %s' HEAD)"
	say "    基线 tag: $KERNEL_BASE_TAG（$(git -C "$TREE" rev-parse --short=12 "$KERNEL_BASE_TAG")）"
	say " worktree=$WT obj=$OBJ jobs=$JOBS"
	say " 诊断口径: '^arch/…\\.dtb: ' 行数（rc 不作判据，PITFALLS #696）"
	hr

	local rc=0
	timeout -k 10 900 make -j"$JOBS" -C "$WT" ARCH=arm64 CROSS_COMPILE="$CROSS" O="$OBJ" \
		defconfig >"$LOGDIR/defconfig.log" 2>&1 \
		|| die_env "defconfig 失败（见 $LOGDIR/defconfig.log）"

	# 跑 A 之前的现态：树内 binding 相对基线的差集（清单对不对，先看一眼）
	local pre
	pre="$(git -C "$WT" diff --name-status "$KERNEL_BASE_TAG" HEAD -- Documentation/devicetree/bindings || true)"
	local n_mod n_add
	n_mod="$(printf '%s\n' "$pre" | grep -c '^M' || true)"
	n_add="$(printf '%s\n' "$pre" | grep -c '^A' || true)"
	say "树内 binding 相对 $KERNEL_BASE_TAG: 改 $n_mod / 新增 $n_add（清单: ${#LOCAL_MODIFIED_BINDINGS[@]} / ${#LOCAL_ADDED_BINDINGS[@]}）"

	say ""
	say "[run A] 树内原样 binding（自带新增 + 被改 binding）"
	local rc_a
	rc_a=0; run_dtbs "$LOGDIR/run-a.log" || rc_a=$?
	if [ "$rc_a" != 0 ]; then
		say "  构建/校验失败（日志 run-a.log）"
		return 1
	fi
	local diag_a="$DIAG" dtcw_a="$DTCW"
	say "  诊断 $diag_a 条（dtc W=1 warning 另 $dtcw_a 条）"
	show_diag_tail "$LOGDIR/run-a.log"

	say ""
	say "[run C] 纯上游 $KERNEL_BASE_TAG schema"
	rc=0; revert_bindings || rc=1
	local rc_c
	rc_c=0; run_dtbs "$LOGDIR/run-c.log" || rc_c=$?
	if [ "$rc_c" != 0 ]; then
		say "  构建/校验失败（日志 run-c.log）"
		return 1
	fi
	local diag_c="$DIAG" dtcw_c="$DTCW"
	say "  诊断 $diag_c 条（dtc W=1 warning 另 $dtcw_c 条）"
	show_diag_tail "$LOGDIR/run-c.log"

	hr
	say "run A（树内原样 binding）       诊断 = $diag_a"
	say "run C（纯上游 $KERNEL_BASE_TAG schema）诊断 = $diag_c"
	say "  （两轮 dtc W=1 warning: $dtcw_a / $dtcw_c，不计入诊断）"
	say "  树 sha $sha；日志 $LOGDIR/run-{a,c}.log"

	# 判据 + 记账
	local prev="" verdict_rc=0
	prev="$(ledger_get "$sha" "$KERNEL_BASE_TAG")"
	if [ -n "$EXPECT" ]; then
		if [ "$diag_c" = "$EXPECT" ]; then
			say "判据: run C = $diag_c = --expect $EXPECT ✅"
			ledger_put "$sha" "$diag_a" "$diag_c"
		else
			say "判据: run C = $diag_c ≠ --expect $EXPECT ❌（诊断涨了就是门红；确认接受请改 --expect 并更新基线）"
			verdict_rc=1
		fi
	elif [ -n "$prev" ]; then
		if [ "$diag_c" -gt "$prev" ]; then
			say "判据: run C = $diag_c > 基线 $prev ❌（基线不覆盖，先修 DT/binding；显式接受用 --expect $diag_c）"
			verdict_rc=1
		elif [ "$diag_c" -lt "$prev" ]; then
			say "判据: run C = $diag_c < 基线 $prev —— 递减，基线更新 ✅"
			ledger_put "$sha" "$diag_a" "$diag_c"
		else
			say "判据: run C = $diag_c = 基线 $prev ✅（刷新 date）"
			ledger_put "$sha" "$diag_a" "$diag_c"
		fi
	else
		say "判据: 该树 sha 首次记账（run C = $diag_c），已写 $TSV"
		ledger_put "$sha" "$diag_a" "$diag_c"
	fi
	[ "$rc" = 0 ] || verdict_rc=1	# binding 回退有失败 ⇒ 数字不可信，判红
	return "$verdict_rc"
}

# ---------------------------------------------------------------- 自检

# 两面都真跑：干净板 DTS 必须 rc=0；只加一个未声明属性必须 run C +1 且 rc=1。
self_test() {
	local st_root="$WT_ROOT-selftest"
	local pos_tsv="$st_root/pos.tsv" neg_tsv="$st_root/neg.tsv"
	local pos_rc=0 neg_rc=0 pos_c="" neg_c=""
	rm -rf "$st_root"; mkdir -p "$st_root"

	# 正例：仓库真树、真板 DTS、原样 binding ⇒ rc=0（首次记账）
	say "[self-test 1/2] 正例（未改动的板 DTS）期望 rc=0"
	GATE_PURE_WT_ROOT="$st_root/wt" GATE_PURE_TSV="$pos_tsv" \
		bash "$SELF" --tree "$TREE" --jobs "$JOBS" --keep >"$st_root/positive.log" 2>&1 || pos_rc=$?
	pos_c="$(awk -F'\t' '!/^#/ && NF>=5 {v=$3} END{print v}' "$pos_tsv" 2>/dev/null || true)"
	say "   实际 rc=$pos_rc，run C = ${pos_c:-?}（日志 $st_root/positive.log）"
	[ -n "$pos_c" ] || die_env "--self-test 拿不到正例的 run C 数（正例没记账，见 $st_root/positive.log）"

	# 反例：同一棵树，只往 gpio-keys 节点插一个未声明属性 ⇒ run C 必 +1，rc 必 1。
	# 判红方式就用门自己的 --expect：把**正例实测数**当基线钉住，坏件多一条就红
	# ⇒ 同时证明了两件事：门会红；计数是节点粒度（不是「整个 DTB 一刀切」）。
	local expect_neg=""
	[ -n "$pos_c" ] && expect_neg=$((pos_c + 1))
	say "[self-test 2/2] 反例（gpio-keys 加一个未声明属性）期望 run C = $pos_c + 1，rc=1"
	GATE_PURE_WT_ROOT="$st_root/wt" GATE_PURE_TSV="$neg_tsv" GATE_PURE_INJECT_BROKEN_DTS=1 \
		bash "$SELF" --tree "$TREE" --jobs "$JOBS" --keep --expect "$pos_c" \
		>"$st_root/negative.log" 2>&1 || neg_rc=$?
	neg_c="$(grep -oE '^run C.*诊断 = [0-9]+' "$st_root/negative.log" | grep -oE '[0-9]+$' || true)"
	say "   实际 rc=$neg_rc，run C = ${neg_c:-?}（日志 $st_root/negative.log）"

	# 清掉自检的 worktree/obj，日志与两份 tsv 留着当证据
	git -C "$TREE" worktree remove --force "$st_root/wt/wt" >/dev/null 2>&1 || rm -rf "$st_root/wt/wt"
	git -C "$TREE" worktree prune >/dev/null 2>&1 || true
	rm -rf "$st_root/wt/obj"

	hr
	if [ "$pos_rc" = 0 ] && [ "$neg_rc" = 1 ] && [ -n "$neg_c" ] && [ "$neg_c" = "$expect_neg" ]; then
		say "SELF-TEST PASS：正例 rc=0（run C=$pos_c），反例 rc=1（run C=$neg_c = $pos_c+1）"
		return 0
	fi
	say "SELF-TEST FAIL：期望 rc 0/1 且反例 run C=$expect_neg；实际 rc $pos_rc/$neg_rc，run C ${pos_c:-?}/${neg_c:-?}"
	return 1
}

# ---------------------------------------------------------------- 参数

# 全部选项都有默认值 ⇒ 不带参数就是「用默认树跑一次」，不是打印用法（帮助走 -h/--help）
while [ "$#" -gt 0 ]; do
	case "$1" in
		--tree) [ "$#" -ge 2 ] || die_env "--tree 需要参数"; TREE="$2"; shift 2 ;;
		--jobs) [ "$#" -ge 2 ] || die_env "--jobs 需要参数"; JOBS="$2"; shift 2 ;;
		--expect) [ "$#" -ge 2 ] || die_env "--expect 需要参数"; EXPECT="$2"; shift 2 ;;
		--keep) KEEP=1; shift ;;
		--self-test) SELFTEST=1; shift ;;
		-h|--help) usage ;;
		*) die_env "未知参数 $1（--help 看用法）" ;;
	esac
done
case "$JOBS" in ''|*[!0-9]*) die_env "--jobs 必须是正整数";; esac
[ "$JOBS" -gt 0 ] || die_env "--jobs 必须是正整数"
if [ -n "$EXPECT" ]; then
	case "$EXPECT" in ''|*[!0-9]*) die_env "--expect 必须是非负整数";; esac
fi
[ -n "$TREE" ] || TREE="$TREE_DEFAULT"
TREE="$(readlink -f "$TREE")"

if [ "$SELFTEST" = 1 ]; then
	[ -z "$EXPECT" ] || die_env "--self-test 不接受 --expect（自检自己算期望值）"
	rc=0
	self_test || rc=$?
	exit "$rc"
fi

rc=0
run_gate || rc=$?
exit "$rc"
