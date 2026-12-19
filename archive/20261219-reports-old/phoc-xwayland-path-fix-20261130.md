# phoc 0.59 Xwayland 路径修正（T72 / PITFALLS #787）— 2026-11-30

## 结论：PASS（方案 A：wrapper 运行期 `WLR_XWAYLAND` 覆盖，零重编）

### 事实更正（重要）
- **phoc 0.59 没有 `xwayland-path` meson 选项**（`meson_options.txt` 只有 feature `xwayland`）。
- `XWAYLAND_PATH` 字符串编译进 **wlroots-0.20 subproject**：`subprojects/wlroots-0.20.x/xwayland/meson.build:78`
  `internal_config.set_quoted('XWAYLAND_PATH', xwayland.get_variable('xwayland'))`，
  取自 pkg-config `xwayland` 变量 → staging 文件 `build/sync-phoc-20261129/_opt/xserver/share/pkgconfig/xwayland.pc`
  （`prefix=.../_opt/xserver`），经 `_tools/pkg-config-host.sh` 的 `PKG_CONFIG_LIBDIR` 拾取。
- wlroots 运行期官方覆盖口子：`xwayland/server.c:124-129` 优先读环境变量 **`WLR_XWAYLAND`**。
- supervisor 决策 = 方案 A（wrapper 加 env，改动全在白名单内），已按此执行。

## 改动（仓库内）
- `scripts/phoc-059-deploy.sh`：wrapper 生成行加 `WLR_XWAYLAND=/usr/bin/Xwayland` + 2026-11-30 注释（#787 指针）。
- `scripts/deploy-desktop-shell.sh`：PKGS 依赖节加 `xwayland`（头注 a) 同步）。
- `packaging/elden-userland/tools/verify.sh`：新增 **F3** 判据：`command -v Xwayland` 在位 +
  会话内 `xdpyinfo :0` 可达（不判「X0 socket 一定在」——lazy 模式无客户端时 socket 可能刚消失）。

## 设备侧动作（全程 `scripts/device-lock.sh` 锁内）
- 备份 → `/root/phoc-backup-xwayland-20261130/`：
  - `phoc.bin.093236` sha256=`7acff84d046b312ebc574dffb706a96ad77ac8ea937973c84abf20e0d6048415`（现役 0.59 主件 8906384 B）
  - `phoc.wrapper.093236` sha256=`d5d86efe46b91f79b34585fa3d4d50df47c4bfef914a65a4ff259be931c408da`（旧 wrapper 257 B）
- 新 wrapper 同目录 tmp 名 `/usr/bin/phoc.new` + `mv -f` 原子替换（未 truncate 原地）。
- `systemctl restart greetd` × 2（第一轮软链仍在；第二轮删软链后）。

## 判据原始输出（关键行）
- **Round 1（软链在）**：
  `Xwayland[470504]: [xwayland/server.c:126] Using Xwayland binary '/usr/bin/Xwayland' due to WLR_XWAYLAND`
- **Round 2（软链已删，`_opt/xserver/bin` 目录整个移除）**：
  `phoc[473664]: [xwayland/server.c:108] Starting Xwayland on :0`
  `phoc[473664]: [xwayland/server.c:126] Using Xwayland binary '/usr/bin/Xwayland' due to WLR_XWAYLAND`
  09:32 之后 `Cannot find Xwayland` 出现次数 = **0**（修复前全 boot 累计 14 次）。
- `xdpyinfo`：`name of display: :0` / `X.Org version: 24.1.6`（xwayland 2:24.1.6-1）。
- `/tmp/.X11-unix/X0` 在（xuqianhui1001, 09:33）。
- 回归：phoc×3 / phosh×1 进程在；`lisgd-edge-swipe` = active；grim 截图 148545 B（两轮一致非空）；
  piliplus journal 无 abort 记录；`systemctl --failed` 空；`/lib/modules` 6 个内核目录、`lsmod` 51 行。

## 回滚命令
```sh
cp -a /root/phoc-backup-xwayland-20261130/phoc.wrapper.093236 /usr/bin/phoc   # 恢复旧 wrapper
# 若需彻底回旧二进制链路，另见 /root/phoc-backup-phoc059 与 divert（elden-phoc-override）账
systemctl restart greetd
# 软链恢复（如需要）：
mkdir -p /home/xuqianhui/y700-elden/build/sync-phoc-20261129/_opt/xserver/bin
ln -sfn /usr/bin/Xwayland /home/xuqianhui/y700-elden/build/sync-phoc-20261129/_opt/xserver/bin/Xwayland
```

## 备注
- `phoc-059-deploy.sh` 的 bundle 流程（LIBDIR=phoc059 + sha 500e32cd 门）与当前在役链路
  （phoc-ime-20261129）不同，本轮**未跑整脚本**，只改了其 wrapper 生成节并对在役 wrapper 做同形修补。
- 槽位：本任务零编译（方案 A），未占用 build-slot/mem-slot，无需 drop。
- 后续若真要编译期固化：改 `_opt/xserver/share/pkgconfig/xwayland.pc` 的 `xwayland=` 变量或从
  `pkg-config-host.sh` 的 LIBDIR 里去掉 staging xserver pc（超白名单，需另授权）。
