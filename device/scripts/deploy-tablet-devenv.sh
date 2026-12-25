#!/bin/bash
# deploy-tablet-devenv.sh — 平板开发环境（12-08/12-11 那一套）的**幂等收敛入口**
#
# 为什么有它：12-08/12-11 建的那套平板开发环境（SSH 出站身份、/etc/profile.d/{elden-dev,zz-proxy,zz-fnm}.sh、
# 最小工具链、平板变体 git-credential-glab、.gitconfig、tokens.env/glab/gh 凭据）**真源只写在报告正文**
# （device/docs/DEVICE/dev-terminal.md、device/reports/tablet-dev-workstation-20261212.md、device/reports/tablet-agent-parity-20261211.md），
# 没有任何脚本 ⇒ 设备重建即整层丢失（2026-12-19 复发）。本脚本把它收成一个入口 + 一张清单。
#
# 用法（宿主机侧）：
#   bash device/scripts/deploy-tablet-devenv.sh --check            # 只读判据（0 MISS = 收敛），退出码 0/1
#   bash device/scripts/deploy-tablet-devenv.sh                    # 幂等落位 tier A（不含凭据）
#   bash device/scripts/deploy-tablet-devenv.sh --apply-creds      # tier A + 凭据面（照报告 §B5/§2b 复用宿主既有件）
#   bash device/scripts/deploy-tablet-devenv.sh --tier B           # 仅告知：tier B/C 待 D3 裁决，本脚本未实现
#   bash device/scripts/deploy-tablet-devenv.sh --help
#
# 档位口径：**D3 = A（最小档）**；D4 = A（只用宿主代理 192.168.7.9:7890，不装 mihomo）。
# 边界（写死，改前看 kernel/audio/reports/audio-share-and-sync-prep-20261219.md §7）：
#   * 设备访问一律经 device/scripts/device-ctl（持 device-lock）；写文件一律 put（PITFALLS #800：ssh -n 不转发 stdin）。
#   * **不碰** audio-share / 传感器（elden-sensorspd、hexagonrpcd*）/ boot_b / GPT / 内核 / 刷写 / EDL / fastboot。
#   * **不重启/不挂起**设备（本脚本没有 systemctl/reboot/restart 步）；不启停任何既有服务。
#   * **凭据不入仓**：本脚本只从宿主既有文件拷（tokens.env / glab config / gh token），不打印、不落日志；
#     `--check` 也只报 PASS/MISS，不打印任何值。
#   * 判据清单 = kernel/build/scripts/tablet-devenv/manifest.tsv（唯一）；本脚本只实现「怎么落位」与 unit 判据的实现。
#   * 回退（写进报告 §5）：设备侧新增件全部可 `rm`；下架包 `apt-get remove`；被覆盖件留 `*.bak-<ts>`。
#
# 操作注意：`device/scripts/device-ctl ssh` 默认 S_TIMEOUT=10 s（超时被杀时远端进程**还在跑**）
#   ⇒ 本脚本所有远端调用都显式给 S_TIMEOUT（apt 给 900）。
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
cd "$ROOT" || exit 2

MANIFEST="$ROOT/kernel/build/scripts/tablet-devenv/manifest.tsv"
SSHCFG_IN="$ROOT/kernel/build/scripts/tablet-devenv/device-ssh-config.in"
GITCFG="$ROOT/kernel/build/scripts/tablet-devenv/device-gitconfig"
EXTRA="$ROOT/device/packaging/elden-userland/extra"
STAMP=$(date -u +%Y%m%d-%H%M%S)

DEVUSER=${DEVUSER:-}
PROXY=${ELDEN_PROXY:-192.168.7.9:7890}
PC_HOST=${PC_HOST:-$(hostname)}
BACKUP_DIR="device/backup/device-devenv-pre-20261219"

# cmd → apt 包名（最小档 §B3；**不装** nodejs/npm —— device/docs/DEVICE/dev-terminal.md §1 备注）
TOOL_PKGS="git:git gh:gh glab:glab rg:ripgrep fdfind:fd-find fzf:fzf batcat:bat tree:tree mosh:mosh autossh:autossh socat:socat nc:netcat-openbsd gcc:build-essential cmake:cmake ninja:ninja-build pip3:python3-pip gdb:gdb aria2c:aria2 git-lfs:git-lfs"

MODE=apply; TIER=A; CREDS=0
while [ $# -gt 0 ]; do
	case "$1" in
		--check) MODE=check ;;
		--apply-creds|--creds) CREDS=1 ;;
		--tier) TIER=${2:-A}; shift ;;
		--tier=*) TIER=${1#--tier=} ;;
		-h|--help) sed -n '2,27p' "$0"; exit 0 ;;
		*) printf 'deploy-tablet-devenv: 未知参数 %s（--help）\n' "$1" >&2; exit 2 ;;
	esac
	shift
done
if [ "$TIER" != A ]; then
	printf '%s\n' "deploy-tablet-devenv: tier '$TIER' 未实现 —— D3（平板环境重建档位）待用户裁决；本入口只覆盖 tier A（最小档）。"
	printf '%s\n' "  缺口见 kernel/build/scripts/tablet-devenv/manifest.tsv 的 tierB-*/tierC-* 行 + device/reports/tablet-devenv-restore-20261219.md §4。"
	[ "$MODE" = check ] || exit 3
fi

log() { printf '%s\n' "$*"; }
die() { printf 'deploy-tablet-devenv: %s\n' "$*" >&2; exit 2; }
step() { printf '\n== %s ==\n' "$*"; }

dssh() { local t=${1:-60}; shift; S_TIMEOUT=$t bash "$ROOT/device/scripts/device-ctl" ssh "$@"; }
if [ -z "${DEVUSER:-}" ]; then
	DEVUSER=$(dssh 20 "getent passwd 1001 2>/dev/null | cut -d: -f1" 2>/dev/null || true)
fi
[ -n "${DEVUSER:-}" ] || die "需 DEVUSER=<设备桌面用户>（或设备 1001 用户可查）"

put() { # put <src> <dst> [mode] [owner]
	local src=$1 dst=$2 mode=${3:-} owner=${4:-}
	local args=("$src" "$dst")
	[ -n "$mode" ] && args+=(--mode "$mode")
	[ -n "$owner" ] && args+=(--owner "$owner")
	bash "$ROOT/device/scripts/device-ctl" put "${args[@]}"
}

put_keep_old() { # put_keep_old <src> <dst> [mode] [owner] —— 目标内容不同才先留 .bak-<stamp>（幂等：相同则不产生备份）
	local src=$1 dst=$2 lsha rsha
	lsha=$(sha256sum "$src" 2>/dev/null | cut -c1-64)
	rsha=$(dssh 20 "sha256sum -- '$dst' 2>/dev/null | cut -c1-64" 2>/dev/null | tr -d '[:space:]')
	if [ -n "$rsha" ] && [ "$rsha" != "$lsha" ]; then
		dssh 20 "cp -a -- '$dst' '$dst.bak-$STAMP'" 2>/dev/null || true
	fi
	put "$@"
}

# 宿主侧材料（只用于比对，**不打印**任何私钥/token）
ID_SHA=$(sha256sum "$HOME/.ssh/id_rsa" 2>/dev/null | cut -c1-64)
PUB_FP=$(ssh-keygen -lf "$HOME/.ssh/id_rsa.pub" 2>/dev/null | awk '{print $2}')

# ---------------------------------------------------------------------------
# 远端判据（unit 实现 + manifest 行拼成一次性远端脚本）
# ---------------------------------------------------------------------------
remote_preamble() {
	cat <<RS
_pass() { printf '%s\tPASS\t%s\n' "\$1" "\$2"; }
_miss() { printf '%s\tMISS\t%s\n' "\$1" "\$2"; }
EXP_IDSHA='$ID_SHA'
EXP_PUBFP='$PUB_FP'
PC_HOST='$PC_HOST'
PROXY='$PROXY'
DEVUSER='$DEVUSER'

unit_idrsa_root() {
	f=/root/.ssh/id_rsa
	if [ -f "\$f" ]; then
		m=\$(stat -c %a "\$f"); s=\$(sha256sum "\$f" | cut -c1-64)
		if [ "\$m" = 600 ] && [ "\$s" = "\$EXP_IDSHA" ]; then _pass "\$1" "mode=600 sha=match"
		else _miss "\$1" "mode=\$m sha=\$( [ "\$s" = "\$EXP_IDSHA" ] && echo match || echo differ )"; fi
	else _miss "\$1" "缺 \$f"; fi
}
unit_idrsa_user() {
	f=/home/\$DEVUSER/.ssh/id_rsa
	if [ -f "\$f" ]; then
		m=\$(stat -c %a "\$f"); s=\$(sha256sum "\$f" | cut -c1-64)
		if [ "\$m" = 600 ] && [ "\$s" = "\$EXP_IDSHA" ]; then _pass "\$1" "mode=600 sha=match"
		else _miss "\$1" "mode=\$m sha=\$( [ "\$s" = "\$EXP_IDSHA" ] && echo match || echo differ )"; fi
	else _miss "\$1" "缺 \$f"; fi
}
unit_idpub_root() {
	f=/root/.ssh/id_rsa.pub
	if [ -f "\$f" ]; then fp=\$(ssh-keygen -lf "\$f" 2>/dev/null | awk '{print \$2}'); [ "\$fp" = "\$EXP_PUBFP" ] && _pass "\$1" "fp=match" || _miss "\$1" "fp=differ"; else _miss "\$1" "缺 \$f"; fi
}
unit_idpub_user() {
	f=/home/\$DEVUSER/.ssh/id_rsa.pub
	if [ -f "\$f" ]; then fp=\$(ssh-keygen -lf "\$f" 2>/dev/null | awk '{print \$2}'); [ "\$fp" = "\$EXP_PUBFP" ] && _pass "\$1" "fp=match" || _miss "\$1" "fp=differ"; else _miss "\$1" "缺 \$f"; fi
}
unit_ssh_config_root() { _unit_ssh_config "\$1" /root/.ssh/config; }
unit_ssh_config_user() { _unit_ssh_config "\$1" "/home/\$DEVUSER/.ssh/config"; }
_unit_ssh_config() {
	if [ -f "\$2" ] && grep -q '^Host pc\$' "\$2" && grep -q 'Host pc-campus' "\$2" && grep -q 'Host git.ustc.edu.cn' "\$2"; then
		if grep -q "nc -X connect -x \$PROXY" "\$2"; then _pass "\$1" "pc/pc-campus/git.ustc 齐 + proxy=\$PROXY"; else _miss "\$1" "有 Host 段但 ProxyCommand 不是 \$PROXY"; fi
	else _miss "\$1" "缺 \$2 或缺 Host pc/pc-campus/git.ustc.edu.cn"; fi
}
unit_authkeys_root() { _unit_authkeys "\$1" /root/.ssh/authorized_keys; }
unit_authkeys_user() { _unit_authkeys "\$1" "/home/\$DEVUSER/.ssh/authorized_keys"; }
_unit_authkeys() {
	if [ -s "\$2" ] && [ "\$(stat -c %a "\$2")" = 600 ]; then _pass "\$1" "size=\$(stat -c %s "\$2") mode=600"; else _miss "\$1" "缺/空/权限不符 \$2"; fi
}
unit_profile_elden_dev() {
	f=/etc/profile.d/elden-dev.sh
	if [ -f "\$f" ] && sh -n "\$f" 2>/dev/null; then
		p=\$(sh -c '. /etc/profile.d/elden-dev.sh >/dev/null 2>&1; printf "%s" "\$PATH"' 2>/dev/null)
		case ":\$p:" in *":\$HOME/.local/bin:"*) _pass "\$1" "sh -n ok; PATH 含 \\\$HOME/.local/bin" ;; *) _miss "\$1" "PATH 无 \\\$HOME/.local/bin" ;; esac
	else _miss "\$1" "缺 \$f 或 sh -n 失败"; fi
}
unit_profile_zz_proxy() {
	f=/etc/profile.d/zz-proxy.sh
	if [ -f "\$f" ] && sh -n "\$f" 2>/dev/null; then
		v=\$(sh -c '. /etc/profile.d/zz-proxy.sh >/dev/null 2>&1; printf "%s" "\${http_proxy:-none}"' 2>/dev/null)
		_pass "\$1" "sh -n ok; 7890 探针后 http_proxy=\$v"
	else _miss "\$1" "缺 \$f 或 sh -n 失败"; fi
}
unit_profile_zz_fnm() {
	f=/etc/profile.d/zz-fnm.sh
	if [ -f "\$f" ] && sh -n "\$f" 2>/dev/null; then
		if command -v fnm >/dev/null 2>&1; then _pass "\$1" "sh -n ok; fnm 在（hook 生效）"; else _pass "\$1" "sh -n ok; fnm 未装 ⇒ no-op"; fi
	else _miss "\$1" "缺 \$f 或 sh -n 失败"; fi
}
unit_guard_no_apt_nodejs() {
	if dpkg -s nodejs >/dev/null 2>&1 || dpkg -s npm >/dev/null 2>&1; then _miss "\$1" "apt nodejs/npm 已在（与 fnm 抢 PATH，安装口径违例）"; else _pass "\$1" "apt nodejs/npm 未装（符合口径）"; fi
}
unit_gitconfig_root() { _unit_gitconfig "\$1" /root/.gitconfig; }
unit_gitconfig_user() { _unit_gitconfig "\$1" "/home/\$DEVUSER/.gitconfig"; }
_unit_gitconfig() {
	if [ -f "\$2" ] && grep -q 'git-credential-glab' "\$2" && grep -q 'gh auth git-credential' "\$2" && ! grep -vE '^[[:space:]]*#' "\$2" | grep -qE 'credential-(pifile|keyring|oauth-refresh|oauth-guarded)'; then
		_pass "\$1" "5 站 glab helper + github gh helper；无主机专属 helper"
	else _miss "\$1" "缺 helper 或残留主机专属 helper（\$2）"; fi
}
unit_outbound_proxy_http() {
	code=\$(timeout 15 curl -sS -o /dev/null -w '%{http_code}' --proxy "http://\$PROXY" http://mirrors.ustc.edu.cn/debian/ 2>/dev/null)
	case "\$code" in 200|301|302) _pass "\$1" "http=\$code via \$PROXY";; *) _miss "\$1" "http=\${code:-timeout} via \$PROXY";; esac
}
unit_ssh_outbound_ustc() {
	out=\$(timeout 25 ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new -T git@git.ustc.edu.cn 2>&1 | head -2 | tr '\n' ' ')
	case "\$out" in *"Welcome to GitLab"*) _pass "\$1" "\$(printf '%s' "\$out" | cut -c1-50)";; *) _miss "\$1" "握手失败: \$(printf '%s' "\$out" | cut -c1-50)";; esac
}
unit_ssh_outbound_pc() {
	out=\$(timeout 25 ssh -o BatchMode=yes -o ConnectTimeout=8 pc hostname 2>&1 | head -1)
	[ "\$out" = "\$PC_HOST" ] && _pass "\$1" "pc hostname=\$out" || _miss "\$1" "got=\${out:-empty} want=\$PC_HOST"
}
unit_dir_repos() {
	d=/home/\$DEVUSER/repos
	if [ -d "\$d" ] && [ "\$(stat -c %U "\$d")" = "\$DEVUSER" ]; then _pass "\$1" "owner=\$DEVUSER"; else _miss "\$1" "缺 \$d 或属主不对"; fi
}
unit_glab_config_root() { _unit_glab_config "\$1" /root; }
unit_glab_config_user() { _unit_glab_config "\$1" "/home/\$DEVUSER"; }
_unit_glab_config() {
	f="\$2/.config/glab-cli/config.yml"
	if [ -f "\$f" ] && [ "\$(stat -c %a "\$f")" = 600 ] && grep -q 'git.ustc.edu.cn' "\$f" && grep -qE '^[[:space:]]+token:' "\$f"; then
		_pass "\$1" "mode=600 token_lines=\$(grep -cE '^[[:space:]]+token:' "\$f") hosts=git.ustc"
	else _miss "\$1" "缺 \$f 或无 token 行/无 git.ustc.edu.cn（默认空配置不算）"; fi
}
unit_gh_auth_root() { _unit_gh_auth "\$1" /root; }
unit_gh_auth_user() { _unit_gh_auth "\$1" "/home/\$DEVUSER"; }
_unit_gh_auth() {
	if HOME="\$2" HTTPS_PROXY="http://\$PROXY" HTTP_PROXY="http://\$PROXY" timeout 25 gh auth status >/dev/null 2>&1; then _pass "\$1" "logged in (\$2)"; else _miss "\$1" "未登录/探测失败 (\$2)"; fi
}
RS
}

build_remote_checks() {
	remote_preamble
	local id tier kind spec desc rest
	while IFS=$'\t' read -r id tier kind spec rest; do
		case "$id" in ''|\#*) continue ;; esac
		[ "$tier" = B ] && continue
		case "$kind" in
		note) continue ;;
		unit) printf 'unit_%s %s\n' "$spec" "$id" ;;
		file)
			local path=${spec%%:*} mode=""
			case "$spec" in *:*) mode=${spec##*:} ;; esac
			if [ -n "$mode" ]; then
				printf 'if [ -f %s ] && [ "$(stat -c %%a %s)" = %s ]; then _pass %s "mode=%s"; else _miss %s "缺或权限不符 %s"; fi\n' "$path" "$path" "$mode" "$id" "$mode" "$id" "$path"
			else
				printf 'if [ -f %s ]; then _pass %s "exists"; else _miss %s "缺 %s"; fi\n' "$path" "$id" "$id" "$path"
			fi ;;
		tool)
			printf 'miss=""; for c in %s; do command -v "$c" >/dev/null 2>&1 || miss="$miss $c"; done; if [ -z "$miss" ]; then _pass %s "all in PATH"; else _miss %s "missing:$miss"; fi\n' "$(printf '%s' "$spec" | tr ',' ' ')" "$id" "$id" ;;
		*) printf '_miss %s "未知 kind=%s"\n' "$id" "$kind" ;;
		esac
	done < "$MANIFEST"
}

# ---------------------------------------------------------------------------
# --check（只读；一次 ssh 往返跑完全部判据）
# ---------------------------------------------------------------------------
run_check() {
	step "--check（tier A；清单 = kernel/build/scripts/tablet-devenv/manifest.tsv）"
	local out
	out=$(dssh 300 "$(build_remote_checks)" 2>/dev/null)
	if [ -z "$out" ]; then
		log "device-ctl ssh 无输出 —— 设备不可达？先 device/scripts/device-ctl wait-ssh"
		return 2
	fi
	printf '%s\n' "$out" | awk -F'\t' '{printf "  %-5s %-24s %s\n", $2, $1, $3}'
	local total miss
	total=$(printf '%s\n' "$out" | grep -c .)
	miss=$(printf '%s\n' "$out" | grep -c '	MISS	')
	log ""
	log "== 汇总：判据 $total 项；PASS $((total-miss))；MISS $miss =="
	[ "$miss" -eq 0 ]
}

# ---------------------------------------------------------------------------
# 落位（幂等）
# ---------------------------------------------------------------------------
preflight() {
	step "0. 预检（设备在线 · 先备份 · 宿主材料）"
	[ -n "${ID_SHA:-}" ] && [ -n "${PUB_FP:-}" ] || die "宿主 ~/.ssh/id_rsa(.pub) 不可读 ⇒ 停（凭据面缺口不自行造 key）"
	[ -f "$SSHCFG_IN" ] && [ -f "$GITCFG" ] && [ -f "$MANIFEST" ] || die "仓内真源缺件（kernel/build/scripts/tablet-devenv/*）"
	local up
	up=$(dssh 20 'echo up' 2>/dev/null)
	[ "$up" = up ] || die "设备不可达（device/scripts/device-ctl wait-ssh 后再跑）"
	log "  设备在线；宿主公钥指纹 = $PUB_FP"
	if [ -f "$BACKUP_DIR/pre-devenv-state.tar.gz" ]; then
		log "  备份已在盘：$BACKUP_DIR/pre-devenv-state.tar.gz（跳过重做）"
	else
		mkdir -p "$BACKUP_DIR"
		dssh 90 "cd /; tar czf /root/devenv-pre-20261219.tar.gz root/.ssh home/$DEVUSER/.ssh etc/profile.d etc/apt/apt.conf.d etc/sudoers.d 2>/dev/null; dpkg -l | grep \"^ii\" > /root/devenv-pre-dpkg.txt; ls -l /root/devenv-pre-20261219.tar.gz" || die "设备侧备份失败 ⇒ 停"
		bash "$ROOT/device/scripts/device-ctl" get /root/devenv-pre-20261219.tar.gz "$BACKUP_DIR/pre-devenv-state.tar.gz" || die "备份取回失败 ⇒ 停"
	fi
}

apply_ssh() {
	step "1. B1 SSH 出站身份（两账户；私钥 = 宿主同一把；authorized_keys 不动）"
	dssh 40 "mkdir -p /root/.ssh /home/$DEVUSER/.ssh; chmod 700 /root/.ssh /home/$DEVUSER/.ssh; chown $DEVUSER:$DEVUSER /home/$DEVUSER/.ssh" || die "建 .ssh 目录失败"
	put_keep_old "$HOME/.ssh/id_rsa"     /root/.ssh/id_rsa     600 root:root                  || die "put id_rsa(root) 失败"
	put_keep_old "$HOME/.ssh/id_rsa.pub" /root/.ssh/id_rsa.pub 644 root:root                  || die "put id_rsa.pub(root) 失败"
	put_keep_old "$HOME/.ssh/known_hosts" /root/.ssh/known_hosts 600 root:root                || die "put known_hosts(root) 失败"
	put_keep_old "$HOME/.ssh/id_rsa"     "/home/$DEVUSER/.ssh/id_rsa"     600 "$DEVUSER:$DEVUSER" || die "put id_rsa(user) 失败"
	put_keep_old "$HOME/.ssh/id_rsa.pub" "/home/$DEVUSER/.ssh/id_rsa.pub" 644 "$DEVUSER:$DEVUSER" || die "put id_rsa.pub(user) 失败"
	put_keep_old "$HOME/.ssh/known_hosts" "/home/$DEVUSER/.ssh/known_hosts" 600 "$DEVUSER:$DEVUSER" || die "put known_hosts(user) 失败"
	local tmp; tmp=$(mktemp)
	sed "s/@ELDEN_PROXY@/$PROXY/g" "$SSHCFG_IN" > "$tmp"
	put_keep_old "$tmp" /root/.ssh/config 600 root:root                    || die "put ssh config(root) 失败"
	put_keep_old "$tmp" "/home/$DEVUSER/.ssh/config" 600 "$DEVUSER:$DEVUSER" || die "put ssh config(user) 失败"
	rm -f "$tmp"
	log "  done（authorized_keys 未动）"
}

apply_profile() {
	step "2. B6 统一 env + 平板变体 credential helper（真源在 device/packaging/elden-userland/extra/）"
	local f
	for f in etc/profile.d/elden-dev.sh etc/profile.d/zz-proxy.sh etc/profile.d/zz-fnm.sh; do
		put_keep_old "$EXTRA/$f" "/$f" 644 root:root || die "put /$f 失败"
	done
	put_keep_old "$EXTRA/usr/local/bin/git-credential-glab" /usr/local/bin/git-credential-glab 755 root:root || die "put git-credential-glab 失败"
	log "  done（3 个 profile.d + 1 个 helper）"
}

apply_gitconfig() {
	step "3. B5 .gitconfig（平板变体）+ D5 落点目录 ~/repos"
	put_keep_old "$GITCFG" /root/.gitconfig 644 root:root                          || die "put .gitconfig(root) 失败"
	put_keep_old "$GITCFG" "/home/$DEVUSER/.gitconfig" 644 "$DEVUSER:$DEVUSER"      || die "put .gitconfig(user) 失败"
	dssh 30 "mkdir -p /home/$DEVUSER/repos; chown $DEVUSER:$DEVUSER /home/$DEVUSER/repos" || die "建 ~/repos 失败"
	log "  done"
}

apply_tools() {
	step "4. B3 最小档工具链（apt；不装 nodejs/npm）"
	local cmds missc pair c pkg pkgs=""
	cmds=$(printf '%s\n' $TOOL_PKGS | cut -d: -f1 | tr '\n' ' ')
	missc=$(dssh 60 "for c in $cmds; do command -v \$c >/dev/null 2>&1 || printf '%s ' \$c; done" 2>/dev/null)
	if [ -z "$missc" ]; then log "  最小档命令全在（无需 apt）"; return 0; fi
	for pair in $TOOL_PKGS; do
		c=${pair%%:*}; pkg=${pair##*:}
		case " $missc " in *" $c "*) pkgs="$pkgs $pkg" ;; esac
	done
	log "  缺命令: $missc"
	log "  apt-get install -y --no-install-recommends$pkgs（经宿主代理；S_TIMEOUT=900）"
	dssh 900 "DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends$pkgs 2>&1 | tail -6"
	log "  done"
}

apply_creds() {
	step "5. 凭据面（照报告 §B5/§2b 复用宿主既有件；**不打印/不落日志**）"
	local TF="$HOME/.config/pi-auto/tokens.env" GC="$HOME/.config/glab-cli"
	[ -r "$TF" ] || die "宿主 $TF 不可读 ⇒ 停（凭据面缺口，不自行造 token）"
	dssh 40 "mkdir -p /root/.config/pi-auto /home/$DEVUSER/.config/pi-auto; chmod 700 /root/.config/pi-auto /home/$DEVUSER/.config/pi-auto; chown $DEVUSER:$DEVUSER /home/$DEVUSER/.config/pi-auto" || die "建 pi-auto 目录失败"
	put_keep_old "$TF" /root/.config/pi-auto/tokens.env 600 root:root                       || die "put tokens.env(root) 失败"
	put_keep_old "$TF" "/home/$DEVUSER/.config/pi-auto/tokens.env" 600 "$DEVUSER:$DEVUSER"   || die "put tokens.env(user) 失败"
	log "  tokens.env → 两账户（0600）"
	if [ -r "$GC/config.yml" ]; then
		dssh 40 "mkdir -p /root/.config/glab-cli /home/$DEVUSER/.config/glab-cli; chmod 700 /root/.config/glab-cli /home/$DEVUSER/.config/glab-cli; chown $DEVUSER:$DEVUSER /home/$DEVUSER/.config/glab-cli" || die "建 glab-cli 目录失败"
		put_keep_old "$GC/config.yml" /root/.config/glab-cli/config.yml 600 root:root                     || die "put glab config(root) 失败"
		put_keep_old "$GC/config.yml" "/home/$DEVUSER/.config/glab-cli/config.yml" 600 "$DEVUSER:$DEVUSER" || die "put glab config(user) 失败"
		[ -r "$GC/aliases.yml" ] && { put_keep_old "$GC/aliases.yml" /root/.config/glab-cli/aliases.yml 600 root:root; put_keep_old "$GC/aliases.yml" "/home/$DEVUSER/.config/glab-cli/aliases.yml" 600 "$DEVUSER:$DEVUSER"; }
		log "  glab-cli config → 两账户（0600）"
	fi
	if command -v gh >/dev/null 2>&1 && gh auth token >/dev/null 2>&1; then
		log "  gh auth login --with-token（stdin 直灌，不落设备盘；两账户）"
		bash "$ROOT/device/scripts/device-lock.sh" bash -c '
			set -u
			SSHO="-o BatchMode=yes -o StrictHostKeyChecking=accept-new -o ConnectTimeout=8"
			gh auth token 2>/dev/null | timeout -k 5 40 ssh $SSHO '"${TAB:-root@192.168.7.1}"' "HTTPS_PROXY=http://'"$PROXY"' HTTP_PROXY=http://'"$PROXY"' HOME=/root gh auth login --with-token" >/dev/null 2>&1 || echo "  WARN: root gh login 失败"
			gh auth token 2>/dev/null | timeout -k 5 40 ssh $SSHO '"${TAB:-root@192.168.7.1}"' "HTTPS_PROXY=http://'"$PROXY"' HTTP_PROXY=http://'"$PROXY"' HOME=/home/'"$DEVUSER"' gh auth login --with-token" >/dev/null 2>&1 || echo "  WARN: user gh login 失败"
			timeout -k 5 30 ssh $SSHO '"${TAB:-root@192.168.7.1}"' "chown -R '"$DEVUSER:$DEVUSER"' /home/'"$DEVUSER"'/.config/gh 2>/dev/null; true" >/dev/null 2>&1 || true
		'
	else
		log "  宿主 gh 无可用 token ⇒ 跳过 gh 登录（需用户操作）"
	fi
}

# ---------------------------------------------------------------------------
case "$MODE" in
check)
	run_check; exit $? ;;
apply)
	preflight || exit 1
	apply_ssh || exit 1
	apply_profile || exit 1
	apply_gitconfig || exit 1
	apply_tools || exit 1
	if [ "$CREDS" = 1 ]; then apply_creds || exit 1; else log ""; log "（凭据面未动：加 --apply-creds 才做 —— 见 manifest 的 cred-* 行）"; fi
	run_check; exit $? ;;
esac
