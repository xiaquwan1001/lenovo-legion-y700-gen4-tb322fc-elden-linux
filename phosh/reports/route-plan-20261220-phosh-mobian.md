# 路线 5 排线：Mobian+phosh 包查漏补缺 / mobile panel / 上游态 / OSK 分工（2026-12-20）

> 性质：只读排线报告。**零设备写、零安装/删除、零外发/评论/push**。
> 只读设备查询：`timeout 20 ssh -o BatchMode=yes root@192.168.7.1 'dpkg-query …'`（仅 `dpkg-query`），得到 1082 条已装包记录。
> 参考（只读）：本仓 `reports/` 与 `patches-userland/`；设备仓只读 `reports/progress-consolidated-20261220.md`、
> `reports/phosh-mobian-return-prep-20261219.md`、`reports/maintainer-mail-userland-20261220.md`、
> `reports/pms-26-mr-20261220.md`、`reports/t138-pms-gcc-panels-20261217.md`、`reports/wayland-343-draft-mr-prep-20261219.md`、
> `reports/mobian-bengalos-desktop-baseline-20261202.md`、`TASKS/HUMAN.md`、`TASKS/NEXT.md`。
> 规范：本文不写产品/机型标识；只记可复核读数与待办，不把推断当结论（标【待核】的项在动作前必须现查）。

---

## 0 结论速览

1. **包基线本身无 P0 缺包**：设备现态 1082 包，桌面栈五件齐（phoc 0.59.0-1 / phosh 0.59.0-1+b1 / pms 0.59.0-1 /
   phosh-osk-stevia 0.59.0-1 / xdg-desktop-portal-phosh 0.59.0-1，libgmobile0 0.7.5-1）；对照只读基线
   `apt-list.txt` **151/151**、`daily-baseline.tsv` P0/P1 **52/52** 全在机；P2 9 项缺。
   **真正的 P0 能力缺口是「PMS 默认未带 gcc-panels」**（打包/构建选项缺口，不是缺包），它让 phosh 0.59 的
   「Wi-Fi Settings」入口落到没有 Wi-Fi 页的 Mobile Settings。
2. **Mobian 侧没有自有桌面栈**：Mobian 自有仓只发 meta（`mobian-phosh → phosh-full`），桌面栈全部来自 Debian forky；
   按既有裁决（G1-37）**不引入 `mobian-*` / `phosh-core` 元包**，只按叶级包补缺（P1/P2 表见 §1）。
3. **pms #26 已闭环到 Draft !418**（12-20 创建，CI `1168934` success，0 notes）；下一批 = ① 跟评审收口 !418，
   ② 落 gcc-panels 三选一，③ 按 #26 预留的 `MsApplicationSettingsSection` 注册表补 portal / notification 权限节（先定设计）。
4. **上游最高优先解锁项 = `phosh!2005`**（guidog 12-19 已 approved，仅 `need_rebase`，main 前进 5 提交到 `54706408`，
   无冲突/0 unresolved/只动 `src/monitor/monitor.c`）→ rebase + force-push 即可合，属人工门外发项。
5. 本轮**零外发**；所有评论/推送/开 MR 均列 §3.2 人工门。

---

## 1 Mobian+phosh 包查漏补缺

### 1.1 可核对基线（三个来源，口径分清）

| 基线 | 读数 | 用途 |
|---|---|---|
| 设备只读 `dpkg-query`（2026-12-20 本轮） | **1082** 已装包；`phoc 0.59.0-1`、`phosh 0.59.0-1+b1`、`phosh-common 0.59.0-1`、`libphosh-0.45-0 0.59.0-1+b1`、`phosh-mobile-settings 0.59.0-1`、`phosh-osk-stevia 0.59.0-1`、`phosh-osk-stevia-common 0.59.0-1`、`xdg-desktop-portal-phosh 0.59.0-1`、`libgmobile0 0.7.5-1`；`libgtk-4-1 4.24.1+ds-1`、`libadwaita-1-0 1.10.0-2`、`gnome-control-center 1:51.1-2`、`gnome-settings-daemon 51.0-2`、`gnome-session-bin 51.0-2`、`gsettings-desktop-schemas 51.0-2`、`xwayland 2:26.1.0-1`、`feedbackd 0.8.11-1`、`iio-sensor-proxy 3.9-1`（hold）、`gnome-keyring` 系在 | 现态真值 |
| 设备仓只读清单 `rootfs/debian/apt-list.txt` + `daily-baseline.tsv` | `apt-list` **151** 项 → 缺 **0**；`daily-baseline` P0/P1 **52** 项 → 缺 **0**；P2 **9** 项缺（见 §1.2） | 构建/日用叶级基线 |
| Mobian/BengalOS/plain Debian meta 对账（本仓 `reports/phosh-1329-reply-draft-20261203.md` §1 引读；设备仓只读 `reports/mobian-bengalos-desktop-baseline-20261202.md`） | Mobian 自有仓（trixie 60 / forky 73 包）无 phosh/phoc/stevia 包；`mobian-phosh` = `mobian-phosh-base` + `mobian-phosh-extras` + `phosh-full`；`phosh-full → phosh-core → phosh/phoc/stevia`；Debian forky 有 `meta-phosh 57.1` 与 0.59 一套；**G1-37 已裁不装元包** | 判断「哪些是 meta 带来的叶级缺口」 |
| 0.59 依赖闭合（本仓 `reports/phosh059-deps-completion-20261129.md`、`reports/phosh059-stage-20261129.md`） | 0.59 stage 19 件 deb，Depends+NEEDED **283/283** 满足（当时是跨发行版补件口径；新根已是 forky/sid，官方 0.59.0-1 直接满足） | 证明桌面栈运行时依赖面已闭合 |

> 包清单边界：本仓 README 明确「不含设备 gsettings/dconf/服务清单」；本节只引用设备仓只读文件做对照，**不在本仓复制清单**。

### 1.2 缺口清单（按优先级）

> 口径：**P0 = 不补会导致明确功能断链**；**P1 = 日用/官方体验高频缺项**；**P2 = 可选或按用途取舍**。
> 候选源栏：`Debian forky/sid` 指当前根所用归档（本轮不动设备，动作前用 `apt-cache policy` 复核可解析性）；
> `Phosh nightly` 指 `deb.phosh.mobi/nightly`（`forky-nightly`，仅记录已见于 manifest 的包）。

#### P0（能力/构建缺口，无缺包）

| 缺口 | 类型 | 用途 | 候选源 | 验证命令（只读） | 备注 |
|---|---|---|---|---|---|
| `phosh-mobile-settings` 未启用 `-Dgcc-panels=true`（Debian `0.59.0-1` 默认关闭；见设备仓 `reports/t138-pms-gcc-panels-20261217.md`） | 构建/打包选项 | phosh 0.59 `wifi-status-page.ui` 的 `Wi-Fi Settings` 走 `launch-mobile-panel("wifi")`；无 gcc-panels 时 PMS 找不到 wifi 面板，只停在默认页 | 上游 PMS 默认值 / phosh 回退 / 发行版打包三选一（草稿 `reports/t138-upstream-issue-draft-20261217.md`） | `apt-cache show phosh-mobile-settings`；设备上 `update-alternatives --query Phosh-OSK` 与 PMS `--list`（需显示环境，动作前批） | 新根 GTK4 4.24.1 + libadwaita 1.10.0 已满足 PMS 0.59 版本门（≥4.22/≥1.9），本地重建 0.59 可行；详见 §2 |

#### P1（官方 phosh-core / phosh-full / Mobian 叶级缺项）

| 缺口 | 用途 | 候选源 | 验证命令（只读） | 备注 |
|---|---|---|---|---|
| `phosh-mobile-tweaks` | forky `phosh-core 57.1` 的 Depends；提供移动端 gsettings/dconf 默认值（字体/缩放等） | Debian forky/sid（【待核】包名与版本） | `apt-cache policy phosh-mobile-tweaks`；`dpkg-query -W -f='${Package}\t${Version}\t${Status}\n' phosh-mobile-tweaks` | 与 G1-37「不装元包」不冲突：只补叶包；装前核对其内容与现有 dconf 是否冲突 |
| `phosh-tour` | `phosh-core` Recommends；首登引导（`mobi.phosh.PhoshTour-first-login.service`，状态文件 `~/.config/phosh-tour/run-once`） | Debian forky/sid | `apt-cache policy phosh-tour` | 0.59 有 `phosh-tour 0.59.0-1`（`reports/phosh-1329-reply-draft-20261203.md` §2.4） |
| `phosh-plugins` / `phosh-wallpapers` / `sound-theme-phosh` / `plymouth-theme-phosh` | `phosh-full` Recommends；插件示例、壁纸、提示音、开机主题 | Debian forky/sid（前两项）；`sound-theme-phosh`/`plymouth-theme-phosh` 可能在 forky 或 Phosh nightly，【待核】 | `apt-cache policy phosh-plugins phosh-wallpapers sound-theme-phosh plymouth-theme-phosh` | 按视觉/提示音需求取用，不必一次全装 |
| `phosh-session-services` | forky 列表有 `0.3.0-1`；phosh 会话辅助服务（BengalOS `bengalos-phosh` 依赖） | Debian forky/sid | `apt-cache policy phosh-session-services` | 装前核对与 greetd/自管会话是否重叠 |
| `phosh-first-boot` | 首登初始化（BengalOS 依赖 `phosh-first-boot 0.3.0`） | 首见 `deb.phosh.mobi/nightly`（forky-nightly）；Debian 是否有【待核】 | `apt-cache policy phosh-first-boot` | 与 `phosh-tour` 二选一或都观察；先不动 |
| `fonts-noto-ui-core` | Mobian `mobian-phosh-base` Depends；UI 字体补充 | Debian forky/sid（字体包名【待核】） | `apt-cache policy fonts-noto-ui-core`；`fc-list | grep -i noto` | 现机已有 `fonts-noto-core/cjk/emoji/mono` |
| `libcanberra-gtk3-module` | Mobian `mobian-phosh-base` Depends；GTK3 事件音 | Debian forky/sid | `apt-cache policy libcanberra-gtk3-module` | 与 `sound-theme-freedesktop`（在机）配套 |
| `network-manager-applet` | Mobian `mobian-phosh-base` Depends（桌面托盘）；phosh 上未必常用 | Debian forky/sid | `apt-cache policy network-manager-applet` | 平板/桌面两用再评估 |
| `wayland-protocols` | Mobian `mobian-phosh-base` Depends；协议 XML（编译/开发用更多） | Debian forky/sid | `apt-cache policy wayland-protocols` | 运行时非必需；若要在机上编译 wlroots/phoc 相关件则要装 |
| `slurp` | 区域截图（T132 已证 `grim`+`slurp` 路径；现机 `grim` 在、`slurp` 缺） | Debian forky/sid | `dpkg-query -W … slurp`；`apt-cache policy slurp` | 旧根曾装过，新根未带；与截图能力回归相关 |
| `squeekboard 1.43.1-3` 在机但 0.59 默认 OSK 为 stevia | 冗余/双启动者核查项（phosh 0.59 `phosh-core` 单项依赖 `phosh-osk-stevia`，BengalOS 无 squeekboard） | 处理方式：只核查、不轻删（删除属设备写，后续人工批） | `update-alternatives --query Phosh-OSK`（期望唯一候选 = `/usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop`，priority 30 + slave unit）；`ps -eo comm | grep -E 'phosh-osk-(stevia|stub)|squeekboard'` | 本轮未跑设备命令（只允许 `dpkg-query`）；列为回归必核项 |

#### P2（可选/体验项，不自动装）

- `daily-baseline.tsv` P2 缺 9（全部在机缺）：`fonts-noto-cjk-extra`、`pavucontrol`、`seahorse`、`wf-recorder`、
  `gstreamer1.0-plugins-bad`、`zram-tools`、`inxi`、`rsyslog`、`mlocate`。候选源 Debian forky/sid；验证 `apt-cache policy <pkg>`。
- `phosh-full 57.1` / Mobian 口径的可选应用（按 trixie 46.1 参照清单 + forky 57.1 需现查）：
  `avahi-daemon`、`cups-pk-helper`、`gnome-clocks`、`gnome-console`、`lollypop`、`gstreamer1.0-plugins-ugly`、
  `libproxy1-plugin-networkmanager`、`chatty`、`gnome-usage`、`livi`、`phosh-games`。
  其中 `chatty`/`livi` 面向蜂窝短信/通话，本机平板形态按需；`gnome-clocks`/`gnome-console`/`lollypop` 是日用应用。
- `mesa-va-drivers` / `mesa-vdpau-drivers`：Mobian `mobian-phosh-base` Depends；本机 ARM GPU 主要走 freedreno，
  先确认实际视频加速后端再决定（`apt-cache policy` + `vainfo` 若无）。
- Mobian 自有 meta/tweaks（`mobian-base`、`mobian-phosh-base`、`mobian-tweaks-phosh`、`mobian-tweaks-common`）：
  **按 G1-37 裁决不引入**；若将来要「对齐 Mobian」，只评估其叶级内容（dconf/journald/PAM 默认值）而不装 meta。
- `mobile-tweaks-common`（Debian 包，Mobian tweaks 的 Depends）：与 `phosh-mobile-tweaks` 同族，先确认是否被 `phosh-mobile-tweaks` 依赖再补。

### 1.3 本路线动作顺序（后续轮执行，全部需设备窗口/用户批准）

1. 先补「P0 能力」：确认并落 §2 的 gcc-panels 方案（上游 issue/MR 或打包改动），再回归 `Wi-Fi Settings` 入口。
2. 再按 P1 表逐项现查（`apt-cache policy` 在宿主/设备只读；内容比对 `dpkg-deb -c`），**一批不超过 3–5 个包**，装后跑：
   `systemctl --failed`=0、`busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible` 可读、
   `dpkg -V phosh phoc phosh-osk-stevia phosh-mobile-settings` 输出为空（守住本地 divert 件不被覆盖）。
3. 补 P2 只做登记与按需单装；`zram-tools`、`rsyslog` 属系统服务类，装前确认内核/会话门。

---

## 2 phosh mobile panel 能力（pms #26 / !418 与其他面板缺口）

### 2.1 现态（可核对）

- 设备：`phosh-mobile-settings 0.59.0-1`（官方 sid 包）在机；`libgtk-4-1 4.24.1` / `libadwaita-1-0 1.10.0`
  满足 PMS 0.59 的 `gtk4 >= 4.22` / `libadwaita >= 1.9` 版本门（旧「0.59 在 trixie 4.18/1.7 上不可编」的判断
  只对旧 trixie 根成立，见本仓 `reports/pms-0.59-build-20261130.md`；新根已可原生/交叉重建 0.59）。
- **#26 !418**：Draft MR `phosh-mobile-settings!418`（12-20T03:00:57Z 创建，head `67b43419`，CI `1168934` success，
  0 notes）；单提交 `applications-panel: Add Applications panel`，含：
  - 新 `Applications` 面板（应用列表 + 行尾 `>`；行/标题用本地化名称与 comment，不用 desktop id）；
  - 每应用页 `MsApplicationDialog`，经 `MsApplicationSettingsSection` 类型注册表挂载各节；
  - 首节 `MsAdaptiveSection`（`Treat as Adaptive` 开关，写 `mobi.phosh.shell force-adaptive`）；
  - 面板级 `Reset to default`（`g_settings_reset` 整表回默认，偏离默认才显示）；
  - `tests/test-application-sections.c` 5 条契约测试 + 原有 `force-adaptive` 单测；`po/POTFILES.in` 5 条。
- 评审历史：r96 四条（面板泛化 / reset 整体 / 行尾 `>` / portal+notification 结构预留）已落；12-18 Comment（dialog 标题）
  已落；guidog 12-19 note `2971618` 说「desktop file names in dialog titles … once you opened an MR」→ 已由 !418 事实回应。
- **gcc-panels（面板缺口主线）**：T138 在旧环境以 `-Dgcc-panels=true` + g-c-c 50.4 subproject 编出二进制并上机验证：
  `Wi-Fi Settings` 能进 PMS 内嵌 Wi-Fi 面板，侧栏出现 Wi-Fi/Network/Bluetooth/Cellular/Online Accounts + Sound；
  Debian `0.59.0-1` 默认 `gcc-panels=false`，默认套件点同一按钮只会打开没有 Wi-Fi 页的 PMS。

### 2.2 pms 面板缺口清单（按证据分档）

| 档 | 缺口 | 证据 | 性质 |
|---|---|---|---|
| P0 | `gcc-panels` 未启用导致 phosh `Wi-Fi Settings` 死路 | 设备仓 `reports/t138-pms-gcc-panels-20261217.md`、`reports/t138-upstream-issue-draft-20261217.md` | 构建选项/打包与 phosh 回退二选一 |
| P1 | 每应用「Portal 权限」节缺失（只有 `MsAdaptiveSection`） | #26 guido 评审「structure so we can add portal and notification permissions as well」；MR !418 的注册表仅注册 adaptive | 需先定义设置来源（portal 权限存储/DBus API），不可自造 schema key |
| P1 | 每应用「通知权限」节缺失 | 同上；现有 `ms-feedback-panel.c` 只有全局通知分类/唤醒设置，不是 per-app | 需先定义 phosh 通知抑制/屏蔽接口或复用现有机制 |
| P1 | 新根上 PMS 0.59 的自编/本地件与发行版件关系未重定 | 设备为官方 `0.59.0-1`；T138 本地件是旧根产物（`out/t138-pms`） | 需明确后续是走上游合入后发行版包，还是暂以 divert+hold 件回归 |
| P2 | 侧栏/面板覆盖只由 gcc-panels 决定（Sound 等） | T138 实证 g-c-c 面板需要 `gcc-panels=true` 与额外 dev 依赖 | 跟随 P0 方案一起裁 |
| 观察 | `phosh-tour` 首登引导缺（非 pms 面板，但属手机面体验） | 设备缺 `phosh-tour`（§1 P1） | 包级缺口，见 §1 |

### 2.3 下一批功能与验收判据

| # | 功能/动作 | 验收判据（可测） | 人工门/备注 |
|---|---|---|---|
| F1 | **收口 !418（#26）**：等 guido 评审 → 逐条回复/必要时改代码 → 合入 | MR `approved` 或 merged；0 unresolved；CI 全绿；合入后设备以发行版/自编件打开 Applications 面板，C1–C6 复跑（C1 起且无崩溃；C2 列表/子页；C3 开关写 `force-adaptive`；C5 关开关幂等 + Reset 回 `@as []`；C6 `dpkg -V` 空） | 任何回帖/改描述/推送 = 外发人工门（§3.2） |
| F2 | **gcc-panels 三选一落地**：① PMS 默认开启或文档/发布说明；② phosh 在 PMS 无面板时回退 GNOME Settings；③ 发行版打包开启 | 选定方案实现后：点 phosh 的 `Wi-Fi Settings` 必进真实 Wi-Fi 面板（非空页）；侧栏 Connectivity 分组与 Sound 可见；Applications 面板与子页不回归；构建 `-Dgcc-panels=true` 成功且 `strings`/`nm` 命中 `CcWifiPanel`/`CcNetworkPanel`/`ms_cc_panels_add_all`；`dpkg -V` 空 | 先由用户裁三选一落点；随后才允许投递/改包 |
| F3 | **每应用 Portal 权限节**（`MsPortalSection`） | 先定设计（不改 schema、复用 portal 权限接口）；实现后单测 `application-sections` 断言注册表含新节、类型唯一、is-a `AdwPreferencesGroup`；设备上对某 app 开关后 D-Bus/权限存储读回一致，撤回幂等；面板/对话框零改动（仅新子类 + 注册表一行） | 设计未定前**不写代码**；需与 guido 对齐 |
| F4 | **每应用通知权限节**（`MsNotificationSection`） | 同 F3 结构判据；行为判据需先确认 phosh 是否已有 per-app 通知策略接口（现无则先上游提 issue，不自造） | 同上，先定设计 |
| F5 | **新根面板回归基线** | 在设备新根（0.59.0-1，GTK 4.24.1/adw 1.10.0）重跑：pms 启动无 abort；`--list`（或 UI 侧栏）清单与上游 0.59 面板表一致（About/Alerts/Applications/Compositor/Convergence/Features/Feedback/Lang/Lockscreen/OSK/Overview/Sensor/Topbar/Updates/Welcome + 若 gcc-panels 开启则 Connectivity/Sound）；`systemctl --failed`=0；OSK 仍 single starter | 设备只读/写窗后续轮批；本轮未跑 |

---

## 3 上游态与人工门外发项（本轮零外发）

> 状态基线：设备仓只读 `reports/maintainer-mail-userland-20261220.md`（12-20T04:22Z 现查）与
> `reports/phosh-mobian-return-prep-20261219.md`；本仓 `reports/` 与 `patches-userland/` 为本地备料真源。
> **本轮不得发帖/评论/push**；下列「下一步」均为排线，不执行。

### 3.1 逐对象状态与下一步

| 对象 | 现态（含可核读数） | 下一步（不分先后，按优先级） | 阻塞/等待 |
|---|---|---|---|
| **phosh!2005**（monitor power-save） | `approved=true`（guidog，12-19T17:47:23Z）；`detailed_merge_status=need_rebase`，`merge_status=can_be_merged`、无冲突、0 unresolved；main 已前进 5 提交至 `54706408`（12-19T18:32Z）；改动仅 `src/monitor/monitor.c` | **P0 解锁项**：以现 main `54706408` 为基 rebase，不改内容，重推同分支并复核 pipeline；备料=`patches-userland/phosh-2005-review-20261201/`（含 0001 fixup 与回帖论证） | guidog 已批，只等 rebase；**外发（push）需人工放行** |
| **pms #26 / !418**（applications 面板） | #26 guidog 12-19 note `2971618` 要开了 MR 再看；!418 Draft 12-20 创建，head `67b43419`，CI `1168934` success，0 notes，无冲突 | 可选：在 #26 留**一句**指向 !418 的链接（不刷屏）；跟进 guido 评审并逐条回复；不改代码直到有评审意见 | 等评审；所有评论/推送人工门 |
| **pms gcc-panels**（T138 草稿） | 草稿 `reports/t138-upstream-issue-draft-20261217.md`（三落点候选），**未发** | 先由用户裁落点（PMS 默认 / phosh 回退 / 发行版打包）；裁后按 §2 F2 实现/投递 | 待用户裁；外发人工门 |
| **stevia!350**（分栏键盘，Draft，引 #72） | head `d9e43aa6`（3 commits）；CI `1165969` success；**16 unresolved**；guido 12-16 口径：三变体 + 「wide 自动 / split 选项」偏好；更早要求「先 pin down full design」；当前分支仍含除非已改的 `PosOskSplitWidget` + NULL-symbol fix；本地设备件 D5/D6 PASS（`reports/stevia-d5d6-device-r117-20261216.md`）与 MR 分支无关联 | 1) 先只答设计：按 guido 要的六问给「普通宽布局 + spring/spacer」「是否保留派生类」「自动 vs 显式布局菜单」「只维护 `us-split.json` opt-in」「不新增 GSettings」；2) 设计对齐后才重写分支：删 NULL-symbol fix（归 !351）、按 !351 的 key 对象格式、撤/保留派生类按设计；3) 重写 MR 描述（旧描述仍是派生类旧形态） | 等 guido 设计确认；**评论/描述/推送人工门**；不可在未对齐前改代码烧工时 |
| **stevia!351**（guidog 的，非我方） | `layouts: Add all keys to the layout`，未合入；我们的 `us-split.json` 参照其 key 对象格式 | 只读跟踪其合入；若先合入，按新 main 重写 !350 时同步 | 只读 |
| **stevia #127 / !344** | #127 关闭时 guidog 说可另发 cleanup MR；!344 closed；我方 12-03 承诺 1-commit cleanup MR **未发** | 低优先（P2）：等 !350 收口后发 1-commit cleanup MR，或并入下一批 | 外发人工门 |
| **phoc!829**（edge-swipe 手势，Draft）+ **phoc#437** | !829 head `c2d2bf38`（11-28 后未 push），guidog 12-15 6 条 inline 仍 unresolved；我方已承诺按 12-15 回帖改：通用全边缘、阈值属性化、只识别+发信号（无消费者手势本体）、类文档/命名、描述改 gesture-only ≤900 字符；#437（导航协议 issue）0 回复 | 本地按已承诺口径改代码/描述备料（不动线上）；**不 ping**；等 `wayland-protocols #343` / #437 协议层结论再决定 un-draft/推送时机 | 协议层结论 + 外发人工门 |
| **phoc#438 + phoc!838**（rotation layout-transaction prep） | #438 已回 note `2968796`；!838 Draft 已开，CI 唯一阻塞 = `build-gtkdoc`：`phoc_output_get_layout_transaction` 缺 `(transfer none)` 注释；修复草稿未应用未 push；旋转过渡补丁序列 4 枚在 `patches-userland/phoc-upstream-draft-20261216/`（对 main `51808950fc` 可 apply、aarch64 构建 PASS），`phoc-anim-strategy-r122-20261217/` 另有 0006 策略补丁 | 1) 本地应用/验证 `(transfer none)` 修法并跑 gtkdoc 门（不改线上）；2) 等 #438 维护者回帖确认落点/形态后再推送；3) 动画序列不单独开 MR，作为 #438 后续；`!838` 属 prep 拆件 | 等 guidog 回帖；推送人工门 |
| **wayland-protocols #343**（导航 intent） | opened，20 notes；agx 对 12-04 两问仍无表态；Quackdoc 12-18 社区支持（非维护者）；Draft MR 备料包已就绪：`patches/upstream/wayland-navigation-intent-20261129/draft-20261219/`（9 文件；XML `--strict` 五模式 10/10 rc=0；Path A `experimental/xx-` 建议；MR 描述 1165 字符/24 行）；#343 描述修正段 4 处已备 | **等用户批准**后：发 Draft MR（Path A `xx-navigation-intent-v1`）+ 回 #343 描述修正；未批前不动；不因社区支持而单独回帖 | C5 用户批 + 外发人工门 |
| **phosh!1563**（GTK4 移植，作者非我方） | guidog 12-17 方向性负评；已按「停线/关账」处置（本仓 `reports/phosh-gtk4-1563-rebase-20261217.md` 为历史备料）；12-18 只是改描述，无新回复 | 维持关账：不追评、不追加投入；背景观察 = gtk!10010（GdkCustomSurface）+ phosh#65 | 无动作 |
| **phosh!2018 + #1165**（rotation-suggest） | opened，静默 12 天；!2018 sha `aed8d787`；不 ping（guidog 12-17 已警告勿刷屏） | 可选：仅做本地描述压缩（内容修，非外发）；不新增评论 | 低优先 |
| **phoc#436 / !830**（T114 OSK tap 激活） | issue/MR 已关（12-10/11）；本地成品 `patches-userland/phoc-t114-tap-r72/` 与报告 `reports/phoc-t114-publish-r73-20261210.md` 留档 | 关账；若将来 tap 语义再议，从 #409/#430 重新起 | 无动作 |
| **phoc-ime-popup（T28 上游件）** | 本地 3 枚补丁 `patches-userland/phoc-ime-popup-20261129/`（`zwp_input_popup_surface_v2` 最小实现，apply/构建/测试 PASS），**未投递**；对应 phoc#77 7 年 0 notes | 列 P2 备料：若维护者或 IME 线需要 popup 可视层，再决定是否投 phoc；投前重核 main 变化 | 等需求/人工门 |
| **phone/other**（gmobile!131 已 merged、phosh#1329 已回、pms#143 closed） | 已收口 | 零动作 | — |

### 3.2 人工门外发清单（按急迫度；本轮全部不执行）

1. **phosh!2005 rebase + force-push**（不改内容，基 `54706408`）——用户放行后做，预计可立即被合入。
2. **pms #26 一句链接 / !418 评审回复**（可选，等评审后）——用户放行后做。
3. **T138 gcc-panels 落点裁定**（三选一）→ 之后才写 issue/MR/打包变更。
4. **stevia!350 设计回复 + 描述重写 +（设计确认后的）分支重写推送**。
5. **phoc!838 `(transfer none)` 修复推送** 与 **phoc!829 按承诺改写推送**（各自等维护者/协议结论）。
6. **wayland-protocols #343 Draft MR（Path A）+ #343 描述修正**——等用户批。
7. **stevia #127 1-commit cleanup MR**——等 !350 收口后。
8. 以上任何一项都需按远端项目规则复核（`Signed-off-by`、`Assisted-by`、描述长度硬线、逐条回复、查重）。

---

## 4 OSK 上游面（stevia/phoc）与 armlinux-ime 的分工清单

> 原则：**组件源码/上游 MR = `armlinux-phosh`；中文输入法栈与用户可见输入行为/判据 = `armlinux-ime`；设备服务与配置 = 设备仓（本仓与 IME 仓均不写）。**
> 两仓都涉及 stevia/phoc 字样，但「谁拥有什么」按下表切分，避免重复补丁/重复报告。

### 4.1 归属矩阵

| 面 | 归属仓 | 具体内容（本仓/对仓可指回证据） | 不该落在哪 |
|---|---|---|---|
| stevia 组件补丁与上游 MR | **armlinux-phosh** | 分栏键盘 `stevia!350` / `us-split.json` / `PosOskSplitWidget` 或 spring 方案；keypad/backspace/menu/!344→#127 cleanup；本地 0.59 rebase 栈 `patches-userland/stevia-059-rebase-20261202/`（含 terminal 方向键、keypad 菜单、退格语义、pipe completer 名、zh_CN po、ime-activate-on-press） | armlinux-ime 不再维护 0.59 组件补丁；旧 `zh-ime-rime-20261123/` 的 0.46 osk-stub 补丁仅作历史 |
| stevia 中文/输入法行为判据 | **armlinux-ime** | fcitx5/Rime 栈、候选/组词/上屏、focusd/toggle、拼音/Rime completer、`scripts/ime-single-stack.sh`、`scripts/osk-flows.sh`、`tools/ime-text-input-capture.sh`、T116/T117 类验收口径（中文候选无空格、词补全门控）、T49 数字键盘回不去/回程流 | armlinux-phosh 不重复维护 fcitx/Rime 配置与候选用例 |
| phoc 输入法/OSK 协议面 | **armlinux-phosh** | input-method relay（activate / 版本门 / 语义）、`phoc-ime-popup-20261129`（`zwp_input_popup_surface_v2`）、tap-to-activate（T114/已关 !830）、外接键盘 `zphoc_device_state_v1` KEYBOARD 位、`gesture-touch-swipe` 与其他合成器手势、layer-shell 事务/旋转 | armlinux-ime 只做端到端行为探针与规格建议，不维护 phoc 源码补丁 |
| phosh 侧 OSK UI/交互 | **armlinux-phosh** | docked OSK（已 withdrawn）、OSK swipe/指针手势、Alt+Tab/MRU（T115）、appmenu/settings 交互；上游 `phosh!2005` 等 phosh 组件 MR | IME 仓不维护 phosh 组件补丁 |
| 输入法协议/导航意图上游面 | **armlinux-phosh** 主责 `wayland-protocols #343`（含 Draft MR 包）；armlinux-ime 提供输入/触屏场景证据 | `patches-userland/wayland-protocols-nav-20261203/`、`patches/upstream/wayland-navigation-intent-20261129/`（设备仓只读侧） | 不另起第二份协议草案 |
| 设备侧 IME 配置/服务/dconf | **设备仓（两者都不写）** | fcitx5 user unit、`/etc/environment.d`、`~/.config/fcitx5`、gsettings/dconf、IME focusd 设备件 | 两仓均不落设备配置 |

### 4.2 跨仓接口与待办（排线）

1. **armlinux-ime → armlinux-phosh 的变更请求**：凡需要改 stevia/phoc 组件代码的（例如中文候选/退格/激活/弹窗定位/分栏布局），
   由 IME 仓给「现象 + 探针 + 期望行为」，在 armlinux-phosh 落补丁/上游 MR；例：
   - 中文候选空格/词补全门控（T116/T117）→ 已在 stevia 本地栈；上游化时归 armlinux-phosh；
   - 退格语义（IM delete-surrounding vs 真键事件，旧 `layout/0006`→`0007`）→ stevia 补丁归 armlinux-phosh；行为验收归 armlinux-ime；
   - 点击输入区再唤起（`ime-activate-on-press` + phoc T98）→ stevia/phoc 补丁归 armlinux-phosh；验收探针在 IME 仓。
2. **armlinux-phosh → armlinux-ime 的验收请求**：凡 stevia 上游 MR 改了布局/键位/输入行为（尤其 !350 分栏、!351 key 对象、
   keypad/退格），合入前用 armlinux-ime 的探针/流程跑一遍中文/英文输入回归（候选条、空格、退格、布局菜单、竖横屏）。
3. **输入法组件补丁代际**：设备已是 0.59（`phosh-osk-stevia 0.59.0-1`），armlinux-ime 的 `zh-ime-rime-20261123/`（0.46 `osk-stub`）
   **不得直接用于 0.59 设备**；0.59 基线补丁在 armlinux-phosh 的 `stevia-059-rebase-20261202/`。IME 仓若要重启 0.59 中文栈，
   以读引用 armlinux-phosh 的补丁目录，避免分叉。
4. **构建脚本边界**：`build-phoc*` 归 armlinux-phosh（armlinux-ime README 已自述不含）；IME 仓保留自己的 IME 构建/候选脚本。
5. **报告索引**：跨仓引用时给报告文件名 + 关键数字，不互相复制整篇；`armlinux-phosh` 报 phosh/phoc/stevia 上游与设备回归，
   `armlinux-ime` 报中文输入法行为与候选栈。

### 4.3 OSK 上游面验收判据（与 §2 F1/F5 互补）

- 组件级：补丁对上游 main `git apply --check` rc=0；交叉编译 0 warning（stevia CI `--werror` 口径）；
  `meson test` 全绿/新增契约测试通过；CI 的 `sanity`/`check-po`/`test-layouts` 不红（stevia），phoc 侧 `check-format` 新 diff 必须干净。
- 设备级（后续设备窗）：`busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible` 可读写；
  OSK 单进程/单启动者；布局菜单/分栏/键位/退格回归（用 armlinux-ime 探针）；`dpkg -V` 空。

---

## 5 本轮收尾读数与边界

- **设备只读查询**：`timeout 20 ssh -o BatchMode=yes root@192.168.7.1 'dpkg-query -W …'` → 1082 行，仅跑 `dpkg-query`；
  未安装/删除/重启/写设备。
- **红线门**：写入并提交本报告前 `python3 tools/redline-check.py` → `REDLINE OK: 188 files / 845 hits <= frozen baseline (188 allowlisted paths)`，**rc=0**；
  本报告落盘并提交后复跑同命令，结果同（本报告 0 命中，不新增 allowlist）。
- **本仓写入**：仅新增本报告；本轮无源码/补丁/脚本变更；未写设备仓；未 push；未外发。
- **证据指针（本仓）**：`reports/pms-26-review-r96-20261213.md`、`reports/pms-0.59-build-20261130.md`、
  `reports/stevia-mr350-guido-timeline-20261216.md`、`reports/stevia-mr350-r111-20261215.md`、
  `reports/stevia-d5d6-device-r117-20261216.md`、`reports/phoc-t114-publish-r73-20261210.md`、
  `reports/phoc-touch-swipe-20261213.md`、`reports/phoc-rotation-transition-r113-20261215.md`、
  `reports/wayland-protocols-issue-20261129.md`、`reports/phosh-gtk4-1563-rebase-20261217.md`、
  `reports/phosh059-deps-completion-20261129.md`、`patches-userland/` 对应目录。
- **证据指针（只读设备仓）**：`reports/maintainer-mail-userland-20261220.md`、`reports/progress-consolidated-20261220.md`、
  `reports/phosh-mobian-return-prep-20261219.md`、`reports/pms-26-mr-20261220.md`、
  `reports/t138-pms-gcc-panels-20261217.md`、`reports/t138-upstream-issue-draft-20261217.md`、
  `reports/wayland-343-draft-mr-prep-20261219.md`、`reports/mobian-bengalos-desktop-baseline-20261202.md`、
  `rootfs/debian/{apt-list.txt,daily-baseline.tsv}`（只读基线）。
