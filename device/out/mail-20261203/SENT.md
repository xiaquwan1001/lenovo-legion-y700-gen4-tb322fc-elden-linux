# 2026-12-03 第四轮外发报备（用户当日授权：「今天开始邮件可以发」+ panel 走 B）

> 发送通道 = `python3 ~/.local/bin/send-mail-ustc.py <file> --send`（USTC SMTP）。
> 发送体 = 去掉草稿前 5 行 `#` 注释块后的 `/tmp/send-*.txt`（脚本按第一个空行切头/正文，带注释块会解析失败）。

## 1. panel v3 4/4 撤回（B 案）

| 项 | 值 |
|---|---|
| 时间 | 2026-12-03T14:5xZ（发送成功回执 `已发送 OK`） |
| **Message-ID** | `<179630866361.3175134.11453698336357849006@mail.ustc.edu.cn>` |
| Subject | `Re: [PATCH v3 4/4] drm/panel: novatek-nt36536: reject enable when prepare failed` |
| To | Neil Armstrong, Jessica Zhang, dri-devel@lists.freedesktop.org |
| Cc | Maarten Lankhorst, Maxime Ripard, Thomas Zimmermann, David Airlie, Simona Vetter, linux-kernel, stable |
| In-Reply-To | `<9dd703d1-af65-444f-adc1-e07fc281a5d7@linaro.org>`（Neil 的 4/4 否决） |
| 正文 | 673 B / 15 行 / 纯 ASCII；`msg-style-check` GREEN |
| 内容 | 撤回 4/4；1/4–3/4 不变可先取件；说明 core 侧 `drm_panel_prepare()` void、失败后 `drm_panel_enable()` 仍调 `funcs->enable()` 且 `panel->prepared` 仍 false；承诺**另开 v4 对 drm-misc-next 做 core 侧改动**并先走查全部 in-tree 调用点 |
| 发送前核对 | mainline 与 **drm-misc-next** 两份 `drm_panel.c` 均现取核对（next 行号 576/596/678，与 mainline 661/681/763 不同 ⇒ 正文**不写行号**，只留函数名与行为） |
| lore 复核 | 首发 `raw`=403（Anubis）、`t.mbox.gz`=404 ⇒ **归档待复核**（发送后 <5 min） |

## 2. 回 Loic（M4-c camss v2 四条意见）

| 项 | 值 |
|---|---|
| 时间 | 同批（发送成功回执 `已发送 OK`） |
| **Message-ID** | `<179630866936.3175234.9569113122711398222@mail.ustc.edu.cn>`（从 USTC **Sent Items** 箱回读：UID 498 / `Date: Thu, 03 Dec 2026 22:37:49 +0800`） |
| Subject | `Re: [PATCH v2 2/2] media: camss: video: factor pipeline stream on/off into a helper` |
| To / Cc | Loic Poulain；Bryan O'Donoghue、Vladimir Zapolskiy、linux-media、linux-arm-msm、linux-kernel |
| In-Reply-To | `<CAFEp6-2PjOg6wJ5SotsdGkkOvqeDHLbZo8w9s746LgfJTnpfvw@mail.gmail.com>` |
| 正文 | 1016 B / 21 行 / 纯 ASCII；`msg-style-check` GREEN |
| 内容 | 逐条 4 答：①走法接受不改 ②`-ENOTUNIQ` 落到 `camss-video.c:284-285` 的 `break` ⇒ 静默返回 0（比报错更糟）③双 source link 属 Bryan 的 pixel-path 系列 ④等 Bryan；要现在做则 v3 是 284 处三行改动（`-ENOLINK` 视为管线结束、其它错误上抛） |

## 3. 纪律与待办

- 两封均**纯 ASCII + AI 披露行**（`Prepared with AI assistance (pi coding agent); reviewed and edited by me.`）。
- **教训（已用回读补救）**：`send-mail-ustc.py` 每次重生 Message-ID 且无日志 ⇒ 今后发送必须 `| tee out/mail-<日期>/sent-<name>.log` 保存；
  **回读口径**：USTC 的已发送箱名 = **`Sent Items`**（UTF-7 别名 `&XfJT0ZAB-`），`imaplib` 按 `SINCE 03-Dec-2026` 取 `HEADER.FIELDS (SUBJECT MESSAGE-ID DATE)` 即可补回 MID（本轮 panel UID 497、m4c UID 498 两封都在）。
- 待复核：panel 的 lore 归档（几分钟后重查）；m4c 的 MID 用 Subject 检索 INBOX/归档补回。
- 未发：5 封 ping（12-09/12-10 触发条件未到）、panel A 案（未选）、其余草稿。

## 4. M1-U6 合流（回 Gopikrishna 线程，用户 2026-12-03 23:5xZ 指令「合流（回他线程）」）

| 项 | 值 |
|---|---|
| 时间 | 2026-12-03T15:3xZ（`已发送 OK`；日志 `out/mail-20261203/sent-m1u6-merge.log`） |
| **Message-ID** | `<179630942234.3310566.12465022023187939621@mail.ustc.edu.cn>` |
| Subject | `Re: [PATCH] remoteproc: qcom_q6v5_pas: Release DTB firmware after loading it` |
| To | Gopikrishna Garmidi `<gopikrishna.garmidi@oss.qualcomm.com>`（**他 11-27 的同形件线程**） |
| Cc | linux-remoteproc、Bjorn Andersson、Mathieu Poirier、linux-arm-msm、linux-kernel |
| In-Reply-To | `<20261127064025.1948456-1-gopikrishna.garmidi@oss.qualcomm.com>` |
| 正文 | 681 B / 15 行 / 2 段 / 纯 ASCII / `msg-style-check` **GREEN** |
| 内容 | 说明我方 v1（2026-10-27，`<20261027132944.242550-1-…>`）更早；形状差异 = 我方用局部变量并**删掉** `pas->dtb_firmware` 成员（指针此后不可用），他保留成员并置 NULL，路径行为相同；**提议保留早的那份**，若他坚持自己的形状则我方撤回 |
| 撤回的原动作 | 12-09 首封 ping → 草稿改名 `ping-m1u6-pas.WITHHELD-20261203.txt`（不再发） |

## 5. Mobian CI：放大超时并重跑 build（用户 2026-12-03「可以 build」）

| 项 | 值 |
|---|---|
| 环境 | **salsa（Debian GitLab）共享 runner 云端构建，不是本地**；项目 `xuqianhui/qcom-linux`（id `120653`），default branch `mobian-sm8750-7.2` |
| 设置变更 | `PUT /projects/120653 build_timeout=14400`（原 3600）；回读 `build_timeout=14400` |
| 重跑 | child pipeline `1229030` retry ⇒ job `10766710 build-arm64-cross` `running`（started `2026-12-03T14:58:25Z`） |
| 为什么是 child | 父 `1229028` retry 只重跑 `generate-foreign-ci`（success）；真正的 build 在其 child `1229030` |
| 预期 | 定因报告外推整包 **2.5–4 h**（`-j2`、135 obj/min、58 min 只到 drivers/net）；4 h 闸留了余量 |
| 回滚 | `PUT build_timeout=3600`；取消 job 用 `POST /jobs/10766710/cancel` |

## 6. drm_panel core v4 实发（用户 2026-12-03「这枚 drm_panel 可发」）

| 项 | 值 |
|---|---|
| 时间 | 2026-12-03T15:09:51Z（`Result: 250`；日志 `out/mail-20261203/sent-drm-panel-v4.log`） |
| **Message-ID** | `<20261203150951.261099-1-xiaqinghuan@mail.ustc.edu.cn>` |
| Subject | `[PATCH] drm/panel: skip enable after a failed prepare` |
| To | Neil Armstrong, Jessica Zhang, dri-devel |
| Cc | Maarten Lankhorst, Maxime Ripard, Thomas Zimmermann, David Airlie, Simona Vetter, linux-kernel |
| 基线 | drm-misc-next `22277c925f6a`（`drm_panel.c` blob `26d9378`）；mainline 7.4.0 亦 `apply --check` rc=0 |
| 内容 | 2 文件 +31 −1：`struct drm_panel` 加 `prepare_failed`；prepare 失败置位；enable 跳过（`dev_warn`）；unprepare/disable 在失败态早退/清位，后续 prepare 可重试 |
| 批准 | `scripts/send-approval.sh --approve --by xuqianhui`（指纹 `78f27208…a59d`） |
| preflight | `PREFLIGHT_OK drm-panel-failed-state-20261203`（`reports/artifacts/send-preflight/…150922Z.txt`） |
| **踩坑（本轮修了两次）** | checkpatch 对 `Assisted-by: pi coding agent (LLM)` 与 `Assisted-by: LLM` **都报 ERROR: Unrecognized email address** ⇒ AI 披露改放 commit message 的 `---` 区（`Prepared with AI assistance (pi coding agent); reviewed and edited by me.`），commit trailer 只留 `Signed-off-by`；改后 preflight 全绿 |
