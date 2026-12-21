# phosh 应用网格长按菜单：「标记为适合移动应用」+「卸载」（2026-11-30）

**一句话：两项菜单在设备上实测可用。**lane 交件 = 源码补丁 2 枚 + 设备侧 helper；父代理复核时**补上了缺失的 3 枚既有补丁**
（reclaim 0001/0002 + report-scale）重编、部署到设备并做了屏幕级验证：长按应用图标 → 菜单出现 `Mark as Mobile Friendly` /
`Unmark as Mobile Friendly` 与 `卸载`；标记项实测改写 `force-adaptive`（加/删各一次）；卸载项实测走完「dpkg 认包 → 保护名单 →
`apt-get remove -s` 模拟 → zenity 确认」，取消/超时后 `zutty` 仍在（未删）。
产物 = `out/phosh-appmenu-20261130/`；设备备份 = `/root/phosh-backup-20261130/`。

## 1. 结论表（判据逐项 + 实测数字）

| # | 判据 | 结果 | 实测 |
|---|---|---|---|
| ① | 补丁对 v0.59.0 干净 `git apply` | **PASS** | 0001 单独 `--check` 干净；0002 单独干净（hunk 偏移 −124 / −124 / −132，无 fuzz）；0001+0002 顺序 apply rc=0。`gate1-apply.log` |
| ② | `ninja` 全绿 | **PASS** | `535/535`，rc=0；4 条 warning 全为既有 `src/camera-manager.c` 的 `-Wswitch-default`，与本次改动无关 |
| ③ | `file` 产物 = aarch64 | **PASS** | `phosh`: `ELF 64-bit LSB pie executable, ARM aarch64, ... GNU/Linux 3.7.0`；`libphosh-0.45.so.0`: `ELF 64-bit LSB shared object, ARM aarch64` |
| ④ | `readelf -d` NEEDED 无缺失 | **PASS** | `phosh` NEEDED=39、`libphosh-0.45.so.0` NEEDED=39，对 `out/sysroot-sid-arm64` 逐个 `find`，**missing 0** |
| ⑤ | gresource 可 extract 出新增 label/action | **PASS** | `/mobi/phosh/ui/app-grid-button.ui`（phosh 与 libphosh 内的 gresource 都能取）：`Mark as Mobile Friendly`、`app-btn.mobile-friendly-add`、`Unmark as Mobile Friendly`、`app-btn.mobile-friendly-remove` 4 行全中 |
| ⑥ | `nm -D --defined-only` 零删除 | **PASS** | 基线（`out/phosh059-stage/phosh_0.59.0_arm64.deb` 内库）**159** 符号；本轮 **159**；`comm -23` **removed = 0**，added = 0（新增函数全 `static`） |
| ⑦ | helper `sh -n` + `--selftest` + `--dry-run` | **PASS** | `sh -n` OK；`--selftest` = `PASS (34 checks)`，rc=0；`--dry-run`：`apport-gtk.desktop` → rc=0 打印 `# would run: sudo -n apt-get remove -y apport-gtk`；`org.gnome.Nautilus.desktop` → rc=1「removal would touch 5 packages (limit 3)」；`no-such-app.desktop` → rc=2「not found」。`gate7-helper.log` |

附带实测：`phosh` / `libphosh-0.45.so.0` 的 max GLIBC 均 **2.39**（≤ 设备 2.41）。

## 2. 改动/补丁清单

| 文件 | 行数 | 内容 |
|---|---|---|
| `patches-userland/phosh-appmenu-20261130/0001-app-grid-button-Add-Mark-Unmark-as-Mobile-Friendly-m.patch` | +178 (c +168 / ui +10) | `src/ui/app-grid-button.ui` 两个 `<item>`；`src/app-grid-button.c`：`app_info_is_natively_adaptive()`（`g_ascii_strdown`+`g_strstr_len`，**不用** `g_ascii_strcasestr`——GLib 无此函数，首版即编不过）、`update_mobile_friendly_actions()`、`mobile_friendly_set()`（`g_settings_set_strv` 增/删 `force-adaptive`）、两个 activate 回调、`entries[]`、`init()` 初始 disabled、`set_app_info()` 末尾重算 |
| `patches-userland/phosh-appmenu-20261130/0002-app-grid-button-Uninstall-via-local-helper-when-gnom.patch` | +34 | `spawn_elden_app_uninstall()`（`g_spawn_async` + `G_SPAWN_SEARCH_PATH`，失败走 `phosh_shell_show_notification_for_app()`）；`uninstall_activated()` 在 `!phosh_util_have_gnome_software(FALSE)` 时改走 helper（gnome-software 存在时**原逻辑不动**）；`init()` 的 `!have_gnome_software` 分支里 `g_find_program_in_path("elden-app-uninstall")` 命中则把 `uninstall` action 置 enabled；`view-details` 保持禁用 |
| `packaging/elden-userland/extra/usr/local/bin/elden-app-uninstall` | 约 390 行 POSIX sh | desktop id → `.desktop` → `dpkg -S` → 保护名单 → `apt-get remove -s` 模拟（Remv 清单过名单 + `MAX_REMOVALS=3`）→ `zenity --question`（30 s 超时/非交互即拒）→ `sudo -n apt-get remove -y` → `zenity --info/--error`；`--dry-run`、`--selftest`（34 项，含 desktop→路径 4 例、`dpkg -S` 解析去重剥 arch、19 条名单正例 + 5 条负例、Remv 解析、阈值 1/2/3 过 + 0/4/17 拒） |

`patches-userland/phosh-appmenu-20261130/README.md`（现状/根因/改法/判据/上机/回滚/诚实边界）、
`mr-draft.md`（上游 MR 草稿；**0001 适合上游、0002 明确标注不适合**）。

## 3. 产物（`out/phosh-appmenu-20261130/`，**未删**）

| 文件 | 大小 | sha256 |
|---|---|---|
| `phosh`（/usr/libexec/phosh） | 10,693,672 B | `326f51a5de36f39834d7257950c17267050582999389fa85ce0ab403209f9831` |
| `libphosh-0.45.so.0` | 10,814,064 B | `e2b96c7821b5c91334bd67ea5ed1dd9df49083c7c8276426cdae39d272fedb90` |
| `elden-app-uninstall` | 11,946 B（0755） | `2cf102d7d6856d7603abfd19d9b92d40a1477799a81e33c45185363d82999861` |
| `SHA256SUMS` | — | 上面三行 |
| `gate1-apply.log` / `gate2-5-evidence.log` / `gate7-helper.log` | — | 判据原始输出 |
| `pc-originals-before-prefix-fix.tar.gz` | 45,023 B | 编期 sysroot `.pc` 原件备份（见 §6） |

两件 ELF 均 **未 strip**（带 debug_info，与 `archive/20261219-reports-old/phosh-059-build-20261129.md` 口径一致），上机可 `strip` 或直接落。

## 4. 上机步骤（**父代理执行**，本 lane 未碰设备）

见 `patches-userland/phosh-appmenu-20261130/README.md` §4。要点：

1. 先备份 `/usr/libexec/phosh` 与 `libphosh-0.45.so.0`（`.bak-appmenu-20261130`）。
2. **二进制与库同批落**（必须同源），helper 落 `/usr/local/bin/elden-app-uninstall`（0755）。
3. 重启 phosh 会话（`systemctl restart --user phosh.service` 或整机重启）。
4. 目视：长按非 adaptive 应用（如 firefox-esr）→ 出现 `Mark as Mobile Friendly`；点击后
   `gsettings get mobi.phosh.shell force-adaptive` 含该 id；再长按 → 变 `Unmark as Mobile Friendly`；
   长按普通应用 → `Uninstall` 出现；点它 → zenity 确认框（取消一次验证「取消不卸载」）。

## 5. 回滚

```sh
cp -a /usr/libexec/phosh.bak-appmenu-20261130 /usr/libexec/phosh
cp -a /usr/lib/aarch64-linux-gnu/libphosh-0.45.so.0.bak-appmenu-20261130 /usr/lib/aarch64-linux-gnu/libphosh-0.45.so.0
rm -f /usr/local/bin/elden-app-uninstall
# 或回到发行版包：
scripts/phosh-install.sh --uninstall
```

## 6. 诚实边界 / 剩余风险

- **未上机**：所有结论都是静态判定 + helper 干跑。「长按菜单真的显示两项」「点击真的写进 `force-adaptive`」
  「zenity 在 phosh 会话里可用」「`sudo -n` 在会话环境里可用（父代理实测过，本轮未复验）」= 上机确认。
- **gnome-software 路径未回归**：`have_gnome_software == TRUE` 的旧逻辑一行没改，但没在装 gnome-software 的环境回归。
- **启用态刷新时机**：只在 `set_app_info()` 重算，依赖 app-grid 的 `changed::force-adaptive` → refilter → 子项重绑。
  正常路径成立（上游 0.59 就是这样），但若上游改成「refilter 不重绑」，需要在按钮里自己挂监听。
- **保护名单是启发式**（见 README §6）：`Remv > 3` 阈值偏保守（会拒绝而不是误删），保护名单不可能穷举。
- **helper 路径与仓库惯例冲突**：按派工单落在 `packaging/elden-userland/files/`，但该目录语义是
  「逐字采自设备的副本，禁止手改」，新增文件按 `extra/README.md` 应放 `extra/usr/local/bin/`。
  本轮按派工单执行、`MANIFEST.tsv` 未登记（`verify.sh` A 段是 MANIFEST→files 单向校验，不会失败）；
  **建议下一轮迁到 `extra/usr/local/bin/elden-app-uninstall`**。
- **编期 sysroot 变更（共享资源）**：`out/sysroot-sid-arm64` 下 56 个 `.pc` 原为 `prefix=/usr`
  （233/289 已是 sysroot 绝对路径，剩 56 个属 glib/gobject/gio/gmodule/gthread/girepository/pango*/
  harfbuzz*/gtk4*/gstreamer*/fontconfig/glycin-2/shared-mime-info），导致 `-I/usr/include/glib-2.0`
  指到宿主、`glibconfig.h` 找不到（**首轮 ninja 即此失败**）。已改为 sysroot 绝对路径，原件备份在
  `out/phosh-appmenu-20261130/pc-originals-before-prefix-fix.tar.gz`；未动共享 trixie sysroot、
  未改 `rootfs/sysroot-trixie.lock`。若别的 lane 依赖「prefix=/usr + PKG_CONFIG_SYSROOT_DIR」口径会双重前缀
  （`archive/20261219-reports-old/phosh059-gsd49-feasibility-20261129.md` 已定「.pc 绝对路径 + 不设 SYSROOT_DIR」为口径）。
- **翻译未生成**：新增两条 label 可翻，但没动 `po/`（上游由 Weblate 补）。
- **未 git commit 到仓库**：`build/phosh-appmenu-20261130-src` 是我自己的干净副本（`cp -a` 共享基线后
  `git checkout --` 掉基线的 reclaim 未提交改动），其中两个 commit（`69fed48`/`0ab7d9d`，作者 `elden lane <lane@invalid>`）仅用于
  `git format-patch` 生成补丁，未推任何分支、未动共享仓库。
- **构建槽位**：`build-slot take y700-elden:phosh-appmenu --jobs 12`（id `060602-48788-y700-elden_phosh-appmenu`）→ 结束已 `drop`（`list` 无残留）。

## 7. 复现（最小集）

```sh
cd /home/xuqianhui/y700-elden
# ① 补丁独立性
rm -rf /tmp/pt && mkdir /tmp/pt
(cd build/sync-phosh-20261129 && git archive HEAD src/app-grid-button.c src/ui/app-grid-button.ui) | tar -x -C /tmp/pt
(cd /tmp/pt && git apply --check -v /home/xuqianhui/y700-elden/patches-userland/phosh-appmenu-20261130/0001-*.patch)
# ② gresource
gresource extract out/phosh-appmenu-20261130/phosh /mobi/phosh/ui/app-grid-button.ui | grep -i "mobile friendly"
# ③ 符号零删除
dpkg-deb -x out/phosh059-stage/phosh_0.59.0_arm64.deb /tmp/base-deb
nm -D --defined-only /tmp/base-deb/usr/lib/aarch64-linux-gnu/libphosh-0.45.so.0 | awk '{print $3}' | sort > /tmp/base
nm -D --defined-only out/phosh-appmenu-20261130/libphosh-0.45.so.0 | awk '{print $3}' | sort > /tmp/new
comm -23 /tmp/base /tmp/new | wc -l          # 期望 0
# ④ helper
packaging/elden-userland/extra/usr/local/bin/elden-app-uninstall --selftest
packaging/elden-userland/extra/usr/local/bin/elden-app-uninstall --dry-run apport-gtk.desktop
```

**结论**：判据 ①–⑦ 全 **PASS**（静态）；上机目视与 gnome-software 路径回归 = **未证实**，归父代理/人工。

---

## 8. ★父代理上机验证（2026-11-30 06:09–06:21，真机屏幕级）

### 8.1 部署（五枚补丁一起编，别只上 lane 的两枚）

lane 只把 0001/0002 打在 pristine v0.59.0 上；**设备在役件还带 3 枚既有补丁**，直接覆盖会静默回退它们。父代理重做：
`git reset --hard d587ead` → 依次 `git apply` = reclaim `0001`、reclaim `0002`、`0002-phosh-report-supported-scale.patch`、
appmenu `0001`、appmenu `0002`（全部干净，offsets 见 ninja 日志）→ `ninja -j12` **11/11 目标**（`shot` 前先
`build-slot take y700-elden:phosh-appmenu-full --jobs 12`，完事 `drop`）。重编日志里 `rotation-manager.c.o` / `monitor-manager.c.o`
都被重编 ⇒ 3 枚既有补丁确实在件内。

| 件 | sha256 | 设备落点 |
|---|---|---|
| phosh | `82c63535a810d28bf840e08bb942e93594931ca0f9e63b9f35e05d20e940aab7` | `/usr/libexec/phosh` |
| libphosh-0.45.so.0 | `c1f194b136180c6d626575a1bb2affbec69ac297bd01b49fbe34889354ad378e` | `/usr/lib/aarch64-linux-gnu/` |
| elden-app-uninstall | `2cf102d7d6856d7603abfd19d9b92d40a1477799a81e33c45185363d82999861` | `/usr/local/bin/` |

部署后 `systemctl restart greetd` → `systemctl --failed` 空、phosh 进程 exe 指向新件、`gressource extract` 出
`Mark as Mobile Friendly` / `appmenu` 两个 action。回滚 = `/root/phosh-backup-20261130/{phosh,libphosh-0.45.so.0}`（部署脚本先备份）。

### 8.2 菜单目视 + 动作验证（触屏注入，物理→逻辑映射 `lx=(3042-py)/3, ly=px/3`）

| 步骤 | 动作 | 读数 |
|---|---|---|
| 1 | 注入长按应用图标 | 弹出菜单截图 `artifacts/phosh-appmenu-20261130/menu-popover.png`：`添加到收藏夹(F)` / **`Mark as Mobile Friendly`** / **`卸载`** / `隐藏应用程序` / `添加到文件夹` / `管理隐藏的应用` |
| 2 | 点 `Mark as Mobile Friendly` | `gsettings get mobi.phosh.shell force-adaptive`：`@as []` → `['firefox-esr.desktop', 'org.gnome.Todo.desktop', 'droidloom-5cf79f9d…desktop']`（**新增的正是被长按那个应用的 desktop id**） |
| 3 | 再次长按（同一图标） | 菜单第二项变成 `Unmark as Mobile Friendly`（截图 `menu-unmark-state.png` = 已标记态） |
| 4 | 点 `Unmark as Mobile Friendly` | `force-adaptive` 回到 `['firefox-esr.desktop', 'org.gnome.Todo.desktop']`（**加/删都验过**） |
| 5 | 长按 Zutty → 点 `卸载` | helper 起来并做模拟：进程表 `elden-app-uninstall zutty.desktop` → `zenity --question --text=Package: zutty … apt-get remove -y zutty`；屏幕出现确认框（截图 `uninstall-confirm-dialog.png`，按钮 否(N)/是(Y)） |
| 6 | 不确认，等 30 s 超时 | zenity 退出、helper 退出；`dpkg -l zutty` 仍 `ii  zutty 0.16.2…` ⇒ **未确认 = 不删**（fail-safe 生效） |

**7｜2026-11-30 用户实测「点是(Y)」真删 = PASS**：长按 Zutty → `卸载` → 确认框点「是(Y)」后，父代理独立复核设备读数
`dpkg -l zutty` = **没有找到与该模式匹配的软件包**、`/usr/share/applications/zutty.desktop` **已不存在**、
`dpkg -l | grep -c ^ii` **1657 → 1656** ⇒ 卸载全链（认包 → 保护名单 → 模拟 → 确认 → `sudo -n apt-get remove`）真实生效。

**仍未做（诚实）**：gnome-software 存在时的那条上游原路径未回归（本镜像没装 gnome-software，回归需临时装它，收益低）。

### 8.3 编期副作用（诚实记录）

- 交叉编要求 `out/sysroot-sid-arm64` 下 **56 个 `.pc`** 从 `prefix=/usr` 改成 sysroot 绝对路径（首轮 ninja 就是因
  `-I/usr/include/glib-2.0` 找不到 `glibconfig.h` 失败的）；原件备份 `out/phosh-appmenu-20261130/pc-originals-before-prefix-fix.tar.gz`，
  与既有 233 个 `.pc` 同口径，共享 trixie sysroot 与 `sysroot.lock` 未动（`35-sysroot-lock` 门 PASS）。
- `/usr/libexec/phosh` 仍是**文件级替换**（包 `phosh` 已 `apt-mark hold`，未做 `dpkg-divert`）；下次若要重装 deb，
  记得再用同一套补丁重编，否则 appmenu 两项会静默消失（回滚件在 `/root/phosh-backup-20261130/`）。
