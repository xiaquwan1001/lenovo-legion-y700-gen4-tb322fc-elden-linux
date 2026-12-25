#!/bin/bash
# cell-egress-proxy.sh — droidloom cell 受控出网通路（T113, 2026-12-09 第七十轮 lane a）
#
# 机制一句话：cell 的 Android 流量在 **cell 自己的 netns** 里被 nft OUTPUT nat 劫持到
# cell 内一个用户态 mihomo（redir 7893 + fake-ip DNS 7874），mihomo 用单条
# `MATCH,ws`（type:http → 工作站 mixed-port）把全部 TCP 送出工作站 → 真实出口。
#
# 为什么在 cell netns 里做而不是宿主 dlh1001 prerouting（2026-12-09 实测，两个硬约束）：
#   1) `inet droidloom_u1001` input 链（supervisor 拥有，**禁改**）把 iif=dlh1001 的
#      INPUT 全部 drop（只放行 tcp sport 5555 的 adb 回包）⇒ 任何 dnat 到宿主本机监听
#      （redir/mixed/DNS）的包都到不了 socket；
#   2) 本内核**没有 nft_redir 模块**（modprobe 报 FATAL）⇒ nft `redirect` 语句不可用，
#      只能用 dnat；而 dnat 到工作站又会在工作站丢 SO_ORIGINAL_DST ⇒ 透明代理断链。
#   ⇒ 唯一同时满足「不改 supervisor 表 + 保住原始目的地址」的位置 = cell netns 的
#      OUTPUT nat（dnat to 127.0.0.1，经 lo 回 INPUT，绕开 dlh1001 drop；netns 随
#      cell stop 自动消失 = 天然回滚）。内核无 nft_redir ⇒ 这里也用 dnat 形态。
#
# 前置件（不在本脚本职责内，落盘于 device/out/t113-r70/）：
#   - mihomo arm64（v1.19.34, sha256 022da41e…29441）→ 推到 /data/local/tmp/mihomo-t113/mihomo
#   - cell-mihomo-config.yaml（redir-port 7893 + dns 127.0.0.1:7874 fake-ip 28.0.0.1/8 +
#     单上游 {type:http, server:<WS_HOST>, port:<WS_PORT>} + MATCH,ws）
#   - 工作站侧 mihomo 实例（mixed 17890，上游真实可用）——由实验者自管，非本脚本范围
#
# 用法（工作站运行）：
#   droidloom/scripts/cell-egress-proxy.sh apply     # 推送 + 启动 cell 内 mihomo + 建 cell netns nft 表
#   droidloom/scripts/cell-egress-proxy.sh revert    # 删 nft 表 + 杀 cell 内 mihomo + 删 /data/local/tmp 件
#   droidloom/scripts/cell-egress-proxy.sh check     # 只读：nft 表在 + mihomo 活着（rc=0 全绿）
#   droidloom/scripts/cell-egress-proxy.sh --selftest  # 离线自检（假 ssh 夹具；含一条人造红）
#
# 环境覆盖（也用于 --selftest 夹具）：
#   TAB DL_SSH DL_ADB_SHELL DL_CELL_EGRESS_DIR DL_WS_HOST DL_WS_PORT
#   DL_CELL_DIR（cell 侧 /data/local/tmp/mihomo-t113） DL_CELL_TABLE
#
# 硬边界：
#   - 只在 cell 自己的 netns 里建独立表 `$DL_CELL_TABLE`；**绝不**写宿主
#     `droidloom_u1001*` / `droidloom_u1001_nat` / `dl_dns_redirect`（supervisor/保持件所有）；
#   - 不改宿主网络栈、不刷分区、不重启整机；cell 内文件只落 /data/local/tmp（可整体删除）；
#   - cell stop ⇒ netns 消失 ⇒ 本表与进程自动消亡（天然回滚），revert 是显式兜底。
set -uo pipefail

TAG='cell-egress-proxy v1'
TAB=${TAB:-root@192.168.7.1}
DL_SSH=${DL_SSH:-ssh}
WS_HOST=${DL_WS_HOST:-192.168.7.9}
WS_PORT=${DL_WS_PORT:-17890}
CELL_DIR=${DL_CELL_DIR:-/data/local/tmp/mihomo-t113}
CELL_TABLE=${DL_CELL_TABLE:-cell_out_egress}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
EGRESS_DIR=${DL_CELL_EGRESS_DIR:-$ROOT/device/out/t113-r70}
CELL_ZYGOTE=${DL_CELL_ZYGOTE:-zygote64}
FAILURES=0

log() { printf '[%s] %s\n' "$TAG" "$*" >&2; }
die() { log "FAIL: $*"; FAILURES=$((FAILURES + 1)); }

# 所有设备侧命令的唯一出口（selftest 用 DL_SSH 夹具替换）
dev() { "$DL_SSH" "$TAB" "$@"; }

# cell netns 里跑 nft：经宿主 nsenter 进入 zygote64 的 netns（= cell 网络）
cell_nft() { dev "ZP=\$(pgrep -f $CELL_ZYGOTE | head -1); [ -n \"\$ZP\" ] && nsenter -t \$ZP -n nft \"$@\""; }

# ---------------------------------------------------------------- apply
do_apply() {
	log "apply: 检查前置件（$EGRESS_DIR/{mihomo-arm64,cell-mihomo-config.yaml}）"
	local bin="$EGRESS_DIR/mihomo-arm64" cfg="$EGRESS_DIR/cell-mihomo-config.yaml"
	[ -s "$bin" ] || { die "缺 mihomo arm64 二进制 $bin"; return 1; }
	[ -s "$cfg" ] || { die "缺 cell mihomo 配置 $cfg"; return 1; }
	grep -q "port: $WS_PORT" "$cfg" || die "配置里没有上游 $WS_HOST:$WS_PORT（DL_WS_PORT 口径核对）"

	log "apply: 推送 mihomo + 配置进 cell（经宿主 /tmp 中转 + adb push）"
	dev "adb -s 10.177.0.2:5555 shell mkdir -p $CELL_DIR" || { die "mkdir $CELL_DIR"; return 1; }
	dev "adb -s 10.177.0.2:5555 push $bin /tmp/mihomo-cell-t113 >/dev/null" || { die "push bin→宿主"; return 1; }
	dev "adb -s 10.177.0.2:5555 push $cfg /tmp/mihomo-cell-t113.yaml >/dev/null" || { die "push cfg→宿主"; return 1; }
	dev "adb -s 10.177.0.2:5555 push /tmp/mihomo-cell-t113 $CELL_DIR/mihomo >/dev/null" || { die "push bin→cell"; return 1; }
	dev "adb -s 10.177.0.2:5555 push /tmp/mihomo-cell-t113.yaml $CELL_DIR/config.yaml >/dev/null" || { die "push cfg→cell"; return 1; }
	dev "adb -s 10.177.0.2:5555 shell chmod 755 $CELL_DIR/mihomo" || { die "chmod"; return 1; }

	log "apply: 启动 cell 内 mihomo（setsid + 三 fd 断开，防 adb 管道挂死）"
	# PITFALL #881 同族：后台件必须整体断开 stdout/stderr 管道，且不与读日志同一条命令
	dev "adb -s 10.177.0.2:5555 shell \"(setsid $CELL_DIR/mihomo -d $CELL_DIR </dev/null >>$CELL_DIR/run.log 2>&1 &)\"" \
		|| { die "启动 mihomo"; return 1; }
	sleep 3
	dev "adb -s 10.177.0.2:5555 shell pgrep -f mihomo-t113" >/dev/null || { die "mihomo 未存活"; return 1; }

	log "apply: cell netns OUTPUT nat（tcp 80/443→7893，dns 53→7874，QUIC 443 reject 促 TCP 回退）"
	cell_nft delete table ip "$CELL_TABLE" 2>/dev/null	# 幂等：旧表清掉
	cell_nft add table ip "$CELL_TABLE" || { die "add table"; return 1; }
	cell_nft add chain ip "$CELL_TABLE" out "{ type nat hook output priority -105 ; policy accept ; }" || { die "add nat chain"; return 1; }
	cell_nft add rule ip "$CELL_TABLE" out "tcp dport { 80, 443 } dnat to 127.0.0.1:7893" || { die "add web rule"; return 1; }
	cell_nft add rule ip "$CELL_TABLE" out "tcp dport 53 dnat to 127.0.0.1:7874" || { die "add tcp53 rule"; return 1; }
	cell_nft add rule ip "$CELL_TABLE" out "udp dport 53 dnat to 127.0.0.1:7874" || { die "add udp53 rule"; return 1; }
	cell_nft add chain ip "$CELL_TABLE" filt "{ type filter hook output priority filter ; policy accept ; }" || { die "add filter chain"; return 1; }
	cell_nft add rule ip "$CELL_TABLE" filt "udp dport 443 reject" || { die "add quic reject"; return 1; }
	log "apply 完成"
	do_check
}

# ---------------------------------------------------------------- revert
do_revert() {
	log "revert: 删 cell netns 表 $CELL_TABLE（幂等）+ 杀 cell 内 mihomo + 清 /data/local/tmp"
	cell_nft delete table ip "$CELL_TABLE" 2>/dev/null
	dev "adb -s 10.177.0.2:5555 shell pkill -f mihomo-t113" 2>/dev/null
	dev "adb -s 10.177.0.2:5555 shell rm -rf $CELL_DIR /data/local/tmp/tlsprobe /data/local/tmp/chello.bin /data/local/tmp/chello-sni.bin" 2>/dev/null
	if do_check >/dev/null 2>&1; then
		log "revert 后 check 仍绿 = 仍有残留（表/进程还在），请人工复查"
		return 1
	fi
	log "revert 完成：check 为红 = 表/进程已拆干净（预期）"
}

# ---------------------------------------------------------------- check（只读）
do_check() {
	local rc=0
	cell_nft list table ip "$CELL_TABLE" >/dev/null 2>&1 \
		|| { log "[FAIL] check① cell netns 无表 $CELL_TABLE"; rc=1; }
	dev "adb -s 10.177.0.2:5555 shell pgrep -f mihomo-t113" >/dev/null 2>&1 \
		|| { log "[FAIL] check② cell 内 mihomo 不在跑"; rc=1; }
	[ "$rc" = 0 ] && log "[ ok ] check 全绿（① nft 表 ② mihomo 存活）"
	return $rc
}

# ---------------------------------------------------------------- selftest（离线，假夹具）
# 夹具：DL_SSH=假 ssh（按调用序吐预设输出并记账）；DL_CELL_ZYGOTE 恒真。
# 造红 = 第二轮把「nft list table」翻成失败，check 必须报 1。
do_selftest() {
	local tmp; tmp=$(mktemp -d /tmp/cellegress-selftest.XXXXXX)
	cat > "$tmp/fakessh" <<FIXTURE
#!/bin/bash
LOG=$tmp/calls.log
echo "ssh \$*" >> "\$LOG"
case "\$1 \$2" in
  *"pgrep -f zygote64"*) echo 4242 ;;
esac
case "\$*" in
  *"nft list table ip cell_out_egress"*) [ -f $tmp/table-gone ] && exit 1; echo "table cell_out_egress"; exit 0 ;;
  *"pgrep -f mihomo-t113"*) [ -f $tmp/mihomo-gone ] && exit 1; echo 4243; exit 0 ;;
  *"nft add"*|*"nft delete"*|*"mkdir"*|*"push"*|*"chmod"*|*"setsid"*|*"rm -rf"*) exit 0 ;;
esac
exit 0
FIXTURE
	chmod +x "$tmp/fakessh"
	local fails=0
	local envs=(DL_SSH=$tmp/fakessh DL_CELL_EGRESS_DIR=$tmp DL_WS_PORT=17890)

	# 夹具需要“非空”二进制/配置存在才能过 apply 前置门（-s 判空）
	printf fake > "$tmp/mihomo-arm64"
	printf -- "- { name: ws, type: http, server: 192.168.7.9, port: 17890 }\n" > "$tmp/cell-mihomo-config.yaml"

	env "${envs[@]}" "$0" apply >/dev/null 2>&1; [ $? -eq 0 ] || { log "selftest: apply 应绿却红"; fails=$((fails+1)); }
	grep -q 'nft.*add rule ip cell_out_egress out tcp dport' "$tmp/calls.log" \
		|| { log "selftest: apply 未发出 nft 规则调用"; fails=$((fails+1)); }
	grep -q "cell_out_egress" "$tmp/calls.log" || { log "selftest: 调用里没有 cell_out_egress"; fails=$((fails+1)); }
	if grep -qE "droidloom_u1001|dl_dns_redirect" "$tmp/calls.log"; then
		log "selftest: 红线！调用触及 supervisor 表"; fails=$((fails+1)); fi

	env "${envs[@]}" "$0" check >/dev/null 2>&1; [ $? -eq 0 ] || { log "selftest: check 应绿却红"; fails=$((fails+1)); }

	# 人造红：表没了 + mihomo 死了 ⇒ check 必须 rc=1
	touch "$tmp/table-gone" "$tmp/mihomo-gone"
	env "${envs[@]}" "$0" check >/dev/null 2>&1; [ $? -ne 0 ] || { log "selftest: check 应红却绿（造红失败）"; fails=$((fails+1)); }

	env "${envs[@]}" "$0" revert >/dev/null 2>&1 || { log "selftest: revert 应 rc=0"; fails=$((fails+1)); }
	grep -q 'nft.*delete table ip cell_out_egress' "$tmp/calls.log" \
		|| { log "selftest: revert 未删表"; fails=$((fails+1)); }

	rm -rf "$tmp"
	if [ "$fails" = 0 ]; then log "selftest 全绿（apply 4+2 条规则调用 / check 绿 / 造红→check 红 / revert 删表 / 无 supervisor 表触碰）"; return 0; fi
	log "selftest 有 $fails 项红"; return 1
}

case "${1:-}" in
	apply) do_apply; exit $FAILURES ;;
	revert) do_revert; exit $FAILURES ;;
	check) do_check ;;
	--selftest) do_selftest ;;
	*) sed -n '2,40p' "$0"; exit 2 ;;
esac
