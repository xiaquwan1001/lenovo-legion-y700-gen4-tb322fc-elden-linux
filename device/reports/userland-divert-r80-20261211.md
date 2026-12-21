# 用户态 divert/hold 逐件分流（r80 lane C，2026-12-11）

> 角色 = lane C `userland-divert`。边界：零设备（禁 ssh/adb/fastboot）、零外发、不改 `patches-userland/`、不改源码树与 SSOT。
> 用户 2026-12-11 17:5x 裁决「停止下游改动」⇒ 本轮只做**分流判定与上游化备料清单**，不执行任何投递/重打包。
> 机器可读台账 = `out/userland-divert-r80/divert-decisions.tsv`（15 行 × 7 列）；API 现查原始件 = `out/userland-divert-r80/api/`。

## 0 数字先行

| 项 | 读数 |
|---|---|
| 分流行数 | **15**（≥12 达标），每行 7 列 |
| 判定分布 | **等上游版本 10 ／ 上游可投 3 ／ 永久本地 2**（Mesa 为已撤对照行，计入等上游版本） |
| 现查命中 | **23 次 HTTP 200**（2026-12-11T12:27Z 起，全部落盘 `api/`；含 1 次空结果 juicer-search、4 次 gh api） |
| 反爬读数 | **429 = 0 次**；**406 = 20 次**（全部集中在 GitLab「单对象 MR 端点」`/merge_requests/<iid>`，改用 `?iids[]=` 列表端点后全 200 —— #866 口径的补充：列表端点可用、单对象端点恒 406） |
| 现查新事实（推翻旧账 3 处） | ① phoc **!830 = closed 未合**（12-10，此前口径「opened 等评审」）② stevia **!344 = closed 未合**（11-30）③ phosh **!2013 = closed**（此前 U2 称「在飞」）；另 iio **MR !415（created 2026-08-29 / 最后活动 12-07，已挂 3.5 个月）**修同一 claim 竞态 |
| 台账 URL 覆盖 | divert-decisions.tsv 修订后 **14/15 行带完整 URL**（唯一无 URL 行 = elden-* 胶水，其「无上游」是判定构成性事实）；在役 sha 一律完整 64 位（仅 phosh 行有报告在案全值）或「未现查 + 来源报告路径」，零截断形式 |
| 最高风险件（一句） | **phoc divert**：合成器 = 输入解析面，hold 不收发行版安全更新，且其 10 枚补丁里上游已收的只有 !828（0.60 里程碑）一件 —— 这是全表唯一「hold 住安全更新 + 补丁面最大 + 上游合入最慢」三重叠加的件 |

## 1 逐件分流表（= divert-decisions.tsv 的判读版）

判据口径：上游现态全部**本轮现查**（URL + 时点在 TSV 证据列）；在役 sha 因设备不可用标「未现查」，引最近报告。

| # | 件 | 判定 | 一句话理由（详见 TSV 行） |
|---|---|---|---|
| 1 | `/usr/bin/phoc`（divert+hold，10 枚补丁面） | 等上游版本 | 上游 v0.59.0 后无新 tag；!828（0.60）在飞；!830 已 closed；其余 8 枚未投。divert 只能随逐件合入减面 |
| 2 | `/usr/libexec/phosh`（elden7 hold） | 等上游版本 | T120 同区已被上游 !2017（merged 12-03）覆盖 ⇒ v0.60 发布即撤 shim；T115 两枚转 resend 候选 |
| 3 | phosh-common（elden7 hold） | 等上游版本 | 与 #2 同源包，同批退役 |
| 4 | `/usr/bin/phosh-osk-stevia`（divert+hold） | **永久本地** | layout/rime 7 件是 zh_CN 输入行为语义包，!344 被 close = 维护者意向信号；divert 只能拆分退役（code 等上游 + data 转 packaging deb） |
| 5 | iio-sensor-proxy 3.9-3elden（hold） | 等上游版本 | cross-suite pin（trixie 无 SSC 版）；撤 hold 前 3 补丁必须先处置 + 上机复验 |
| 6 | iio 0001 claim-race | 等上游版本 | **查重命中 MR !415**（janbrummer，created 2026-08-29 / 最后活动 12-07，已挂 3.5 个月，Fixes #437）= 同根因在飞 ⇒ 不投，等合入 |
| 7 | iio 0002 deadband/限频 | **上游可投** | 100 MR + 100 issue 落盘 grep 零同修法；#407（光感抖动）closed 无修复 = 需求在案无人接 |
| 8 | iio 0003 中位数+EMA 平滑 | **上游可投** | 同上；建议与 0002 合成一个系列投；备选形态 = 可配置参数（策略类过三问门） |
| 9 | libssc2/libssc-bin 0.4.4-2.1（hold） | 等上游版本 | 在役件 = Debian 官方包**零 delta**；退役 = 基线切 forky（T88 决策 1）后 unhold，机检 `apt-cache policy` 候选来自默认 suite |
| 10 | `/usr/local/bin/hexagonrpcd-patched` | 等上游版本 | 上游 PR #21（fwrite/fremove stub）open 未合、issue #29 同根因 open；我方 87 行补丁是 #21 停滞 >90 天的替补。**附带发现：台账盲区（不在 local-bins.tsv，U7 建议收口仍成立）** |
| 11 | Mesa 两条 divert | 等上游版本（**已撤，对照行**） | 2026-12-11 已用「内核 chip-id 回 7.3.6 基线」路线闭环；机检判据与 26.3.1 路线并列留档 |
| 12 | `/usr/local/bin/elden-*` 胶水族 | **永久本地** | 三问门全过：上游无概念/不会收/无替代；风险在输入面（uinput/IME 焦点），T114/T128 已证其回归路径 |
| 13 | droid-juicer `lenovo,elden.toml` | 等上游版本 | !46 opened、can_be_merged、**9 天零移动**（gitlab.com 现查）；merged + release >0.4.3 后本地 toml 降为备份 |
| 14 | pipewire SBC channel-mode | **上游可投** | 无本机件；唯一闸 = H29（fd.o 反垃圾 409 captcha，须用户浏览器发）；查重（12-09）无撞车，1.6.12 现查无已修信号 |
| 15 | gmobile elden 面板数据 | 等上游版本 | !131 已 merged，但 v0.7.5（11-05）仍是最新 tag = **未发版**；发版 + Debian 跟进后撤本机件 |

## 2 为什么 0002/0003 可投、0001 不投（本轮查重方法）

- 方法：GitLab 搜索接口未认证 ≈30 次即 429（T109 坑②）⇒ 改为**全量列表落盘 + 本地 grep**：
  `api/iio-mrs.json`（100 条）+ `api/iio-issues.json`（100 条）按 `claim|race|deadband|smooth|rate|light|hysteresis|median` 正则筛选。
- 命中：MR !415（claim race，与我们 0001 同根因，已带 Fixes #437；created 2026-08-29 / 最后活动 2026-12-07，已挂 3.5 个月——L0 复核更正）⇒ 0001 判「等上游版本」；
  issue #407（光感抖动）closed **无修复无 MR** ⇒ 0002/0003 无撞车且需求在案 ⇒ 「上游可投」。
- 投递前置（不在本轮执行）：外发审批（用户放行）+ 三问门（限频/平滑属策略，须先 issue 说明理由、备选「可配置参数」形态）。

## 3 在役补丁 ↔ 上游可投对应表

### 3.1 已投递（有 MR/issue 号；**两枚本轮现查发现已 closed**）

| 在役补丁 | 上游落点 | 现查状态（2026-12-11） | 处置 |
|---|---|---|---|
| phoc T114 tap（activate on tap） | phoc issue #436 + **MR !830** | **closed 未合**（12-10） | 读 close 理由后定：重投（换 issue 形态先问）或放弃；在役件保留 |
| stevia keypad backspace | stevia issue #127 + **MR !344** | **closed 未合**（11-30） | 同上；!344 close 是 stevia divert 判「永久本地」的意向证据 |
| phosh monitor power-save | phosh **MR !2005** | open（updated 12-05，guidog inline 评审未回） | 等评审；发信冻结解除后跟进应答（备料 = patches-userland/phosh-2005-review-20261201/） |
| phoc edge-swipe 返回手势 | phoc **MR !829**（Draft，挂 #125） | open（11-28） | 等 #125 结构性结论；备料 = reports 同区 rewrites/phoc-829.md |
| gmobile elden 面板 | gmobile **MR !131** | **merged**，未发版（v0.7.5 仍最新） | 等发版；期间本机数据件留役 |
| droid-juicer elden 配置 | droid-juicer **MR !46**（gitlab.com） | open、can_be_merged、9 天零移动 | 按 D10 口径只记不催 |
| pipewire SBC | fd.o **issue**（草稿备料） | 未发（H29 captcha 闸） | 用户浏览器一键发 issue-draft.md 原文 |
| hexagonrpc registry 写支持（87 行草稿） | 未投；上游同题 = issue #29/#19 + **PR #21** | #29/#21 均 open（gh api 现查） | PR #21 停滞 >90 天才考虑投我方版；否则纯等 |

### 3.2 resend 候选（未投、备料在案；按「停止下游改动」本轮零投递动作）

phoc：honor-any-mode、syncobj advertise、ime-popup ×3（mr-draft 挂 #77）；
phosh：reclaim 0002/0003、report-supported-scale、appmenu 0001、T115 alt-tab/MRU 两枚；
pms：apps-panel（需 rebase 0.59）；stevia：pipe-empty-stdout（1 行真 bug fix，最易投）、zh_CN po；
iio：0002 + 0003（本轮升级为可投，见 §2）。
各件的机检判据（tag 树 grep 符号/字符串）已在 `out/patch-repartition/desktop-stack.tsv` 对应行，本轮不重复。

### 3.3 纯本机（permanent，不投）

stevia layout/rime 7 件；phosh docked-osk + swipe-away（**作废件，永不投**，H41 判词）；
T126-B 位移+方向（保留在役不追改）；elden-* 胶水族、waydroid-haptics-aidl、waydroid-sensord-udp、elden-vibration-overlay。

## 4 现查台账与复跑命令

```sh
# 全部落盘 out/userland-divert-r80/api/（fetch.sh = curl -6 --noproxy '*' + timeout -k 5 30）
./fetch.sh phoc-mrs-open 'https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphoc/merge_requests?state=opened&per_page=100'
./fetch.sh phoc-mr828b  'https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphoc/merge_requests?iids%5B%5D=828&iids%5B%5D=830'   # 单对象端点 406 的绕法
./fetch.sh iio-mrs      'https://gitlab.freedesktop.org/api/v4/projects/hadess%2Fiio-sensor-proxy/merge_requests?per_page=100&state=all'
timeout -k 5 30 gh api repos/linux-msm/hexagonrpc/pulls/21 --jq '{state,merged_at}'
timeout -k 5 30 curl -6 -sS --noproxy '*' 'https://gitlab.com/api/v4/projects/mobian1%2Fdroid-juicer/merge_requests?iids%5B%5D=46'
timeout -k 5 30 curl -sS 'https://sources.debian.org/api/src/libssc/'
# 本地查重（避 429）
grep -iE 'deadband|smooth|median|rate' <(python3 -c "import json;[print(m['title']) for m in json.load(open('api/iio-mrs.json'))]")
```

网络读数：406×20（单对象 MR 端点，`/merge_requests/<iid>` 形态，iids[] 列表端点全 200）；429×0；
404×3（stevia 项目名两猜错——真名 `World/Phosh/stevia`；juicer 首猜 freedesktop 错——真址 gitlab.com）。

## 5 未做与下一步

**未做（含原因）**：① 全部投递/重投动作（用户裁决「停止下游改动」+ 零外发）；② 设备侧在役 sha 现查（设备不可用，全部标未现查）；③ !830/!344 的 close 理由取证（属 GitLab 网页评论区，API 列表未含 note 正文，下一轮可 `notes` API 补）；④ hexagonrpcd-patched 登记进 local-bins.tsv（改 SSOT 之外的 versions 台账非本 lane 白名单，仅重申 U7 建议）。

**下一步（可执行）**：
1. 取 !830/!344 的 close 评论（GitLab notes API，只读）⇒ 决定两枚是否换形态重投（这是 phoc/stevia 两件 divert 退役路径上唯一的上游变量）。
2. iio 0002+0003 合成系列备料（issue 先行说明策略理由），走 send-approval 排队。
3. H29（pipewire issue）仍是用户一键动作；hexagonrpc PR #21 与 droid-juicer !46 设 90 天/30 天复核闹钟。
