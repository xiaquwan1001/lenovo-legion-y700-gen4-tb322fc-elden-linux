# phosh/ — Phosh / Phoc / Stevia 桌面栈

## 目录（按上游组件分子目录，2026-12-25 拆分；2026-12-26 组件内按 MR/任务收拢）

- `shell/`：**phosh shell 本体**。主题内任务小节：`phosh-2005/`（!2005 power-mode 评审/合并）、
  `phosh-2018/`（!2018 rotation suggestion claim/rework/#1165 测试方案）、`gmobile/`（gmobile 面板与 u1 面板备料）、
  `alpine/`（Alpine 发行版修补）；其余 GTK4 !1563 / appmenu / reclaim / docked-osk / swipe-away 等留组件根。
- `phoc/`：**phoc 合成器**。主题内任务小节：`phoc-838/`（MR !838 layout-transaction 拆分/rework + upstream draft）、
  `edge-swipe/`（!829 edge swipe + 复现）、`rotation/`（旋转过渡动画 r113–r122）、`osk/`（输入法激活/弹出/键盘抓取/extkbd）；
  其余 output-power / syncobj / touch-swipe / pointer-drag 等留组件根。
- `stevia/`：**stevia OSK**。[!353 路线](stevia/reports/stevia-353-history-20261229.md) · [上机清单与双屏对照](stevia/reports/stevia-353-device-plan-20261229.md) · [!350 双拇指键盘 MR 与流水线回读](stevia/stevia-350/reports/stevia-350-release-pipeline-20261231.md)；
  formal IME 协议在 `ime/stevia-formal-ime/`（不属 phosh 组件）；其余 0.59/127/keypad/swipe 补丁留组件根。
- `pms/`：**phosh-mobile-settings**。主题内任务小节：`pms-418/`（MR !418 rework/a11y 复核）、`pms-26/`（#26 applications 面板）；
  [PMS 0.59.0-1 生产核查](pms/reports/pms-panel-prod-readonly-20270102.md#p8-离线核对注册函数和内嵌模板)：同摘要程序的控制中心注册函数直接返回，六页初始禁用；Wi-Fi 落页仍需交互实测。
- `gtk/`：**GTK 工具包面**。主题内任务小节：`gtk-10837/`（entrycompletion 行高 MR !10837）、`gtk-10010/`（GTK4 迁移闸门 trace）、
  `wayland-nav/`（gdk nav patch + 玩具客户端 + outreach）。
- `ux/`：**跨组件交互与验证**。主题内任务小节：`nav-343/`（wayland-protocols #343 navigation-intent 全套）、
  `app-grid-jitter/`（app-grid 抖动补丁与复验）；a11y/gesture/OSK 探针脚本留 `ux/scripts/`。

各组件内任务小节沿用 `patches/` `drafts/` `reports/` `scripts/`（按实际有内容建）；未归入小节的跨任务件留组件根同名目录。

主题级共享件（不分组件）：

- `scripts/`：构建/安装/部署/会话脚本（`build-phoc-*.sh`、`build-phosh-*.sh`、`phoc-install.sh`、
  `phosh-install.sh`、`deploy-*.sh`、`start-desktop.sh`、`setup-session-greetd.sh`）与 `tools/`（uinput 系工具件）。
- `reports/artifacts/`：证据目录（跨组件共用、历史报告只读引用）；`reports/trials/` `reports/d-reboot-*/`：设备回归留档。
- `drafts/external-drafts-20261220/`：跨组件外发批次（SENT + 各组件 receipt，拆开即断链）。
- 传感器用户态（libssc / iio-sensor-proxy）上游件已迁 `sensors-userspace/`（不属桌面栈组件）。
- `pitfalls/sessions/`：桌面栈踩坑条目（编号在主题级全局引用，不按组件拆）；`archive/`：归档；`versions/`：版本台账。

**2026-12-26 删除（重复/过时，不再搬运）**
- `phosh/reports/MOVED-TO-armlinux-phosh.md`：迁移期纯指针文档（迁移事实见 `git log` 与 `MIGRATED.md`）。

---

## 边界 / 上游 / 溯源（吸收自 armlinux-phosh，2026-12-22）

通用 ARM Linux 上游跟进仓：**Phosh / Phoc / Stevia / Gmobile / Phosh Mobile Settings / Wayland protocols** + 桌面会话辅助脚本。
测试机可能是 Lenovo Y700（elden/TB322FC），但本仓补丁/脚本不带产品/机型特例；设备 profile 留 `xqh/y700-elden`。

## 边界
- 补丁/草稿按组件落位：`phosh/<组>/patches/`、`phosh/<组>/drafts/`
- 脚本：`phosh/scripts/`（构建/部署/会话/工具）+ `phosh/<组>/scripts/`（组件探针与自检）
- 报告：`phosh/<组>/reports/`；证据留 `phosh/reports/artifacts/`
- 不含：中文输入法栈（已独立到 `armlinux-ime`）、设备 gsettings/dconf/服务清单、`gmobile-elden-*.json`（留 y700）

- **D02 真机只读会话探针（2027-01-01）**：[生产 D02 清点](../kernel/daily-next/display-input/reports/d02-production-20270101.md) 记录生产根的工具、DSI、背光与 SPI 触摸父链；[DPMS/会话探针报告](../kernel/daily-next/display-input/reports/d02-dpms-20270101.md)记录一次 `--check-session` 只读核对（rc=0、无 `SetActive`），不计 20 轮灭亮或日用 D02 签收。
- **P10 生产根只读复核（2027-01-01）**：[逐包与 OSK 报告](shell/reports/phosh-packages-device-20270101.md)记录 41 项包策略、在役 Stevia 进程/文件和升级覆盖风险；未安装、卸载或修改设备。

- **固定单屏**：[GTK3 主机](stevia/reports/stevia-353-host-20261229.md) · [服务端](stevia/reports/stevia-353-server-20261229.md) · [设备 A/C](stevia/reports/stevia-353-device-20261230.md) · [协议复核](stevia/reports/stevia-353-audit-20261230.md)。[采集器校准](stevia/reports/stevia-353-capture-20261231.md)后，[8 轮设备对照](stevia/reports/stevia-353-maskcap-20261231.md)中两处旋转的合成输出撤罩时间从 A 的 3.100–3.130 s 降至 C 的 0.488–0.536 s，不是面板实测时延。
- **主机反例**：[固定尺度动画](stevia/reports/stevia-353-anim-20261230.md)的结果不能推广到[跨尺度切换](stevia/reports/stevia-353-xscale-20261230.md)（24/24 个特定交叠样本断连，A/C 都有）或[撤屏后退出](stevia/reports/stevia-353-lifecycle-20261231.md)（两臂均有断言）。[嵌套遮挡](stevia/reports/stevia-353-occ-20261231.md)单独统计，不并入设备样本。撤屏悬空指针的最小修复与宿主回归见[输入面重建候选](stevia/reports/stevia-input-surface-20270101.md)（原码撤屏 18/18 断言 → 补丁 0/18，未上机、未部署）。
- **撤屏期间失名与连续撤屏**：[S1 宿主补测](stevia/reports/stevia-replug-20270101.md)命中 10/10 个目标时序，候选 7/7 正常退出、4/4 次恢复输入均见协议转发，但 3/7 出现 Phoc 布局事务超时。零输出后重新插入未证实。[S2 逐行复核](stevia/reports/stevia-pending-20270101.md)确认三段末次 ack 到销毁之间均无同面 commit，50/50 个变异拒收；[S3 跟踪补丁与分析器](stevia/reports/stevia-s3-trace-20270102.md)覆盖 12 个合成流，拒收 58 个反例；[核包](stevia/reports/stevia-s3-trace-20270102.md#派前核对-debian-源包)只有匹配二进制，缺 Debian 0.59.0-1 源包，插桩实跑 0 轮，超时余项归属未证实。另见[单屏无客户端启动对照](../kernel/daily-next/display-input/reports/d02-touch-20270101.md#隔离测试面与屏幕键盘)：首代隐藏销毁也有 3 秒超时，A/B/C 各 3 次，超时 3/0/3。

## 上游
`gitlab.gnome.org/World/Phosh/{phoc,phosh,stevia,gmobile}`、`guidog/phosh-mobile-settings`、`wayland-protocols`。
跨 freedesktop / GTK 上游跟踪索引：`device/drafts/freedesktop-upstream-20261221/`（不另拆 wlroots/gtk 子仓；GTK 备料用 `git ls-files 'device/drafts/freedesktop-upstream-20261221/gtk/*'` 现查）。

## 迁移来源
迁移来源见 `git log -3 -- phosh/MIGRATION.md`：来自 `xqh/y700-elden@05b145253f7a2d29ca3c67936ef5e9cd1417f770`，
**414 文件 / 189 commits**，`git filter-repo` 保留历史；源仓历史未改。远端：https://git.ustc.edu.cn/xqh/armlinux-phosh（public，main 已首推）；发展轨迹概况用 `git log --oneline -- phosh/TRAJECTORY.md` 复核。

## 红线
- 通用代码不写产品/机型特例（elden/TB322FC/Lenovo）。
- 投递上游前按 `upstream-pr-etiquette` 自查。
