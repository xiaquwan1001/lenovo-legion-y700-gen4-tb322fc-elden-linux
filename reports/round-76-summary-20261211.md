# 第七十六轮（2026-12-11 下午）一页读数 — 时序件 / T120 上机 / 相机取帧门 / 0003 self-NACK

> 派单 = `.pi/plans/2026-12-11-第七十六轮/{PLAN.md,gate.sh}`；`gate.sh --all` = **PASS=26 / FAIL=0 / SKIP=1**。
> 起点 = r75 复核（`reports/r75-review-20261211.md`：七项 VERIFIED，三处低危瑕疵已修）+ 用户「规划下一批」。

## 0 数字结论

| 项 | 读数 | 判据 |
|---|---|---|
| 12-12 ping-06 | 频门 `cli_rc=0` / `asof_rc=0`；信封已备（40 行/1530 B/纯 ASCII） | `reports/mail-calendar-r76-20261211.md` §3 |
| 逐日频门 | 10 行（件×日）：8 行 clear；2 行非 0 各有成因（12-15 时钟口径、0011/0012 的 48h） | 同上 §2 |
| T120 上机 | **elden7 已装**（`phosh/phosh-common=0.59.0-1+b1+elden7`，`/usr/libexec/phosh=573e57e1…` ≠ elden6 `aadd2167…`），`dpkg -V` 空、phosh 进程 1、greetd active、**未回滚** | `reports/t120-deploy-r76-20261211.md`；L0 独立复核同值 |
| 相机出图 | **真帧取到**：`s5kjns→csiphy3→csid0→vfe0_rdi0→/dev/video0`，**15 679 488 B**、nonzero **0.9392**、stddev 32.4 | `reports/camera-frame-r76-20261211.md` |
| 取帧门 | `scripts/camera-frame-gate.sh`：`--selftest` **PASS=4 FAIL=0**（全 0 帧/截短/空文件均 FAIL） | 同上；`gate.sh --lane c` 7/0 |
| 0003 真 bug | sashiko High 复核成立（`-ENODEV` ⇒ 无 dvdd 板 probe 失败）⇒ **self-NACK 已发** 04:41:45Z | `out/mail-r76/SENT-aw88461-0003-selfnack.md` |
| 收尾 | `check-doctor` **FAIL=0**（WARN=17）；报告孤儿 0 | 门 l0 |

## 1 lane A（mail-io）— 时序件
- 逐日双读数脚本 `out/mail-r76/rate-matrix-r76.py`（只读）+ `.tsv`；**发现 `--date` 不移动节奏层**（12-15 假红、0011/0012 的 48h 被掩盖）⇒ `PITFALLS #902`。
- `out/mail-20261209/ping-*.txt` 首块是元数据、首空行在第 10 行 ⇒ 直接喂发信脚本 rc=1；备 `build-envelope.py` 出信封（草稿零改动）⇒ `PITFALLS #901`。
- `out/mail-20261209/gate.sh` 唯一红项 D4（guard 66 vs 台账 74）⇒ 已由 L0 跑 `--refresh-guard`（新 guard `f3c5ef4b…`/74 行）。
- 0011/0012：最早 12-13 **且必须独占一天**（与任何已排件都撞 `kernel.org`+`lkml`），且要先修 0003（见 §3）。
- 待回 = 0（人）；新增 10 封 sashiko（21 issue：High 7 / Med 9 / Low 5），全部作为下一版输入。

## 2 lane B（physical-exec）— T120
- 部署前 `elden6` → `elden7`；dry-run 的 rc=1 是 `Breaks` 顺序问题，分两步装解决（未用 `--force-overwrite`）。
- 会话机检：phosh 进程 1、用户会话在、journal 三条命中均定性为瞬时/良性/既有。
- 修复在件内：源树 `home.c update_drag_handle()` 无 `DRAG_MODE_NONE`；设备二进制 sha == elden7 deb 内 sha（数字判据）。
- 已加 **H38**（3 分钟手指验收；不过则回 elden6）。L0 另做了两件配套：设备 `apt-mark hold phosh phosh-common`；doctor `43-desktop-baseline.py` 的自编件注册从 elden6 → elden7（含注释与自检桩）。

## 3 0003 真 bug（L0 亲自复核 + 处置）
- 证据：`0003` 用 `devm_regulator_get_enable_optional()` 却把任何 `ret` 当致命；`drivers/regulator/devres.c:110-114` → `core.c:2186` 在 supply 缺失返回 `ERR_PTR(-ENODEV)` ⇒ 无 `dvdd-supply` 板 probe 失败 —— 与该补丁自称支持的场景相反。
- 处置：发短 self-NACK 回 0003 线程（`04:41:45Z`，10 行，`msg-style` GREEN，reply 类无需审批），说明应丢弃、替换版改用 `devm_regulator_get_enable()`（Marco 早先也是这个要求）。
- 台账 **B23**：替换件（0003 修复 + 折入 `deferred/0011`，顺带收 shutdown/I2SEN/`Fixes:` 三类 Medium），最早 **12-13T04:00Z**，需独占一天 + `--request` 等你批。

## 4 lane C（physical-exec）— 相机
- 链路与格式：`s5kjns 11-0056`（SGRBG10_1X10/4080x3072）→ `msm_csiphy3` → `msm_csid0` → `msm_vfe0_rdi0` → `/dev/video0`；两条 link 默认未使能，脚本负责打开。
- 门：`--check`（设备侧跑，`device-lock` 串行）/ `--judge`（离线判 bytes>1e6、nonzero>0.01、stddev>1.0）/ `--selftest`（阴性对照必须 Fake）。
- 两轮独立复跑一致；前摄链路（`gc08a8→csiphy4→csid1→vfe1_rdi0→/dev/video3`，SRGGB10/3264x2448）已写进 profile，未跑。

## 5 人工门
- **H38（新）**：T120 手指验收 3 分钟（插鼠标，从顶栏向下拖 2 次应展开抽屉；不过回「h38不过」）。
- **H35/H37** 已于本轮早前执行完；**B23**（aw88461 v2）等出件后单独批。

## 6 复现
```sh
bash .pi/plans/2026-12-11-第七十六轮/gate.sh --all      # PASS=26 FAIL=0 SKIP=1
bash scripts/camera-frame-gate.sh --selftest            # PASS=4 FAIL=0
python3 scripts/doctor/43-desktop-baseline.py           # 自编件 elden7 已注册
ssh root@192.168.7.1 'dpkg-query -W phosh phosh-common; sha256sum /usr/libexec/phosh'
```

## 7 未做 / 遗留
- 12-12 的 ping-06 **未发**（按计划当天发）；当天第 0 步已由 L0 刷新 guard。
- 相机只验后置主摄；前摄、AF/OIS（gt9764）、视频流未验。
- `gate.sh --lane c` 的「报告含真帧 sha256」判据只看报告文本，不校验帧可再取（复跑成本高，已用两轮独立取帧替代）。

## 8 用户验收与后续（同日 14:0x CST）
- **H38 验收通过，但结论改写**：`elden7` 后顶/底栏**点击**可开关；**鼠标拖拽仍无效** ⇒ 中间态不可达；OSK 下滑收起同样无效；**Alt+F4 实测可用**（旧「无效」判断作废）；**Esc 确实缺能力**。⇒ `drag_mode` 不是根因，剩余部分**新立项 `TASKS/next/T125.md`**（指针语义复用手指手势：左键 press-move=拖拽、长按=长按），Esc 只出草案不立项（用户裁定）。
- **H39 用户已批**（「h39可以发」），但 `send-approval --request` 当日频门未开（同族 48h）⇒ 审批行 12-13 当天办；提醒 timer = `pi-auto-aw88461-followup-1213`（2026-12-13 12:05 CST）。12-12 的 ping-06 也排了 `pi-auto-ping06-1212`（08:20 CST）。
