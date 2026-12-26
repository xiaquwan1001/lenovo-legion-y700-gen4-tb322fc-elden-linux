# 桌面 App 图标网格滑动起始阶段抽搐/上下抖动（用户现场描述，2026-12-23）

> 性质：**设备侧用户口述现象的如实登记**（平板 `elden` 上无本地代码仓，未取日志、未复现确认、未归因）。
> 本文只做待办落账，供第二天 PC 主机拉取后接手复现与定位。不含上游结论、不构成 issue 草稿。

## 0 现象（用户原话要点）

- phosh 桌面（App 图标网格）**刚开始滑动一下**、上下翻动浏览图标时，桌面会**不停地抽搐、上下抖动**。
- 持续一会儿后**后续会好一点**（即抖动集中在滑动刚开始 / 交互初期，随后缓解）。
- 触发条件与精确边界（是否仅首帧、是否与惯性滚动/回弹相关、是否仅上滑还是上下都抖）**未确认**。

## 1 记录时的环境

- 设备：Lenovo Legion Y700 四代（TB322FC / elden），**Linux 槽 / phosh 桌面**。
- 网络：仅 USTC 校园网可用（直连 `git.ustc.edu.cn` SSH 可用；宿主代理 `192.168.7.9:7890` 不在线）。
- 记录终端：设备自身（无代码仓，故只能口述落盘 + 推送远端）。

## 2 未确认 / 待办（PC 主机接手）

- [ ] 复现：桌面 App 网格轻滑起始阶段是否稳定出现上下抖动；记录最小操作序列。
- [ ] 定位面（只列候选，均**未验证**）：phoc 触摸/滑动手势与动画曲线、phosh overview 图标网格布局/滚动（上下偏移与重排）、gmobile 面板/扩展、stevia/greetd 无关但先排除；以及帧时序（掉帧/双缓冲/合成器 vs 客户端）。
- [ ] 取证：开启 phoc 日志 + 录屏/逐帧时间戳（首滑 0–1 s 区间帧间隔），区分「布局抖动」与「渲染/时钟抖动」。
- [x] 判定是否已在 `armlinux-phosh` 侧或上游有对应条目（2026-12-23 PC 主机侧查重，见 §4）。
- [x] 上机对照：候选补丁在设备 phosh 0.59.0-1+b1 上跑 A/B（首滑帧时序/观感），确认是否同源（2026-12-23，见 §5；组合包客观收敛，单枚退化/因果待隔离）。

## 3 结论状态

**部分证实 / 未定因**：设备上 0.59.0 叠加 `!2007`（去 overshoot CSS）+ `#607/!2022`（图标 idle 预加载）的组合包，首滑/惯性段 DRM vblank 卡顿收敛（max gap 90.9–97 ms → 30.3 ms，gaps>25 ms 3–4 → 1，两轮一致）；**单枚补丁贡献未隔离，人眼观感未复核，不写「已修复」**。

## 4 PC 主机侧调查（2026-12-23）

### 4.1 设备现态（只读，ssh root@192.168.7.1）

- `dpkg -l phosh phoc` ⇒ `phosh 0.59.0-1+b1`、`phoc 0.59.0-1`（均为 Debian sid 包）；`/usr/libexec/phosh` mtime `2026-11-15 19:39`（对应 v0.59.0 发布当晚）。
- `ldd /usr/libexec/phosh` ⇒ 链接 `libgtk-3` + `libhandy-1`（GTK3 栈，不是 GTK4 移植）；`/proc/1744/maps` 只含 `libpixman`/`cairo`/`libgtk-3`，**无 `libEGL`/`libGLES`** ⇒ phosh 客户端走 CPU 软件光栅化（pixman/cairo）。
- `strings /usr/libexec/phosh | grep -c phosh-btn-preloaded-icon` ⇒ `0` ⇒ 未带下述 c7d8f097 预加载队列。
- 显示：`1904x3040 @ 165 Hz`、scale 3；phosh 里 App 网格是 `GtkScrolledWindow` + `GtkFlowBox`（`src/ui/app-grid.ui`）。

### 4.2 上游查重：两枚 v0.59.0 之后的候选修复（均未进设备包）

1. **phosh#607 / MR !2022 — `c7d8f097`（2026-12-22 合入 main）**
   - 标题：`app-grid-button: Don't load button icons sync`；issue #607 原文：*Scrolling through the app list the first time ... is very choppy. Subsequent scrolls are however much smoother.*
   - 机制：首滑时 `PhoshAppGridButton` 同步加载图标，改为 idle 队列预加载并挂到 app-info 生命周期。
   - 与本现象最贴合：**抖动集中在刚开始滑动、随后缓解**；设备 phosh 0.59.0-1+b1（11-15 构建）不含此提交。
2. **phosh MR !2007 — `0c31539a`（2026-11-15 提交，2026-12-09 合入 main）**
   - 标题：`app-grid: Removing the overshoot for improving performance`；MR 里直接写 *focus on scrollbar or "Show All apps" button, you can see the jittering*，并给出 CPU 光栅化设备上 app 网格 ~20→~45 fps、p95 帧 83.5ms→改善的读数。
   - 机制：删掉 GTK3 `scrolledwindow overshoot` 的两层 radial CSS 渐变；app 列表短、底边常可见 ⇒ 滚动时 overshoot 一直在算，CPU 光栅化开销大。设备同样是 CPU 光栅化、且包构建早于该提交。

### 4.3 待验证（不先下结论）

- 两枚候选都只是**上游已合入、设备包未包含**；尚未在 elden 上做 A/B 帧时序/录屏对照，不能断言二者之一即根因。
- 下一步：按 `phosh/scripts/build-phosh-*` 构建带/不带候选补丁的 0.59 栈，用 `ux-capture` / DRM vblank 计数复测首滑 0–1 s 帧间隔与观感；若能复现且补丁收敛，再走 `armlinux-phosh` 侧回移植/上游状态同步。

## 5 设备 A/B 实测（2026-12-23）

### 5.1 对照件与设备恢复

- 源树：`/tmp/phosh-0.59.0`（0.59.0 tarball）+ 两枚上游补丁（留档 `phosh/ux/app-grid-jitter/patches/ux-app-grid-jitter-20261223/`：`0001-app-grid-removing-overshoot.patch`=0c31539a / `0002-app-grid-button-no-sync-icon-load.patch`=c7d8f097）。
- 构建：`sudo -n /usr/local/sbin/elden-chroot-build /tmp/phosh-059-fix --name phosh-059-fix --subprojects-from /opt/elden/arm64-sid/build-phosh-src0580/phosh -- -Dman=false -Dtests=false -Dgtk_doc=false -Dintrospection=false -Dvapi=false -Dbindings-lib=false -Dphoc_tests=disabled`（`RESULT: PASS`，全 718 目标；测试补丁 hunk 不进构建）。
- 判据：`strings` 组合件含 `phosh-btn-preloaded-icon` 计数 1，设备原 0.59.0-1+b1 为 0。产物 `device/out/phosh-059-jitter-ab/phosh-0.59.0-bothfixes`（sha256 `fd6806bd…0cf3c2`）；基线原件 `phosh_0.59.0-1+b1` 的 `/usr/libexec/phosh` sha256 `8f6dc44b…b6a69e`。
- **设备已恢复发行版原件**：实验后 `sha256sum /usr/libexec/phosh = 8f6dc44b…b6a69e`，`dpkg-divert --list` 无 phosh、`apt-mark showhold` 无 phosh。

### 5.2 方法

- 设备 `phoc 0.59.0` + DSI-1 `1904x3040@165Hz` Transform 270 Scale 3.2；tracefs 开 `drm/drm_vblank_event`，每轮重启 greetd 后上滑解锁 → Super 进 overview app grid → 注入**同一条首滑** `uinput-touch swipe 304 1600 1104 1600 15`（= 逻辑 500,500→500,250，300 ms），窗口约 1.3 s 覆盖滑动+惯性，解析 vblank 事件时间戳间隔（165 Hz 基准 6.06 ms）。
- 原始 trace 与逐项读数落盘 `phosh/reports/artifacts/ux-app-grid-jitter-20261223/`（README.md + trace-*.txt）。

### 5.3 读数（首滑 0–1 s 及惯性段）

| 轮次 | 二进制 | events | median ms | max gap ms | gaps>25 ms |
|---|---|---:|---:|---:|---|
| 基线#0（原会话首滑） | 0.59.0-1+b1 | 161 | 6.1 | 97.0 | 4（42.4/66.7/97.0/36.4） |
| 基线#1（重启后） | 0.59.0-1+b1 | 178 | 6.1 | 406.1* | 4（303.0/60.6/72.7/406.1*） |
| 基线#2（重启后干净读数） | 0.59.0-1+b1 | 180 | 6.1 | 90.9 | 3（30.3/30.3/90.9） |
| 组合补丁#1 | 0.59.0+both | 198 | 6.1 | 30.3 | 1（30.3） |
| 组合补丁#2 | 0.59.0+both | 191 | 6.1 | 30.3 | 1（30.3） |

\* 基线#1 的 303/406 ms 间隙含 uinput 建设备等待和惯性结束后尾事件，不计作纯动画段；两轮基线首滑内均有 60–97 ms 级卡顿，两轮组合补丁均只剩一次 30.3 ms 间隔，median 保持 165 Hz 基准。截图核对每轮滑动后 app 网格行确实变化（非注入空转）。

### 5.4 结论与边界

- **客观帧时序收敛**：组合补丁把首滑/惯性段 max gap 从基线 90.9–97.0 ms 压到 30.3 ms（两轮可复现），gaps>25 ms 从 3–4 次降到 1 次；与 !2007 去 overshoot 降 CPU + #607 图标 idle 预加载机制一致。
- **未证实**：未单独构建 !2007-only / #607-only 做贡献隔离；未做 CPU 时间剖析；无人眼观感复核（录屏帧序列/自动时序已收敛，但观感需用户上机确认）。
- 因此状态保持「未定因/未写已修复」；若要合入 `armlinux-phosh`，下一步先隔离两枚补丁（至少 CSS-only 对 !2007）再回移植。
