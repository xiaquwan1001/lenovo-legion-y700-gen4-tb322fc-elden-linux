# droidloom 61 转正最后一条判据：主机重启后仍 ready（2026-12-06 第三十六轮）

## 0. 结论行

**PASS：61 档在真实主机重启后仍 ready，四条判据全绿、`cell.json` 逐字节未变。** 转正线（第一批 14/14 + 跨重启）至此闭环，55 仅作回滚目标。

| 判据 | 值 | 出处 |
|---|---|---|
| `release` | **61** | `grep -o '"release": *[0-9]*' /usr/share/droidloom/package.json` |
| `adb` | **device** / `sys.boot_completed=1` / `ro.build.version.release=17` | `adb get-state`、`adb shell getprop` |
| `cell.json` 覆盖项 | **53** 条，sha `5f794109…c0438` **= 重启前同值** | `sha256sum /etc/droidloom/cell.json` + `len(android_file_overrides)` |
| `--diff-recipe` | **rc=0 / PASS（无漏项）** | `sh /tmp/droidloom-cell-override.sh --diff-recipe /tmp/cell-spec-arm64.json` |

## 1. 重启前后对照

| 项 | 重启前（2026-12-06 18:16） | 重启后（18:20） |
|---|---|---|
| `boot_id` | `8e4e77db-92d1-4bc3-ac5a-7aa57e3742e7` | **`7be0fca0-3081-4e86-9c66-1fe90c363fc3`** |
| 内核 | `7.3.6-debug-vk189-suspend-ga6726a2def8f` | 同（未换内核，单变量 = 重启） |
| `droidloomctl status` | — | `cell u1001 is running …; Android is ready`（重启后 **10 s** 内 ready） |
| `systemctl --failed` | 0 行 | 0 行 |
| 进程 | — | `surfaceflinger=1`、`system_server=1`、`composer3` 在、`phoc=1`、`phosh=1` |
| 显示 | — | `card0-DSI-1 connected`（`DP-1 disconnected`）、`grim` 102 567 B 截图正常、**无 Q28 色带** |

重启方式 = `ssh root@192.168.7.1 systemctl reboot`（用户 2026-12-06 批准；落 `TASKS/HUMAN.md` H8）。ssh 20 s 回到、面板未踩 Q28 坏发，无需二次重启。

## 2. 复现命令（全部设备侧，只读）

```sh
ssh root@192.168.7.1 'cat /proc/sys/kernel/random/boot_id; uname -r
  grep -o "\"release\": *[0-9]*" /usr/share/droidloom/package.json
  sha256sum /etc/droidloom/cell.json
  systemctl --failed --no-legend
  adb get-state; adb shell getprop sys.boot_completed; adb shell getprop ro.build.version.release
  ls /sys/class/drm/; cat /sys/class/drm/card0-DSI-1/status'
# diff-recipe（重启后 /tmp 是 tmpfs，物料需重传；sha 必须对得上）
bash scripts/device-ctl put ~/elden-cache/build/droidloom-61-src/packaging/cell-spec-arm64.json /tmp/cell-spec-arm64.json
bash scripts/device-ctl put scripts/droidloom-cell-override.sh /tmp/droidloom-cell-override.sh
ssh root@192.168.7.1 'sh /tmp/droidloom-cell-override.sh --diff-recipe /tmp/cell-spec-arm64.json; echo rc=$?'
```

物料 sha（重传前先在设备侧记一次，重启后对不上就不是同一 recipe）：
`cell-spec-arm64.json` = `2d0c634a…d72c7`（= 仓内 `~/elden-cache/build/droidloom-61-src/packaging/` 与 `~/src/droidloom/packaging/` 同值）、
`droidloom-cell-override.sh` = `4112c043…b3d654`。

## 3. 证据

- `out/r36-reboot-20261206/reboot-after.png`（解锁画面，sha `5cf2a315…95f3`，102 567 B）——面板正常、无竖带（Q28 判据）。
- 前置基线 = `reports/droidloom-61-promotion-batch1-20261206.md`（14/14 + `post61.txt`）。

## 4. 余项

无阻塞余项。唯一提醒：`/tmp` 在重启后清空 ⇒ 后续任何 `--diff-recipe` 复核都要重传物料（先核对 sha，别拿别的代次 recipe 判绿）。
