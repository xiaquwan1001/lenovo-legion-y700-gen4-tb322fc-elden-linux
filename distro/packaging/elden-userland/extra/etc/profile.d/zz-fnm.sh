# /etc/profile.d/zz-fnm.sh — fnm（Node 版本管理）的 shell hook
#
# 真源：packaging/elden-userland/extra/etc/profile.d/zz-fnm.sh（2026-12-19 入仓）
# 出处：DEVICE/dev-terminal.md §1（「共享目录 FNM_DIR=/usr/local/share/fnm（hook 在 /etc/profile.d/zz-fnm.sh，
#       --use-on-cd）」）。12-08 建的件，只活在报告/文档正文。
# 约束：
#   * 设备侧只写 POSIX sh。
#   * **不装 apt 的 nodejs/npm**（375 包 + 与 fnm 抢 PATH，DEVICE/dev-terminal.md §1 备注）；node 只由 fnm 提供。
#   * fnm 未装时（当前 D3=A 最小档就是）本件为 no-op：一条命令都不 eval。
#   * fnm 的官方 `fnm-linux.zip` 是 x86_64，aarch64 必须取 `fnm-arm64.zip`（否则报「可执行文件格式错误」）。

[ -d /usr/local/share/fnm ] && export FNM_DIR=/usr/local/share/fnm

if command -v fnm >/dev/null 2>&1; then
	eval "$(fnm env --use-on-cd --shell sh 2>/dev/null)"
fi
