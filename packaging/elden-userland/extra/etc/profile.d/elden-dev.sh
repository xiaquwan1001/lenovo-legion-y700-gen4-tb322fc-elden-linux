# /etc/profile.d/elden-dev.sh — elden 平板开发终端统一 env
#
# 真源：packaging/elden-userland/extra/etc/profile.d/elden-dev.sh（2026-12-19 入仓）
# 背景：12-12 那一套只存在于报告正文（reports/tablet-dev-workstation-20261212.md §2 末行），
#       设备重建即丢；本文件把它收成可版本化真源，部署入口 = scripts/deploy-tablet-devenv.sh。
# 约束：
#   * 设备侧 /etc/profile.d 只写 POSIX sh（硬规则）——不用 bash 数组/[[ ]]。
#   * **凭据不落本文件**：USTC_KEY_1 只从 0600 文件 /etc/pi-ustc.key 读（不存在即不设，不报错）。
#   * PATH 里只补「真存在」的目录：档位 A（D3）/ 无 node 时不影响 $PATH。

_elden_path_add() {
	[ -d "$1" ] || return 0
	case ":$PATH:" in
		*":$1:"*) : ;;
		*) PATH="$PATH:$1" ;;
	esac
}

# 用户自己的可执行件（git-credential-* / pi 入口等）：不判目录存在，直接挂上（不存在的目录对 PATH 无害）
case ":$PATH:" in
	*":$HOME/.local/bin:"*) : ;;
	*) PATH="$PATH:$HOME/.local/bin" ;;
esac
# pi agent 面的 node 落点（档位 B：fnm/npmmirror 二进制；档位 A 不存在，自动跳过）
_elden_path_add "$HOME/.local/share/pi-node/current/bin"
# 12-12 口径的 node 落点（存在才加；D3=C 那批）
_elden_path_add /opt/node/bin
export PATH

# Android SDK（档位 C 才有；不存在则不设，避免误导脚本）
[ -d "$HOME/Android/Sdk" ] && export ANDROID_HOME="$HOME/Android/Sdk"

# USTC 网关 key：只读 0600 文件，不写死在仓库（全局规则 2/27）
if [ -z "${USTC_KEY_1:-}" ] && [ -r /etc/pi-ustc.key ]; then
	USTC_KEY_1=$(cat /etc/pi-ustc.key 2>/dev/null)
	[ -n "$USTC_KEY_1" ] && export USTC_KEY_1
fi

unset -f _elden_path_add 2>/dev/null || unset _elden_path_add 2>/dev/null || true
