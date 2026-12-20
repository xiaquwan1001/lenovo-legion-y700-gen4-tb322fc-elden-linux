#!/bin/sh
# stevia-osk-alternatives-align.sh — 把自编 stevia overlay 的安装方式对齐 Debian/Mobian 的
# `Phosh-OSK` update-alternatives 布局（**默认 dry-run**）。
#
# 为什么（2026-12-02，stevia issue #128 被 guidog 以「See how this is handled in Mobian and BengalOS」关闭）：
#   Debian 的 phosh-osk-stevia 包**不直接装 canonical 名**，而是把两个文件装到
#   /usr/share/phosh-osk-stevia/ 再由 alternatives 提供：
#     Name: Phosh-OSK
#     Link: /usr/share/applications/sm.puri.OSK0.desktop
#     Alternative: /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop
#     Priority: 30
#     Dependents:
#       /usr/lib/systemd/user/mobi.phosh.OSK.service Phosh-OSK.service
#         /usr/share/phosh-osk-stevia/mobi.phosh.Stevia.service
#   （原文 = https://sources.debian.org/data/main/p/phosh-osk-stevia/0.59.0-1/debian/phosh-osk-stevia.alternatives）
#   我们之前是「meson install 到 /usr/local」⇒ 同时占了 /usr/local/share/applications/sm.puri.OSK0.desktop
#   （XDG 里压过 /usr/share 的 alternatives 链接）**和** /usr/lib/systemd/user/mobi.phosh.OSK.service
#   ⇒ 同一时刻存在两条启动路径，互相撞 D-Bus 名（PITFALLS #818）。
#
# 本脚本做的事（--apply 才动设备）：
#   1) 把自编件搬到 /usr/share/phosh-osk-stevia/（desktop + unit 各一份，改名 mobi.phosh.Stevia.*）
#   2) update-alternatives --install 两条（desktop 链接 + unit 依赖），priority 30（与 Debian 一致）
#   3) 删掉 /usr/local 下压住 alternatives 的那两个文件
#   4) 校验：alternatives 指向我们；/usr/local 无残留；unit 与 desktop 都解析到同一份文件
# 回退：--rollback 把 alternatives 移除并把 /usr/local 的两份文件按备份放回。
set -eu
HOST=${HOST:-root@192.168.7.1}
MODE=dry
for a in "$@"; do case "$a" in --apply) MODE=apply ;; --rollback) MODE=rollback ;; *) echo "unknown arg $a" >&2; exit 2 ;; esac; done

STAGE=/usr/share/phosh-osk-stevia
DESK=$STAGE/mobi.phosh.Stevia.desktop
UNIT=$STAGE/mobi.phosh.Stevia.service
LINK_DESK=/usr/share/applications/sm.puri.OSK0.desktop
LINK_UNIT=/usr/lib/systemd/user/mobi.phosh.OSK.service
OUR_DESK=/usr/local/share/applications/sm.puri.OSK0.desktop
OUR_UNIT=/usr/lib/systemd/user/mobi.phosh.OSK.service
# Debian forky/nightly 的 phosh-osk-stevia 注册的正是 30（低于 squeekboard 50 / osk-stub 60）。
# 对齐口径（2026-12-02 报告 reports/mobian-bengalos-desktop-baseline-20261202.md §4.2）：
#   **沿用 30**，但本机必须先把 osk-stub 0.46 摘掉（Debian 的 stevia 用 Breaks/Replaces 干这件事），
#   否则 auto 模式按 60 > 30 仍会挑 stub。摘掉后候选只剩 stevia ⇒ auto 也就等于我们，无需 --set。
# 想在不摘 stub 的前提下强制 stevia，才用 PRIO=70 + --set（那是本机临时手段，写进台账）。
PRIO=${PRIO:-30}
FORCE_SET=${FORCE_SET:-0}   # 1 = 追加 --set（仅当 PRIO>60 与 stub 并存时需要）

run() { echo "+ $*"; [ "$MODE" = dry ] || "$@"; }

case "$MODE" in
apply)
  # 0) 备份将被删除/覆盖的文件
  run ssh "$HOST" 'set -e; ts=$(date -u +%Y%m%dT%H%M%SZ); mkdir -p /root/osk-align-$ts;
    cp -a /usr/local/share/applications/sm.puri.OSK0.desktop /root/osk-align-$ts/ 2>/dev/null || true;
    [ -f /usr/lib/systemd/user/mobi.phosh.OSK.service ] && cp -a /usr/lib/systemd/user/mobi.phosh.OSK.service /root/osk-align-$ts/ || true;
    ln -sfn /root/osk-align-$ts /root/osk-align-latest; echo "backup: /root/osk-align-$ts"'
  # 1) 搬到 distro 布局
  run ssh "$HOST" "install -Dm644 $OUR_DESK $DESK"
  run ssh "$HOST" "install -Dm644 $OUR_UNIT $UNIT"
  # 2) **腾位**：官方 stevia 把 /usr/lib/systemd/user/mobi.phosh.OSK.service 当 alternatives 的
  #    slave 目标路径（§4.2/§4.4），而本机该路径被一个手写实体文件占着 ⇒ 不腾位 --install 会拒绝。
  #    同时对 Link（desktop）也做同样的「非符号链接就腾位」处理。
  run ssh "$HOST" 'set -e; ts=$(date -u +%Y%m%dT%H%M%SZ); b=/root/osk-align-$ts; mkdir -p $b;
    for f in /usr/share/applications/sm.puri.OSK0.desktop /usr/lib/systemd/user/mobi.phosh.OSK.service; do
      if [ -e "$f" ] && [ ! -L "$f" ]; then cp -a "$f" "$b/"; rm -f "$f"; echo "vacated: $f"; fi;
    done; ln -sfn $b /root/osk-align-latest'
  # 3) alternatives（desktop 链接 + unit 依赖，与 Debian 同形）
  run ssh "$HOST" "update-alternatives --install $LINK_DESK Phosh-OSK $DESK $PRIO \
      --slave $LINK_UNIT Phosh-OSK.service $UNIT"
  if [ "$FORCE_SET" = 1 ]; then
    run ssh "$HOST" "update-alternatives --set Phosh-OSK $DESK"
  fi
  # 4) 删掉 /usr/local 的压盖件（XDG_DATA_DIRS 里 /usr/local 先命中，会遮蔽 /usr/share 的 Link）
  run ssh "$HOST" "rm -f $OUR_DESK"
  # 5) 校验
  run ssh "$HOST" "update-alternatives --query Phosh-OSK | head -20; echo ---; \
      readlink -f $LINK_DESK; readlink -f $LINK_UNIT; ls -l $OUR_DESK 2>&1 | head -1; \
      echo '--- osk-stub 仍在？(auto 下 60>30 会抢)'; dpkg-query -W -f='\${Status}\n' phosh-osk-stub 2>/dev/null"
  echo "提示：若 phosh-osk-stub 仍 installed，auto 模式会挑它（priority 60）。彻底对齐 Debian 的做法是先 \`apt-get purge phosh-osk-stub\`。"
  echo "APPLY done。重启 OSK 让它从 unit 路径起来（**不要** start 一个额外的 systemd unit，见 PITFALLS #818）："
  echo "  ssh $HOST 'setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus pkill -f \"[p]hosh-osk-stevi\"'"
  ;;
rollback)
  run ssh "$HOST" "update-alternatives --remove Phosh-OSK $DESK || true"
  run ssh "$HOST" "update-alternatives --auto Phosh-OSK || true"
  # 把腾位时移走的两份实体文件放回去（desktop 回 /usr/local，unit 回 /usr/lib —— 恢复成 P1 之前的样子）
  run ssh "$HOST" 'set -e; b=$(readlink -f /root/osk-align-latest); \
    [ -f "$b/sm.puri.OSK0.desktop" ] && cp -a "$b/sm.puri.OSK0.desktop" /usr/local/share/applications/ || true; \
    [ -f "$b/mobi.phosh.OSK.service" ] && cp -a "$b/mobi.phosh.OSK.service" /usr/lib/systemd/user/ || true; \
    ls -l /usr/local/share/applications/sm.puri.OSK0.desktop /usr/lib/systemd/user/mobi.phosh.OSK.service 2>&1 | head -4'
  echo "ROLLBACK done（/usr/share/phosh-osk-stevia 留着无害）"
  ;;
dry)
  echo "== 当前状态（只读）"
  ssh "$HOST" "echo '[alternatives]'; update-alternatives --query Phosh-OSK 2>&1 | head -12; \
    echo '[解析结果]'; readlink -f $LINK_DESK; readlink -f $LINK_UNIT; \
    echo '[我们的压盖件]'; ls -l $OUR_DESK 2>&1 | head -2"
  echo
  echo "== 将执行（--apply）："
  echo "  install $OUR_DESK -> $DESK; install $OUR_UNIT -> $UNIT"
  echo "  腾位: $LINK_DESK / $LINK_UNIT 若为实体文件则备份到 /root/osk-align-<ts>/ 后删除"
  echo "  update-alternatives --install $LINK_DESK Phosh-OSK $DESK $PRIO --slave $LINK_UNIT Phosh-OSK.service $UNIT"
  echo "  (PRIO=$PRIO 与 Debian forky 一致；只有 PRIO>60 且 osk-stub 仍在时才需要 FORCE_SET=1)"
  echo "  rm -f $OUR_DESK"
  ;;
esac
