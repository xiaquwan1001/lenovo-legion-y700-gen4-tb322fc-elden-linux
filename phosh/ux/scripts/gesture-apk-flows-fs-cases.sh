#!/bin/bash
# gesture-apk-flows-fs-cases.sh — fullscreen_state 的判定夹具（唯一一份真值表）
# 用法：bash phosh/ux/scripts/gesture-apk-flows-fs-cases.sh [被测函数文件]
#   不带参数 = 从 phosh/ux/scripts/gesture-apk-flows.sh 里抽 fullscreen_state；
#   带参数 = source 那个文件（自检/评审时可直接喂别的实现）。
# 退出码 0 = 全部符合；1 = 有 MISMATCH。
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
TARGET=${1:-$HERE/gesture-apk-flows.sh}
if [ "$TARGET" = "$HERE/gesture-apk-flows.sh" ]; then
	awk '/^fullscreen_state\(\)/{f=1} f{print} f&&/^}$/{exit}' "$TARGET" >"${TMPDIR:-/tmp}/gaf-fs-fn.$$.sh"
	# shellcheck source=/dev/null
	. "${TMPDIR:-/tmp}/gaf-fs-fn.$$.sh"
	rm -f "${TMPDIR:-/tmp}/gaf-fs-fn.$$.sh"
else
	# shellcheck source=/dev/null
	. "$TARGET"
fi
[ "$(type -t fullscreen_state)" = function ] || { echo "没有 fullscreen_state 函数：$TARGET" >&2; exit 2; }

PASS=0
FAILN=0
t() { # t <wlrctl 输出> <id> <期望> [说明]
	local got
	got=$(fullscreen_state "$1" "$2")
	if [ "$got" = "$3" ]; then
		PASS=$((PASS + 1))
	else
		FAILN=$((FAILN + 1))
		printf 'MISMATCH in=[%s] id=[%s] got=[%s] want=[%s]  # %s\n' \
			"$(printf '%s' "$1" | tr '\n' '|')" "$2" "$got" "$3" "${4:-}"
	fi
}

# 形状 ⓪：mpv JSON IPC 应答（主来源）——只认布尔 data，error/非布尔/缺 data 一律 absent
t '{"data": true, "error": "success"}' gaf-1 yes 'IPC data=true（json.dumps 默认带空格）'
t '{"data":false,"error":"success"}' gaf-1 no 'IPC data=false（紧凑形状）'
t '{"data": true, "error": "success", "request_id": 7}' gaf-1 yes 'IPC 带回填 request_id 也认'
t '{"data": null, "error": "property unavailable"}' gaf-1 absent 'IPC error≠success ⇒ absent'
t '{"data": true, "error": "property unavailable"}' gaf-1 absent 'IPC 有 data 但 error≠success ⇒ absent（不猜）'
t '{"data": "true", "error": "success"}' gaf-1 absent 'IPC data 非布尔 ⇒ absent'
t '{"error": "success"}' gaf-1 absent 'IPC 缺 data ⇒ absent'
t '{"data": null, "error": "success"}' gaf-1 absent 'IPC data=null ⇒ absent'

# 形状 ①：裸状态（本机曾实测到的 `wlrctl … fullscreen` 形状；上游 v0.3 的 app_id 选择器）
t 'fullscreen' gaf-1 yes '裸 fullscreen = 全屏'
t 'not-fullscreen' gaf-1 no '裸 not-fullscreen = 未全屏'
t 'activated' gaf-1 no '裸 activated = 未全屏'
t 'fullscreen, activated' gaf-1 yes '裸状态多词'
# 形状 ②：`app_id: 标题 (states…)`（本机 wlrctl v0.2.2 的 toplevel list 行，唯一可用面）
t 'foot: gaf-1 (fullscreen, activated)' gaf-1 yes 'states 含 fullscreen'
t 'foot: gaf-1 (fullscreen)' gaf-1 yes '只有一个 state'
t 'foot: gaf-1 (activated, fullscreen)' gaf-1 yes 'fullscreen 在末尾'
t 'foot: gaf-1 (activated)' gaf-1 no 'states 不含 fullscreen'
t 'foot: gaf-1 (floating, activated)' gaf-1 no '别的 states'
t 'foot: gaf-1(Fullscreen)' gaf-1 yes '紧贴括号 + 大小写混排'
t 'foot: gaf-1 (fullscreen,activated)' gaf-1 yes '逗号后无空格'
t 'foot: gaf-1 ( FULLSCREEN , activated )' gaf-1 yes '括号内有多余空白'
t 'foot: gaf-1()' gaf-1 no '空 states'
t 'foot: gaf-1' gaf-1 absent '只有一行且无括号无状态词 = 读不出'
# 反例：别的窗口 / 标题里带 fullscreen / 文件名的括号
t 'mpv: hw.mp4 (fullscreen)' gaf-1 absent '别的窗口的 fullscreen 不算靶子的'
t 'mpv: fullscreen-test.mp4 (activated)' mpv no '标题里的 fullscreen 不算 states'
t 'mpv: my (fullscreen) video (activated)' mpv no '标题括号里的 fullscreen 不算 states（取最后一对括号）'
t 'mpv: my (x) video (fullscreen)' mpv yes '最后一对括号才是 states'
t 'mpv: fullscreen (activated)' mpv no '标题是 fullscreen + states 未全屏 ⇒ no（有括号就按 states 判）'
t 'mpv: fullscreen' mpv absent '裸标题不是裸状态行：`mpv`/`:` 不是状态词 ⇒ 判不出（宁可 absent）'
t 'mpv: a (b) c (activated, fullscreen)' mpv yes '标题带括号不截掉 states 段'
t 'mpv: a (b) c (activated)' mpv no '标题带括号 + 未全屏'
t 'mpv: xfullscreen (activated)' mpv no '整词匹配：xfullscreen 不算'
# 判据失效必须 absent（调用方按 SKIP 处理，绝不当「没全屏」判 PASS）
t '' gaf-1 absent '空输入'
t '   ' gaf-1 absent '只有空白'
# 报错文本不得被当成状态列表（少了「已知状态词」白名单就会假判 yes/no）
t "Unknown toplevel action: 'app_id'" gaf-1 absent 'v0.2.2 的 Unknown action 报错'
t 'wlrctl: main: Assertion state.display failed.' gaf-1 absent '连不上合成器的断言报错'
t 'err: wayland.c:1668: failed to connect to wayland' gaf-1 absent '客户端连不上的报错'
# 混合输入（toplevel list + v0.3 补充证据）：以靶子自己那行为准
t 'foot: gaf-1 (fullscreen, activated)
Unknown toplevel action: app_id' gaf-1 yes '好行 + 报错行 ⇒ 仍按好行判'
t 'foot: gaf-1 (activated)
Unknown toplevel action: app_id' gaf-1 no '未全屏 + 报错行'

echo "== fullscreen_state 夹具 $PASS/$((PASS + FAILN)) =="
[ "$FAILN" = 0 ] || exit 1
