## #823 交叉 sysroot 的 soname 必须对齐**设备实际**的库：gnome-desktop `.so.20` vs `.so.21` ⇒ phoc/stevia 两件上机即死

- 事实（2026-12-03 设备窗实测，两件各撞一次）：
  设备（Debian forky）装的是 `libgnome-desktop-3-21 51.0-1`，SONAME = **`libgnome-desktop-3.so.21`**；
  我们 2026-12-02/03 交叉编的 `phoc 0.59 + 7 补丁` 与 `phosh-osk-stevia 0.59 + 10 补丁` 的 `NEEDED` 里是 **`.so.20`**
  （交叉 sysroot `out/sysroot-sid-arm64` 的 gnome-desktop 仍是 trixie 44.x，而同一 sysroot 的 glibc 已是 forky 2.43 ⇒ **混装**）。
  后果：
  ```console
  $ /usr/bin/phoc -S -E true
  /usr/bin/phoc: error while loading shared libraries: libgnome-desktop-3.so.20: cannot open shared object file
  $ systemctl status greetd → failed；journalctl -u greetd → "greeter exited without creating a session"
  $ journalctl -b | grep stevia → mobi.phosh.OSK.service: Main process exited, code=exited, status=127/n-a
  ```
  即 **桌面整屏起不来 + OSK 起不来**（两者都靠 gnome-desktop）；回滚到 Debian 原件后立即恢复。
- 判据（上机**前**就能查，别再等屏幕黑掉才发现）：
  ```console
  # 件侧：期望的动态库名集合
  readelf -d out/<件> | awk '/NEEDED/{print $5}' | tr -d '[]' | sort -u > /tmp/need.txt
  # 设备侧：实际能解析的名字集合
  ssh root@<dev> 'ldconfig -p | awk "{print \$1}" | sort -u' > /tmp/have.txt
  comm -23 /tmp/need.txt /tmp/have.txt      # 非空 ⇒ 装了也起不来
  ```
  （脚本化入口 = `scripts/preinstall-soname-check.sh <件…>`。）
- 一般化：**交叉 sysroot 是「发行版快照」，不是「本机 ABI」**。任何在 sysroot 里做过半升级（glibc 已 forky、库仍 trixie）的环境，
  必须用上面的 `comm -23` 对目标机 `ldconfig -p` 做一次差集；`file`/`max GLIBC`/补丁标记全绿**不能**替代这一条
  （本次三样都全绿，件仍然一件都跑不起来）。
- 修法与落点：把 sysroot 的 gnome-desktop 升到 forky 51.0-1 后重编两件（`archive/20261219-reports-old/forky-abi20-abi21-rebuild-20261203.md`）；
  上机/回滚脚本 = `scripts/phoc-059-rebase-install.sh`（`--uninstall` 必须**先撤 divert** 再谈补拷，否则 `dpkg-divert --remove` 报「会覆盖 /usr/bin/phoc」）。
