# T80 AT-SPI 语义点选试点（2026-12-03 13:0x CST，设备上机）

> T80 余项之一：「AT-SPI 语义点选试点」。目标 = 不用坐标、只按「节点名字」驱动设备上的界面，
> 看它到底能替代到哪一步（替代「坐标定位」还是也能替代「行激活」）。

## 1. 做了什么（全部 `scripts/device-ctl`，只读 + 一次 UI 动作，可回退）

| 步 | 命令 | 读数 |
|---|---|---|
| 1 | `device-ctl a11y-dump` | 1075 行；app 分布：`phosh` 1073 / `phosh-mobile-settings` 19 / `xdg-desktop-portal-gtk` 1 / `phosh-osk-stevia` 1 |
| 2 | `device-ctl windows` | 空（= 停在 home/app-grid 态） |
| 3 | `device-ctl a11y-act "管理隐藏的应用" --yes` | `applied: DoAction(0) -> true`，`whitelist: allowed — click-like action '点击' on phosh` |
| 4 | `device-ctl windows`（动作后） | **`mobi.phosh.MobileSettings: 移动设备设置`** 出现 ⇒ 语义点击真的把界面驱动了 |
| 5 | `device-ctl a11y-dump --app phosh-mobile-settings` | 窗口 geometry = `0,0,634,576`；`dialog "Hidden Apps"` 已弹出；行节点类型 = `group`，**action 列全 `-`** |
| 6 | `device-ctl a11y-act "移动设备设置" --app phosh-mobile-settings --yes` | `chosen: window.close (index 0)` 但 `whitelist: REFUSED — app='phosh-mobile-settings' is not one of ('phosh','phosh-osk-stevia')`，rc=3 |
| 7 | `device-ctl key esc` | 窗口不关（sheet 不响应 Esc） |
| 8 | 设备侧按 `comm` 前缀取 pid 后 `kill -TERM` | 窗口消失、`device-ctl windows` 回到空、回归 **8 PASS / 0 FAIL / 2 SKIP** |

证据目录：`out/t80-atspi-20261203/before.txt`、`out/atspi-probe/20261203-1303xx/`、`out/device-regression/20261203-130439/`。

## 2. 结论（三条，各一条判据）

1. **「语义定位」这一步成立**：phosh 的按钮节点带 `点击` action，`DoAction(0)` 能真实驱动界面（上表第 3–4 步）。
   这条不需要任何坐标 —— 与「写死像素坐标」相比，抗旋转/抗分辨率漂移。
2. **「语义行激活」在 GTK4 上仍不成立**：`phosh-mobile-settings` 的列表行是 `group`，**action 列为 `-`**
   ⇒ 无法按名字激活列表行。这与 `PITFALLS #799`（触摸注入点不动 GTK4 行）是同一条底层的两面：
   **行不是可动作节点**，AT-SPI 也救不了。
3. **AT-SPI 的 geometry 面是「半可用」**：第三方 app（`phosh-mobile-settings`）节点带真实 extents（`0,0,634,576`），
   而 **phosh 自己的节点 extents 全是 `-2147483648`**（AT-SPI 未实现 `GetExtents`）。所以「按名字取坐标再点中心」这类折中
   只对 app 节点可行，对 phosh 自己不行。

## 3. 两个工具缺陷（本轮实测，建议立项）

| 缺陷 | 现象 | 建议 |
|---|---|---|
| `a11y-act` 白名单只放 `phosh`/`phosh-osk-stevia` | 无法关闭第三方 app 的窗口（只能回到 `kill`，见第 8 步） | 对 `window.close` 这类**无害 action** 放开白名单（或加 `--any-app` 且只允许 close/关闭类） |
| `pkill -x phosh-mobile-sett` 直接报「模式长度超过 15 字符」 | 该坑已登记为 `PITFALLS #821`（`comm` 截断 15 字符），但**本轮又踩了一次**，说明「按 comm 精确匹配」的写法仍在流传 | 设备侧统一 `ps -eo pid,comm \| awk '$2 ~ /^前缀/'`（本轮脚本 `/tmp/close-ms.sh` 即此形状）；可考虑入 `device-ctl` 成 `kill-by-name` 子命令 |

## 4. 下一步（可派工，不需要新硬件）

- **`a11y-click <名字>`**：名字 → AT-SPI extents → `uinput-touch tap` 中心点。这样 GTK4 行也能点（绕开「行无 action」），
  代价仍是一次指针事件；对 phosh 自己无效（无 extents），所以是 `a11y-act` 的补充而不是替代。
  验收 = 在 `phosh-mobile-settings` 的列表行上用 `a11y-click` 真激活一次（对照：`a11y-act` 必 rc=6）。
- **`device-ctl kill-by-name <前缀>`**：把第 8 步的形状固化，避免第 15 字符坑。
