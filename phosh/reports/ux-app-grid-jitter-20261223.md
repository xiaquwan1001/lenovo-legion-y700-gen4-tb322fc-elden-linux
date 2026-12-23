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
- [ ] 上机对照：候选补丁在设备 phosh 0.59.0-1+b1 上跑 A/B（首滑帧时序/观感），确认是否同源。

## 3 结论状态

**未解 / 未证实**（仅现象登记 + PC 主机侧候选根因定位；尚无设备上机对照，无修复）。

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
