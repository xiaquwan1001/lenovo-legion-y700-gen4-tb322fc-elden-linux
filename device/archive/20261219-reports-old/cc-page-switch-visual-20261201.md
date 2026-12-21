# T76② 第二步：「切页」的**视觉**耗时已转机判（2026-12-01）

> 一句话：`scripts/cc-page-switch-visual.sh` 用「连续抓帧 + 帧哈希序列」量「请求 → 画面第一次变 → 落定」。
> 上机 8/8 trial 成立、阴性对照 0 帧变化：**首变 155 ms（真值落在 81–155 ms）、落定中位 211 ms（最大 246 ms）**，
> 其中 **约 103 ms 是我们这条 D-Bus 激活通道自己的开销**（用户点侧栏行不付这笔）⇒ 净落定 ≈ **50–110 ms**。
> 与上一轮「cc 内部面板重建 8–141 ms（中位 15–25 ms）」合起来：**cc 侧根本不是「明显延迟」的来源**。

## 1. 为什么换判据

`cc-panel-open-time.sh` 量的是 `cc_panel_loader_load_by_name()` 的 `g_type_ensure`+`g_object_new`（cc 自己的 profile 点），
它只覆盖「建面板」这一段，不含：D-Bus/激活、`AdwNavigationSplitView` 换页、合成器出帧、屏上扫出。
用户说的「点条目切页有明显延迟」是**视觉**事件，所以判据必须落到像素上。

## 2. 判据（四段，缺一段都不判 PASS）

| 段 | 内容 | 为什么必须有 |
|---|---|---|
| ① 标定 | 起 cc 停 P1 全屏抓一帧、切 P2 再抓一帧；两帧**必须不同**，并在 logical 分辨率上取「变化最密」的 320×260 窗口作采样区（排除顶部 34 px 状态栏，时钟自己在变） | 差异为空 ⇒ 面板对无效。**cc 收到未知面板 id 是静默 no-op、rc=0**（实测 `gnome-control-center appearance`：cc 48.4 根本没有 appearance 面板）⇒ 不标定就会量出一堆「0 变化」 |
| ② 正控 | N 次交替切页（默认 8 次，双向交替）；每次必须抓到 ①「与出发页参考帧不同」的帧、②「与目标页参考帧相同且其后全相同」的帧 | 少一个标记 = 这次测量不成立 ⇒ 本项 FAIL（不是「跳过」） |
| ③ 阴性对照 | 对**当前页**再激活一次（no-op）⇒ 采样窗内必须**一帧都不变** | 没有它，区域里本来就在动的像素会被当成切页 |
| ④ 收尾 | 只杀本脚本起的 cc；`gnome-control-center` 进程数回到起跑值 | cc 是单实例，留一个会污染下一次测量 |

**先决校验（本轮踩出来的两条，脚本已机器化）**

- **参考帧必须可复现**：同一面板两次落定后的采样区 hash 必须逐字节相同，否则该面板/该区域有持续动画 ⇒ 直接 FAIL。
  实测（同区域连扫 3 轮）：`display` / `region` / `users` / `mouse` 可复现；`multitasking` / `power`（电量文案刷新）/
  `applications` / `notifications` / `search` **不可复现** ⇒ 默认面板对取 `display` ↔ `region`。
- **出发页必须先停稳**：第一个采样帧就已经变化 ⇒ 该 trial 不成立（否则「首变」量的是上一次切换的尾巴）。

## 3. 上机读数（2026-12-01 14:34 / 14:37 两次独立跑，设备在机 `7.3.6-debug-vk189-suspend-ga6726a2def8f`）

| 跑 | trials | first_ms 中位 | first 真值区间 | settle 中位 / 最大 | 采样间隔中位 | 通道开销 | 阴性 |
|---|---|---|---|---|---|---|---|
| A（区域 320×260，`VIS_N=8`） | 8/8 | 152 | (78, 152] | **158 / 226 ms** | 92 ms | 111 ms | 0 帧 |
| B（同上，修 wake 前置后复跑） | 8/8 | 155 | (81, 155] | **211 / 246 ms** | 100 ms | 103 ms | 0 帧 |
| 首跑（区域 450×350，`VIS_N=6`） | 6/6 | 123 | (121, 123] | 213 / 250 ms | 143 ms | 119 ms | 0 帧 |

逐 trial（跑 B）：`first/lo/settle` = 144/73/226 · 154/78/154 · 161/73/161 · 172/85/172 · 101/1/213 · 160/83/160 · 149/79/246 · 99/1/99 ms。

**读数怎么解释**

- 采样分辨率 = 单帧抓帧耗时（`grim -g` 320×260 logical 出 960×780 PNG，**92–100 ms**／帧）。所以
  `first` 与 `settle` 的不确定度 ≈ ±1 帧 ≈ ±100 ms；`settle_ms_max=246` 与 `settle 中位 211` 的差在噪声内。
- **通道开销 103–119 ms** 是 `gnome-control-center <面板>`（GApplication D-Bus 激活，另一个进程把请求送到已有实例并退出）的实测中位；
  用户点侧栏行走的是同一条 `cc_shell_set_active_panel_from_id → adw_navigation_split_view_set_visible_page`，但**不付这笔激活开销**
  ⇒ 净「首变」≈ 0–50 ms、净「落定」≈ **50–110 ms**。
- 与 T76② 第一步合起来：**建面板 8–141 ms + 换页视觉落定 ≈ 50–110 ms**，仍在「一两帧」量级，
  **不足以解释「明显延迟」**。剩下的候选：① 触摸 → GTK 事件链（phoc 触摸合成 + 8 px 拖动阈值，`PITFALLS #799`/`#760`）；
  ② 如果用户当时操作的是 **phosh 快速设置面板**（不是 cc），那就是 `PhoshQuickSettingsBox` 的 revealer 排队
  （`archive/20261219-reports-old/phosh-settings-interaction-20261130.md`）—— 这两条都要另一套判据，不在本脚本范围。

## 4. 工具面事实（这轮实测出来的、下一轮别重走）

- `wf-recorder` **没装**；`ffmpeg -f kmsgrab` 在本机（msm/DPU）**取不到帧**（`Could not open encoder`，1.2 s 内 0 字节）⇒ 高帧率录屏这条路当下不通。
- `grim` 单帧代价：整屏 PNG **≈400 ms**、整屏 PPM ≈190 ms、**`-s 0.35` 反而更慢（≈650 ms）**、区域 200×200 ≈45 ms、
  320×260 ≈92–100 ms ⇒ 采样率只能在「区域大小 × 10 fps」里折中。分辨率靠 `grim -g` 区域，`-g` 是 **logical 坐标**（本机 scale=3，出图是 physical）。
- `grim` 在冷态第一次抓帧会 `failed to copy output DSI-1`（`device-ctl grab` 里已有「挪指针 → 重抓」兜底）；连续抓帧时不受影响。
- **锁屏态下 cc 窗口在锁屏背面**：首轮实测两帧**逐字节相同**（md5 一样），会静默量出「0 变化」⇒ 前置必须 `unlock` 且解锁后再确认 cc 进程数仍为 0。

## 5. 顺带修掉的一个存量缺陷（三处）：宿主侧脚本调**设备侧** `wake-screen.sh`

`scripts/wake-screen.sh` 是**设备侧**脚本（读 `/sys/class/drm/*`、用设备上的 `ydotool`），
而 `cc-panel-open-time.sh` / `cc-page-switch-visual.sh` / `osk-flows.sh` 都在宿主机 `bash "$ROOT/scripts/wake-screen.sh"`，
且失败被 `|| true` 吞掉 ⇒ **恒为静默 no-op**（实测在设备明明亮着时 rc=3、`出帧 = 否`）。
改成远程跑部署件、并显式给会话环境（ssh 继承 `XDG_RUNTIME_DIR=/run/user/0` 会让 grim 找不到合成器）：

```
dsh "XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 sh /usr/local/bin/elden-wake --quiet"   # rc=0、出帧 = 是
```

## 6. 判别力（门禁自证）

- `--selftest` **27/27**：解析/统计/判定 23 条 + 4 条变异。变异逐个证明门是活的：
  去掉「阴性必须 0」/「settle 中位 ≤ 上限」/「trial 数必须齐」任一 ⇒ 同一份该红的夹具变红；
  去掉 `vsw_settle` 的「其后全同」⇒ 「目标页只闪一帧」的夹具**变绿**（说明这道门真在拦东西）。
- 上机阴性对照（第 ③ 段）恒 **0 帧变化**；上机也证过「面板对无效 ⇒ FAIL」（`appearance` 那一轮：两帧 md5 相同 → 标定判 EMPTY）。

## 7. 判据入口

```
bash scripts/cc-page-switch-visual.sh --selftest              # 27/27
bash scripts/cc-page-switch-visual.sh --go                    # 默认 display ↔ region，8 次，上限 800 ms（~3 min）
bash scripts/cc-page-switch-visual.sh --go --bound 120        # 想验证「判据会红」就把上限压到实测值以下
```

输出 `KEY=VALUE`：`trials/first_ms_median/first_lo_ms_median/settle_ms_median/settle_ms_max/sample_ms_median/channel_ms/neg_changes/cleanup/region`；
日志 `out/cc-page-switch-visual/<ts>/`（f1.png / f2.png / trial-*.log / negative.log / main.log）。
