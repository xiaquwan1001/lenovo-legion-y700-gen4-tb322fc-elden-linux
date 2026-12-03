#!/bin/bash
# droidloom-cell-net.sh — droidloom cell「出网」加固件（主机侧出件；设备上跑一次 apply，unit 负责跨重启）
#
# 机制一句话：把 droidloom cell（netns droidloom-u1001，cell IP 10.177.0.2，宿主侧 veth dlh1001）
# 的 53 端口 dnat 到宿主的**真实可达 resolver**，并确保 cell 内 "Droidloom" 网络处于已连状态；
# nft 规则落在**独立表** `ip dl_dns_redirect`（绝不写进 `droidloom_u1001*`：那两张表由
# droidloom-supervisor 拥有，cell stop 时整表删除）。
#
# 为什么是「补齐/加固」而不是「修复」：cell 出网本身已通（2026-12-03 实测 cell→202.38.64.18
# ICMP 1/1、TCP/53 与 captive 端点 TCP/80 均 0）——真正的未知是它能否跨重启/跨 wlan0 重连保持。
# 本件就是那条保持链。判据纠错与实测输出见 reports/droidloom-cell-net-persist-20261203.md。
#
# 用法（宿主 = 平板 eleden，root）：
#   scripts/droidloom-cell-net.sh            # 默认 = check（三连判据，只读）
#   scripts/droidloom-cell-net.sh apply      # 幂等：等 cell adb → 独立 nft 表 → cell wifi
#   scripts/droidloom-cell-net.sh check      # ① 默认路由（main + table wlan0）② 出网探针 ③ adb device
#   scripts/droidloom-cell-net.sh revert     # 删独立 nft 表；cell 侧不写 /data ⇒ 无需撤
#   scripts/droidloom-cell-net.sh --selftest # 离线自检（假 adb/nft/探测夹具，不碰设备）
#
# check 的两个正确用法（cell 的 10.177.0.2:5555 只在平板自己的网络里可达）：
#   ① 在平板上跑：ssh root@192.168.7.1 /usr/local/sbin/droidloom-cell-net.sh check
#   ② 在宿主跑、把 adb/nft 指到 ssh 包装器：DL_ADB=/tmp/adb-elden DL_NFT=/tmp/nft-elden …check
#   （宿主上裸跑必然 `[FAIL] 前置：10.177.0.2:5555 不在 adb devices`——诚实 FAIL，脚本会打印这两条用法）
#
# 输出约定（2026-12-03 重 boot FAIL 的根因）：**诊断一律 stderr，只有最终取值走 stdout**。
#   取值函数（detect_resolver）的 stdout 只允许一个 IPv4；`$()` 抓取值时因此不会被 `[warn] …` 污染。
#
# 安装（父代理设备窗；设备上没有仓库检出，脚本落 /usr/local/sbin —— 与 rootfs/elden-adsp.service
#   的 /usr/local/sbin/elden-start-adsp 同口径）：
#   scripts/device-ctl put scripts/droidloom-cell-net.sh /usr/local/sbin/droidloom-cell-net.sh --mode 755
#   scripts/device-ctl put scripts/systemd/droidloom-cell-net.service \
#       /etc/systemd/system/droidloom-cell-net.service --mode 644 --owner root:root
#   ssh root@192.168.7.1 'systemctl daemon-reload && systemctl enable --now droidloom-cell-net.service'
#
# 回退（一条命令 + 一条清理）：
#   systemctl disable --now droidloom-cell-net.service && rm -f /etc/systemd/system/droidloom-cell-net.service \
#     && systemctl daemon-reload            # ExecStop 已顺手删 nft 表
#
# 环境覆盖（也用于 --selftest 夹具）：DL_SERIAL DL_IFACE DL_CELL_IP DL_SSID DL_SECURITY
#   DL_ADB DL_NFT DL_RESOLVECTL DL_RESOLV_CONF DL_RESOLVER DL_ADB_USER DL_WAIT_ADB DL_WAIT_POLL
#   DL_CONNECT_TRIES DL_CONNECT_WAIT DL_WAIT_RESOLVER DL_RESOLVER_POLL DL_TCP53_PROBE
#   DL_STATE_FILE DL_CELL_HOST_MARKER
#
# 硬边界：本脚本对设备（cell / 宿主内核）只做三件事——加/删自己那张 nft 表、`cmd wifi connect-network`
#   重新启用**已存在**的 "Droidloom" 网络、`adb connect` 自己那条端点。不改 /etc、不装包、不重启。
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
WAIT_ADB=${DL_WAIT_ADB:-180}
WAIT_POLL=${DL_WAIT_POLL:-3}
CONNECT_TRIES=${DL_CONNECT_TRIES:-3}
CONNECT_WAIT=${DL_CONNECT_WAIT:-5}
# boot 期 resolvectl 常常还没有 `Current DNS Server`（wlan0 未起），候选表首项会落到全局
# `DNS Servers` 的 223.5.5.5 —— 本网封校外 DNS（PITFALLS #831）⇒ 必须**有界重试**等 link 起来，
# 而不是拿第一个候选直接建表。
WAIT_RESOLVER=${DL_WAIT_RESOLVER:-30}
RESOLVER_POLL=${DL_RESOLVER_POLL:-5}
# SKIP 建表的原因落这个文件，`check` 的 info 行从它取理由（/run 在重启后自清）
STATE_FILE=${DL_STATE_FILE:-/run/droidloom-cell-net.state}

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

is_ipv4() { printf '%s' "$1" | grep -qE '^([0-9]{1,3}\.){3}[0-9]{1,3}$'; }

# 本机是不是 cell 宿主（= 平板自己）。宿主上跑 check 时用它区分「cell 没起」与「看错机器」。
on_cell_host() {
	if [ -n "${DL_CELL_HOST_MARKER:-}" ]; then [ -e "$DL_CELL_HOST_MARKER" ]; return; fi
	[ -e /etc/droidloom/cell.json ] || command -v droidloomctl >/dev/null 2>&1
}

# ---------------------------------------------------------------- 基本动作

adb_run() {
	if [ "$(id -u)" = 0 ] && [ -n "$ADB_USER" ] && command -v runuser >/dev/null 2>&1; then
		runuser -u "$ADB_USER" -- "$ADB" "$@" 2>&1
	else
		"$ADB" "$@" 2>&1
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
	st=$("$RESOLVECTL" status 2>/dev/null)
	{
		printf '%s\n' "$st" | sed -n 's/.*Current DNS Server:[[:space:]]*//p'
		printf '%s\n' "$st" | sed -n 's/.*DNS Servers:[[:space:]]*//p'
		[ -r "$RESOLV_CONF" ] && sed -n 's/^nameserver[[:space:]]\+//p' "$RESOLV_CONF"
	} | tr -s ' \t' '\n' |
		grep -E '^([0-9]{1,3}\.){3}[0-9]{1,3}$' |
		grep -vE '^(127\.|0\.0\.0\.0$|169\.254\.|10\.177\.)' |
		awk '!seen[$0]++'
}

# 取一个 resolver。stdout **只输出一个 IPv4**（唯一被 `$()` 抓的东西）；所有诊断走 stderr。
# 语义：① 候选表里第一个 TCP/53 通的胜出（有界重试 WAIT_RESOLVER，等 boot 期 link 起来）；
#       ② 等满了都不通 ⇒ 退回候选表首项（= 宿主配置的第一个非 stub 服务器，未验证）；
#       ③ 一个候选都没有 ⇒ rc=1（调用方据此 SKIP 建表，不 FAIL unit）。
# 为什么不用全局变量回传「可达/未验证」：函数在 `$()` 里跑 = 子 shell，赋值传不回父进程；
# 调用方改用「拿到值后再 probe 一次」自己判（见 cmd_apply）。
detect_resolver() {
	if [ -n "${DL_RESOLVER:-}" ]; then
		printf '%s\n' "$DL_RESOLVER"
		return 0
	fi
	local first='' c waited=0
	while :; do
		first=''
		for c in $(resolver_candidates); do
			[ -n "$first" ] || first=$c
			if probe_tcp53 "$c"; then
				info "TCP/53 通：$c（等了 ${waited}s）" >&2
				printf '%s\n' "$c"
				return 0
			fi
		done
		[ "$waited" -ge "$WAIT_RESOLVER" ] && break
		sleep "$RESOLVER_POLL"
		waited=$((waited + RESOLVER_POLL))
	done
	if [ -n "$first" ]; then
		warn "没有探测到可达 resolver：TCP/53 全不通（等了 ${WAIT_RESOLVER}s），退回宿主配置里的第一个非 stub 服务器 $first（未验证可达）" >&2
		printf '%s\n' "$first"
		return 0
	fi
	warn "宿主配置里没有任何非 stub resolver 候选（resolvectl status 与 $RESOLV_CONF 都空/全被过滤，等了 ${WAIT_RESOLVER}s）" >&2
	return 1
}

# ---------------------------------------------------------------- apply

nft_table_dump() { "$NFT" list table ip "$TABLE" 2>/dev/null; }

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
	"$NFT" delete table ip "$TABLE" 2>/dev/null
	if printf '%s\n' "$desired" | "$NFT" -f - 2>&1; then
		ok "nft 表 ip $TABLE 已建立：iifname \"$IFACE\" saddr $CELL_IP udp/tcp 53 → dnat $resolver"
		return 0
	fi
	bad "nft 表建立失败"
	return 1
}

wait_cell() {
	local t=0
	adb_run start-server >/dev/null 2>&1
	while [ "$t" -lt "$WAIT_ADB" ]; do
		adb_run connect "$SERIAL" >/dev/null 2>&1
		if adb_run devices | awk -v s="$SERIAL" '$1==s && $2=="device"' | grep -q .; then
			ok "cell adb 端点就绪：$SERIAL device（等了 ${t}s）"
			return 0
		fi
		sleep "$WAIT_POLL"
		t=$((t + WAIT_POLL))
	done
	bad "等不到 cell adb 端点 $SERIAL（上限 ${WAIT_ADB}s）"
	warn "cell 大概率没在跑；先起 cell 再来："
	say  "         droidloomctl status            # 应显示 'Android is ready'"
	say  "         su - xuqianhui1001 -c 'systemctl --user start droidloom.service'"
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

# SKIP 建表：DNS 重定向只是加固，不是 cell 出网的必要条件（实测重 boot 后无此表探针仍 3/3 通）。
# 因此「没有可用 dnat 目标」必须让 unit 保持 active（rc=0），并把理由同时写进 journal、state 文件与 `check` 的 info 行。
skip_nft() {
	local why=$1
	skip "$why"
	info "SKIP 合理性：DNS 重定向只是加固，不是出网必要条件（重 boot 后无此表，cell 探针仍 3/3 通）"
	info "本 unit 仍记 active（不是 FAIL）；宿主网络就绪后补表 = systemctl restart droidloom-cell-net.service"
	if ! printf 'SKIP\t%s\t%s\n' "$(date -Is 2>/dev/null || echo unknown)" "$why" >"$STATE_FILE" 2>/dev/null; then
		warn "写不进 SKIP 状态文件 $STATE_FILE（不影响本次结果；check 会按「表不在」报）"
	fi
	return 0
}

cmd_apply() {
	local resolver='' why='' unverified=0 rc=0
	step "0/3 等 cell adb 端点"
	wait_cell || return 1

	step "1/3 探测宿主可达 resolver（有界重试 ${WAIT_RESOLVER}s，每 ${RESOLVER_POLL}s 重探）"
	if resolver=$(detect_resolver); then
		if [ -n "${DL_RESOLVER:-}" ]; then
			why='DL_RESOLVER 显式指定（不做探测）'
		elif probe_tcp53 "$resolver"; then
			why='TCP/53 探测通过'
		else
			unverified=1
			why="TCP/53 全不通（等满 ${WAIT_RESOLVER}s），退回宿主配置里的第一个非 stub 服务器——未验证可达"
		fi
		ok "resolver = $resolver（$why）"
	else
		resolver=''
	fi

	step "2/3 独立 nft 表（ip $TABLE）"
	if [ -z "$resolver" ]; then
		skip_nft "宿主没有任何非 stub resolver 候选（resolvectl status 与 $RESOLV_CONF 都空/全被过滤，等满 ${WAIT_RESOLVER}s）⇒ 无可用的 dnat 目标"
	elif apply_nft_table "$resolver"; then
		if [ "$unverified" = 1 ]; then
			warn "dnat 目标是**未验证可达**的 $resolver：宿主网络就绪后 restart 本 unit 让目标回到探测路径"
			if ! printf 'UNVERIFIED\t%s\t%s\t%s\n' "$(date -Is 2>/dev/null || echo unknown)" "$resolver" "$why" >"$STATE_FILE" 2>/dev/null; then
				warn "写不进状态文件 $STATE_FILE（不影响本次结果）"
			fi
		else
			rm -f "$STATE_FILE" 2>/dev/null
		fi
	else
		warn "回退：$NFT delete table ip $TABLE 2>/dev/null; systemctl stop droidloom-cell-net.service"
		return 1
	fi

	step "3/3 cell 侧 wifi 网络（$SSID / $SECURITY）"
	ensure_cell_wifi || {
		warn "回退：$NFT delete table ip $TABLE 2>/dev/null（nft 部分）；cell 侧无写入可撤"
		return 1
	}

	step "收尾：跑一遍 check"
	cmd_check
	rc=$?
	[ "$rc" = 0 ] && ok "apply 完成，三连全绿" || warn "apply 已落盘但 check 未全绿（rc=$rc），见上"
	return "$rc"
}

# ---------------------------------------------------------------- check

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
		info "nft 表 ip $TABLE 在：$(printf '%s\n' "$line" | grep -o 'dnat to [0-9.]*' | sort -u | tr '\n' ' ')"
		if [ -r "$STATE_FILE" ] && grep -q '^UNVERIFIED' "$STATE_FILE"; then
			info "dnat 目标未验证可达（apply 当轮 TCP/53 全不通）：$(cut -f3- "$STATE_FILE" 2>/dev/null)"
			info "宿主网络就绪后补验 = systemctl restart droidloom-cell-net.service"
		fi
	elif [ -r "$STATE_FILE" ]; then
		info "nft 表 ip $TABLE 不在：apply 本轮 SKIP（理由：$(cut -f2- "$STATE_FILE" 2>/dev/null)）"
		info "SKIP 不阻塞出网（DNS 重定向只是加固）；宿主网络就绪后补表 = systemctl restart droidloom-cell-net.service"
	else
		info "nft 表 ip $TABLE 不在（apply / unit 未跑，或已被 revert）"
	fi

	[ "$rc" = 0 ] && ok "check 全绿（① 路由 ② 出网 ③ adb）" || bad "check 有红项（rc=$rc）"
	return "$rc"
}

# ---------------------------------------------------------------- revert

cmd_revert() {
	step "删除独立 nft 表 ip $TABLE"
	rm -f "$STATE_FILE" 2>/dev/null
	if "$NFT" list table ip "$TABLE" >/dev/null 2>&1; then
		if "$NFT" delete table ip "$TABLE"; then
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
	local rc out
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
	: >"$tmp/cellhost"

	# selftest 全局夹具默认：探测恒通（离线可判，不依赖真网络）、SKIP 状态文件落 tmp
	export DL_TCP53_PROBE="$tmp/probe-ok" DL_STATE_FILE="$tmp/state"

	say "selftest：假 adb/nft/探测夹具（tmp=$tmp），不碰设备、不碰内核"
	st_begin "S0 真 nft 语法预检（-c 空跑，不落内核）"
	if printf 'table ip dl_dns_redirect { }\n' | "$NFT" -c -f - >/dev/null 2>&1; then
		printf 'table ip %s {\n\tchain prerouting {\n\t\ttype nat hook prerouting priority dstnat; policy accept;\n\t\tiifname "%s" ip saddr %s udp dport 53 dnat to 202.38.64.18 comment "%s"\n\t\tiifname "%s" ip saddr %s tcp dport 53 dnat to 202.38.64.18 comment "%s"\n\t}\n}\n' \
			"$TABLE" "$IFACE" "$CELL_IP" "$TAG" "$IFACE" "$CELL_IP" "$TAG" | "$NFT" -c -f - >"$tmp/nftc" 2>&1
		st_expect_rc "S0 nft -c 语法" 0 "$?"
	else
		printf '    – 跳过：本机 nft 不可用或无权限（非 root）；设备上 root 跑 --selftest 会生效\n'
	fi

	st_begin "P1 apply 冷启动（可达 resolver + 连通 cell）⇒ rc=0 且写出 2 条 dnat"
	rm -f "$tmp/nftstate"
	DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-real" \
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

	st_begin "P2 再 apply（幂等：不叠加、不报错、rc=0）"
	DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-real" \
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

	st_begin "S1 宿主无任何非 stub 候选 ⇒ SKIP：rc=0（unit 仍 active）、不写表、理由落 journal+state"
	rm -f "$tmp/nftstate" "$tmp/state"
	DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-empty" \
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

	st_begin "N3 cell adb 端点始终不在 ⇒ apply 超时 FAIL，不写表"
	rm -f "$tmp/nftstate" "$tmp/state"
	DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-real" \
		DL_RESOLV_CONF="$tmp/resolv-ok" DL_ADB_USER='' DL_WAIT_ADB=2 DL_WAIT_POLL=1 \
		DL_CELL_HOST_MARKER="$tmp/cellhost" \
		FAKE_ADB_SCENARIO=noadm FAKE_NFT_STATE="$tmp/nftstate" \
		timeout -k 2 30 "$0" apply >"$tmp/o8" 2>&1
	rc=$?
	st_expect_rc "N3 apply（无 cell）" 1 "$rc"
	st_expect_grep "N3 打印起 cell 的提示" 'systemctl --user start droidloom.service' "$tmp/o8"
	[ ! -f "$tmp/nftstate" ] &&
		{ st_pass=$((st_pass + 1)); printf '    ✓ N3 未写 nft 表\n'; } ||
		{ st_fail=$((st_fail + 1)); printf '    ✗ N3 失败后仍写了表\n'; }

	st_begin "N4 表已存在但 dnat 目标不是本次 resolver ⇒ 重建（不叠加、不残留旧目标）"
	printf 'table ip dl_dns_redirect {\n\tchain prerouting {\n\t\ttype nat hook prerouting priority dstnat; policy accept;\n\t\tiifname "dlh1001" ip saddr 10.177.0.2 udp dport 53 dnat to 202.38.64.56 comment "dl-cell-net v1"\n\t}\n}\n' >"$tmp/nftstate"
	DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-real" \
		DL_RESOLV_CONF="$tmp/resolv-ok" DL_ADB_USER='' \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		"$0" apply >"$tmp/o9" 2>&1
	st_expect_rc "N4 apply（旧目标）" 0 "$?"
	st_expect_grep "N4 新目标生效" 'dnat to 202.38.64.18' "$tmp/nftstate"
	st_expect_grep_rev "N4 旧目标已清" 'dnat to 202.38.64.56' "$tmp/nftstate"

	st_begin "P5 resolver 探测走裸命令名（PATH 查找）+ resolv.conf 只有 stub ⇒ 仍取到真 resolver"
	mkdir -p "$tmp/bin" && cp "$tmp/resolvectl-real" "$tmp/bin/resolvectl"
	rm -f "$tmp/nftstate"
	PATH="$tmp/bin:$PATH" DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL=resolvectl \
		DL_RESOLV_CONF="$tmp/resolv-stub-only" DL_ADB_USER='' \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		"$0" apply >"$tmp/o10" 2>&1
	st_expect_rc "P5 apply（宿命令名 resolvectl）" 0 "$?"
	if grep -qE 'resolver = (202\.38\.64\.18|223\.5\.5\.5)' "$tmp/o10"; then
		st_pass=$((st_pass + 1)); printf '    ✓ P5 探测到 resolver（不是 127.0.0.53 stub）\n'
	else
		st_fail=$((st_fail + 1)); printf '    ✗ P5 未探测到 resolver（resolv.conf 只有 stub 时走 resolvectl）\n'
		sed 's/^/        | /' "$tmp/o10"
	fi

	# ---- 2026-12-03 重 boot FAIL 的回归组（R*）：把 `>&2` 去掉就会红 ----
	st_begin "R1 回归（主 bug）：探测全不通时 stdout 只允许一个 IPv4，诊断不得进 stdout"
	out=$(DL_TCP53_PROBE="$tmp/probe-down" DL_RESOLVECTL="$tmp/resolvectl-real" \
		DL_RESOLV_CONF="$tmp/resolv-ok" DL_WAIT_RESOLVER=0 detect_resolver 2>"$tmp/r1.err")
	rc=$?
	st_expect_rc "R1 detect_resolver（全不通仍给取值）" 0 "$rc"
	printf '%s\n' "$out" >"$tmp/r1.out"
	st_expect_ipv4 "R1 stdout = 单个合法 IPv4" "$out"
	st_expect_grep "R1 取值 = 宿主配置首项" '^202\.38\.64\.18$' "$tmp/r1.out"
	st_expect_grep "R1 诊断走了 stderr" 'TCP/53 全不通' "$tmp/r1.err"
	st_expect_grep_rev "R1 stdout 无 warn 字样" 'warn' "$tmp/r1.out"
	st_expect_grep_rev "R1 stdout 无 [ 字符" '\[' "$tmp/r1.out"

	st_begin "R2 探测全不通 ⇒ apply 退回宿主配置首项建表，规则文本无诊断污染"
	rm -f "$tmp/nftstate" "$tmp/state"
	DL_TCP53_PROBE="$tmp/probe-down" DL_WAIT_RESOLVER=0 \
		DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-real" \
		DL_RESOLV_CONF="$tmp/resolv-ok" DL_ADB_USER='' \
		FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		"$0" apply >"$tmp/o11" 2>&1
	st_expect_rc "R2 apply（探测全不通）" 0 "$?"
	st_expect_grep "R2 目标 = 宿主配置首项" 'dnat to 202\.38\.64\.18' "$tmp/nftstate"
	st_expect_grep_rev "R2 规则文本无 [ 字符" '\[' "$tmp/nftstate"
	st_expect_grep_rev "R2 规则文本无 warn" 'warn' "$tmp/nftstate"
	st_expect_grep "R2 明说目标未验证可达" '未验证可达' "$tmp/o11"

	st_begin "R3 boot 窗口保真：无 Current DNS Server（首项 223.5.5.5）⇒ 重试等到 link，不退回 223.5.5.5"
	rm -f "$tmp/nftstate" "$tmp/state" "$tmp/seq" "$tmp/pseq"
	DL_TCP53_PROBE="$tmp/probe-late" DL_WAIT_RESOLVER=30 DL_RESOLVER_POLL=1 \
		DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_RESOLVECTL="$tmp/resolvectl-seq" \
		DL_RESOLV_CONF="$tmp/resolv-stub-only" DL_ADB_USER='' \
		FAKE_RESOLVECTL_STATE="$tmp/seq" FAKE_PROBE_STATE="$tmp/pseq" FAKE_ADB_SCENARIO=ok FAKE_NFT_STATE="$tmp/nftstate" \
		timeout -k 2 60 "$0" apply >"$tmp/o12" 2>&1
	st_expect_rc "R3 apply（重试后取到）" 0 "$?"
	st_expect_grep "R3 目标 = link 起来的 resolver" 'dnat to 202\.38\.64\.18' "$tmp/nftstate"
	st_expect_grep_rev "R3 未把 223.5.5.5 写进规则" '223\.5\.5\.5' "$tmp/nftstate"
	st_expect_grep "R3 记录了等待时长" '等了 [0-9]\+s' "$tmp/o12"
	st_expect_grep "R3 确实重探了一轮（候选表被读了 2 次）" '^2$' "$tmp/seq"

	st_begin "R4 宿主上裸跑（无该 serial、本机不是 cell 宿主）⇒ 提示两种正确用法"
	DL_ADB="$tmp/adb" DL_NFT="$tmp/nft" DL_ADB_USER='' DL_CELL_HOST_MARKER="$tmp/no-such-host" \
		FAKE_ADB_SCENARIO=noadm FAKE_NFT_STATE="$tmp/nftstate" \
		"$0" check >"$tmp/o13" 2>&1
	rc=$?
	st_expect_rc "R4 check（看不到 serial）" 1 "$rc"
	st_expect_grep "R4 提示在平板上跑" 'ssh root@192\.168\.7\.1 /usr/local/sbin/droidloom-cell-net\.sh check' "$tmp/o13"
	st_expect_grep "R4 提示 DL_ADB 包装器" 'DL_ADB=/tmp/adb-elden DL_NFT=/tmp/nft-elden' "$tmp/o13"
	st_expect_grep_rev "R4 不走「cell 没起」分支" 'systemctl --user start droidloom.service' "$tmp/o13"

	printf '\nselftest 结果：%d 通过 / %d 失败\n' "$st_pass" "$st_fail"
	[ "$st_fail" = 0 ] && { say "SELFTEST PASS"; return 0; } || { say "SELFTEST FAIL"; return 1; }
}

# ---------------------------------------------------------------- main

case "${1:-check}" in
apply) cmd_apply ;;
check) cmd_check ;;
revert) cmd_revert ;;
--selftest | selftest) selftest ;;
-h | --help) sed -n '2,45p' "$0" ;;
*) say "用法：$0 [apply|check|revert|--selftest]（无参数默认 check）" >&2; exit 2 ;;
esac
