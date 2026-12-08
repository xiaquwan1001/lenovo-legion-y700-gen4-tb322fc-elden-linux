# reply-loic.txt —— 取证与投递说明（正文件本身已是「信封 + 空行 + 正文」可直接发送格式）

- **被回的邮件**：Loic Poulain `2026-12-08T11:22:04Z`，`Re: [PATCH 2/2] Bluetooth: hci_qca: add WCN7861`
  （`python3 scripts/mailctl.py show 11475`，正文第 183 行逐字：
  `Is there a reason not to use "qcom,wcn7850-bt" as fallback compatible?`）。
  他的 `In-Reply-To` = v1 的 2/2（`<20261205015945.1695359-3-xiaqinghuan@mail.ustc.edu.cn>`）。
- **回信要点**：v5 已把驱动侧 7861 条目整条去掉、binding 改成 fallback 对；7861 只为「点名这颗料」留在首位；
  纯上游 schema 下裸串匹配不到任何 schema、成对后本板 DTS 干净（一条 dtbs_check 诊断消失）；末段问一句
  「v5 去掉驱动条目你是否认可，还是更愿意保留单条目」。
- **信封**：To Loic；Cc Marcel / Luiz / linux-bluetooth / brgl / robh / krzk+dt / conor+dt / devicetree /
  linux-arm-msm / linux-kernel；Subject 原样；`In-Reply-To` + `References`（3 条）齐。
- **机检**：正文 13 行 / 最长 74 列 / 3 段，`scripts/msg-style-check.py` **GREEN**（头块是信封，不参与长度判据）。
- **投递状态**：`out/mail-20261209/reply-loic/reply.txt`（= 本文件同字节副本）审批 **approved**
  （`send-approval --status` rc=0，`--by user`，2026-12-08T13:46:22Z）；**12-08 频门拒发**
  （`oss.qualcomm.com` 被 aw86927-v5 当日用满）⇒ 排 **2026-12-09T00:05Z**，
  逐条命令 = `out/mail-20261209/RUNBOOK-20261209.md` **§C**。
- 改一个字就 `stale` ⇒ 必须重跑 `--request` 让用户再看一版，不许拿旧批准发新版。
