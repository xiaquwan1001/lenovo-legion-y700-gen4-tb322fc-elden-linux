#!/usr/bin/env bash
# gate-board-dts-pure-upstream.sh — 纯上游 schema 下的板级 DTS 诊断数门（T82 第一件，2026-12-01）
#
# 为什么有这个：kernel/dts/archive/20261219-reports-old/driver-dt-upstream-conformance-20261201.md §2 证明日常线的
# 「dtbs_check 绿」是**自证**的 —— 树里自带的 6 个新 binding + 改过的 binding 把 44 条本该
# 出现的 schema 诊断兜住了。把 schema 换回上游原样后，真实差集是另一组数字（run C）。
# 那组数字当时是手敲三条脚本（/tmp/dtcon/run{,B,C}.sh）跑出来的，没有门：本地 binding 再
# 放宽一条、或多带一个私有 binding，现有门（kernel/upstream/scripts/gate-upstream-dtbs.sh G4）都不会响。
# 本脚本把那个三态跑法固化成一条命令，并把 run A / run C 两个数字写进
# kernel/dts/versions/dt-pure-upstream-baseline.tsv，供「递减」用（数字只许往下走）。
#
# 用法:
#   kernel/upstream/scripts/gate-board-dts-pure-upstream.sh [--tree <内核树>] [--jobs N] [--keep]
#                                           [--expect N] [--whitelist] [--self-test]
#   --tree <dir>   被检内核树（默认 kernel/cache/build/replay-20261129/pristine-7.3.6），取其 HEAD 建 worktree
#   --jobs N       make -j（默认 4：门禁是后台活，预算见 build-slot）
#   --keep         worktree + obj 都留着（复跑省一次全量 schema 生成）
#   --expect N     run C 诊断数必须等于 N，否则 rc=1（显式接受/钉住一个新基线时用）；
#                  --whitelist 下判的是**白名单外**那一栏
#   --whitelist    白名单模式：见下「白名单」段，多一轮 run W，把诊断拆成两栏
#   --self-test    自检：干净板 DTS 必须 rc=0；只加一个未声明属性必须 run C +1 且 rc=1；
#                  白名单正例两栏相加 = 全量；白名单去掉一条必须让「白名单外」+N>0 且 rc=1
#
# 白名单（T82 第二件，2026-12-01）:
#   哪些本地 binding 是**明知没有上游出口、故意留着**的，记在
#   kernel/dts/versions/dt-local-binding-whitelist.tsv（path/kind/reason/reopen_when/owner_report 五列，
#   逐条带可判的重开条件；来源 = kernel/dts/archive/20261219-reports-old/local-binding-audit-20261201.md 的 8 个 keep-local）。
#   --whitelist 在 run C（纯上游 schema）之上把这 8 个 binding 回填，再跑一轮 run W：
#     白名单外诊断 = run W 数（这些才是该继续往上游化/修 DT 的真差集，未来 ratchet 的对象）
#     白名单内诊断 = run C 数 − run W 数（白名单件兜住的诊断，恒可核对相加 = 全量）
#   不带 --whitelist ⇒ 与本选项加入前逐字一致：只跑 run A/run C，只报全量数，
#   kernel/dts/versions/dt-pure-upstream-baseline.tsv 的旧基线（45 = 全量口径）照旧生效。
#   白名单模式的判据：给 --expect 判白名单外；不给 --expect 只报数不判、且不写账本
#   （账本的 run_c_diag 是全量口径，混写会让旧基线失去意义；白名单稳定后另行立基线）。
#
# 跑法（两个 run，同一份 obj，换了 schema 就强制重生成，PITFALLS #696）:
#   run A = 树内原样 binding                 （今天 = 自带 6 新增 + 改过的 binding）
#   run C = 纯上游 schema：把本地改过的 binding 逐个 `git checkout <基线 tag>` 回退，
#           再删掉本地新增的 6 个 binding（清单见下面两个数组，逐条可审）
#   run W = 只在 --whitelist 时跑：run C + `git checkout HEAD -- <白名单 path>`（回填白名单件）
#   每轮: rm -f $OBJ/Documentation/devicetree/bindings/processed-schema.json
#         make -j<build-slot 授予值> -C $WT ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=$OBJ \
#              CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb
#   （make 实际由 kmake() 发起：编前 build-slot take、编后用授予值当 -j、编后 drop）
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
#       只重建 dtb ≈ 20 s。--whitelist 多一轮 run W（≈ +40 s）。selftest = 四个例子（正例/注入
#       反例/白名单正例/白名单减一条反例），复用同一个 obj ≈ 6–10 min。
#
# 环境变量（自检/调用方用，正常使用不需设）:
#   GATE_PURE_TAG=<tag>           基线 tag，默认 v7.3.6-base（本树里 pristine linux-7.3.6 的标记名）
#   GATE_PURE_WT_ROOT=<dir>       worktree 根，默认 ~/y700-elden/kernel/cache/trees/active（= active/ 时接 tree-lease 登记）
#   GATE_PURE_WORK_ROOT=<dir>     obj/日志根，默认 ~/y700-elden/kernel/cache/trees/gate-pure（日志目录恒留）
#   GATE_PURE_TSV=<file>          基线账本路径，默认 <repo>/versions/dt-pure-upstream-baseline.tsv
#   GATE_PURE_WHITELIST=<file>    白名单路径，默认 <repo>/versions/dt-local-binding-whitelist.tsv
#   GATE_PURE_INJECT_BROKEN_DTS=1 只给 --self-test 用：往板 DTS 的 gpio-keys 节点插一个未声明属性
#
# 约束: 不联网；不改被检树（只在 ~/y700-elden/kernel/cache/trees 下建 worktree）；不 commit；写盘 = 上述目录 + TSV。

set -eu

# pre-commit hook 会导出 GIT_DIR/GIT_INDEX_FILE 等（PITFALLS #874）：本脚本只在显式 -C/路径上工作，
# 继承 hook 环境会让 `worktree add` 拿父仓的 index 而建不出树 ⇒ 入口处一律剥掉。
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY \
      GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_PREFIX GIT_QUARANTINE_PATH

SELF="$(readlink -f "$0")"
ROOT="$(cd "$(dirname "$SELF")/../../.." && pwd)"

TREE_DEFAULT="$ROOT/kernel/cache/build/replay-20261129/pristine-7.3.6"
KERNEL_BASE_TAG="${GATE_PURE_TAG:-v7.3.6-base}"
BOARD_DTB=qcom/sm8750-lenovo-elden.dtb
CROSS=aarch64-linux-gnu-
TREES_ROOT="${TREE_LEASE_ROOT:-$HOME/y700-elden/kernel/cache/trees}"
ACTIVE_DIR="$TREES_ROOT/active"
WT_ROOT="${GATE_PURE_WT_ROOT:-$ACTIVE_DIR}"              # 树根（默认 active/，接 tree-lease）
WORK_ROOT="${GATE_PURE_WORK_ROOT:-$TREES_ROOT/gate-pure}" # obj/日志（不是 worktree，不占 active/）
# tree-lease：树根 = active/ 时建树/收尾都走租约（owner=y700-elden:gate-board-dts-pure）。
# TTL 0 = 不自动回收（--keep 的缓存树跨轮复用）；不 keep 时 cleanup 会 release。
TREE_LEASE="${GATE_PURE_TREE_LEASE:-$ROOT/kernel/build/scripts/tree-lease.sh}"
LEASE_TTL="${GATE_PURE_LEASE_TTL:-0}"
LEASE_ID=""
TSV="${GATE_PURE_TSV:-$ROOT/kernel/dts/versions/dt-pure-upstream-baseline.tsv}"
WL_FILE="${GATE_PURE_WHITELIST:-$ROOT/kernel/dts/versions/dt-local-binding-whitelist.tsv}"

JOBS=4	# 只是向 build-slot 申请的并行度：实得值可能更小（kmake 用授予值编）
KEEP=0
EXPECT=""
WL=0
TREE=""
SELFTEST=0
INJECT="${GATE_PURE_INJECT_BROKEN_DTS:-0}"

# 本地改过的 binding：逐条 `git checkout <基线 tag> -- <file>` 回退到上游原样。
# 来源 = `git -C <tree> diff --name-status v7.3.6-base HEAD -- Documentation/devicetree/bindings`
# （报告 §6 C6 只逐条列了 6 个新增文件，对被改文件写的是「M 23 个」；本树实测是 **18 个 M**
#  —— 18 + 6 = 24 个 —— 报告里那个 23 与实测不符，以这里逐条的 18 个为准，见
#  device/archive/20261219-reports-old/t82-pure-upstream-gate-20261201.md）。改 binding 后请同步这个数组。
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

# kmake <超时秒数> <make 目标/变量...> —— 本门的内核构建通道。
# 为什么要它：下面三类 make 都是内核构建，旧版用自建 `make -j$JOBS` 通道 ⇒ build-slot 只在
# 注释里，槽位纪律只覆盖 kbuild() 这一条实现。不能直接换成 kbuild()：kbuild 是 shell 函数，
# 套不进本轮原有的 `timeout` 边界（那是卡死 dt-validate/make 挂死的，不是装饰）。所以这里
# 复用**同一套槽位口径**：编前 take、用授予值当 -j、编后 drop（drop 恒在 make 之后）。
# 拿不到槽位时按原 JOBS 编并打印警告（与 kbuild 同口径：不静默提速）。
kmake() {
	local dur=$1; shift
	local owner jobs=$JOBS g rc=0
	owner="y700-elden:kbuild-$(basename "${0%.sh}")"
	if command -v build-slot >/dev/null 2>&1 &&
		g=$(build-slot take "$owner" --jobs "$jobs" --pid $$ --quiet 2>/dev/null) &&
		[ -n "$g" ] && [ "$g" -ge 1 ] 2>/dev/null; then
		[ "$g" = "$jobs" ] || say "   build-slot: 申请 -j$jobs，实得 -j$g（他人在用，口径见硬规则 17）"
		jobs=$g
	else
		say "   WARNING: build-slot 未取到槽位，按 -j$jobs 直接编（未公示）"
	fi
	timeout -k 10 "$dur" make -j"$jobs" -C "$WT" ARCH=arm64 CROSS_COMPILE="$CROSS" O="$OBJ" "$@" || rc=$?
	build-slot drop --owner "$owner" >/dev/null 2>&1 || true
	return $rc
}

usage() {
	# 打印文件头的注释块（从第 3 行起，遇到第一行非注释就停），头注释怎么长都不用改行号
	awk 'NR<3 {next} /^#/ {sub(/^# ?/, ""); print; next} {exit}' "$SELF"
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
	if [ -n "$LEASE_ID" ]; then
		lease_release   # release 自己做 worktree remove --force + prune
		rm -rf "$OBJ"
		return 0
	fi
	git -C "$TREE" worktree remove --force "$WT" >/dev/null 2>&1 || rm -rf "$WT"
	git -C "$TREE" worktree prune >/dev/null 2>&1 || true
	rm -rf "$OBJ"
	return 0
}

common_abs() { ( cd "$1" && readlink -f "$(git rev-parse --git-common-dir)" ) 2>/dev/null; }

# ---------------------------------------------------------------- lease（树地契）
# 树根不在 active/（GATE_PURE_WT_ROOT 指到别处）⇒ 不登记：登记簿的路径就是 active/<tag>，
# 两套树根混用会让 lease 路径与实际树错位。--self-test 正是靠这一点不碰真登记簿。
lease_ready() { [ "$(readlink -f "$WT_ROOT" 2>/dev/null)" = "$(readlink -f "$ACTIVE_DIR" 2>/dev/null)" ]; }
lease_renew() { # $1=tag —— 已在租就续（心跳）；不在租返回 1
	[ -e "$TREES_ROOT/.leases/$1.lease" ] || return 1
	TREE_LEASE_ROOT="$TREES_ROOT" "$TREE_LEASE" renew "$1" >/dev/null 2>&1 || return 1
	LEASE_ID="$1"; return 0
}
lease_take() { # $1=tag
	LEASE_ID="$1"   # 先占上：take 被打断时收尾才知道该清哪棵树
	TREE_LEASE_ROOT="$TREES_ROOT" "$TREE_LEASE" take "y700-elden:gate-board-dts-pure" "$1" \
		--base "$TREE" --sha HEAD --ttl "$LEASE_TTL" >>"$LOGDIR/worktree.log" 2>&1 || return 1
	return 0
}
# 收尾：有租约走 release；lease 还没写出来（`worktree add` 中途被 timeout/SIGTERM 打断）时补一手
# worktree remove —— 否则留下一棵「无主树」，正是本节要灭的那种。
lease_release() {
	[ -n "$LEASE_ID" ] || return 0
	local tag="$LEASE_ID"
	LEASE_ID=""
	if [ -e "$TREES_ROOT/.leases/$tag.lease" ]; then
		TREE_LEASE_ROOT="$TREES_ROOT" "$TREE_LEASE" release "$tag" >/dev/null 2>&1 \
			|| say " warn: tree-lease release $tag 失败（可手动重试）"
	elif [ -d "$WT_ROOT/$tag" ]; then
		git -C "$TREE" worktree remove --force "$WT_ROOT/$tag" >/dev/null 2>&1 || rm -rf "$WT_ROOT/$tag"
		git -C "$TREE" worktree prune >/dev/null 2>&1 || true
	fi
	return 0
}

setup_worktree() {
	local tag="gate-pure-wt" ours=0 leased=0
	WT="$WT_ROOT/$tag"
	OBJ="$WORK_ROOT/obj"
	LOGDIR="$WORK_ROOT/logs"
	mkdir -p "$WT_ROOT" "$WORK_ROOT" "$LOGDIR"

	# 复用同一路径 worktree（--keep 复跑、selftest 四个例子）：
	# 主 worktree 的 git-common-dir 是相对路径（`.git`），链接 worktree 是绝对路径 ⇒ 两边都
	# 先 cd 到根再 readlink -f 才比得上，否则会把自家的 worktree 当「别人的」删掉。
	if [ -d "$WT" ] && \
	   git -C "$WT" rev-parse --is-inside-work-tree >/dev/null 2>&1 && \
	   [ "$(common_abs "$WT")" = "$(common_abs "$TREE")" ]; then ours=1; fi
	if lease_ready && lease_renew "$tag"; then leased=1; fi

	if [ "$ours" = 1 ] && { ! lease_ready || [ "$leased" = 1 ]; }; then
		say " worktree: 复用 $WT（回 HEAD 并 clean -xffd）"
		timeout -k 10 600 git -C "$WT" checkout --detach --force HEAD >>"$LOGDIR/worktree.log" 2>&1 \
			|| die_env "worktree 回 HEAD 失败（见 $LOGDIR/worktree.log）"
		timeout -k 10 600 git -C "$WT" clean -xffdq || die_env "worktree clean 失败"
	else
		# 残留目录 / 别的仓库的 worktree / 树在 active/ 却没 lease 登记：清掉重建，不猜。
		lease_release
		[ -e "$WT" ] && rm -rf "$WT"
		git -C "$TREE" worktree prune >/dev/null 2>&1 || true
		if lease_ready; then
			say " worktree: tree-lease take $tag（新建 $WT）"
			lease_take "$tag" || die_env "tree-lease take 失败（tag=$tag，看 kernel/build/scripts/tree-lease.sh list）"
		else
			say " worktree: 新建 $WT（树根不在 active/ ⇒ 不登记租约）"
			timeout -k 10 900 git -C "$TREE" worktree add --detach "$WT" HEAD \
				>>"$LOGDIR/worktree.log" 2>&1 || die_env "worktree add 失败（见 $LOGDIR/worktree.log）"
		fi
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
	kmake 3600 CHECK_DTBS=1 W=1 "$BOARD_DTB" >"$log" 2>&1 || rc=$?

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

# ---------------------------------------------------------------- 白名单（--whitelist）

WL_PATH=()	# 白名单里的 binding 路径（相对树根）
WL_KIND=()

in_list() {
	local x="$1" i; shift
	for i in "$@"; do [ "$i" = "$x" ] && return 0; done
	return 1
}

# 白名单读入 + 与脚本内两个本地 binding 数组对表（对不上就是两份文件漂移，ENV-FAIL 先修）
load_whitelist() {
	[ -f "$WL_FILE" ] || die_env "白名单不存在: $WL_FILE（GATE_PURE_WHITELIST 覆盖）"
	local p k reason reopen owner lineno=0 rows=0
	while IFS=$'\t' read -r p k reason reopen owner; do
		lineno=$((lineno + 1))
		case "$p" in ''|'#'*) continue ;; esac
		[ -n "$k" ] && [ -n "$reason" ] && [ -n "$reopen" ] && [ -n "$owner" ] \
			|| die_env "白名单第 $lineno 行缺列（要 5 列 path/kind/reason/reopen_when/owner_report）"
		case "$k" in
		modified) in_list "$p" "${LOCAL_MODIFIED_BINDINGS[@]}" \
			|| die_env "白名单 $p kind=modified 但不在 LOCAL_MODIFIED_BINDINGS（先同步脚本数组）" ;;
		added) in_list "$p" "${LOCAL_ADDED_BINDINGS[@]}" \
			|| die_env "白名单 $p kind=added 但不在 LOCAL_ADDED_BINDINGS（先同步脚本数组）" ;;
		*) die_env "白名单 $p kind=$k 非 modified|added" ;;
		esac
		WL_PATH+=("$p")
		WL_KIND+=("$k")
		rows=$((rows + 1))
	done <"$WL_FILE"
	[ "$rows" -gt 0 ] || die_env "白名单没有数据行: $WL_FILE"
	say "白名单: $rows 条（$WL_FILE）"
}

# run C 之上把白名单件回填（modified 与 added 都是 `checkout HEAD --`：两者在 HEAD 都有文件）
restore_whitelist() {
	local i f rc=0
	for i in "${!WL_PATH[@]}"; do
		f="${WL_PATH[$i]}"
		timeout -k 5 120 git -C "$WT" checkout HEAD -- "$f" >>"$LOGDIR/whitelist.log" 2>&1 \
			|| { say "  白名单回填失败: $f（见 whitelist.log）"; rc=1; }
	done
	say "  run W schema 来源: run C（纯上游）之上回填白名单 ${#WL_PATH[@]} 个本地保留 binding"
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
	[ "$WL" = 1 ] && load_whitelist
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
	kmake 900 defconfig >"$LOGDIR/defconfig.log" 2>&1 \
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

	# run W（仅 --whitelist）：run C 之上回填白名单件 ⇒ 白名单件兜住的诊断消失，剩下的就是白名单外
	local diag_w="" dtcw_w="" inside="" outside=""
	if [ "$WL" = 1 ]; then
		say ""
		say "[run W] 纯上游 $KERNEL_BASE_TAG schema + 白名单 ${#WL_PATH[@]} 个本地保留 binding"
		rc=0; restore_whitelist || rc=1
		local rc_w=0
		rc_w=0; run_dtbs "$LOGDIR/run-w.log" || rc_w=$?
		if [ "$rc_w" != 0 ]; then
			say "  构建/校验失败（日志 run-w.log）"
			return 1
		fi
		diag_w="$DIAG"; dtcw_w="$DTCW"
		say "  诊断 $diag_w 条（dtc W=1 warning 另 $dtcw_w 条）"
		show_diag_tail "$LOGDIR/run-w.log"
		outside="$diag_w"
		inside=$((diag_c - diag_w))
		if [ "$inside" -lt 0 ]; then
			say "  口径异常: run W($diag_w) > run C($diag_c) —— 回填白名单件反而多了诊断，说明白名单/数组或树不一致"
			return 1
		fi
	fi

	hr
	say "run A（树内原样 binding）       诊断 = $diag_a"
	say "run C（纯上游 $KERNEL_BASE_TAG schema）诊断 = $diag_c"
	if [ "$WL" = 1 ]; then
		say "run W（纯上游 + 白名单 ${#WL_PATH[@]} 件）诊断 = $diag_w"
		say "白名单外诊断 = $outside"
		say "白名单内诊断 = $inside"
		say "  （白名单外 + 白名单内 = $((outside + inside))，应等于 run C = $diag_c；白名单 $WL_FILE）"
		say "  （dtc W=1 warning: A $dtcw_a / C $dtcw_c / W $dtcw_w，不计入诊断）"
	else
		say "  （两轮 dtc W=1 warning: $dtcw_a / $dtcw_c，不计入诊断）"
	fi
	say "  树 sha $sha；日志 $LOGDIR/run-{a,c}.log"

	# 判据 + 记账（--whitelist 下判的是白名单外那一栅）
	local prev="" verdict_rc=0
	local judged="$diag_c" judge_name="run C"
	if [ "$WL" = 1 ]; then
		judged="$outside"; judge_name="白名单外"
	fi
	if [ -n "$EXPECT" ]; then
		if [ "$judged" = "$EXPECT" ]; then
			say "判据: $judge_name = $judged = --expect $EXPECT ✅"
			[ "$WL" = 1 ] || ledger_put "$sha" "$diag_a" "$diag_c"
		else
			say "判据: $judge_name = $judged ≠ --expect $EXPECT ❌（诊断涨了就是门红；确认接受请改 --expect 并更新基线）"
			verdict_rc=1
		fi
	elif [ "$WL" = 1 ]; then
		say "判据: 白名单模式未给 --expect ⇒ 只报数不判（白名单外 = $outside，白名单内 = $inside）"
		say "  （不写 $TSV：账本 run_c_diag 是全量口径，混写会让旧基线失去意义；白名单稳定后另立基线）"
	else
		prev="$(ledger_get "$sha" "$KERNEL_BASE_TAG")"
		if [ -n "$prev" ]; then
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
	fi
	[ "$rc" = 0 ] || verdict_rc=1	# binding 回退/白名单回填有失败 ⇒ 数字不可信，判红
	return "$verdict_rc"
}

# ---------------------------------------------------------------- 自检

# report_field <日志> <标签> → 从门输出里取「<标签> = N」的 N（取最后一条）
report_field() {
	sed -n "s/^$2 = \([0-9][0-9]*\)\$/\1/p" "$1" | tail -1
}

# 四面都真跑：① 干净板 DTS 必 rc=0；② 只加一个未声明属性必 run C +1 且 rc=1；
# ③ 白名单模式两栅相加 = 全量 run C（白名单没有重复/多余计入）；
# ④ 白名单去掉一条 ⇒ 白名单外 +N（N>0）且 rc=1（即 --expect 判的是白名单外那一栅）。
self_test() {
	local st_root="$TREES_ROOT/gate-pure-selftest"
	local pos_tsv="$st_root/pos.tsv" neg_tsv="$st_root/neg.tsv"
	local pos_rc=0 neg_rc=0 pos_c="" neg_c=""
	local wl_rc=0 wlred_rc=0 wl_out="" wl_in="" red_out="" red_in="" red_n=""
	rm -rf "$st_root"; mkdir -p "$st_root"

	# 正例：仓库真树、真板 DTS、原样 binding ⇒ rc=0（首次记账）
	say "[self-test 1/4] 正例（未改动的板 DTS）期望 rc=0"
	GATE_PURE_WT_ROOT="$st_root/wt" GATE_PURE_WORK_ROOT="$st_root/work" GATE_PURE_TSV="$pos_tsv" \
		bash "$SELF" --tree "$TREE" --jobs "$JOBS" --keep >"$st_root/positive.log" 2>&1 || pos_rc=$?
	pos_c="$(awk -F'\t' '!/^#/ && NF>=5 {v=$3} END{print v}' "$pos_tsv" 2>/dev/null || true)"
	say "   实际 rc=$pos_rc，run C = ${pos_c:-?}（日志 $st_root/positive.log）"
	[ -n "$pos_c" ] || die_env "--self-test 拿不到正例的 run C 数（正例没记账，见 $st_root/positive.log）"

	# 反例：同一棵树，只往 gpio-keys 节点插一个未声明属性 ⇒ run C 必 +1，rc 必 1。
	# 判红方式就用门自己的 --expect：把**正例实测数**当基线钉住，坏件多一条就红
	# ⇒ 同时证明了两件事：门会红；计数是节点粒度（不是「整个 DTB 一刀切」）。
	local expect_neg=""
	expect_neg=$((pos_c + 1))
	say "[self-test 2/4] 反例（gpio-keys 加一个未声明属性）期望 run C = $pos_c + 1，rc=1"
	GATE_PURE_WT_ROOT="$st_root/wt" GATE_PURE_WORK_ROOT="$st_root/work" GATE_PURE_TSV="$neg_tsv" GATE_PURE_INJECT_BROKEN_DTS=1 \
		bash "$SELF" --tree "$TREE" --jobs "$JOBS" --keep --expect "$pos_c" \
		>"$st_root/negative.log" 2>&1 || neg_rc=$?
	neg_c="$(grep -oE '^run C.*诊断 = [0-9]+' "$st_root/negative.log" | grep -oE '[0-9]+$' || true)"
	say "   实际 rc=$neg_rc，run C = ${neg_c:-?}（日志 $st_root/negative.log）"

	# 白名单正例：真白名单 ⇒ rc=0，两栅相加必定 = 全量 run C（白名单件互不重复计入）
	say "[self-test 3/4] 白名单正例（$WL_FILE）期望 rc=0 且 白名单外+白名单内 = 全量 $pos_c"
	GATE_PURE_WT_ROOT="$st_root/wt" GATE_PURE_WORK_ROOT="$st_root/work" GATE_PURE_TSV="$st_root/wl.tsv" \
		bash "$SELF" --tree "$TREE" --jobs "$JOBS" --keep --whitelist \
		>"$st_root/whitelist.log" 2>&1 || wl_rc=$?
	wl_out="$(report_field "$st_root/whitelist.log" 白名单外诊断)"
	wl_in="$(report_field "$st_root/whitelist.log" 白名单内诊断)"
	say "   实际 rc=$wl_rc，白名单外 = ${wl_out:-?}，白名单内 = ${wl_in:-?}（日志 $st_root/whitelist.log）"

	# 白名单反例：把第一条从白名单删掉 ⇒ 那一件兜住的诊断回到白名单外（+N，N>0），
	# 拿白名单正例的「白名单外」当 --expect 就必红 ⇒ 同时证明 --expect 判的是白名单外那一栅。
	local red_wl="$st_root/whitelist-minus-one.tsv" dropped=""
	dropped="$(awk -F'\t' '!/^#/ && NF {print $1; exit}' "$WL_FILE")"
	awk -F'\t' -v d="$dropped" 'BEGIN{done=0}
		/^#/ || NF==0 {print; next}
		!done && $1==d {done=1; next}
		{print}' "$WL_FILE" >"$red_wl"
	say "[self-test 4/4] 白名单反例（删掉 $dropped）期望 白名单外 = ${wl_out:-?} + N（N>0），rc=1"
	GATE_PURE_WT_ROOT="$st_root/wt" GATE_PURE_WORK_ROOT="$st_root/work" GATE_PURE_TSV="$st_root/wlneg.tsv" GATE_PURE_WHITELIST="$red_wl" \
		bash "$SELF" --tree "$TREE" --jobs "$JOBS" --keep --whitelist --expect "${wl_out:-0}" \
		>"$st_root/whitelist-neg.log" 2>&1 || wlred_rc=$?
	red_out="$(report_field "$st_root/whitelist-neg.log" 白名单外诊断)"
	red_in="$(report_field "$st_root/whitelist-neg.log" 白名单内诊断)"
	[ -n "$red_out" ] && [ -n "$wl_out" ] && red_n=$((red_out - wl_out))
	say "   实际 rc=$wlred_rc，白名单外 = ${red_out:-?}（N = ${red_n:-?}），白名单内 = ${red_in:-?}（日志 $st_root/whitelist-neg.log）"

	# 清掉自检的 worktree/obj，日志与账本留着当证据
	git -C "$TREE" worktree remove --force "$st_root/wt/gate-pure-wt" >/dev/null 2>&1 || rm -rf "$st_root/wt/gate-pure-wt"
	git -C "$TREE" worktree prune >/dev/null 2>&1 || true
	rm -rf "$st_root/work"

	hr
	local ok=1 why=""
	[ "$pos_rc" = 0 ] || { ok=0; why="$why 正例 rc=$pos_rc"; }
	[ "$neg_rc" = 1 ] && [ -n "$neg_c" ] && [ "$neg_c" = "$expect_neg" ] \
		|| { ok=0; why="$why 注入反例 rc=$neg_rc run C=${neg_c:-?}（期望 1 / $expect_neg）"; }
	[ "$wl_rc" = 0 ] || { ok=0; why="$why 白名单正例 rc=$wl_rc"; }
	[ -n "$wl_out" ] && [ -n "$wl_in" ] && [ $((wl_out + wl_in)) = "$pos_c" ] \
		|| { ok=0; why="$why 白名单两栅 ${wl_out:-?}+${wl_in:-?} ≠ 全量 $pos_c"; }
	[ "$wlred_rc" = 1 ] || { ok=0; why="$why 白名单反例 rc=$wlred_rc（期望 1）"; }
	[ -n "$red_out" ] && [ -n "$red_in" ] && [ $((red_out + red_in)) = "$pos_c" ] \
		|| { ok=0; why="$why 白名单反例两栅 ${red_out:-?}+${red_in:-?} ≠ 全量 $pos_c"; }
	[ -n "$red_n" ] && [ "$red_n" -gt 0 ] \
		|| { ok=0; why="$why 删一条后白名单外未增（N=${red_n:-?}）"; }
	if [ "$ok" = 1 ]; then
		say "SELF-TEST PASS：正例 rc=0（run C=$pos_c），注入反例 rc=1（run C=$neg_c = $pos_c+1），"
		say "                 白名单两栅 $wl_out+$wl_in=$pos_c（rc=0），删掉一条后白名单外 $wl_out→$red_out（+$red_n）且 rc=1"
		return 0
	fi
	say "SELF-TEST FAIL：$why"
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
		--whitelist) WL=1; shift ;;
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
	[ "$WL" = 0 ] || die_env "--self-test 不接受 --whitelist（自检第 3/4 例自己带）"
	rc=0
	self_test || rc=$?
	exit "$rc"
fi

rc=0
run_gate || rc=$?
exit "$rc"
