# #963 原线程讨论不是补丁；投递同意不等于签署或审阅

2027-01-01 的三个 ASCII 原线程样本，旧 [U10](../../cpg/cpg/upstream_gate.py#L823) 只看 kernel-mail，误要讨论者签署补丁 DCO；旧 [U21](../../cpg/cpg/upstream_gate.py#L1116) 又把 In-Reply-To 的日期匹配成裸提交号。只给正文会丢掉能判断原线程和附件的证据。不能用复制旧签署、把同意投递填作人工审阅或只写 `--kind reply` 消除失败。

[排期回归](../../scripts/mail-schedule-test.py)核原信、严格整信回执与实际发送快照，并覆盖引用补丁和未引用补丁、改件/换人、同日多单、同版重试和结果不明。旧申请单固定名在下一件请求时改名，旧账会指向别的信；[新申请单](../../scripts/send/approval.sh#L379)从生成起按系列名和内容指纹分开，重复请求不抹掉批准。历史账不追改。见[复验和边界](../../reports/mail-reply-gate-decision-20270101.md)。
