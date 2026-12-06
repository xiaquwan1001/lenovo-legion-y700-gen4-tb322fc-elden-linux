# 第三十五轮 r35（2026-12-06）：wcn7861 v4 备料 + 57/58/59 升级脚本退役 + 61 转正窗口被 abrupt 复位打断

- 交接来源：第三十四轮 handoff（剩余项 1、3；项 2「61 转正评估」本轮尝试，被设备复位打断 ⇒ §4）
- 产物：
  - 系列 `patches/upstream/wcn7861-bt-v4-20261206/`（`0001` 单补丁 + `README.md` + `BASELINE.tsv` + `GATES.md` + `gate.sh` + `SEND.sh` + `logs/`）
  - 退役守卫：`scripts/droidloom-57-upgrade.sh` / `scripts/droidloom-58-upgrade.sh` / `scripts/droidloom-59-upgrade.sh`；机检 `scripts/doctor/48-cell-overrides.sh` A7
- 基线：mainline `v7.4-rc5` = `fe6ff8d5d675c`（`build/daily` tag `t86-7.4-rc5`）；一次性 worktree `/tmp/wt-wcn4`（用完已删）

## 1. wcn7861 v4（只备料，未外发）

形态按 `reports/wcn7861-reply-draft-r34-20261206.md` §2/§4.3：**单补丁、只改 `qcom,wcn7850-bt.yaml`、驱动 0 行**。

| 改动 | 内容 |
|---|---|
| compatible | `enum` → `oneOf`：`["qcom,wcn7861-bt", "qcom,wcn7850-bt"]` 对 + 单 `qcom,wcn7850-bt`（同 `qcom,wcn6755-bt` 先例） |
| `allOf` | `if compatible contains qcom,wcn7861-bt → then required: firmware-name`（答 sashiko `[Medium]`：否则回落 `qca/hmtbtfw%02x.tlv` 的 WCN7850 镜像） |
| 例子 | 改成 fallback 对 + `firmware-name = "qca/nvm.bin", "qca/rampatch.bin"`（占位名，不写产品固件名） |
| 删除 | v3 的新文件 `qcom,wcn7861-bt.yaml`、`hci_qca.c` 匹配项、cover |

门禁（逐条实测，详见系列 `GATES.md`）：

- `git apply --check` rc=0；`checkpatch --strict` **0/0/0**（48 行）；`msg-style-check` **GREEN**
- `gate.sh /tmp/wt-wcn4` **GATE PASS**；`gate.sh … --selftest` **SELFTEST PASS**
- `send-preflight.sh --base t86-7.4-rc5` **G1–G8 全绿**（收据 `reports/artifacts/send-preflight/wcn7861-bt-v4-20261206-20261206T080007Z.txt`）
- `SEND.sh --dry-run`：门 0 绿 / 门 1 未批准（人工闸）/ 门 2 clear；**1 封**、RCPT 13

**本轮抓到并固化的判据细节**：`make dt_binding_check` 对 schema 诊断 **rc 恒 0**（`Documentation/devicetree/bindings/Makefile`
的 `cmd_chk_bindings`/`cmd_yamllint`/`cmd_chk_style` 与 `scripts/Makefile.dtbs:cmd_dtb_check` 都带 `|| true`；只有 YAML 语法错才 rc=2，
实测）。§4.3 草稿里「dt_binding_check passes」这句若被当成判据就属假绿 ⇒ `gate.sh` 改为 **rc==0 && 本文件零诊断 && DTEX 行存在**，
并用 `--selftest`（把例子里的 `firmware-name` 换成空行）证明它会红。既有条目 #470/#471 已记「rc 恒 0」，本轮把**可执行门**落到系列目录。

**未做（人工/下一批）**：门 1 用户批准；回信正文 `reports/wcn7861-reply-draft-r34-20261206.md` §4.1 需用户润色后单发
（To/Cc 必须带 `devicetree@` / `linux-arm-msm@` / `linux-kernel@`，12-05 两封漏了）；板级 dts 不在上游，`max-speed` 3 Mbps
属未验证的设备侧候选（`patches/candidate-bt-maxspeed-3000k.patch`），不混进上游系列。

## 2. 57/58/59 升级脚本：退役（不做回植）

事实（现查）：三个脚本 `grep -c merge_cell_overrides` = **0**；57/59 的 `wait_cell_ready` 仍是「ctl 单绿即 ready」（#854 前口径）；
58 更旧（无 journal 主信号/adb 备用/settle）。决定：**退役**而非回植 —— 目标代次 57/58/59 已无升级场景（设备在 55、下一个是 61），
回植三处修只是维护死代码；留白风险才是真风险（后人直接拿 59 升级会重演 b2a/假绿）。

- 守卫：脚本头加「2026-12-06 退役」段；`--apply` / `--rollback` 需 `ELDEN_ALLOW_RETIRED=1`，否则 `die`（实测三条 rc=1 且报错文案正确）
- 未受影响：`--dry-run` / `--check` / `--selftest`；三脚本 selftest **9/9、7/7、9/9**，61 仍 **12/12**
- 机检：doctor §48 新增 **A7**（守卫在位 + 摘掉守卫必须判红）；§48 全绿 13 项
- 索引：`scripts/README.md` 三行标「已退役」（手改三行；生成器引用计数按设计允许漂移，`--check` 仍 rc=0）

## 3. 61 转正评估：窗口已建、判据已定义（第一次执行被复位打断，重跑 14/14 PASS）

产物 `out/droidloom-r35-20261206/`：`window.sh`（探针先下发 / `APPLIED` 守卫 / boot_id 守卫 / 串口切片 / 必回滚）、
`probe.sh`、55 基线读数（`acc55-audio` PASS tone 5456.3 / silent 0.0；`acc55-ime` PASS；
`cam55.log` 相机 `cam -c 2 --capture=5` rc=0、AE debug 行 32 条）。

判据（与 55 同口径）：audio = `acceptance-automation.sh audio`；ime = `acceptance-automation.sh ime`；
camera = `cam --capture=5` rc=0 且 `Exposure` 行 ≥20；persist = 3 次 cell 重启（init pid 变化 + adb=1 + `diff-recipe rc=0`）。

## 4. 设备事件：apply 启动 20 s 内整机 abrupt 复位（用户看到色带）→ 判别实验 6 组 0 复现 + 双 lane 审计 → 重跑 PASS（PITFALLS #859）

时间线（设备本地 CST）：`16:13:17` apply 启动（第一步 `stop_all`）→ 串口 16:13:46 cell `init: powerctl_shutdown_time_ms:3308:0`
→ `16:13:47 serial closed` → `16:14:20 serial open`（回来，boot_id `8e4e77db-…`，55 态健康：cell.json 51、adb=1、failed=0）。
复位前串口 400 行、`journalctl -b -1` 尾部：**0 条** panic/Oops/systemd-shutdown；pstore 空；电池 97 %/33 °C 无 trip；
host 内核在这段里没有任何输出（cell 日志占满），符合「硬挂、来不及打日志」。

判读：**不能据此判「停 cell 必复位」**——同样的 teardown 当天 10+ 次未复位，且 12-05 20:48 有一次 cell 正常运行时也会 abrupt 断开。
已按硬性规则 12 上交证据：`~/hw-stability/evidence/inbox/20261206-y700-elden-abrupt-reset-color-bands/`（MANIFEST + 串口切片 ×3 + journal + dmesg + 复位后锁屏截图 + 现场日志）。
判别实验（需用户在场）：55 健康态**只** `systemctl --user stop droidloom.service`，不换文件，看色带/复位是否复现 ⇒ 区分「droidloom 停 cell 的显示面」 vs 「硬件/间歇」。

**判别实验（2026-12-06 16:40–16:47，全部 55 态、零文件改动）**：只停 cell ×3、停 cell→停 droidloomd（嵌套合成器退出）、
先 push 物料（/tmp tmpfs 1.3 GB）再停 cell ⇒ **全部 0 复位**（`out/droidloom-r35-20261206/stopcell/`）。
随后完整重跑窗口：apply rc=0、四组判据 **14/14 PASS**、3 次 cell 重启全绿、回滚 55 成功、**boot_id 全程不变**
⇒ 16:13 那次不可复现，按间歇性/硬件面挂账（证据见上），不阻塞 61 上机（明细 `reports/droidloom-61-promotion-batch1-20261206.md`）。

窗口脚本本轮另修了自己的缺陷：前置判据依赖的探针原本在**前置之后**下发（`release` 读空 ⇒ 误判不在 55 并触发一次无谓回滚）；
现改为先下发探针，且回滚只在 `APPLIED=1` 后执行。

**专项审计（用户点名：怀疑脚本孤儿/竞争/副作用，已派两条 lane）**：
- lane A（时间线/并发）`reports/r35-reset-audit-laneA-timeline-20261206.md`：16:13:37 ssh 先死、串口仍收到 16:13:47 ⇒
  先局部挂后整机；第一次窗口的孤儿 `--rollback` 设备侧 `ready-probe-…T081127Z.log` 末行 08:11:32Z GREEN 后结束
  ⇒ **未与 16:13 的 apply 并发**；「停 cell ⇒ vold `reboot_on_failure` ⇒ init 关机」同日 ≥4 次（含 16:47 绿轮）⇒ 该路径**证伪**。
- lane B（危险原语）`reports/r35-reset-audit-laneB-primitives-20261206.md`：16:13 链路**无可达** reboot/sysrq/fastboot/qbootctl/
  remoteproc/dd 原语；历史同型最接近 #855。
- ⇒ 脚本侧未找到致因；仍按审计建议补防线（单实例锁 / 阶段标记 / stop_all 不吞错 + doctor §48 A8），并在 §5 转为默认 61。

## 5. 剩余项（给下一个会话 / 人）

1. **61 已转正（用户 2026-12-06 批准）**：见 `reports/droidloom-61-promotion-batch1-20261206.md` §5；余「1 次主机重启后仍 ready」（需计划内重启）。
2. 机器人评审按用户 12-06 裁定：同一系列 ≥30 min（`--cache-ttl 1800`），只扫 `logs/sent-*` 或 SENT.md 的真投系列。
3. wcn7861 v4 的**发送**与**回信** = 人工门（v3 冻结 + #847 频率门；回信 To/Cc 必须带三个列表）。
