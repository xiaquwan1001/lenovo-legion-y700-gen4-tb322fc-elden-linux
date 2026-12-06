# 第三十五轮 r35（2026-12-06）：wcn7861 v4 备料 + 57/58/59 升级脚本退役

- 交接来源：第三十四轮 handoff（剩余项 1、3；项 2「61 转正评估」与项 4/5 未动）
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

## 3. 未动的剩余项（给下一个会话）

1. **61 转正评估**（handoff 项 2）：audio / 相机 / 输入法 / 持久性四组，判据同 55；持久性含 **1 次主机重启**（会打断本会话，需单独批）。
2. 机器人评审 ≥30 min 重扫（用户 12-06 裁定）；b2b 只在复现时取证。
3. wcn7861 v4 的**发送**与**回信** = 人工门。
