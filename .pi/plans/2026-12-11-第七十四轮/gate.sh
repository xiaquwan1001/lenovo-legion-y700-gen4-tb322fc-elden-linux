#!/usr/bin/env bash
# gate.sh — 第七十四轮（2026-12-11）逐 lane 门禁
# 用法：gate.sh --lane a|b|c|d|f | --all | --list
# 退出码：0 = 全绿；1 = 有 FAIL；2 = 用法错
# 口径：每条判据指向「产物 + 原始读数」；拿不到 = SKIP（不计 PASS，也不判 FAIL）。
# 防假绿：产物缺失/读数为空 ⇒ SKIP 或 FAIL，绝不因「文件存在」就 PASS（内容另判）。
set -uo pipefail
REPO=$(cd "$(dirname "$0")/../../.." && pwd)
cd "$REPO" || exit 2
FAIL=0; PASS=0; SKIP=0
ok()   { printf '  PASS  %s\n' "$*"; PASS=$((PASS+1)); }
bad()  { printf '  FAIL  %s\n' "$*"; FAIL=$((FAIL+1)); }
skip() { printf '  SKIP  %s\n' "$*"; SKIP=$((SKIP+1)); }

need_file() { compgen -G "$1" >/dev/null 2>&1 && ok "产物在：$1" || bad "缺产物：$1"; }
need_grep() { # $1=file $2=ERE $3=描述
	[ -f "$1" ] || { bad "缺文件 $1（判据：$3）"; return; }
	grep -Eq "$2" "$1" && ok "$3" || bad "$3（$1 未命中 /$2/）"
}
need_nogrep() {
	[ -f "$1" ] || { bad "缺文件 $1（判据：$3）"; return; }
	if grep -Eq "$2" "$1"; then bad "$3（$1 命中 /$2/）"; else ok "$3"; fi
}
latest() { ls -1t $1 2>/dev/null | head -1; }
# 本轮新 vk：registry 里 lane=s2-74 的行（取最后一条）
new_vk() { awk -F'\t' '$2=="s2-74"{v=$1} END{if(v)print v}' versions/vk-registry.tsv; }

finish() {
	printf -- '----\nPASS=%d FAIL=%d SKIP=%d\n' "$PASS" "$FAIL" "$SKIP"
	[ "$FAIL" -eq 0 ] || exit 1
	exit 0
}

# --- lane a: 7.4 打包 ----------------------------------------------------
lane_a() {
	echo "== lane a: S2 打包 =="
	local vk; vk=$(new_vk)
	if [ -z "$vk" ]; then skip "registry 里还没有 s2-74 的 vk 行（alloc 未跑）"; return; fi
	ok "registry 新行：$vk"
	local img="out/boot-elden-${vk}.img" man="out/boot-elden-${vk}.manifest"
	need_file "$img"; need_file "$man"
	[ -f "$man" ] || return
	# ramdisk 必须是含固件的 working 件（#897：slim busybox 会造出「无声卡」假阴性）
	need_nogrep "$man" 'busybox|initramfs-slim' 'manifest 的 ramdisk 不是 slim/busybox'
	need_grep  "$man" 'ramdisk_sha256(=|\s+)[0-9a-f]{8}' 'manifest 记录 ramdisk sha'
	if grep -Eq 'ramdisk_sha256(=|\s+)3282ae6c' "$man"; then
		ok "ramdisk sha = 3282ae6c…（ramdisk-vk181-working）"
	else
		bad "ramdisk sha 不是 3282ae6c…（需人工确认是哪个件）"
	fi
	# dtb 尺寸 = 7.4 树里那份（153380 B）
	if grep -qE 'dtb_packed_sha256' "$man"; then ok "manifest 记录 dtb sha"; else bad "manifest 缺 dtb_packed_sha256"; fi
	if grep -qE 'dtb_size(=|\s+)153[0-9]{3}|153(380|424)' "$man"; then ok "dtb 约 153 KB（7.4 基线）"; else
		local dsz; dsz=$(stat -c%s "$HOME/elden-cache/wt/lts-74/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb" 2>/dev/null)
		case "${dsz:-0}" in 153380|153424) ok "dtb 树侧 ${dsz} B（7.4 基线 1533xx/1534xx）" ;; *) bad "dtb 尺寸不对（树侧 ${dsz:-?}）" ;; esac
	fi
	# 打包副作用必须清掉（否则身份表判红，divergence §9）
	[ -e out/boot-elden.img ] && bad "残留 out/boot-elden.img（收尾必须删）" || ok "无 out/boot-elden.img 残留"
	[ -e out/dtbo-dummy.img ] && bad "残留 out/dtbo-dummy.img（收尾必须删）" || ok "无 out/dtbo-dummy.img 残留"
}

# --- lane b: 上机 -------------------------------------------------------
lane_b() {
	echo "== lane b: S2 上机（7.4） =="
	local rep; rep=$(latest 'reports/s2-74-device-*.md')
	if [ -z "$rep" ]; then bad "缺 reports/s2-74-device-*.md（还没有上机读数）"; return; fi
	ok "报告：$rep"
	need_grep "$rep" 'fastboot boot' '报告含零写盘上机证据'
	need_grep "$rep" '1 / 1 / 1|phoc=1|phoc 计数.*1' '判据① phoc 计数'
	need_grep "$rep" 'unsupported GPU' '判据② 无 unsupported GPU（该串出现处须写 0）'
	need_grep "$rep" 'Lenovo-Y700-Gen4|sm8750 - ' '判据③ 音卡名'
	need_grep "$rep" 'pw-play' '判据③ pw-play rc'
	need_grep "$rep" 'sync_state|pm_genpd' '判据④ pm_genpd pending'
	need_grep "$rep" 'version magic|vermagic' '附加：vermagic 拒载读数'
	need_grep "$rep" 'failed' '附加：systemctl --failed 读数'
	# 设备现态（只读）：现役 UTS 必须对得上本轮 vk
	local vk; vk=$(new_vk)
	if timeout -k 5 25 scripts/device-ctl who >/tmp/gate74-who 2>&1; then
		local uts; uts=$(awk '/内核=/{for(i=1;i<=NF;i++) if($i ~ /^内核=/) print substr($i,length("内核=")+1)}' /tmp/gate74-who)
		if [ -z "$uts" ]; then skip "device-ctl who 未给出内核行（判据：现役 UTS）"; return; fi
		ok "设备现役 UTS：$uts"
		case "$uts" in 7.4*) ok "现役内核是 7.4.x" ;; *) skip "现役不是 7.4.x（$uts）——上机可能未做/已回退" ;; esac
	else
		skip "设备不可达（device-ctl who 失败），现役 UTS 不判"
	fi
}

# --- lane c: aw88461 系列发前申请 --------------------------------------
lane_c() {
	echo "== lane c: aw88461 系列批准申请 =="
	local g; g=$(latest 'out/mail-r74/gates-*.txt')
	if [ -z "$g" ]; then bad "缺 out/mail-r74/gates-*.txt（三道门原始读数）"; else
		ok "门读数：$g"
		need_nogrep "$g" '(^|[^A-Z])FAIL' '三道门无 FAIL 行'
		need_grep "$g" 'G[1-8]' '门读数含 G1–G8 逐条'
	fi
	need_file 'out/mail-r74/approval-summary.md'
	if [ -f out/mail-r74/approval-summary.md ]; then
		need_grep out/mail-r74/approval-summary.md '\[PATCH (0[0-9]|10)/10\]' '摘要含逐枚 Subject'
		need_grep out/mail-r74/approval-summary.md '指纹|fingerprint' '摘要含内容指纹'
	fi
	# 零外发：本目录没有 SENT 记录，且当日 send-log 无该系列
	if compgen -G 'patches/upstream/aw88461-followup-20261210/SENT-series*' >/dev/null; then
		bad "出现 SENT-series 记录（未获批准不得外发）"
	else ok "零外发（无 SENT-series 记录）"; fi
	if grep -q 'aw88461-followup' versions/send-log.tsv 2>/dev/null; then
		bad "send-log 已有 aw88461-followup 行（未获批准不得外发）"
	else ok "send-log 无 aw88461-followup 行"; fi
	# 批准台账：必须有 pending 行（--request 已跑）
	if awk -F'\t' '$1=="aw88461-followup-20261210" && $2=="pending"{f=1} END{exit !f}' versions/send-approvals.tsv 2>/dev/null; then
		ok "批准台账 = pending（等用户一句批准）"
	else
		skip "批准台账无 pending 行（--request 未跑或已 approved）"
	fi
}

# --- lane d: iris 语义静态核查 + framemd5 备料 ---------------------------
lane_d() {
	echo "== lane d: iris 静态核查 =="
	local rep; rep=$(latest 'reports/iris-static-s274-*.md')
	if [ -z "$rep" ]; then bad "缺 reports/iris-static-s274-*.md"; return; fi
	ok "报告：$rep"
	# 三问各有「命令 + 读数」：上游改动 / 我们独有符号 / framemd5 备料
	need_grep "$rep" 'v7\.3\.6-base\.\.v7\.4-base|git log' '报告含上游 iris 改动提交清单命令'
	need_grep "$rep" 'formats\[\]' '报告点明 formats[] 去索引主题'
	need_grep "$rep" 'ubwc' '报告点明 ubwc 门控主题'
	need_grep "$rep" '独有|已被覆盖|已覆盖' '报告给出「独有/已覆盖」分类判定'
	need_grep "$rep" 'framemd5' '报告含 framemd5 判据'
	need_file 'out/iris-r74/framemd5-procedure.sh'
	if [ -f out/iris-r74/framemd5-procedure.sh ]; then
		grep -q 'h264_v4l2m2m' out/iris-r74/framemd5-procedure.sh && ok '备料含硬解命令' || bad '备料缺硬解命令（h264_v4l2m2m）'
		grep -qE -- '-c:v h264[^_]' out/iris-r74/framemd5-procedure.sh && ok '备料含软解命令' || bad '备料缺软解命令'
		if compgen -G 'out/iris-r74/*.md5' >/dev/null; then skip '备料目录已有 md5 结果（可能已执行，交 L0 核）'; else ok '备料未执行（无 md5 产物）'; fi
	fi
}

# --- lane f: iris / 相机复验 -------------------------------------------
lane_f() {
	echo "== lane f: iris framemd5 + 相机抽检 =="
	local rep; rep=$(latest 'reports/iris-framemd5-s274-*.md')
	if [ -z "$rep" ]; then bad "缺 reports/iris-framemd5-s274-*.md"; return; fi
	ok "报告：$rep"
	need_grep "$rep" '90/90|90 */ *90' 'framemd5 90/90 计数'
	need_grep "$rep" '一致|MATCH|相同' 'framemd5 与软解一致'
	local cam; cam=$(latest 'reports/camera-s274-*.md')
	if [ -z "$cam" ]; then skip "缺 reports/camera-s274-*.md（相机抽检未做）"; else
		ok "相机报告：$cam"
		need_grep "$cam" 'gc08a8|s5kjns' '相机抽检覆盖本轮改签名的传感器'
		need_grep "$cam" '出图|帧|frame' '相机抽检有出图读数'
	fi
}

case "${1:-}" in
--list) echo "a b c d f" ;;
--lane) case "${2:-}" in
	a) lane_a ;; b) lane_b ;; c) lane_c ;; d) lane_d ;; f) lane_f ;;
	*) echo "未知 lane: ${2:-}"; exit 2 ;; esac; finish ;;
--all)
	lane_a; lane_b; lane_c; lane_d; lane_f; finish ;;
*) sed -n '2,7p' "$0"; exit 2 ;;
esac
