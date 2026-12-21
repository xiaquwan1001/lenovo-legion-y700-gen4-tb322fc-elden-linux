# 第九十六轮（r96）一页读数 — 2026-12-13 夜 → 12-14 06:1x CST

> 派单 = `.pi/plans/2026-12-13-r96.md`（扁平件，医生 §56 A4）；收工门 = `.pi/plans/2026-12-13-r96.gate.sh`
> （**pass=37 / fail=0 / skip=0，rc=0**；ATL 那一 lane 因 lane 被提前收尾后由父会话补派一个 worker 补齐）。
> 用户当轮原话（22:0x）：「规划任务派发。主要查 phosh、内核、droidloom、atl，以及用酷安（先打开客户端然后 mcp）或者 xda 搜索怎么过 limbus 的反作弊检查」。
> 设备动作只有 D lane 一笔（串行、持 `device-lock`），其余四 lane 全主机侧。

## 0 一页结论

| lane | 结论（数字） | 判 | 报告 |
|---|---|---|---|
| **D** droidloom 64→66 | `APPLY_RC=0`、八判据 **8/8**、`release=66`、`systemctl --failed=0`、相机 **1**、10 件可执行**全非空**、宿主件 sha 与 `out/droidloom-66/runtime-bins/` 逐字节相等、`boot_id` 未变（无复位）、**未触发回滚** | ✅ PASS | `reports/droidloom-66-land-r96-20261213.md` |
| **PH** pms #26 | guido 四条评审全部落地；chroot 构建 `RESULT: PASS`；新单测 5 条（`meson test force-adaptive application-sections` = 2/2 suite、13 条）；回帖 note **2965025** @ `2026-12-13T15:10:41.878Z`；**未开 MR** | ✅ | `reports/pms-26-review-r96-20261213.md` |
| **K** 内核抬基线 + 7.5 清件 | 上游最新发布 = **7.4-rc6**，与本地 `v7.4-base` **逐字节同树**（tree `5f43bb84d5`）⇒ **本轮无基可抬**（`v7.4-rc7`/`v7.4`/`v7.5-rc1` 三个 tag 都不存在）；本地增量 18 提交 / 158 文件 / +15271 −656；逐件判 **等 153 / 换 5 / 删 0**；出件 `boot-elden-vk206.img`（86 003 712 B、sha `3d690ffa…`）**未上机** | ✅（不是「抬完了」，是「今天没有可抬的对象」） | `reports/kernel-delta-r96-20261213.md`、`reports/kernel-local-cleanup-r96-20261213.md` |
| **ATL** OpenXR 真墙 | 伪造返回值实验：`atl_rc` **139 → 124**、`stage` **4-framework/unclear → 5-window/ran_ok**、崩溃点消失；**但 60 s 内刷 837 MB / 15 867 875 行 `xrPollEvent` 自旋 ⇒ `ran_ok` 是假绿**；覆盖率名字 14/16、严格 12/16；T109 三判 9 行（可提 5 / 已含 2 / 自留 2）；`atl-run --self-test` 5/5 可判红 | ⚠️ **此路不通**（墙已定位在「没有真 OpenXR runtime」） | `reports/atl-forge-r96-20261213.md` |
| **LB** Limbus 反作弊情报 | 酷安 MCP 22 次搜索 + 15 条 feed + 30 页评论 + 1 份 APK manifest；台账 **23 行**；对账 = 6 面仍「已排除」/ 3 面结构不可达 / **5 个未测面（U1–U5）**，每条给单变量设计；**零设备写、未发帖/回帖/开 issue** | ✅（情报 ≠ 判据） | `reports/limbus-intel-r96-20261213.md` |

## 1 各 lane 的关键数（都指回一条命令/文件）

### D — droidloom 64 → `v0.1.0-66`
- 上游取件 `v0.1.0-66` = `fbf986d`（2026-12-12T16:57:07Z）；runtime 包 11 997 778 B、image 包 69 421 197 B；`droidloom-base` 仍 0.1.0-49（`#112` 现态仍成立）。
- 两条 local keep 件在 66 上重打并 `git apply --check` rc=0：`patches/local/droidloom-66/{0002-held,0003-key_target}.patch`（T110 #8/#9 在 66 上 `git grep` 仍 0 命中 ⇒ 继续 keep）。
- 基线：升级前后五项逐项一致（framework 服务数 / `am start -W` / DRM 三处 / 相机 1 / 传感器 3）。

### PH — phosh-mobile-settings `#26`
- 四改：① 面板泛化「Applications」+ `Adaptive` 分组；② `Reset to default` 改**面板级整表** `g_settings_reset("force-adaptive")`；③ 行尾 `>`（`go-next-symbolic`，对勾删）；④ `MsApplicationSettingsSection` 基类 + 类型注册表（portal/notification = 新子类 + 注册表一行）。
- 出件 `patches-userland/pms-applications-panel-26/0002-applications-panel-generalize.patch`；回帖正文 3017 B、回读逐字相等。
- 上机复验 C1/C2/C3/C5/C6 PASS；C4 承接 r92（本条目未改 app-grid 路径）。

### K — 内核
- 上游现查：`releases.json` mainline `7.4-rc6`（2026-12-06）；`git ls-remote` 三个 tag 全 404；torvalds `master = 09a36f3815`、`v7.4-rc6..master` = 611 提交 / 436 文件（无 tag ⇒ 不是基线）。
- `dtbs_check` 该板：BASE 1 诊断 / HEAD 1 诊断 ⇒ **0 新 WARN**（唯一那条是上游 coresight schema 缺口）；**阴性对照 a 不红是重要发现**（root schema 未封 `additionalProperties` ⇒ 绿 ≠ 无多余属性），对照 b 立刻 +2 行。
- `git apply --check` 18/18；`kbuild` rc=0（`-j` 授予 26）；阴性对照 c（注入未声明符号）rc=2、d（重复 apply）rc=1。
- 清件：`baseline-cleanup-check.py --upstream next-20261211` = **可删=3 / 须留=0**（rc=1 = 该动手）；对 `v7.4-base` = 须留=3（rc=0）⇒ 快门条件 = **v7.5 tag**。
- 台账（父会话写面，本轮已落）：删 **2** 条陈账行（`audioreach_gpr_dest_domain` / `send_cmd_sync`）、新增 2 行（`dsi_phy_7nm.c` 升「等抬基线」、`audioreach.c` payload_size、apm src-port 记「永久本地」）；`scripts/kernel-local-ledger.py --check` **rc=0**。
  **一处与 lane 建议相反（有实测理由）**：`drivers/usb/typec/mux.c` 那行**不能删** —— check 的 C5 用 `git diff --name-status`（不是 `--numstat`），该文件在 `v7.4-base..HEAD` 里是 `M`，删行立刻 `M:覆盖缺=1` FAIL。已改写成「M 档覆盖占锚，不再需要落地动作」。

### ATL — 真墙 = 没有真 runtime
- 单变量：同 APK / 同 activity / 同 profile / 同夹具，唯一变化 = `patches-userland/atl-openxr-forge-20261213/0001`（fork-local，+36 行）在/不在。
- before：`atl_rc=139`（SIGSEGV，崩在 APK 自己的 `libopenxr_app.so (oxr_confirm_gfx_requirements+120)`）；after：`atl_rc=124`（夹具 60 s 超时收尸）、`stage=5-window`、`lifecycle=3 window_hit=1`；第二枚 APK（tri3d）同形。
- 判假绿的依据：`raw/atl.log` 837 MB / 15 867 875 行，其中 `No active XrInstance handle` **7 918 492** 次；`FORGED` 3 行。
- 回归对照：`gles3jni` 同前缀 `ran_ok`（本前缀与夹具未被补丁碰坏）。
- 原始日志已 gzip（877 MB → 3.1 MB / 835 MB → 3.0 MB），计数用 `zcat|wc -l`、`zgrep -c` 复现。

### LB — 情报台账（不改 T57 任何既有判定）
- 新增 5 个未测面：**U1** `.sealing_reports` 全枚举、**U2** cell 内已装包清单、**U3** `/proc/self/environ`、**U4** `/proc/modules`+`kallsyms` 可见性、**U5** `mountstats` **内容**。
- 一手 RE 外证 = GitHub `ARandomPerson7/Appsealing-Reversal`（AppSealing 2.32–2.33，报告明文）。
- 建议的零改动只读三件（**同一次 device-lock 窗，不 launch**）= U1 → U2 → U4；U3/U5 要 launch/重启 cell ⇒ 父会话单独裁。

## 2 本轮顺手收的账

- `TASKS/next/T57.md` 末节：LB 对账（23 行 → 已排除 6 / 结构不可达 3 / 未测 5）。
- `TASKS/next/T133.md` §12：pms #26 四改 + 回帖 + 「未开 MR」状态。
- `versions/kernel-local-ledger.tsv`：见上（K 段）。
- `versions/out-artifacts.tsv`：新增 `out/kernel-r96`（pending）与 `out/atl-r96`（pending，续做入口 = 真 runtime）。
- `PITFALLS #925`：`vscreen` 无头 Xwayland 抢 `:0` vs `atl-run.sh` 的 `ATL_HOST_DISPLAY=:0` 兜底 ⇒ 首次运行被自家闸 `REFUSE`；绕行 = `ATL_HOST_DISPLAY=:1024`。
- **医生两次红都是本轮自造**：§56 A4（把 r96 派单写成目录 ⇒ 已按扁平化改为 `.pi/plans/2026-12-13-r96.md` + `.gate.sh`）与 §33 孤儿报告（新报告缺角度层指针 ⇒ 已由本文件 + `TASKS/NEXT.md` §4 + `TASKS/README.md` 指针行补上）。

## 3 未完 / 待裁（不进 HUMAN 的自主项）

| 项 | 现状 | 下一步（谁） |
|---|---|---|
| ATL「真 OpenXR runtime」 | 本机无 `libopenxr_loader.so.1`；伪造路线已判不通 | 下一代 lane：宿主装 monado（或 headless 驱动）后**撤掉伪造补丁**原样重跑同一对 APK，期望 `ran_ok + 退出码 0` |
| ATL T109 可提 5 条 | 草稿在 `out/atl-r96/t109/`、零本机路径、**未投** | ATL 上游面按「默认允许、发完报备」投 1–2 条（下一轮） |
| Limbus U1/U2/U4 | 单变量设计已给、**未测** | 下一次 device-lock 窗做只读三件（~20 min，不 launch） |
| 分栏键盘 D5/D6 | D5 = q 行 hint 兼任长按候选；D6 = 竖屏 `tap` 无 Transform 0 标定 | 二者都可单变量：D5 改布局字段 + 静态门；D6 ~30 min 标定 + 逐键回放 |
| 内核 vk206 | 出件未上机；无功能差异（同一 commit + 同一 config） | 不必为上机而上机；等 v7.5 tag 一起抬 |
| 12-14 UTC ping-03 | **✅ 已实发** `2026-12-14T00:44:42Z`（MID `<179720908085.67379.6290945544189264945@mail.ustc.edu.cn>`，7 收件人，`Result: 250`；三闸当场 rc=0；存档 `out/mail-20261209/sent/2026-12-14-ping-03-camss-loic.md`） | 余下三封按 CALENDAR：12-16 ping-04 / 12-17 ping-08 / 12-19 ping-01 |

## 4 人类项

- **H53**（三指下滑截图 C7/C8 真手指）—— 在役件 `72bd283c…`（r95c）。
- **H54**（新）= 等 guido 一句才开 pms #26 的 MR；我催，你不动手。

## 5 复现 / 门

```bash
cd /home/xuqianhui/y700-elden
bash .pi/plans/2026-12-13-r96.gate.sh                     # rc=0，pass=37 fail=0 skip=0
bash scripts/atl-run.sh --self-test; echo rc=$?           # 5/5 PASS（阴性 4 + 阳性 1）
python3 scripts/kernel-local-ledger.py --check            # rc=0
python3 scripts/baseline-cleanup-check.py --upstream out/kernel-r96/up-next-20261211   # 可删=3 ⇒ rc=1（该动手）
python3 scripts/reports-orphan-check.py --check           # rc=0
bash scripts/check-doctor.sh | tail -3                    # FAIL=0
shipcheck .                                               # 三态（提交后）
```
