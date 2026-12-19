# GitLab 侧 guidog 持续回复：扫描 + 处置 + 三项裁决（扫描时刻 2026-12-02T11:10Z）

> 口径同 `archive/20261219-reports-old/upstream-human-replies-20261202.md`（那篇只扫内核 lore）。本篇覆盖 GNOME GitLab 上
> 我们与 guidog 的全部在飞线程；**本篇不含任何已发出的消息**，只做「读到什么 / 要不要动 / 动什么」。
> 扫描方式 = 带 token 的 REST API（未认证 curl 走代理会 406）+ himalaya 读 Outlook 通知做交叉验证。

## 0. 一句话结论

guidog 自我们 2026-12-02T10:54Z 的最后一条之后**没有新回复**（最新一条 = 10:54:58Z 在 phosh #1165）。
现存的 3 条待处理意见全部是 12-02 当天 07:00–10:54Z 之间给的，且**没有一条要求我们再发补丁**：
① `#1165` 要的是「按 iio-sensor-proxy 真实 API 重做 + 独立 layer surface + 不引入 gsettings + 要有测试」；
② `#966` 是「等 GTK insets（gtk!10314）落地后自然成立」，即等待上游，不是我们要动；
③ `#1329` / stevia `#128` 已关闭，答案统一是「去照 Mobian / BengalOS 的做法」。
⇒ **本轮不发任何回帖**；与之对应的动作只有一件 —— 基线对齐（见第 5 节与迁移方案）。

## 1. 复跑方法（命令即证据）

```sh
T=$(secret-tool lookup host gitlab.gnome.org)   # len=55
curl -s -H "PRIVATE-TOKEN: $T" \
  "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphosh/issues/1329/notes?per_page=100&sort=asc"
# 同理: projects/19269/issues/128/notes（stevia，已 closed）
#       projects/World%2FPhosh%2Fphoc/issues/77/notes
#       projects/World%2FPhosh%2Fphosh/issues/1165/notes
#       projects/World%2FPhosh%2Fphosh/issues/966/notes
#       projects/World%2FPhosh%2Fphosh/merge_requests/2005/notes
#       projects/World%2FPhosh%2Fphoc/merge_requests/829/notes
#       projects/World%2FPhosh%2Fstevia/issues/127/notes
# 在飞清单: issues?scope=created_by_me&state=opened&updated_after=… / merge_requests?scope=created_by_me&state=opened
# todos:    /api/v4/todos?state=pending  → 空（0 条待办）
```

邮件交叉验证（同一条回复会进 Outlook，用来防「API 漏页」）：

```sh
scripts/read-mail-outlook.sh --check           # 全 PASS
scripts/read-mail-outlook.sh --days 2 --mailbox inbox
# 12-02 通知共 7 封 GitLab/GNOME 类，其中 guidog 6 封（inbox id 5038/5042/5048/5057/5058/5073），
# 与 API 拿到的 6 条 note 一一对应，无第 7 条。
```

实跑结果：`todos` 空；`created_by_me&state=opened` 的 issue 只有 `stevia#127`，MR 只有 `phosh!2005`（9 notes）与
`phoc!829`（draft，2 notes）。**没有我们没看过的线程**。

## 2. 逐线程最新状态（按最后活动时间倒序）

| 线程 | 最后一条 | 谁 | 状态 | 我们要动吗 |
|---|---|---|---|---|
| phosh `#1165` 旋转按钮 | 2026-12-02T10:54:58Z `note_2953857` | guidog | open | **方向已给定，但需重做原型**；本轮不动（见 §3.1） |
| phosh `#1329` OSK 隐藏入口 | 2026-12-02T10:54:48Z `note_2953856` | 我们（回执） | open，等我们 | 不动；结论 = 装 `phosh-tour`（已列入基线方案） |
| stevia `#128` OSK 双启动者 | 2026-12-02T10:27:05Z `note_2953842` | guidog（随后 BOT 关闭） | **closed** | 不动；答案 = 照 Mobian/BengalOS |
| phosh `#966` 顶/底栏自动隐藏 | 2026-12-02T10:18:06Z `note_2953836` | guidog | open | **等待上游**（gtk!10314 insets），不写代码 |
| stevia `#127` 退格打错字 | 2026-11-30T15:04:58Z `note_2952092` | 我们（修正后的复现） | open，guidog 未再回 | 不动；本机修复已上机（`layout/0007`） |
| phoc `!829` 边缘手势返回（draft） | 2026-11-28T09:42:08Z `note_2949029` | 我们 | draft | 不动（等 wayland-protocols 侧结论） |
| phosh `!2005` monitor 电源态 | 2026-12-02T03:06:17Z `note_2953652`（commit `1bf5c18a`） | 我们 | open，**CI 绿** | 不动；等 guidog 复查 |
| phoc `#77` Support input-popup | 2019-09-20 | — | open，**0 notes** | 见 §4（phoc MR 裁决） |

## 3. 本轮新读到的 guidog 原文（12-02 当天，逐条）

### 3.1 phosh `#1165`（2026-12-02T10:54:58Z，`note_2953857`）— 唯一带"新要求"的一条

> "There's no such thing in iio-sensor-proxy's APIs. If you pick that up please make sure you do the
> hard work, your LLM doesn't seem to know enough about the APIs / patterns involved."
> "It certainly needs a separate layer-surface using the existing patterns."
> "That's two orthogonal things: a property being exposed on the rotation manager and the question
> whether this should be configurable. I'd say it shouldn't. If we need that later we'd make the class
> implementing the confirmation always return `TRUE`."
> "Note that the rotation code is a bit more subtle when to rotate the screen (e.g. device type,
> lockscreen, rotation-lock) so make sure you set up a proper test environment / add tests."

**可执行意见（4 条，全部对症我们提的原型）**

| # | 我们的原话 | guidog 的判断 | 必须改成 |
|---|---|---|---|
| 1 | "tilted ≥40° for ~300 ms" | iio-sensor-proxy **没有倾角/连续读数 API**，只有 orientation-change 事件 | 只能用 `OrientationChanged`(+`HasAccelerometer`) 的离散转变，或自己在客户端做滤波；不能写成 sensor 有 tilt 阈值 |
| 2 | "own layer surface vs 复用 top panel" | 必须**独立 layer surface**，且用既有 pattern（`PhoshLayerSurface`） | 独立 surface |
| 3 | "read-only `suggested-transform` property 还是 gsettings 开关" | 两件事正交；**不做可配置**（将来要就让 confirmation 类恒返回 TRUE） | 只加属性，不加 gsettings |
| 4 | （未提） | 旋转判定本身更微妙（device type / lockscreen / rotation-lock） | 必须补测试 + 明确测试环境 |

**处置 = 不动，且不带病回帖。** 理由：① 用户 2026-12-02 裁决「先把基线对齐，不急发新内容」；
② 我们的原型是 host-side 状态机（未上机），与 guidog 的四条要求全部冲突（尤其第 1 条是认知性错误）；
③ guidog 这条里已经出现对「LLM 不懂 API」的明确不信任 —— 此时再发一段解释只会加深印象。
**重开条件**（写进 `TASKS/`）：基线迁移阶段 1 完成 + 有一个跑在真机上的、基于 `OrientationChanged`
的最小实现 + 有 headless/单元测试。

### 3.2 phosh `#966`（2026-12-02T10:18:06Z，`note_2953836`）

> "Yes, apps can extend into the bottom bar area at some point once the e.g. GTK implements insets so
> they can make sure they don't put important content there. https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10314
> (the same is true for the top bar)"

**处置 = 归档为「等上游」。** 这是对「底栏 exclusive-zone 是否该去掉」的确认性回答：方向成立，但**前置条件在
GTK 侧**（insets 协议），不是 phosh 当前能改的。我们不提交补丁、不追问。

### 3.3 phosh `#1329`（10:19Z `note_2953838` + 10:30Z `note_2953848`）

两条已在上一会话处理：10:19Z = "Check what BengalOS does in its vm images"（我方 10:47Z 已更正 foot 的误判，
10:54Z 已回执「先全面核对再开新话题」）。10:30Z = 基线建议：

> "since you seem to base on Debian let me suggest to base your work either on plain Debian's meta packages,
> Mobian (mutable) or BengalOS (immutable) as otherwise you'll be going through lot of small details that
> are already fixed there."

**处置 = 这正是本轮主线**，见第 5 节。

### 3.4 stevia `#128`（10:27:05Z `note_2953842`，随后 BOT 关闭 issue）

> "As you're using a Debian based distro: See how this is handled in Mobian and BengalOS."

**处置 = 已被本机对账证实**：本机 OSK 双启动者的根因就是「`/usr/local/share/applications/sm.puri.OSK0.desktop`
压住了 alternatives 链接」+ gnome-session 与 `mobi.phosh.OSK.service` 两条启动路径（`PITFALLS/sessions/818`）。
发行版包的做法是 `Phosh-OSK` alternatives 只有一个 provider 生效 ⇒ 天然单启动者。**这属于基线问题，不属 stevia 代码问题** ——
guidog 的关闭是对的，我们不重开。

## 4. 三项裁决（用户交办）

### 4.1 phoc `zwp_input_popup_surface_v2` MR —— **暂不提，保持冻结**

- 现状：`patches-userland/phoc-ime-popup-20261129/` 三枚，基线真上游 `5180895`，`git am 3/3`，CI 口径已备
  （`archive/20261219-reports-old/phoc-input-popup-mr-prep-20261202.md`），随时可 push 到 `ssh://git@gitlab.gnome.org/xuqianhui1001/phoc.git`。
- 上游缺口是真实的：phoc `#77`「Support input-popup」自 **2019-09-20** 起 open、**0 条 comment**；
  wlroots 只存 rect 不转发，我们的 `archive/20261219-reports-old/phoc-text-input-relay-source-audit-20261202.md` 已把四段链路审计完。
- **但**：一旦现在提，审查者第一句必然是「为什么不在 Debian/Mobian 基线复现」——这与 guidog 对 #1329/#128 的两次回答同一个模板。
  且我们目前拿不出「在 Mobian 基线上这条链路确实断」的对照证据（本机是自编 phoc 0.59 + `/usr/local` overlay）。
- **裁决**：冻结到基线迁移**阶段 1（OSK 单启动者 + phosh/phoc 回官方包）**完成之后。届时若缺口仍在（大概率），
  用 Mobian 基线复现一次再提，MR 描述里直接写「reproduced on Mobian `phosh 0.46.x` / phoc `0.46.x`」。
  在此之前**不 push、不开 MR、不在 phoc #77 下留言**。

### 4.2 内核 `sm8250-widgets`（Srini **NAK** + Mark Brown subject 风格）—— **回一封撤件信（待批准）**

- 事实核对（上一会话已实证）：`widgets` 在上游只有 5 个 msm8916 板用，`qcom,sm8250.yaml` 无消费者 ⇒ **Srini 的 NAK 成立**。
- 我们的消费者是 elden 板 DT（未上游），所以这枚 binding 补丁**必须与板级 DT 系列成对提交**，不单投。
- 回信草稿已备：`out/mail-20261202/re-sm8250-widgets-withdraw.draft.txt`（173 词，首行 AI 披露，含可复现指针）。
- **裁决 = 发**（撤件 + 认领 Mark 的 subject 风格），但按项目硬线：**正文全文先呈用户，批准后才发**。
  全文逐字见附录 A，文件指纹 `sha256 94bde983…cfe715`。

### 4.3 内核 `m8-mdss-v6` 0001 丢了 Rob 的 `Acked-by` —— **补回（本地改件，不外发）**

- 依据：`<179433886406.1494254.12130093452944735192.robh@kernel.org>`（2026-11-10T19:27:44Z，v3 1/3 线程）。
- 动作 = 在 `patches/upstream/m8-mdss-v6-20261202/0001-*.patch` 的 `Signed-off-by:` **前**插一行
  `Acked-by: Rob Herring (Arm) <robh@kernel.org>`；**diff 本体零改动**（树 hash 不变）。
- 该枚尚未重投，所以补 tag 不影响任何已发内容；不触发 send-approval。
- **状态：本轮未执行**（交接 brief 明写「先不改件不发信」）。命令与验收见 §6 待办 3。

## 5. 主线的落点（基线对齐）

`archive/20261219-reports-old/device-desktop-stack-deviations-20261202.md` 已给出本机偏离全表；本轮并行在做的两件：

- `archive/20261219-reports-old/mobian-bengalos-desktop-baseline-20261202.md`（researcher 子代理在跑）：Mobian apt 源/meta 包、
  BengalOS 镜像形态、`Phosh-OSK` alternatives 三边实际取值、phosh-tour 首登触发。
- 迁移方案（父代理写，等上面那份落地）：分阶段 + 每阶段「动什么 / 丢什么补丁 / 验证命令 / 回滚」，
  第一优先 = **OSK 单启动者**（这是 guidog 两次点名的原案）。

判定基线对齐是否"真的对齐"的验收口径（先定，防自欺）：
1. `dpkg -S` 能解释 `/usr/bin/phosh`、`/usr/bin/phoc`、`/usr/bin/phosh-osk-stevia` 三个实际执行体（当前全部不能）；
2. `update-alternatives --query Phosh-OSK` 的 `Value` 指向 `dpkg -S` 可解释的路径；
3. `systemctl --user is-active mobi.phosh.OSK.service` 与 `ps -eo comm` 里的 OSK 进程数一致（不出现双启动者）；
4. 会话重启一次后 `journalctl --user -b` 无 `sm.puri.OSK0` 撞名记录。

## 6. 残留风险 / 待办

1. **扫描是快照**（11:10Z）。guidog 常在北京时间傍晚/夜间回帖（今天 15:22/18:18/18:27/18:30/18:54 CST 五条），
   24 h 内需再扫一次；复跑命令见 §1，全程只读。
2. `out/mail-20261202/` 里还有 3 份**未发**的回信草稿（`reply-0001-pcie-vdda-ack.txt`、
   `panel-4of4-reply-A/B.draft.txt`、`re-widgets-mark-brown.txt`）—— 与 §4.2 的撤件信不是同一封，
   是否还要发由用户决定；本轮不动。
3. `m8-mdss-v6` 1/3 的 yaml description 与 3/3 术语不一致（`[Low]` bot 提过），按「diff 零变化」口径未动；
   若要统一需另出一枚纯文案补丁 —— 需要用户裁口径。
4. `#1165` 若长期不回，guidog 不会催；但我们的原型与他的四条要求冲突，**不要在未改动的情况下再贴代码**。

## 附录 A：撤件信全文（待批准，逐字 = `out/mail-20261202/re-sm8250-widgets-withdraw.draft.txt`，44 行）

文件指纹：`sha256 94bde9835d97727442c97c29cd1b32ecbeee42ab94833517bb8d58d925cfe715`（44 行 / 173 词正文）。

```
To: Srinivas Kandagatla <srinivas.kandagatla@oss.qualcomm.com>,
    Mark Brown <broonie@kernel.org>
Cc: Liam Girdwood <lgirdwood@gmail.com>,
    Rob Herring <robh@kernel.org>,
    Krzysztof Kozlowski <krzk+dt@kernel.org>,
    Conor Dooley <conor+dt@kernel.org>,
    linux-sound@vger.kernel.org,
    linux-arm-msm@vger.kernel.org,
    devicetree@vger.kernel.org,
    linux-kernel@vger.kernel.org
Subject: Re: [PATCH] dt-bindings: sound: qcom,sm8250: document widgets
In-Reply-To: <7b3b306d-ca17-46db-8871-94df0c6a7509@oss.qualcomm.com>
References: <20261202003154.1321334-1-xiaqinghuan@mail.ustc.edu.cn>
 <7b3b306d-ca17-46db-8871-94df0c6a7509@oss.qualcomm.com>
 <e20ec8f8-e33a-44f2-beb2-e1198907da8a@sirena.org.uk>

Prepared with an LLM assistant; I verified every claim below.

Srini: NAK accepted, I withdraw this patch.

I audited the trees as you suggested.  "widgets" appears in exactly five
in-tree DTs, all msm8916 boards under qcom,apq8016-sbc-sndcard, where it
was introduced (msm8916-wingtech-wt88047.dts:229):

  grep -ln 'widgets' arch/arm64/boot/dts/qcom/*.dts
  -> alcatel-idol347:278, longcheer-l8910:276, wingtech-wt86518:57,
     wingtech-wt86528:98, wingtech-wt88047:229

No DT using qcom,sm8250.yaml declares it, so you are right that the patch
documents a property with no consumer in tree.

The consumer is the board I hit this on: sound node with

  compatible = "qcom,sm8750-sndcard", "qcom,sm8450-sndcard";
  widgets = "Speaker", "Left Speaker", "Speaker", "Right Speaker";

That DT is not upstream.  qcom,sm8250.yaml:157 sets additionalProperties:
false, so the node cannot pass dtbs_check while "widgets" is undocumented.
That is the whole motivation - the binding change belongs in the board
series that adds the consumer, not on its own.  I will carry it there and
cite the in-tree parser (sound/soc/qcom/common.c:198) in that submission.

Mark: agreed on the subject prefix, I will use "ASoC: dt-bindings:" for
the binding side next time.  Not resubmitting for that alone.
```

（未发送、未跑 `send-approval --request`；发出方式建议 `git send-email --in-reply-to=<7b3b306d-…@oss.qualcomm.com>` 走 USTC SMTP。）

## 3.5 【补充，2026-12-02T11:40Z 复核】我们在 `#1329` 犯了**第二处事实错误**（已证实）

`note_2953743`（08:04:49Z）里我方写过：

> "`phosh-tour` isn't packaged/installed in our image at all (`dpkg -l | grep phosh-tour` is empty)"

**这句是错的。** 设备实测（2026-12-02T11:35Z，只读）：

```console
# dpkg -l phosh-tour | tail -1
ii  phosh-tour  0.46.0-1  arm64  Short introduction to phosh on smartphones
# ls -l /etc/xdg/autostart/mobi.phosh.PhoshTour-first-login.desktop /usr/lib/systemd/user/mobi.phosh.PhoshTour-first-login.service
-rw-r--r-- 1 root root 511  3月31日  2025 /etc/xdg/autostart/mobi.phosh.PhoshTour-first-login.desktop
-rw-r--r-- 1 root root 220  3月31日  2025 /usr/lib/systemd/user/mobi.phosh.PhoshTour-first-login.service
# systemctl --user status mobi.phosh.PhoshTour-first-login.service | head -3
Loaded: loaded (/usr/lib/systemd/user/mobi.phosh.PhoshTour-first-login.service; enabled; preset: enabled)
# stat -c '%n mtime=%y' /home/xuqianhui1001/.config/phosh-tour/run-once
/home/xuqianhui1001/.config/phosh-tour/run-once mtime=2026-12-02 16:00:07 +0800
# journalctl --list-boots | tail -2
 0 a37d3acb… Wed 2026-12-02 16:00:03 CST …
```

⇒ 包**装着**、unit **enabled**、状态文件 `run-once` 是**本次开机后第 4 秒**（16:00:03 开机）产生的，
即 tour 在写下那句错的 4 分钟前刚刚跑过第一次（`ConditionPathExists=!%h/.config/phosh-tour/run-once`）。
最可能的成因：那句 `dpkg -l | grep phosh-tour` 是在**主机（x86）**而不是设备上跑的。

**处置 = 需要一条短更正**（草稿见附录 B），因为这是我们自己的事实性错误，与 foot 那次同类。
按项目硬线：**先呈用户，不发**。

> 影响评估：#1329 的结论（「tour 是官方给的 OSK 收起入口」）不变，更正只针对「我们镜像里没装 tour」这一句；
> 真正的本机问题因此降级为「tour 0.46 与 phosh 0.59 的 tour 内容是否覆盖手势」——属 P5 的验证项。

## 附录 B：`phosh #1329` 更正草稿（待批准，未发）

```
Correction to my earlier comment: phosh-tour *is* installed here (0.46.0-1)
and its first-login unit is enabled; `~/.config/phosh-tour/run-once` was
created by this very boot, so the tour did run. The `dpkg -l | grep phosh-tour`
output I quoted was wrong (I checked it again on the tablet after your last
message). Sorry for the noise.

So the tour is the answer on our side too. The one thing I still owe you is
whether the 0.46 tour text matches the OSK gestures we have in 0.59; I am
checking that myself, no action needed from you.
```

（约 70 词；只更正事实 + 不追问；不含 AI 披露的必要性：项目口径要求**所有**外发带披露，故定稿时补一行
`Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`）
