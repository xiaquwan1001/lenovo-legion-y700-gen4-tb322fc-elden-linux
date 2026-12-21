# T98 上机验收（phoc+stevia 两件套）· 2026-12-03

> 父代理执行（lane L5 出件）。件与判据口径 = `archive/20261219-reports-old/t98-ime-deactivate-20261203.md` §2/§5、机制定论 = `archive/20261219-reports-old/t98-experiment-20261203.md`。
> 结论：**P1–P4 全部 PASS**（含阴性对照），设备已在新件上运行。

## 1. 独立复核（上机前，父代理自己跑）

| 项 | 读数 |
|---|---|
| 件 sha256 | phoc `82c0c5953d964cdc5adf54fb96531c658f22289860e4d42bfcce11c1fdab321d`（839 608 B）· stevia `1cff42499b0b14e62be2ff88bbda0964da7a9ca70ccce31398d8d5b1637b2e97`（2 277 160 B） |
| 静态自检 | `sh patches-userland/phoc-t98-20261203/verify.sh` ⇒ 14 条 OK、rc=0 |
| 动态依赖 | `scripts/preinstall-soname-check.sh` 两件均 `[ok] NEEDED … 全部可在设备解析`（phoc 17 项 / stevia 21 项） |
| 补丁面 | phoc 3 文件 / stevia 2 文件；`git apply --check` 由 lane 提供、父代理按 §5 装件后实测行为（下节） |

## 2. 装件过程（含两处现场事故，如实记录）

1. **误操作（父代理）**：装 phoc 前先跑了一次 `phoc-059-rebase-install.sh --uninstall`「确认干净」，而该子命令会**撤 divert + 删 `/opt/elden-phoc-059`** ⇒ 现场变成 `/usr/bin/phoc` = Debian 原件 `0f2b6bd8…`、私有 wlroots 被删。
   已按 `--install <phoc> <libwlroots>` 重新装回（`put` 私有库 `49eaa821…` 后同命令装入），`--check` 读数：`/usr/bin/phoc` = `82c0c595…`、`.dpkg-dist` = `0f2b6bd8…`、divert 在位、hold 在位、四枚补丁标记在。
   ⇒ **教训**：`--uninstall` 是「撤到发行版件」，不是「检查干净」；检查用 `--check`。
2. **会话重启后桌面起不来（`phoc` 报 `connector DSI-1: Atomic commit failed: Device or resource busy` 连刷、`greetd` 循环 `greeter exited without creating a session`）**：
   真因 = 旧会话残留（旧 `gnome-session-i` pid 27022 仍在、旧会话未彻底退出）⇒ DRM master 未释放。
   恢复序列（有效，记住口径）：
   ```sh
   systemctl stop greetd; sleep 2
   ps -eo pid,comm | awk '$2 ~ /^(gnome-session|phosh|phoc|phosh-osk)/ {print $1}' | xargs -r kill -TERM; sleep 3
   ps -eo pid,comm | awk '$2 ~ /^(gnome-session|phosh|phoc|phosh-osk)/ {print $1}' | xargs -r kill -KILL; sleep 2
   systemctl start greetd
   ```
   之后 `phoc`/`gnome-session-i`/`phosh`/`phosh-osk-stevi` 全部起来，`systemctl --failed` = 空。
3. 装 stevia 件：`install -m755 /tmp/t98-stevia /usr/bin/phosh-osk-stevia`（divert 早已在位，`.dpkg-dist` = 原件 659 552 B）。

## 3. 验收序列（`Visible` = `busctl --machine=xuqianhui1001@.host --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible`）

靶子 = 设备本机 `foot`（用户报的那条路径；由父代理以桌面用户身份起：`foot --working-directory=/home/xuqianhui1001`）。

| # | 操作 | 期望 | 实测 |
|---|---|---|---|
| P0 | foot 起窗后 | `true` | **`b true`** |
| P1 | `… SetVisible b false` ⇒ 等 1 s | 保持 `false`（不能自己弹回 ⇒ 排除 destroy+rebind 反效果） | **`b false`** |
| P2 | `device-ctl tap 950 900`（foot 输入区）⇒ 等 2 s | **`true`**（T98 通过判据） | **`b true`** |
| P3 | 再 `SetVisible false` ⇒ tap `952 20`（顶栏 = 非 text-input surface） | 仍 `false`（阴性对照：不许点哪都弹） | **`b false`** |
| P4 | 再 `SetVisible false` ⇒ 再 tap 输入区 | `true`（可重复，不是一次性） | **`b true`** |

## 4. 回归（装件后同轮）

| 判据 | 读数 |
|---|---|
| `scripts/ime-single-stack.sh --check` | **单栈成立，FAIL=0 SKIP=1**（C3 N/A 同前） |
| `scripts/device-regression.sh --quick` | **8 PASS / 0 FAIL / 2 SKIP**（audio 与 ui-row 为 SKIP：音频本脚本不判、`--ui` 未跑） |
| 窗口/会话 | `wlrctl toplevel list` = `foot: foot`；`ps` 里 phoc 1 / phosh 1 / phosh-osk-stevi 1 |

## 4b. GTK 客户端（P5，补跑）

靶子 = `zenity --entry --title=gtk-t98`（GTK3，走 text-input 的 `show_input_panel`/`enable` 路径，与 foot 的 v1 老路径不同）：

| 步 | 操作 | 实测 |
|---|---|---|
| 1 | 起窗后（未点输入框） | `b false`（GTK 未聚焦输入框 ⇒ 不弹） |
| 2 | tap 输入框 `(950,1130)` | **`b true`**（首次 activate 正常） |
| 3 | `SetVisible false` | `b false` |
| 4 | 再 tap 同一输入框 | **`b true`**（修复对 GTK 同样生效） |

## 5. 诚实缺口

- **未跑硬件键盘门控**（P6）：设备当前无外接硬件键盘。
- 安装器 `--uninstall` 语义与「检查」易混（§2.1），已按现场教训记录；`scripts/phoc-059-rebase-install.sh` 头部用法已写明三子命令，不改脚本语义。
