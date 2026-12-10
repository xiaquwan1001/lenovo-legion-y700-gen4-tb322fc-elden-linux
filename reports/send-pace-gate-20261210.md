# 发信节奏闸（send-rate.py 第二段）—— 2026-12-10

> 触发：用户指令「Marco Giunta 对我们提出反馈和质疑，并且让我们控制发件频率，我们需要加入这个到邮件投递控制闸门」。
> 落点：`scripts/send-rate.py`（节奏层 + 答复类别）、`scripts/send-preflight.sh`（G8 文案）、`.pi/AGENT-OPS.md` §7（口径）、
> `versions/send-calibration.tsv`（校准台账第 3 行）。**零外发**。

## 0 结论（数字）

| 项 | 读数 | 出处 |
|---|---|---|
| 自检 | **PASS=42 FAIL=0**（新增 9 条，其中 NEG 4 条） | `python3 scripts/send-rate.py --self-test` |
| 阴性控制（把三条判据一一改瞎：窗口/间隔/答复额度） | **FAIL=4** ⇒ 判据有判别力 | `/tmp/sr-mut2.py --self-test`（本次一次性注入，未入库） |
| 历史回放（44 个 series 事件，cap=2 / 7 天、只看目标列表） | **拦 9 个**，含 Marco 那次（12-02 `linux-sound`）与 12-07 `linux-bluetooth`、12-02 `linux-input` 一天 4 版 | 本报告 §3 |
| 广播列表若计入（同上） | **拦 36/44** ⇒ 会把整条上游线卡死，故排除 | 本报告 §3 |
| 待发 aw88461 followup（series 类）今日判定 | **rc=1**（`kernel.org` 当日已有 1 次 series） | §4 A |
| Marco 三封回信（reply 类）今日判定 | **rc=0**（不占额度，按地址计数 0/3） | §4 B |

## 1 Marco 的原话（口径来源）

`out/mail-20261210/aw88461-marco/mail-12052.eml:192-195`：

```
Finally, a general remark for the future: you sent 3 series in the span
of 2 days. Please don't do that. Sashiko is a useful tool, but you don't
*have* to immediately act on its feedback; please give actual humans time
to look into the code before resubmitting, unless something is seriously
broken.
```

## 2 为什么原有频率门没拦住（实测）

`versions/send-log.tsv` 里那次序列：

| UTC | 系列 | 命中的键 |
|---|---|---|
| 2026-11-30T15:28Z | `aw88461-20261201` | `family:aw88461`, `linux-sound@vger.kernel.org` |
| 2026-12-01T06:03Z | `aw88461-20261201-v3` | 同上 |
| 2026-12-02T00:31Z | `sm8250-widgets-20261202` | `linux-sound@vger.kernel.org` |

旧闸只有「**同一天** / 同域 / 同列表 / 同族 ≤1 次」+ UTC 日界 ⇒ 三次分别落在三天，全绿。
`--check` 回放见自检用例「旧规则（一天一次）对 12-02 第三个系列是绿的 = 事故原样复现」。

## 3 新判据（两层节奏 + 类别）

- **类别**（`event_kind()`，只看 series 名，台账不加列、66 行存量零迁移）：
  `reply` = `mail-*` / `reply-*` / `ping-*` / `*-reply`；其余 `series`。
- **窗口**（`--pace-cap 2 --pace-window-days 7`）：同一**目标子系统列表**滚动 7 天内 ≤2 次 `series` 投递。
- **间隔**（`--family-gap-days 2`）：同一**系列族**两版之间 ≥48 h。
- **答复不受上述两条限**，只按**具体地址** `--reply-cap 3` 封/天（Marco 三封信可以当天逐封回，第 4 封拦）。
- **广播列表不计**（`BROADCAST_LISTS`：`linux-kernel` / `devicetree` / `linux-arm-msm` / `dri-devel` / `linux-arm-kernel`）。
  依据（现算）：7 天窗口内 `linux-kernel` 21 次、`devicetree` 13 次、`linux-arm-msm` 9 次、`dri-devel` 7 次 —— 它们几乎是每封的 Cc；
  按它们计频等于把上游线全卡死（44 个 series 事件里 36 个会踩上）。个人地址同理不设 pace 键：
  DT 三位维护者（`robh@` / `conor+dt@` / `krzk+dt@`）7 天各收到 **12** 个不同子系统的 series，按人卡同样押死 DT 线。
  个人频率由既有「1 次/天/域」管。
- 绕过口不变且必须留审计：`--override-reason "<≥12 字>"` ⇒ `versions/send-log-overrides.tsv`。

窄列表 cap=2/7d 的历史拦截清单（9 条，均为应当被拦的形态）：

```
2026-11-26 m6-dsi-phy-v3-20261126        freedreno@lists.freedesktop.org  (2)
2026-12-02 sm8250-widgets-20261202       linux-sound@vger.kernel.org      (2)  ← Marco 那次
2026-12-02 nt36536-ts-20261201           linux-input@vger.kernel.org      (2)
2026-12-02 nt36536-ts-20261201           linux-input@vger.kernel.org      (3)
2026-12-02 nt36536-ts-20261201-v5-…      linux-input@vger.kernel.org      (4)
2026-12-03 novatek-nt36536-panel-v3-…    stable@vger.kernel.org           (2)
2026-12-07 wcn7861-bt-v4-20261206        linux-bluetooth@vger.kernel.org  (2)
2026-12-08 aw86927-v5-prep-20261207      linux-input@vger.kernel.org      (5)
2026-12-09 aw86927-v5-prep-20261207      linux-input@vger.kernel.org      (3)
```

## 4 现查读数（真台账、今日 UTC 2026-12-10）

**A. 待发 aw88461 followup（series）**

```
$ python3 scripts/send-rate.py --check --series aw88461-followup-20261210 \
    --to marco.giunta@outlook.it \
    --cc linux-sound@vger.kernel.org,broonie@kernel.org,alsa-devel@alsa-project.org --date 2026-12-10
❌ 拒发：1 个频率键在 2026-12-10 已用满（kernel.org）      rc=1
```

判读：今日拦它的不是新节奏层（`linux-sound` 窗口已空、`family:aw88461-followup` clear），而是旧的「同日同域」——
`kernel.org` 今天 01:14Z 已发过 `konrad-style-tuning-20261208`。⇒ 顺延到下一个 UTC 日即可，符合预期。

**B. Marco 三封回信（reply）**

```
$ python3 scripts/send-rate.py --check --series mail-20261210 \
    --to marco.giunta@outlook.it --cc linux-sound@vger.kernel.org --date 2026-12-10
  REPLY 类别=答复（不占人域/列表/系列族额度）：同一地址今日已 0 封，上限 3      rc=0
```

## 5 已知边界（诚实清单）

1. **族名靠 series 名剥后缀**：`aw88461-followup-20261210` 的族名是 `aw88461-followup`，与历史 `aw88461` **不同族**
   ⇒ 本集的「间隔」判据对它不生效（它本来是 v3 的增量而非新版）。要按人工口径判同族，用 `--series aw88461-…` 指对名字。
2. **Pace 只看目标列表**：只 Cc 广播列表、且没有目标子系统列表的投递，节奏层不生效（仍受「1 次/天/域」与族间隔）。
3. **答复额度按地址、不按域**：同一天给同一人 3 封允许，第 4 封拦；同一域的不同人可以各 3 封。
4. 台账无 `kind` 列（按 series 名现判），所以**命名要守约定**：回信/散件用 `mail-*`/`reply-*`/`*-reply`，否则会被当成新系列计入节奏。

## 6 复现

```sh
cd ~/y700-elden
python3 scripts/send-rate.py --self-test          # 42/0
python3 scripts/send-rate.py --stats --days 7     # 现查每键用量
bash -n scripts/send-preflight.sh && python3 -m py_compile scripts/send-rate.py
```
