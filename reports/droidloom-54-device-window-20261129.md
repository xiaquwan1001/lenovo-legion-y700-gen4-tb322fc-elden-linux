# droidloom 52→54 上机（2026-11-29，父代理）— **被 image 侧 input wire ABI 8 vs 9 挡住，已回滚**

**一句话结论：54 的 8 个宿主件全部装上了、`droidloomd` 起着没报错，但 cell 起不来 —— `droidloom-wayland: Wayland transport failure: native input wire ABI 8 != 9`。根因是 54 把 `droidloom-input-protocol` 的 `PROTOCOL_MAJOR` 从 8 抬到 9，而对端（Android 侧 `framework/services.jar`，即 `/usr/lib/droidloom/runtime`，包元数据 `release: 51`）只会说 8 ⇒ **只换宿主件不够，必须同时换 runtime 包（release 54）**。已按备份整批回滚，设备恢复 `Android is ready` + adb 在线。**

## 0. 数字结论

| 项 | 值 | 证据 |
|---|---|---|
| 54 宿主件 sha | wayland `ab19b24b…` / audio `8b28521c…` / devices `a61a8a2d…` / gpu-server `0f352368…` / droidloomd `c2e50dbc…` / package-helper `43d78a56…` / supervisor `6de3bc27…` / ctl `45d7c957…` | 主机 `sha256sum`，scp 后设备侧逐字同 |
| 在役 52 件（回滚目标） | wayland `eee93d5b…` / audio `ccceb770…` / devices `669cdf25…` / gpu-server `c17a5141…` / droidloomd `de0f1dca…` / package-helper `bc83de75…` / supervisor `41bcfc48…` / ctl `9beea3df…` | 预检实测，与 `reports/droidloom-54-rebuild-20261129.md` §5.1 一致 |
| 失败判据 | `droidloom-wayland: Wayland transport failure: native input wire ABI 8 != 9`（连续两次重启都停在这行） | `journalctl --user -u droidloom.service -n 40 -o cat` |
| ABI 常量 | 54 `graphics/droidloom-input-protocol/src/lib.rs:18` = **9**；52 同文件 `:15` = **8** | 主机源码 grep |
| 对端 | `/usr/lib/droidloom/runtime/framework/{services.jar,oat/arm64/services.*}`（Android 侧），包元数据 `/usr/share/droidloom/package.json` = `release: 51` | 设备 `ls` |
| 回滚后 | 8 件 sha 全部回 52 值；`droidloomd` active；cell `Android is ready`；`adb devices` = `10.177.0.2:5555 device`；`systemctl --user --failed` 空 | 本轮实测 |
| 备份 | `/root/droidloom-backup-20261129-54/`（8 件原件，sha 与在役一致） | 设备 |

## 1. 时间线（原始读数）

1. 备份 + 停 cell（`systemctl --user stop droidloom.service`）+ 停 `droidloomd.service`。
2. scp 8 件 → `/tmp/`，设备侧 `sha256sum` 与主机逐字一致 ⇒ `install -m755` 到位（逐件 sha 复核）。
3. `systemctl start droidloomd.service` → active，日志正常（`delegated cgroup controllers +memory +pids`）。
4. `systemctl --user start droidloom.service` → service 反复重启；journal 稳定停在
   `native input wire ABI 8 != 9`；`droidloomctl status` = `cell is stopped`。
5. 判定「宿主件齐了但对端协议低一档」后不再折腾，**整批回滚**（8 件 sha 全部回 52 值）→ 重启 `droidloomd` → `reset-failed` + 起 user unit → 20 s 内 `Android is ready`。

## 2. 为什么这次必然失败（源码级）

- `graphics/droidloom-wayland/src/input.rs:54-55`：`attach(generation, wire, fd)` 里硬判 `wire != PROTOCOL_MAJOR` 就报错断开。
  `wire` 由对端在交 fd 时给出（composer/cell 侧），`PROTOCOL_MAJOR` 编译进 54 的 wayland 件。
- 52→54 之间 `droidloom-input-protocol` 的 `PROTOCOL_MAJOR` 8→9（**同一常量、同一文件**，见上表），
  而 Android 侧对端在 `runtime` 包里（`services.jar` / oat），**本轮没有换**（手上只有 host 件的 54 编件，没有 54 的 runtime tar）。
- ⇒ 「release 54」是**宿主件 + runtime 包**两半；只升一半 = 协议两档。该判据可提前算：`grep PROTOCOL_MAJOR` 对比宿主件与 runtime 的 source-lock/包元数据。

## 3. 上机前本可以拦住的判据（写进流程）

```sh
# 1) 宿主件与对端协议是否同档（主机侧，零风险）
for t in build/droidloom-<新>-src build/droidloom-<旧>-src; do
  grep -h 'PROTOCOL_MAJOR' $t/graphics/droidloom-input-protocol/src/lib.rs
done
# 2) 设备 runtime 的 release 号（对端身份）
ssh elden-root 'cat /usr/share/droidloom/package.json'   # release 字段 = 对端代次
# 3) 只有「宿主件 release == runtime release」才允许上机
```

## 4. 残留与下一步

1. **T59 卡在「缺 54 的 runtime 包」**：需要上游 release 54 的 runtime tar（或整包），否则 54 宿主件只能备着。
2. `PITFALLS #768` 的同源元数据问题仍在：`/usr/share/droidloom/package.json` 记 `release: 51` 而设备跑 52 件（本轮回滚后仍如此）——用它当「对端代次」判据时要意识到它本身就是过期的。
3. 回滚备份保留在 `/root/droidloom-backup-20261129-54/`（8 件 52 原件），下一轮上 54 时可作二次回退点。
