# 内核原线程回信与限频对照 · 2027-01-01 UTC

**普通回信每版只需 1 次明确确认。3 个样本分别走两条离线分支：普通讨论各 20 PASS，须本人报送各由 U15 拒绝。隔离回放不写生产账。[实际投递](#实际投递) 3/3 封（代发 2 封、本人 1 封），列表副本回读 12/12。** 生产日限不变。最近 6 组系列有 15 对，只把每对放在同一天时，旧规则拦 15 对，候选拦 10 对。不能由此推算实际能多投 5 组。

## 普通回信一次确认

08:55 UTC 复验时，3 份整信各 19 PASS、1 WARN、0 FAIL、0 SKIP。问题不在投递意愿，而是流程另要一份逐字审阅声明。原来 [U15](../cpg/cpg/upstream_gate.py#L987) 只检查审阅人名字是否非空，严格模式把 WARN 当成失败；当时三封均未进入生产审批、排期或 SMTP。这不是邮箱拒收或生产日限。

- 机检与人的决定各管一件事。备稿方在现有通道证据中标明父信 MID 和任务性质。U15 对普通讨论只验分流，不要求 `--reviewed-by`，也不记录虚构的复核。分流不是语义识别，须按任务来源判定；须本人报送、无法判明、线程不符、涉及签署均不能走普通回信。补丁和其他平台的规则不变。
- [确认单](../scripts/send/approval.sh#L379)在机检后只展示一份含全体收件人的整信，不再套用补丁清单。本人明确同意该版即满足唯一的人工决定，一句话可涵盖指明的多件。已同意的同版按原展示指纹和来源登记，不能从当前文件倒推。Agent 不因交接、日期变化、限频或回执过期再次要求表态。
- 确认与时窗分离。首次展示前和执行前检查频率；展示后即使窗口已满也可记下同意，不能提前投递。旧回执不含分流信息须刷新；未登记同版批准时即使机检全绿也不能投递。投递结果不明仍须先核账。

## 原线程讨论与补丁

[内核投稿规则](https://github.com/torvalds/linux/blob/8e6c3adc3a617e5bc13163945af4cbece30ee0f3/Documentation/process/submitting-patches.rst#L404)针对补丁签署。[AI 助手规范](https://github.com/torvalds/linux/blob/8e6c3adc3a617e5bc13163945af4cbece30ee0f3/Documentation/process/coding-assistants.rst#L34)禁止助手添加 Signed-off-by；[找错与修复流程](https://github.com/torvalds/linux/blob/8e6c3adc3a617e5bc13163945af4cbece30ee0f3/Documentation/process/coding-assistants.rst#L75)下的报送留给本人。投递同意只授权对应内容和收件人，不自动产生 DCO、逐字复核声明或审阅人。操作见[邮件流程](../../../upstream/etiquette/upstream-mail-ustc/SKILL.md#1-内核原线程回信)。

- [U10](../cpg/cpg/upstream_gate.py#L824) 仅对无补丁、无附件且与原信 MID、引用链、主题和逐行引文相符的单段纯文本讨论判 DCO 不适用。原信可以是补丁，标题可以有 Re: [PATCH]。只有正文、格式不明、未引用的补丁或疑似代码均拒绝；显式要求 DCO 时不免。文本规则不能证明语义，误报要对照原信复核，不加绕过开关。系列按每枚补丁正文核签署存在，文件名包含 recover 或 0000 不再等同封面；实名和签署来源仍由人核对。
- [U21](../cpg/cpg/upstream_gate.py#L1133) 只在验证信头后对正文查裸 SHA、日志和本机路径。U13 仍将整封信和原信交给[文风后端](../scripts/mail-style-audit.py)，包含 [R7–R10](../scripts/msg-style-check.py)。[U22](../cpg/cpg/upstream_gate.py#L1168) 绑定整封原始字节而非正文摘录；[执行器](../scripts/mail-schedule-run.sh#L69)只认当日 UTC、最长 4 小时、严格且所需规则全部 PASS 的回执。回执是本地检查记录，不是签名或上游送达证据。
- [申请与确认](../scripts/send/approval.sh#L379)绑定整信和 SEND.conf，申请单独立命名。核对展示版完整指纹及确认来源，不从当前工作件倒填。重复申请保留同路径同版批准；改主题、正文、收件人或配置须重新核对。执行器锁住批准状态，用同一份快照查指纹、To/Cc、订阅、黑名单、频率及回执。无唯一有效 Message-ID 时保留 inflight，按[核账纪律](mail-schedule-recovery-20261229.md#定时器防误投与复验)处理。

09:18 UTC 隔离回放：对照展示版逐件核实原信、整信和配置摘要，To+Cc 为 9/11/18，沿用当时查重与通道资料，不代表最新线程状态。在临时 Git 根和 HOME 对每件分别注入两种分流作为正反对照。普通讨论不填审阅人，严格回执各 20 PASS，确认单逐行包含整信，指纹与展示版一致，临时账只到 pending；须本人报送分支即使传测试审阅人也各 1 FAIL（U15）。这是分支测试，不判定个案来源或授权，不生成生产回执。生产三账字节不变；未投原稿和私人记录不入公开仓。另对[已投系列](../../general/drafts/pstore-ram-initrd-overlap-v2-20261226/README.md)只读检查：U10、U23 通过，K2 仍有叙述项提醒，不当作全绿。

## 实际投递

**09:35 UTC 代发 2 封暂缓合入通知，09:37 在原 cover 下核实 7/7 份列表原文。** 两封分别针对已有的 [ramoops 预留失败评审](https://lore.kernel.org/all/sashiko-outbox-292225@kernel.org/)和 [HS mux 交接评审](https://lore.kernel.org/all/sashiko-outbox-291133@kernel.org/)，说明原测试的边界，请维护者不要合入我方旧版。没有回复机器人、重发补丁或添加签署。请求暂缓不等于维护者已作决定。

- 这两封投前查三箱、近 5 天 Sent Items 20 封、三账和完整线程，未见我方同题回信。按展示版逐字节比对整信及配置，收件集合与原信相同。首次检查有两件 U1 组件名过泛，仅把检查参数精确到文件名或函数名；没有改信。09:34:40 两封严格检查各 20 PASS，依原指纹[登记](../versions/send-approvals.tsv#L44-L45) 07:58 的同版同意后[排期](../versions/send-schedule.tsv#L9-L10)，预演两封，再运行一次正式投递。
- [发送日志摘录与正文摘要](artifacts/mail-replies-20270101/delivery.json)和[实发账](../versions/send-log.tsv#L105-L106)各有两个唯一 MID。生产与影子限频均放行；共用地址当日回复计数 0 → 1 → 2。Sent Items 两封的信头、收件人和正文与批准件相符。首次查 lore 有 404，只重查归档。09:37 按各列表 raw 的 List-ID、MID、父信、引用链、折行还原后的主题、To/Cc 和正文复核，正文统一 LF 并只归一化末尾换行。两条完整线程各只增加本次 MID：[pstore 5 → 6](../../general/drafts/pstore-ram-initrd-overlap-v2-20261226/SENT.md)、[USB 7 → 8](../../dwc3/usb/drafts/dwc3-v19-20261229/SENT.md)。投后预演均跳过，无遗留 inflight。

**10:11 UTC 本人回复 [AW99706 v2 3/6](https://lore.kernel.org/dri-devel/20270101101134.2728054-1-xiaqinghuan@mail.ustc.edu.cn/)，10:14 核实 5/5 份列表原文。** 查到对方系列前，我方已在 [B1](../../display/drafts/aw99706-probe-b1-20261231/README.md) 中尝试保留读错误。[四版主机验证](../../mainline-next/display-input/reports/aw99706-probe-decision-20261231.md)显示，v2 仍把读失败当作 ID 不匹配。回信向作者报告这一旧行为，询问能否保留负 errno 并沿用 v2 的清理出口，按[本人报送规则](https://github.com/torvalds/linux/blob/8e6c3adc3a617e5bc13163945af4cbece30ee0f3/Documentation/process/coding-assistants.rst#L75)归入 `reporter-only`。投前检查 19 PASS，U15 拒绝代发，未进入代发审批或排期。

本人用 `git send-email` 投递后，按真实 MID 和发件副本补记 [1 条 manual-reply](../versions/send-log.tsv#L107)。[归档核对](../../mainline-next/display-input/drafts/reply-aw99706-v2-id-20270101/SENT.md)：全线程 24 → 25，两个 Patchwork 项目收录同一 MID。三封信均进入 LKML，当日该地址回复计数为 3/3。

## 限频对照

[观察窗口](../versions/send-shadow.json)为 2027-01-01 09:00 至 01-08 09:00 UTC（左闭右开）。[系列入口](../scripts/send/gate.sh)和[排期回信](../scripts/mail-schedule-run.sh)显式提供事件类型；[生产判定](../scripts/send/rate.py)先算，影子仅向 stderr 输出 SHADOW，由既有检查回执或排期日志保存。缺数据或解析异常不替代生产判断，异日预演不作同日比较。没有新流量时没有新样本；窗口结束不自动启用新限额。

[候选判据](../scripts/send/rate_shadow.py)：系列合计最多 2 组/UTC 日，个人邮箱（含已核别名）1 组/日，广播列表 2 组/日，目标列表仍 1 组/日且滚动 7 天最多 2 组；同族两版至少 48 小时。无对应上版 MID 的新评审时默认至少等 7 天，催询另按原族冷却 7 天，技术回复按每个实际地址 3 封/UTC 日。待检件只接受候选配置中有证据的 review_of，历史行按 UTC、系列及证据补注；来源不明的手工件记 unknown，不能靠目录名变成技术回复。别名覆盖不完整，不推定同域是同一个人。

- 截至 01-01 07:26，按[实发账](../versions/send-log.tsv)逐条回放近 168 小时：6 组系列、2 次回复，共 20 封；按真实时序两套规则均未拦。去掉新评审证据的阴控会拦 3 组。单独比较日键时，所有系列共用 kernel.org、LKML、arm-msm；5 对无共同个人、目标列表或族，均为 pstore 分别配其余 5 组。保留历史事件，不把反事实当实发。
- 12-25 05:11:31、05:15:23 的两条 manual 分别是 [pstore 催询](../../general/drafts/pstore-ram-initrd-overlap-rebase-20261224/README.md#L3)与 [battmgr 催询](../../power/drafts/battmgr-sdp-20261129-v17-rebase-20261224/README.md#L3)。旧规则按两个系列计、重放会拦第二条；影子按两个不同原族的 ping 计，均超过 7 天。账外原系列只供冷却时钟，不补造实发事件。

## 离线复验

在仓根执行，不用真实发送器、账户或排期。首次 `cpg upstream selftest` 为 55/56：旧补丁正例缺通道、频率等证据，legacy 返回 0 而 cpg 对 SKIP 返回 77。补足夹具而非更改退出码，两入口各 56/56。接线、登记各 4/4；对拍 9 例含非本仓跳过 3、未登记差异 0；总自测另跳过未收录的 npm。审批与草稿各 11/11，生产频率 47/47，排期 23/23，影子 6/6。排期覆盖先机检后展示、同版一次确认、缺来源或改件拒发、过期或限频后沿用批准、本人报送分流。回信测试使用临时 Git 根、临时 HOME 和替身发送器，不是端到端外发。

[补丁发送自测](../scripts/send/selftest.sh#L127)首次 20 PASS、2 FAIL，在改动前的树也复现。第 4、5、6 例在不同临时 Git 根共用审批表，同名同版且相对路径相同。第 5、6 例重复申请保留了前一例的批准，后续再批失败。每个测试根改用各自的审批表后 20/20；只在本机回环地址接收 3 封虚构样本，生产审批与实发账摘要不变。

```sh
S=kernel/upstream/scripts
C=kernel/upstream/cpg/bin/cpg
python3 "$S/mail-schedule-test.py"
bash "$S/send/approval.sh" --selftest
( export GIT_CONFIG_NOSYSTEM=1; d=$(mktemp -d) || exit; trap 'rm -rf -- "$d"' EXIT; export HOME="$d"
  git config --global user.name Fixture && git config --global user.email fixture@example.org &&
  bash "$S/send-gate.sh" selftest )
python3 "$S/mail-draft-check.py" --self-test
python3 "$S/mail-sub-check.py" --selftest
python3 "$S/send/rate.py" --self-test
python3 "$S/tests/test-rate-shadow.py"
python3 "$S/send/rate_shadow.py" --as-of 2027-01-01T07:26:00Z
python3 "$S/send/rate_shadow.py" --as-of 2026-12-25T06:00:00Z
"$C" selftest && "$C" upstream selftest
"$C" wiring audit --project y700 --root "$PWD" && "$C" gates audit
"$C" differential
```
