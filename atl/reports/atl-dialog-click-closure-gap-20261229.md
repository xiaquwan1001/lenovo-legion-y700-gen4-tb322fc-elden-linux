# ATL !379 / !383：真机测试补报核查（2026-12-29）

**后续实测**：[2027-01-02 同件独立计数](atl-dialog-dismiss-device-20270102.md)已区分两种回调，两个按钮均有重复关闭通知。下述边界仅指 12 月的 JsResult 证据，旧草案不能当最新结论外发。

截至 [12-28 快照](atl-upstream-check-20261228.md)，两条 MR 都未包含 [12-26 真机测试](atl-dialog-click-closure-20261226.md)的新增结果。本次只对照本地文件、[12-27 回执](../open-mrs-rework-20261226/SENT-20261227.md)与已有快照，未重新访问 GitLab、上机或外发。

## 0. 数字结论（先说结论）

| 问题 | 结论 | 关键依据 |
|---|---|---|
| `!379`：按钮选择是否影响 JS 回值？ | **有真机行为证据，未补报** | AT-SPI 激活 OK 后 13 s 再次弹窗，Cancel 后 40 s 未再弹窗；均未超时。分别支持 JS `confirm()` 返回 `true` 和 `false`，不是直接打印的回值。 |
| `!383`：关闭弹窗是否触发 listener？ | **无按钮关窗有行为证据，未补报；点击后仍未证实** | AT-SPI `window.close` 后仅一次 dismiss，40 s 内未触发 30 s 超时。该路径只有 listener 能处理 `JsResult`。点击按钮后则无法区分，旧描述对此的保留仍然准确。 |
| 如何补报？ | **2 处更新，不新开 MR** | [增量草案](../api-impl/drafts/atl-dialog-click-closure-20261229/MR-UPDATE-DRAFT.md)按 MR 各选描述或短评论，保留 Draft。`!379` 唯一评论只问设计，`!383` 无评论。 |
| 外发动作 / staged 文件 | **0 / 0** | 未运行 git add；仅新建未跟踪文件 |
| `#131` / r139 状态 | **维持等维护者；不并入本草案** | `#131` opened / 0 评论；r139 备料未外发；两枚 APK（`spic-v1.4.0`、`Moonlight.V+.12.14.18`）仍 `missing`/未证实，strict 仅 11/14 实测、12/16 未证实（**不得声称全过**） |

**时间顺序**：12-27 发布的是 12-26 中午的改稿，没有纳入当天下午的 D4 结果。`!379` 需要更新点击验证结论；`!383` 只需补充独立的关窗证据，不能删除点击后的限制。

## 1. 逐字对比（本地草案 / 回执 / 闭环报告 / 线上快照）

### 1.1 时间线（mtime 与回执自证，均为本地事实）

| 时间 | 事件 | 依据 |
|---|---|---|
| 2026-12-26 12:24:08 +0800 | `mr383/MR-DESCRIPTION.reworked.md` 落盘（1198 B，含尾换行） | 文件 mtime；内容 |
| 2026-12-26 12:24:59 +0800 | `mr379/MR-DESCRIPTION.reworked.md` 落盘（1195 B） | 文件 mtime；内容 |
| 2026-12-26 15:50–16:17 +0800 | D4 真机四臂 + 恢复 stock + 闭环报告落盘（设备运行 UTC 08:09–08:14 = 本地 16:09–16:14） | `atl/reports/atl-dialog-click-closure-20261226.md`；`device/reports/artifacts/atl-dialog-click-closure-20261226/*`（mtime 16:08–16:14）；报告 mtime 16:17 |
| 2026-12-27 07:07:26Z（15:07 +0800） | `SENT-20261227.md`：`!383` 描述 PUT；回读 len 1197（去尾换行与本地 1198 B 逐字节相等） | `SENT-20261227.md`；线上快照 `updated_at=2026-12-27T07:07:26.227Z` |
| 2026-12-27 07:09:43Z（15:09 +0800） | `SENT-20261227.md`：`!379` 描述 PUT（len 1195，与本地逐字节相等）+ note `4581183302` | `SENT-20261227.md`；线上快照 `updated_at=2026-12-27T07:09:43.600Z` |
| 2026-12-27 07:40–08:10 UTC | SENT postscript 只读复核：`!379`/`!383` 描述与本地改稿去尾换行后逐字节一致 | `SENT-20261227.md` |
| 2026-12-28 19:39–19:42 +0800 | `atl-upstream-check-20261228.md`：描述 8/8 无漂移；`!379` notes=1、`!383` notes=0；最后动态均为 12-27 我方改描述/note，无新维护者回复 | 该报告 §2；快照 json |

⇒ **顺序事实**：闭环证据（12-26 16:09–16:17）**早于**外发（12-27 15:07–15:10）约 23 小时；
但推上去的描述文本来自 12-26 12:24 的旧稿，未回填闭环，**不是「时间上来不及」而是漏更新**。

### 1.2 逐字（线上快照 vs 本地改稿 vs 闭环报告）

- [`!383` 快照](artifacts/atl-upstream-check-20261228/mr-383.json)（1197 B，12-27 07:07:26Z 后未变）Verification 末句：
  > `Listener callback on click is not verified on device.`

  与[本地 !383 改稿](../open-mrs-rework-20261226/mr383/MR-DESCRIPTION.reworked.md)第 7 行一致（全文去尾换行后字节相等）。这句只说点击，不涉及无按钮关窗。
- [`!379` 快照](artifacts/atl-upstream-check-20261228/mr-379.json)（1195 B，12-27 07:09:43Z 后未变）Verification 句：
  > `With !383 applied, arm64 headless runs reach Dialog.show/Dialog.onCreate without abort, then time out unclicked; !383 now has arm64 device evidence for it, but click-to-JS-reply is NOT verified on device.`

  与[本地 !379 改稿](../open-mrs-rework-20261226/mr379/MR-DESCRIPTION.reworked.md)第 9 行一致（全文字节相等）。
- 对照[真机报告](atl-dialog-click-closure-20261226.md) §0、§2.4、§4：两条按钮路径支持 JS 回值判断；唯有无按钮关窗路径能单独判断 listener 的作用。
- 既有回执的评论内容（`SENT-20261227.md`：`!379` note `4581183302`）按 `OUTBOUND-COMMANDS.md` §6 为
  「Updated the description: before this leaves draft I would like your call on the nested GMainLoop wait (same pattern as the closed !377) and on the 30 s timeout.」——
  **只问设计，没有任何点击/闭环读数**；`!383` **0 评论**（12-28 快照）。

### 1.3 判定：已报 / 未报 / 待人工

| 项 | 状态 | 说明 |
|---|---|---|
| `!383` arm64 真机 dialog-path PASS（同 +5/-0 jar `0312a976…`，0 异常，dex 仅 builder 13→6 code units） | **已报** | 线上 `!383` 描述 12-27 已含 |
| `!379` 撞 `!383` 缺失 `setOnDismissListener` 后 abort；带 `!383` 后无 abort 到 `Dialog.show/onCreate`、但 headless 无输入超时未点 | **已报** | 线上 `!379` 描述 12-27 已含 |
| `!379` 嵌套 `GMainLoop` / 30 s 设计问题与 `!377` 教训、与 `!383` 互链、`6 files +306/-1`/构建/格式 | **已报** | 线上 `!379` 描述 + note `4581183302` |
| `!379`：OK 后重开、Cancel 后未重开，均未超时，支持 JS `confirm()` 分别返回 `true` / `false` | **未报** | 描述仍写 `click-to-JS-reply is NOT verified on device` |
| `!383`：无按钮 `window.close` 后 40 s 无超时，支持 listener 处理了 `JsResult` | **未报** | 描述没有关窗结果；按钮点击后是否调用 listener 仍未证实 |
| D4 其他细节：`probe` 只读；其余三臂 `DoAction(0) -> true`、`dismissing=2/1`；四臂 `NoSuchMethodError/JNI DETECTED ERROR/Fatal signal/SIGABRT/SIGSEGV=0`、`jar_sha_at_run=0312a976…`、恢复 stock `f5f765df…` | **未报** | 仅在本仓报告/证据目录 |
| 主机 x86 XTEST 判据签名对照（`ok`/`cancel` 与真机同签名） | **未报**（且非必须外报） | 仅作签名标定，**不是** arm64 真机证据；草案未把它写成真机读数 |
| 是否更新描述 / 发短评论 / 何时选哪种；`!383` 是否转 ready；`!379` 维持 Draft 等维护者 | **待人工** | 见 §5；本轮未执行任何外发 |
| `#131` / r139 备料 | **待维护者（非本 lane 改动）** | 见 §4；不并入本草案 |

## 2. 逐项证据（未报项的原始读数）

均出自[真机报告](atl-dialog-click-closure-20261226.md)（下文 §号指该报告）及[原始证据目录](../../device/reports/artifacts/atl-dialog-click-closure-20261226/)：

| 臂/项 | 读数（真机 arm64，TB322FC/elden，Linux 槽 `_b`，headless weston + AT-SPI `DoAction`） | 证据指针 |
|---|---|---|
| `probe` | `a11y_list_rc=0`（41 节点）、`a11y_actions_rc=0`（14 节点）；`button OK`/`button Cancel` actions=`Click`；`showing=1 dismissing=0 timed_out=0` | 报告 §2.3；`transcript-probe.txt`；`device-runs/atl-run-probe/` |
| `ok`（!379 真支） | `DoAction(0) -> true` → `dismissing the Dialog`=2 → +13 s 第二次 `making an AlertDialog$Builder`/`showing the Dialog` ⇒ 支持 JS `confirm()` 返回 `true` 后触发 `location.reload()`；`showing=2 making=2 dismissing=2 timed_out=0` | 报告 §0/§2.3；`transcript-ok.txt`；`device-runs/atl-run-ok/` |
| `cancel`（!379 假支） | `DoAction(0) -> true` → `dismissing`=2 → 无第二次弹窗（等满 40 s）；`showing=1 timed_out=0` ⇒ 支持 JS `confirm()` 返回 `false`，非超时 | 报告 §0/§2.3；`transcript-cancel.txt`；`device-runs/atl-run-cancel/` |
| `close`（!383 listener） | `DoAction(0) -> true`（`window.close`）→ `dismissing`=1 → 等满 40 s 无 `timed out waiting for the JsResult`（距 `showing` 45 s > 30 s 超时窗）⇒ 唯一能解 `JsResult` 的代码路径就是 `Builder.setOnDismissListener` 装的 listener（`MyWebChromeClient.onJsConfirm` L63-68） | 报告 §0/§2.3/§2.4；`transcript-close.txt`；`device-runs/atl-run-close/` |
| 异常计数（四臂） | `NoSuchMethodError=0`、`JNI DETECTED ERROR=0`、`Fatal signal=0`、`SIGABRT=0`、`SIGSEGV=0` | 报告 §0/§2.3 |
| 上机件/收尾 | rework jar `0312a9769f2e5406fb001e441776d195d999152e3a5201a98b27d746fc8ea503`；收尾恢复 stock `f5f765df9c46a773ca70b9cdc6253c6f2540b6b0724ab040d45bc965b6ad8057`（`restore_sha_ok=yes`）；`weston_n=0 atl_n=0 wl_n=0`；本批 `/tmp` 无残留 | 报告 §0/§3；`transcript-restore.txt` |
| 主机 x86 对照（非真机） | `ok` 臂 `dismissing`=2 + 第二次弹窗 +16 s；`cancel` 臂 `dismissing`=2 无第二次弹窗；与真机签名一致 | 报告 §0/§1；`x86-host/{snap,ok,cancel}/` |

## 3. 不确定性与必须保留的边界（不得写过头）

1. **点击后是否调用 listener 仍未证实**：`JsResult` 仅接受首次应答。OK 的 `onClick` 已先确认，Cancel 的结果又与 listener 相同，无法区分后续是否回调。
2. **`window.close` 不是物理手势**：它是 AT-SPI 的窗口关闭动作，命中 ATL `Dialog` 的 `close-request` 处理器。没有按钮参与，按该应用的代码只有 listener 能应答。依据是一次 dismiss 后 40 s 无超时，不是回调时间戳。
3. **无逐调用点 println 级读数**：本轮未打 instrumented probe jar（计划 §4.4），证据是行为判据；不要把「listener 被回调」写成「逐调用点日志已证」。
4. **`!383` 的 `mDismissListener` 字段赋值**只能按代码路径 + 无异常到达 `Dialog.show()` 推断；dex 等价性沿用 12-26 报告（同一 jar sha，未重测）。
5. **QEMU 无该面目标**：主机侧用 x86 同源前缀 + XTEST 做判据签名/落点标定，不是 arm64 设备输入通道；`!383`/`!379` 结论不依赖主机 x86 读数。
6. **AT-SPI 注入口径**：设备侧走 `/tmp` 侧裁剪脚本（`atspi-probe.py` 同协议、无 phosh 白名单），未放宽仓内 `--apply` 白名单；对第三方 app 常态化 a11y 动作仍无决定。
7. **本轮核查边界**：未重新上机、未重新调 GitLab API；线上状态依据 `SENT-20261227.md` 回执 + 2026-12-28 只读快照（该快照自证与本地改稿逐字节一致、无漂移）。若 12-28 之后有人改过描述/评论，需投前只读现查复核。
8. **U7 字符线**：四份候选均在 1200 字符和 30 行以内，实算见 §6。**未重跑 `upstream-gate`**，12-26 的旧回执不可复用。
9. **受众/口径待人工**：是否改描述还是只发短评论、是否逐字改写（AI 起草）、是否/何时把 `!383` 转 ready，均未决；`!379` 仍等维护者对嵌套 `GMainLoop` 的答复。

## 4. `#131` / r139 状态（相邻 lane，未改、未并入本草案）

- `#131`（`RESOURCES_SDK_INT` 是否取 targetSdkVersion）：`opened / 0 评论 / updated_at=2026-12-20T10:50:08.124Z`（`atl/reports/atl-upstream-check-20261228.md` §3）⇒ 维护者方向**未证实**，备料按维护者状态处理（继续等、不投、不催问）。
- r139 guarded 备料目录 `atl/api-impl/drafts/atl-upstream-20261228-r139-sdk-guard/`：**未外发**；本轮未改其中任何文件。
- r139 语料：两枚 APK（`spic-v1.4.0`、`Moonlight.V+.12.14.18`）仍**不可取回 / `missing`**（`atl/reports/atl-r139-close-20261228.md` §1）；矩阵 16 行 = 14 实测 + 2 `missing`，strict **11/14** 实测、**12/16 未证实** ⇒ **绝不能声称全过**；本报告的点击闭环结论只涉 `!379`/`!383`，与 r139 语料矩阵无关。

## 5. 增量草案与人工门（未执行）

[!383 / !379 增量草案](../api-impl/drafts/atl-dialog-click-closure-20261229/MR-UPDATE-DRAFT.md)

- 每条 MR 优先替换描述，或只发一条备选短评论，不能两处重复。保留 Draft，不新开 MR，不另发 `!379` 的设计追问。
- 四份候选均含 `Assisted-by: pi coding agent (LLM)`，未代签；原署名及 DCO 由本人复核。
- 待人工/门禁：作者人工逐字复核/改写（Mis012 12-18 口径 + AGENTS.md 上游发信①）；用户二次核对（`send-gate.sh`）；重跑 `upstream-gate` 刷新 TTL/dedup/probe/flood；投前只读现查 master pin 与 MR 现态；若改描述则 PUT 后回读校验（长度/draft/逐字节）。
- **本轮零外发**：未调用任何 push/PUT/POST/resolve/ready/邮件通道；未动设备；未 `git add`/`commit`；未删除任何既有证据。

## 6. 核查命令与结果（只读）

| 命令（摘要） | 结果 |
|---|---|
| 读取 `AGENTS.md`、`atl/reports/atl-dialog-click-closure-20261226.md`、`atl/open-mrs-rework-20261226/{SENT-20261227.md,OUTBOUND-COMMANDS.md,atl-open-mrs-rework-20261226.md}`、`mr379/mr383/{README.md,MR-DESCRIPTION.reworked.md}` | 完成；定位「NOT/not verified」句与 12-27 PUT/note 回执 |
| `ls -la --time-style=full-iso` 对比 4 个文件 mtime | 确认闭环（12-26 16:17）晚于描述改稿（12-26 12:24）、早于外发（12-27 07:07–07:10Z） |
| 读取 `atl/reports/artifacts/atl-upstream-check-20261228/mr-{379,383}.json`（用 python 提取 description/updated_at） | `!379` 1195 字符 @ 2026-12-27T07:09:43Z；`!383` 1197 字符 @ 2026-12-27T07:07:26Z；仍含「未证实」句 |
| `grep -l 'dismissing the Dialog' device/reports/artifacts/atl-dialog-click-closure-20261226/transcript-*.txt` | 命中 `transcript-{probe,ok,cancel,close}.txt`（证据在位） |
| 读取 `atl/reports/{atl-r139-close-20261228.md,atl-upstream-check-20261228.md}`、两份 r139/r138 备料 README/草案 | 确认 `#131` 0 评论、两枚 APK `missing`、r139 未外发、strict 11/14（12/16 未证实） |
| Python 提取四个 `text` 块（去掉末尾 LF，保留块内空行） | 描述：`!383` 733 字符 / 5 行，`!379` 848 字符 / 7 行；备选评论：`!383` 336 字符 / 3 行，`!379` 349 字符 / 3 行。均为 ASCII。 |
