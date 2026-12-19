# T79 ② 历史回帖逐条归档：数字结论（T79，2026-11-30T14:3xZ UTC）

> Lane 交付物。姊妹文件 = `patches-userland/upstream/review-log.md`（重写后为「A 历史 5 条 + B 逐条 12 行」）。
> 全部事实来自 GitLab API **只读 GET**（无写操作、无评论、无 MR、无邮件）。
> 文件名按派单给定 `20261201`；实际生成时间 = **2026-11-30T14:31Z**（本机时钟）。

---

## 0. 结论（先看三行）

1. **盘面比派单估计小**：5 个 `World/Phosh/*` 仓 + fd.o `wayland-protocols` 里，我方 authored 对象 **11 个**（8 个有正文 note + 3 个 note-less），
   我方**正文回帖 12 条**（不是 30+），总 9821 字符、中位 **745**、最长 **2442**（`stevia!344`）。fd.o wayland-protocols：**0 对象 / 0 note**（HTTP 200）。
2. **12 条回帖只换来 3 条维护者回复**（25%），其中 **2 条是负评**（"I can't reproduce this" / "lead us down the completely wrong path"）。
   换回率最低的两条正是我们**最长**的两条（2442、2015 字符）——长度与「被回应」负相关，这是本轮最硬的可执行读数。
3. 我方口径的纠正频次榜首 = **人工把关 / AI 腔 / 先问后写（5/11 对象）** + **过长（4/11）**，技术判断类（复用/测试/命名）各只有 1。
   即：被点名的不是代码水平，是**呈现方式 + 落点顺序**。

---

## 1. 盘面（现取，`author_username=xuqianhui1001`，`state=all`）

| 项目 | authored MR | authored issue | 有我方正文 note 的对象 | 我方正文 note 数 |
|---|---|---|---|---|
| `World/Phosh/phosh` | 2（`!2005` opened、`!2013` closed） | 0 | 1（`!2005`） | 3 |
| `World/Phosh/phoc` | 2（`!820` merged、`!829` Draft） | 0 | 2（`!829`、`#125` 第三方 issue） | 3 |
| `World/Phosh/phosh-mobile-settings` | 0 | 1（`#143` opened） | 0 | 0 |
| `World/Phosh/stevia` | 1（`!344` closed） | 1（`#127` opened） | 2（`!344`、`#127`） | 5 |
| `World/Phosh/gmobile` | 1（`!131` opened） | 0 | 1（`!131`） | 1 |
| `gitlab.freedesktop.org/wayland/wayland-protocols` | **0** | **0** | 0 | 0 |
| **合计** | **6** | **2** | **9**（+`#125` 为载体） | **12** |

- fd.o 侧：`merge_requests` 与 `issues` 两次 GET 都是 **HTTP 200 + `[]`**；另对 `updated_after=2026-09-01` 的 **53 MR / 26 issue** 逐条拉 note，
  **无一条**我方 authored ⇒ 不是「不可达」，是「确实没有」。（本 lane 未遇 401/403。）
- 完整性双重校验：① 用 `/users/176517/events` 交叉比对（40 条事件，覆盖 2026-10-18 建 fork 至今）；② 对 5 仓 `updated_after=2026-09-01` 的
  全部 MR/issue 逐条拉 note 找「非 authored 但被我方评论」的对象 ⇒ **仅多出 `phoc#125`**（既有的 `!829` 已覆盖）。故 9 对象 = 上限，不会再增。

## 2. 我方回帖的长度分布（12 条，归一后字符）

| 统计 | 值 |
|---|---|
| 总字符 / 条数 | **9821 / 12**（均 818） |
| 中位 | **745** |
| 最长 | **2442**（`stevia!344` 11-29 09:02，「复现路径」） |
| 次长 | **2015**（`phoc#125` 11-28 01:55，用户态绕过实测） |
| 最短 | **50**（`stevia!344` 11-30 12:06，「moving this to an issue to confirm placement first」） |
| ≤350 字符的条数 | 4（92 / 50 / 146 / 319） |

**与维护者对「噪声」的可接受度对照**：`archive/20261219-reports-old/upstream-verbosity-targets-20261130.md` 给的 merged 常态 = 186–190 字符 / 4 行。
⇒ 我方回帖中位 = 常态的 **≈4×**，最长 = **≈13×**。这解释了为何连「技术上是好数据」的 note（`phoc#125` 2015 字符的实测）也被回「不是这里的问题」。

## 3. 维护者回复换回率（decision-relevant）

| 我方 note | 字符 | 之后有无维护者回复 |
|---|---|---|
| `stevia!344` 11-29 09:02 | 2442 | ✅ 1 条（负评："I can't reproduce this"） |
| `phoc#125` 11-28 01:55 | 2015 | ✅ 1 条（"not the phoc code but the toolkit/protocol integration"） |
| `phosh!2005` 11-27 08:24 | 1143 | ❌ **无** |
| `phoc!829` 11-28 09:42 | 812 | ❌ 无 |
| `stevia#127` 11-30 13:24 | 831 | ✅ 1 条（负评："lead us down the completely wrong path… be more careful"） |
| 其余 7 条（≤860） | 50–860 | ❌ 无 |

- 3 条回复里 **2 条是否定**、1 条是**换落点**（`phoc#125` → 协议层）；**0 条**是"这样做可以/继续"。
- 唯一被正面收口的是 `phoc!820`：**不是靠回帖**，而是维护者自己代改后 merged（`review-log.md` A 表第 1 行）。

## 4. 频次表（维护者口径，按命中对象数；11 对象全集 = B 表 9 + A 表 note-less 2）

| 类别（沿用 `scripts/upstream-context-mining.py` `CATEGORIES`） | 命中对象 | 占比 | 对象 |
|---|---|---|---|
| **人工把关 / 先问后写 / AI 腔** | **5** | 45% | `phoc!820` `phosh!2005` `phoc!829` `gmobile!131` `phosh!2013` |
| **过长 / 噪声** | **4** | 36% | `phoc!820` `phosh!2005` `gmobile!131` `phosh!2013` |
| **归属 / 层级** | **3** | 27% | `phoc!829` `phoc#125` `phosh!2013` |
| 提交信息规范（DCO/`Fixes:`/跟仓内风格） | 3 | 27% | `phoc!820` `phoc!829` `gmobile!131` |
| 缺证据（复现 / 最小例） | 2 | 18% | `stevia!344` `stevia#127` |
| 复用现有框架 | 1 | 9% | `phoc!820` |
| 缺测试 / CI | 1 | 9% | `phoc!820` |
| 命名/风格一致 | 1 | 9% | `phoc!820` |
| 动机先行 | 0 | 0% | — |
| 别加 workaround / 修根因 | 0 | 0% | — |

### 我方最常犯 3 类（各附 1 个例子 URL）

1. **人工把关 / 先问后写 / AI 腔（5 对象）** — 例：<https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2013>
   逐字：「you need to really **put a human in the loop** and **cut down on the noise** … You'd also be better off **asking *first***」
2. **过长 / 噪声（4 对象）** — 例：<https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/820>
   逐字：「please make this **less verbose (is it AI created?)** … it also seems you left the "old way" … needs to be fixed too」
3. **归属 / 层级（3 对象）** — 例：<https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/829>
   逐字：「there is **no concept of "back" in Linux**. You need to establish that on a **Wayland protocol level/toolkits first**」
   （并列第 4 = 提交信息规范 3 对象，见 `phoc!820`/`gmobile!131`；它是**流程硬门**，不是判断题。）

> 与全仓第三方样本对照（`archive/20261219-reports-old/upstream-context-mining-20261130.md` §0.2：归属 17 / commit_msg 10 / 证据 6 / 复用 5）：
> **全仓榜首「归属」在我方只是第 3**，我方独有地集中在「AI 腔 + 过长 + 人工把关」这一组 —— 说明我们被打上的标签是**贡献者风格**，
> 而不是「不懂这个代码库」。

## 5. 正则 vs 人工复核（诚实差异，2 处）

| 对象 | 正则给的类别 | 人工判定 | 依据 |
|---|---|---|---|
| `stevia!344` | `evidence`（命中 "reproduce"） | **归属/根因错位 + 缺证据** | 「**the bug is elsewhere though** … how do you get into this situation?」（"elsewhere" 不在 placement 正则里，属漏检） |
| `phoc#125` | `placement` | 同 | 我方 2015 字符实测 note 被回「not the phoc code but the toolkit / protocol integration」 |

- 也记录一处数据坑：`phoc#125` 的 2020–2023 历史 note 在 GitLab 迁移后**全部署名 `guidog`**（正文里带 `*By Adrien Plazas on …*`），
  所以「维护者 note 计数」会把别人的话算到 guidog 名下；本报告的不计入项（历史 note）已在 B 表外处理。

## 6. 建议（可执行，投前/回帖时用）

1. **回帖硬线 350 字符**（对齐 merged 常态 186–190 的 2× 上限）。12 条里 ≤350 的 4 条**没有一条**引来负评；>800 的 5 条里 3 条被负评。
   超长内容一律落到文件/链接（`reports/…`）或在 issue 里贴一次，不在 MR 线程里展开。
2. **第一条回帖只做一件事**：要么「照做并给 SHA」，要么「同意 reframing，我去 X 层问」。`stevia!344` 的 860 字符让步贴是本轮唯一被默认接受的形态。
3. **复现类主张前面加"自检"一句**：`stevia#127` 被指「claiming it happens always… please be more careful and check yourself」——今后「always/never」类断言必须先跑一次最小 client
   （维护者直接给了靶子：`stevia` 的 `entry.py` + `WAYLAND_DEBUG`）。
4. **落点先问**：`phoc!829` / `stevia!344` / `phosh!2013` 三条都栽在同一处（组件/层），共 3/11。新功能先在既有 issue 里贴三句式问路（技能 §2 模板），拿到倾向再写码。
5. **每条回帖后立刻在 `review-log.md` B 表追加 1 行**（时间/字符/维护者后续/结论），`字符数` 一栏用 `len(strip(body))` 现算——
   这条正是本轮暴露的「没有台账就看不到中位 745」的根因。
6. **不要再把「30+ 条回帖」当既有事实引用**：实测 12 条。真值以本文件 §1 表格为准（`review-log.md` 头部亦有复算命令）。

## 7. 局限

- 事件 API 只回溯到 2026-10-18（我方 fork 建立日），**理论上前于此的回帖不可见**；但 `author_username` + `state=all` 与我方 authored 对象清单一致（最早 `!820` 10-18），
  且账号 `xuqianhui1001`（id 176517）在该 5 仓无更早 authored 对象 ⇒ 判断为无遗漏（**推断，非直接证据**）。
- 未覆盖：Codeberg `Phosh/phosh-dev-site`（政策文档仓）、`wayland-devel` 邮件列表、非 `World/Phosh` 的 GNOME 仓 —— 均不在本 lane 派单范围。
- 「维护者」= 作者 ≠ 我方且非 bot，是近似（第三方贡献者的同类意见也会被计入），与 `upstream-context-mining` 口径一致。
