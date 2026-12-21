# 提 MR 前先查的历史诉求台账（phosh / phoc / phosh-mobile-settings，2026-11-30）

> 工单 J｜**只读研究**：全程只做 GitLab REST GET（`gitlab.gnome.org`，走 `127.0.0.1:7890`），
> 零写上游、零 commit（本文件外仓内其它文件一字未改；`git status` 的既存改动不属本轮）。
> 动机：本学期已发生过一次重复劳动 —— `phoc#125`「Have a back gesture to close dialogs」**自 2020-04-09 一直 open**，
> 我们 2026-11-28 又开了一条独立 Draft `phoc!829`（同一需求）。本台账把「哪些诉求上游早有人提过」变成可查的数。
> 参考时点：`date -u` = **2026-11-30T08:35Z**（年龄一律相对此日计算）。

---

## §0 三个数字（先给答案）

| 数字 | 值 | 口径 |
|---|---|---|
| **open issue 总数** | **465** | 三仓 `state=opened`：phosh **290** + phoc **134** + phosh-mobile-settings **41** |
| **长期 open** | **223** | 年龄 **>365 天** 且 `related_merge_requests` 为**空**（即既老、又没有任何 MR 挂靠） |
| **与我们 MR/计划主题重叠** | **17** | 7 组主题在标题+正文命中后人工复核，去重 17 条（其中 1 条已有我们的 MR `!829`） |

附带两个可比数：**全量 465 条中 273 条完全没有 related MR**（192 条有）；**年龄 >365 天的共 384 条**（占 82.6%），
其中 223 条无 MR ⇒ 「老的 + 没人碰的」是常态，不是异常（仓建于 2021，issue 大量从早期 Purism 时代迁入，中位年龄 **1358 天**）。

---

## §1 取数方法与原始输出（可回算）

### 1.1 命令（全部只读，必须走代理；`--noproxy '*'` 会得到空/406）

```sh
cd /home/xuqianhui/y700-elden
TOKEN=$(secret-tool lookup host gitlab.gnome.org)     # 55 B PAT，未写入任何文件
mkdir -p /tmp/iss /tmp/rel

# ① 三仓 open issue 全量（翻页）
for P in World%2FPhosh%2Fphosh World%2FPhosh%2Fphoc World%2FPhosh%2Fphosh-mobile-settings; do
  for pg in 1 2 3; do
    curl -s -D /tmp/hdr-$P-$pg.txt -x http://127.0.0.1:7890 -H "PRIVATE-TOKEN: $TOKEN" \
      "https://gitlab.gnome.org/api/v4/projects/$P/issues?state=opened&per_page=100&page=$pg" \
      -o /tmp/iss/$P-$pg.json
  done
done

# ② 每条 issue 的 related MR（465 次 GET，xargs -P 8，实测 1m24s）
cat /tmp/iss_ids.txt | xargs -P 8 -n 2 /tmp/rel.sh    # /tmp/rel.sh = 一条 curl 到
                                                      # /projects/<enc>/issues/<iid>/related_merge_requests
```

### 1.2 计数原始输出（可直接回算 §0 的三个数）

```
$ for p in phosh phoc phosh-mobile-settings; do ...done        # 见上，jq 去重计数
--- phosh (3 pages) ---            290
--- phoc  (2 pages) ---            134
--- pms   (1 page)  ---             41
--- sum ---                        465

$ grep -h '^x-total:' /tmp/hdr-*.txt      # 与 API 自报的总数逐字一致
x-total: 290
x-total: 134
x-total: 41

$ jq -r '[.[] | select(.age>365 and .n_mr==0)] | length' /tmp/open-issues2.json
223

$ jq -r '[.[] | select(.n_mr==0)] | length' /tmp/open-issues2.json
273

$ jq -r '[.[] | select(.age>365)] | length' /tmp/open-issues2.json
384

$ jq -r '[.[] | select(.age<90  and .n_mr==0)] | length' /tmp/open-issues2.json
10
```

> ⚠️ **必须按仓分别 `unique` 再相加**：三仓 iid 各自独立（`phosh#139` 与 `phosh-mobile-settings#139` 是两条不同 issue），
> 把 6 个 json 一起 `jq -s '[.[][] | .iid] | unique | length'` 会得到 **443**（错），正确做法 = 290+134+41 = **465**。
>
> ⚠️ 自己踩的坑（供复现者避开）：`World%2FPhosh%2Fphosh-*.json` 这个 glob **会连 `…-mobile-settings-1.json` 一起匹配**
> （`phosh-` 是 `phosh-mobile-settings-` 的前缀），一度把 phosh 数成 331/330。必须像 §1.2 那样逐页显式列文件名。

### 1.3 口径与已知偏差（先说清，别当硬结论）

- **「有对应 MR」= GitLab 的 `related_merge_requests` 端点**（谁 `Closes/Related` 了谁）。它**不含**「维护者在 issue 里口头说要修」或「fork 里默默在做」的 MR ⇒ 对「是否有人在做」偏保守（低估）。
- **年龄** = `created_at` 到 2026-11-30 的整天数；不是 `updated_at`（老 issue 有近期评论仍算「老」）。
- **重叠判定**是关键词 + 人工复核，不保证召全；正文匹配的正则宽（如 `screenshot` 会命中「顺手提一句」的 issue），已逐条人工排除。
- **不在本台账范围内**：`stevia`、`gmobile`、`feedbackd`、`xdg-sound-theme` 等仓（本工单只指定三仓）。
  这与我们 2 个 MR 直接相关（`stevia!344` 的上游 issue `stevia#127`、`gmobile!131` 的目标仓），已在 §6 单列并做了一次补充抽查（§6.3）。

---

## §2 表① 长期 open（>365 天且无 related MR）：**223 条**

**全部 223 条**见 **附录 A**（按仓分组、年龄降序）。此处给「值得先表态」的**筛选子集 25 条**，
筛选规则可回算：`upvotes>=3`（8 条）∪ `user_notes_count>=8`（18 条），去重 = **25**：

```sh
jq -r '[.[] | select(.age>365 and .n_mr==0) | select(.upvotes>=3 or .notes>=8)] | length' \
  /tmp/open-issues2.json      # → 25
```

| #iid | 仓 | 年龄(d) | ↑ | 评论 | 标题 |
|---|---|---|---|---|---|
| 553 | phosh | 2035 | 13 | 2 | Screenshot with e.g. Volume-up + power |
| 594 | phosh | 1938 | 4 | 13 | lockscreen: Add swipe button for accepting/rejecting calls |
| 608 | phosh | 1911 | 4 | 0 | The top bar should indicate whether mobile roaming is active |
| 985 | phosh | 1183 | 3 | 3 | automatic high contrast: use time based everage |
| 172 | phoc | 2229 | 3 | 0 | GPU acclerated browsers stutter |
| 606 | phosh | 1915 | 3 | 0 | Launch applications in a wrapper |
| 804 | phosh | 1597 | 3 | 0 | UX request: always show keyboard toggle button in bottom right when keyboard is open |
| 937 | phosh | 1300 | 3 | 0 | Collapse notifications |
| 791 | phosh | 1628 | 2 | 28 | lockscreen swipe to unlock unresponsive for some time after boot |
| 918 | phosh | 1336 | 2 | 17 | Make orientation setting persist across restarts and when between sensor being available / unavailable |
| 333 | phosh | 2335 | 1 | 12 | Feature request: Quick unlock on lock screen |
| 924 | phosh | 1324 | 1 | 9 | Sometimes swipe from the bottom doesn't work after rotation |
| 947 | phosh | 1277 | 1 | 8 | Proximity sensor while on a mumble call (or other audio/video calling application) |
| 505 | phosh | 2112 | 0 | 37 | Phosh doesn't show CLOSE ICON when APP is minimized (and no mouse is connected) |
| 1201 | phosh | 654 | 0 | 13 | Don't set `Phosh.Lockscreen` sensitivity in `finish_shake_entry` |
| 246 | phosh | 2508 | 0 | 12 | Notifications Stack On Top Of Each Other |
| 544 | phosh | 2056 | 0 | 12 | libgtk3 crash in scroll_window_long_press_cancelled_cb() |
| 905 | phosh | 1358 | 0 | 11 | Allow to lock the screen on power button press |
| 627 | phosh | 1876 | 0 | 10 | Have a vibration happen when power is plugged in and removed |
| 517 | phosh | 2107 | 0 | 9 | Don't hide overview when app doesn't intend to show a window. |
| 681 | phosh | 1822 | 0 | 9 | "Show All Apps" is confusing when displayed with search results |
| 283 | phoc | 1616 | 0 | 8 | scale-to-fit does not work for popup windows of apps |
| 285 | phoc | 1613 | 0 | 8 | Moving a window from an external screen does not work when the window is maximized. |
| 831 | phosh | 1548 | 0 | 8 | Signal level and technology are shown for non-registered SIM |
| 1122 | phosh | 792 | 0 | 8 | Audio settings in top bar should show configurations |

> 与我们相关的 6 条（其余属「别碰，除非先表态」）：
> - `phosh#866`「top+bottom bar swipe thresholds should be configurable」——`phoc!829` 的边缘死区/阈值一定会被问到，MR 描述里主动引用；
> - `phosh#791`（28 评论）与 `phosh#924`（9 评论）——手势阈值/旋转后失效的**失败先例库**，写 `!829` 前必读；
> - `phosh#1064`「Top panel should be closed after turning off display」——`phosh!2005` 同域（灭屏/power-save）；
> - `phosh#553`（↑13，全档最高）与 `phosh#2`（3107 天）——任何截图/录制类计划的母线程。
>
> 处置口径：这一档**不是「不能做」**，而是「做之前必须在 issue 里留一句态度」——
> 否则维护者看到的是一枚**凭空出现、且与 4~8 年前那条 thread 无关联**的 MR（`phoc#125` 就是这么发生的）。

## §3 表② 活跃需求（<90 天且无 MR）：**10 条**（<90 天共 15 条，另 5 条已有 MR，见 3.2）

| 仓 | #iid | created | 天 | label | 标题 | 备注 |
|---|---|---|---|---|---|---|
| phosh | 1369 | 2026-11-27 | 2 | — | Ensure cell broadcast alerts cannot be easily muted | 最新；cellbroadcast 区 |
| phosh-mobile-settings | 142 | 2026-11-23 | 6 | — | os-updater: Crash when switching to panel after having performed update | 崩溃类，可复现性高、易拿下 |
| phosh | 1360 | 2026-10-23 | 37 | — | Feature Request: Persist torch brightness | 小而独立 |
| phosh-mobile-settings | 141 | 2026-10-23 | 37 | — | Allow for firmware updates | 大需求（fwupd 面） |
| phosh-mobile-settings | 140 | 2026-10-16 | 44 | **4. Newcomer** | Allow to configure push distributor | 上游标了 newcomer ⇒ 官方欢迎新贡献者 |
| phosh-mobile-settings | 138 | 2026-10-07 | 53 | whiskers | os-updater: Crashes when svg animates and screen blanks | 崩溃类 |
| phosh | 1356 | 2026-09-25 | 65 | settings | syncthing: Would be nice if it could shutdown syncthing | 插件面 |
| phosh-mobile-settings | 137 | 2026-09-20 | 70 | — | UX: drop Welcome screen | UX 决策类 |
| phosh | 1354 | 2026-09-17 | 73 | **4. Newcomer**, overview | overview: Bump max children per line in landscape | newcomer + 明确小改动 |
| phosh-mobile-settings | 136 | 2026-09-06 | 84 | **4. Newcomer**, os-updates-panel | add support for enabling/disabling sysupdate "features" | newcomer |

### 3.2 同期<90 天、但**已有 MR** 的 5 条（别抢）

`phosh#1368`（→`!1999` merged）、`phosh#1363`（→`!1966` merged）、`phosh#1362`（→`!2008` opened）、
`phosh#1361`（→`!1978` opened）、`phosh-mobile-settings#139`（→`!1977` merged + `!1978` opened）。

> 读法：**「新 issue 且无 MR」= 上游自己承认的空白**，是性价比最高的入手点（尤其 3 条 `4. Newcomer`）。

---

## §4 表③ 与我们 4 个 MR / 计划项**主题重叠**的 open issue：**17 条**

我们的在册对象（`author=xuqianhui1001`，2026-11-30 实查：6 条 MR = **4 条 opened** + 1 merged `phoc!820` + 1 closed `phosh!2013`）：

| 我们的件 | 状态 | 主题 |
|---|---|---|
| `phoc!829` | opened（Draft） | cursor: Add an edge swipe back gesture |
| `phosh!2005` | opened | monitor: Keep power save state consistent when output panel power setup fails |
| `stevia!344` | opened | pos-input-surface: Don't submit KEY_BACKSPACE as text from the keypad |
| `gmobile!131` | opened | data: Add display panel for Lenovo Legion Y700 Gen4 (elden) |
| `phosh!2013` | **closed（2026-11-30）** | app-grid-button: Mark/Unmark as Mobile Friendly（计划项，已被关） |

### 4.1 逐条对照

| 组 | 仓 | #iid | 年龄(d) | label | 标题 | related MR | 与我们哪件重叠 | 建议 |
|---|---|---|---|---|---|---|---|---|
| **A edge-swipe/back** | phoc | **125** | **2425** | — | Have a back gesture to close dialogs（13 评论，1 赞，2020-04-09） | **`!829` opened** | `phoc!829` **本体** | 已在 issue 内回帖（2026-11-28 note `2948914`）⇒ 只等维护者表态；**不要再开新 issue** |
| A′ 手势阈值 | phosh | 866 | 1459 | — | top+bottom bar swipe thresholds should be configurable | 无 | `!829` 的姊妹诉求（边缘死区/阈值） | MR 描述里**主动引用 #866**，说明阈值策略 |
| A″ 手势经验 | phosh | 791 | 1628 | — | lockscreen swipe to unlock unresponsive…（28 评论） | 无 | `!829` 的失败先例库 | 写 MR 前读这条，免得重踩「阈值/方向死区」 |
| **B 面板/挖孔** | phosh | 1332 | 234 | top-bar | Adaptive top bar height to fit cutouts | 无 | `gmobile!131`（我们面板 1904×3040、corner-radii 80、**无 cutout**） | 我们的 JSON 里显式 `cutout: none` 就是对该诉求的答复，MR 描述里点一句 |
| B′ | phosh | 1330 | 236 | — | Use xx-cutouts-v1 Wayland protocol for cutout handling | 无 | 同上（未来面板元数据走向） | 只作背景引用；`!131` 是数据，不涉及协议 |
| **C backspace/IME** | phoc | 153 | 2266 | needs:triage | input-method-v2 not setting cursor correctly | 无 | `stevia!344`（退格不是文本） | 属同族**但**是 phoc 侧协议 bug，`!344` 不修它；别在 MR 里许诺修它 |
| C′ | phoc | 430 | 242 | — | text-input protocol 3.2 support | 无 | `stevia!344` 依赖的协议能力 | 若维护者问「为何不改协议」，答案锚在这条 |
| **D mobile-friendly/adaptive** | pms | **26** | **1286** | — | Allow to mark applications as adaptive | **`!78` closed** | `phosh!2013`（今天被 closed） | **这组是重复劳动高发区**：上游 2023 就有人提、`!78` 被关；我们 `!2013` 也被关 ⇒ 先读 `pms#26` + `!78` 的关闭理由再谈「force-adaptive」 |
| D′ | phosh | 1151 | 745 | — | adaptive app-grid on landscape-view | 无 | 同上（adaptive 判定在 UI 上的表现） | 先表态再做 |
| D″ | phosh | 580 | 1974 | overview | Look at phoc's scale-to-fit GSetting when filtering adaptive apps | `!998` closed | 同上（adaptive 过滤的判据来源） | 引用即可 |
| **E screenshot** | phosh | **553** | 2035 | — | Screenshot with e.g. Volume-up + power（**13 赞，全档最高**） | 无 | 若做「截图快捷键/快速设置」 | 上游 2026-08~11 刚连发 6 个已合并截图 MR（`!1961`→`!1995`，另 `!1963` closed）⇒ **必须先查这批**，`#553` 仍 open = 硬件键这一支没人做 |
| E′ | phosh | 1066 | 924 | — | power-menu: screenshots: Allow to select area and timeout | 无 | 同上 | `!1965`（area selection 与 DBus 方法分离，merged）部分吃掉此诉求 ⇒ 需重读 |
| E″ | phosh | 943 | 1286 | — | Add default screenshot delay | 无 | 同上 | 未被任何 MR 覆盖 |
| E‴ | phosh | 923 | 1324 | — | Unable to take window screenshot with gnome-screenshot | 无 | 同上 | 属外部工具兼容，低优先 |
| E'''' | phosh | 2 | 3107 | — | Built-in hardware accelerated screencaster with ponies | 无 | 任何「录制」类计划 | 8.5 年总线程；碰录制先在此表态 |
| **F 灭屏/power-save** | phosh | 1324 | 244 | — | Phosh can get stuck in an endless display on-off loop | 无 | `phosh!2005`（power save 状态一致性） | `!2005` 的**现象级**对应 issue；MR 描述引用它 |
| F′ | phosh | 1064 | 933 | top-bar | Top panel should be closed after turning off display | 无 | `phosh!2005`（灭屏时序） | 同域但**不同 bug**；`!2005` 只修 power-save 状态一致性，别在 MR 里许诺修它（要修就单独 MR + 引 #1064） |
| **G y700/elden** | — | — | — | — | **三仓 0 命中** | — | `gmobile!131` 不在三仓 | 见 §6.3（补查 gmobile 仓后仍 0） |

> 合计去重 = **17 条**（A 组 3 + B 组 2 + C 组 2 + D 组 3 + E 组 5 + F 组 2 + G 组 0；无跨组重复。
> `jq` 复核（一次跑通、输出 `17`；**必须带仓名**，否则 `phosh#26` 会撞 `phosh-mobile-settings#26`）：
>
> ```sh
> jq -r '[.[] | select((.proj|split("/")[-1]) + "#" + (.iid|tostring) as $k
>   | ["phoc#125","phosh#1332","phosh#1330","phoc#153","phoc#430",
>      "phosh-mobile-settings#26","phosh#1151","phosh#580","phosh#553","phosh#1066",
>      "phosh#943","phosh#923","phosh#2","phosh#1324","phosh#1064","phosh#866","phosh#791"]
>   | index($k))] | length' /tmp/open-issues2.json
> # → 17
> ```

---

## §5 「提 MR 前必查三句」（可直接抄）

> 前置：`TOKEN=$(secret-tool lookup host gitlab.gnome.org)`；**必须走代理**（`-x http://127.0.0.1:7890` 或沿用 `$https_proxy`；`--noproxy '*'` 实测 406/空）。

**第 1 句 —— 标题级查重（有没有人提过同一件事；`state=all` 连已关的也算）**

```sh
TOKEN=$(secret-tool lookup host gitlab.gnome.org)
curl -s -x http://127.0.0.1:7890 -H "PRIVATE-TOKEN: $TOKEN" \
  "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphoc/issues?search=back%20gesture&in=title&state=all&per_page=100" \
  | jq -r '.[] | "\(.iid)\t\(.state)\t\(.created_at[0:10])\t\(.title)"'
# 实测输出（2026-11-30）：125  opened  2020-04-09  Have a back gesture to close dialogs
```

**第 2 句 —— MR 级查重（这个需求是不是已经有人在写，或已写过被关）**

```sh
curl -s -x http://127.0.0.1:7890 -H "PRIVATE-TOKEN: $TOKEN" \
  "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphoc/merge_requests?search=back%20gesture&scope=all&state=all&per_page=100" \
  | jq -r '.[] | "\(.references.short)\t\(.state)\t\(.created_at[0:10])\t\(.title)"'
# 实测：!829 opened 2026-11-28 Draft: cursor: Add an edge swipe back gesture（我们的）
#       !344 merged 2022-03-04 Gestures and dragable layer surfaces ...
# 反向确认某条 issue 有没有被 link：
curl -s -x http://127.0.0.1:7890 -H "PRIVATE-TOKEN: $TOKEN" \
  "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphoc/issues/125/related_merge_requests" | jq -r '.[].references.short'
```

**第 3 句 —— 语义层查重（维护者过去在这个主题上拒过什么、用什么话拒的）**

```sh
python3 scripts/upstream-context-mining.py \
  --project World/Phosh/phoc --issues --n 100 --state all --quotes | grep -i -E 'gesture|edge|swipe'
# 单条深读（推荐：直接看该 issue 的维护者 note 全文）
python3 scripts/upstream-context-mining.py --project World/Phosh/phoc --self-issue 125
```

> ⚠️ 该脚本 `--issues` 按 **`updated_at` 倒序**取前 N 条（实测 `--n 5` 耗时 ~9 s，走缓存更快）：
> **老 issue 可能不在样本里** ⇒ 老需求用第 1/2 句（API `search`）定位 iid，再用 `--self-issue <iid>` 深读。

**判据（三句都绿才写 MR）**：① 有 issue 且 `opened` → **挂靠它**，不新开；② 有 issue 但 `closed` → 先读关闭理由（`pms#26`/`!78` 就是典型）；③ 无 issue 但有 merged MR → 已修，别再来；④ 三句全空 → 才是「真空缺」，可以新开 issue 或直接 MR。

---

## §6 与我们 4 个 MR 的对照结论

### 6.1 已经发生的重复劳动（1 例，已确认）
- `phoc#125`（2020-04-09 open，13 评论）↔ 我们 `phoc!829`（2026-11-28 Draft）：**同一需求**。
  目前处理是正确的（先回帖 `note 2948914` 等表态，再按形状提 MR），但**顺序反了**——如果 §5 三句先跑，`!829` 会直接以「回应 #125」的形式出现。

### 6.2 高风险重复区（建议动手前必读）
- **mobile-friendly / force-adaptive（D 组 3 条）**：`pms#26` 2023 年就提了、`!78` 被 **closed**；我们 `phosh!2013` 2026-11-30 也被 **closed**（1 条评论）。
  ⇒ 该主题上游已有明确态度，**下一版必须先引 `pms#26` 与两次 close 的理由**，否则是第三次撞墙。
- **screenshot（E 组 5 条）**：2026-08~11 上游连续合并 6 条截图 MR（`!1961` `!1964` `!1965` `!1966` `!1969` `!1995` 均 merged；`!1963` closed），
  说明这块**正在活跃演进**；`#553`/`#943`/`#1066` 仍 open 但语义已被部分吃掉（尤以 `!1965`「Separate area selection from DBus method invocation」对 `#1066` 为甚）。⇒ 任何截图 MR 前，先把这 7 个 MR 的 diff 读一遍。

### 6.3 三仓外补查（因与我们 2 个 MR 直接相关，做了一次最小抽查）
- `stevia`：`stevia#127`（backspace 走 `delete_surrounding_text`）就是 `stevia!344` 的目标 issue —— **组 C 的真身不在本工单三仓内**，本台账的 C 组只覆盖 phoc 侧的协议背景。
- `gmobile`（`World/Phosh/gmobile`，project id 22559）：**open issue 共 10 条，`y700|elden|legion` 命中 0**
  ⇒ `gmobile!131`（新增 `lenovo,elden` 面板条目）**不是重复诉求**（属于「设备数据登记」，上游不会有人替我们提）。
  相关但不同的 2 条：`#16 move data/devices/display-panels out into separate repository`、`#17 Stabilize a format to be passed down via device trees`
  ⇒ **风险**：面板 JSON 的**存放位置/格式**上游正在讨论，`!131` 可能被要求改路径或字段名。

---

## §7 矛盾 / 缺失证据

1. **双向都缺交叉引用（已验证）**：`phosh#1324`「Phosh can get stuck in an endless display on-off loop」（244 天，3 评论）的 `related_merge_requests` = **空**；
   而 `phosh!2005` 的描述全文实查（`jq -r .description`）**一次 `#` 都没有**——即既没 `Closes:` 也没 `Related:`。
   两者同域（power-save 状态 ↔ 灭屏死循环）却互不引用 ⇒ **维护者看不出 `!2005` 在修哪条用户可见现象**。
   低成本一致性动作（本轮**只记录、未执行**，属写操作）：在 `!2005` 描述里加 `Related: #1324`。
   *「加上它就真能修 #1324」是推断，未验证。*
2. **`phosh!2013` 为何 closed，本轮未取证**（只读到 `state=closed`、`user_notes_count=1`、`updated_at=2026-11-30T06:51Z`）。关闭评论内容未抓 ⇒ 「重复 `pms#26` 而被关」是**推断**，不是已证事实。
3. **老 issue 的「是否仍适用」未判**：223 条里不少是 2018–2021 的 UX 设想，可能已被后续 MR 隐式满足（`related_merge_requests` 只认显式 link）。真实「可做面」应 ≤223。
4. **`--issues --n 100` 覆盖不全**（按 `updated_at` 倒序），老 issue 的维护者原话需 `--self-issue` 逐条取 ⇒ §5 第 3 句对「老需求」是弱证据。
5. **三仓限定的代价**：`stevia` / `gmobile` / `feedbackd` / `xdg-sound-theme` 未做全量（§6.3 仅最小抽查）⇒ 「重叠 17」只代表**三仓内**的重叠，不是我们全部上游面的重叠。
6. **年龄口径**用 `created_at`，对「迁入型 issue」偏老（phosh 仓 2021 建，但 issue 可回溯到 2018）⇒ **3107 天**那条（`phosh#2`）的「年龄」不代表诉求本身有多老。

---

## 附录 A：长期 open 全量（>365 天且无 related MR，223 条）


#### World/Phosh/phosh — 144 条

| #iid | 年龄(d) | created | 标题 |
|---|---|---|---|
| 2 | 3107 | 2018-05-28 | Built-in hardware accelerated screencaster with ponies |
| 159 | 2650 | 2019-08-28 | support org.gtk.Notifications notifications ? |
| 169 | 2643 | 2019-09-04 | notifications: handle x-gnome-privacy-scope |
| 230 | 2519 | 2020-01-06 | Prevent selection of passcode GtkEntry on the lock screen |
| 246 | 2508 | 2020-01-17 | Notifications Stack On Top Of Each Other |
| 267 | 2480 | 2020-02-14 | GSM indicator does not work if phosh is started with no ModemManager running |
| 271 | 2475 | 2020-02-19 | StatusIcon: Wifi status flashes offline when disabling wifi |
| 293 | 2439 | 2020-03-26 | turn off screen by double tap on lockscreen |
| 307 | 2366 | 2020-06-07 | settings: Make speaker icon larger and touch sensitive |
| 333 | 2335 | 2020-07-08 | Feature request: Quick unlock on lock screen |
| 352 | 2294 | 2020-08-18 | 'Really' Persistent notifications |
| 355 | 2285 | 2020-08-27 | Application icon not removed from favorites when app is removed |
| 354 | 2285 | 2020-08-27 | Topbar widgets/cusotmization |
| 368 | 2264 | 2020-09-17 | decouple lockscreen from shell |
| 396 | 2231 | 2020-10-20 | In the app drawer, the 2nd screen is frozen |
| 405 | 2223 | 2020-10-28 | Sync up with systemds 'docked' property |
| 441 | 2192 | 2020-11-28 | App switcher removes focus ability from second screen |
| 456 | 2173 | 2020-12-17 | Don't lock directly |
| 466 | 2157 | 2021-01-02 | Handle `panel orientation` drm property |
| 467 | 2155 | 2021-01-04 | Add a signifier on how to close |
| 477 | 2138 | 2021-01-21 | Support Display cloning |
| 498 | 2117 | 2021-02-11 | Lockscreen: date format doesn't match the language |
| 503 | 2113 | 2021-02-15 | Lock screen: MPRIS Long artist name |
| 506 | 2112 | 2021-02-16 | lockscreen: textscaling  settings are applied but they shouldn't |
| 505 | 2112 | 2021-02-16 | Phosh doesn't show CLOSE ICON when APP is minimized (and no mouse is connected) |
| 517 | 2107 | 2021-02-21 | Don't hide overview when app doesn't intend to show a window. |
| 518 | 2106 | 2021-02-22 | Not responding to touch input after phone call |
| 535 | 2083 | 2021-03-17 | Password prompt should ask the friendly user name? |
| 533 | 2082 | 2021-03-18 | Store/retrieve location settings from org.freedesktop.impl.portal.PermissionStore |
| 544 | 2056 | 2021-04-13 | libgtk3 crash in scroll_window_long_press_cancelled_cb() |
| 551 | 2042 | 2021-04-27 | Switch to wlr-data-control-unstable-v1 |
| 553 | 2035 | 2021-05-04 | Screenshot with e.g. Volume-up + power |
| 559 | 2030 | 2021-05-09 | FeatureRequest:  Lockdown icon |
| 561 | 2025 | 2021-05-14 | App drawer bar usability: change to a fixed bar with icons |
| 575 | 1996 | 2021-06-12 | org.gtk.MountOperationHandler: Allow to store password |
| 574 | 1996 | 2021-06-12 | org.gtk.MountOperationHandler: Show process list |
| 577 | 1991 | 2021-06-17 | gtk settings.ini file cannot change theme |
| 585 | 1963 | 2021-07-15 | Enhancement: button to dis/enable speechrecognition |
| 594 | 1938 | 2021-08-09 | lockscreen: Add swipe button for accepting/rejecting calls |
| 606 | 1915 | 2021-09-01 | Launch applications in a wrapper |
| 607 | 1912 | 2021-09-04 | Poor performance when scrolling app drawer for the first time |
| 608 | 1911 | 2021-09-05 | The top bar should indicate whether mobile roaming is active |
| 612 | 1909 | 2021-09-07 | Should show files being downloaded in Settings Menu / Notification area |
| 623 | 1885 | 2021-10-01 | splash: Use portal to determine light / dark  mode |
| 627 | 1876 | 2021-10-10 | Have a vibration happen when power is plugged in and removed |
| 641 | 1861 | 2021-10-25 | Media Controls: Only show the seek buttons if "can-seek" is indicated |
| 644 | 1857 | 2021-10-29 | Make "mobile" (undocked) mode easy to detect for apps |
| 648 | 1856 | 2021-10-30 | Do not layer applications in the view |
| 681 | 1822 | 2021-12-03 | "Show All Apps" is confusing when displayed with search results |
| 680 | 1822 | 2021-12-03 | lockscreen missing inputs on multi-touch |
| 683 | 1818 | 2021-12-07 | Move functionality from evolution-alarm-notify to gnome-shell-calendar-server |
| 688 | 1804 | 2021-12-21 | make the touch area for the sliders a bit larger (as large as can be) |
| 700 | 1783 | 2022-01-11 | Suggestion: Move the Media Control to Volume OSD |
| 708 | 1772 | 2022-01-22 | Remember orientation when orientation is locked |
| 709 | 1769 | 2022-01-25 | Pause mpris player during phone call |
| 729 | 1746 | 2022-02-17 | Use G_NOTIFICATION_PRIORITY to determine how much feedback to send. |
| 732 | 1740 | 2022-02-23 | Bottom bar disappears occasionally |
| 734 | 1737 | 2022-02-26 | Use fading labels for quick settings too |
| 736 | 1732 | 2022-03-03 | [Feature Request] Icon for Airplane Mode |
| 752 | 1707 | 2022-03-28 | Do not show keyboard in app switcher. |
| 753 | 1706 | 2022-03-29 | Unlock pin keyboard too large and too far up on screen. |
| 775 | 1672 | 2022-05-02 | update visible overview window contents periodically |
| 776 | 1668 | 2022-05-06 | On screen lock, or screen turn off do not rotate screen. |
| 791 | 1628 | 2022-06-15 | lockscreen swipe to unlock unresponsive for some time after boot |
| 797 | 1612 | 2022-07-01 | Allow to start up without any outputs |
| 804 | 1597 | 2022-07-16 | UX request: always show keyboard toggle button in bottom right when keyboard is open |
| 825 | 1557 | 2022-08-25 | Honor org.gnome.desktop.interface enable-animations |
| 831 | 1548 | 2022-09-03 | Signal level and technology are shown for non-registered SIM |
| 834 | 1545 | 2022-09-06 | Adapt to gcr-ui removal |
| 851 | 1508 | 2022-10-13 | Screen rotation glitches |
| 857 | 1485 | 2022-11-05 | Background apps |
| 864 | 1467 | 2022-11-23 | Horrible Framerate on login screen with display scaling 1.25 on pinephone |
| 866 | 1459 | 2022-12-01 | top+bottom bar swipe thresholds should be configurable |
| 867 | 1455 | 2022-12-05 | Use osk on login screen even if disabld |
| 870 | 1447 | 2022-12-13 | Lockscreen Plugins: Make UI hint that they exist |
| 882 | 1420 | 2023-01-09 | need a "close" button on the bottom bar |
| 896 | 1376 | 2023-02-22 | ticket-box: Use a file monitor to listen for changes |
| 905 | 1358 | 2023-03-12 | Allow to lock the screen on power button press |
| 904 | 1358 | 2023-03-12 | Switching between displays can lead to multiple and unlockable lockscreens |
| 908 | 1355 | 2023-03-15 | modifying VPN state should be forbidden when the phone is locked |
| 918 | 1336 | 2023-04-03 | Make orientation setting persist across restarts and when between sensor being available / unavailable |
| 917 | 1336 | 2023-04-03 | Reeanble suspend (and disable hotspot) when wifi hotspot is on but no devices are connected for N minutes |
| 920 | 1335 | 2023-04-04 | lockscreen: Swipe to unlock hard to trigger on some devices |
| 924 | 1324 | 2023-04-15 | Sometimes swipe from the bottom doesn't work after rotation |
| 923 | 1324 | 2023-04-15 | Unable to take window screenshot with gnome-screenshot |
| 927 | 1318 | 2023-04-21 | emergency-calls: Rotate dialpad to portrait |
| 936 | 1303 | 2023-05-06 | Make location indicator ignore lowest precisions |
| 937 | 1300 | 2023-05-09 | Collapse notifications |
| 943 | 1286 | 2023-05-23 | Add default screenshot delay |
| 944 | 1284 | 2023-05-25 | Allow notifications to be backdated |
| 947 | 1277 | 2023-06-01 | Proximity sensor while on a mumble call (or other audio/video calling application) |
| 952 | 1273 | 2023-06-05 | With Wifi/Bluetooth HKS on (bluetooth and wifi off in software toggles), Wifi Modem Off, the Quick settings for Bluetooth and Wi-Fi still show. |
| 949 | 1273 | 2023-06-05 | make phosh play nice with e-ink screens? |
| 961 | 1246 | 2023-07-02 | Slide up to unlock home arrow animation missing |
| 962 | 1244 | 2023-07-04 | Picture password to unlock screen (feature request) |
| 966 | 1242 | 2023-07-06 | Setting to automatically hide/show top and bottom bars when apps are loaded |
| 985 | 1183 | 2023-09-03 | automatic high contrast: use time based everage |
| 987 | 1178 | 2023-09-08 | Hide cellular quick setting without modem |
| 993 | 1152 | 2023-10-04 | ticket-box: Display pkpass files |
| 1000 | 1130 | 2023-10-26 | tablet: Disable rotation sensor and switch to normal orientation when going docked |
| 1002 | 1114 | 2023-11-11 | Caps & Num Lock OSD |
| 1015 | 1067 | 2023-12-28 | app_id change not updating icon |
| 1020 | 1046 | 2024-01-18 | No indication that there are notifications in the notification tray |
| 1022 | 1037 | 2024-01-27 | Split top-bar out of top-panel |
| 1029 | 1022 | 2024-02-11 | Notification popup size should not be allowed to cover a large part of the screen |
| 1043 | 963 | 2024-04-10 | fading-label: Support `use_underline` |
| 1064 | 933 | 2024-05-10 | phosh: Top panel should be closed after turning off display |
| 1065 | 930 | 2024-05-13 | xiaomi,beryllium: No fractional scale exported via DisplayConfig GetCurrentState |
| 1066 | 924 | 2024-05-19 | power-menu: screenshots: Allow to select area and timeout |
| 1070 | 906 | 2024-06-06 | Fingerprint activity indicator |
| 1075 | 895 | 2024-06-17 | Allow to add a folder to favourites |
| 1080 | 887 | 2024-06-25 | Mouse user experience: make dragging on bottom and top bar work just like with touch |
| 1101 | 836 | 2024-08-15 | mirror-mode: SIGSEGV in background manager (?) on monitor unplug |
| 1122 | 792 | 2024-09-28 | Audio settings in top bar should show configurations |
| 1145 | 749 | 2024-11-10 | QuickSettings: Keep number of columns constant |
| 1148 | 747 | 2024-11-12 | Close notification banner when opening top-panel / quick settings |
| 1151 | 745 | 2024-11-14 | adaptive app-grid on landscape-view |
| 1165 | 695 | 2025-01-03 | Feature Request: Add a Rotate Button in Phosh Mobile Shell |
| 1164 | 695 | 2025-01-03 | Allow shutdown button in power menu to be enabled on lockscreens |
| 1175 | 686 | 2025-01-12 | Bluetooth: Connecting to Galaxy Buds not working |
| 1178 | 684 | 2025-01-14 | Use wp_single_pixel_buffer protocol to color background |
| 1182 | 678 | 2025-01-20 | network-auth-agent: Add support for old style VPN plugins (without supports-external-ui-mode) |
| 1185 | 673 | 2025-01-25 | tools: widget-box: symbol lookup failed for phosh_shell_get_default (pulled in by launcher-box plugin) |
| 1187 | 672 | 2025-01-26 | Overview: allow to use solid color for overview background but keep background image for desktop background |
| 1190 | 663 | 2025-02-04 | Allow folders to have folders |
| 1189 | 663 | 2025-02-04 | calendar widget plugin: Small touch area for prev/next month/year |
| 1194 | 662 | 2025-02-05 | overview: Vertically misplaced text bubble in search entry |
| 1196 | 661 | 2025-02-06 | overview: Touching search entry again should bring up OSK |
| 1195 | 661 | 2025-02-06 | overview: Magnifier bubble not hidden on drag down |
| 1198 | 660 | 2025-02-07 | Window switching fade does not obey `org/gnome/desktop/interface.enable-animations` |
| 1202 | 654 | 2025-02-13 | libphosh: allow `Phosh.Lockscreen` btn_submit sensitivity to be managed by consumers |
| 1201 | 654 | 2025-02-13 | Don't set `Phosh.Lockscreen` sensitivity in `finish_shake_entry` |
| 1205 | 641 | 2025-02-26 | Adding apps to folders, then does not show the folders in alphabetical order but date created order |
| 1211 | 634 | 2025-03-05 | quick-setting: Add shuffle keypad quick setting |
| 1235 | 543 | 2025-06-04 | quicksetting: toggle (auto) high contrast on/off |
| 1244 | 483 | 2025-08-03 | Setting to always open keyboard for password entry on lockscreen |
| 1248 | 475 | 2025-08-11 | Add UAPI Configuration Files Specification Support |
| 1256 | 455 | 2025-08-31 | Phosh lock screen dismisses and freezes input randomly on startup |
| 1257 | 454 | 2025-09-01 | Support of parental controls |
| 1264 | 426 | 2025-09-29 | lockscreen: Weather information |
| 1265 | 425 | 2025-09-30 | Option: Pin the folder to the bottom of the screen |
| 1270 | 413 | 2025-10-12 | quicksettings: Allow to configure behavior in locked state per setting |
| 1273 | 402 | 2025-10-23 | Drop pause on headphone changes |
| 1283 | 378 | 2025-11-16 | Move torch brightness slider below screen brightness |

#### World/Phosh/phoc — 73 条

| #iid | 年龄(d) | created | 标题 |
|---|---|---|---|
| 24 | 2728 | 2019-06-11 | Add window decorations for windows requesting them |
| 38 | 2712 | 2019-06-27 | The focused window should have a shadow |
| 39 | 2707 | 2019-07-02 | Windows should not be resized when a press is going on |
| 46 | 2700 | 2019-07-09 | Hiding the keyboard looks glitchy |
| 47 | 2699 | 2019-07-10 | Pointer button release outside of view does not send it to surface via seat |
| 55 | 2685 | 2019-07-24 | Touch events emulation |
| 60 | 2668 | 2019-08-10 | Update pointer when pointer grab is released |
| 69 | 2641 | 2019-09-06 | [GLES2] GL_INVALID_VALUE in glScissor |
| 77 | 2627 | 2019-09-20 | Support input-popup |
| 79 | 2620 | 2019-09-27 | Repaint scheduling |
| 81 | 2616 | 2019-10-01 | Research opportunities to avoid texture copies |
| 91 | 2588 | 2019-10-29 | Consider using input methods for entering typed text |
| 94 | 2580 | 2019-11-06 | Don't resize the window to show the keyboard (in some cases)? |
| 100 | 2549 | 2019-12-07 | Disable while typing for touchpads |
| 104 | 2507 | 2020-01-18 | tearing/stuttering on high-load giant pdf from evince |
| 108 | 2500 | 2020-01-25 | sanitize environment when using `-E` |
| 114 | 2480 | 2020-02-14 | Don't reorder windows on not rotated outputs |
| 119 | 2467 | 2020-02-27 | malloc corruption (gles2_texture_destroy) |
| 118 | 2467 | 2020-02-27 | Automatic backend detection broken |
| 126 | 2418 | 2020-04-16 | Gracefully handle high GPU load |
| 128 | 2417 | 2020-04-17 | Allow to inject fake input events |
| 127 | 2417 | 2020-04-17 | No wl_callback.done after wl_surface.frame sometimes |
| 135 | 2380 | 2020-05-24 | Use EGL_KHR_partial_update |
| 142 | 2341 | 2020-07-02 | cleanup wayland socket on shutdown |
| 146 | 2324 | 2020-07-19 | allow to fade in layer surfaces |
| 149 | 2275 | 2020-09-06 | scale-to-fit per output |
| 148 | 2275 | 2020-09-06 | auto-maximize per output |
| 154 | 2266 | 2020-09-15 | xdg-shell: Place popups on the same screen |
| 153 | 2266 | 2020-09-15 | input-method-v2 not setting cursor correctly |
| 161 | 2247 | 2020-10-04 | Fills the log with "DSI-1: Atomic commit failed (pageflip): Invalid argument" when the screen is off |
| 163 | 2244 | 2020-10-07 | layersurfaces get lost silently when monitor goes away |
| 169 | 2231 | 2020-10-20 | Minimize button does nothing |
| 172 | 2229 | 2020-10-22 | GPU acclerated browsers stutter |
| 200 | 2192 | 2020-11-28 | Tearing on maximized phone screen onto second monitor |
| 193 | 2155 | 2021-01-04 | Don't reorder windows when plugging in a new head |
| 201 | 2106 | 2021-02-22 | Disable the gray content-less bar automatically when maximized in auto-maximize mode |
| 202 | 2105 | 2021-02-23 | XWayland touch events are somehow broken with SDL2, its touch mouse emulation doesn't work |
| 218 | 1995 | 2021-06-13 | Unbreak Qt apps without QT_QPA_PLATFORM |
| 225 | 1893 | 2021-09-23 | remote X applications sluggish when typing |
| 227 | 1868 | 2021-10-18 | X11: Handle _NET_WM_ICON_NAME/WM_ICON_NAME |
| 241 | 1833 | 2021-11-22 | Not clear how to move windows |
| 243 | 1830 | 2021-11-25 | Should honor __GTK_THEME_VARIANT atom |
| 242 | 1830 | 2021-11-25 | cursor buffer issues on external display (with wlroots 0.14.0) |
| 247 | 1796 | 2021-12-29 | Arduino IDE unusable on phoc/phosh |
| 263 | 1698 | 2022-04-06 | Screen tearing when switching screen orientation |
| 268 | 1656 | 2022-05-18 | HUD with frame rate, etc |
| 275 | 1634 | 2022-06-09 | Allow drag surfaces to be anchored to one edge only |
| 280 | 1622 | 2022-06-21 | SIGABRT when turning dimmed screen off |
| 281 | 1618 | 2022-06-25 | Don't pass pointer/touch events to draggable layer surface while animated |
| 283 | 1616 | 2022-06-27 | scale-to-fit does not work for popup windows of apps |
| 285 | 1613 | 2022-06-30 | Moving a window from an external screen does not work when the window is maximized. |
| 288 | 1609 | 2022-07-04 | org.gnome.desktop.peripherals.touchpad send-events disabled-on-external-mouse |
| 297 | 1545 | 2022-09-06 | Tries to access alread gone output on shutdown |
| 302 | 1511 | 2022-10-10 | If IME is installed on the system, OSK will not be elevated to top surface. |
| 304 | 1497 | 2022-10-24 | After opening the  'About' popup, you are able to select the components beneath it |
| 317 | 1325 | 2023-04-14 | phoc on Librem5 does not work through waypipe |
| 318 | 1323 | 2023-04-16 | auto-maximize: Swing components can't be selected after another window is closed |
| 343 | 1122 | 2023-11-03 | Uses too large initial window for some apps |
| 358 | 1060 | 2024-01-04 | a11y: Desktop zoom |
| 360 | 1048 | 2024-01-16 | Support wp_content_type protocol |
| 361 | 1045 | 2024-01-19 | Support ext-session-lock-v1 |
| 362 | 1017 | 2024-02-16 | view: Simplify geometry vs scale-to-fit handling |
| 370 | 948 | 2024-04-25 | Unable to drag and drop in the shell |
| 372 | 930 | 2024-05-13 | phoc_utils_compute_scale should discard modes that don't end up on pixel boundaries |
| 376 | 877 | 2024-07-05 | Allow to disable edge-tiling |
| 378 | 851 | 2024-07-31 | Add support to text_input_v1 for Chromium-based application IME input. |
| 385 | 713 | 2024-12-16 | Bottom bar gesture to bring the whole screen down, accommodating single hand use |
| 387 | 694 | 2025-01-04 | Qt Screen primary orientation/orientation is same value |
| 393 | 652 | 2025-02-15 | `xdg-decoration` test is flaky |
| 401 | 593 | 2025-04-15 | Move org.gnome.Mutter DBus interfaces here |
| 403 | 573 | 2025-05-05 | keyboard: remember numlock state |
| 409 | 524 | 2025-06-23 | OSK unfolds too often in chromium |
| 410 | 506 | 2025-07-11 | When dragging window up with the mouse to close it, it often gets stuck |

#### World/Phosh/phosh-mobile-settings — 6 条

| #iid | 年龄(d) | created | 标题 |
|---|---|---|---|
| 6 | 1619 | 2022-06-24 | L5 plugin: Show charging/discharging current or power usage? |
| 10 | 1615 | 2022-06-28 | scale-to-fit: Show child windows in tree view |
| 28 | 1286 | 2023-05-23 | Allow to configure app-filter-mode |
| 67 | 772 | 2024-10-18 | A setting for switching between multiple installed input-method-apps |
| 82 | 452 | 2025-09-03 | Improved feedback switching |
| 93 | 380 | 2025-11-14 | UI enters in infinite screen on/off loop |
