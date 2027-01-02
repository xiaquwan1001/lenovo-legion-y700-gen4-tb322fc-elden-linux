# phoc #438 预算化输出过渡动画四档真机对照与默认值定稿（2027-01-02）

- **任务卡**：`t-20270102-bbc6a5`（接续会话 `01a2d42f-3979-740a-a071-eabeaab049be`）
- **上游补充回帖**：[World/Phosh/phoc#438#note_2981718](https://gitlab.gnome.org/World/Phosh/phoc/-/issues/438#note_2981718)（`2027-01-02T03:43:06.705Z`，HTTP 201，回读逐字符匹配；未触碰 `!838`）
- **设备与内核**：`HA2EXB0E`（Lenovo Legion Y700 TB322FC / SM8750，1904×3040 @ 165 Hz，Mesa 26.3.2-2 freedreno Adreno 830，Linux `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，active 槽 `_b`）
- **测试二进制**（arm64 静态内嵌 wlroots 0.20.2，基线 `World/Phosh/phoc` `main` `0aea1d6d` + `!838` `b964a1d3` + `0002b`）：
  - **A（上游基线 150 ms 黑盾牌）**：`phoc-baseline-shield-arm64`（sha256 `bcf8fcfdf34f5839…`）
  - **B / C1 / C2（预算化过渡件）**：`phoc-transition-budget-arm64`（sha256 `57e800705d066e11…`），配合 `mobi.phosh.phoc.gschema.xml`（`a6bc193cd7250a72…`）的 `output-transition-duration` = `0` / `150` / `200`
- **原始数据与归档**：汇总与紧凑日志见 [phoc-438-ab-20270102-data/](phoc-438-ab-20270102-data/)（含 `summary.csv`、`summary.json`、各轮 `driver.json` / `journal-phoc.txt` / `layer-stall.log` 与还原校验 `restore-verify*.txt`）；大体积 `.fp` 二进制帧指纹与 `scene-before.png` 留存于本地不入库目录 `device/out/phoc-438-ab-20270102/data/`。

---

## §0 一页数字结论与定稿建议

1. **总样本与稳定性**：四档（A/B/C1/C2）× 三真机场景（洁净锁屏 `lock` + 解锁可见前台终端 `foot_fg` + 解锁可见前台浏览器 `firefox_fg`，各 11 次旋转）+ 5 组 `phoc-layer-stall` 预算触发测试 + 首轮复核。[CSV](phoc-438-ab-20270102-data/summary.csv) 与 [JSON](phoc-438-ab-20270102-data/summary.json) 均为 **251/251 次 `rc=0`**：主对照 132、预算 20，另有原 `C1_lock` 11 和前台未确认的 8 组各 11；后 99 次不并入主对照。原回执的 260 次多出 9 次，未证实。归档记录中，**0 crash、0 assertion、0 CRITICAL、0 GPU reset、0 hangcheck、0 recover_worker、`Δcore.phoc=0`**。
2. **黑帧彻底消除（779 → 0）**：
   - **A（上游 150 ms 黑盾牌）**：三主场景 33 次旋转共录得 **779 帧纯黑**（`lock` 107 帧、`foot_fg` 599 帧、`firefox_fg` 73 帧；`min mean = 0.00`、`blackfrac = 1.0000`）。遇 Stevia OSK 已知 3 s 事务超时（`foot_fg` 中 3/11 次）时，A 整整黑屏 3 秒再叠加 150 ms 盾牌淡出。
   - **B / C1 / C2 及全部 5 组 stall 测试**：**0 黑帧**（`lock` `min mean ≥ 212.27`、`foot_fg` `≥ 148.23`、`firefox_fg` `≥ 161.16`）。
3. **相对上游 A（150 ms 黑盾牌）的端到端净增（按旋转类别拆解）**：
   - **逻辑尺寸变化旋转（竖↔横，6/11 次，上游会升黑盾牌）**：
     - **B（`duration=0` 纯冻结）**比 A 快 **167.5–190.7 ms**（非超时）与 **103.6 ms**（3 s 超时）；
     - **C1（`duration=150`）**比 A **零回归且略快**：剔除 Phosh 事务抖动后的事务后尾段（`post_txn`）配对差中位为 **`lock −38.0 ms`、`foot_fg −65.9 ms`、`firefox_fg −18.3 ms`**（总时长 `tot_c` 差中位 `+12.8 / −11.9 / −9.3 ms`）；在 `foot_fg` 3 次真实 Stevia 3 s 超时中，C1 自动跳过淡出，比 A 快 **−90.1 ms**。
     - **C2（`duration=200`）**：`firefox_fg` 事务后尾段比 A 慢 **+12.2 ms**（`tot_c +10.6 ms`），`foot_fg` 非超时 `tot_c +27.8 ms`；在 `lock` 上因事务频繁 ≥400 ms，**3/6 次自然触发封顶（200→150 ms）**才使总时长略低于 A（`−22.6 ms`）；3 s 超时自动跳过，比 A 快 **−91.7 ms**。
   - **同尺寸 180° 翻转（`normal↔180`、`90↔270`，5/11 次，无布局事务）**：上游 A 不升盾牌（`~9–12 ms`），B 同样 `~8–11 ms`；C1 播放 150 ms 淡出（净增 **+127.6…+148.2 ms**），C2 播放 200 ms 淡出（净增 **+180.3…+190.7 ms**，比 C1 慢 **+41.9…+50.7 ms**）。
4. **预算路径 20/20 命中预期（含 journal `g_debug` 读数）**：
   - `≥400 ms` 封顶 150 ms：`C2_stall550`（200 ms + 550 ms stall）**4/4 命中** `Output transition: layout took 556–564ms, capping fade to 150ms`，实测淡出中位 **121.7 ms**；`C1_stall550`（150 ms + 550 ms stall）**0/4 冗余封顶**，保持 150 ms（实测 **136.9 ms**）。
   - `≥1000 ms` 跳过：`C1_stall1200`（4/4）、`C2_stall1200`（4/4）命中 `Output transition: skipping, layout took 1205–1215ms`，实测淡出 **0.0 ms**。
   - `3000 ms` 事务超时跳过：`C2_stallnever`（4/4）命中 `Timeout (3000ms)` + `Output transition: skipping, layout took 3006–3011ms`，实测淡出 **0.0 ms**；**真实日常场景 `C1_foot_fg`（3/3）与 `C2_foot_fg`（3/3）的 Stevia 超时同样自动命中 `skipping, layout took 3006–3010ms`**。
5. **默认值定稿结论：推荐 `150 ms`（替代原型 `200 ms`）**：
   - 与上游 `PHOC_ANIM_DURATION_SHIELD_MS = 150` 严格对齐，竖↔横日常旋转相对上游 **0 净增（实测 −18…−66 ms 事务后尾段）**，避免在 400 ms 阈值附近出现 200 ms 与 150 ms 切换的不一致手感；
   - 同尺寸翻转与快速旋转比 200 ms 干脆 **42–51 ms**，仍提供 6–10 帧（65 Hz 探针下；无探针 165 Hz 屏下约 24 帧）顺滑交叉淡出；
   - `≥400 ms` 封顶 150 ms 保留，继续保护手工调大 `output-transition-duration`（如 200/250 ms）的用户；追求极致瞬切的用户可设 `0`（纯冻结）。
   - 注：本次未原地修改 `phoc-anim-budget-20270102/0005`（保持补丁与已测二进制 `57e80070…` 严格一致），待上游 `!838` 落地后提动画 MR 前把 schema 默认值及 `test-output-transition.c` 从 `200` 调整为 `150` 并重跑单测即可。
6. **设备还原校验**：收尾已恢复原 `/usr/bin/phoc`（`0f2b6bd8f4627663…`）、原 `mobi.phosh.phoc.gschema.xml`（`5bbd6e52b3574ac2…`）、`gschemas.compiled`（`7dbf4e55f94d5ccb…`）、壁纸与锁屏 gsettings，撤除临时 `dpkg-divert` 与 `apt-mark hold`，`greetd=active`、`systemd_failed=0`、`phoc=1 phosh=1`、`Transform=normal`，租约 `free`。

---

## §1 方法与场景控制

- **探针**：宿主机交叉编译 `wlr-cap-timeline`（`zwlr_screencopy_manager_v1` v1 连续捕帧，~55–65 Hz，记录 wlroots 呈现时间戳 `ready_ts`、每帧最大通道亮度均值 `mean`、黑像素占比 `blackfrac` 及 64×48 亮度指纹 `.fp`）与 `phoc-layer-stall`（`phosh/phoc/scripts/probes/`）。平板侧 **0 编译**。
- **日志通道**：通过 `mobi.phosh.Phoc.DebugControl.LogDomains` 动态启用 `["phoc-output", "phoc-output-shield", "phoc-layout-transaction"]`，在 `journalctl -b -o short-unix _COMM=phoc` 中同步采集 `Modesetting`、`Layout transaction finished after Xms`、`Timeout (3000ms)`、`capping fade to`、`Output transition: skipping`。
- **旋转序列**：沿用 r122 的 11 次固定序列（起始 `normal`，间隔 3.5 s）：
  `normal→90→270→normal→90→normal→180→normal→270→90→180→normal`（6 次逻辑尺寸变化 + 5 次同尺寸翻转）。
- **三场景与视觉门禁**：
  1. `lock`：每次切档重启 `greetd` 后的洁净锁屏，亮色测试壁纸 `bright-438.png`（黄底 + 四边色条 + 白圆，中区均值 `~200–222`）。首轮 `C1_lock` `#0` 因启动后 1.3 s 状态栏元素延迟刷新拉偏参照帧，第二轮补跑稳态 10 s 后的 `C1_lock_clean` 作主对照（原 `C1_lock` 同样归档备查）。
  2. `foot_fg`：经 `uinput-touch swipe 952 2600 952 400 15` 上滑解锁 Phosh，前台启动亮青色终端 `foot`（`#d0f4ff` 底 + 隐藏光标防闪烁），启动前 `grim` 像素断言中区 RGB `(189.7, 223.7, 230.9)` 确认终端真正在前台可见（首轮未上滑解锁时应用停在锁屏后方，已剔除出主表并单独重跑全部四档 `*_fg`）。注：因 `foot` 激活文本输入，Phosh 自动调起 Stevia OSK，四档均稳定复现已知 Stevia 3/11 次 3 s 超时（见 `stevia-osk-ack-commit-device-20261228.md`），恰成为真实世界的超时跳过对照组。
  3. `firefox_fg`：解锁后前台启动 Wayland `firefox` 打开本地亮薄荷绿页面 `bright-page.html`（`#c8ffd0` 底 + 四边色条 + 居中卡片），启动前 `grim` 像素断言中区 RGB `(190.6, 236.0, 204.9)` 确认浏览器真正在前台可见，全程 0 超时。
- **统一口径**：
  - `tot_c = t_visible − t_commit`（DRM Modesetting 提交至新布局画面稳定呈现，64×48 指纹差 `≤0.35/255` 且连续两帧稳定；若因旋转后 2 s 无关 UI 变更致参照漂移，回落至连续三帧帧间差 `≤0.10/255`，仅 `A_firefox_fg #0` 触发，检得 `477.0 ms` 与逐帧表吻合）。
  - `post_txn = tot_c − j_txn_ms`（扣除 Phosh 客户端重排事务自身抖动，精确隔离合成器过渡尾段开销）。
  - `black_frames`：`[t_commit, t_visible]` 内 `blackfrac ≥ 0.85` 或 `mean ≤ 15.0` 的提交帧数。

---

## §2 四档 × 三场景实测汇总

### 2.1 分场景核心读数（中位数，单位 ms）

| 场景 | 档位 | 全 11 次 `tot_c` | 全 11 次 `tot_r` | 黑帧数 | 最小 `mean` | 竖↔横非超时 `tot_c` / `txn` / `post_txn` | 竖↔横超时 `tot_c` (n) | 同尺寸 `tot_c` / `fade` | 命中 `cap` / `skip` |
|---|---|---:|---:|---:|---:|---|---|---:|---|
| **锁屏 (`lock`)** | **A**（150ms 盾牌） | 539.0 | 553.4 | **107** | **0.00** | 591.5 / 401.0 / **190.9** (n=6) | — | 12.0 / 0.0 (n=5) | 0 / 0 |
| | **B**（`dur=0`） | 381.9 | 385.9 | **0** | 222.56 | 399.5 / 395.5 / **5.6** (n=6) | — | 9.1 / 0.0 (n=5) | 0 / 0 |
| | **C1**（`dur=150`） | 515.7 | 528.9 | **0** | 212.27 | 605.2 / 453.5 / **152.7** (n=6) | — | 137.7 / 127.3 (n=5) | 0 / 0 |
| | **C2**（`dur=200`） | 548.7 | 565.1 | **0** | 222.29 | 567.6 / 402.0 / **166.7** (n=6) | — | 191.2 / 181.9 (n=5) | **3** / 0 |
| **解锁终端 (`foot_fg`)** | **A**（150ms 盾牌） | 475.6 | 493.0 | **599** | **0.00** | 485.7 / 250.0 / **230.1** (n=3) | **3139.0** (n=3) | 9.4 / 0.0 (n=5) | 0 / 0 |
| | **B**（`dur=0`） | 276.4 | 292.5 | **0** | 151.46 | 285.7 / 283.0 / **4.4** (n=3) | **3030.7** (n=3) | 7.7 / 0.0 (n=5) | 0 / 0 |
| | **C1**（`dur=150`） | 473.8 | 492.7 | **0** | 148.32 | 481.2 / 332.0 / **161.7** (n=3) | **3046.0** (n=3) | 146.5 / 133.5 (n=5) | 0 / **3** |
| | **C2**（`dur=200`） | 513.2 | 529.3 | **0** | 148.23 | 513.5 / 321.0 / **192.6** (n=3) | **3044.6** (n=3) | 198.3 / 188.0 (n=5) | 0 / **3** |
| **解锁浏览器 (`firefox_fg`)** | **A**（150ms 盾牌） | 477.0 | 491.7 | **73** | **0.00** | 519.6 / 340.0 / **182.7** (n=6) | — | 9.4 / 0.0 (n=5) | 0 / 0 |
| | **B**（`dur=0`） | 348.7 | 359.5 | **0** | 171.07 | 358.2 / 352.0 / **5.7** (n=6) | — | 10.7 / 0.0 (n=5) | 0 / 0 |
| | **C1**（`dur=150`） | 475.4 | 486.8 | **0** | 161.16 | 520.7 / 354.0 / **164.3** (n=6) | — | 157.6 / 150.2 (n=5) | 0 / 0 |
| | **C2**（`dur=200`） | 474.8 | 486.5 | **0** | 161.55 | 544.0 / 344.5 / **195.3** (n=6) | — | 203.2 / 187.9 (n=5) | 0 / 0 |

### 2.2 同序号配对差值（中位数，单位 ms；负值表示前者更快）

| 对比 | 场景 | 竖↔横非超时 `Δtot_c` | 竖↔横非超时 `Δpost_txn` | 竖↔横 3 s 超时 `Δtot_c` | 同尺寸翻转 `Δtot_c` |
|---|---|---:|---:|---:|---:|
| **B − A** | `lock` / `foot_fg` / `firefox_fg` | −183.9 / −190.7 / −167.5 | −184.5 / −225.7 / −177.0 | −103.6 | −2.3 / −2.1 / −0.4 |
| **C1 − A** | `lock` / `foot_fg` / `firefox_fg` | +12.8 / **−11.9** / **−9.3** | **−38.0 / −65.9 / −18.3** | **−90.1** | +127.6 / +139.6 / +148.2 |
| **C2 − A** | `lock` / `foot_fg` / `firefox_fg` | −22.6 / +27.8 / +10.6 | −23.8 / −37.9 / +12.2 | **−91.7** | +180.3 / +190.7 / +189.4 |
| **C1 − B** | `lock` / `foot_fg` / `firefox_fg` | +181.6 / +204.8 / +166.3 | +147.8 / +159.0 / +157.8 | +13.5 | +130.7 / +137.9 / +148.6 |
| **C2 − B** | `lock` / `foot_fg` / `firefox_fg` | +166.8 / +236.8 / +192.0 | +160.0 / +187.8 / +190.4 | +11.9 | +182.6 / +190.6 / +191.7 |
| **C2 − C1** | `lock` / `foot_fg` / `firefox_fg` | −29.0* / +34.9 / +24.5 | +16.1 / +30.9 / +33.9 | −1.4 | **+50.7 / +46.9 / +41.9** |

> \* `C2_lock` 相对 `C1_lock_clean` 的 `Δtot_c = −29.0 ms` 来自该轮 Phosh 事务本身抖动（`C1` 453.5 ms vs `C2` 402.0 ms）且 `C2_lock` 有 3/6 轮被自动封顶到 150 ms；剔除事务抖动后的 `Δpost_txn` 为 **+16.1 ms**。

---

## §3 预算阈值实测（`≥400 ms` 封顶 150 ms 与 `≥1000 ms` 跳过）

通过 `phoc-layer-stall --output DSI-1 --width 0 --height 0 --layer overlay --ack-delay <550|1200|never>` 精确控制布局事务耗时，每组执行 4 次竖↔横旋转（`normal→90→normal→270→normal`）：

| 组别 | 配置 `dur` | 注入延迟 | 实测 `txn` 中位 (ms) | 实测 `freeze` 中位 (ms) | 实测 `fade` 中位 (ms) | 黑帧 | journal `g_debug` 命中 |
|---|---:|---|---:|---:|---:|---:|---|
| `C1_stall550` | 150 ms | 550 ms | 555.5 | 563.2 | **136.9** (130.7–157.3) | 0 | `cap=0, skip=0`（配置已 ≤150 ms，按设计不降级不刷日志） |
| `C2_stall550` | 200 ms | 550 ms | 558.0 | 567.2 | **121.7** (114.5–130.6) | 0 | **4/4 封顶**：`Output transition: layout took 556/563/564/559ms, capping fade to 150ms` |
| `C1_stall1200` | 150 ms | 1200 ms | 1205.0 | 1218.3 | **0.0** (0.0–0.0) | 0 | **4/4 跳过**：`Output transition: skipping, layout took 1205/1209/1210/1208ms` |
| `C2_stall1200` | 200 ms | 1200 ms | 1208.0 | 1225.2 | **0.0** (0.0–0.0) | 0 | **4/4 跳过**：`Output transition: skipping, layout took 1207/1215/1214/1209ms` |
| `C2_stallnever` | 200 ms | `never` | 3000.0 | 3029.8 | **0.0** (0.0–0.0) | 0 | **4/4 超时+跳过**：`Timeout (3000ms)` + `Output transition: skipping, layout took 3010/3009/3006/3011ms` |

自然触发记录：
- `C2_lock`（无注入）：3/6 竖↔横自然命中 `Output transition: layout took 467/417/420ms, capping fade to 150ms`；
- `C1_foot_fg` / `C2_foot_fg`（真实 Stevia OSK 超时）：各 3/3 自动命中 `Output transition: skipping, layout took 3006–3010ms`。

---

## §4 稳定性、收尾还原与边界说明

### 4.1 稳定性与收尾还原校验（两轮均由 `EXIT` trap 自动恢复并核验）

| 校验项 | 恢复前基线（as-found） | 第二轮收尾实读（`restore-verify-fg.txt`） | 判定 |
|---|---|---|---|
| `/usr/bin/phoc` sha256 | `0f2b6bd8f4627663…`（Debian `0.59.0-1`） | `0f2b6bd8f46276631332b63a9c587f29c5004ef83365a0f98ba165651b6ec882` | PASS |
| `mobi.phosh.phoc.gschema.xml` sha256 | `5bbd6e52b3574ac2…` | `5bbd6e52b3574ac208983accec050c636ba3bd84e737ef21b84d2116efeaae7b` | PASS |
| `gschemas.compiled` sha256 | `7dbf4e55f94d5ccb…` | `7dbf4e55f94d5ccb5bb346b6db7e102bb0a5cc497daf760ace2b06bbfff432b7` | PASS |
| `dpkg-divert` / `apt-mark hold` | 无 / 无 | 无 / 无 | PASS |
| `greetd` / `systemd_failed` / 进程 | `active` / `0` / `phoc=1 phosh=1` | `active` / `0` / `phoc=1 phosh=1` | PASS |
| `Transform` / 壁纸 / `idle-delay` / `lock-enabled` | `normal` / emerald / `uint32 300` / `false` | `normal` / emerald / `uint32 300` / `false` | PASS |
| 设备租约 `dev-lease devices` | `free` | `HA2EXB0E free` | PASS |

### 4.2 诚实边界（未覆盖面）

1. **65 Hz `zwlr_screencopy` 探针负载**：与 r122 同理，持续全帧 shm 回拷占 GPU/内存带宽并强制 `attach_render`，四档对称可比，绝对 `txn_ms` 高于无探针日常使用；帧采样步长 ~15–24 ms。
2. **冻结窗口内物理扫描内容**：`zwlr_screencopy` 仅在输出提交帧时回报，B/C1/C2 在 `modeset_freeze` 期间无新提交（DRM 继续扫描冻结帧）；本报告「0 黑帧」覆盖全部已提交帧，且 A 档在同一探针下明确检出 779 帧纯黑（`mean=0.0`），证明探针具备直接检出黑盾牌的能力。
3. **测试过程发现的两项操作细节**：
   - 上游 `main` `0aea1d6d` 新增 `hide-cursor-timeout` schema 键，因此基于 `main` 编译的基线件 A 也需先安装新 `mobi.phosh.phoc.gschema.xml` 并 `glib-compile-schemas` 才能在 Debian 0.59.0-1 根文件系统中启动。
   - 仅调用 `org.gnome.ScreenSaver.SetActive(false)` 只亮屏不解锁 Phosh 锁屏，必须 `uinput-touch swipe` 上滑解锁并以 `grim` 像素断言确认应用可见在前台；首轮未解锁的 `*_foot` / `*_firefox` 已弃用并由 `*_foot_fg` / `*_firefox_fg` 完整替代。
4. **单输出范围**：本轮仅测单内屏 `DSI-1`；多输出与物理 DP 热插拔仍归属 `!838` 独立条件项（未上机）。
