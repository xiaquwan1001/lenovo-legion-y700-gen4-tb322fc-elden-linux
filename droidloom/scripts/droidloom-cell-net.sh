#!/bin/bash
# droidloom-cell-net.sh — droidloom cell「出网」保持件（主机侧出件；设备上跑一次 apply，unit 负责跨重启）
#
# 机制一句话：boot 期**有界等** cell adb 端点就绪 + **裸 IP** 探针 2/2 绿，顺带确保 cell 内
# "Droidloom" 网络处于已连状态；之后才建（可选）DNS 旁路，最后跑三连 `check` 当收尾判据。
#
# ★等待 / 建表 / 判据为什么是三步而不是一步（2026-12-03 18:2x 三次修，见报告 §12）：
#   apply 的前置只 gate **两条不依赖 DNS** 的探针（ICMP + TCP/53 → 202.38.64.18）。第三条
#   captive 探针（wifi.vivo.com.cn:80）要走 DNS，而 cell 的 netd resolver 列表首项是不可达的
#   223.5.5.5（`dumpsys connectivity` 原文 `DnsAddresses: [223.5.5.5, 202.38.64.18, 1.1.1.1,
#   8.8.8.8]` = droidloom DhcpResponder 的问题），所以它时红时绿。拿它当 gate 就是**循环
#   依赖**：DNS 不绿 ⇒ 不建 DNS 旁路 ⇒ DNS 永远不绿。实测旁路有效（建 `dnat → 202.38.64.18`
#   后探针 3/3 绿），故 unit 显式启用它；收尾 check 的红**不算 apply 失败**（rc=0）。
#
# ★为什么不无条件建 DNS 重定向（2026-12-03 17:5x 真机实测，见报告 §11）：
#   cell 的 netd 自己会跳过不通的 resolver，而 boot 期宿主 `resolvectl` 还没有
#   `Current DNS Server`，把 cell 的 udp/tcp 53 dnat 到单个「看起来有」的宿主 resolver（那轮
#   是 223.5.5.5 = 本网封校外 DNS，PITFALLS #831）⇒ cell 失去全部退路：探针 3/3 → 1/3、
#   域名解析全断。删表后立刻回 3/3 绿 ⇒ 该表只在**目标是已验证可达**时才建（TCP/53 连上 +
#   拿到一次 DNS 应答）；没有任何可信候选 ⇒ [skip] 不建表（rc=0）。规则落在**独立表**
#   `ip dl_dns_redirect`（绝不写进 `droidloom_u1001*`：那两张表由 droidloom-supervisor 拥有，
#   cell stop 时整表删除）。unit 里那行 `Environment=DL_DNS_REDIRECT=1` 是**显式启用**，不是默认。
#
# 为什么是「保持」而不是「修复」：cell 出网本身已通（2026-12-03 实测裸 IP ICMP / TCP/53 /
#   captive 端点 TCP/80 探针 3/3）——未知的是它能否跨重启/跨 wlan0 重连保持。本件就是那条
#   保持链。判据纠错与实测输出见 droidloom/archive/20261219-reports-old/droidloom-cell-net-persist-20261203.md。
#
# 用法（宿主 = 平板 eleden，root）：
#   droidloom/scripts/droidloom-cell-net.sh            # 默认 = check（三连判据，只读）
#   droidloom/scripts/droidloom-cell-net.sh apply      # 幂等：有界等 cell adb + **裸 IP** 探针 → 建表/复位 → 收尾 check
#   droidloom/scripts/droidloom-cell-net.sh check      # ① 默认路由（main + table wlan0）② 出网探针 ③ adb device
#   droidloom/scripts/droidloom-cell-net.sh revert     # 删独立 nft 表（没建也幂等）；cell 侧无写入
#   droidloom/scripts/droidloom-cell-net.sh --selftest # 离线自检（假 adb/nft/探测夹具，不碰设备；自带 hermetic 隔离，不吃 DL_* 环境）
#   DL_SELFTEST_FULL=1 …--selftest           # 额外跑「adb = sleep 200 + 预算 300s」的保真尺度负例（~5 min）
#
# check 的两个正确用法（cell 的 10.177.0.2:5555 只在平板自己的网络里可达）：
#   ① 在平板上跑：ssh root@192.168.7.1 /usr/local/sbin/droidloom-cell-net.sh check
#   ② 在宿主跑、把 adb/nft 指到 ssh 包装器：DL_ADB=/tmp/adb-elden DL_NFT=/tmp/nft-elden …check
#   （宿主上裸跑必然 `[FAIL] 前置：10.177.0.2:5555 不在 adb devices`——诚实 FAIL，脚本会打印这两条用法）
#
# 输出约定（2026-12-03 重 boot FAIL 的根因）：**诊断一律 stderr，只有最终取值走 stdout**。
#   取值函数（detect_resolver）的 stdout 只允许一个 IPv4；`$()` 抓取值时因此不会被 `[warn] …` 污染。
#
# 安装（父代理设备窗；设备上没有仓库检出，脚本落 /usr/local/sbin —— 与 device/archive/2026-12-25-rootfs-legacy/elden-adsp.service
#   的 /usr/local/sbin/elden-start-adsp 同口径）：
#   device/scripts/device-ctl put droidloom/scripts/droidloom-cell-net.sh /usr/local/sbin/droidloom-cell-net.sh --mode 755
#   device/scripts/device-ctl put droidloom/scripts/systemd/droidloom-cell-net.service \
#       /etc/systemd/system/droidloom-cell-net.service --mode 644 --owner root:root
#   ssh root@192.168.7.1 'systemctl daemon-reload && systemctl enable --now droidloom-cell-net.service'
#
# 回退（一条命令 + 一条清理）：
#   systemctl disable --now droidloom-cell-net.service && rm -f /etc/systemd/system/droidloom-cell-net.service \
#     && systemctl daemon-reload            # ExecStop 顺手删 nft 表（默认没建则是空操作）
#
# 环境覆盖（也用于 --selftest 夹具）：DL_SERIAL DL_IFACE DL_CELL_IP DL_SSID DL_SECURITY
#   DL_ADB DL_NFT DL_RESOLVECTL DL_RESOLV_CONF DL_RESOLVER DL_ADB_USER
#   DL_WAIT_EGRESS DL_EGRESS_POLL DL_CONNECT_TRIES DL_CONNECT_WAIT
#   DL_DNS_REDIRECT DL_WAIT_RESOLVER DL_RESOLVER_POLL DL_TCP53_PROBE DL_DNS_ANSWER_PROBE
#   DL_STATE_FILE DL_CELL_HOST_MARKER DL_HOST_UPLINK DL_IP_SHOW
#   DL_ADB_TIMEOUT DL_NFT_TIMEOUT DL_CMD_TIMEOUT（每次外部调用的 timeout 上限，见下）
#
# 硬边界：本脚本对设备（cell / 宿主内核）只做三件事——有界等 cell adb + 出网探针、`cmd wifi
#   connect-network` 重新启用**已存在**的 "Droidloom" 网络、以及（仅 DL_DNS_REDIRECT=1 时）
#   加/删自己那张 nft 表。不改 /etc、不装包、不重启。
set -uo pipefail

TABLE=dl_dns_redirect
TAG='dl-cell-net v1'

IFACE=${DL_IFACE:-dlh1001}
CELL_IP=${DL_CELL_IP:-10.177.0.2}
SERIAL=${DL_SERIAL:-10.177.0.2:5555}
SSID=${DL_SSID:-Droidloom}
SECURITY=${DL_SECURITY:-open}
ADB=${DL_ADB:-adb}
NFT=${DL_NFT:-nft}
RESOLVECTL=${DL_RESOLVECTL:-resolvectl}
RESOLV_CONF=${DL_RESOLV_CONF:-/etc/resolv.conf}
# droidloom 的 adb key 属于 user 1001（~xuqianhui1001/.android/adbkey 投进 cell）；
# root 自己起 adb server 会用 /root/.android 的 key ⇒ unauthorized。故 root 下经 runuser 转成该用户。
ADB_USER=${DL_ADB_USER-xuqianhui1001}
# boot 期「cell adb 就绪 + 裸 IP 探针 2/2」的有界等待预算。超时 ⇒ [skip] + rc=0（unit 保持 active，
# 判据归 check），绝不把 unit 弄红（2026-12-03 两次重 boot 的教训）。
# 默认 300s（2026-12-03 18:1x 三次修）：真机 boot 头 ~2 min 宿主 wlan0 是 DOWN 的（NM 已
# `connected` 但没地址）⇒ cell 有 NAT 无出口；180s 正好卡在边界，300s 留出余量，另由 unit 的
# `network-online.target` 前置把这道窗口遮掉。
EGRESS_WAIT=${DL_WAIT_EGRESS:-300}
EGRESS_POLL=${DL_EGRESS_POLL:-5}
CONNECT_TRIES=${DL_CONNECT_TRIES:-3}
CONNECT_WAIT=${DL_CONNECT_WAIT:-5}
# DNS 重定向**默认关闭**（cell 的 netd 自带 resolver 列表，劫持 53 会让它失去退路）。
# 只有显式 DL_DNS_REDIRECT=1 才探测/建表；目标必须通过「TCP/53 连上 + 拿到一次 DNS 应答」。
DNS_REDIRECT=${DL_DNS_REDIRECT:-0}
# 显式开启时等 link 起来的有界重试：boot 期 resolvectl 常常还没有 `Current DNS Server`，
# 候选表首项会落到全局 `DNS Servers` 的 223.5.5.5 —— 本网封校外 DNS（PITFALLS #831）。
WAIT_RESOLVER=${DL_WAIT_RESOLVER:-30}
RESOLVER_POLL=${DL_RESOLVER_POLL:-5}
# SKIP 建表的原因落这个文件，`check` 的 info 行从它取理由（/run 在重启后自清）
STATE_FILE=${DL_STATE_FILE:-/run/droidloom-cell-net.state}
# check 的宿主 uplink 诊断（只读、不作闸）：boot 头 2 分钟 NM 已 connected 而 wlan0 还没 UP，
# 这就是「cell 出网红」的常见原因。夹具口子 DL_IP_SHOW（--selftest 用）。
HOST_UPLINK=${DL_HOST_UPLINK:-wlan0}
IP_SHOW=${DL_IP_SHOW:-ip}
# 每个外部调用都套 `timeout -k 2 <N>`（2026-12-12 r87）：cell 不在时 `runuser -u … -- adb …` 会阻塞
# 133 s ~ 32 min（droidloom/reports/droidloom-cellnet-r86-20261212.md §0②），把名义「5 s 预算」放大 26.8×，
# 脚本因此永远到不了自己的 EGRESS_WAIT 边界（systemd 480 s 强杀 ⇒ 恒 Result=timeout）。
# 单次上限默认 15 s（adb，含 `cmd wifi connect-network`）/ 10 s（nft，带 `-k 2` 兜底）/ 5 s（只读探查）。
ADB_TIMEOUT=${DL_ADB_TIMEOUT:-15}
NFT_TIMEOUT=${DL_NFT_TIMEOUT:-10}
CMD_TIMEOUT=${DL_CMD_TIMEOUT:-5}
# 挂钟预算的「本轮」：START = 起手的 `date +%s`，BUDGET = 总秒数；BUDGET=0 ⇒ 无预算（check/revert 路径）。
START=0
BUDGET=0

# cell 侧出网探针：前两条是裸 IP（不依赖 DNS），第三条要走 DNS（= captive 探针端点）
PROBE_DNS_FREE_IP=202.38.64.18
PROBE_DNS_FREE_PORT=53
PROBE_ICMP_IP=202.38.64.18
PROBE_HTTP_HOST=wifi.vivo.com.cn
PROBE_HTTP_PORT=80
# 本网（USTC）封校外 ICMP+校外 UDP/53：这两条只打印读数，不当闸（判据纠错见报告 §3）
PROBE_INFO_ICMP=223.5.5.5

say()  { printf '%s\n' "$*"; }
step() { printf '\n== %s\n' "$*"; }
ok()   { printf '[ ok ] %s\n' "$*"; }
bad()  { printf '[FAIL] %s\n' "$*"; }
info() { printf '[info] %s\n' "$*"; }
warn() { printf '[warn] %s\n' "$*"; }
skip() { printf '[skip] %s\n' "$*"; }
dot()  { printf '[ .. ] %s\n' "$*"; }

is_ipv4() { printf '%s' "$1" | grep -qE '^([0-9]{1,3}\.){3}[0-9]{1,3}$'; }

# 本机是不是 cell 宿主（= 平板自己）。宿主上跑 check 时用它区分「cell 没起」与「看错机器」。
on_cell_host() {
	if [ -n "${DL_CELL_HOST_MARKER:-}" ]; then [ -e "$DL_CELL_HOST_MARKER" ]; return; fi
	[ -e /etc/droidloom/cell.json ] || command -v droidloomctl >/dev/null 2>&1
}

# ---------------------------------------------------------------- 基本动作

# 挂钟读数：本轮已耗秒数（BUDGET=0 时无意义，调用方先判 BUDGET）
elapsed_now() { printf '%s' "$(( $(date +%s) - START ))"; }
budget_left() {
	local r=$(( BUDGET - $(elapsed_now) ))
	[ "$r" -lt 0 ] && r=0
	printf '%s' "$r"
}
# 单次外部调用给 timeout 的秒数：无预算 = 该类默认；有预算时还要 ≤ 剩余（剩余 0 ⇒ 0 = 不再发起调用）
call_limit() {
	local lim=$1 rem
	if [ "$BUDGET" -gt 0 ] && [ "$START" -gt 0 ]; then
		rem=$(budget_left)
		[ "$rem" -lt "$lim" ] && lim=$rem
	fi
	printf '%s' "$lim"
}
# 预算内 sleep：睡到边界就停，不把「睡过头」算进下一轮
budget_sleep() {
	local s=$1 rem
	if [ "$BUDGET" -gt 0 ] && [ "$START" -gt 0 ]; then
		rem=$(budget_left)
		[ "$rem" -lt "$s" ] && s=$rem
	fi
	[ "$s" -gt 0 ] && sleep "$s"
	return 0
}

# adb 一律经 `timeout -k 2 <N>`：cell 半死态下 `runuser -u … -- adb …` 会阻塞到分钟级（r86 §0②）。
# `timeout` 默认把子进程放进独立进程组并整组发信号 ⇒ runuser 后面的 adb 一起回收。
adb_run() {
	local lim
	lim=$(call_limit "$ADB_TIMEOUT")
	if [ "$lim" -le 0 ]; then
		warn "挂钟预算已耗尽 ⇒ 跳过 adb $*（不再发起可能阻塞的调用）" >&2
		return 124
	fi
	if [ "$(id -u)" = 0 ] && [ -n "$ADB_USER" ] && command -v runuser >/dev/null 2>&1; then
		timeout -k 2 "$lim" runuser -u "$ADB_USER" -- "$ADB" "$@" 2>&1
	else
		timeout -k 2 "$lim" "$ADB" "$@" 2>&1
	fi
}

# 在 cell 里跑一条命令；stdout+stderr 原样返回，rc 透传
cell() { adb_run -s "$SERIAL" shell "$1"; }

# 探针：把 stdout/stderr 吞掉只看 rc（结果不值得刷屏）
probe_cell() { cell "$1" >/dev/null 2>&1; }

# 夹具口子 DL_TCP53_PROBE：用外部命令替代 TCP/53 直连（selftest 必须离线可判）。
# 每次调用都现读环境变量（不缓存成全局）：selftest 在同一进程内两次换夹具，缓存会失效。
probe_tcp53() {
	if [ -n "${DL_TCP53_PROBE:-}" ]; then "$DL_TCP53_PROBE" "$1" >/dev/null 2>&1; return $?; fi
	timeout 3 bash -c "exec 3<>/dev/tcp/$1/53" 2>/dev/null
}

# 候选 resolver，按「可信度」排序：resolvectl 的 Current DNS Server（全局→各 link）→ 各 link 的
# DNS Servers → /etc/resolv.conf。过滤掉 stub（127.*）、link-local、以及 cell 自己的 10.177.* 网段。
resolver_candidates() {
	local st
	st=$(timeout -k 2 "$CMD_TIMEOUT" "$RESOLVECTL" status 2>/dev/null)
	{
		printf '%s\n' "$st" | sed -n 's/.*Current DNS Server:[[:space:]]*//p'
		printf '%s\n' "$st" | sed -n 's/.*DNS Servers:[[:space:]]*//p'
		[ -r "$RESOLV_CONF" ] && sed -n 's/^nameserver[[:space:]]\+//p' "$RESOLV_CONF"
	} | tr -s ' \t' '\n' |
		grep -E '^([0-9]{1,3}\.){3}[0-9]{1,3}$' |
		grep -vE '^(127\.|0\.0\.0\.0$|169\.254\.|10\.177\.)' |
		awk '!seen[$0]++'
}

# 一条最小 DNS 应答探测：要求**真拿到一次应答**（不是只看端口开）。
# 夹具口子 DL_DNS_ANSWER_PROBE（--selftest 用）；真机优先 nslookup（-vc 走 TCP），没有 nslookup
# 就用 bash /dev/tcp 手发一条 A 查询并读回 ≥12 字节且 QR=1（报文 id 固定 0x2a2a）。
dns_answer_ok() {
	local ip=$1 resp
	if [ -n "${DL_DNS_ANSWER_PROBE:-}" ]; then "$DL_DNS_ANSWER_PROBE" "$ip" >/dev/null 2>&1; return $?; fi
	if command -v nslookup >/dev/null 2>&1; then
		timeout 6 nslookup -vc -timeout=2 -retry=1 www.example.com "$ip" >/dev/null 2>&1
		return $?
	fi
	# 裸 DNS 查询（TCP）：bash /dev/tcp + printf 二进制报文（www.example.com 的 A 查询）
	resp=$(timeout 6 bash -c '
		exec 3<>/dev/tcp/"$1"/53 || exit 1
		printf "\x2a\x2a\x01\x00\x00\x01\x00\x00\x00\x00\x00\x00\x03www\x07example\x03com\x00\x00\x01\x00\x01" >&3
		dd bs=1 count=20 <&3 2>/dev/null | od -An -tx1
	' _ "$ip" 2>/dev/null) || return 1
	case "$resp" in
	*"2a 2a 81 "*) return 0 ;;
	*) return 1 ;;
	esac
}

# 取一个 resolver。stdout **只输出一个 IPv4**（唯一被 `$()` 抓的东西）；所有诊断走 stderr。
# 语义：① 候选表里第一个「TCP/53 通 **且** 拿到一次 DNS 应答」的胜出（有界重试 WAIT_RESOLVER，
#          等 boot 期 link 起来）；
#       ② 等满都不通过 ⇒ rc=1、stdout 空（**绝不退回未验证候选**：2026-12-03 就是这条兜底把 cell
#          的 DNS 弄坏的）；
#       ③ DL_RESOLVER 显式指定也要验，验不过 ⇒ rc=1。
# 为什么不用全局变量回传「可达/未验证」：函数在 `$()` 里跑 = 子 shell，赋值传不回父进程。
detect_resolver() {
	if [ -n "${DL_RESOLVER:-}" ]; then
		if probe_tcp53 "$DL_RESOLVER" && dns_answer_ok "$DL_RESOLVER"; then
			info "DL_RESOLVER=$DL_RESOLVER 已验证（TCP/53 + DNS 应答）" >&2
			printf '%s\n' "$DL_RESOLVER"
			return 0
		fi
		warn "DL_RESOLVER=$DL_RESOLVER 未通过验证（TCP/53 连不上或拿不到 DNS 应答）" >&2
		return 1
	fi
	local c waited=0 started
	started=$(date +%s)
	while :; do
		for c in $(resolver_candidates); do
			if probe_tcp53 "$c" && dns_answer_ok "$c"; then
				info "已验证：$c（TCP/53 + DNS 应答，等了 ${waited}s）" >&2
				printf '%s\n' "$c"
				return 0
			fi
		done
		waited=$(( $(date +%s) - started ))
		[ "$waited" -ge "$WAIT_RESOLVER" ] && break
		sleep "$RESOLVER_POLL"
	done
	warn "没有任何已验证可达的 resolver（TCP/53 连上且拿到 DNS 应答的都没有，等了 ${WAIT_RESOLVER}s）" >&2
	return 1
}

# ---------------------------------------------------------------- apply

nft_table_dump() { timeout -k 2 "$NFT_TIMEOUT" "$NFT" list table ip "$TABLE" 2>/dev/null; }

apply_nft_table() {
	local resolver=$1 desired cur
	# 防呆：规则文本里的 dnat 目标只允许裸 IPv4。取值链路一旦再被诊断文本污染，这里先拦住。
	if ! is_ipv4 "$resolver"; then
		bad "拒绝把非 IPv4 值写进 nft 规则（dnat 目标 = '$resolver'）"
		return 1
	fi
	desired=$(cat <<-EOF
	table ip $TABLE {
		chain prerouting {
			type nat hook prerouting priority dstnat; policy accept;
			iifname "$IFACE" ip saddr $CELL_IP udp dport 53 dnat to $resolver comment "$TAG"
			iifname "$IFACE" ip saddr $CELL_IP tcp dport 53 dnat to $resolver comment "$TAG"
		}
	}
	EOF
	)
	if cur=$(nft_table_dump) && printf '%s\n' "$cur" | grep -q "dnat to $resolver" &&
		[ "$(printf '%s\n' "$cur" | grep -c "comment \"$TAG\"")" -eq 2 ]; then
		ok "nft 表 ip $TABLE 已就位（dnat → $resolver，2 条规则）；幂等跳过"
		return 0
	fi
	# 存在但内容不符 / 不存在 ⇒ 先删后建（重建是幂等的，不会叠加规则）
	timeout -k 2 "$NFT_TIMEOUT" "$NFT" delete table ip "$TABLE" 2>/dev/null
	if printf '%s\n' "$desired" | timeout -k 2 "$NFT_TIMEOUT" "$NFT" -f - 2>&1; then
		ok "nft 表 ip $TABLE 已建立：iifname \"$IFACE\" saddr $CELL_IP udp/tcp 53 → dnat $resolver"
		return 0
	fi
	bad "nft 表建立失败"
	return 1
}

# 裸 IP 探针（**不依赖 DNS**）：ICMP + TCP/53。stdout = 通过条数（0..2）。
# 为什么单独拎出来：apply 的前置只能是这两条。第三条 captive 探针要走 DNS，而 cell 的 netd
# resolver 首项常常是不可达的 223.5.5.5（droidloom DhcpResponder 给的）⇒ 用它当 gate 就是循环
# 依赖：DNS 不绿 ⇒ 不建 DNS 旁路 ⇒ DNS 永远不绿（2026-12-03 18:2x 三次修，见报告）。
egress_ip_probe_count() {
	local n=0
	probe_cell "ping -c1 -W2 $PROBE_ICMP_IP" && n=$((n + 1))
	probe_cell "toybox nc -w 5 $PROBE_DNS_FREE_IP $PROBE_DNS_FREE_PORT </dev/null" && n=$((n + 1))
	printf '%s\n' "$n"
}

# boot 期的**有界**等待：cell adb 就绪 + 裸 IP 探针 2/2（每 EGRESS_POLL 秒重探，上限 EGRESS_WAIT）。
# 预算按**挂钟**（START = `date +%s`，每轮顶部用 `date +%s` 差分判边界）而不是迭代计数：
# 单次 adb 调用最长 ADB_TIMEOUT，故一轮迭代再慢也不得把总时长拉出预算（r86 §0② 的 26.8× 放大）。
# 等待窗口内顺手做 cell wifi 的 connect-network（已连则热过；最多 CONNECT_TRIES 次）。
# 日志只在「状态变化」时打（每轮恰好一行进度），不再每 5 s 重复“就绪”。
# 超时 ⇒ rc=1，由调用方转成 [skip] + rc=0（unit 保持 active）——不许把 unit 弄红。
wait_cell_egress() {
	local tries=0 adb_seen=0 pass t
	START=$(date +%s)
	BUDGET=$EGRESS_WAIT
	adb_run start-server >/dev/null 2>&1
	while :; do
		t=$(elapsed_now)
		[ "$t" -ge "$EGRESS_WAIT" ] && break
		adb_run connect "$SERIAL" >/dev/null 2>&1
		if adb_run devices | awk -v s="$SERIAL" '$1==s && $2=="device"' | grep -q .; then
			if [ "$adb_seen" = 0 ]; then
				ok "cell adb 就绪（等了 ${t}s）"
				adb_seen=1
			fi
			if ! cell_has_default && [ "$tries" -lt "$CONNECT_TRIES" ]; then
				tries=$((tries + 1))
				info "cell 无默认路由 ⇒ 第 $tries 次 connect-network $SSID"
				cell "cmd wifi connect-network $SSID $SECURITY" | sed 's/^/       /'
			fi
			pass=$(egress_ip_probe_count)
			if [ "$pass" = 2 ]; then
				ok "cell 出网：裸 IP 探针 2/2 绿（等了 ${t}s）⇒ 前置满足，继续建表/复位"
				BUDGET=0 START=0
				return 0
			fi
			dot "等出网 ${t}s/${EGRESS_WAIT}s：裸 IP 探针 ${pass}/2"
		else
			dot "等出网 ${t}s/${EGRESS_WAIT}s：cell adb 端点 $SERIAL 未就绪"
		fi
		budget_sleep "$EGRESS_POLL"
	done
	t=$(elapsed_now)
	BUDGET=0 START=0
	warn "等满 ${EGRESS_WAIT}s（挂钟 ${t}s）：cell adb 或裸 IP 探针仍未就绪"
	return 1
}

cell_has_default() {
	cell "ip route show table wlan0 2>/dev/null" | grep -q '^default via '
}

ensure_cell_wifi() {
	local tries=0 rc routes
	if cell_has_default; then
		ok "cell 已连（table wlan0 有 default via）⇒ 幂等跳过 connect-network"
		return 0
	fi
	info "cell 已存网络（确认名字与开放/密码口径）："
	cell "cmd wifi list-networks" | sed 's/^/       /'
	while [ "$tries" -lt "$CONNECT_TRIES" ]; do
		tries=$((tries + 1))
		cell "cmd wifi connect-network $SSID $SECURITY" | sed 's/^/       /'
		rc=$?
		sleep "$CONNECT_WAIT"
		if cell_has_default; then
			ok "cell 侧 connect-network 第 $tries 次后取得默认路由"
			return 0
		fi
		warn "第 $tries 次 connect-network 后仍无默认路由（rc=$rc）"
	done
	bad "cell 侧 $CONNECT_TRIES 次 connect-network 后仍无默认路由"
	routes=$(cell "ip route show table wlan0 2>/dev/null")
	info "cell table wlan0 现态：$(printf '%s' "$routes" | tr '\n' ' ')"
	warn "可手动排查（只读）：adb -s $SERIAL shell dumpsys wifi | grep -E 'Supplicant state|Ignoring network selection'"
	return 1
}

write_state() { # kind detail
	if ! printf '%s\t%s\t%s\n' "$1" "$(date -Is 2>/dev/null || echo unknown)" "${2:-}" >"$STATE_FILE" 2>/dev/null; then
		warn "写不进状态文件 $STATE_FILE（不影响本次结果；check 会按「表不在」报）"
	fi
}

# 收尾 check 的结论**追加**一行：首行是「建表做了什么」（OK/SKIP），这行是「跑完判据如何」。
# 不覆盖首行：DNS 探针红不算 apply 失败（rc=0），但必须在 state 里留下可查记录。
write_check_state() { # detail
	if ! printf 'CHECK\t%s\t%s\n' "$(date -Is 2>/dev/null || echo unknown)" "$1" >>"$STATE_FILE" 2>/dev/null; then
		warn "写不进状态文件 $STATE_FILE（不影响本次结果）"
	fi
}

# 删自己那张表（只在本脚本拥有它时叫：DL_DNS_REDIRECT=1 或 revert）；表不在 = 空操作
drop_nft_table() {
	nft_table_dump >/dev/null 2>&1 || return 0
	if timeout -k 2 "$NFT_TIMEOUT" "$NFT" delete table ip "$TABLE" 2>/dev/null; then
		info "已删除 nft 表 ip $TABLE（不把 cell 的 53 劫持到不可达目标）"
	fi
	return 0
}

# SKIP 建表：默认就不建（cell 的 netd 自带 resolver 列表），显式开启时也只在「已验证可达」时建。
# 理由同时写进 journal、state 文件与 `check` 的 info 行；rc 恒 0（unit 保持 active，判据归 check）。
skip_nft() {
	local why=$1
	skip "$why"
	info "SKIP 合理性：cell 的 netd 自带 resolver 列表，DNS 重定向只是加固、不是出网必要条件；"
	info "  把 53 劫持到单个未验证的目标只会让 cell 失去退路（2026-12-03 实测 3/3 → 1/3）"
	info "本 unit 仍记 active（不是 FAIL）；网络就绪后补跑 = systemctl restart droidloom-cell-net.service"
	write_state SKIP "$why"
	return 0
}

# boot 形态：cell adb / 出网探针在窗口内没就绪 ⇒ 不建表（若表在则删），rc=0
skip_boot() {
	local why=$1
	skip "$why"
	warn "窗口 ${EGRESS_WAIT}s 内未就绪 ⇒ 不建 DNS 重定向表，本 unit 记 active（rc=0；判据归 check）"
	info "先起 cell（若确实没起）："
	say  "         droidloomctl status            # 应显示 'Android is ready'"
	say  "         su - xuqianhui1001 -c 'systemctl --user start droidloom.service'"
	info "补救（网络起来后补跑一条，可执行）：systemctl restart droidloom-cell-net"
	# 只有本脚本「拥有」这张表时才动它：默认关闭模式不碰 53
	[ "$DNS_REDIRECT" = 1 ] && drop_nft_table
	write_state SKIP "$why"
	return 0
}

cmd_apply() {
	local resolver='' rc=0
	step "1/3 等 cell adb 端点 + 裸 IP 探针 2/2（有界 ${EGRESS_WAIT}s，每 ${EGRESS_POLL}s 重探）"
	info "前置只 gate 两条不依赖 DNS 的探针（ICMP + TCP/53 → $PROBE_DNS_FREE_IP）；DNS 探针留到收尾 check"
	wait_cell_egress || {
		skip_boot "cell adb 或裸 IP 探针在 ${EGRESS_WAIT}s 内未就绪"
		return 0
	}

	step "2/3 DNS 重定向（默认不建；DL_DNS_REDIRECT=1 才建，且只接受已验证可达的目标）"
	if [ "$DNS_REDIRECT" != 1 ]; then
		info "默认不建 DNS 重定向表：cell 的 netd 自带 resolver 列表（dumpsys connectivity 原文"
		info "  [223.5.5.5, 202.38.64.18, 1.1.1.1, 8.8.8.8]），它自己会跳过不通的那种"
		info "劫持 53 到宿主单个 resolver ⇒ cell 失去退路（2026-12-03 实测：劫到不可达目标后探针 3/3 → 1/3）"
		info "需要时显式开：DL_DNS_REDIRECT=1 systemctl restart droidloom-cell-net.service"
		rm -f "$STATE_FILE" 2>/dev/null
	elif ! resolver=$(detect_resolver); then
		skip_nft "没有任何已验证可达的 resolver（要求 TCP/53 连上且拿到一次 DNS 应答，等满 ${WAIT_RESOLVER}s）⇒ 不建表"
	else
		ok "dnat 目标 = $resolver（TCP/53 + DNS 应答已验证）"
		if ! apply_nft_table "$resolver"; then
			warn "回退：$NFT delete table ip $TABLE 2>/dev/null; systemctl stop droidloom-cell-net.service"
			return 1
		fi
		write_state OK "DNS_REDIRECT=$resolver"
	fi

	step "3/3 cell 侧 wifi 网络（$SSID / $SECURITY）"
	ensure_cell_wifi || {
		warn "回退：$NFT delete table ip $TABLE 2>/dev/null（nft 部分）；cell 侧无写入可撤"
		return 1
	}

	step "收尾：跑一遍 check（只读判据，含依赖 DNS 的那一条探针）"
	cmd_check
	rc=$?
	if [ "$rc" = 0 ]; then
		ok "apply 完成：check 三连全绿"
		write_check_state "CHECK=green"
	else
		# 循环依赖的解：DNS 探针红是**启用旁路后的常见结局**（cell 的 netd resolver 首项不可达 /
		# 宿主 uplink 还没起），不是 apply 失败；表/路由已落盘，判据归 check。
		warn "apply 已落盘（建表/复位都做完了），但收尾 check 有红项（rc=$rc）—— 不算 apply 失败，unit 仍记 active"
		info "DNS 探针红常见原因：cell 的 netd resolver 首项不可达（droidloom DhcpResponder）+ 宿主 uplink 未起"
		write_check_state "CHECK=red rc=$rc"
	fi
	return 0
}

# ---------------------------------------------------------------- check

# 宿主 uplink 诊断（只读、不作闸）。2026-12-03 18:1x 真机实测：boot 头 ~2 分钟 `nmcli device
# status` 已显示 `wlan0:wifi:connected:ustcnet`，而 `ip -br a` 里 `wlan0 DOWN`——cell 的
# NAT/转发都在（ip_forward=1 + droidloom_u1001_nat 有 masquerade），缺的是**宿主出口**。
host_uplink_state() { timeout -k 2 "$CMD_TIMEOUT" "$IP_SHOW" -br a show "$HOST_UPLINK" 2>/dev/null | awk 'NR==1{print $1, $2, $3}'; }

check_host_uplink() {
	local st
	st=$(host_uplink_state)
	[ -n "$st" ] || return 0
	case "$st" in
	*DOWN*) info "宿主 uplink 未起（$HOST_UPLINK DOWN）⇒ 这是 cell 出网红的常见原因（NM 已 connected 但地址还没上，通常再等约 2 分钟）" ;;
	*) info "宿主 uplink：$st（只读诊断，不作闸）" ;;
	esac
	return 0
}

cmd_check() {
	local rc=0 main_routes net_routes line dev_line probes_fail=0

	if ! adb_run devices | awk -v s="$SERIAL" '$1==s && $2=="device"' | grep -q .; then
		bad "前置：$SERIAL 不在 adb devices 里（cell 没起 / adb server 没起 / 这里不是 cell 宿主）⇒ 其余判据无法测"
		adb_run devices | sed 's/^/       /'
		if on_cell_host; then
			warn "先起 cell：droidloomctl status；su - xuqianhui1001 -c 'systemctl --user start droidloom.service'"
		else
			info "本机不是 cell 宿主（无 /etc/droidloom/cell.json）：cell 的 $SERIAL 只在平板自己的网络里可达，宿主裸跑看不到它是正常的"
			say  "       两种正确用法："
			say  "       ① 在平板上跑：ssh root@192.168.7.1 /usr/local/sbin/droidloom-cell-net.sh check"
			say  "       ② 在宿主跑，把 adb/nft 指到 ssh 包装器："
			say  "          printf '#!/bin/sh\nexec ssh root@192.168.7.1 adb \"\$@\"\n' > /tmp/adb-elden && chmod +x /tmp/adb-elden"
			say  "          printf '#!/bin/sh\nexec ssh root@192.168.7.1 nft \"\$@\"\n' > /tmp/nft-elden && chmod +x /tmp/nft-elden"
			say  "          DL_ADB=/tmp/adb-elden DL_NFT=/tmp/nft-elden $0 check"
		fi
		return 1
	fi

	step "① 默认路由（main 表 + Android 的 table wlan0；default 只可能在后一张）"
	main_routes=$(cell "ip route")
	net_routes=$(cell "ip route show table wlan0 2>/dev/null")
	say "  ip route (main):"
	printf '%s\n' "$main_routes" | sed 's/^/       /'
	say "  ip route show table wlan0:"
	printf '%s\n' "$net_routes" | sed 's/^/       /'
	if printf '%s\n%s\n' "$main_routes" "$net_routes" | grep -q '^default via 10\.177\.0\.1'; then
		ok "① PASS：default via 10.177.0.1 在"
	else
		bad "① FAIL：两张表都没有 default via 10.177.0.1"
		rc=1
	fi

	step "② 出网探针（前两条裸 IP 不依赖 DNS；第三条 = captive 探针端点，要走 DNS）"
	check_host_uplink
	if probe_cell "ping -c1 -W2 $PROBE_ICMP_IP"; then
		say "  [ ok ] cell ping -c1 -W2 $PROBE_ICMP_IP（裸 IP，ICMP）"
	else
		say "  [FAIL] cell ping -c1 -W2 $PROBE_ICMP_IP（裸 IP，ICMP）"
		probes_fail=$((probes_fail + 1))
	fi
	if probe_cell "toybox nc -w 5 $PROBE_DNS_FREE_IP $PROBE_DNS_FREE_PORT </dev/null"; then
		say "  [ ok ] cell toybox nc -w5 $PROBE_DNS_FREE_IP $PROBE_DNS_FREE_PORT（裸 IP，TCP/NAT+转发）"
	else
		say "  [FAIL] cell toybox nc -w5 $PROBE_DNS_FREE_IP $PROBE_DNS_FREE_PORT（裸 IP，TCP/NAT+转发）"
		probes_fail=$((probes_fail + 1))
	fi
	if probe_cell "toybox nc -w 5 $PROBE_HTTP_HOST $PROBE_HTTP_PORT </dev/null"; then
		say "  [ ok ] cell toybox nc -w5 $PROBE_HTTP_HOST $PROBE_HTTP_PORT（DNS+TCP，captive 端点）"
	else
		say "  [FAIL] cell toybox nc -w5 $PROBE_HTTP_HOST $PROBE_HTTP_PORT（DNS+TCP，captive 端点）"
		probes_fail=$((probes_fail + 1))
	fi
	if [ "$probes_fail" = 0 ]; then
		ok "② PASS：3/3 探针通"
	else
		bad "② FAIL：$probes_fail/3 探针不通"
		rc=1
	fi
	# 信息行：本网封校外 ICMP（宿主同口径 100% loss），不作闸
	if probe_cell "ping -c1 -W2 $PROBE_INFO_ICMP"; then
		info "cell ping -c1 -W2 $PROBE_INFO_ICMP → rc=0（预期：本网封校外 ICMP，宿主同口径 100% loss ⇒ 不作闸）"
	else
		info "cell ping -c1 -W2 $PROBE_INFO_ICMP → rc≠0（本网封校外 ICMP：宿主同口径也 100% loss ⇒ 不作闸）"
	fi

	step "③ adb 端点"
	dev_line=$(adb_run devices | awk -v s="$SERIAL" '$1==s')
	printf '%s\n' "${dev_line:-<空>}" | sed 's/^/       /'
	if printf '%s\n' "$dev_line" | grep -qE "^${SERIAL}[[:space:]]+device$"; then
		ok "③ PASS：$SERIAL device"
	else
		bad "③ FAIL：$SERIAL 不在这条 / 不是 device"
		rc=1
	fi

	step "附加读数（不作闸）：持久化件现状"
	if line=$(nft_table_dump) && [ -n "$line" ]; then
		info "nft 表 ip $TABLE 在：$(printf '%s\n' "$line" | grep -o 'dnat to [0-9.]*' | sort -u | tr '\n' ' ')（仅 DL_DNS_REDIRECT=1 时才会建）"
	elif [ -r "$STATE_FILE" ] && grep -q '^SKIP' "$STATE_FILE"; then
		info "nft 表 ip $TABLE 不在：apply 本轮 SKIP（理由：$(head -1 "$STATE_FILE" | cut -f3-)）"
		info "SKIP 不阻塞出网（DNS 重定向默认不建）；网络就绪后补跑 = systemctl restart droidloom-cell-net"
	elif [ -r "$STATE_FILE" ] && grep -q '^OK' "$STATE_FILE"; then
		info "nft 表 ip $TABLE 不在：apply 本轮 OK（$(head -1 "$STATE_FILE" | cut -f3-)），默认不建表"
	else
		info "nft 表 ip $TABLE 不在（DNS 重定向默认不建；或 unit 未跑 / 已被 revert）"
	fi
	# 首行 = 建表做了什么；CHECK 行 = 收尾判据如何（红也不算 apply 失败）
	if [ -r "$STATE_FILE" ] && grep -q '^CHECK' "$STATE_FILE"; then
		info "apply 收尾判据：$(grep '^CHECK' "$STATE_FILE" | tail -1 | cut -f3-)"
		info "补跑一条：systemctl restart droidloom-cell-net"
	fi

	[ "$rc" = 0 ] && ok "check 全绿（① 路由 ② 出网 ③ adb）" || bad "check 有红项（rc=$rc）"
	return "$rc"
}

# ---------------------------------------------------------------- revert

cmd_revert() {
	step "删除独立 nft 表 ip $TABLE"
	rm -f "$STATE_FILE" 2>/dev/null
	if timeout -k 2 "$NFT_TIMEOUT" "$NFT" list table ip "$TABLE" >/dev/null 2>&1; then
		if timeout -k 2 "$NFT_TIMEOUT" "$NFT" delete table ip "$TABLE"; then
			ok "已删除 table ip $TABLE"
		else
			bad "删除 table ip $TABLE 失败（手跑：$NFT delete table ip $TABLE）"
			return 1
		fi
	else
		ok "table ip $TABLE 不存在（幂等：无操作）"
	fi
	step "cell 侧：无需撤（本脚本没写 /data）"
	say "  · apply 只对**已存在**的 \"$SSID\" 网络做 connect-network（重新启用），不改 settings、不改 WifiConfigStore 的其它字段"
	say "  · 要彻底回到未连状态（不推荐，SystemUI 供给也依赖这个网络）："
	say "        adb -s $SERIAL shell cmd wifi forget-network 0"
	say "  · captive 探针 settings（$SSID 那三条 vivo URL）是 2026-11-26 §8 的既有件，非本脚本写入，不在此回退"
	return 0
}

# ---------------------------------------------------------------- selftest

st_pass=0
st_fail=0
ST_TMP=''

st_begin() { printf '\n--- [selftest] %s\n' "$1"; }
st_expect_rc() { # name expected_rc actual_rc
	if [ "$2" = "$3" ]; then
		printf '    ✓ %s：rc=%s（期望 %s）\n' "$1" "$3" "$2"
		st_pass=$((st_pass + 1))
	else
		printf '    ✗ %s：rc=%s（期望 %s）\n' "$1" "$3" "$2"
		st_fail=$((st_fail + 1))
	fi
}
st_expect_grep() { # name pattern file
	if grep -q -- "$2" "$3"; then
		printf '    ✓ %s：命中 %q\n' "$1" "$2"
		st_pass=$((st_pass + 1))
	else
		printf '    ✗ %s：未命中 %q（%s 内容见下）\n' "$1" "$2" "$3"
		sed 's/^/        | /' "$3"
		st_fail=$((st_fail + 1))
	fi
}
st_expect_grep_rev() { # name pattern file
	if grep -q -- "$2" "$3"; then
		printf '    ✗ %s：不该命中 %q\n' "$1" "$2"
		st_fail=$((st_fail + 1))
	else
		printf '    ✓ %s：未命中 %q\n' "$1" "$2"
		st_pass=$((st_pass + 1))
	fi
}
st_expect_ipv4() { # name value
	if is_ipv4 "$2" && [ "$(printf '%s' "$2" | wc -l)" = 0 ]; then
		printf '    ✓ %s：%s\n' "$1" "$2"
		st_pass=$((st_pass + 1))
	else
		printf '    ✗ %s：取值不是单个 IPv4（%q）\n' "$1" "$2"
		st_fail=$((st_fail + 1))
	fi
}

# 夹具：假 nft（状态文件 = 表是否存在 + 表内容）、假 adb（按 FAKE 场景答）
make_fixtures() {
	local d=$1
	cat >"$d/nft" <<'FX'
#!/bin/bash
S=$FAKE_NFT_STATE
case "${1:-}" in
list)
	# nft list table ip dl_dns_redirect
	[ -f "$S" ] || { echo "list: No such file or directory" >&2; exit 1; }
	cat "$S" ;;
delete)
	[ -f "$S" ] || exit 1
	rm -f "$S" ;;
-f)
	src=${2:--}
	if [ "$src" = "-" ]; then cat >"$S.tmp"; else cp "$src" "$S.tmp"; fi
	if grep -q 'FAIL_ME' "$S.tmp"; then echo "nft: syntax error" >&2; rm -f "$S.tmp"; exit 1; fi
	mv "$S.tmp" "$S" ;;
*)
	echo "fake nft: unsupported $*" >&2; exit 2 ;;
esac
FX
	cat >"$d/adb" <<'FX'
#!/bin/bash
# 极简 adb 夹具：够本脚本用到的那几条
S=$FAKE_ADB_SCENARIO
args="$*"
case "$args" in
*"start-server"*) exit 0 ;;
*"connect "*) exit 0 ;;
"devices"*|*" devices"*)
	echo "List of devices attached"
	if [ "$S" != noadm ]; then printf '10.177.0.2:5555\t%s\n' "$([ "$S" = unauth ] && echo unauthorized || echo device)"; fi
	exit 0 ;;
*" shell "*)
	cmd=${args##* shell }
	case "$cmd" in
	"ip route show table wlan0"*)
		if [ "$S" = nodefault ]; then echo "10.177.0.0/30 dev wlan0 proto static scope link"; else
			echo "default via 10.177.0.1 dev wlan0 proto static"; echo "10.177.0.0/30 dev wlan0 proto static scope link"; fi ;;
	"ip route"*) echo "10.177.0.0/30 dev wlan0 proto kernel scope link src 10.177.0.2" ;;
	"ping -c1 -W2 202.38.64.18"*) [ "$S" = nodefault ] && exit 1; echo "64 bytes from 202.38.64.18"; exit 0 ;;
	"ping -c1 -W2 223.5.5.5"*) echo "100% packet loss"; exit 1 ;;
	"toybox nc -w 5 wifi.vivo.com.cn 80"*) [ "$S" = dnsred ] && exit 1; exit 0 ;;
	"toybox nc "*) [ "$S" = nodefault ] && exit 1; exit 0 ;;
	"cmd wifi list-networks"*) echo "Network Id      SSID                         Security type"; echo "0            Droidloom                        open" ;;
	"cmd wifi connect-network"*) [ "$S" = nocellwifi ] && exit 1; exit 0 ;;
	*) exit 0 ;;
	esac ;;
*) exit 0 ;;
esac
FX
	chmod 755 "$d/nft" "$d/adb"
}

selftest() {
	local rc out t0 t1
	# hermetic 隔离（2026-12-19）：--selftest 不吃调用方环境里的 DL_* 控制变量。
	# 反例：deploy-desktop-shell.sh §26 曾用 `DL_WAIT_EGRESS=1 DL_EGRESS_POLL=1 … --selftest`，
	# 未显式设预算的用例继承 1 s 预算 ⇒ 高负载下首轮 call_limit 就归零 ⇒ wait_cell_egress
	# 立刻「等满 1s」⇒ skip_boot ⇒ P5/R2/R3/R6 等随机红。故先清掉 DL_*，再把进程内已派生
	# 变量复位到生产默认，最后给夹具探测一套够用的默认预算（30s / poll 1s）。
	# 用例内显式 `DL_*=… "$0" apply` 仍然覆盖这组默认（前缀赋值优先于 export）。
	unset DL_WAIT_EGRESS DL_EGRESS_POLL DL_WAIT_RESOLVER DL_RESOLVER_POLL \
		DL_RESOLVER DL_RESOLVECTL DL_RESOLV_CONF DL_HOST_UPLINK DL_IP_SHOW \
		DL_ADB DL_NFT DL_ADB_USER DL_ADB_TIMEOUT DL_NFT_TIMEOUT DL_CMD_TIMEOUT \
		DL_CONNECT_TRIES DL_CONNECT_WAIT DL_DNS_REDIRECT DL_STATE_FILE \
		DL_IFACE DL_CELL_IP DL_SERIAL DL_SSID DL_SECURITY DL_CELL_HOST_MARKER
	IFACE=dlh1001 CELL_IP=10.177.0.2 SERIAL=10.177.0.2:5555 SSID=Droidloom SECURITY=open
	ADB=adb NFT=nft RESOLVECTL=resolvectl RESOLV_CONF=/etc/resolv.conf ADB_USER=xuqianhui1001
	CONNECT_TRIES=3 CONNECT_WAIT=5 DNS_REDIRECT=0
	STATE_FILE=/run/droidloom-cell-net.state HOST_UPLINK=wlan0 IP_SHOW=ip
	ADB_TIMEOUT=15 NFT_TIMEOUT=10 CMD_TIMEOUT=5
	# 夹具默认预算：假 adb/nft 首轮就该绿，30s 只是 8 并发/高负载下的余量（不是真等出网）。
	EGRESS_WAIT=30 EGRESS_POLL=1 WAIT_RESOLVER=30 RESOLVER_POLL=1
	export DL_WAIT_EGRESS="$EGRESS_WAIT" DL_EGRESS_POLL="$EGRESS_POLL"
	ST_TMP=$(mktemp -d) || { echo "mktemp 失败" >&2; return 2; }
	trap 'rm -rf "$ST_TMP"' EXIT
	local tmp=$ST_TMP
	make_fixtures "$tmp"
	printf 'table ip dl_dns_redirect {\n\tchain prerouting {\n\t\ttype nat hook prerouting priority dstnat; policy accept;\n\t}\n}\n' >"$tmp/resolv-reach"
	printf 'nameserver 127.0.0.53\n' >"$tmp/resolv-stub-only"
	printf 'nameserver 202.38.64.18\n' >"$tmp/resolv-ok"
	printf 'nameserver 223.5.5.5\n' >"$tmp/resolv-unreach"
	printf '#!/bin/bash\necho "Global"\necho "  Current DNS Server: 127.0.0.53"\necho "         DNS Servers: 127.0.0.53"\n' >"$tmp/resolvectl-stub"
	printf '#!/bin/bash\necho "Global"\necho "  Current DNS Server: 202.38.64.18"\necho "         DNS Servers: 223.5.5.5 202.38.64.18"\n' >"$tmp/resolvectl-real"
	printf '#!/bin/bash\nexit 0\n' >"$tmp/resolvectl-empty"
	# boot 早期（wlan0 未起）形态：没有 Current DNS Server，全局 DNS Servers 首项 = 223.5.5.5（本网不可达）
	cat >"$tmp/resolvectl-seq" <<'FX'
#!/bin/bash
S=$FAKE_RESOLVECTL_STATE
n=$(cat "$S" 2>/dev/null || echo 0)
n=$((n + 1))
printf '%s\n' "$n" >"$S"
echo "Global"
if [ "$n" -le 1 ]; then
	echo "         DNS Servers: 223.5.5.5 202.38.64.18"
else
	echo "  Current DNS Server: 202.38.64.18"
	echo "         DNS Servers: 223.5.5.5 202.38.64.18"
fi
FX
	# 探测夹具：恒通 / 恒不通 / 前两次不通（模拟 link 还没起）
	printf '#!/bin/bash\nexit 0\n' >"$tmp/probe-ok"
	printf '#!/bin/bash\nexit 1\n' >"$tmp/probe-down"
	cat >"$tmp/probe-late" <<'FX'
#!/bin/bash
S=$FAKE_PROBE_STATE
n=$(cat "$S" 2>/dev/null || echo 0)
n=$((n + 1))
printf '%s\n' "$n" >"$S"
[ "$n" -ge 3 ]
FX
	chmod 755 "$tmp"/*resolvectl* "$tmp"/probe-ok "$tmp"/probe-down "$tmp"/probe-late
	# 宿主 uplink 夹具（`ip -br a show wlan0`）：boot 早期 = DOWN，或已起 = UP + 地址
	printf '#!/bin/bash\necho "wlan0 DOWN"\n' >"$tmp/ipshow-down"
	printf '#!/bin/bash\necho "wlan0 UP 114.214.224.32/21"\n' >"$tmp/ipshow-up"
	chmod 755 "$tmp"/ipshow-down "$tmp"/ipshow-up
	: >"$tmp/cellhost"

	# selftest 全局夹具默认：TCP/53 探测与 DNS 应答探测都恒通（离线可判，不依赖真网络）、状态文件落 tmp
	export DL_TCP53_PROBE="$tmp/probe-ok" DL_DNS_ANSWER_PROBE="$tmp/probe-ok" DL_STATE_FILE="$tmp/state"
	# 宿主 uplink 默认夹具 = boot 早期形态（DOWN），保证 check 在离线机器上也能判
	export DL_IP_SHOW="$tmp/ipshow-down"

	say "selftest：假 adb/nft/探测夹具（tmp=$tmp），不碰设备、不碰内核"
	st_begin "S0 真 nft 语法预检（-c 空跑，不落内核）"
	if printf 'table ip dl_dns_redirect { }\n' | "$NFT" -c -f - >/dev/null 2>&1; then
		printf 'table ip %s {\n\tchain prerouting {\n\t\ttype nat hook prerouting priority dstnat; policy accept;\n\t\tiifname "%s" ip saddr %s udp dport 53 dnat to 202.38.64.18 comment "%s"\n\t\tiifname "%s" ip saddr %s tcp dport 53 dnat to 202.38.64.18 comment "%s"\n\t}\n}\n' \
			"$TABLE" "$IFACE" "$CELL_IP" "$TAG" "$IFACE" "$CELL_IP" "$TAG" | "$NFT" -c -f - >"$tmp/nftc" 2>&1
		st_expect_rc "S0 nft -c 语法" 0 "$?"
	else
		printf '    – 跳过：本机 nft 不可用或无权限（非 root）；设备上 root 跑 --selftest 会生效\n'
	fi

	st_begin "P1 apply 冷启动（DL_DNS_REDIRECT=1 + 已验证 resolver + 连通 cell）⇒ rc=0 且写出 2 条 dnat"
	rm -f "$tmp/nftstate" "$tmp/state"
	DL_DNS_REDIRECT=1 DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-real" \
		DL_RESOLV_CONF="$tmp/resolv-ok" DL_ADB_USER='' \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		"$0" apply >"$tmp/o1" 2>&1
	rc=$?
	st_expect_rc "P1 apply" 0 "$rc"
	st_expect_grep "P1 表内 dnat 目标" 'dnat to 202.38.64.18' "$tmp/nftstate"
	st_expect_grep "P1 rule 数=2（udp+tcp 各一）" '^[[:space:]]*iifname "dlh1001" ip saddr 10.177.0.2 udp' "$tmp/nftstate"
	[ "$(grep -c 'comment "dl-cell-net v1"' "$tmp/nftstate" 2>/dev/null || echo 0)" = 2 ] &&
		{ st_pass=$((st_pass + 1)); printf '    ✓ P1 规则条数 = 2\n'; } ||
		{ st_fail=$((st_fail + 1)); printf '    ✗ P1 规则条数 ≠ 2\n'; }
	st_expect_grep "P1 日志标出已验证" 'TCP/53 + DNS 应答已验证' "$tmp/o1"

	st_begin "P2 再 apply（幂等：不叠加、不报错、rc=0）"
	DL_DNS_REDIRECT=1 DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-real" \
		DL_RESOLV_CONF="$tmp/resolv-ok" DL_ADB_USER='' \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		"$0" apply >"$tmp/o2" 2>&1
	rc=$?
	st_expect_rc "P2 apply 幂等" 0 "$rc"
	st_expect_grep "P2 命中幂等跳过" '幂等跳过' "$tmp/o2"
	[ "$(grep -c 'comment "dl-cell-net v1"' "$tmp/nftstate")" = 2 ] &&
		{ st_pass=$((st_pass + 1)); printf '    ✓ P2 规则仍 = 2（未叠加）\n'; } ||
		{ st_fail=$((st_fail + 1)); printf '    ✗ P2 规则被叠加\n'; }

	st_begin "P3 check（① 路由在 ② 3/3 探针绿 ③ adb device）⇒ rc=0"
	DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-real" \
		DL_ADB_USER='' DL_CELL_HOST_MARKER="$tmp/cellhost" \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		"$0" check >"$tmp/o3" 2>&1
	rc=$?
	st_expect_rc "P3 check 绿" 0 "$rc"
	st_expect_grep "P3 ①路由 PASS" '① PASS' "$tmp/o3"
	st_expect_grep "P3 ②探针 PASS" '② PASS：3/3' "$tmp/o3"
	st_expect_grep "P3 ③adb PASS" '③ PASS' "$tmp/o3"
	st_expect_grep "P3 信息行标注 223.5.5.5 不作闸" '不作闸' "$tmp/o3"

	st_begin "P4 revert ×2（删表 + 再跑也不报错）⇒ 均 rc=0 且表消失"
	DL_NFT="$tmp/nft" FAKE_NFT_STATE="$tmp/nftstate" "$0" revert >"$tmp/o4" 2>&1
	st_expect_rc "P4 revert#1" 0 "$?"
	DL_NFT="$tmp/nft" FAKE_NFT_STATE="$tmp/nftstate" "$0" revert >"$tmp/o5" 2>&1
	st_expect_rc "P4 revert#2" 0 "$?"
	[ ! -f "$tmp/nftstate" ] &&
		{ st_pass=$((st_pass + 1)); printf '    ✓ P4 表已删除\n'; } ||
		{ st_fail=$((st_fail + 1)); printf '    ✗ P4 表仍在\n'; }

	st_begin "P6 默认模式与 53 无关：不建表、也不动已存在的表（不碰 53）"
	printf 'table ip dl_dns_redirect {\n\tchain prerouting {\n\t\ttype nat hook prerouting priority dstnat; policy accept;\n\t\tiifname "dlh1001" ip saddr 10.177.0.2 udp dport 53 dnat to 202.38.64.99 comment "dl-cell-net v1"\n\t}\n}\n' >"$tmp/nftstate"
	DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-real" \
		DL_RESOLV_CONF="$tmp/resolv-ok" DL_ADB_USER='' \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		"$0" apply >"$tmp/o10a" 2>&1
	st_expect_rc "P6 默认 apply" 0 "$?"
	st_expect_grep "P6 明说默认不建" '默认不建 DNS 重定向表' "$tmp/o10a"
	st_expect_grep_rev "P6 表未被改写（仍 202.38.64.99）" 'dnat to 202\.38\.64\.18' "$tmp/nftstate"
	st_expect_grep "P6 原表原样保留" 'dnat to 202.38.64.99' "$tmp/nftstate"
	rm -f "$tmp/nftstate"

	st_begin "S1 显式开启但宿主无任何非 stub 候选 ⇒ SKIP：rc=0、不写表、理由落 journal+state"
	rm -f "$tmp/nftstate" "$tmp/state"
	DL_DNS_REDIRECT=1 DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-empty" \
		DL_RESOLV_CONF="$tmp/resolv-stub-only" DL_ADB_USER='' DL_WAIT_RESOLVER=0 \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		"$0" apply >"$tmp/o6" 2>&1
	rc=$?
	st_expect_rc "S1 apply（无 resolver ⇒ SKIP，不 FAIL）" 0 "$rc"
	st_expect_grep "S1 打印 [skip]" '^\[skip\] ' "$tmp/o6"
	[ ! -f "$tmp/nftstate" ] &&
		{ st_pass=$((st_pass + 1)); printf '    ✓ S1 未写 nft 表\n'; } ||
		{ st_fail=$((st_fail + 1)); printf '    ✗ S1 SKIP 后仍写了表\n'; }
	st_expect_grep "S1 理由落 state 文件" '^SKIP' "$tmp/state"
	DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_ADB_USER='' DL_CELL_HOST_MARKER="$tmp/cellhost" \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		"$0" check >"$tmp/o6b" 2>&1
	st_expect_grep "S1 check info 行带 SKIP 理由" 'apply 本轮 SKIP（理由' "$tmp/o6b"

	st_begin "N2 cell 无 default 路由 ⇒ check 必须 rc=1（负面对照）"
	DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_ADB_USER='' DL_CELL_HOST_MARKER="$tmp/cellhost" \
		FAKE_ADB_SCENARIO=nodefault FAKE_NFT_STATE="$tmp/nftstate" \
		"$0" check >"$tmp/o7" 2>&1
	rc=$?
	st_expect_rc "N2 check（无 default）" 1 "$rc"
	st_expect_grep "N2 ①路由 FAIL" '① FAIL' "$tmp/o7"
	st_expect_grep "N2 ②探针 FAIL" '② FAIL' "$tmp/o7"

	st_begin "N3 cell adb 端点始终不在 ⇒ 有界等待后 [skip] 且 rc=0（unit 不红），不写表"
	rm -f "$tmp/nftstate" "$tmp/state"
	DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-real" \
		DL_RESOLV_CONF="$tmp/resolv-ok" DL_ADB_USER='' DL_WAIT_EGRESS=2 DL_EGRESS_POLL=1 \
		DL_CELL_HOST_MARKER="$tmp/cellhost" \
		FAKE_ADB_SCENARIO=noadm FAKE_NFT_STATE="$tmp/nftstate" \
		timeout -k 2 30 "$0" apply >"$tmp/o8" 2>&1
	rc=$?
	st_expect_rc "N3 apply（无 cell ⇒ rc=0）" 0 "$rc"
	st_expect_grep "N3 打印 [skip]" '^\[skip\] ' "$tmp/o8"
	st_expect_grep "N3 打印起 cell 的提示" 'systemctl --user start droidloom.service' "$tmp/o8"
	[ ! -f "$tmp/nftstate" ] &&
		{ st_pass=$((st_pass + 1)); printf '    ✓ N3 未写 nft 表\n'; } ||
		{ st_fail=$((st_fail + 1)); printf '    ✗ N3 失败后仍写了表\n'; }

	st_begin "N4 表已存在但 dnat 目标不是本次 resolver ⇒ 重建（不叠加、不残留旧目标）"
	printf 'table ip dl_dns_redirect {\n\tchain prerouting {\n\t\ttype nat hook prerouting priority dstnat; policy accept;\n\t\tiifname "dlh1001" ip saddr 10.177.0.2 udp dport 53 dnat to 202.38.64.56 comment "dl-cell-net v1"\n\t}\n}\n' >"$tmp/nftstate"
	DL_DNS_REDIRECT=1 DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-real" \
		DL_RESOLV_CONF="$tmp/resolv-ok" DL_ADB_USER='' \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		"$0" apply >"$tmp/o9" 2>&1
	st_expect_rc "N4 apply（旧目标）" 0 "$?"
	st_expect_grep "N4 新目标生效" 'dnat to 202.38.64.18' "$tmp/nftstate"
	st_expect_grep_rev "N4 旧目标已清" 'dnat to 202.38.64.56' "$tmp/nftstate"

	st_begin "P5 resolver 探测走裸命令名（PATH 查找）+ resolv.conf 只有 stub ⇒ 仍取到真 resolver"
	mkdir -p "$tmp/bin" && cp "$tmp/resolvectl-real" "$tmp/bin/resolvectl"
	rm -f "$tmp/nftstate"
	PATH="$tmp/bin:$PATH" DL_DNS_REDIRECT=1 DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL=resolvectl \
		DL_RESOLV_CONF="$tmp/resolv-stub-only" DL_ADB_USER='' \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		"$0" apply >"$tmp/o10" 2>&1
	st_expect_rc "P5 apply（宿命令名 resolvectl）" 0 "$?"
	if grep -qE 'dnat 目标 = (202\.38\.64\.18|223\.5\.5\.5)' "$tmp/o10"; then
		st_pass=$((st_pass + 1)); printf '    ✓ P5 探测到 resolver（不是 127.0.0.53 stub）\n'
	else
		st_fail=$((st_fail + 1)); printf '    ✗ P5 未探测到 resolver（resolv.conf 只有 stub 时走 resolvectl）\n'
		sed 's/^/        | /' "$tmp/o10"
	fi

	# ---- 2026-12-03 重 boot FAIL 的回归组（R*）：把 `>&2` 去掉就会红 ----
	# ---- 2026-12-03 重 boot FAIL 的回归组（R*）：去掉 `>&2` / 加回未验证兜底 / 把 skip 改回 rc=1 都会红 ----
	st_begin "R1 回归（主 bug）：detect_resolver 的 stdout 只允许单个已验证 IPv4，诊断不得进 stdout"
	# 注意：detect_resolver 是**进程内函数**，读的是 shell 变量 $RESOLVECTL/$RESOLV_CONF（不是 DL_*），
	# 所以这里必须直接以变量名前缀钉住夹具——否则它会去问宿主机真 resolvectl（本机首项 202.38.64.56 ⇒ 随机红）。
	out=$(RESOLVECTL="$tmp/resolvectl-real" RESOLV_CONF="$tmp/resolv-ok" \
		DL_TCP53_PROBE="$tmp/probe-ok" DL_DNS_ANSWER_PROBE="$tmp/probe-ok" \
		WAIT_RESOLVER=0 detect_resolver 2>"$tmp/r1.err")
	rc=$?
	st_expect_rc "R1 detect_resolver（可达 ⇒ 给取值）" 0 "$rc"
	printf '%s\n' "$out" >"$tmp/r1.out"
	st_expect_ipv4 "R1 stdout = 单个合法 IPv4" "$out"
	st_expect_grep "R1 取值 = Current DNS Server" '^202\.38\.64\.18$' "$tmp/r1.out"
	st_expect_grep_rev "R1 stdout 无 warn 字样" 'warn' "$tmp/r1.out"
	st_expect_grep_rev "R1 stdout 无 [ 字符" '\[' "$tmp/r1.out"
	out=$(RESOLVECTL="$tmp/resolvectl-real" RESOLV_CONF="$tmp/resolv-ok" \
		DL_TCP53_PROBE="$tmp/probe-down" DL_DNS_ANSWER_PROBE="$tmp/probe-down" \
		WAIT_RESOLVER=0 detect_resolver 2>"$tmp/r1b.err")
	rc=$?
	st_expect_rc "R1b 全不通过 ⇒ rc=1（不再给未验证取值）" 1 "$rc"
	[ -z "$out" ] &&
		{ st_pass=$((st_pass + 1)); printf '    ✓ R1b stdout 为空（没有退回未验证首项）\n'; } ||
		{ st_fail=$((st_fail + 1)); printf '    ✗ R1b stdout 非空：%q\n' "$out"; }
	st_expect_grep "R1b 诊断走了 stderr" '没有任何已验证可达的 resolver' "$tmp/r1b.err"

	st_begin "R2 显式开启 + 探测全不通 ⇒ 不建表（rc=0 SKIP）；探测通过时规则文本无诊断污染"
	rm -f "$tmp/nftstate" "$tmp/state"
	DL_DNS_REDIRECT=1 DL_TCP53_PROBE="$tmp/probe-down" DL_DNS_ANSWER_PROBE="$tmp/probe-down" \
		DL_WAIT_RESOLVER=0 \
		DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-real" \
		DL_RESOLV_CONF="$tmp/resolv-ok" DL_ADB_USER='' \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		"$0" apply >"$tmp/o11" 2>&1
	st_expect_rc "R2 apply（探测全不通 ⇒ rc=0）" 0 "$?"
	[ ! -f "$tmp/nftstate" ] &&
		{ st_pass=$((st_pass + 1)); printf '    ✓ R2 未建表\n'; } ||
		{ st_fail=$((st_fail + 1)); printf '    ✗ R2 仍建了表（未验证兜底又回来了）\n'; }
	st_expect_grep "R2 明说没有已验证目标" '没有任何已验证可达的 resolver' "$tmp/o11"
	st_expect_grep "R2 state 落 SKIP" '^SKIP' "$tmp/state"
	rm -f "$tmp/nftstate" "$tmp/state"
	DL_DNS_REDIRECT=1 DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-real" \
		DL_RESOLV_CONF="$tmp/resolv-ok" DL_ADB_USER='' \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		"$0" apply >"$tmp/o11b" 2>&1
	st_expect_rc "R2b apply（验证通过）" 0 "$?"
	st_expect_grep "R2b 目标 = 已验证 resolver" 'dnat to 202\.38\.64\.18' "$tmp/nftstate"
	st_expect_grep_rev "R2b 规则文本无 [ 字符" '\[' "$tmp/nftstate"
	st_expect_grep_rev "R2b 规则文本无 warn" 'warn' "$tmp/nftstate"

	st_begin "R3 boot 窗口保真：无 Current DNS Server（首项 223.5.5.5）⇒ 重试等到 link，不落 223.5.5.5"
	rm -f "$tmp/nftstate" "$tmp/state" "$tmp/seq" "$tmp/pseq"
	DL_DNS_REDIRECT=1 DL_TCP53_PROBE="$tmp/probe-late" DL_DNS_ANSWER_PROBE="$tmp/probe-ok" \
		DL_WAIT_RESOLVER=30 DL_RESOLVER_POLL=1 \
		DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-seq" \
		DL_RESOLV_CONF="$tmp/resolv-stub-only" DL_ADB_USER='' \
		FAKE_RESOLVECTL_STATE="$tmp/seq" FAKE_PROBE_STATE="$tmp/pseq" FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		timeout -k 2 60 "$0" apply >"$tmp/o12" 2>&1
	st_expect_rc "R3 apply（重试后取到）" 0 "$?"
	st_expect_grep "R3 目标 = link 起来的 resolver" 'dnat to 202\.38\.64\.18' "$tmp/nftstate"
	st_expect_grep_rev "R3 未把 223.5.5.5 写进规则" '223\.5\.5\.5' "$tmp/nftstate"
	st_expect_grep "R3 记录了等待时长" '等了 [0-9]\+s' "$tmp/o12"
	st_expect_grep "R3 确实重探了一轮（候选表被读了 2 次）" '^2$' "$tmp/seq"

	st_begin "R4 显式开启 + TCP/53 通但拿不到 DNS 应答 ⇒ 判不可信、不建表、rc=0、state=SKIP（断言无 dnat 文本）"
	rm -f "$tmp/nftstate" "$tmp/state"
	DL_DNS_REDIRECT=1 DL_TCP53_PROBE="$tmp/probe-ok" DL_DNS_ANSWER_PROBE="$tmp/probe-down" \
		DL_WAIT_RESOLVER=0 \
		DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-real" \
		DL_RESOLV_CONF="$tmp/resolv-ok" DL_ADB_USER='' \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		"$0" apply >"$tmp/o13" 2>&1
	rc=$?
	st_expect_rc "R4 apply（无应答 ⇒ rc=0）" 0 "$rc"
	[ ! -f "$tmp/nftstate" ] &&
		{ st_pass=$((st_pass + 1)); printf '    ✓ R4 apply_nft_table 未被调用（夹具没收到 nft -f）\n'; } ||
		{ st_fail=$((st_fail + 1)); printf '    ✗ R4 仍建了表\n'; }
	st_expect_grep_rev "R4 日志/表里无 dnat 目标" 'dnat to ' "$tmp/o13"
	st_expect_grep "R4 打印 [skip]" '^\[skip\] ' "$tmp/o13"
	st_expect_grep "R4 state 首字段 = SKIP" '^SKIP' "$tmp/state"

	st_begin "R5 boot 形态：探针全红（DL_WAIT_EGRESS=2）⇒ rc=0 + [skip] + 清掉旧表（不是 failed）"
	printf 'table ip dl_dns_redirect {\n\tchain prerouting {\n\t\ttype nat hook prerouting priority dstnat; policy accept;\n\t\tiifname "dlh1001" ip saddr 10.177.0.2 udp dport 53 dnat to 223.5.5.5 comment "dl-cell-net v1"\n\t}\n}\n' >"$tmp/nftstate"
	rm -f "$tmp/state"
	DL_DNS_REDIRECT=1 DL_WAIT_EGRESS=2 DL_EGRESS_POLL=1 DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" \
		DL_ADB_USER='' DL_CELL_HOST_MARKER="$tmp/cellhost" \
		FAKE_ADB_SCENARIO=nodefault FAKE_NFT_STATE="$tmp/nftstate" \
		timeout -k 2 30 "$0" apply >"$tmp/o14" 2>&1
	rc=$?
	# 这条就是「把 skip 改回 return 1 必红」的判据：rc 必须 0
	st_expect_rc "R5 apply（boot 形态 ⇒ rc=0，改 rc=1 必红）" 0 "$rc"
	st_expect_grep "R5 打印 [skip]" '^\[skip\] ' "$tmp/o14"
	st_expect_grep "R5 journal 有 [warn]" '^\[warn\] ' "$tmp/o14"
	st_expect_grep_rev "R5 日志无 [FAIL]" '^\[FAIL\] ' "$tmp/o14"
	[ ! -f "$tmp/nftstate" ] &&
		{ st_pass=$((st_pass + 1)); printf '    ✓ R5 旧的劫持表已删除\n'; } ||
		{ st_fail=$((st_fail + 1)); printf '    ✗ R5 旧的劫持表仍在（会把 DNS 弄坏）\n'; }
	st_expect_grep "R5 state 首字段 = SKIP" '^SKIP' "$tmp/state"

	st_begin "R6 把「未验证兜底」加回去（脚本副本变形）⇒ 「建表目标 ∈ 已验证集合」断言必须红"
	rm -f "$tmp/nftstate" "$tmp/state"
	sed 's|if probe_tcp53 "\$c" && dns_answer_ok "\$c"; then|if true; then|' "$0" >"$tmp/mutant.sh"
	chmod 755 "$tmp/mutant.sh"
	grep -q 'if true; then' "$tmp/mutant.sh" &&
		{ st_pass=$((st_pass + 1)); printf '    ✓ R6 变形副本已注入未验证兜底\n'; } ||
		{ st_fail=$((st_fail + 1)); printf '    ✗ R6 变形注入失败（夹具与源码不同步）\n'; }
	DL_DNS_REDIRECT=1 DL_HOST_FIXTURE_ONLY=1 DL_TCP53_PROBE="$tmp/probe-down" \
		DL_DNS_ANSWER_PROBE="$tmp/probe-down" DL_WAIT_RESOLVER=0 \
		DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-empty" \
		DL_RESOLV_CONF="$tmp/resolv-unreach" DL_ADB_USER='' \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		timeout -k 2 60 "$tmp/mutant.sh" apply >"$tmp/o15" 2>&1
	st_expect_rc "R6 变形副本 apply 结束" 0 "$?"
	# 只允许「目标 ∈ 已验证集合」；此轮可信集合 = ∅ ⇒ 规则里出现任何 dnat 目标都算违例
	if [ -f "$tmp/nftstate" ] && grep -q 'dnat to 223\.5\.5\.5' "$tmp/nftstate"; then
		st_pass=$((st_pass + 1)); printf '    ✓ R6 变形副本确实写了未验证的 223.5.5.5 ⇒ 该断言能抓到兜底\n'
	else
		st_fail=$((st_fail + 1)); printf '    ✗ R6 变形副本没写未验证目标 —— 夹具已不能复现兜底（断言失效）\n'
	fi
	rm -f "$tmp/nftstate" "$tmp/state"

	st_begin "R7 裸 IP 绿 + DNS 红（启用模式）⇒ 仍必须建表；收尾 check 的红不算 apply 失败"
	# 真机形态（2026-12-03 18:17）：两条裸 IP 探针绿，第三条 captive 端点因 cell 的 netd resolver
	# 首项不可达（223.5.5.5）时而解析失败 ⇒ 这是**启用旁路的前提**，不是拒绝建表的理由。
	rm -f "$tmp/nftstate" "$tmp/state"
	DL_DNS_REDIRECT=1 DL_WAIT_EGRESS=2 DL_EGRESS_POLL=1 \
		DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-real" \
		DL_RESOLV_CONF="$tmp/resolv-ok" DL_ADB_USER='' \
		FAKE_ADB_SCENARIO=dnsred FAKE_NFT_STATE="$tmp/nftstate" \
		timeout -k 2 60 "$0" apply >"$tmp/o17" 2>&1
	rc=$?
	st_expect_rc "R7 apply（DNS 探针红 ⇒ rc=0）" 0 "$rc"
	st_expect_grep "R7 前置只 gate 裸 IP：2/2 绿即进下一步" '裸 IP 探针 2/2 绿' "$tmp/o17"
	[ -f "$tmp/nftstate" ] &&
		{ st_pass=$((st_pass + 1)); printf '    ✓ R7 表被建（DNS 红没有拦住建表）\n'; } ||
		{ st_fail=$((st_fail + 1)); printf '    ✗ R7 表未建：把三连当 gate 了（循环依赖回来了）\n'; }
	# 断言：dnat 目标 ∈ 本轮已验证集合（= {202.38.64.18}，由 resolvectl-real + probe-ok 验证）
	if [ "$(grep -o 'dnat to [0-9.]*' "$tmp/nftstate" 2>/dev/null | awk '{print $3}' | sort -u | tr '\n' ' ')" = "202.38.64.18 " ]; then
		st_pass=$((st_pass + 1)); printf '    ✓ R7 dnat 目标 = 已验证集合里的 202.38.64.18\n'
	else
		st_fail=$((st_fail + 1)); printf '    ✗ R7 dnat 目标不在已验证集合：%s\n' "$(grep -o 'dnat to [0-9.]*' "$tmp/nftstate" 2>/dev/null | tr '\n' ' ')"
	fi
	st_expect_grep_rev "R7 未把不可达的 223.5.5.5 写进规则" '223\.5\.5\.5' "$tmp/nftstate"
	st_expect_grep "R7 收尾 check 把 DNS 红报出来了（1/3）" '② FAIL：1/3' "$tmp/o17"
	st_expect_grep "R7 journal 明说红不算 apply 失败" '不算 apply 失败' "$tmp/o17"
	st_expect_grep "R7 state 首行仍是 OK（表已建）" '^OK' "$tmp/state"
	st_expect_grep "R7 state 追加 CHECK=red 行" '^CHECK.*CHECK=red' "$tmp/state"
	DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_ADB_USER='' DL_CELL_HOST_MARKER="$tmp/cellhost" \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		"$0" check >"$tmp/o17b" 2>&1
	st_expect_grep "R7 check 回读收尾判据（不在 journal 里）" 'apply 收尾判据：CHECK=red' "$tmp/o17b"
	st_expect_grep "R7 check 给出补跑命令" '补跑一条：systemctl restart droidloom-cell-net$' "$tmp/o17b"

	st_begin "R7b 变异：把「三连探针当 gate」改回去 ⇒ 同夹具下必须红（不建表 + SKIP）"
	rm -f "$tmp/nftstate" "$tmp/state"
	sed 's|if \[ "$pass" = 2 \]; then|if [ "$pass" = 2 ] \&\& probe_cell "toybox nc -w 5 $PROBE_HTTP_HOST $PROBE_HTTP_PORT </dev/null"; then|' \
		"$0" >"$tmp/mutant-gate.sh"
	chmod 755 "$tmp/mutant-gate.sh"
	grep -q '\[ "$pass" = 2 \] && probe_cell' "$tmp/mutant-gate.sh" &&
		{ st_pass=$((st_pass + 1)); printf '    ✓ R7b 变形副本已把三连改回 gate\n'; } ||
		{ st_fail=$((st_fail + 1)); printf '    ✗ R7b 变形注入失败（夹具与源码不同步）\n'; }
	DL_DNS_REDIRECT=1 DL_WAIT_EGRESS=2 DL_EGRESS_POLL=1 \
		DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-real" \
		DL_RESOLV_CONF="$tmp/resolv-ok" DL_ADB_USER='' \
		FAKE_ADB_SCENARIO=dnsred FAKE_NFT_STATE="$tmp/nftstate" \
		timeout -k 2 60 "$tmp/mutant-gate.sh" apply >"$tmp/o17c" 2>&1
	st_expect_rc "R7b 变形副本 apply 结束（仍 rc=0）" 0 "$?"
	st_expect_grep "R7b 变形副本走 [skip]" '^\[skip\] ' "$tmp/o17c"
	[ ! -f "$tmp/nftstate" ] &&
		{ st_pass=$((st_pass + 1)); printf '    ✓ R7b 变形副本不建表 ⇒ R7 的「表被建」断言确实在护这道闸\n'; } ||
		{ st_fail=$((st_fail + 1)); printf '    ✗ R7b 变形副本也建了表 —— R7 断言失效\n'; }
	st_expect_grep "R7b 变形副本 state 首行 = SKIP" '^SKIP' "$tmp/state"
	rm -f "$tmp/nftstate" "$tmp/state"

	st_begin "R8 宿主上裸跑（无该 serial、本机不是 cell 宿主）⇒ 提示两种正确用法"
	DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_ADB_USER='' DL_CELL_HOST_MARKER="$tmp/no-such-host" \
		FAKE_ADB_SCENARIO=noadm FAKE_NFT_STATE="$tmp/nftstate" \
		"$0" check >"$tmp/o16" 2>&1
	rc=$?
	st_expect_rc "R8 check（看不到 serial）" 1 "$rc"
	st_expect_grep "R8 提示在平板上跑" 'ssh root@192\.168\.7\.1 /usr/local/sbin/droidloom-cell-net\.sh check' "$tmp/o16"
	st_expect_grep "R8 提示 DL_ADB 包装器" 'DL_ADB=/tmp/adb-elden DL_NFT=/tmp/nft-elden' "$tmp/o16"
	st_expect_grep_rev "R8 不走「cell 没起」分支" 'systemctl --user start droidloom.service' "$tmp/o16"

	# ---- 2026-12-12 r87：step 1 超时加固的回归组（T*）。改前形态 = adb 阻塞多久就卡多久。
	# 负例替身 = `sleep 200`（任务书原文口径），正例 = 立即成功，边界 = 预算耗尽不得无限循环。
	printf '#!/bin/bash\nsleep 200\n' >"$tmp/adb-sleep200"
	printf '#!/bin/bash\nexec sleep 1000\n' >"$tmp/adb-hang"
	chmod 755 "$tmp/adb-sleep200" "$tmp/adb-hang"

	st_begin "T1 负例（缩放版）：adb = sleep 200，预算 10s ⇒ 挂钟有界退出 + [skip] + rc=0"
	rm -f "$tmp/nftstate" "$tmp/state"
	t0=$(date +%s)
	DL_ADB="$tmp/adb-sleep200" DL_NFT="$tmp/nft" DL_ADB_USER='' \
		DL_WAIT_EGRESS=10 DL_EGRESS_POLL=1 DL_CELL_HOST_MARKER="$tmp/cellhost" \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		timeout -k 2 120 "$0" apply >"$tmp/t1" 2>&1
	rc=$?
	t1=$(date +%s)
	st_expect_rc "T1 apply（adb 阻塞替身 ⇒ rc=0）" 0 "$rc"
	st_expect_grep "T1 打印 [skip]" '^\[skip\] ' "$tmp/t1"
	st_expect_grep "T1 journal 记录挂钟读数" '等满 10s（挂钟 ' "$tmp/t1"
	printf '    · T1 实测挂钟 = %ss（预算 10s；同口径改前 = 200s+）\n' "$((t1 - t0))"
	[ $((t1 - t0)) -le 30 ] &&
		{ st_pass=$((st_pass + 1)); printf '    ✓ T1 挂钟 %ss ≤ 30s（预算 + 单次 kill 宽限）\n' "$((t1 - t0))"; } ||
		{ st_fail=$((st_fail + 1)); printf '    ✗ T1 挂钟 %ss 超出预算\n' "$((t1 - t0))"; }

	st_begin "T2 正例：adb 立即返回成功 ⇒ 走正常分支（裸 IP 2/2 绿，不 [skip]）"
	rm -f "$tmp/nftstate" "$tmp/state"
	t0=$(date +%s)
	DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_ADB_USER='' \
		DL_WAIT_EGRESS=10 DL_EGRESS_POLL=1 DL_CELL_HOST_MARKER="$tmp/cellhost" \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		timeout -k 2 60 "$0" apply >"$tmp/t2" 2>&1
	rc=$?
	t1=$(date +%s)
	st_expect_rc "T2 apply" 0 "$rc"
	st_expect_grep "T2 走正常分支" '裸 IP 探针 2/2 绿' "$tmp/t2"
	st_expect_grep "T2 步 1 报「就绪」" '^\[ ok \] cell adb 就绪' "$tmp/t2"
	st_expect_grep_rev "T2 不打印 [skip]" '^\[skip\] ' "$tmp/t2"
	printf '    · T2 实测挂钟 = %ss（立即成功 ⇒ 不耗预算）\n' "$((t1 - t0))"

	st_begin "T3 边界：EGRESS_WAIT=0 与 adb 恒挂（ADB_TIMEOUT=1）都不得无限循环"
	rm -f "$tmp/nftstate" "$tmp/state"
	t0=$(date +%s)
	DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_ADB_USER='' \
		DL_WAIT_EGRESS=0 DL_EGRESS_POLL=1 DL_CELL_HOST_MARKER="$tmp/cellhost" \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		timeout -k 2 30 "$0" apply >"$tmp/t3a" 2>&1
	rc=$?
	t1=$(date +%s)
	st_expect_rc "T3a apply（预算 0 ⇒ 立刻收手）" 0 "$rc"
	st_expect_grep "T3a 打印 [skip]" '^\[skip\] ' "$tmp/t3a"
	printf '    · T3a 实测挂钟 = %ss（预算 0）\n' "$((t1 - t0))"
	[ $((t1 - t0)) -le 10 ] &&
		{ st_pass=$((st_pass + 1)); printf '    ✓ T3a 预算 0 不进入循环\n'; } ||
		{ st_fail=$((st_fail + 1)); printf '    ✗ T3a 预算 0 仍耗 %ss\n' "$((t1 - t0))"; }
	rm -f "$tmp/nftstate" "$tmp/state"
	t0=$(date +%s)
	DL_ADB="$tmp/adb-hang" DL_ADB_TIMEOUT=1 DL_NFT="$tmp/nft" DL_ADB_USER='' \
		DL_WAIT_EGRESS=5 DL_EGRESS_POLL=1 DL_CELL_HOST_MARKER="$tmp/cellhost" \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		timeout -k 2 60 "$0" apply >"$tmp/t3b" 2>&1
	rc=$?
	t1=$(date +%s)
	st_expect_rc "T3b apply（adb 恒挂 ⇒ rc=0）" 0 "$rc"
	st_expect_grep "T3b 打印 [skip]" '^\[skip\] ' "$tmp/t3b"
	printf '    · T3b 实测挂钟 = %ss（预算 5s，单次 adb 上限 1s）\n' "$((t1 - t0))"
	[ $((t1 - t0)) -le 20 ] &&
		{ st_pass=$((st_pass + 1)); printf '    ✓ T3b 恒挂替身也在预算内收手\n'; } ||
		{ st_fail=$((st_fail + 1)); printf '    ✗ T3b 耗了 %ss\n' "$((t1 - t0))"; }

	if [ "${DL_SELFTEST_FULL:-0}" = 1 ]; then
		st_begin "T1b 负例（保真尺度）：adb = sleep 200，预算 300s（生产默认；需 ~5 min）"
		rm -f "$tmp/nftstate" "$tmp/state"
		t0=$(date +%s)
		DL_ADB="$tmp/adb-sleep200" DL_NFT="$tmp/nft" DL_ADB_USER='' \
			DL_WAIT_EGRESS=300 DL_CELL_HOST_MARKER="$tmp/cellhost" \
			FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
			timeout -k 2 400 "$0" apply >"$tmp/t1b" 2>&1
		rc=$?
		t1=$(date +%s)
		st_expect_rc "T1b apply（保真尺度 ⇒ rc=0）" 0 "$rc"
		st_expect_grep "T1b 打印 [skip]" '^\[skip\] ' "$tmp/t1b"
		st_expect_grep "T1b journal 记录挂钟读数" '等满 300s（挂钟 ' "$tmp/t1b"
		printf '    · T1b 实测挂钟 = %ss（预算 300s；改前同口径 133 s/次 × 无穷 = systemd 480 s 强杀）\n' "$((t1 - t0))"
		[ $((t1 - t0)) -le 315 ] &&
			{ st_pass=$((st_pass + 1)); printf '    ✓ T1b 挂钟 %ss ≤ 315s\n' "$((t1 - t0))"; } ||
			{ st_fail=$((st_fail + 1)); printf '    ✗ T1b 挂钟 %ss 超 315s\n' "$((t1 - t0))"; }
	else
		printf '    – T1b 跳过：设 DL_SELFTEST_FULL=1 跑保真尺度（预算 300s，约 5 min）\n'
	fi

	printf '\nselftest 结果：%d 通过 / %d 失败\n' "$st_pass" "$st_fail"
	[ "$st_fail" = 0 ] && { say "SELFTEST PASS"; return 0; } || { say "SELFTEST FAIL"; return 1; }
}

# ---------------------------------------------------------------- main

case "${1:-check}" in
apply) cmd_apply ;;
check) cmd_check ;;
revert) cmd_revert ;;
--selftest | selftest) selftest ;;
-h | --help) sed -n '2,60p' "$0" ;;
*) say "用法：$0 [apply|check|revert|--selftest]（无参数默认 check）" >&2; exit 2 ;;
esac
