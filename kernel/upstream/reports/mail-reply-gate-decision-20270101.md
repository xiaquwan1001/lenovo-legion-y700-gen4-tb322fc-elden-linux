# 内核原线程回信与限频对照 · 2027-01-01 UTC

**3/3 个原线程样本不再误要求补丁签署。严格检查各 19 PASS、1 WARN、0 FAIL、0 SKIP，返回 1；本轮实发 0。** 生产日限不变。最近 6 组系列有 15 对，只把每对放在同一天时，旧规则拦 15 对，候选拦 10 对。不能由此推算实际能多投 5 组。

## 原线程讨论与补丁

[内核投稿规则](https://github.com/torvalds/linux/blob/8e6c3adc3a617e5bc13163945af4cbece30ee0f3/Documentation/process/submitting-patches.rst#L404)针对补丁签署。[AI 助手规范](https://github.com/torvalds/linux/blob/8e6c3adc3a617e5bc13163945af4cbece30ee0f3/Documentation/process/coding-assistants.rst#L34)禁止助手添加 Signed-off-by；[找错与修复流程](https://github.com/torvalds/linux/blob/8e6c3adc3a617e5bc13163945af4cbece30ee0f3/Documentation/process/coding-assistants.rst#L75)下的报送留给本人。投递同意只授权对应内容和收件人，不自动产生 DCO、逐字复核声明或审阅人。操作见[邮件流程](../../../upstream/etiquette/upstream-mail-ustc/SKILL.md#1-内核原线程回信)。

- [U10](../cpg/cpg/upstream_gate.py#L823) 仅对无补丁、无附件且与原信 MID、引用链、主题和逐行引文相符的单段纯文本讨论判 DCO 不适用。原信可以是补丁，标题可以有 Re: [PATCH]。只有正文、格式不明、未引用的补丁或疑似代码均拒绝；显式要求 DCO 时不免。文本规则不能证明语义，误报要对照原信复核，不加绕过开关。系列按每枚补丁正文核签署存在，文件名包含 recover 或 0000 不再等同封面；实名和签署来源仍由人核对。
- [U21](../cpg/cpg/upstream_gate.py#L1116) 只在验证信头后对正文查裸 SHA、日志和本机路径。U13 仍将整封信和原信交给[文风后端](../scripts/mail-style-audit.py)，包含 [R7–R10](../scripts/msg-style-check.py)。[U22](../cpg/cpg/upstream_gate.py#L1151) 绑定整封原始字节而非正文摘录；[执行器](../scripts/mail-schedule-run.sh#L69)只认当日 UTC、最长 4 小时、严格且所需规则全部 PASS 的回执。回执是本地检查记录，不是签名或上游送达证据。
- [申请与确认](../scripts/send/approval.sh#L379)绑定整信和 SEND.conf，申请单独立命名。核对展示版完整指纹及确认来源，不从当前工作件倒填。重复申请保留同路径同版批准；改主题、正文、收件人或配置须重新核对。执行器锁住批准状态，用同一份快照查指纹、To/Cc、订阅、黑名单、频率及回执。无唯一有效 Message-ID 时保留 inflight，按[核账纪律](mail-schedule-recovery-20261229.md#定时器防误投与复验)处理。

08:55 用整信和原信重放，3 组的 To+Cc 为 9/11/18，订阅表逐组覆盖 3/4/5 个列表。旧整信各 17 PASS、2 WARN（长度、U15）、2 FAIL（U10、U21）；旧正文摘录各 18 PASS、1 WARN、1 FAIL。新整信只有 U15 人工核对未证实；无生产申请、排期或发信，无回执放行。样本、逐件指纹及原始记录留在隔离工作树，不公开未投内容。另对[已投系列](../../general/drafts/pstore-ram-initrd-overlap-v2-20261226/README.md)只读检查：U10、U23 通过，K2 仍有叙述项提醒，不当作全绿。

## 限频对照

[观察窗口](../versions/send-shadow.json)为 2027-01-01 09:00 至 01-08 09:00 UTC（左闭右开）。[系列入口](../scripts/send/gate.sh)和[排期回信](../scripts/mail-schedule-run.sh)显式提供事件类型；[生产判定](../scripts/send/rate.py)先算，影子仅向 stderr 输出 SHADOW，由既有检查回执或排期日志保存。缺数据或解析异常不替代生产判断，异日预演不作同日比较。没有新流量时没有新样本；窗口结束不自动启用新限额。

[候选判据](../scripts/send/rate_shadow.py)：系列合计最多 2 组/UTC 日，个人邮箱（含已核别名）1 组/日，广播列表 2 组/日，目标列表仍 1 组/日且滚动 7 天最多 2 组；同族两版至少 48 小时。无对应上版 MID 的新评审时默认至少等 7 天，催询另按原族冷却 7 天，技术回复按每个实际地址 3 封/UTC 日。待检件只接受候选配置中有证据的 review_of，历史行按 UTC、系列及证据补注；来源不明的手工件记 unknown，不能靠目录名变成技术回复。别名覆盖不完整，不推定同域是同一个人。

- 截至 01-01 07:26，按[实发账](../versions/send-log.tsv)逐条回放近 168 小时：6 组系列、2 次回复，共 20 封；按真实时序两套规则均未拦。去掉新评审证据的阴控会拦 3 组。单独比较日键时，所有系列共用 kernel.org、LKML、arm-msm；5 对无共同个人、目标列表或族，均为 pstore 分别配其余 5 组。保留历史事件，不把反事实当实发。
- 12-25 05:11:31、05:15:23 的两条 manual 分别是 [pstore 催询](../../general/drafts/pstore-ram-initrd-overlap-rebase-20261224/README.md#L3)与 [battmgr 催询](../../power/drafts/battmgr-sdp-20261129-v17-rebase-20261224/README.md#L3)。旧规则按两个系列计、重放会拦第二条；影子按两个不同原族的 ping 计，均超过 7 天。账外原系列只供冷却时钟，不补造实发事件。

## 离线复验

在仓根执行，不用真实发送器、账户或排期。首次 `cpg upstream selftest` 为 55/56：旧补丁正例缺通道、频率等证据，legacy 返回 0 而 cpg 对 SKIP 返回 77。补足夹具而非更改退出码，两入口各 56/56。接线、登记各 4/4；对拍 9 例含非本仓跳过 3、未登记差异 0；总自测另跳过未收录的 npm。审批与草稿各 11/11，生产频率 47/47，排期 19/19，影子 6/6。测试使用临时 Git 根、临时 HOME 和替身发送器，不是端到端外发。

```sh
S=kernel/upstream/scripts
C=kernel/upstream/cpg/bin/cpg
python3 "$S/mail-schedule-test.py"
bash "$S/send/approval.sh" --selftest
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
