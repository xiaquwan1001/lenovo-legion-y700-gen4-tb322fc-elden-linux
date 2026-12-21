# `coresight@lists.linaro.org` 订阅定因：点完邮件确认，主页仍 non-member（2026-12-02）

> 只读调查（未点确认、未发信、未注册账号、未改 `versions/mail-subscriptions.tsv`）。
> 时间基准：`curl` 响应头 `Date: Wed, 02 Dec 2026 01:06:01 GMT`。
> 站点 = lists.linaro.org，Postorius **1.3.6** / HyperKitty **1.3.5**（页面 footer 原文 + `/confirm/` 报错页 footer 实证）。

---

## 0. 一句话结论

**「邮件确认」这一步在本部署上没有可用的落地入口**：linaro 的列表订阅确认信是 **Mailman core 模板**，正文只教「回信」或「`confirm <token>` 发到 `-request@`」（**信里没有网页 URL**）；即使拿到 web 确认页 `…/confirm/?token=…`，Postorius 1.3.6 的 GET 只渲染一个**只有隐藏字段、没有提交按钮**的表单（`TokenConfirmForm` 仅 `token` 一个 hidden 字段），accept 动作只发生在 POST。再加上 core 侧 **user 确认 token 寿命 3 天**（`pending_request_life: 3d`，11-27 发的 token 已于 11-30 失效），所以「点了链接 → 仍是 non-member」是必然结果，不是判据不足。
另外：本部署**不暴露 Mailman REST**（`/mailman/3.1/…`、`/mailman3/api/…`、`/rest` 全部 404），`subscription_policy` 只能靠站点登录后看页面，或靠下面 §1 的行为学推理。

**建议的唯一干净路径 = 登录 Postorius 后在列表页提交订阅表单**（`pre_verified=True, pre_confirmed=True`，绕开 3 天 token）。若列表策略是 `confirm_then_moderate`，这一步会明确回显「waiting for moderator approval」，那就转 `coresight-owner@` 求批准（§3.2 草案）。

---

## 1. 该列表的订阅策略

### 1.1 公开面能看到什么

| URL | HTTP | 原文/事实 |
|---|---|---|
| `https://lists.linaro.org/mailman3/lists/coresight.lists.linaro.org/` | **200** | 描述：`This list is owned and moderated by Linaro, but is available to anyone interested.`；owner 地址 `coresight-owner@lists.linaro.org` |
| 同上（订阅区） | 200 | `To subscribe or unsubscribe from this list, please log in first. / If you have not previously logged in, you may need to set up an account with the appropriate email address.` + `You can also subscribe without creating an account. / If you wish to do so, please use the form below.`（Email / Your name (optional) / **Subscribe** 按钮） |
| `https://lists.linaro.org/mailman3/lists/coresight.lists.linaro.org/settings/` | **302** → `/accounts/login/?next=…` | 设置页需登录，取不到 `subscription_policy` |
| `https://lists.linaro.org/postorius/lists/coresight.lists.linaro.org/` | **404** | 本部署 Postorius 挂在 `/mailman3/`，不是 `/postorius/`（11-27 报告里的前缀是错的） |
| `https://lists.linaro.org/mailman/3.1/lists/coresight.lists.linaro.org` | **404** | REST 不公开；另测 `/rest`、`/api`、`/mailman/rest`、`/mailman3/api/3.1/lists`、`/mailman3/rest` 均 **404** |

> **教训修正**：Postorius 1.3.6 的 `summary.html` 里，匿名用户分支**无条件**渲染匿名订阅表单（源码 `{% else %}` 分支，`summary.html:109-121`）。**所以「页面上有 Subscribe 表单」不能证明策略是 open**——11-27 报告据此推「开放订阅」不成立。

### 1.2 策略只能是 `confirm` 或 `confirm_then_moderate`（代码证据，非猜测）

Mailman core 的订阅工作流（`src/mailman/app/subscriptions.py`）：

```python
def _step_confirmation_checks(self):
    if self.mlist.subscription_policy is SubscriptionPolicy.open:
        self.push('do_subscription'); return
    if self.mlist.subscription_policy is SubscriptionPolicy.moderate:
        self.push('moderation_checks'); return      # 直接找 moderator，不发用户确认信
    ...
    self.push('send_confirmation')                  # confirm / confirm_then_moderate 才发确认信
```

而确认信的主题由 `_handle_confirmation_needed_events()` 硬编码：

```python
subject = _('Your confirmation is needed to join the '
            '${event.mlist.fqdn_listname} mailing list.')
```

**→ 我方 11-27 确实收到了这一标题的信（`archive/20261219-reports-old/coresight-list-subscribe-20261127.md` §0）⇒ 该流程走到了 `send_confirmation` 这一步 ⇒ `subscription_policy ∈ {confirm, confirm_then_moderate}`**（`open` 不发、`moderate` 也不发）。这是**推理**（代码 + 观测事实），但只有这两个可能值。

`confirm_then_moderate` 的语义（core 代码，`_step_do_confirm_verify`）：

```python
next_step = ('moderation_checks'
             if self.mlist.subscription_policy in (
                 SubscriptionPolicy.moderate,
                 SubscriptionPolicy.confirm_then_moderate,
                 ) and not self.invitation
             else 'do_subscription')
```

即：**用户确认完 → 还要 moderator 批准 → 批准前主页就是 non-member**；moderator 阶段的 pending 由 `_step_get_moderator_approval` 存下（`token_owner = moderator`，寿命 **180 天**），并给 `-owner@` 发 `list:admin:action:subscribe` 通知。

**结论：`subscription_policy` 到底是哪一个，公开面查不到（REST 与设置页都要鉴权）。** 唯一的路是 §2.3 的「登录后提交订阅表单」——两种策略的回显文案不同，一次就能定性。

---

## 2. 我方现在到底处于哪一态

### 2.1 确定的：不是成员

HyperKitty 全文检索（`/archives/search?mlist=coresight@lists.linaro.org&q=…`）：

| 查询 | 结果 |
|---|---|
| `q=xiaqinghuan` | **1 messages** —— 只有 James Clark 的 `Re: [PATCH 0/2] … CTCU and TPDA`（`/archives/list/coresight@lists.linaro.org/message/IGBZKEQ4GLR6QOGILYNP5HPMQ4JFNR4Z/`），正文是引用我们的 cover |
| `q="Qianhui Xu"` | **1 messages** —— 同上（我们每封信都有该 S-o-b） |
| `https://lists.linaro.org/archives/list/coresight@lists.linaro.org/2026/12/` | 200，但**没有**我们的 thread |

⇒ **v1/v2 六封信一封都没进列表归档**（只在 lore 与 James 的回信里可见），仍然被 held。而 held = 发件人非成员。**成员判定：否。**

> 注意：`archives/list/…/2026/12/` 页面本身几乎空（`thread-title` 只 3 处），说明 12 月至今该列表没有新归档贴——与「我们的 6 封仍在队列」一致，但**不能**据此判断列表是否活跃。

### 2.2 不确定的：是「pending」还是「从未成功申请」

- Postorius 的 pending 列表页 `…/subscription_requests` 只有 owner/moderator 能看；我方访问会 302 到 `/accounts/login/`。**公开面看不到自己的 pending 请求。**
- 判定「有 pending 请求」的官方 UI 判据（`postorius/views/list.py:293-303`）：登录后若**该 Django 账号下任一 `verified=True` 的邮箱**出现在 `mailing_list.requests` 里，`summary.html` 会渲染：

  > `You have a subscription request pending. If you don't hear back soon, please contact the list owners.`

  这一句出现 = pending 在；出现的是 `Subscribe to this list` 表单 = 没有 pending。

### 2.3 确认链接为什么没用（三条独立原因，都已被代码/HTTP 证实）

1. **链接形态本来就是坏的**。Postorius 1.3.6 的路由是 `^confirm/$` + **query 参数**（`postorius/urls.py:83`，`list_views.confirm_token`）。实测：
   - `GET …/confirm/abcdef0123456789` → **404**，页面 `Page not found`（Django 解析层没匹配，即 11-27 报告里那个 `/confirm/<token>` 形态根本不存在）；
   - `GET …/confirm/?token=deadbeef` → **404**，页面原文 `Something went wrong / HTTP Error 404: Token expired or invalid.`（这才是 token 层报错）。
2. **GET 不会订阅**。`confirm_token` 的 docstring 原文：*"This view allows confirming tokens sent via Mailman Core … This is an un-authenticated view and the authentication is done by assuming the secrecy of the token sent."* —— 即**不需要登录**（11-27 报告「必须登录态」是误判，当时的 404 是路由形态错，不是登录门槛）。GET 只 `render confirm_token.html`；只有 **POST** 才 `m_list.moderate_request(token, action='accept')`。
   而页面 `confirm_token.html` 只渲染 `{{ form }}`，`TokenConfirmForm` 定义（`postorius/forms/list_forms.py:1228`）**只有一个 `token` 隐藏字段，没有任何 submit 控件** —— 落到这页的用户「看到一句话，没有可点的按钮」。
3. **token 已过期/已被顶掉**。core 默认：`pending_request_life: 3d`（"Default length of time a pending request is live before it is evicted"）适用于 `token_owner=subscriber`；`moderator_request_life: 180d` 适用于 `token_owner=moderator`（`src/mailman/model/pending.py:95-98`）。11-27 的 user token 在 **11-30** 就失效；此后每次再 `-join` 会走 `_set_token()`，其中 `pendings.confirm(self.token)` **主动作废旧 token**（`subscriptions.py:147-156`）——这也解释了 `-request@` 那两次的 `No confirmation token found` / `Confirmation token did not match`。

> 待用户确认的一个细节：core 的订阅确认信模板 `list:user:action:subscribe.txt` 正文**没有任何 http URL**（只有 "replying to this message" 和 `confirm $token` → `$request_email`）。所以「邮件里的确认链接」到底是哪个 URL，需用户把那一行原文贴出来；若不是 `…/confirm/?token=…`，那它可能是站点注册信（`/accounts/…`）而非列表确认信。

### 2.4 附带的观测（供台账）

`v2` 三封也被 held 的同时，James Clark 仍给出 `Reviewed-by`（走 lore/Cc）——**订阅失败不阻塞评审，只阻塞「列表成员可见性」与 `-owner@` 的 pending 队列可见性**。

---

## 3. 下一步谁做什么

### 3.1 用户点哪里（推荐路径，一次定性 + 一次到位）

按顺序，全部用 `xiaqinghuan@mail.ustc.edu.cn`：

1. **登录**：<https://lists.linaro.org/accounts/login/?next=/mailman3/lists/coresight.lists.linaro.org/>
   （无账号则 <https://lists.linaro.org/accounts/signup/?next=/mailman3/lists/coresight.lists.linaro.org/>，按钮名 `Sign Up`；注册后会发验证信，**必须点开验证**——Postorius 只认 `verified=True` 的地址，未验证的地址既不算 pending 也不能当订阅地址）。
2. 回到 <https://lists.linaro.org/mailman3/lists/coresight.lists.linaro.org/>，看**页面中段**是哪种：
   - 出现灰底提示 **`You have a subscription request pending. If you don't hear back soon, please contact the list owners.`** → 状态 = **pending 等 moderator**，走 §3.2 发信。
   - 出现 **`Subscribe to this list`** 表单 → 当前**没有** pending（确认没生效/已失效）：选地址（或填 Email + 可选 Your name）→ 点 **`Subscribe`**。
3. 读回显（这一步同时**定死策略**）：
   - `You are subscribed to coresight@lists.linaro.org.` → 策略 = `confirm`（登录态 `pre_confirmed=True` 直通）；此时再回主页看订阅表里应出现 `Manage Subscription` / `Unsubscribe` 按钮，并可**顺手去 hyperkitty 让 moderator 放行 6 封 held 贴**。
   - `Your subscription request has been submitted and is waiting for moderator approval.` → 策略 = `confirm_then_moderate`，pending 已在 moderator 手里（寿命 180 天）→ 发 §3.2 的信催批。
4. **不要**再走 `-join@` / `-confirm+…@` / `-request@`（每发一次会顶掉上一个 token，且 user token 只有 3 天）。

> 代码依据：登录态订阅视图 `ListSubscribeView.post` 调 `subscribe(..., pre_verified=True, pre_confirmed=True)` 并按 `token_owner == moderator` 分支回显上面两句（`postorius/views/list.py:498-515`）；匿名表单 `ListAnonymousSubscribeView` 用 `pre_verified=False, pre_confirmed=False`（必然再发 3 天 token，`plist.py:537-545`）——这就是为什么**必须登录**订，而不是用页面下半的匿名表单。

### 3.2 要发的信（若卡 moderator；草案，8 行正文）

```
To:      coresight-owner@lists.linaro.org
Subject: Subscription request pending for xiaqinghuan@mail.ustc.edu.cn

Hi,

I am Qianhui Xu (xiaqinghuan@mail.ustc.edu.cn). I sent a two-patch series on
27 Nov, "coresight: add missing MODULE_DEVICE_TABLE() for CTCU and TPDA"
(v2 on 28 Nov), and all six mails are still held as "awaits moderator
approval", so the list itself has not seen them (lore and James Clark did).

Could you check your pending-requests queue for a subscription request from
xiaqinghuan@mail.ustc.edu.cn and approve it? I have already completed the
e-mail confirmation step the list sent me, but the list page still shows me
as a non-member, so I may be sitting in your queue.  If you would rather vet
subscribers first: I do mainline Linux bring-up for an SM8750 phone
(Lenovo Y700, TB322FC) and the series already has James Clark's Reviewed-by;
I am happy to answer anything before you approve.

Thanks,
Qianhui Xu
```

（发送前按项目口径：issue/回信类不在此轮 send-approval 闸内，但深度求稳妥可先跑 `scripts/send-approval.sh --request`；本报告不代发。）

---

## 4. 复现命令清单（全部只读，`timeout -k 10 60`，默认代理）

```sh
T='timeout -k 10 60'
# 1) 列表页（200）+ 订阅区文案
$T curl -sS https://lists.linaro.org/mailman3/lists/coresight.lists.linaro.org/ -o /tmp/info.html -w '%{http_code}\n'
grep -o 'log in first\|without creating an account' /tmp/info.html

# 2) 前缀/REST 探测（应全 404；/settings/ 应 302→login）
for p in /postorius/lists/coresight.lists.linaro.org/ /mailman/3.1/lists/coresight.lists.linaro.org \
         /rest /api /mailman3/api/3.1/lists /mailman3/rest \
         /mailman3/lists/coresight.lists.linaro.org/settings/ ; do
  printf '%-58s ' "$p"; $T curl -sS -o /dev/null -w '%{http_code} %{redirect_url}\n' "https://lists.linaro.org$p"
done

# 3) 确认 URL 的两种形态（证明路径形态不存在 / token 层报错文案）
$T curl -sS -o /dev/null -w '%{http_code}\n' 'https://lists.linaro.org/mailman3/lists/coresight.lists.linaro.org/confirm/abcdef0123456789'   # 404 Page not found
$T curl -sS 'https://lists.linaro.org/mailman3/lists/coresight.lists.linaro.org/confirm/?token=deadbeef' | grep -o 'HTTP Error 404: Token expired or invalid.'   # 404

# 4) 归档侧：我们是否入档（应各 1 messages，且都为 James Clark 的 Re:）
for q in xiaqinghuan '%22Qianhui+Xu%22'; do
  printf '%s -> ' "$q"
  $T curl -sS "https://lists.linaro.org/archives/search?mlist=coresight@lists.linaro.org&q=$q" | grep -o '[0-9]\+ messages\?' | head -1
done
$T curl -sS https://lists.linaro.org/archives/list/coresight@lists.linaro.org/2026/12/ -o /tmp/dec.html -w '%{http_code}\n'

# 5) 上游代码/文档（判据来源，全部 200）
$T curl -sS https://gitlab.com/mailman/postorius/-/raw/1.3.6/src/postorius/views/list.py -o /tmp/plist.py
$T curl -sS https://gitlab.com/mailman/postorius/-/raw/1.3.6/src/postorius/urls.py -o /tmp/urls.py
$T curl -sS https://gitlab.com/mailman/postorius/-/raw/1.3.6/src/postorius/templates/postorius/lists/summary.html -o /tmp/summ.html
$T curl -sS https://gitlab.com/mailman/postorius/-/raw/1.3.6/src/postorius/templates/postorius/lists/confirm_token.html -o /tmp/ct.html
$T curl -sS https://gitlab.com/mailman/postorius/-/raw/1.3.6/src/postorius/forms/list_forms.py -o /tmp/lf.py
$T curl -sS https://gitlab.com/mailman/mailman/-/raw/master/src/mailman/app/subscriptions.py -o /tmp/subs.py
$T curl -sS https://gitlab.com/mailman/mailman/-/raw/master/src/mailman/model/pending.py -o /tmp/pend.py
$T curl -sS https://gitlab.com/mailman/mailman/-/raw/master/src/mailman/config/schema.cfg -o /tmp/schema.cfg
$T curl -sS 'https://gitlab.com/mailman/mailman/-/raw/master/src/mailman/templates/en/list:user:action:subscribe.txt'
grep -n 'pending_request_life\|moderator_request_life' /tmp/schema.cfg   # 3d / 180d
```

---

## 5. 证据分级与残留不确定

| 结论 | 证据级别 | 置信 |
|---|---|---|
| 本部署 = Postorius 1.3.6 / HyperKitty 1.3.5 | 直接（页面 footer 原文） | 高 |
| 确认 URL 是 `/confirm/?token=`，路径段形态不存在 | 直接（源码 + 两种 404 的**不同页面文案**） | 高 |
| confirm 视图**不要求登录** | 直接（源码 docstring 原文） | 高 |
| GET 不落库，POST 才 accept；且页面无 submit 控件 | 直接（源码 + 模板 + 表单定义） | 高（「因此用户点不动」是解释/推理） |
| user token 3 天 / moderator token 180 天 | 直接（`schema.cfg` 注释 + `pending.py` 分支） | 高 |
| `subscription_policy ∈ {confirm, confirm_then_moderate}` | **推理**（core 代码分支 + 我方确收确认信） | 中高（无法读到实际值） |
| 我方非成员 | 直接（归档检索 1 条命中，且是别人的回信） | 高 |
| 我方是否已有 pending 请求 | **取不到**（需登录；pending 页仅 owner/moderator） | — |
| 确认信里到底有没有 http 链接 | **取不到**（core 模板无 URL；linaro 若覆盖模板则不可见）→ 需用户贴原文 | 低 |

**残留风险**：① 若 linaro 侧覆盖了确认信模板、那封信里确有 `/confirm/?token=…` 链接，则「用户点了没反应」的原因是 §2.3 的第 2/3 条（无按钮 / 已过期），结论不变；② 若那封信其实是**站点注册确认**而非列表订阅确认，则 §1.2 的策略推理要重做——判定方法是让用户贴出那封信的 Subject 行原文（core 的三条硬编码主题互斥：`…to join…` / `…to leave…` / `You have been invited to join…`）。

---

## 6. 2026-12-02T01:42Z 进展（用户登录后实测 + 催批信已发）

| 项 | 结果 | 证据 |
|---|---|---|
| 策略定性 | **`confirm_then_moderate`**（pending 在 moderator 队列） | 用户登录态列表页回显原文：`You have a subscription request pending. If you don't hear back soon, please contact the list owners.`（本报告 §3.1 第 2 步的判据命中） |
| 账号邮箱 | 已验证（Django 账号层） | 用户同会话反馈「您已确认e-mail地址 xiaqinghuan@mail.ustc.edu.cn」 |
| 我方会员态 | 仍非成员（pending） | 同上回显；prev §2.1 |
| 催批信 | 已发 | To `coresight-owner@lists.linaro.org`，MID `<20261202014243.4150198-1-xiaqinghuan@mail.ustc.edu.cn>`，`Result: 250`；正文 `out/mail-20261202/subscribe-request-coresight-owner.txt`，日志 `out/mail-20261202/logs/sent-subscribe-coresight-owner.txt`，报备 `out/mail-20261202/SENT.md` §8 |

**盯的判据（通过后一次性核）**：
1. 订阅获批 = INBOX 收到 Welcome 回执（`Welcome to the "coresight" mailing list`）或列表页出现 `Manage Subscription` / `Unsubscribe`。
2. 6 封 held 放行 = `https://lists.linaro.org/archives/search?mlist=coresight@lists.linaro.org&q=xiaqinghuan` 的命中数由 **1**（现查，仅 James Clark 的回信）升到 ≥4，且 11 月的 thread 出现在 `/archives/list/coresight@lists.linaro.org/2026/11/`。
3. 两项都成立后，才把 `versions/mail-subscriptions.tsv` 的 coresight 行从 `unknown` 改成 `confirmed`（附回执 UID 或归档命中 URL）。
