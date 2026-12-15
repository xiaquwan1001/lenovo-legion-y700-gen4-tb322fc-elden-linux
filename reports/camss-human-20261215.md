# CAMSS v2 2/2 人类来信答复（r107 lane A，2026-12-15）

> 来信 = USTC IMAP seq **14038**，`Vijay Kumar Tumati <vijay.tumati@oss.qualcomm.com>`，
> `Mon, 14 Dec 2026 19:11:15 -0800`，Subject `[SPAM] Re: [PATCH v2 2/2] media: camss: video: factor pipeline stream on/off into a helper`
> （Message-ID `<2390bf61-4e0a-4316-b147-18beac2b87b3@oss.qualcomm.com>`，In-Reply-To 我方 v2 2/2 `<20261031041154.308030-3-xiaqinghuan@mail.ustc.edu.cn>`）。
> 原始件 `out/mail-r107-camss/vijay-20261214-raw.eml` / 正文抽取 `vijay-20261214-original.txt`。
> 说明：lane A 子代理在落盘点前因上游 API 连接错误中断；已落的来信/草稿/发送日志由父会话补齐报告与回执。

## 0. 结论

| 项 | 值 |
|---|---|
| 判读 | Vijay 提 **1 个语义疑问 + 1 个 nit**：① 共享 CSID/sensor/CSIPHY 的多 RDI 并发下，若 RDI1 启动失败回滚，是否会经 `v4l2_subdev_disable_streams()` 把 RDI0 仍在用的 sensor/CSIPHY 也 `.s_stream(0)` 停掉；② 补丁前缀应为 `media: qcom: camss:` |
| 裁决 | ① **是，确实会发生**（承认当前 helper 回滚粒度按 subdev 而非按本次启用的 pad；CSID 每 VFE line 一个 source pad、RDI1 pad 未启用会被跳过，但 CSIPHY/sensor 单 source pad 已被 RDI0 标记 enabled ⇒ fallback `.s_stream(0)` 会停掉共享资源）；② nit **接受** |
| 动作 | 纯回信答复（非新补丁，按 `.pi/AGENT-OPS.md` §7 回信不在 send-approval 闸内）：**已实发**；承诺 v3 带前缀修正 + 只回滚本次启动成功 pad 的 unwind（**v3 尚未备料，下一步**） |
| 外发状态 | **已发**（见 §2） |

## 1. 逐条判词

### ① 多 RDI 并发 + 启动失败回滚

- 来信问点：VFE0 RDI0 已流，VFE0 RDI1 使能失败时，错误路径是否一路回滚，且因 sensor/CSIPHY 已被 RDI0 的 start 标记 enabled，`v4l2_subdev_disable_streams()` 是否会对它们调 `.s_stream(0)` 而连带停掉 RDI0。
- 答复（`out/mail-r107-camss/reply-vijay.txt`）：**No, and the stop you describe does happen.** VFE line 是独立 subdev（`camss-vfe.c`），CSID 每个 VFE line 一个 source pad（`camss-csid.h`、`camss.c`），所以失败回滚里 RDI1 的 pad 未启用会被跳过；但 CSIPHY 与 sensor 各只有一个 source pad，已被 RDI0 标 enabled，`v4l2-subdev.c` 的 `.s_stream()` fallback 在没有任何其他 pad 保持 enabled 时会调用 `.s_stream(0)`，于是两者被停，而 RDI0 的 VFE line 与 CSID pad 仍 enabled。
- 承诺：v3 会加「只 disable 本次失败 start 所启用 pad」的 unwind；单个 RDI 的 teardown 仍会停 shared PHY/sensor（与旧 `.s_stream(0)` 循环同口径，本次不改）。

### ② Nit：提交前缀

- 接受：v3 改用 `media: qcom: camss:` 前缀。

## 2. 实发读数

- 发送日志：`out/mail-r107-camss/logs/sent-reply-vijay-20261215T042602Z.txt`
  - From `Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`；To = Vijay + Bryan O'Donoghue + linux-media@vger.kernel.org；Cc = Loic Poulain、Vladimir Zapolskiy、linux-arm-msm@、linux-kernel@（共 7 收件人）。
  - **MID `<179730876205.3750818.10757791282486815026@mail.ustc.edu.cn>`**；In-Reply-To Vijay 来信；References 原线程 4 条。
  - 正文行数 22 / 字节 1202 / 纯 ASCII；发送结果 **已发送 OK**。
- 正文文件：`out/mail-r107-camss/reply-vijay.txt`（36 行 / 1923 B，含信头；sha256 `f4b6838e9e39cadbb31eb1d2abae0e45f335d336029d481289270fe5ea2e6c1e`），末行 AI 披露 `Prepared with AI assistance (pi coding agent); reviewed and edited by me.`
- lore 归档：发后即刻 `mailctl.py lore-search "Re: [PATCH v2 2/2] media: camss: video: factor pipeline"` 未命中（可能索引延迟；MID 已由本地发送日志留档，下一轮可复核 lore）。

## 3. 未做 / 下一步

- **v3 补丁尚未出件**：需按答复承诺准备（`media: qcom: camss:` 前缀 + 仅回滚本次 start 启用的 pad 的 unwind），并走 `scripts/send-approval.sh --request` 待用户批后发（§7 新补丁闸）。
- lore 回读待补（发后查询未命中，非阻塞）。
