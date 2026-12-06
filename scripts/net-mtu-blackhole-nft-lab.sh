#!/bin/bash
# net-mtu-blackhole-nft-lab.sh — 宿主侧确定性 PMTU 黑洞实验室（G1-39 r36）
#
# 为什么要有：G1-39 的现场 = 手机热点广播 MTU 1500、其上行实际 1400、且丢掉 ICMP
# frag-needed。2026-12-06 的设备侧装置（scripts/net-mtu-blackhole-lab.sh）只测了
# 「客户端首个 ClientHello 撞黑洞」这一面。本轮要回答的是**内核这一层到底怎么走**，
# 因此把黑洞做成「与接口 MTU 解耦、可切换方向」的 nft 规则，并分两个剖面：
#
#   剖面 U（上行黑洞，= 现场的手机热点上行）：
#       只丢 client→server 方向 >1400 B 的帧
#   剖面 S（对称黑洞，= 上下行都只有 1400）：
#       两个方向都丢 >1400 B 的帧
#
# 剖面 S 是本轮新增的判据面：TLS1.3 + 后量子混合曲线时**服务端首个飞行也有 1856 B**
# （ML-KEM 密文 1088 B 在 ServerHello 里），所以「客户端探测」只治了上行那一半。
#
# 拓扑（三 netns，全部接口 1500；绝不碰宿主真实网卡）：
#     cl(10.199.1.2) -- rt(ip_forward=1, nft length>1400 drop) -- sv(10.199.2.2)
#
# 用法（需 root；本机用 rootless podman 跑，见 reports/g1-39-pmtu-rootcause-r36-20261206.md）：
#   sudo scripts/net-mtu-blackhole-nft-lab.sh --run [--runs N] [--timeout S] [--keep]
#   sudo scripts/net-mtu-blackhole-nft-lab.sh --setup | --teardown    # 手工排障
#   scripts/net-mtu-blackhole-nft-lab.sh --self-test                  # 离线，不需 root
#
# 产物：out/net-mtu-nft-lab-<ts>/{setup.txt,runs.tsv,arms.tsv,arm-*.log,clean.tsv,lab.log}
# 退出码：0 全部读数与预期一致 / 1 读数不符 / 2 用法错 / 3 前置缺失（非 root、缺 nft）
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
TS=$(date +%Y%m%d-%H%M%S)
OUT=${OUT:-$ROOT/out/net-mtu-nft-lab-$TS}
RUNS=${RUNS:-10}
ARM_TIMEOUT=${ARM_TIMEOUT:-12}
KEEP=0
CL=mtunft-cl
RT=mtunft-rt
SV=mtunft-sv
DIR=/tmp/mtunft
CERT=$DIR/cert.pem
KEY=$DIR/key.pem

# ---------------------------------------------------------------- netns 助手
# 进 netns：优先 nsenter（不重挂 /sys；rootless podman 的 userns 里 /sys 挂不上，
# `ip netns exec` 会直接失败），退回 `ip netns exec`。
NSENTER=0
command -v nsenter >/dev/null 2>&1 && NSENTER=1
nrun() {
	local ns=$1
	shift
	if [ "$NSENTER" = 1 ]; then nsenter --net=/run/netns/"$ns" "$@"; else ip netns exec "$ns" "$@"; fi
}
mtu_of() { nrun "$1" ip -o link show dev "$2" | sed -n 's/.* mtu \([0-9]*\).*/\1/p'; }
say() { printf '%s\n' "$*" | tee -a "$LOG"; }

# ---------------------------------------------------------------- 判据助手（--self-test 也用）
ch_len() { # stdin = `openssl s_client -msg` 输出；取 ClientHello 的 [length XXXX]
	awk '/ClientHello/ {
		for (i = 1; i <= NF; i++) {
			if ($i ~ /^\[length$/ || $i == "length") { v = $(i + 1); gsub(/[^0-9a-fA-Fx]/, "", v); print v; exit }
		}
	}' | head -1
}
hex2dec() {
	case "${1:-}" in
	"") echo 0 ;;
	0x* | 0X*) printf '%d\n' "$1" ;;
	*) printf '%d\n' "0x$1" ;;
	esac
}
verdict() { # $1=rc $2=log —— rc=0 但没有 verify 行不算 ok（防假绿）
	if [ "$1" = 124 ]; then echo hang; return; fi
	if [ "$1" = 0 ] && grep -q 'Verify return code: 0 (ok)' "$2" 2>/dev/null; then echo ok; return; fi
	echo fail
}
# 臂表：arm|剖面|客户端 probing|客户端 groups|服务端 probing|端口|期望
ARM_TABLE='U-A|U|0||0|9443|hang
U-B|U|1||0|9444|ok
U-C|U|2||0|9445|ok
U-D|U|0|X25519|0|9446|ok
S-A|S|0||0|9447|hang
S-B|S|1||0|9448|hang
S-C|S|2||0|9449|hang
S-D|S|0|X25519|0|9450|ok
S-E|S|2||2|9451|ok'
arm_field() { # $1=arm $2=field#(1..7)
	printf '%s\n' "$ARM_TABLE" | awk -F'|' -v a="$1" -v f="$2" '$1==a{print $f}'
}
expect_for() { arm_field "$1" 7; }
# mode 语义（Documentation/networking/ip-sysctl.rst: 0 关 / 1 默认关、检测到黑洞后开 / 2 始终开）
mode_note() { case "$1" in 0) echo disabled ;; 1) echo on-blackhole ;; 2) echo always ;; *) echo '?' ;; esac; }

# ---------------------------------------------------------------- 拓扑
teardown() {
	ip netns del "$CL" 2>/dev/null
	ip netns del "$RT" 2>/dev/null
	ip netns del "$SV" 2>/dev/null
	rm -rf "$DIR"
}

# blackhole_on <U|S>
blackhole_on() {
	local prof=${1:-U} src=''
	[ "$prof" = U ] && src='ip saddr 10.199.1.2 '
	nrun "$RT" nft flush ruleset 2>/dev/null
	nrun "$RT" nft add table ip mtunft || return 1
	nrun "$RT" nft 'add chain ip mtunft bh { type filter hook forward priority 0 ; }' || return 1
	# 黑洞本体：静默丢弃 >1400 B 的帧（不生成 ICMP frag-needed）
	nrun "$RT" nft add rule ip mtunft bh ${src}meta length gt 1400 counter drop || return 1
	# 双保险：内核即便想回 ICMP frag-needed 也吞掉（现场就是被上游吞掉）
	nrun "$RT" nft add rule ip mtunft bh icmp type 3 icmp code 4 drop || return 1
}
blackhole_off() { nrun "$RT" nft flush ruleset 2>/dev/null; return 0; }

setup() {
	teardown
	mkdir -p "$DIR" || return 1
	ip netns add $CL && ip netns add $RT && ip netns add $SV || return 1
	ip link add veth-cl type veth peer name veth-cl-r || return 1
	ip link add veth-sv-r type veth peer name veth-sv || return 1
	ip link set veth-cl netns $CL
	ip link set veth-cl-r netns $RT
	ip link set veth-sv-r netns $RT
	ip link set veth-sv netns $SV
	local ns
	for ns in $CL $RT $SV; do nrun $ns ip link set lo up; done
	# 全部接口 1500：黑洞只由 nft 规则造成（与接口 MTU 解耦 ⇒ 不会自动生 ICMP）
	nrun $CL ip link set veth-cl mtu 1500 up
	nrun $RT ip link set veth-cl-r mtu 1500 up
	nrun $RT ip link set veth-sv-r mtu 1500 up
	nrun $SV ip link set veth-sv mtu 1500 up
	nrun $CL ip addr add 10.199.1.2/24 dev veth-cl
	nrun $RT ip addr add 10.199.1.1/24 dev veth-cl-r
	nrun $RT ip addr add 10.199.2.1/24 dev veth-sv-r
	nrun $SV ip addr add 10.199.2.2/24 dev veth-sv
	nrun $CL ip route add default via 10.199.1.1
	nrun $SV ip route add default via 10.199.2.1
	nrun $RT sysctl -q -w net.ipv4.ip_forward=1
	# 关掉 TSO/GSO/GRO：否则 nft 的 forward 钩子看到的是 **GSO 聚合 skb**（如 1475 B），
	# 会把「本该分成 1448+27 两帧、只丢首帧」的情况整包丢掉 —— 那是装置引入的第二个变量。
	# 关掉后钩子看到的就是线上帧，丢的正好是 >1400 的那些。
	local spec ns2 if2
	for spec in "$CL:veth-cl" "$RT:veth-cl-r" "$RT:veth-sv-r" "$SV:veth-sv"; do
		ns2=${spec%%:*}
		if2=${spec##*:}
		nrun "$ns2" ethtool -K "$if2" tso off gso off gro off >/dev/null 2>&1 ||
			say "   !! ethtool -K $ns2:$if2 失败（缺 ethtool？GSO 聚合会重新引入误差）"
	done
	blackhole_on U || return 1
	# 服务端与客户端都用 OpenSSL 3.5：默认曲线组 = X25519MLKEM768 ⇒ 现场同款
	# （ECDSA P-256 自签证书，证书链小，不额外放大回程）
	openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 1 \
		-subj /CN=mtunft -addext 'subjectAltName=DNS:mtunft' \
		-keyout "$KEY" -out "$CERT" >"$DIR/cert.log" 2>&1 || return 1
	local port
	for port in $(printf '%s\n' "$ARM_TABLE" | awk -F'|' '{print $6}' | sort -u); do
		nrun $SV sh -c "nohup openssl s_server -accept $port -cert $CERT -key $KEY -www -quiet >$DIR/server-$port.log 2>&1 &" || return 1
	done
	local i=0
	while [ $i -lt 30 ]; do
		nrun $CL timeout 2 bash -c '</dev/tcp/10.199.2.2/9443' >/dev/null 2>&1 && break
		i=$((i + 1))
		sleep 0.2
	done
	# --- 现场条件自检：1428 B(DF) 必须静默丢、1300 B 必须通
	# （rc≠0 不等于 leaky：只有 ping 真通才判 leaky —— 首版这里写反过）
	local big=dropped small=broken
	nrun $CL timeout 4 ping -M do -s 1400 -c 1 -W 3 10.199.2.2 >/dev/null 2>&1 && big=leaky
	nrun $CL timeout 4 ping -M do -s 1300 -c 1 -W 3 10.199.2.2 >/dev/null 2>&1 && small=ok
	say "setup=ok forward=$(nrun $RT sysctl -n net.ipv4.ip_forward) cl_mtu=$(mtu_of $CL veth-cl) rt_cl_mtu=$(mtu_of $RT veth-cl-r) rt_sv_mtu=$(mtu_of $RT veth-sv-r) sv_mtu=$(mtu_of $SV veth-sv) server_ready=$i nsenter=$NSENTER"
	if [ "$big" = leaky ] || [ "$small" != ok ]; then
		say "sanity=FAIL（1428B=$big 期望 dropped；1300B=$small 期望 ok ⇒ 黑洞没造成/拓扑错，后面读数全无效）"
		return 1
	fi
	say "sanity=blackhole（1428 B 静默丢、1300 B 通；nft length>1400 drop、不生成 ICMP）"
}

# ---------------------------------------------------------------- 单臂单次
# arm_once <arm> -> 打印 "rc dur_ms ch_len verdict"
arm_once() {
	local a=$1 prof cp cg sp port logf
	prof=$(arm_field "$a" 2)
	cp=$(arm_field "$a" 3)
	cg=$(arm_field "$a" 4)
	sp=$(arm_field "$a" 5)
	port=$(arm_field "$a" 6)
	[ -n "$cg" ] && cg="-groups $cg"
	logf=$OUT/arm-$a.log
	nrun $CL sysctl -q -w net.ipv4.tcp_mtu_probing=$cp
	nrun $SV sysctl -q -w net.ipv4.tcp_mtu_probing=$sp
	# 清 conn 级缓存（route metrics 会把上一次的 mss/ssthresh 带进新连接）
	nrun $CL ip route flush cache 2>/dev/null
	nrun $SV ip route flush cache 2>/dev/null
	local t0 t1 rc ch v
	t0=$(date +%s%3N)
	nrun $CL timeout "$ARM_TIMEOUT" openssl s_client -connect 10.199.2.2:$port -tls1_3 \
		-CAfile "$CERT" -servername mtunft -msg $cg </dev/null >"$logf" 2>&1
	rc=$?
	t1=$(date +%s%3N)
	ch=$(hex2dec "$(ch_len <"$logf")")
	v=$(verdict "$rc" "$logf")
	printf '%s %s %s %s\n' "$rc" "$((t1 - t0))" "$ch" "$v"
}

# ---------------------------------------------------------------- 干净路径代价（arm E）
# 打印 "probing mss ms"：MSS 取自传输中的 `ss -tin`（比抓包可靠 —— veth 上 TSO/GSO 会
# 把首段显示成 5120 B 的聚合包，按 pcap 判「首段大小」会读错，这是本装置踩过的一脚）。
clean_cost() {
	local probing=$1 port=9442
	nrun $SV sh -c "nohup nc -l -p $port >/dev/null 2>&1 &" 2>/dev/null
	sleep 0.5
	nrun $CL sysctl -q -w net.ipv4.tcp_mtu_probing="$probing"
	nrun $CL ip route flush cache 2>/dev/null
	local t0 t1 mss pid
	t0=$(date +%s%3N)
	nrun $CL timeout 20 sh -c "dd if=/dev/zero bs=1M count=4 2>/dev/null | nc -N 10.199.2.2 $port" >/dev/null 2>&1 &
	pid=$!
	sleep 0.25
	mss=$(nrun $CL ss -tin dst 10.199.2.2 2>/dev/null |
		sed -n 's/.*[[:space:]]mss:\([0-9]*\).*/\1/p' | sort -n | tail -1)
	wait $pid 2>/dev/null
	t1=$(date +%s%3N)
	printf '%s %s %s\n' "$probing" "${mss:-?}" "$((t1 - t0))"
}

# ---------------------------------------------------------------- 离线自检
self_test() {
	local rc=0 tmp
	tmp=$(mktemp -d) || return 1
	trap 'rm -rf "$tmp"' RETURN
	printf '%s\n' '>>> TLS 1.3, Handshake [length 05bc], ClientHello' '01 00 05 b8' >"$tmp/ch.txt"
	if [ "$(hex2dec "$(ch_len <"$tmp/ch.txt")")" = 1468 ]; then echo "  ok:   selftest 1/6 ClientHello 解析 = 1468"; else
		echo "  FAIL: selftest 1/6"
		rc=1
	fi
	if [ "$(hex2dec "$(ch_len </dev/null)")" = 0 ]; then echo "  ok:   selftest 2/6 无 ClientHello 行 ⇒ 0（不伪造）"; else
		echo "  FAIL: selftest 2/6"
		rc=1
	fi
	printf 'Verify return code: 0 (ok)\n' >"$tmp/ok.log"
	printf 'Verify return code: 18 (self-signed certificate)\n' >"$tmp/bad.log"
	if [ "$(verdict 124 "$tmp/ok.log")" = hang ] && [ "$(verdict 0 "$tmp/ok.log")" = ok ] &&
		[ "$(verdict 1 "$tmp/bad.log")" = fail ] && [ "$(verdict 0 "$tmp/bad.log")" = fail ]; then
		echo "  ok:   selftest 3/6 verdict 三态（无 verify 行不判 ok）"
	else
		echo "  FAIL: selftest 3/6"
		rc=1
	fi
	if [ "$(printf '%s\n' "$ARM_TABLE" | wc -l)" = 9 ] &&
		[ "$(expect_for U-A)" = hang ] && [ "$(expect_for U-B)" = ok ] && [ "$(expect_for U-C)" = ok ] &&
		[ "$(expect_for U-D)" = ok ] && [ "$(expect_for S-A)" = hang ] && [ "$(expect_for S-B)" = hang ] &&
		[ "$(expect_for S-C)" = hang ] && [ "$(expect_for S-D)" = ok ] && [ "$(expect_for S-E)" = ok ]; then
		echo "  ok:   selftest 4/6 臂表 9 行（U=上行黑洞 / S=对称黑洞）"
	else
		echo "  FAIL: selftest 4/6 臂表"
		rc=1
	fi
	if [ -z "$(printf '%s\n' "$ARM_TABLE" | awk -F'|' '{print $6}' | sort | uniq -d)" ]; then
		echo "  ok:   selftest 5/6 端口不重复（s_server 串行，共用端口会假 hang）"
	else
		echo "  FAIL: selftest 5/6 端口重复"
		rc=1
	fi
	if bash -n "$0"; then echo "  ok:   selftest 6/6 bash -n 语法"; else
		echo "  FAIL: selftest 6/6"
		rc=1
	fi
	[ "$rc" = 0 ] && echo "SELF-TEST PASS" || echo "SELF-TEST FAIL"
	return "$rc"
}

# ---------------------------------------------------------------- 跑整套
run_all() {
	[ "$(id -u)" = 0 ] || { echo "需要 root（netns）" >&2; exit 3; }
	command -v nft >/dev/null || { echo "缺 nft" >&2; exit 3; }
	mkdir -p "$OUT" || exit 3
	LOG=$OUT/lab.log
	: >"$LOG"
	say "== host=$(uname -r) openssl=$(openssl version | awk '{print $2}') runs=$RUNS arm_timeout=${ARM_TIMEOUT}s out=$OUT =="
	say "== init ns sysctl: tcp_mtu_probing=$(sysctl -n net.ipv4.tcp_mtu_probing) ip_no_pmtu_disc=$(sysctl -n net.ipv4.ip_no_pmtu_disc) tcp_base_mss=$(sysctl -n net.ipv4.tcp_base_mss) tcp_mtu_probe_floor=$(sysctl -n net.ipv4.tcp_mtu_probe_floor) =="
	trap 'teardown_cb' EXIT
	setup || { say "setup 失败"; exit 1; }
	nrun "$RT" nft -a list ruleset >"$OUT/setup.txt" 2>&1

	: >"$OUT/runs.tsv"
	printf 'arm\tprofile\tcl_probing\tsv_probing\tgroups\tport\trun\trc\tdur_ms\tch_len\tverdict\texpect\n' >>"$OUT/runs.tsv"
	: >"$OUT/arms.tsv"
	printf 'arm\tprofile\tcl_probing\tsv_probing\tch_len\tmatch\n' >>"$OUT/arms.tsv"

	local a prof cp sp port exp r rc dur ch v ok
	for a in $(printf '%s\n' "$ARM_TABLE" | awk -F'|' '{print $1}'); do
		prof=$(arm_field "$a" 2)
		cp=$(arm_field "$a" 3)
		sp=$(arm_field "$a" 5)
		port=$(arm_field "$a" 6)
		exp=$(arm_field "$a" 7)
		say ""
		say "== arm $a 剖面=$prof cl_probing=$cp($(mode_note "$cp")) sv_probing=$sp port=$port 期望=$exp =="
		# 剖面切换：U = 只丢上行；S = 双向都丢
		blackhole_on "$prof" || { say "   !! 设黑洞失败"; exit 1; }
		nrun "$CL" ip route flush cache 2>/dev/null
		nrun "$SV" ip route flush cache 2>/dev/null
		ok=0
		ch=0
		for r in $(seq 1 "$RUNS"); do
			read -r rc dur ch v <<<"$(arm_once "$a")"
			printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
				"$a" "$prof" "$cp" "$sp" "$(arm_field "$a" 4)" "$port" "$r" "$rc" "$dur" "$ch" "$v" "$exp" >>"$OUT/runs.tsv"
			[ "$v" = "$exp" ] && ok=$((ok + 1))
			say "   run=$r rc=$rc dur=${dur}ms ch_len=$ch verdict=$v"
			sleep 0.4
		done
		printf '%s\t%s\t%s\t%s\t%s\t%s/%s\n' "$a" "$prof" "$cp" "$sp" "$ch" "$ok" "$RUNS" >>"$OUT/arms.tsv"
		say "   -> arm $a: 与期望一致 $ok/$RUNS"
	done

	# ---- arm E：干净路径代价（撤黑洞规则）
	blackhole_off
	say ""
	say "== arm E（干净路径，黑洞规则已撤）：mode 0 vs 2 的首个数据段 / 4 MiB 传输耗时 =="
	printf 'cl_probing\tss_mss_bytes\tms_4MiB\n' >"$OUT/clean.tsv"
	local pp line
	for pp in 0 2; do
		line=$(clean_cost "$pp")
		printf '%s\n' "$line" | tr ' ' '\t' >>"$OUT/clean.tsv"
		say "   clean cl_probing=$pp ss_mss=$(printf '%s\n' "$line" | cut -d' ' -f2) ms_4MiB=$(printf '%s\n' "$line" | cut -d' ' -f3)"
	done
	say ""
	say "-- arms.tsv"
	sed 's/^/   /' "$OUT/arms.tsv" | tee -a "$LOG"
	local bad=0
	while IFS=$'\t' read -r a _p _c _s _ch match; do
		[ "$a" = arm ] && continue
		[ "${match%%/*}" = "${match##*/}" ] || { say "!! arm $a 只有 $match 与期望一致"; bad=1; }
	done <"$OUT/arms.tsv"
	say ""
	if [ "$bad" = 0 ]; then
		say "结论：九臂读数全部与预期一致（详见 arms.tsv / runs.tsv）"
		return 0
	fi
	say "结论：有臂读数与预期不符（见上）"
	return 1
}

teardown_cb() {
	teardown
	say "── teardown 完成（$CL/$RT/$SV 已删、$DIR 已删）"
	say "── 复核 ip netns list => [$(ip netns list | tr '\n' ' ')]"
	say "── 复核 nft list ruleset 行数 => $(nft list ruleset 2>/dev/null | wc -l)"
	say "── 复核 sysctl tcp_mtu_probing => $(sysctl -n net.ipv4.tcp_mtu_probing)"
}

case "${1:-}" in
--self-test) self_test; exit $? ;;
--setup)
	[ "$(id -u)" = 0 ] || exit 3
	LOG=/dev/null
	mkdir -p "$DIR"
	setup && echo "setup ok（--teardown 清理）"
	exit $? ;;
--teardown)
	[ "$(id -u)" = 0 ] || exit 3
	teardown && echo "teardown ok"
	exit 0 ;;
--run) shift ;;
-h | --help) sed -n '2,/^set -uo pipefail/p' "$0" | grep '^#' | sed 's/^# \{0,1\}//'; exit 0 ;;
"") ;;
*) echo "未知参数 '$1'（--help）" >&2; exit 2 ;;
esac
while [ $# -gt 0 ]; do
	case "$1" in
	--runs) RUNS=$2; shift 2 ;;
	--timeout) ARM_TIMEOUT=$2; shift 2 ;;
	--keep) KEEP=1; shift ;;
	*) shift ;;
	esac
done
run_all
