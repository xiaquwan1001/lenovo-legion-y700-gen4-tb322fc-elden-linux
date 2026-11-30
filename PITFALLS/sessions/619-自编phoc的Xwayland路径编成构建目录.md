## #787 自编 phoc 把 Xwayland 路径编成**主机构建目录** ⇒ 设备上永远没有 X11（老应用全废，桌面照样绿）

**日期**：2026-11-30（父代理实测）

### 现象

- `PiliPlus`/`Bettbox` 这类 GTK/Flutter 客户端报 EGL 错（见 #786）；X11 系应用更是直接起不来。
- `/tmp/.X11-unix/` 空、`ps -eo comm | grep -cx Xwayland` = **0**；`dpkg -l xwayland` = `un`（**这台根从来没装过 xwayland 包**）。

### 判据（一句话拿到根因）

```sh
journalctl --user -b --no-pager | grep -i xwayland | tail -3
# 11月30 06:10:11 elden phoc[237961]: [xwayland/server.c:473] Cannot find Xwayland binary
#   "/home/xuqianhui/y700-elden/build/sync-phoc-20261129/_opt/xserver/bin/Xwayland"
# Failed to initialize Xwayland
strings /usr/local/lib/phoc-ime-20261129/phoc | grep -F "xserver/bin/Xwayland"
```

- `/usr/bin/phoc` 是 **wrapper**（`elden-phoc-override` divert，257 B，`exec env LD_LIBRARY_PATH=/usr/local/lib/phoc-ime-20261129 …/phoc`）。
- 该 0.59 自编件的 `XWAYLAND_PATH` 由 **wlroots 子项目的 `xwayland.pc`** 决定（phoc 无 `xwayland-path` 选项），**这次被编成了构建 staging 目录**（`_opt/xserver/bin/Xwayland`），
  设备上既没有这个目录、也没装 `xwayland` 包 ⇒ 每次会话启动都 `Failed to initialize Xwayland`。
- 桌面本身完全正常（phoc/phosh/grim 全绿）⇒ **没有 X11 也能「看起来一切正常」**，所以这个缺口能潜伏很久。

### 现役处置（2026-11-30，本机规避）

```sh
apt-get install -y xwayland              # 设备上装了 2 个包（xwayland 2:24.1.6-1 + libxcvt0）
mkdir -p /home/xuqianhui/y700-elden/build/sync-phoc-20261129/_opt/xserver/bin
ln -sfn /usr/bin/Xwayland /home/xuqianhui/y700-elden/build/sync-phoc-20261129/_opt/xserver/bin/Xwayland
# 生效需一次会话重启（phoc 只在启动时拉 Xwayland）
```

### 正解（已立 T72，别把软链当长期方案）

**正解（2026-11-30 实测落地）= wrapper 里加 `WLR_XWAYLAND=/usr/bin/Xwayland`**：phoc 0.59 **没有** `xwayland-path` meson 选项，`XWAYLAND_PATH` 编在 wlroots 0.20 subproject 里（取自 staging 的 `xwayland.pc`）；wlroots 运行期口子见 `subprojects/wlroots-0.20.x/xwayland/server.c:124-129`，journal 会打 `Using Xwayland binary '/usr/bin/Xwayland' due to WLR_XWAYLAND`。
并把它写进 `scripts/phoc-059-deploy.sh` 的编译参数里；验收 = 重启后 `Xwayland` 进程 1 个 + `/tmp/.X11-unix/X0` 有 socket + `DISPLAY=:0 xdpyinfo` 通。

**指针**：`TASKS/next/T72.md`、`scripts/phoc-059-deploy.sh`、PITFALLS `#786`（同一轮的 EGL 面）。
