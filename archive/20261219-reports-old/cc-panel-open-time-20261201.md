# T76② 「点条目切页有延迟」：把 cc 的面板重建耗时变成机器判据（2026-12-01）

> 一句话：`scripts/cc-panel-open-time.sh` 把 cc 自己的 profile 点（`Time to open panel '<名>': <秒>s`）
> 变成可复跑的机判：**N 次切面板 ⇒ N 条耗时 + 阴性对照 0 条 + 收尾进程数回原位**。
> 上机结果 **8–141 ms（中位 15–25 ms）**——**量级上推翻了「延迟 = 每次同步重建面板」这个假设**。

## 1. 判据（三段，缺一段都不判 PASS）

| 段 | 内容 | 为什么要这一段 |
|---|---|---|
| ① 正控 | 带 `G_MESSAGES_DEBUG=all` 起 cc，切 N 个面板 ⇒ 必须打出 **N 条** `Time to open panel`，且每条 ≤ `CC_BOUND_MS`(1000 ms) | 「有没有这个数」= 埋点真的在工作；「超上限」= 明显延迟（超了本项 FAIL 并给数字） |
| ② 阴性对照 | **同样切面板但不带 `G_MESSAGES_DEBUG`** ⇒ 必须 **0 条** | 没有这一条，解析器可能在「恰好匹配到别的东西」上假绿 |
| ③ 收尾 | 只杀本脚本起的 pid；`gnome-control-center` 进程数必须回到起跑值 | 设备上留一个 cc 会污染下一次测量（且 cc 是**单实例**，见 §3 坑 1） |

输出 `KEY=VALUE`：`panel_times` / `items=名:毫秒,…` / `min_ms` / `median_ms` / `max_ms` / `negative_lines` / `cleanup`；
退码 0=PASS、1=FAIL、2=用法、3=前置不满足（不可达 / 用户正在用 cc / 二进制没有埋点）。

## 2. 上机读数（2026-12-01 14:12–14:15，5 次独立跑）

| 跑 | items（面板:毫秒） | min / median / max |
|---|---|---|
| #1 | 声音:8 电源:83 Wi-Fi:15 显示器:17 | 8 / 15 / 83 |
| #2 | 声音:8 电源:32 Wi-Fi:15 显示器:17 | 8 / 16 / 32 |
| #3 | 声音:8 电源:60 Wi-Fi:14 显示器:16 | 8 / 15 / 60 |
| #4 | 声音:9 电源:37 Wi-Fi:15 显示器:17 | 9 / 16 / 37 |
| #5 | （含一次冷启）| 16 / 25 / 141 |

规律：**首次打开某个面板更贵**（电源 32–141 ms，其余 8–17 ms）——与「首次 `g_type_ensure` 加载模块 + 建控件」一致；
后续切换是 8–17 ms 量级。5 次运行里 `negative_lines` 恒 0、`cleanup` 恒 ok、`panel_times` 恒 = 4。

## 3. 口径更正与两个坑（都是实测换来的）

- **口径更正（2026-12-01）**：T76② 原先写「切页延迟 = cc 每次同步重建面板（量级未测）」。
  现在量到 **8–141 ms、中位 15–25 ms** ⇒ **cc 侧重建不是「明显延迟」的来源**。
  用户手感上的延迟更可能来自 ①`AdwNavigationSplitView` 的页面切换动画时长，或 ②（如果当时操作的是 phosh 快速设置面板）
  `PhoshQuickSettingsBox` 的 revealer 排队（`archive/20261219-reports-old/phosh-settings-interaction-20261130.md`）。
  **下一步**：要坐实「看到页面变了」的耗时，得测**视觉**切换时刻（`grim` 连续帧差分），不是 cc 内部重建耗时。
- **坑 1（本轮的假绿根因）**：cc 是**单实例**——已经有一个实例在跑时，新起的那个会**静默退出（rc=0，只打两行 DEBUG）**，
  而 `gnome-control-center <面板>` 的请求会打给**老实例**。所以「我起的那个进程的日志」可能是空的，
  而面板其实切了。判据必须 `preflight` 先查进程数（非 0 ⇒ SKIP 并点名 pid）。
- **坑 2**：`ps -eo comm` **只保留 15 字符**（`gnome-control-center` → `gnome-control-c`）⇒
  `grep -cx gnome-control-center` **恒为 0**（本轮第一次跑就是这么假绿/假空的）。计数一律按前缀匹配（`cc_count` 用 `${BIN:0:15}`）。
- **坑 3**：`G_MESSAGES_DEBUG` 的域**按文件**（这条消息在 `cc-window` 里），上一轮用 `G_MESSAGES_DEBUG=cc-window` 抓到 0 条
  就以为「埋点打不开」；用 `all` 才有。另外 cc 在非 GNOME/Unity 会话下直接退出
  （原话 `Running gnome-control-center is only supported under GNOME and Unity, exiting`）⇒ 必须给 `XDG_CURRENT_DESKTOP=GNOME`。

## 4. 判别力（变异测试 + 上机阴性）

`bash scripts/cc-panel-open-time.sh --selftest` = **21/21 PASS**（纯离线，夹具取自真机日志）：

| 类 | 用例 |
|---|---|
| 解析 | 真实日志 3 条；无埋点日志 0 条（**不许乱匹配**）；行末带杂质（`…0.5s but 0.75s`）不解析（宁可漏）；空/非数字输入没有统计量 |
| 统计 | min=10 / max=102 / median=12（0 基索引修正过的排序，奇数偶数都能算） |
| 判定 | 正控+阴性都对 ⇒ PASS；超上限 ⇒ FAIL；条数少一条/多一条 ⇒ FAIL；阴性非 0 ⇒ FAIL；没有耗时数据 ⇒ FAIL；空参数 ⇒ FAIL |
| 收尾 | 进程数回原位 + 自己起的已退 ⇒ PASS；多一个 / 自己还在 ⇒ FAIL |
| 变异 | 把 `cc_verdict` 的三道门（该静默 / 上限 / 条数）各改坏一次 ⇒ 同一份「该红的夹具」必须变红（**3/3 变红**） |

上机阴性：`CC_BOUND_MS=1 --go` ⇒ `[FAIL] 条数 4/4、max=37ms（上限 1）`（判据会红，不是恒绿）。

## 5. 副作用与纪律

- 起一个 cc 窗口、切 4 次面板（**只读**：不点开关、不改任何 gsettings）；收尾按 pid 杀自己起的实例。
- 前置查到「已有 cc 在跑」⇒ **SKIP 不抢窗口**（用户可能正在用）。
- 设备访问一律 `scripts/device-ctl ssh`（唯一入口、带锁与超时），本脚本无裸 ssh。
- 日志 `out/cc-panel-open-time/<ts>/`：`main.log` / `device-{pos,neg}.log`（设备侧原文）/ `device-pos-after.log`
  （只留「切换之后」那一段）/ `positive-times.tsv`。

## 6. 台账影响

- `TASKS/next/T76.md` ②：从「量级未测」→ **有机判入口 + 实测 8–141 ms**；口径更正（cc 重建不是感知延迟的主因）。
- `TASKS/next/T80.md`：新增一条设备自动化入口（`scripts/cc-panel-open-time.sh`）。
