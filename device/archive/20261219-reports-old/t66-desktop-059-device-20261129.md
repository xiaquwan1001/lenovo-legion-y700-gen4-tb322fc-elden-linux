# T66 桌面栈 0.59 整批上机（lane A，2026-11-29 15:1x–15:5x）—— 全部判据达成

**一句话：T66 整批上机成功——schemas 51 / gsd 49.1 / xdp-phosh 0.59 / gnome-shell-common 51 / phosh 0.59 / phoc 0.59（wrapper + 私有库）/ stevia 0.59 全部在役；桌面起、grim 521 KB、cell ready、`--failed`=0、`ime-single-stack.sh --check` C1–C9 全绿、DSI-1 165 Hz / Scale 3、lisgd-edge-swipe active。中途两个新坑均已定位并修复（`mobi.phosh.phoc` schema 未装 ⇒ phoc 0.59 greetd 下秒退；stevia 0.59 completer 只认 `pipe`）。**

---

## 0. 前置核验

- `sh scripts/phosh059-stage-check.sh` → `depends + NEEDED checked: 283, satisfied: 283, missing: 0`（宿主机，通过）。
- 设备在役基线：`uname -r = 7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty`；phoc sha `500e32cd…`（0.46+补丁）；`systemctl --failed` 空；phoc/phosh/stub 进程在。
- 物料：`out/phosh059-stage/*` 19 deb + `out/phoc059-bundle/`（phoc sha `61507bfa…` + lib/ 5 库）+ `patches-userland/stevia-059-20261129/deploy.sh`，全部 scp 到 `/root/p059/`。

## 1. 逐步记录（每步有备份，命令均为设备侧 `timeout -k` 包裹）

| 步 | 动作 | 结果 | 备份/回滚点 |
|---|---|---|---|
| 0-lib | `dpkg -i` 12 件 lib 层（enchant/evince/gs/gspell/gxps/kpathsea/qrcodegen/spectre/synctex）+ `gnome-shell-common 51.0-4` | OK | `/root/t66-backup-libs-20261129-153208/`（dpkg 全量表 + sha） |
| 1 | `dpkg -i user-session-migration + gsettings-desktop-schemas 51.0-2` | OK（48.0-1 → 51.0-2） | `/root/t66-backup-schemas-…/`；回滚 `apt install gsettings-desktop-schemas=48.0-1` |
| 2 | gsd 49.1：首试 `dpkg -i` 被 `gnome-settings-daemon-common` 冲突挡下；另发现先前装的 sid `libgs10 deb13u3` 与 ghostscript `deb13u1` 破坏 apt 解析 ⇒ 先 `apt-get install ghostscript`（升到 deb13u3 对齐）再 `apt-get install ./gnome-settings-daemon_49.1-0elden1.deb`（自动移除 gsd-common） | OK（gsd 49.1-0elden1，gsd-common 已除） | `/root/t66-backup-gsd-…/`（before/after dpkg） |
| 3 | `dpkg -i xdg-desktop-portal-phosh 0.59.0-0elden1` + user 级 restart | OK（portal 服务 active） | `/root/t66-backup-xdp-…/` |
| 4+5 | phosh-common 0.59 与旧 phosh 互锁（Breaks），合并 `dpkg -i --auto-deconfigure phosh-common + phosh` | OK（0.59.0-elden1 ×2） | `/root/t66-backup-phoshcommon-20261129-153208/`：含 `phosh-046.elf`（sha `9c01c259…`）、旧 phosh-session、旧 phosh.session |
| 5.5 | **divert 处理**：`/usr/libexec/phosh` 有 divert（elden-phosh-override），首轮 dpkg -i 把 0.59 二进制写进了 `.dpkg-dist`、现役仍是 0.46；处理 = 移走 0.46 → `dpkg-divert --remove --rename` → 0.59 归位（sha `309d3b1b…`）。divert 已彻底解除 | OK | `phosh-046.elf` + `phosh-046-inplace.elf` 在备份目录 |
| 6 | phoc 0.59：`sh /tmp/phoc-059-deploy.sh --apply`。**第一次 FAIL 并自动回滚**——journal 铁证：`Settings schema 'mobi.phosh.phoc' is not installed`（phoc 0.59 读新 schema 名，设备只有 0.46 的 `sm.puri.phoc`）。修：装 `/tmp/phoc-829/data/mobi.phosh.phoc.gschema.xml`（带补丁源树）→ `/usr/local/share/glib-2.0/schemas/` + `glib-compile-schemas`。重跑 --apply | **APPLY 成功，判据全过**（grim 76047 B / droidloom ready / Scale 3 / lisgd active / failed 空） | `/root/phoc-backup-phoc059/phoc-500e32cd…`（脚本自带自动回滚已演练一次有效） |
| 7 | stevia 0.59：`sh patches-userland/stevia-059-20261129/deploy.sh --apply elden-root` | OK（`/usr/local/bin/phosh-osk-stevia` sha `49555dc7…`，gschema `mobi.phosh.osk` 编入，sm.puri.OSK0.desktop Exec 指向 stevia） | deploy.sh --rollback（overlay 全可逆）；另备份 `/root/t66-backup-oskdesktop-…/`（设备 `/usr/share/applications/sm.puri.OSK0.desktop` 改 Exec 前的原件，该文件非 dpkg 所有） |
| 7.5 | 会话重启后 `mobi.phosh.osk.Completers default` 仍为旧值 `rime`（0.59 manager `pos-completer-manager.c:92` 只认 `"pipe"`，旧值 = 无候选）⇒ 按 lane K 矩阵把单栈脚本 C2/C3/C8/C9 语义切到 0.59 并 `--apply`：default=`pipe`、Pipe command=`/usr/local/bin/elden-pinyin-completer`（已在位）、装 `feedbackd(+common)` 提供主题、`/etc/environment` 写 `ELDEN_PINYIN_LIMIT=20` | **C1–C9 全绿** | — |

### 仓内同步改动（任务书「已知必做」+ lane K 影响清单）
- `scripts/ime-single-stack.sh`：schema 名 `sm.puri.phosh.osk*` → `mobi.phosh.osk*`；进程判据 `phosh-osk-stub` → `phosh-osk-st(ub|evi)`（comm 15 字符截断 `phosh-osk-stevi`，用 POSIX BRE 兼容 dash）；C2 语义 `rime`→`pipe`；C3 → Pipe command 可执行判据；C8 → lfb 链判据（haptic/sound 补丁 0.59 上游已吸收）；C9 → `ELDEN_PINYIN_LIMIT` 判据。
- `scripts/deploy-desktop-shell.sh`、`rootfs/debian/daily-baseline.sh`、`scripts/README.md`：同名/同义替换。
- `packaging/keyboard-settings/{README.md,elden-keyboard-settings.py}`、`packaging/elden-userland/files/usr/local/bin/elden-keyboard-settings`：`GSCHEMA` 常量 → `mobi.phosh.osk.Completers`。
- 不改（lane K 明确无需改）：`ime-candidates-check.sh`、`doctor/22-desktop-chain.py`（包名 `phosh-osk-stub` 保留，包还在、dbus 名 `sm.puri.OSK0` stevia 0.59 仍持有——binary strings 实证）。

## 2. 判据表（全绿）

| 判据 | 结果 | 证据 |
|---|---|---|
| 桌面起（greetd+phoc+phosh） | ✅ | greetd active；phoc=1、phosh=1、stevia=1（pid 335023，持 `sm.puri.OSK0`） |
| grim > 60 KB | ✅ | `/tmp/t66-final.png` = **521833 B**；复测 133772 B |
| cell `Android is ready` | ✅ | `droidloomctl status` grep=1 |
| `systemctl --failed` = 0 | ✅ | `wc -l` = 0 |
| ime-single-stack C1–C9 | ✅ | `--check` 9×OK，FAIL=0（见 §3 复跑输出） |
| 165 Hz / Scale 3 | ✅ | wlr-randr：`1904x3040 px, 165.000000 Hz (preferred, current)`；`Scale: 3.000000` |
| 手势不回退 | ✅（自动面） | `lisgd-edge-swipe` active；手感/边缘起手需人工复核（下机轮顺带） |

⚠️ 上机注意：phosh 会闲置熄屏，`wlr-randr` 会显示 `Enabled: no`、grim 报 `failed to copy output`——不是故障，`wlr-randr --output DSI-1 --on` 即亮。

## 3. Verify（可复跑断言集，本轮实测输出）

```sh
ssh elden-root 'printf "phoc=%s phosh=%s stevia=%s\n" $(ps -eo comm | grep -cxE "phoc") $(ps -eo comm | grep -cx phosh) $(ps -eo comm | grep -cx "phosh-osk-stevi"); systemctl is-active greetd; systemctl --failed --no-legend | wc -l; /usr/libexec/phosh --version; LD_LIBRARY_PATH=/usr/local/lib/phoc059 /usr/local/lib/phoc059/phoc --version; sha256sum /usr/local/lib/phoc059/phoc /usr/libexec/phosh /usr/local/bin/phosh-osk-stevia; uname -r; su -s /bin/sh xuqianhui1001 -c "WAYLAND_DISPLAY=wayland-0 XDG_RUNTIME_DIR=/run/user/1001 wlr-randr --output DSI-1 --on"; sleep 2; su -s /bin/sh xuqianhui1001 -c "WAYLAND_DISPLAY=wayland-0 XDG_RUNTIME_DIR=/run/user/1001 grim /tmp/t66-verify.png && wc -c < /tmp/t66-verify.png"; su -s /bin/sh xuqianhui1001 -c "WAYLAND_DISPLAY=wayland-0 XDG_RUNTIME_DIR=/run/user/1001 wlr-randr" | grep -E "Enabled|Scale|165"; droidloomctl status | grep -c "Android is ready"; systemctl is-active lisgd-edge-swipe'
```
实测（15:5x）：`phoc=1 phosh=1 stevia=1` / `active` / `0` / `Phosh 0.59.0` / `Phoc 0.59.0` / sha 见 §4 / `7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty` / grim 133772 B / `Enabled: yes`+`Scale: 3.000000`+`165.000000 Hz (preferred, current)` / cell grep=1 / `active`。
再加宿主机侧：`sh scripts/ime-single-stack.sh --check` → 9×OK，`结果: 单栈成立（FAIL=0）`；`sh scripts/phosh059-stage-check.sh` → 283/0。

## 4. 最终设备态

| 项 | 值 |
|---|---|
| phoc | 0.59.0（`/usr/local/lib/phoc059/phoc` sha `61507bfa…`；`/usr/bin/phoc` = wrapper） |
| phosh | 0.59.0-elden1（`/usr/libexec/phosh` sha `309d3b1b…`） |
| stevia | `/usr/local/bin/phosh-osk-stevia` sha `49555dc7…`（build 件 `baa34fe2…` 未 strip） |
| gmobile | `1e425ddd…`（trixie 0.3.1 系统件；ldconfig 有「not a symbolic link」警告，系先前 lane 遗留现态，本轮未改） |
| schemas/gsd/xdp/gnome-shell-common | 51.0-2 / 49.1-0elden1 / 0.59.0-0elden1 / 51.0-4 |
| 内核 | `7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty` |
| failed 单元 | 0 |
| 截图 | `/tmp/t66-final.png` 521833 B（本轮最大一次实测） |
| apt | `apt-get check` 一致（ghostscript 顺带升到 10.05.1~dfsg-1+deb13u3 对齐 libgs10） |

## 5. 回滚点

| 层 | 路径/命令 |
|---|---|
| phoc | `/root/phoc-backup-phoc059/phoc-500e32cd…`（或 `/root/phoc-backup-20261129/`）；`sh /tmp/phoc-059-deploy.sh --rollback` |
| phosh/gsd/schemas/xdp/gnome-shell-common | `apt install <pkg>=<旧版>`（trixie 源全有：48.0-1 / 48.1-1 / 0.46.0-2 / 48.0-3+deb13u1 等）＋ `apt install --reinstall phosh=0.46.0-3+deb13u1`；我们的 0.46 phosh 本体另存 `/root/t66-backup-phoshcommon-20261129-153208/phosh-046.elf`（sha `9c01c259…`） |
| stevia | `sh patches-userland/stevia-059-20261129/deploy.sh --rollback elden-root`（overlay 全移除）；`/usr/share/applications/sm.puri.OSK0.desktop` 原件在 `/root/t66-backup-oskdesktop-…/` |
| 单栈脚本语义 | git 仓内文件，`git checkout scripts/ime-single-stack.sh` 等 |

## 6. 残留 / 下轮

1. phrosh（Rust 门户）未装（需 sid glib/gtk4 运行库，另立项）。
2. 中文输入 = pipe PoC（无空格选词/数字选词），完整方案待 lane K 那枚 ~30 行上游补丁。
3. 震动手感、边缘手势起手、stevia 布局/退格行为需上机人工冒烟（自动判据已全绿）。
4. `/usr/local/lib/phoc059` 私有库与 `/root/p059/` debs 保留作回滚物料。
5. 仓内还有零星文档提旧 schema 名（TASKS/PITFALLS 面，本轮无写权限），收尾轮按 lane K README §4 注记。
