# droidloom 58 上机首轮：cell 未起来（已回滚到 55）+ 两条判据工具缺陷（2026-12-04）

> 设备面 = L0 串行（本轮唯一设备写入）；主机侧备料 = `archive/20261219-reports-old/droidloom-rebase-58-20261204.md`（lane H）。
> 结论先说：**58（官方 runtime + 官方 image + 我方 3 件 local 提交）在 elden 上起不来 Android**；
> 一次 `--apply` → 判据失败 → 自动回滚成功 → **设备现态 = 55 健康**（`Android is ready` / `adb 10.177.0.2:5555 device`）。
> 成因**未定**（官方-only 对照实验因 ssh 超时被中断，未得读数）；下面把已确证的读数、判据工具缺陷与下一轮实验计划写死。

## 1. 做了什么

| 步 | 内容 | 读数 |
|---|---|---|
| 物料 | `droidloom-runtime-0.1.0-58-aarch64`（11 519 827 B，`a4e8f1cb…54f03`）+ `droidloom-image-0.1.0-58-aarch64`（68 520 372 B，`cff17644…f9242`），`aria2c -x16` 下载，sha 与 release 摘要逐字一致 | ok |
| 脚本 | 新派生 `scripts/droidloom-58-upgrade.sh`（自 55 脚本；装官方 `/usr/bin` 全量 + 3 件 local 覆盖；helper 用官方件，`runuser` 已由上游 `e22c6ff` 收） | `sh -n` 通过 |
| 首次 apply（09:30Z） | 备份 `/root/droidloom-backup-58-20261204-093003` → 装 58 → 起 cell → 8 判据 | 判据 1/2/7 FAIL ⇒ **自动回滚**，回滚后 cell 5 s 内 ready |
| 第二次 apply（09:33Z） | 改脚本：等待由固定 25 s 改为轮询 ready（≤180 s）+ `WAYLAND_DISPLAY=wayland-0` | **cell 始终未 ready**；`droidloomctl status` 每次调用自身阻塞 250 s ⇒ 轮询卡死 ~20 min，L0 手工 kill 后 `--rollback` |
| 官方-only 对照 | 把 host-bins 换成 58 官方 3 件再 apply | **未得读数**：远端 `setsid … &` 启动后本地 ssh 超时被 SIGHUP，日志文件都没生成 ⇒ 记为「未做」 |

## 2. 已确证的事实（可复现）

1. **55 → 回滚可用**：`--rollback` 后 `droidloomctl status` = `Android is ready`、`adb devices` = `10.177.0.2:5555 device`、`systemctl --failed` 空、`package.json release=55`。
2. **58 期间 droidloomd 并非没起**：`journalctl -u droidloomd` 里有 `droidloom-supervisor: ADB connected to 10.177.0.2:5555`、`delegated cgroup controllers +memory +pids`、`graphics: native Drm on /dev/dri/renderD128`；同时伴随大量 `could not deliver lifecycle response: Broken pipe`（= ctl 客户端超时断开的回声）。即：**supervisor 起来了，但框架（Android）没到 ready**。
3. **不是 ABI 撞车**：判据 3（journal 无 `ABI N != `）在两次尝试中都是 PASS。
4. **判据工具缺陷两处（都判红了自己的健康态，属 `PITFALLS #824/#825` 同类）**：
   - `grim` 在本机报 **`no supported format found`**（同一会话里 phoc/wayland 正常、droidloom 在跑）⇒ 判据 7「grim > 60 KB」对**任何**版本都会 FAIL。这不是 58 的问题，是判据本身的失效项。
   - `droidloomctl status` 在 cell 未 ready 时**每次阻塞到 250 s**（`Waiting for Droidloom to respond…`）⇒ 任何「轮询 status」的等待逻辑会被单次调用吃掉，脚本看似卡死。
5. **旧 55 判据可以更严格地重跑**：本次回滚后自检里 判据 2/5/7 仍报 FAIL，但**逐条人工复核全部为真绿**（adb 在 2 min 后到位、`release=55`、grim 是上述工具缺陷）⇒ 55 脚本的 25 s 固定等待同样偏短。

## 3. 下一轮（一条命令级计划，仍未做）

1. **官方-only 58 对照**（决定性单变量）：`/tmp/droidloom-58/host-bins` 只放 58 官方 3 件 → `--apply`。若仍不 ready ⇒ 与 local 提交无关，问题在 58 runtime 与设备 **base 镜像代次**（设备 base = `0.1.0-49`，release 里 base 至今仍只有 49）。
2. 等待逻辑换成**非阻塞**：`droidloomctl status` 外套 `timeout 20`，连续 6 次非 ready 即判失败，别再让 250 s 阻塞吃掉轮询。
3. 判据 7 换成**与 droidloom 无关**的读数（`wlr-randr --json` 或 `phoc` 的 output 拓扑），或给 `grim -t png` 加显式格式、失败时记 SKIP 而不是 FAIL。
4. 若官方-only 58 也起不来：从 58 的 `droidloom-image` 只取 `vendor.raw.img`，**保留 55 的 vendor**（只换 runtime）再试一次，把「image 与 base 代次」这条拆出来。
5. 设备侧物料 `/tmp/droidloom-58/`（≈1.2 GB）保留到下一轮；重启会丢，需重传。
