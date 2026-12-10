# 真机交互抽检（常驻 lane，2026-12-10 用户交办）

> **为什么有它**：UX 缺陷（输入法收起/候选词、外接键鼠、电源键熄屏、传感器、桌面壳、文本选择）分散在
> 内核 / phoc / phosh / stevia / GTK 五层，靠「想起来才看」必漏；且很多是**回归型**——
> 上一轮能用的能力被下一次重装/重编静默带走（r71 的自动旋转就是这么坏的：phosh 被换成原生包，reclaim 补丁丢失）。
> 所以把它做成**常驻 lane**：每轮至少跑一次机检，定期留档，人工项进 `TASKS/HUMAN.md`。

## 1. 两条腿

| 腿 | 内容 | 入口 | 判据 |
|---|---|---|---|
| **机检（自动）** | 能用一条命令判的 13 项：传感器面 S1–S3、硬件/电源 H1–H5、壳层 P1–P4、输入法 I1–I4 | `bash scripts/ux-probe.sh` | 三态输出；`--check` 的退出码：0=无 FAIL，1=有 FAIL，2=设备不可达 |
| **人肉（目视/真手指）** | 机检判不了的那部分：OSK 滚动不弹、Alt+Tab 切换器形态、中英候选、候选带空格、鼠标下拉抽屉、Esc/Alt+F4、熄屏、文本选择手柄 | 情景矩阵 §3；做完在对应 `TASKS/next/T11x.md` 写读数 | 每条必须在 T 条目里能指回「命令/截图 + 原始输出」 |

## 2. 抽检节奏

- **每轮**（每次会话轮）：`bash scripts/ux-probe.sh` 至少一次；有 FAIL 就在本轮修或写进对应 `T11x`。
- **定时**：`elden-ux-probe.timer`（host systemd，6h 一次）自动跑 `--tick`，留档到 `logs/ux-ticks/<UTC>.txt`（30 天自动清理）。
  装卸：`scripts/ux-probe-timer.sh install|remove|status`。
- **定期复查人肉项**：每周一次或每次「桌面栈有改动」后（phosh/phoc/stevia 升级、重装、ABI 重建）——清单 = §3。

## 3. 情景矩阵（人肉项；每条只写「怎么做 + 一眼判据」）

| # | 情景 | 怎么做 | 一眼判据 | 关联 |
|---|---|---|---|---|
| U1 | 滚动时不该弹键盘 | Firefox 里聚焦搜索框 → 滚动 3 屏 | 键盘收起且不再弹；点输入框仍能弹 | T114 |
| U2 | 输入框失焦转移 | 输入框 → 点空白 → 点输入框 | 点空白即收起，不残留 | T114 |
| U3 | 干净英文模式 | 关 word 补全 → 打 `hello` | 候选全英文，无中文词 | T116 |
| U4 | 中文候选上屏 | 点两个中文候选 | 上屏无空格 | T117 |
| U5 | 外接键盘输入法 | 插键盘打字（英文/中文来回切） | 出候选栏但 OSK 不占屏；状态栏有语言指示 | T118 |
| U6 | Alt+Tab 切换器 | 插键盘按 Alt+Tab（口径已由 `scripts/ux-keybindings.sh apply` 设好）；**无键盘时**用 `scripts/t115-alt-tab-probe.sh`（wtype + 截图判据） | 与底部栏下拉的 switcher 是同一套；连按能在窗口间步进（2026-12-10 探针 PASS=5/0，待真键盘复核） | T115 |
| U7 | 鼠标手势 | 鼠标从顶栏下拉、拖底 bar | 都能展开/切换 | T120 |
| U8 | 键盘快捷键 | Esc 关页面 / Alt+F4 关窗 | 都生效 | T120 |
| U9 | 电源键熄屏 | 按电源键、再按一次 | 熄屏/点亮（不锁死、不重启） | T121 |
| U10 | 传感器 | `monitor-sensor`（或自动旋转） | 有 accel/als 数据；旋转跟随 | T121 |
| U11 | 应用抽屉去重 | 打开抽屉找 bettbox | 只有一个图标，启动后无第二实例转圈 | T119 |
| U12 | 文本选择 | 长按选词 | 出现手柄 + 浮动工具栏 | T122 |

## 4. 机检判据清单（`scripts/ux-probe.sh`，2026-12-10 首次实测值）

| 判据 | 内容 | 首次实测（2026-12-10 09:1xCST） |
|---|---|---|
| S1 | SensorProxy `HasAccelerometer` / `HasAmbientLight` | PASS（true/true；**IIO sysfs 只有 1 个 PMIC ADC 属预期**，见 #887） |
| S2 | `iio-sensor-proxy` = active | PASS |
| S3 | `/dev/fastrpc-*` 在 | PASS（adsp/cdsp/cdsp-secure） |
| S5 | 本 boot 是否出现过 `orientation changed`（方向算出过） | **FAIL 0 次**（accel 有数但方向从未算出 ⇒ 自动旋转不可用，2026-12-10 用户报） |
| S4 | `AccelerometerOrientation`（**信息行**） | SKIP：当前 `undefined` = 平放/未倾斜 35° 的正常初值（r71 已定因+用户实测旋转正常），**不是故障** |
| H1/H2 | DSI-1 `dpms=On`、`status=connected` | PASS / PASS |
| H3 | 背光可读 | PASS（1024 / 4095） |
| H4 | 电源键有会话侧接管（phosh/gsd 持 `handle-power-key` block 抑制锁） | PASS（2 条） |
| H5 | （信息行）logind 生效值 + 抑制锁条数 | `HandlePowerKey=suspend`（被覆盖，不参与判定） |
| P1–P3 | phoc/phosh 在跑、greetd active | PASS |
| P4 | bettbox `.desktop` 条目 = 1 | **FAIL 2**（`bettbox.desktop` + `Bettbox.desktop`，T119 已定因） |
| I1 | ibus engine 可读 | SKIP（无图形会话时） |
| I2 | 输入法包在位 | PASS（27） |
| I3/I4 | **USB**（Bus=0003）输入设备数 ≥1 | SKIP（本 boot = 0 ⇒ 外接键鼠未插；板载 kbd handler 6/3 不计） |

**判据口径修正记录（首跑当轮就修了三条，全部落 `PITFALLS #887`）**：
① S1 原锚在 `/sys/bus/iio/devices` 数量 ⇒ 假红（本机传感器走 SSC/QMI，不落 IIO sysfs，改用 SensorProxy D-Bus 属性）；
② I3/I4 原数任意 `kbd`/`mouse` handler ⇒ 假绿（板载电源键/触摸屏也算），改数 USB 总线设备，0 个即 SKIP；
③ H4 原写「期望 logind `HandlePowerKey=ignore`」⇒ 假红（实测 `suspend`，被会话层 `block` 抑制锁覆盖），改判「有没有会话侧持有人」；
④ S4 首版把 `AccelerometerOrientation=undefined` 判红 ⇒ 也是假红（r71 已定因：平放未倾斜的正常初值，用户实测旋转正常），现降为信息行。

## 5. 抽检记录（只在有 FAIL 或人肉项变化时追加一行；全绿不留档）

| 日期 | 机检 | 失败项 | 处置 |
|---|---|---|---|
| 2026-12-10（首跑，口径未修） | PASS 12 / FAIL 3 / SKIP 1 | 假红 S1（IIO=1）、H4；真红 P4 | 三条口径当轮修正 → #887 |
| 2026-12-10（修正后复跑） | PASS 13 / FAIL 0 / SKIP 3 | —（S4 降信息行后无真红） | P4 已于当轮修好；S4 见上条假红修正 |
| 2026-12-10（H32 倾转后） | **PASS 13 / FAIL 0 / SKIP 3** | — | `S5` 转绿（`orientation changed ×2`、`right-up`）⇒ 本 boot 旋转正常；T121 收口 |

## 6. 指针

- 条目：`TASKS/next/` 下的 T114–T122（九条，逐条一个文件；本轮用户交办）
- 脚本：`scripts/ux-probe.sh`（`--selftest` 自证；`--tick` 留档）；定时器：`scripts/ux-probe-timer.sh`
- 同族既有 lane：D3（输入法与桌面体验）、D13（侧滑返回手势）、D18（键盘设置 GUI）
