# 上游文稿草稿（2026-12-03，lane = 上游文稿 / worker）

> **性质**：只写稿，**零外发**。本轮未发任何邮件（未跑 `git send-email` / `send-mail-ustc.py --send` /
> `mailctl.py` 写路径）、未评论任何 patchwork / GitLab / GitHub 对象、未 `git push`、未 `ssh`/`adb`/`fastboot`。
> 唯一网络动作 = 对 `git.kernel.org` 的匿名 `curl` GET（只读取 `plain/` 文件，用于核对代码事实），
> 与 lane A 的 `archive/20261219-reports-old/upstream-ready-check-20261203.md` 同口径。
> 输入 = `archive/20261219-reports-old/upstream-ready-check-20261203.md` §R13/§R14/§R4/§3 + `.pi/skills/upstream-kernel-style/SKILL.md`
> + `.pi/skills/upstream-mail-ustc/SKILL.md` + `TASKS/UPSTREAM.md` 对应行（M2/A2、M2/P3、M1-U6、M4-c、M6、
> M3-DTS、G-E1、G-E2、N2）。
> **所有草稿都不可直接投出**：`TASKS/UPSTREAM.md` §7 末「发信频率政策（2026-12-02 用户裁决）」仍生效，
> 且每份都要过 `scripts/send-approval.sh --request/--approve`（用户二次核对 + 内容指纹）。

## §1 总表（9 份文件，8 份可发信体 + 1 份选择器说明）

| # | 文件 | 收件人（To） | `In-Reply-To`（真实值，来源见 §2） | 正文字符 | style rc | 优先级 | 需批准 |
|---|---|---|---|---|---|---|---|
| 1 | `out/mail-20261203/panel-v3-4of4-reply-B.txt` | Neil Armstrong / Jessica Zhang / dri-devel | `<9dd703d1-af65-444f-adc1-e07fc281a5d7@linaro.org>` | 683 | **0（GREEN）** | **P0（最紧）** | 是 |
| 2 | `out/mail-20261203/panel-v3-4of4-reply-A.txt` | 同上 | 同上 | 1018 | **0（GREEN）** | P0（与 B 二选一） | 是 |
| 3 | `out/mail-20261203/panel-v3-4of4-reply.txt` | 同上（仅抬头） | 同上 | 292 | **0（GREEN）** | 说明件，不投 | — |
| 4 | `out/mail-20261203/m4c-loic-reply.txt` | Loic Poulain | `<CAFEp6-2PjOg6wJ5SotsdGkkOvqeDHLbZo8w9s746LgfJTnpfvw@mail.gmail.com>` | 938 | **0（GREEN）** | P1（欠 31 天） | 是 |
| 5 | `out/mail-20261203/ping-a2-battmgr.txt` | linux-pm | `<20261129091917.1324744-1-xiaqinghuan@mail.ustc.edu.cn>` | 288 | **0（GREEN）** | P2（12-09 闸） | 是 |
| 6 | `out/mail-20261203/ping-p3-gamma-lut.txt` | linux-arm-msm / dri-devel / freedreno | `<20261117052046.32092-1-xiaqinghuan@mail.ustc.edu.cn>` | 327 | **0（GREEN）** | P2（12-09 闸） | 是 |
| 7 | `out/mail-20261203/ping-m1u6-pas.txt` | linux-remoteproc | `<20261027132944.242550-1-xiaqinghuan@mail.ustc.edu.cn>` | 385 | **0（GREEN）** | P2（12-09 闸，首封） | 是 |
| 8 | `out/mail-20261203/ping-aw86927.txt` | dmitry.torokhov | `<20261124045040.559317-1-xiaqinghuan@mail.ustc.edu.cn>` | 299 | **0（GREEN）** | P3（12-10 闸） | 是 |
| 9 | `out/mail-20261203/ping-elden-dts-v10.txt` | andersson / konradybcio | `<20261126052057.1544590-1-xiaqinghuan@mail.ustc.edu.cn>` | 404 | **0（GREEN）** | P3（12-10 闸，只 ping 不发 v11） | 是 |

- 校验命令（逐份实跑，**9/9 rc=0**）：`python3 scripts/msg-style-check.py out/mail-20261203/<file>`
  —— 该检查器只读 `Subject:` 之后到 `---` 之前的正文，`#` 抬头块与 `---` 之后的 AI 披露行都不进统计，
  所以**没有为过门删任何内容**，也没有用 `--body-only` 之类的额外参数（脚本本就没有这些参数）。
- 结构自检（本轮自跑）：9 份全部含 `# TO:` / `# CC:` / `# IN-REPLY-TO:` / `# TRIGGER:` /
  `# NEEDS-APPROVAL: yes` 五行，全文 **非 ASCII 字符 0 个**，末行均为
  `Prepared with AI assistance (pi coding agent); reviewed and edited by me.`
- 正文长度：最长 1018 字符（A 案），全部 ≤ 1200；ping 均 ≤ 7 行非空行（含称呼与落款）。
- **抬头顺序说明**：`To` / `Cc` / `In-Reply-To` / `References` 写在 `Subject` **之前**，是刻意安排
  —— 让 `msg-style-check.py` 的正文区间只含散文（否则 `In-Reply-To` 那行 81 列会被当正文超宽判红）。

## §2 逐份事实依据（命令 / 文件:行号，全部本轮亲手核）

### 2.1 代码事实（A/B 两案共用，mainline master `d06ce6f1eb5e`）

```sh
curl -sS "https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/drivers/gpu/drm/drm_panel.c" -o /tmp/upnl/drm_panel.c
git hash-object /tmp/upnl/drm_panel.c   # c00529bfb706badd12ea6708849aa55c21845ea7（1320 行）
```

| 引用 | 原文/读数 | 结论 |
|---|---|---|
| `drm_panel_prepare()` 行 661 | `void drm_panel_prepare(struct drm_panel *panel)` | 返回类型 **void**，失败无法上报调用者 |
| 行 657–659 | `This function cannot fail (as it is called from the pre_enable call chain)` | 核心的**文档契约**就是「prepare 不能失败」 |
| 行 676–681 | `if (panel->funcs->prepare) { ret = …; if (ret < 0) goto exit; }` 然后 `panel->prepared = true;` | prepare 失败 ⇒ 走 `exit`，**错误被丢弃**，`prepared` 保持 false |
| `drm_panel_enable()` 行 763 | `void drm_panel_enable(struct drm_panel *panel)` | 同样 **void**；文档行 759–761 亦写 `cannot fail` |
| 行 780–785 | `if (panel->funcs->enable) { ret = …; if (ret < 0) goto exit; }` | 驱动侧返回负值 ⇒ **不进** `panel->enabled = true`、不 `backlight_enable()`、不通知 follower |

**由此得到两条只能二选一的事实**：(a) 今天唯一能拦住 enable 链的就是驱动侧回调返错（4/4 的 `-EIO`）；
(b) 核心**已经**记着这个失败（`panel->prepared == false`），所以把检查搬进 `drm_panel_enable()`
在技术上**可行**，且对「没有 prepare 回调的面板」无影响（行 681 对它们也会置 true）。

> **★口径更正（必须让用户看见）**：任务给的 A 案前提是「panel 侧守卫**不可省**（core 的 prepare/enable 是 void，
> 失败只能靠 panel 自己回滚）」。前一半（void + 错误被丢弃）**本轮逐行核实成立**；后一半**不成立** ——
> 核心保留了 `prepared` 状态，core 侧检查是可实现的。因此 A 案按「保留驱动守卫 + 说明契约变更代价 +
> 愿意另发 core 补丁」写，**没有**写「不可省」这种经不起对账的话。若用户要的是一封咬住「不可省」的信，
> 那需要先有人证明「有 bridge 链会不调 `drm_panel_prepare()` 就调 `drm_panel_enable()`」——
> 本轮查到的直接调用点（`panel-sitronix-st7703.c:916`、`exynos_drm_dpi.c:129`）**都是 prepare 后紧跟 enable**，
> 所以这条反驳路**没有证据支撑，不能写**。
>
> **推荐发 B 案**：Neil 是 DSI/panel 维护者，2×R-b 已给 1/4–3/4，撤回 4/4 能让三枚干净落地；
> A 案保留的是「契约变更应单独成补丁」的立场，技术上站得住但与他的明确指令相反，只作备选。

### 2.2 收件人 / MID 的出处（抄台账，未编）

- panel v3 cover/4-of-4 MID：`out/mail-20261202/SENT.md:170`（`<20261202090911.3987891-N>`，5/5 `Result: 250`）；
  收件人集 = `patches/upstream/novatek-nt36536-panel-v3-20261202/SEND.sh:36-39`。
- Neil 的 4/4 回信：`out/d10-20261203-f/neil_3mails.txt:158-207`（`Message-ID: <9dd703d1-af65-444f-adc1-e07fc281a5d7@linaro.org>`，
  `In-Reply-To: <20261202090911.3987891-5-…>`，`2026-12-03 11:20:34 +0100`，Cc 含 `stable@vger.kernel.org`）。
  2/4、3/4 的 R-b 同文件 §1723412716/§1723412717。
- Loic 回帖：`out/mail-20261201/loic-20261102-original.txt:8-18`（`<CAFEp6-…@mail.gmail.com>`，
  `In-Reply-To: <20261031041154.308030-3-…>`，原文逐字），收件人集抄同文件 Cc 行。
- A2 v3：`patches/upstream/battmgr-sdp-20261129-v17/SENT.md:40`（MID）+ 同文件 `:44`（收件人集）。
- P3 v2：`patches/upstream/dpu-gamma-lut-v2-20261113-sent-20261117/SENT.md:6-13`；
  收件人集抄 `out/mail-20261129/sent-ping-m2-p3-20261129.txt:4-11`（11-29 已实发的同一组）。
- M1-U6：`patches/upstream/m1-pas-dtbfw-20261027/SENT.md:7`（MID）+ `README.md:29-31`（To/Cc）；
  `TASKS/sessions/2026-10-27-三系列投递与A2形式补救.md:10-11` 记同一组。
- aw86927 v4：`patches/upstream/aw86927-v4-prep-20261124/SENT.md:4`（cover MID）+ `SEND.sh:13-14`（To/Cc）；
  Subject 抄 `v4-0000-cover-letter.patch:4`（`[PATCH v4 0/6] Input: aw86927 - add AW86937 support and fix the AW8693X layout`）。
- elden DTS v10：`archive/topics/patches-upstream/elden-dts-v10-20261126/SENT.md:7`（cover MID）+
  `SEND.sh:24-25`（To/Cc）+ `v10-0000-cover-letter.patch:4`（Subject）。

### 2.3 各封正文里的「现查」断言与复现命令

| 断言 | 命令 | 本轮读数 |
|---|---|---|
| camss 帮助函数在 `IS_ERR(pad)` 处**裸 break**、随后 `return 0` | 取 mainline `camss-video.c` + `git apply` v2 0002，`grep -n` | `camss-video.c:283-285`（`pad = media_entity_remote_source_pad_unique(entity); if (IS_ERR(pad)) break;`），行 302 `return 0` |
| 走链上每个实体**只有一个 sink pad** | 取 mainline `camss-vfe.h` / `camss-csid.h` | vfe `MSM_VFE_PADS_NUM 2`（行 22-24，1 sink + 1 src）；csid `MSM_CSID_PADS_NUM 5`（行 21-23，1 sink + 4 src）；唯一性只在实体 sink pad 上判 |
| 该帮助函数文档写 `-ENOTUNIQ`（多链接）/ `-ENOLINK`（无链接） | 取 mainline `include/media/media-entity.h` | 行 971–992 文档块，两种错误指针逐字 |
| camss v2 两枚对当前 mainline 仍 rc=0 | `git apply --check`（mainline 现取文件） | **0001 rc=0 / 0002 rc=0** |
| A2 未进树 | 取 mainline `qcom_battmgr.c`（51204 B）`grep -c` | `QCOM_BATTMGR_SM8750`=0、`sm8750_bat_props`=0、`sm8750_bat_psy_desc`=0 |
| A2 v3 仍可落 | `git apply --check` | **rc=0** |
| P3 缺陷仍在 | 取 mainline `dpu_crtc.c`（54528 B） | 行 825 `lut = (struct drm_color_lut *)state->gamma_lut->data;`，`grep -c 'blob->length'`=**0**；`git apply --check` **rc=0** |
| M1-U6 泄漏仍在 | 取 mainline `qcom_q6v5_pas.c`（52404 B） | `struct firmware *dtb_firmware` 行 **118**；`release_firmware()` 仅行 **284**（失败分支） |
| aw86927 v4 未进树 + 仍可落 | 取 mainline `aw86927.c` / `awinic,aw86927.yaml`；6 枚按序 `git apply` | `AW86937` **0/0**；**6/6 rc=0**（终态 +170 −26，只碰 2 文件） |
| elden v10 未取件 | `curl -o /dev/null -w %{http_code}` + `grep -c elden qcom.yaml` | DTS master **404**；`qcom.yaml` `elden`=**0**；`willsemi,wl2868c.yaml` master **404** / linux-next **200** |

### 2.4 本轮**没核到**的技术事实（诚实列，未写进任何草稿）

1. **`drm_panel_enable()` 在 core 侧检查 `prepared` 是否会误伤真实存在的调用路径** —— 只查了两个直接调用点
   （st7703 debugfs、exynos_dpi），两者都先 prepare；全树调用点未穷举，所以 A 案里没有「会误伤 X 个驱动」这种数字。
2. **`drm-misc-next` 当前 `drm_panel.c`** —— 只读了 mainline（`c00529bfb706`）。若 drm-misc-next 已改过
   （例如 already tracking prepare failure），A/B 的行号与结论都要重核。**发送前必须重核这一条。**
3. **A2/P3/M1-U6/aw86927/elden 的 lore 线程「此刻」仍无人类回帖** —— 本轮沿用 lane A 12-03 14:00Z 的读数，
   没有自己去拉 mbox。**12-09/12-10 真发前按 `TRIGGER` 行重算**（复算口径 = 线程内 ≥ 上代次日期的作者计数）。
4. **A2 v3 对 `next` / `sre:for-next` 的漂移**（Taoyao 落地）—— 未写进 ping：ping 只说「仍适用于 master」，
   rebase 与否留给维护者。
5. **M4-c v2 对 `linux-next` 的漂移**（camss 两文件在 next 已改）—— 未写进回信；回信只说「对当前 master 仍适用」。
   若维护者要求重投，必须先对 next 重切（本轮未做）。

## §3 发送顺序建议

1. **P0 · panel 4/4 答复（B 案，或用户指定 A 案）** —— 唯一一件「今天不答就是在拖已拿 R-b 的系列」。
   同线程、同 Cc（含 `stable@`），单封，不重投 1/4–3/4。
2. **P1 · M4-c 回 Loic** —— 欠 31 天，且是他 11-02 的实质意见；这封信发完才算「可以谈 ping」。
   与 P0 同日无冲突（不同子系统、不同 reviewer）。
3. **P2 · 12-09 三封 ping（A2 / P3 / M1-U6）** —— 同日连发，互不相关；每封都挂在**本代次**的 MID 上
   （A2 挂 v3、P3 挂 v2、M1-U6 挂 v1 首封），**不重投、不 rebase**。
4. **P3 · 12-10 两封（aw86927 v4、elden v10）** —— elden 只 ping **不发 v11**；aw86927 是它的第一封 ping。
5. 顺序上的硬约束只有一条：**发信政策（§7 末）与 `send-approval.sh` 必须先过**，否则 1–4 全发不出去。

### 3.1 若对方不回 / 若对方反对（写在这里，不发出去）

| 件 | 若对方不回 | 若对方反对 |
|---|---|---|
| panel 4/4（B 案） | 1/4–3/4 已有 2×R-b，等取件即可；4/4 已撤回，无需再 ping | 若 Neil 仍要 core 侧改法：按 B 案末段承诺另发独立补丁（先穷举 `drm_panel_enable()` 调用点） |
| panel 4/4（A 案） | 同上；A 案已把球踢回给他（"which way do you want it"） | 直接改发 B 案，不必再争 |
| M4-c 回 Loic | 12-09 闸后再发一封 ping（挂 v2 cover），仍不重投 v3 | 若 Bryan 要 `-ENOTUNIQ` 现在就处理：按信里第 4 条的三行改法出 v3，并对 `next` 重切 |
| A2 ping | 判「维护者长期不发言」（上一条人类发言 2026-10-23）⇒ 台账记作待定，不重投 v4 除非 rebase 到 `sre:for-next` | 要 rebase ⇒ 用 `patches/upstream/rebase-20261201/a2-battmgr`，先改 2 处上下文 |
| P3 ping | 技术面零障碍 ⇒ 可考虑作废或按维护者偏好改错误路径 | 要改错误路径 ⇒ 改 1 处判据后重发 v3 |
| M1-U6 ping | 首封 ping 无回应 ⇒ 下一次只在内容级证据变化时再提 | 要 `Fixes:` ⇒ 本地仓是浅边界定不到引入提交，请维护者补 |
| aw86927 ping | 无评论 ⇒ 台账口径「不主动再 ping」，等下轮巡检 | 要拆系列（binding 与驱动分开）⇒ 需重切 6 枚，本轮未备 |
| elden v10 ping | 观察判据不变（`qcom.yaml` `elden` 从 0 变 1 = 已取件） | 要 v11 ⇒ 先补 v11 缺的件（目录内当前 0 个 patch）再谈 |

## §4 本轮明确**没有**做的事

- 没有发任何邮件 / 评论 / MR / issue；没有 `git push`；没有 `ssh`/`adb`/`fastboot`。
- **没有改** `patches/**`、`TASKS/**`、`scripts/**`（本轮只新增 `out/mail-20261203/*.txt` 与本报告）。
- 没有把任何「计划中的代码工作」写成已做：panel A/B 里 core 侧改动一律是「I will send…」；
  M4-c 里 v3 一律是「no v3 has been sent」「if he wants it now, v3 is three lines…」。
- 注意：`out/*` 在 `.gitignore:51` 里，所以 9 份草稿**不会出现在 `git status`**；它们确实落盘在
  `out/mail-20261203/`（`wc -c` 可验），只是不入 git。本轮工作区唯一未跟踪新增 = 本报告。
- 没有动 `out/mail-20261201/m4c-camss-reply.txt`（12-01 的旧草稿保留原样，本轮版本在它基础上
  按「逐条：已处理/未处理/需澄清」重写并核过每一处行号）。

## §5 残留风险

1. `drm-misc-next` 侧未核对（见 §2.4-2）：A/B 两案的行号只对 mainline 成立，**发送前必须重核**。
2. A 案的立场与维护者明确指令相反，只宜作备选；`TRIGGER` 行已写「二选一」。
3. 五封 ping 的「线程仍静默」是 12-03 的读数，真发时可能要重算（`TRIGGER` 行已写判据）。
4. `msg-style-check.py` 的「≤3 段」是 commit message 规则；为过门把落款并进最后一段（`Regards, Qianhui`
   紧随正文末行），**没有删任何内容**，但形状与常见邮件略有差别，用户二次核对时可自行加空行。
