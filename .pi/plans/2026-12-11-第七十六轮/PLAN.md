# 第七十六轮（2026-12-11 下午 → 12-12）派单 — 通信时序件 + T120 上机 + 相机取帧门

> 起点：r75 收口（两封来信后续 + PR #99 + aw88461 11 枚实发）+ 用户「规划下一批」。
> 现状核对（L0，2026-12-11T04:2xZ = 12:2x CST）：设备在线（vk205 内核、`phosh-common=0.59.0-1+b1+elden6`、
> `/usr/bin/phoc=345d1e64…`、greetd active）；今日频率键已用满（aw88461 系列 + 4 封回信）⇒ **今天不再发任何件**。

## 排期事实（来自 `out/mail-20261209/CALENDAR.tsv` + 台账）
- **12-12** ping-06 M6 DSI-PHY（Dmitry Baryshkov）——reply 类，当日必须重跑 `out/mail-20261209/gate.sh` 三硬门。
- **12-13** ping-02 P3 gamma LUT；同日可排 aw88461 `0011/0012` 单独一版（同族 ≥2 天；需重新 `--request`）。
- **12-14** ping-03 camss；**12-15** wcn7861-bt-v5（B17，H19）；**12-16** ping-04 dwc3-v17；**12-17** ping-08 pstore（条件件）；**12-18** ping-07 coresight；**12-19** ping-01 a2-battmgr；**12-21** elden-dts-v13（B21）。

## Lane 表

| lane | 代理 | 边界（只写这些路径） | 资源 | gate | 依赖 |
|---|---|---|---|---|---|
| **A** 通信时序 | `mail-io` | `reports/mail-calendar-r76-20261211.md`、`out/mail-r76/**` | 无（不发信） | `gate.sh --lane a` | 无 |
| **B** T120 上机 | `physical-exec` | `reports/t120-deploy-r76-20261211.md`、`/tmp`、设备 `/tmp` + dpkg 安装面 | 设备（写系统件，需回滚） | `gate.sh --lane b` | 无 |
| **C** 相机取帧门 | `physical-exec` | `scripts/camera-frame-gate.sh`、`reports/camera-frame-r76-20261211.md`、`/tmp` | 设备（只读+取帧） | `gate.sh --lane c` | 无 |
| L0 | 本会话 | `TASKS/*`、`INDEX.md`、`.pi/pending/ledger.jsonl`、本目录 | — | `--lane l0` | — |

互斥：B 与 C 都碰设备 ⇒ **串行**（B 先做部署+重启会话，C 在会话稳定后取帧；若 B 失败则 C 单独跑）。
A 纯主机侧，与 B/C 无交集。

## 逐 lane 任务与完成判据

### A（mail-io）— 把未来 10 天的时序件做成「当天只按一次按钮」
1. 逐日现跑频门：`python3 scripts/send-rate.py --check --from-send-sh <件> --date 2026-12-12..2026-12-21`
   （注意 `--date` 不移动节奏层 now 的口径坑：同时用 `out/mail-r73/repro-pace-asof.py` 复算），把 rc 逐日写表。
2. **12-12 ping-06 预演**：dry-run（`send-mail-ustc.py <件>` 不加 `--send`）+ `send-preflight.sh` + `out/mail-20261209/gate.sh`
   —— 只跑门，不实发；把「当天要跑的四条命令」写成一段可复制的 RUNBOOK。
3. **12-13 0011/0012**：把 `deferred/` 两枚的落点（`devm_regulator_get_enable()` / `aw88461_hw_reset()` 早退）与是否重导
   成 `0/2` 新系列写成判据清单（含同族 ≥2 天与 `send-approval --request` 流程），不实发、不重导（重导要 L0 裁）。
4. 更新 `out/mail-20261209/CALENDAR.tsv` 只在**末尾追加注释行**（不改历史行）：12-11 已实发 aw88461 11 枚 + 2 封回信；
   0011/0012 最早 12-13。
5. 判据：报告含逐日 rc 表 + 12-12 四条命令 + 0011/0012 清单；`待回` 面复查一次（窗口 12-11T00:00Z→now）。
6. 不做：不发信、不写 `versions/`、不改 `TASKS/`。

### B（physical-exec）— T120 上机（elden7）+ 机检 + 回滚就位
1. 前置：`out/phosh-t120-r73/pkg-elden7/{phosh,phosh-common}_0.59.0-1+b1+elden7_*.deb` 在盘；回滚件 =
   `out/phosh-abi21-r76/{…elden6…}.deb`（现役版本）。
2. 设备侧（走 `scripts/device-lock.sh`，写前记录 `dpkg -l phosh phosh-common`、`sha256sum /usr/libexec/phosh`）：
   `scp` 两枚 elden7 deb 到 `/tmp`（整文件）→ `dpkg -i --force-downgrade` 同批发 → `dpkg -V` 四包空 → `systemctl restart greetd`。
3. 机检（等会话起来，≤60 s）：`phosh --version` / `dpkg-query -W`、`sha256sum /usr/libexec/phosh`、
   会话进程（`ps -eo comm | grep -cx phosh`）、journal 无 `TransactionIsDestructive`/gnome-session 失败；
   读 `home.c` 修复是否在件内（对 elden7 件 `strings`/反查补丁在源树 `out/phosh-t120-r73/src` 的 `update_drag_handle()`）。
4. 失败即回滚：`dpkg -i --force-downgrade` 两枚 elden6 + `systemctl restart greetd`，并把回滚读数写进报告。
5. 判据：报告含「部署前/后」四组读数 + 是否回滚 + 一条给用户的**手指验收**（插鼠标，从顶栏向下拖 2 次）；
   在 `TASKS/HUMAN.md` 加 H38（3 分钟验收，含回滚命令）。**不许**在报告里写「已修复」而没给机检读数。

### C（physical-exec）— 相机出图判据（可复跑门）
1. 先读 `reports/camera-s274-20261211.md` §3 的缺口；设备已有 `v4l2-ctl`/`media-ctl`（无 libcamera）。
2. 写 `scripts/camera-frame-gate.sh`：`--check`（media graph → 选 sensor→csiphy→csid→vfe 链路 → `v4l2-ctl --stream-mmap
   --stream-count=1 --stream-to=`）+ `--selftest`（**阴性对照**：不给流/坏 payload ⇒ FAIL；正样本 ⇒ PASS 并打印
   bytes/mean/非零字节占比），三态退出码。
3. 设备上跑一次真取帧：报告写原始命令与读数（帧字节数、`stat`、均值/方差、是否含坏行）；保存帧到 `/tmp` 并给 sha256。
4. 判据：`bash scripts/camera-frame-gate.sh --selftest` PASS（含负样本 FAIL）；`reports/camera-frame-r76-20261211.md`
   含真帧读数；若取不到帧，写清卡在 media 链路哪一步（entity/pad 名）+ 不判 PASS。

## 门（`gate.sh`）
- `--lane a`：日历报告在 + 含 `2026-12-12` 行与 rc 表 + `out/mail-r76/` 里无任何 `--send` 痕迹 + CALENDAR 只追加。
- `--lane b`：报告在 + 含部署前后 `dpkg-query` 读数 + `sha256sum` 两值 + 是否回滚 + HUMAN H38 在。
- `--lane c`：脚本在且可执行 + `--selftest` rc=0 + 报告含真实帧 sha256/字节数 + 阴性对照行。
- `--lane l0`：`check-doctor` FAIL=0 + 本轮报告有指针（orphan 0）+ 台账/INDEX 与本轮事实一致。

## 本轮不做
- 不实发任何邮件（今日键用满；12-12 的 ping 由当天门决定）。
- 不 push 任何仓；不碰内核构建/槽位。
