# 外发三件（用户 2026-12-04「全部按推荐做，允许外发」）：M1-U6 撤回 / fd.o #343 描述+回帖 / T105 八条决策落字

> 通道与纪律：内核邮件 = `smtplib` SSL 465 → USTC SMTP（凭据只从 keyring 现取，未落盘）；GitLab = `api/v4` + PAT（keyring 现取）。
> 三件都在用户**当轮显式授权**下执行（原话「全部按照推荐做，允许外发」）；回信/issue 评论本不在补丁闸内，撤回信属回信类。

## 1. M1-U6 `q6v5_pas` DTB firmware —— **我方 v1 撤回**

| 项 | 值 |
|---|---|
| 触发 | `archive/20261219-reports-old/upstream-routing-audit-20261203.md` §2.3：Gopikrishna Garmidi 2026-11-27 投了同一 hunk（`<20261127064025.1948456-1-gopikrishna.garmidi@oss.qualcomm.com>`） |
| 现查对方件 | lore `t.mbox.gz` 200 / 8 059 B，`Subject: [PATCH] remoteproc: qcom_q6v5_pas: Release DTB firmware after loading it`，`Date: Thu, 26 Nov 2026 22:40:25 -0800` |
| 前情 | 我方 2026-12-03 22:50+0800 已在他线程回过一封（`<179630942234.3310566.12465022023187939621@mail.ustc.edu.cn>`：说明我方版本删成员而非留 NULL，并写明「若你认为你的形态更好，请说，我撤回我方」） |
| 本次动作 | 在我方 v1 线程回一封**撤回信**（`out/mail-20261204/withdraw-m1u6-pas.txt`） |
| MID / 收件 | `<179636582424.1319810.274845245692270149@mail.ustc.edu.cn>`；To `linux-remoteproc`；Cc Bjorn Andersson / Mathieu Poirier / Gopikrishna / `linux-arm-msm` / `linux-kernel`（去重后 6 个 RCPT，`send_message` 返回 `{}` = 无被拒） |
| 正文要点 | ① 请 drop 本枚；② 对方那枚覆盖同一变更；③ 我方差别只是「删成员 vs 留 NULL」不值得同 hunk 开第二个系列；④ 我方转而 review 他的版本；⑤ AI 辅助披露 |
| 回读复核 | IMAP `Sent Items` **UID 1723786616**（`MESSAGES` 502→503），头 `Date: Fri, 04 Dec 2026 14:30:24 +0800`（= 06:30:24Z）、To/Cc/Subject 逐字符合 ⇒ 出站侧已证 |
| 归档复核 | 发送后 20 s 查 lore = **404**（摄取延迟）⇒ 2026-12-04T06:47Z 复查 **200** ⇒ **已归档**；口径见 `TASKS/README.md` §7 头（不以 `/raw` 200 当档证据，故用 `/t.mbox.gz`） |
| 台账影响 | `TASKS/UPSTREAM.md` §7 的 M1-U6 处置从「12-09 发首封 ping」改为**已撤回**；`out/mail-20261203/ping-m1u6-pas.WITHHELD-20261203.txt` 正式作废（不再发 ping） |

## 2. fd.o `wayland-protocols#343` —— 改描述 + 回帖

| 项 | 值 |
|---|---|
| 对象 | issue `#343`（project id `2891`，issue id `161760`，"Navigation/“back” intent on touchscreens…"），作者 = `xuqianhui` |
| 改描述 | `PUT /api/v4/projects/2891/issues/343` ⇒ **200**，`updated_at = 2026-12-04T06:31:08.231Z`，新描述 **178 词**（硬线 <180）；内容 = `archive/20261219-reports-old/wayland-343-redescription-20261203.md` §3 逐字（单链接指向 `wayland.xml` 的 `wl_touch.cancel`；删掉两条已失效的 phoc 链接与「手势归协议」整段；明写手势识别不在本提案范围） |
| 回帖 | `POST …/issues/343/notes` ⇒ **201**，note id **3830979**，作者 `xuqianhui`，`2026-12-04T06:31:13Z`；正文 = 报告 §4 那句 31 词（不辩解、不重述技术论证） |
| 回应对象 | `RAOF`（质疑牵连合成器）+ `agx`/guidog（指向坏链接 + 二分法）——两者都由新描述直接消解 |

## 3. T105 八条先决决策 —— 按推荐逐条落字

`TASKS/next/T105.md` §2 已从「待裁决」改为**已裁决**（用户 2026-12-04「全部按推荐做」）：

| # | 决策 | 一行依据 |
|---|---|---|
| ① | ART pin = `381138f5…`（art_standalone 2026-11-25）/ ATL `b87f0455…`（2026-11-24），每年评估或撞真墙时提前升 | 本轮 P0 全链就是钉这两个 commit 编过的 |
| ② | 先 arm64-only，保留双构建口子 | 设备 `CONFIG_COMPAT=y` 已取证 |
| ③ | 不自研 Vulkan WSI，GLES-only 先算达标，Vulkan 列 C 档 | `sample_unity` 崩在 ATL `bionic_vkGetPhysicalDeviceSurfaceCapabilitiesKHR`（`native_window.c:404-470`） |
| ④ | MediaCodec 不列 P3，改立「解码可见性」判据 | 上游已是 libav 软解（`android_media_MediaCodec.c`）；本轮 6 枚 `dex_ref` 全 none |
| ⑤ | WebView 默认 stub 不算过，须跑 `ATL_UGLY_ENABLE_WEBVIEW` 双档 | `doc/Envs.md` + `WebView.java:97` |
| ⑥ | App 内多进程明确不支持，归 `system_service` | `Instrumentation.java:139` 单进程模型 |
| ⑦ | 沙箱 = bwrap 自建，不用 Flatpak | Flatpak 下 `FLATPAK_ID` 直接 return FALSE（`main.c:304`），DBus 拉起断 |
| ⑧ | GPL-3.0 以「独立前缀 + 独立进程 + 构建脚本 + 源树 commit」分发；真墙每修一处先开/回上游 issue | 本轮已按此走 3 条上游通道 |
