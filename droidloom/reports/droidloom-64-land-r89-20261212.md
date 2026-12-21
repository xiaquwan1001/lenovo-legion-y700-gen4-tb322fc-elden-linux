# droidloom 61→64 升级第一次尝试 —— 设备在 `apply:install` 中途复位，已回滚到 61 并修掉回滚缺口（r89 lane D，2026-12-12）

> 用户 2026-12-12 17:5x 放行 **「升级」**（H48）。本报告记**第一次尝试的失败与恢复**，不是「升级成功」报告。
> 设备 = 本机平板 TB322FC/elden（`root@192.168.7.1`），cell = `adb -s 10.177.0.2:5555`。整笔持 `scripts/device-lock.sh`。
> 证据分级：[实测] = 有原始输出；[推断] = 有依据的机制推断（写明）；[未验] = 明确未取。

## 0 结论

| 项 | 读数 |
|---|---|
| 尝试结果 | ❌ **失败**：`apply:install` 中途设备复位，7 个 `/usr/bin/droidloom*` 留成 **0 字节**，cell 起不来 |
| 当前设备态 | ✅ **已回滚到 61 且健康**：`release=61`、`systemctl --failed`=0、advisor 见下 §4 五项基线全部与升级前一致 |
| 复位时刻 | 升级开始 `2026-12-12T17:47:50+08:00`（phase `apply:stop_all`）→ `17:47:51`（`apply:install`）→ 之后**无 phase 行**；`/proc/sys/kernel/random/boot_id` 与 phase log 里记的 `d61f6573…` 不同（现 `ef9065d0…`）、`uptime`=24 min ⇒ **install 期间整机重启过** [实测] |
| 复位原因 | **未定因**：与 `reports/dpu-hang-evidence-20261212.md` §1 的 abrupt-reset 家族同形（无 shutdown 行、no panic），但本轮**没有**抓到 `vblank timeout` 等印记 ⇒ 记「环境性复位（N11 家族）」[推断] |
| 宿主件备料 | ✅ 已完成且可用：`out/droidloom-64/runtime-bins/`（3 件，含 0002/0003 移植；`cargo test` 120 passed；`nm` 偏移判据见 `patches/local/droidloom-64/README.md`） |
| 新发现缺陷 | ❗ **回滚不完备**：`backup_all()` 只备 7 件，而 `install_new()` 会覆盖 64 runtime 的 `/usr/bin/*` 全量 ⇒ `droidloom-{audio,ctl,devices,gpu-server}` 无备份、`--rollback` 后仍 0 字节（`droidloomctl: Exec format error`）。**已修**（见 §3）+ `PITFALLS #913` |
| 下一步 | 用修好的脚本重试一次（第 2 次失败即按「同工单 2 次」停手）；若再被复位打断，脚本现在会**自动回滚到可起状 态**而不是留半死 |

## 1 时间线（实测）

| 时刻（CST） | 事件 | 证据 |
|---|---|---|
| 17:41–17:45 | 宿主侧编出 3 件 64 宿主件 + `cell-spec-arm64.json`；物料 `dl/{runtime,image,source}-64` 就位 | `out/droidloom-64/{runtime-bins,dl}/`、`out/droidloom-64/runtime-bins/ARCH.txt` |
| 17:45 | 设备侧 dry-run：物料检查全 OK（runtime/image/host-bins/helper）、`DRYRUN_RC=0` | `out/droidloom-64-r89/03-dryrun.txt` |
| 17:47:50 | `--apply` 起；phase `apply:stop_all` | `/root/droidloom-64-phase.log` |
| 17:47:50 | phase `apply:backup` → 备份目录 `/root/droidloom-backup-64-20261212-174750` | 同上 |
| 17:47:51 | phase `apply:install`（**最后一行**） | 同上 |
| ~17:48 | **整机复位**（boot_id 变；此后 `/tmp/droidloom-64/` 全被 tmpfs 清空） | `boot_id`/`uptime` |
| 17:48–18:10 | 宿主侧 `ssh` 会话静默挂住（`tail` 无输出），子代理侧表象为「长跑无活动」 | 宿主 `ps`：`ssh … sh /tmp/droidloom-64/droidloom-64-upgrade.sh --apply` 仍在 |
| 18:10 | L0 判定为卡死：`subagent_stop` + 杀宿主侧 ssh 链 ⇒ 设备锁释放 | `device-lock --status` = free |
| 18:12 | 设备现查：`release=64`、`droidloom.service failed`、`droidloomd inactive`、7 个 `/usr/bin/droidloom*` = 0 字节 | §2 |
| 18:13 | 用脚本 `--rollback`（从备份恢复 runtime/images/package.json/cell.json + 3 件宿主件）→ **判据 1/2/5/6 FAIL**（`droidloomctl` exec format） | `out/droidloom-64-r89/rollback.log` |
| 18:14 | 定位缺口：备份里**没有** `droidloom-{audio,ctl,devices,gpu-server}`；从 61 runtime 包（`~/.cache/pi-tmp/dl61/`）单取 4 件装回 | §3 |
| 18:15 | `systemctl start droidloomd` + user `droidloom.service`；**20 s 内 `Android is ready` 且 adb 回来** | §4 |

## 2 坏件读数（复位后，实测）

```
$ for f in /usr/bin/droidloom*; do printf "%10s %s\n" "$(stat -c %s "$f")" "$f"; done
   4562288 /usr/bin/droidloom-applications
         0 /usr/bin/droidloom-audio
         0 /usr/bin/droidloomctl
   6165872 /usr/bin/droidloomd
         0 /usr/bin/droidloom-devices
   1399952 /usr/bin/droidloom-doctor
         0 /usr/bin/droidloom-gpu-server
   1552824 /usr/bin/droidloom-package-helper
   3169384 /usr/bin/droidloom-supervisor
   9665688 /usr/bin/droidloom-wayland
```

注意：`droidloomd/wayland/supervisor` 也在 0 字节之列，但它们在 `backup_all()` 名单里 ⇒ 回滚能恢复；4 件不在名单 ⇒ 恢复不了。

`systemctl --user -M xuqianhui1001@ status droidloom.service` 原文片段：

```
Process: 34380 ExecStartPost=/usr/bin/droidloomctl start --cell (code=exited, status=203/EXEC)
… droidloom.service: Failed to execute /usr/bin/droidloomctl: Exec format error
```

## 3 修复（已落盘，可复核）

`scripts/droidloom-64-upgrade.sh` 三处（`sh -n` + `--selftest` 13/13 复跑绿）：

- **`backup_all()`**：原 7 件名单之后再收 **`$BIN/droidloom*` 全量**（同名不重复拷）；
- **`rollback()`**：恢复原 7 件后，遍历 **`$BACKUP/droidloom*`** 一律 `cp -a` 回 `$BIN`；
- **`install_new()`**：装完 `$PKG_DIR/runtime/usr/bin/*` 后立刻做 **非空不变量**（`[ -s "$BIN/$b" ] || die`）⇒ 中断后当场 die 并走自动回滚，不再留「看起来装好了」的半死态。

配套：`PITFALLS #913`（含人工恢复配方与三条教训）；`pitfalls-index.py --write` 已重跑。

## 4 恢复后基线（与升级前逐项对照，实测）

| 项 | 升级前（r87/r88 读数） | 恢复后（本轮实测） | 判读 |
|---|---|---|---|
| `package.json` release | 61 | **61** | ✅ 回滚到位 |
| `systemctl --failed` | 0 | **0** | ✅ |
| cell ready / adb | ready / `10.177.0.2:5555` | ready（20 s 内）/ device | ✅ |
| framework 服务数 | 274（r87） | **275** | ✅ 同量级（r88 升级前 275） |
| `am start -W com.android.settings` | `Status: ok` / 143 ms | `Status: ok` / **153 ms** | ✅ |
| 相机设备数 | 1（H50 后） | **1** | ✅ 桩仍在位 |
| DRM（`pm list features` 里 `drm\|widevine`） | 0/50 | **0** | ✅ 一致（本来就没有） |
| 传感器 | `No Sensors on the device` / `-19` | 同 | ✅ 一致 |
| binderfs | 挂载 | 挂载（`/proc/mounts` 命中 1） | ✅ |

## 5 未做 / 未验（显式）

- **未完成 64 升级**（下一步 = 用修好的脚本重试）；
- 复位原因**未定因**（无 `vblank timeout` 印记；若是 DPU 硬挂，属 G1 面）；
- 未做 cell 内「64 代次行为」任何判据（release 从未到达可用的 64 态）；
- 未跑 `device-regression.sh` 全量（只做了上表五项 + failed units）。可用时补跑。

## 6 重试结果：✅ 升级成功（同轮第二次尝试，2026-12-12T18:04–18:23 CST）

> 用 §3 修好的脚本（备份/回滚按写入面全量 + 装后非空不变量）重跑同一条宿主侧驱动。后台命令 `bg-mxk9miu1-e42c`，日志 `out/droidloom-64-r89/retry-1.log`。

| 项 | 读数 |
|---|---|
| `APPLY_RC` | **0**（无需回滚） |
| 八判据 | **8/8 PASS**：① 主信号绿 + `droidloomctl status` ready（双绿）② `adb 10.177.0.2 device` ③ journal 干净 ④ 无 failed unit ⑤ `release=64` ⑥ `droidloom-wayland` 进程在 ⑦ `wlr-randr` 显示拓扑 ⑧ helper 含 `runuser` 修 |
| 备份 | `/root/droidloom-backup-64-20261212-182203`（本代完整：`/usr/bin/droidloom*` 全量 + runtime/images/package.json/cell.json） |
| 设备现态 | `release=64`、`systemctl --failed`=0、`adb` device、cell ready |
| **宿主件真生效** | `/usr/bin/{droidloomd,droidloom-wayland,droidloom-supervisor}` 与 `out/droidloom-64/runtime-bins/` 三件 **sha256 逐字节相等**（`a29c4601…` / `740b5cd4…` / `f7df884b…`）⇒ 0002（held 语义）+ 0003（键路由）在设备上生效 |

### 6.1 64 vs 61 功能面对照（同口径现取）

| 项 | 61（升级前 / r89 恢复后） | **64（升级后）** | 判读 |
|---|---|---|---|
| framework 服务数 | 275 | **275** | 不变 |
| `am start -W com.android.settings` | `Status: ok` / 153 ms | `Status: ok` / **134 ms** | 略快（单次样本，不作性能结论） |
| 相机设备数 | 1 | **1** | ✅ H50 桩在 `Before=droidloomd.service` 下跨代仍成立 |
| DRM（features `drm\|widevine`） | 0/50 | **0** | 不变（本来无 Widevine） |
| 传感器 | `No Sensors on the device` / `-19` | 同 | 不变（T131 立项面） |
| 包数 | 139 | **139** | 不变 |
| `droidloom-braun-camera-stub.service` | active | **active** | ✅ |

### 6.2 本段复跑

```sh
timeout -k 20 1800 scripts/device-lock.sh -w 900 bash out/droidloom-64-r89/stage-and-apply.sh
ssh root@192.168.7.1 'grep -o "\"release\": [0-9]*" /usr/share/droidloom/package.json; systemctl --failed --no-legend | wc -l'
sha256sum /usr/bin/droidloom-wayland   # 应与 out/droidloom-64/runtime-bins/ 同名件相同
```

### 6.3 未做 / 待验

- **输入行为的人工验收**：0002（Android 输入框里退格/held）与 0003（键路由到持有文本焦点的任务）只有产物级判据（sha 相等 + `cargo test` 120 passed），**没有真人敲键** ⇒ 需一次人工试：在 cell 应用输入框长按/连续退格，与 61 对比行为一致。
- `device-regression.sh` 全量（`--ui` 会开 cc）未跑。
- 64 的 `#112`（aarch64 base 仍 49）与 base 面未动。

## 7 复现命令

```sh
# 升级（宿主侧驱动；物料重下发 + dry-run + apply）
timeout -k 20 1800 scripts/device-lock.sh -w 900 bash out/droidloom-64-r89/stage-and-apply.sh
# 回滚（新版脚本，含全量 /usr/bin 恢复）
scp scripts/droidloom-64-upgrade.sh root@192.168.7.1:/tmp/ && ssh root@192.168.7.1 'sh /tmp/droidloom-64-upgrade.sh --rollback'
# 起服务（droidloomd 是 system unit，cell 是 user unit）
ssh root@192.168.7.1 'systemctl start droidloomd.service; systemctl --user -M xuqianhui1001@ reset-failed droidloom.service; systemctl --user -M xuqianhui1001@ start droidloom.service'
```
