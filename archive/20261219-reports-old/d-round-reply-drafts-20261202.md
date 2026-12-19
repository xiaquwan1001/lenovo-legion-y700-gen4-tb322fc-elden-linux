# D 轮四封 Linux 上游回信起草（不发）· 2026-12-02

> 契约：只起草，不发（`TASKS/UPSTREAM.md:101-112` 发信频率政策当前生效：Linux 上游暂停发信）。
> 四封原文均已用只读 IMAP 复读（`/tmp/d10d_body.py` = `select(readonly=True)` + `BODY.PEEK`，
> 复用 `scripts/mailctl.py`，未置 `\Seen`；UID 与 MID 见下表）。
> 产物：`out/mail-20261202/d-round/`（本目录为本轮独占）。**零外发、未 ssh 设备、未 commit、未改 SSOT。**

## 逐封

### 1. Srinivas Kandagatla（sm8250-widgets NAK）
- 原文：INBOX UID `1723412579`，`<7b3b306d-ca17-46db-8871-94df0c6a7509@oss.qualcomm.com>`，08:50:54Z。
- **对方问什么**：指出该 binding 所属 SoC 的 in-tree DT 均无 `widgets` 使用者 ⇒ NAK（"NAK from my side on this bindings change, Unless there is usecase that needs this property"）。
- **我们回什么**：认收 NAK 并撤件；给审计证据（`grep -rln 'widgets' arch/arm64/boot/dts/qcom/*.dts` = 仅 5 个 msm8916 板，全在 `qcom,apq8016-sbc-sndcard` 下——已在 `build/elden-tree` 实测复核）；说明原用途（未上游的 sm8750-sndcard 板 DTS + `qcom,sm8250.yaml:157 additionalProperties: false` 导致 dtbs_check 不过）；承诺 binding 变更随带使用者的板级系列走；并问「未来真有使用者时，可接受形态是随使用者系列改 qcom,sm8250.yaml，还是只放板级 binding」。
- **还欠什么证据**：sm8750 板 DTS 未上游，无法引用路径——信里已如实写 "That DT is not upstream"。

### 2. Mark Brown（同线程，subject 风格）
- 原文：UID `1723412582`，`<e20ec8f8-e33a-44f2-beb2-e1198907da8a@sirena.org.uk>`，10:28:13Z。
- **对方问什么**：只要 subject 反映子系统风格；明说 "There's no need to resubmit to fix this alone."
- **我们回什么**：认收，指出正确形态 = `ASoC: dt-bindings: qcom,sm8250: …`，引用 lore 可见同款 subject（`[PATCH v4 1/5] ASoC: dt-bindings: qcom,sm8250: add Shikra sound card compatibles`，2026-11-30T21:31:12Z，lore-query 实查）；说明不单独重发、补丁随 Srini NAK 一并撤回。
- **还欠什么证据**：无（全部一句一据）。

### 3. Krzysztof Kozlowski（nt36536-ts v5 1/7）
- 原文：UID `1723412661`，`<f85b712f-fd3d-4637-9734-459cc23a020f@kernel.org>`，11:15:26Z。
- **对方问什么**：批评一天五版；宣布把我们的补丁从 DT Patchwork 撤下。
- **我们回什么**：认收节奏（列 Sent Items 时间戳 v3 03:40Z / v4 06:14Z / v5 09:10Z）；承诺不再快速重发、无 v6 排队、新版只带实质变更；DT 侧处置 = 两枚 dt-bindings（4/7、6/7，见 `patches/upstream/nt36536-ts-20261201-v5-20261202/`）不再单独投 DT Patchwork（patchwork dt 侧 series 1229165 已无 `new`，D10 §③）；下次发版前先做本地验证（板上真屏 probe/寄存器/evtest + `dt_binding_check`/`dtbs_check`）并在 cover 报告，**不承诺时间表**。
- **还欠什么证据**：板上 evtest 实测尚未做（这正是信里承诺的验证）；patchwork 状态是快照，发送前需复核。

### 4. Mathieu Poirier（coresight 订阅 / 6 封 hold）
- 原文：UID `1723412666`，`<CANLsYkwi6h_45GBG23q0ALygoSZLQnymY2FV-QsQxz75mwQCeg@mail.gmail.com>`，14:11:48Z。
- **对方问什么**：说不需要 moderator 官方放行（"I don't think you need official moderator acceptance"）。
- **我们回什么**：感谢 + 确认口径（今后按普通 nonmember 直接投、期待无审核进入归档）；给出反例数据（27 Nov 六封仍不在归档，archive 搜索本地址只命中 James Clark 引用我们的那封 = 1 message，D10 §⑥）并请他若确有列表侧限制则指出。
- **还欠什么证据**：hold 的 Mailman 侧直接状态不可读（列表页要登录）；「仍被 hold」是归档缺席的反向证据，信里措辞已按「data point / 请指出」弱化。

## 发 / 不发建议表（默认全部不发）

| 草案 | 类型 | 建议 | 理由 |
|---|---|---|---|
| 1-srinivas-kandagatla.txt | 认收 + 撤件声明 + 征求形态 | **建议破例发**（认收类） | NAK 挂在线程上不回 = 线程悬置；内容纯认收，无新争议点 |
| 2-mark-brown.txt | 认收（subject 风格） | 建议破例发（认收类）；或并入 #1 作一句 | 他明说不用为这个单独重发；单发价值低，若随 #1 的 Cc 覆盖到他可不单发 |
| 3-krzysztof-kozlowski.txt | 认收 + 处置声明 | **建议破例发**（认收类） | 他宣布撤件并要求放慢，需要一句确认边界，否则 DT 侧处置意图不明 |
| 4-mathieu-poirier.txt | 感谢 + 定口径 | 不发或缓发 | 无未决问题卡我方；若 coresight 后续投递再遇 hold 再发不迟 |

破例也须经用户外发批准流程（`scripts/send-approval.sh`），本报告只是建议。

## msg-style-check.py 读数（`scripts/msg-style-check.py <file>`，rc=0 绿 / 1 红）

| 草案 | 读数 | 判定 |
|---|---|---|
| 1 | 正文 21 行（>20）/ 最长 74 列 / 4 段（>3） | RED |
| 2 | 正文 10 行 / 71 列 / 3 段 | GREEN (rc=0) |
| 3 | 正文 20 行 / 70 列 / 5 段（>3） | RED |
| 4 | 正文 22 行（>20）/ 69 列 / 5 段（>3） | RED |

说明：该工具门禁口径是**内核补丁 commit message**（≤20 正文行、≤3 段、subject 形态），对回信类文本偏严；本任务自身的硬限（正文 ≤30 非空行、≤75 列、首行 AI 披露）四封全部满足（正文非空行 18/7/16/17，逐封 `awk` 实测无 >75 列行）。RED 项均为补丁门禁的 20 行/3 段上限，非任务判红项，且均为「认收类」短回信的固有形态。

## 复核命令

```sh
python3 /tmp/d10d_body.py INBOX 1723412579 1723412582 1723412661 1723412666   # 四封原文只读复读
python3 scripts/msg-style-check.py out/mail-20261202/d-round/*.txt            # 读数见上表
```
