# M8 mdss **v7 全集**（2026-12-20 投递件，4 枚 = cover + 1/3..3/3）

> 触发 = Konrad Dybcio 2026-12-11T10:35Z 对 v6 **1/3、2/3** 的两条评审（回信已于 `2026-12-11T11:32:27Z` 实发，
> 账 = `out/mail-r79/SENT.md`、读数 = `reports/m8-reply-r79-20261211.md`）：
> ① 1/3 的 binding diff 仍把第二个 reset 描述成 "MDSS core INT2 **interrupt controller** reset"，
> 与 v6 已经改对的 commit message 自相矛盾；② 2/3 的 `devm_reset_control_array_get()` 拆成两行，请合并。
> 前身 = `../m8-mdss-v6-20261202/`（v6，2026-12-02 实投；本目录是回答其评审的 v7）。目录名沿用 `v6-20261220` 的历史名，**投递版本以 Subject/PATCH_VERSION=7 为准**。

## 1 本版三处改动

| 枚 | 相对 v6 的改动 |
|---|---|
| **1/3** binding | yaml items 第 2 条描述 `MDSS core INT2 interrupt controller reset` → **`second MDSS core reset (DISP_CC_MDSS_CORE_INT2_BCR)`**；commit message 沿用 v6 已改对的说法。schema 结构不变 |
| **2/3** drm/msm | `devm_reset_control_array_get(dev,\n\t\tRESET_CONTROL_OPTIONAL_EXCLUSIVE)` → **一行（84 列，tab 记 8）**；commit message 删掉「单 reset 设备行为不变」这句安慰话（无法对所有平台成立，msg-style R5） |
| **3/3** 板 DTS | **与 v6 逐字节相同**（`git diff` 空），保留 Abel Vesa / Dmitry Baryshkov / Konrad Dybcio 三个 `Reviewed-by` |

## 2 基线

- `base-commit` = **`24a19b953e2a3`（v7.3-rc7）**，与 v6 三枚同基线。
- 干净 worktree 重放：`git am` 4 枚中 3 枚 rc=0，结果 tree = **`686de4bcbc107ef86bb82063ee3b0cfdd5c90e9f`**
  （= 本目录生成时的树，逐字节相同）。

## 3 门禁（本轮实跑，`logs/`）

| 门 | 读数 |
|---|---|
| checkpatch `--strict --no-tree --no-signoff` | 三枚 **0E / 0W / 0C**（`logs/checkpatch.log`） |
| msg-style | 1/3 **GREEN**、2/3 **GREEN**、3/3 **RED**（`段落 4 > 3`，`logs/msg-style.log`） |
| `git am` 重放 | 3/3 rc=0，tree `686de4bcbc10…` |
| `SEND.sh`（dry-run） | **4 封**（cover + 3），Subject 前缀/SoB/cover 主题 + AI 披露/mailinfo 全过 |
| `dt_binding_check` | **rc=0 ×2**（`mdss-common.yaml` 与 `qcom,sm8750-mdss.yaml` 各跑一次，树 = 24a19b953e2a3 + 三枚 am；`logs/dt-binding-check.log`） |

**关于 3/3 的 msg-style RED**：它是 v6 已投件的原样重发（带三个 R-b），改 commit message 会让「已获
Reviewed-by 的提交」变形，因此**不改**；SEND 时按 `scripts/send-gate.sh check` 的 `--allow-verbose=<理由>` 留痕，理由写这句。

## 4 发送口径

- 日期 = **2026-12-20**（当日唯一干净日：12-12..12-21 其余各日都已被 ping 日历占住同一批频率键，
  见 `reports/mail-triage-20261211-d.md` §2）。
- 当日门链（唯一入口）：`check`
  `bash scripts/send-gate.sh check --series patches/upstream/m8-mdss-v6-20261220 --base 24a19b953e2a3 --allow-verbose="<理由>"`
  （含频门与 receipt；3/3 的 msg-style RED 按上文加 `--allow-verbose` 留痕；这两个开关由 gate 透传给 preflight，
  未知开关 = rc=2）；绿 = 末尾 `PREFLIGHT_OK`；不联网、不发信。
  → `request` → 用户 `approve` → `status` 须 `approved` 且指纹一致 → `send`（无 `--yes` = dry-run，`--yes` = 真发）。
  旧入口 `send-preflight.sh` / `send-approval.sh` 已由 `send-gate.sh` 取代，不再手跑。
- 收件人沿用 v6 实际发送面（To = linux-arm-msm + dri-devel + freedreno；Cc = devicetree + lkml + 四位 maintainer/reviewer）。

## 5 未做 / 边界

- 未实发、未 `--request`（12-20 才做）。
- 3/3 的 msg-style RED 属历史状态，已按口径记录不改。
