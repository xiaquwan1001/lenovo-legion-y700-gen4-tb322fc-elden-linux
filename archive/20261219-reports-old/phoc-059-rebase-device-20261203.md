# phoc 0.59.0-rebase 件上机（T92，2026-12-03）

- 性质：设备窗（父代理手跑；本仓无人值守轮，用户不在场 ⇒ 不另问「可不可以重启会话」）。
- 件：`out/phoc-059-rebase-20261203/{phoc,libwlroots-0.20.so}`（由 `out/phoc-059-rebase-20261202/` 派生，**唯一改动 = RUNPATH**）。
- 判据清单：`.pi/plans/2026-12-02-新基线待测内容.md` P1–P8 / H1–H4。

## 0 为什么要改件（先记，防以后误判为「原件」）

出件（2026-12-02）把私有 `libwlroots-0.20.so` 规划到 `/usr/local/lib/elden/phoc-059`，上机前发现两条硬冲突：

1. 设备 `/etc/ld.so.conf.d/*.conf` 含 `/usr/local/lib` ⇒ 任一 `ldconfig` 会把**同名 SONAME** 全局顶掉 Debian `libwlroots-0.20`（phosh/其他 Wayland 客户端一起换库）；
2. `scripts/doctor/43-desktop-baseline.py` 的 B7 把 `/usr/local` 下含 `phoc|phosh` 的路径一律判 FAIL（白名单只对历史遗留件开口）。

⇒ 落点改 `/opt/elden-phoc-059`（不在 ld.so 默认路径、不被 B7 覆盖），`patchelf --set-rpath '$ORIGIN:/opt/elden-phoc-059'`：

| 件 | sha256 | 说明 |
|---|---|---|
| 出件 phoc（2026-12-02） | `80ae101c2a59677b925672e1f6116d646c21d3a71623d708dc8bfc0c537c22a1` | RUNPATH = `$ORIGIN:/usr/local/lib/elden/phoc-059` |
| 上机 phoc（2026-12-03） | `d5a7744346d983f52df3cdf8a74348caaa97378e39eff2ee4283c382825ca6d1` | RUNPATH = `$ORIGIN:/opt/elden-phoc-059`（唯一改动） |
| libwlroots-0.20.so | `49eaa821b0c4fe24b1dc539fc56a3078ce820536dc4c06cff027cf3e629ab85e` | 与出件逐字节相同 |

安装器入仓：`scripts/phoc-059-rebase-install.sh`（`--check/--install/--uninstall`，两层防护 = `dpkg-divert --package elden-phoc-059-override --rename` + `apt-mark hold phoc`）。

## 1 上机前基线（P1）

```
FORCE=1 scripts/check-doctor.sh --only 43   → 汇总: FAIL=0  WARN=3
/usr/bin/phoc = 0f2b6bd8f4627663（Debian 0.59.0-1 原件，dpkg -S = phoc）
divert 缺失 / hold 缺失 / /opt/elden-phoc-059 不存在
```

## 2 安装与判据（上机实测）

```console
$ sh /tmp/phoc-059/phoc-059-rebase-install.sh --install ./phoc ./libwlroots-0.20.so
正在添加 通过 elden-phoc-059-override 从 /usr/bin/phoc 到 /usr/bin/phoc.dpkg-dist 的转移
== 现状
    /usr/bin/phoc = d5a7744346d983f5 (839520 B)                      ← 自编件
    /usr/bin/phoc.dpkg-dist = 0f2b6bd8f4627663 (1775992 B)           ← forky 0.59.0-1 原件（回滚件）
    /opt/elden-phoc-059/libwlroots-0.20.so = 49eaa821b0c4fe24 (1737056 B)
    divert: 在位    hold: 在位
    补丁标记 phoc-gesture-edge-swipe / linux_drm_syncobj / input_popup / edge_swipe: 全部 存在
```

| 判据 | 读数 |
|---|---|
| P2 件身份 | `dpkg -S /usr/bin/phoc` = `elden-phoc-059-override 导致转移自…`；`dpkg -V phoc` **无输出**（rc=0） |
| P3 会话可达 | `systemctl --failed` 空；`ps -eo comm \| grep -cE '^phoc'` = 1 |
| P6 刷新率 | `wlr-randr`：`1904x3040` 列出 165(preferred,current)/144/120/90/60/40/30/24 ⇒ 非 preferred 档位可选 |

## 3 会话重启 ⇒ 失败并回滚（**本轮结论 = 件不可用**）

```console
$ systemctl restart greetd            # 装入新件后重启会话
$ systemctl status greetd   → failed (start-limit-hit)
$ journalctl -u greetd -n 5 -o cat
error: check_children: greeter exited without creating a session
$ runuser -u xuqianhui1001 -- /usr/bin/phoc -S -E true
/usr/bin/phoc: error while loading shared libraries:
    libgnome-desktop-3.so.20: cannot open shared object file: No such file or directory
```

- 真因：设备 forky 的 `libgnome-desktop-3-21 51.0-1` 提供 SONAME **`.so.21`**；我们件 `NEEDED` 要 **`.so.20`**（trixie/44.x）。
  交叉 sysroot `out/sysroot-sid-arm64` 的 gnome-desktop 仍是 44.x ⇒ 件按旧 soname 链接。**同一根因也打死 stevia 件**（见 `archive/20261219-reports-old/stevia-059-rebase-device-20261203.md`）。
- 回滚：`sh /tmp/phoc-059/phoc-059-rebase-install.sh --uninstall` + `systemctl reset-failed greetd && systemctl restart greetd`
  ⇒ `greetd active`、`phoc`/`phosh`/`phosh-osk-stevi` 进程都在、`/usr/bin/phoc` = `0f2b6bd8…`（原件）、`dpkg -V phoc` 无输出。
- **回滚脚本自身的坑（已记，待改）**：`--uninstall` 先 `install .dpkg-dist → /usr/bin/phoc` 再 `dpkg-divert --remove`，
  而 `--remove` 要把 `.dpkg-dist` 改回 `/usr/bin/phoc` ⇒ 报「会覆盖 /usr/bin/phoc」并留下 divert。
  手工收尾 = `rm -f /usr/bin/phoc && dpkg-divert --package elden-phoc-059-override --divert /usr/bin/phoc.dpkg-dist --rename --remove /usr/bin/phoc`
  （`--remove` 顺手把原件改名回来）。正确顺序是**先撤 divert、再按需补拷**。

## 4 处置与下一步

- 设备已回滚到 Debian 原件；`versions/local-bins.tsv` 的 phoc 行在本轮结束时**撤回**（无 divert 就没有登记对象）。
- 下一步（本轮已派 lane H5）：把 `out/sysroot-sid-arm64` 的 gnome-desktop 升到 forky 51.0-1 并重编 phoc/stevia 两件，
  判据 = `readelf -d <件> | grep gnome-desktop` 出 **`.so.21`**、四枚/十枚补丁标记仍在、max GLIBC ≤ 2.43。
  重编件到位后按本文 §2 的同一脚本重跑（脚本已入仓 `scripts/phoc-059-rebase-install.sh`）。
- 待测内容里 P4/P5/P7/P8 与 H1–H4 **本轮未做**（P4/P5 依赖新件生效；H 类需真人）。

## 5 第二轮上机（lane H5 重编件，2026-12-03 06:2x）—— ✅ 通过

- 新件：`out/phoc-059-rebase-20261203/phoc` = `9e422d7bae1e11c1d56c5f2bdaba4bf251c215365c185cbdf476443351cbb5ee`（`NEEDED` = `libgnome-desktop-3.so.21`），
  私有 wlroots 仍 `49eaa821…`；上机前判据 `scripts/preinstall-soname-check.sh out/phoc-059-rebase-20261203/phoc …` = 17/17 可解析
  （**同一脚本对旧件 `phoc.glibc234-abi20` 判 FAIL，缺 `libgnome-desktop-3.so.20`** ⇒ 判据有判别力，不是恒绿）。
- 安装 + `systemctl restart greetd` 后读数：

| 判据 | 读数 |
|---|---|
| greetd / 会话 | `active`；`phoc` 26994、`phosh` 27067、`phosh-osk-stevi` 28083 同时在跑 |
| P2 件身份 | `/usr/bin/phoc` = `9e422d7b…`；`dpkg -V phoc` 无输出（rc=0）；`.dpkg-dist` = `0f2b6bd8…`（原件仍在） |
| P3 | `systemctl --failed` 空；`ps -eo comm \| grep -cE '^phoc'` = 1 |
| P6 刷新率 | `wlr-randr` DSI-1：165(preferred,current)/144/120/90/60/40/30/24 |
| 渲染 | journal：`GL renderer: Adreno (TM) 830v1` / `OpenGL ES 3.2 Mesa 26.2.7-1`（**GPU 渲染在跑，`/etc/elden-soft-render` 不存在** ⇒ T89 的软合成规避本轮未启用也能起桌面，属新观测） |
| 截屏 | `grim /tmp/shot.png` = 91 876 B（有真实画面） |
| P1（宿主） | `FORCE=1 scripts/check-doctor.sh --only 43` → **FAIL=0 WARN=5**（= 基线 3 + 本次两条已登记 divert，符合新 B6 设计） |
| syncobj | **已修正确认（2026-12-03 08:2x）**：先前「= 0」是假红 —— 设备 forky 迁移后没有 `wayland-info`；补装 `wayland-utils 1.3.0-1` 后 = **1**（58 globals）。见 `archive/20261219-reports-old/osk-user-feedback-20261203.md` §4 |

### 新开项（T97，下一轮定位，不阻塞本轮）

patch 6（`desktop: Advertise linux-drm-syncobj-v1`）在 0.59 rebase 里是**唯一手工裁决的 hunk**（`meta.txt` 记 1 hunk 手工），
本轮实测：二进制里有该 patch 的日志串（`strings \| grep -c "Explicit synchronization"` = 1），但运行时既没广告 global、也没打日志。
两种可能：① 这段代码在 greeter 模式下没走到；② `wlr_renderer->features.timeline` / `wlr_backend->features.timeline` 为假且日志被 GLib 过滤。
下一轮判据 = 在 `desktop.c:751` 前后加 `g_printerr`（绕过 GLib 过滤）复跑，再看 `wlr_backend->features.timeline` 在 DRM 后端下的取值。
**不影响 droidloom 55**（它的日志明确写 `the compositor has no explicit sync; fences ride on the DMA-BUFs` 后照常起来，17 个应用可用）。
