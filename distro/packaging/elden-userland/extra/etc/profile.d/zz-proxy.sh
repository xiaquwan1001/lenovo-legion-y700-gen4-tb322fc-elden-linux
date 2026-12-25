# /etc/profile.d/zz-proxy.sh — 仅当本地代理 7890 真能连上时才 export（否则什么都不做）
#
# 真源：packaging/elden-userland/extra/etc/profile.d/zz-proxy.sh（2026-12-19 入仓）
# 出处：reports/tablet-dev-workstation-20261212.md §2（12-08 建的件，只活在报告正文）；DEVICE/dev-terminal.md §2。
# ★硬判据（12-08 实测踩过）：**无条件 export 会把整机网络搞死**（代理没起时所有 HTTPS 都指向死端口）。
#   ⇒ 这里先探端口（nc -z 或 ss），连不上就直接 return，一个变量都不设。
# ★与 D4 的关系：本件服务 D4=B（设备自足：mihomo.service 监听 127.0.0.1:7890）。
#   当前口径 D4=A（只用宿主代理 192.168.7.9:7890，apt 走 99host-proxy）⇒ 本机 7890 未监听，本件实测为 no-op。
#   **不要**把 127.0.0.1 改成宿主地址：那会与 apt 的 99host-proxy 形成两套口径，且主机断电时又变死端口。
# no_proxy 白名单 = 宿主 /etc/environment 同口径（校园网/CERNET + 内网段）。

_elden_proxy_up() {
	if command -v nc >/dev/null 2>&1; then
		nc -z -w 1 127.0.0.1 7890 >/dev/null 2>&1 && return 0
	fi
	if command -v ss >/dev/null 2>&1; then
		ss -ltn 2>/dev/null | grep -q '127\.0\.0\.1:7890' && return 0
	fi
	return 1
}

if _elden_proxy_up; then
	export http_proxy=http://127.0.0.1:7890
	export https_proxy=http://127.0.0.1:7890
	export all_proxy=http://127.0.0.1:7890
	export HTTP_PROXY=http://127.0.0.1:7890
	export HTTPS_PROXY=http://127.0.0.1:7890
	export ALL_PROXY=http://127.0.0.1:7890
	_elden_np="localhost,127.0.0.1,::1,192.168.0.0/16,10.0.0.0/8,172.16.0.0/12,ustc.edu.cn,edu.cn,114.214.0.0/16,202.38.64.0/18,nexavlinks.com"
	export no_proxy="$_elden_np"
	export NO_PROXY="$_elden_np"
	unset _elden_np
fi

unset -f _elden_proxy_up 2>/dev/null || unset _elden_proxy_up 2>/dev/null || true
