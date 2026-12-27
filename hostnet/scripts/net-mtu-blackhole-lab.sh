#!/bin/bash
# net-mtu-blackhole-lab.sh — 在设备上搭「确定性 PMTU 黑洞」，A/B/C 三臂验 G1-39 的根治面
#
# 为什么要有（G1-39 现口径 =「已缓解未根治」）：2026-10-18 的定因只到抓包层
# （OpenSSL 3.5+ 默认 `X25519MLKEM768` ⇒ ClientHello 1423 B ⇒ 满 MSS 首段被丢 + 无 ICMP
# frag-needed ⇒ 无限重传）。之后落地的是 `wlan0 mtu 1400` 这个**规避**；
# 「内核 MTU 探测（`net.ipv4.tcp_mtu_probing=1`）能否自己从黑洞里爬出来」这条**根治路线**
# 从没在确定性条件下验过（现场黑洞不可再现：要手机热点 1500 / 上游 1400）。
#
# 本脚本把那个现场条件搬到设备的三个 netns 里复现（绝不碰真实网络）：
#
#     cl(1500) ── rt(转发内核, 出向 1400, **丢掉 ICMP frag-needed**) ── sv(1500)
#
# 三臂（同一拓扑，只改 client netns 的 sysctl 与 TLS 曲线）：
#   A  probing=0 + 默认曲线（ClientHello > 1400）  期望 hang（复现现场死锁）
#   B  probing=0 + `-groups X25519`（ClientHello 小）期望 ok  ⇒ 阴性对照：证明 A 的因是**包大小**
#   C  probing=1 + 默认曲线                        期望 ok  ⇒ 根治面成立
#
# 用法（宿主侧运行）：
#   hostnet/scripts/net-mtu-blackhole-lab.sh --self-test   # 纯离线（分类器/解析器/臂表，绝不连设备）
#   hostnet/scripts/net-mtu-blackhole-lab.sh [--run]       # 真跑（约 40 s，会建/删设备上的 mtulab-* netns）
#   hostnet/scripts/net-mtu-blackhole-lab.sh --keep        # 跑完保留 netns（排障用；默认 teardown）
#
# 产物：device/out/net-mtu-lab-<ts>/{setup.txt,arm-A.log,arm-B.log,arm-C.log,arms.tsv,lab.log}
# 退出码：0 = 三臂读数与预期一致；1 = 读数不符/实验失败；2 = 用法错；3 = 前置缺失（设备不可达等）
#
# 纪律：设备访问只经 device/scripts/device-ctl（持锁 + timeout -k）；设备脚本 POSIX sh 整文件 put 到 /tmp 再跑；
#       只建/删 `mtulab-*` 命名空间；不改真实网卡、不改 sysctl 全局项、不重启。
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
DEVICE_CTL=${DEVICE_CTL:-$ROOT/device/scripts/device-ctl}
OUTROOT=${OUTROOT:-$ROOT/device/out}
TS=$(date +%Y%m%d-%H%M%S)
OUT=${OUT:-$OUTROOT/net-mtu-lab-$TS}
KEEP=0

# ---------------------------------------------------------------- 判据助手（--self-test 也吃这套）
# ClientHello 长度：从 `openssl s_client -msg` 的
#   ">>> TLS 1.3, Handshake [length 05bc], ClientHello" 取 0x05bc（十进制输出）
ch_len() { # stdin = -msg 输出；openssl 打印的是不带 0x 的十六进制（如 "[length 05bc]"）
	local hex
	hex=$(awk '/ClientHello/ {
		for (i = 1; i <= NF; i++) {
			if ($i ~ /^\[length$/ || $i == "length") { v = $(i + 1); gsub(/[^0-9a-fA-Fx]/, "", v); print v; exit }
		}
	}')
	if [ -z "$hex" ]; then
		echo 0
		return
	fi
	case "$hex" in
	0x* | 0X*) printf '%d\n' "$hex" ;;
	*) printf '%d\n' "0x$hex" ;;
	esac
}

# verdict：rc=124（超时）⇒ hang；rc=0 且握手验证通过 ⇒ ok；其它 ⇒ fail
verdict() { # $1=rc $2=log
	if [ "$1" = 124 ]; then echo hang; return; fi
	if [ "$1" = 0 ] && grep -q 'Verify return code: 0 (ok)' "$2" 2>/dev/null; then echo ok; return; fi
	echo fail
}

expect_for() { case "$1" in A) echo hang ;; B | C) echo ok ;; *) echo '?' ;; esac; }
arm_probing() { case "$1" in A | B) echo 0 ;; C) echo 1 ;; *) echo '?' ;; esac; }

# ---------------------------------------------------------------- 设备侧 payload（POSIX sh）
write_payload() { # $1 = 输出路径
	cat >"$1" <<'EOS'
#!/bin/sh
# 设备侧（root）：确定性 PMTU 黑洞实验室（三个 netns，绝不碰真实网络）
# 拓扑：cl(1500) -- rt(转发, 出向 1400, 丢 ICMP frag-needed) -- sv(1500)
set -u
CL=mtulab-cl; RT=mtulab-rt; SV=mtulab-sv
DIR=/tmp/mtulab
CERT=$DIR/cert.pem; KEY=$DIR/key.pem

netns_run() { ns=$1; shift; ip netns exec "$ns" "$@"; }

teardown() {
	ip netns del $CL 2>/dev/null
	ip netns del $RT 2>/dev/null
	ip netns del $SV 2>/dev/null
	rm -rf $DIR
}

setup() {
	teardown
	mkdir -p $DIR
	ip netns add $CL || exit 1
	ip netns add $RT || exit 1
	ip netns add $SV || exit 1
	ip link add veth-cl type veth peer name veth-cl-r || exit 1
	ip link set veth-cl netns $CL
	ip link set veth-cl-r netns $RT
	ip link add veth-sv-r type veth peer name veth-sv || exit 1
	ip link set veth-sv-r netns $RT
	ip link set veth-sv netns $SV
	for ns in $CL $RT $SV; do netns_run $ns ip link set lo up; done
	netns_run $CL ip link set veth-cl mtu 1500 up
	netns_run $RT ip link set veth-cl-r mtu 1500 up
	netns_run $RT ip link set veth-sv-r mtu 1400 up
	# 服务端接口 **1500**（≈ 现场：上游服务器不知道热点上游只有 1400，
	# 于是它广告 MSS 1448 级别 ⇒ 客户端 ClientHello 按此分段，撞在中间的 1400 上）
	netns_run $SV ip link set veth-sv mtu 1500 up
	netns_run $CL ip addr add 10.199.1.2/24 dev veth-cl
	netns_run $RT ip addr add 10.199.1.1/24 dev veth-cl-r
	netns_run $RT ip addr add 10.199.2.1/24 dev veth-sv-r
	netns_run $SV ip addr add 10.199.2.2/24 dev veth-sv
	netns_run $CL ip route add default via 10.199.1.1
	netns_run $SV ip route add default via 10.199.2.1
	netns_run $RT sysctl -q -w net.ipv4.ip_forward=1
	# 黑洞 = 丢掉「ICMP 需要分片」（现实中热点上游就是不发这条）
	netns_run $RT nft add table ip mtulab || exit 1
	netns_run $RT nft 'add chain ip mtulab out { type filter hook output priority 0 ; }' || exit 1
	netns_run $RT nft add rule ip mtulab out icmp type 3 icmp code 4 drop || exit 1
	# ECDSA P-256：ServerHello+Certificate < 1400 B ⇒ 回程不撞黑洞，B 臂才只测「ClientHello 大小」
	openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 1 -subj /CN=mtulab \
		-addext 'subjectAltName=DNS:mtulab' \
		-keyout $KEY -out $CERT >$DIR/cert.log 2>&1 || exit 1
	# 每臂一个独立端口：openssl s_server 是**串行**服务，A 臂那条「只握手不发数据」的连接
	# 会把后面几臂堵在 backlog 里（实测 B 臂因此假 hang）
	for port in 9443 9444 9445; do
		netns_run $SV sh -c "nohup openssl s_server -accept $port -cert $CERT -key $KEY -www -quiet >$DIR/server-$port.log 2>&1 &" || exit 1
	done
	i=0
	while [ $i -lt 20 ]; do
		netns_run $CL timeout 2 bash -c '</dev/tcp/10.199.2.2/9443' >/dev/null 2>&1 && break
		i=$((i + 1)); sleep 0.3
	done
	echo "setup=ok forward=$(netns_run $RT sysctl -n net.ipv4.ip_forward) cl_mtu=$(netns_run $CL cat /sys/class/net/veth-cl/mtu) rt_egress_mtu=$(netns_run $RT cat /sys/class/net/veth-sv-r/mtu) sv_mtu=$(netns_run $SV cat /sys/class/net/veth-sv/mtu) server_ready=$i"
	# 现场条件自检：1428 B 帧（DF）必须收不到，1300 B 必须通 —— 否则黑洞没造成，后面三臂都是假的
	if netns_run $CL timeout 6 ping -M do -s 1400 -c 1 -W 4 10.199.2.2 >/dev/null 2>&1; then
		echo "sanity=leaky（1428 B 帧居然通了 ⇒ 黑洞没造成，实验无效）"
		return 1
	fi
	if netns_run $CL timeout 6 ping -M do -s 1300 -c 1 -W 4 10.199.2.2 >/dev/null 2>&1; then
		echo "sanity=blackhole（1428 B 静默丢、1300 B 通；ICMP frag-needed 不可见）"
	else
		echo "sanity=broken（1300 B 也不通 ⇒ 拓扑错）"
		return 1
	fi
}

# arm <A|B|C>
arm() {
	case "$1" in
	A) probing=0; groups=''; port=9443 ;;
	B) probing=0; groups='-groups X25519'; port=9444 ;;
	C) probing=1; groups=''; port=9445 ;;
	*) echo "arm: 未知 ${1}" >&2; return 2 ;;
	esac
	netns_run $CL sysctl -q -w net.ipv4.tcp_mtu_probing=$probing
	t0=$(date +%s)
	out=$(netns_run $CL timeout 25 openssl s_client -connect 10.199.2.2:$port -tls1_3 \
		-CAfile $CERT -servername mtulab -msg $groups </dev/null 2>&1)
	rc=$?
	t1=$(date +%s)
	printf '%s\n' "$out" >$DIR/arm-$1.log
	chh=$(printf '%s\n' "$out" | awk '/ClientHello/ {
		for (i = 1; i <= NF; i++) {
			if ($i ~ /^\[length$/ || $i == "length") { v = $(i + 1); gsub(/[^0-9a-fA-Fx]/, "", v); print v; exit }
		}
	}')
	case "$chh" in
	"") ch=0 ;;
	0x* | 0X*) ch=$((chh)) ;;
	*) ch=$((0x$chh)) ;;
	esac
	if [ "$rc" = 124 ]; then verdict=hang
	elif [ "$rc" = 0 ] && printf '%s\n' "$out" | grep -q 'Verify return code: 0 (ok)'; then verdict=ok
	else verdict=fail; fi
	dur=$((t1 - t0))
	echo "ARM=$1 probing=$probing groups=${groups:-default} port=$port ch_len=$ch rc=$rc dur=${dur}s verdict=$verdict"
}

case "${1:-}" in
setup) setup ;;
arm) arm "$2" ;;
teardown) teardown; echo "teardown=ok" ;;
*) echo "用法: sh $0 setup|arm <A|B|C>|teardown" >&2; exit 2 ;;
esac
EOS
}

usage() { sed -n '2,/^set -uo pipefail/p' "$0" | grep '^#' | sed 's/^# \{0,1\}//'; }

# ---------------------------------------------------------------- 离线自检
self_test() {
	echo "screen_teardown=N/A (host-only --self-test: 无 Linux 面板/不连设备)"
	local rc=0 tmp
	tmp=$(mktemp -d) || return 1
	trap 'rm -rf "$tmp"' RETURN

	# 1) ClientHello 长度解析（正样本 = 现场实测那一行；反样本 = 没有该行）
	printf '%s\n' '>>> TLS 1.3, Handshake [length 05bc], ClientHello' '01 00 05 b8' >"$tmp/ch.txt"
	local got
	got=$(ch_len <"$tmp/ch.txt")
	if [ "$got" = 1468 ]; then echo "  ok:   selftest 1/5 ClientHello 长度解析 = 1468"; else
		echo "  FAIL: selftest 1/5 ClientHello 长度解析 = '${got}'（期望 1468）"; rc=1
	fi
	got=$(ch_len </dev/null)
	if [ "$got" = 0 ]; then echo "  ok:   selftest 2/5 无 ClientHello 行 ⇒ 0（不伪造）"; else
		echo "  FAIL: selftest 2/5 无 ClientHello 行应得 0，实得 '$got'"; rc=1
	fi

	# 2) verdict 分类器：三态都要能出，且「rc=0 但没有 verify 行」不许判 ok（防假绿）
	printf 'Verify return code: 0 (ok)\n' >"$tmp/ok.log"
	printf 'Verify return code: 18 (self-signed certificate)\n' >"$tmp/bad.log"
	local v1 v2 v3 v4
	v1=$(verdict 124 "$tmp/ok.log")
	v2=$(verdict 0 "$tmp/ok.log")
	v3=$(verdict 1 "$tmp/bad.log")
	v4=$(verdict 0 "$tmp/bad.log")
	if [ "$v1" = hang ] && [ "$v2" = ok ] && [ "$v3" = fail ] && [ "$v4" = fail ]; then
		echo "  ok:   selftest 3/5 verdict 分类器（hang/ok/fail；无 verify 行不判 ok）"
	else
		echo "  FAIL: selftest 3/5 verdict 分类器异常（'$v1'/'$v2'/'$v3'/'$v4'）"; rc=1
	fi

	# 3) 臂表：A=hang, B/C=ok；B 是阴性对照，必须 probing=0
	if [ "$(expect_for A)" = hang ] && [ "$(expect_for B)" = ok ] && [ "$(expect_for C)" = ok ] &&
		[ "$(arm_probing B)" = 0 ] && [ "$(arm_probing C)" = 1 ]; then
		echo "  ok:   selftest 4/5 臂表（A=hang / B=ok(probing=0, 阴性对照) / C=ok(probing=1)）"
	else
		echo "  FAIL: selftest 4/5 臂表与判据不自洽"; rc=1
	fi

	# 4) payload 可装上：语法检查（设备端是 POSIX sh ⇒ dash -n）
	write_payload "$tmp/payload.sh"
	if command -v dash >/dev/null 2>&1 && dash -n "$tmp/payload.sh"; then
		echo "  ok:   selftest 5/5 payload 通过 dash -n（POSIX sh 语法）"
	else
		echo "  FAIL: selftest 5/5 payload 未过 dash -n"; rc=1
	fi
	if [ "$rc" = 0 ]; then echo "SELF-TEST PASS"; else echo "SELF-TEST FAIL"; fi
	return "$rc"
}

LOG=""
run() {
	mkdir -p "$OUT" || exit 3
	local payload=/tmp/net-mtu-blackhole-lab-device.sh
	LOG=$OUT/lab.log
	: >"$LOG"
	exec 3>&1 # 保持 stdout 给终端摘要，细节进 log
	say() { echo "$*" | tee -a "$LOG" >&3; }

	[ -x "$DEVICE_CTL" ] || { echo "缺 $DEVICE_CTL" >&2; exit 3; }
	# device-ctl 的 S_TIMEOUT 默认 10 s；本实验单臂最长 25 s ⇒ 统一放宽并让外层 timeout 更宽
	dcall() { local tmo=$1; shift; S_TIMEOUT="$tmo" timeout -k 15 $((tmo + 60)) "$DEVICE_CTL" "$@"; }
	if ! dcall 20 ssh 'echo up' >/dev/null 2>&1; then
		echo "设备不可达（$DEVICE_CTL ssh 失败）" >&2
		exit 3
	fi

	write_payload "$payload"
	dcall 20 put "$payload" /tmp/mtu-lab.sh --mode 755 >>"$LOG" 2>&1 ||
		{ echo "put payload 失败（见 $LOG）" >&2; exit 3; }

	cleanup() {
		if [ "$KEEP" = 1 ]; then
			say "── 保留 netns（--keep）：设备上现留 mtulab-{cl,rt,sv}"
		else
			dcall 60 ssh 'timeout -k 10 60 sh /tmp/mtu-lab.sh teardown' >>"$LOG" 2>&1
			say "── teardown 完成（mtulab-* 已删）"
		fi
		# 收尾统一屏态终态：清 netns/tc/iptables 后（Linux 宿主侧）熄屏并读回 drm_dpms=Off
		local _tdsh="$ROOT/device/scripts/fixture-screen-teardown.sh" _tdrc=0 _tdout
		if [ -x "$_tdsh" ]; then
			_tdout=$(bash "$_tdsh" --out "$OUT" 2>&1) || _tdrc=$?
			printf '%s\n' "$_tdout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' | tee -a "$LOG" >&3 || true
		else
			echo "screen_teardown=FAIL reason=missing-helper $_tdsh" | tee -a "$LOG" >&3
		fi
	}
	trap cleanup EXIT

	say "== setup =="
	local setup_out
	setup_out=$(dcall 150 ssh 'timeout -k 10 150 sh /tmp/mtu-lab.sh setup' 2>&1)
	echo "$setup_out" >>"$LOG"
	say "$setup_out"
	echo "$setup_out" | grep -q '^sanity=blackhole' ||
		{ say "!! 现场条件自检未通过 ⇒ 实验无效（不产出 arms.tsv）"; exit 1; }

	local a l rc v ch dur
	for a in A B C; do
		say "== arm $a（期望 $(expect_for "$a")，probing=$(arm_probing "$a")）=="
		dcall 90 ssh "timeout -k 10 90 sh /tmp/mtu-lab.sh arm $a" >"$OUT/arm-$a.raw" 2>&1
		rc=$?
		cat "$OUT/arm-$a.raw" >>"$LOG"
		grep -v '^\[lock\]' "$OUT/arm-$a.raw" >&2 2>/dev/null || true
		l=$(grep '^ARM=' "$OUT/arm-$a.raw" | tail -1)
		if [ -z "$l" ]; then say "  arm $a：没有 ARM= 行（rc=$rc）⇒ FAIL"; exit 1; fi
		v=$(printf '%s\n' "$l" | sed -n 's/.* verdict=\([a-z]*\).*/\1/p')
		ch=$(printf '%s\n' "$l" | sed -n 's/.* ch_len=\([^ ]*\).*/\1/p')
		dur=$(printf '%s\n' "$l" | sed -n 's/.* dur=\([0-9]*\)s.*/\1/p')
		printf '%s\t%s\t%s\t%s\t%s\n' "$a" "$(arm_probing "$a")" "$v" "${ch:-0}" "${dur:-0}" >>"$OUT/arms.tsv"
		say "  ch_len=$ch dur=${dur}s verdict=$v（期望 $(expect_for "$a")）"
		dcall 30 ssh "timeout -k 5 20 sh -c 'cat /tmp/mtulab/arm-$a.log'" >"$OUT/arm-$a.log" 2>/dev/null ||
			: >"$OUT/arm-$a.log"
	done

	# 判据：三臂 verdict 全对；A 的 ClientHello > 1400（> 黑洞边界）、B 的 < 600（阴性对照真小）
	local bad=0
	while IFS=$'\t' read -r a _ v ch dur; do
		[ "$v" = "$(expect_for "$a")" ] || { say "!! arm $a verdict=$v，期望 $(expect_for "$a")"; bad=1; }
		case "$a" in
		A) [ "${ch:-0}" -gt 1400 ] 2>/dev/null || { say "!! arm A ch_len=$ch 不大于 1400（黑洞边界内 ⇒ A 的 hang 不能归因于包大）"; bad=1; } ;;
		B) [ "${ch:-9999}" -lt 600 ] 2>/dev/null || { say "!! arm B ch_len=$ch 不小（阴性对照没成立）"; bad=1; } ;;
		esac
	done <"$OUT/arms.tsv"

	say "-- arms.tsv"
	sed 's/^/   /' "$OUT/arms.tsv" | tee -a "$LOG"
	if [ "$bad" = 0 ]; then say "结论：tcp_mtu_probing=1 能在黑洞下自愈（C=ok，A/B 构成因果对照）"; return 0; fi
	say "结论：读数与预期不符（见上）"
	return 1
}

while [ $# -gt 0 ]; do
	case "$1" in
	--self-test) self_test; exit $? ;;
	--run | "") ;;
	--keep) KEEP=1 ;;
	-h | --help) usage; exit 0 ;;
	*) echo "未知参数 '$1'（--help）" >&2; exit 2 ;;
	esac
	shift
done
run
