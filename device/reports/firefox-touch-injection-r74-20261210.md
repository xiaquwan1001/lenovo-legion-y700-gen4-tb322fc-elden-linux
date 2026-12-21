# Firefox「触摸完全无响应」查清：是本脚本坐标映射漏了镜像，不是 Firefox 的问题（r74，2026-12-10）

> 任务书 = 第七十四轮交接 §2。性质：**零外发**、未改设备软件包、未动 phoc/phosh 件（现役 phoc `345d1e64` / phosh `aadd2167` 未变）。
> 原始证据全部落 `out/ff-touch-r74/`（截图 6 张、`wl_touch-events.log`、`firefox-WAYLAND_DEBUG.log.gz`、探针页 `r74-touch.html`）。

## 0. 一句话

**Firefox 正常接收并处理 `wl_touch`**：注入 tap 在内容区产生 DOM `touchstart/pointerdown/mousedown/click`（计数各 +1、`ptype=touch`）、
触摸拖拽能滚动页面、tap 地址栏能把地址栏聚焦并弹出 OSK（`sm.puri.OSK0 Visible` false→true）。
第七十三轮「Firefox 对注入触摸完全无反应」= **`scripts/osk-retrigger-probe.sh` 的 `lg2ph()` 漏了 Transform 270 的 x 轴镜像**（类别 ⑤ 本脚本问题），
与 Firefox/Wayland/phoc 都无关；上一轮给出的「#436 三家结论」不受影响（理由见 §4）。

## 1. 决定性取证：Firefox 到底有没有收到 wl_touch？

```sh
# 设备侧（会话用户）
pkill -x firefox-bin
nohup env WAYLAND_DEBUG=1 firefox --no-remote file:///tmp/r74-touch.html > /tmp/ff-wd2.log 2>&1 &
# 注入（native 坐标见 §2）
. /tmp/oskr73-drv.sh; osk_tap 960 1500
grep -E 'get_touch|wl_touch' /tmp/ff-wd2.log
```

读数（原文 `out/ff-touch-r74/wl_touch-events.log`）：

```
[11:39:24.870187] {Default Queue}  -> wl_seat#25.get_touch(new id wl_touch#35)
[11:39:24.898533] {Default Queue}  -> wl_seat#52.get_touch(new id wl_touch#58)
[11:39:39.752768] {Default Queue} wl_touch#58.down(141, 13401081, wl_surface#72, 0, 499.83593750, 282.33593750)
[11:39:39.752787] {Default Queue} wl_touch#35.down(141, 13401081, wl_surface#72, 0, 499.83593750, 282.33593750)
[11:39:39.752819] {Default Queue} wl_touch#58.up(142, 13401081, 0)
```

⇒ **phoc 确实把 `wl_touch.down/up/frame` 发给了 Firefox 的 `wl_surface#72`**（Firefox 自己 `get_touch` 绑定了两个 seat 对象，
这是 GTK/GDK 侧绑定，客户端侧无缺失）。这一条直接回答任务书的验收问题：「phoc 有没有把 wl_touch 发给 firefox」= **有**。

## 2. Firefox 收到之后有没有用作输入？有，三条独立证据

探针页 `scripts/touch-probe.html`（= `out/ff-touch-r74/r74-touch.html`，页面自己把事件计数与最近一次事件的 client 坐标画在屏上）：

| 动作（注入 native 坐标） | 屏幕读数（截图） | 结果 |
|---|---|---|
| 什么都不做 | `t0.png`：`pointerdown=0 touchstart=0 mousedown=0 click=0 touchend=0` | 基线 |
| tap `(960,1500)` | `t1.png`：`1/1/1/1/1`，`last: click client(449,245) ptype=touch` | **收到并合成鼠标事件/click** |
| tap `(1067,330)`（瞄准 NAV-LINK） | `t3.png`：`last: click client(59,210) ptype=touch` | 落在链接上（页内链接未跳转的原因未查，非触摸问题） |
| 拖拽 `(554,900)→(1454,900)` | `t5.png`：内容滚动了 11 行 | **触摸拖拽 = 滚动，工作** |
| tap `(1769,1500)`（瞄准地址栏） | `04-ff-addressbar-tap2.png`：地址栏聚焦、历史下拉打开、OSK 弹出 | `Visible` false→**true** |

反例（阴性对照，同一会话）：tap 落在 `nat_x≈1814`（逻辑 y≈30）时 **Firefox 日志里一个 wl_touch 都没有**
——因为那是 phosh 顶栏（状态栏）的表面，phoc 把触摸投给了顶栏而不是浏览器。这条同时说明「没收到事件」只会在
「点到了别的客户端」时出现，而 Firefox 自己那次是有事件的。

## 3. 真因：`lg2ph()` 漏了 x 轴镜像（PITFALLS #895）

`wlr-randr`：`1904x3040 px`、`Transform: 270`、`Scale: 3` ⇒ 缓冲 `3040x1902`，逻辑 `1013x634`。

实测三点（页内 client 坐标 + `wl_touch` surface-local 坐标双向核对）：

| 注入 native | 实际落到屏幕（逻辑） |
|---|---|
| `(960,1500)` | `(500,315)` |
| `(1544,2400)` | `(800,120)` |
| `(1067,330)` | `(110,279)` |

⇒ 正确映射（Transform 270）：

```
lx = nat_y / scale
ly = (NAT_W - nat_x) / scale          # NAT_W = 1904
```

而旧代码是 `nat = (ly·scale, lx·scale)`，**少了 `NAT_W -`**：

| 想点屏幕的… | 旧映射去哪 |
|---|---|
| 顶部 y=30（地址栏/汉堡菜单） | `nat_x=90` ⇒ 实际落在 `ly=(1904-90)/3=605`（屏底手势区） |
| 底部 y=600 | `nat_x=1800` ⇒ 实际落在 `ly=35`（顶栏） |

**整整上下颠倒**。这解释了第七十三轮的全部观测：
① 「tap 地址栏/汉堡菜单无反应」——点到了屏底手势区；
② 「tap 内容区无反应」——Firefox 当时停在**会话恢复失败页**，中部是死文字区（无按钮）；
③ 「拖拽无反应/方向」——拖拽方向被镜像成反向，恢复页又不可滚动；
④ 三次 `grim` sha 相同 —— 上面三件事都没落到任何可交互元素。
而「编辑器/yelp 能收」是因为它们都用了**屏幕中部**坐标，镜像后仍在文本区（0.45h ↔ 0.55h），所以看不出来。

## 4. 对已完成结论的影响

- **不影响 A/B/C 三面**（`reports/osk-repro-stock-r73-20261210.md`）：那三面用的是 `scripts/osk-face-run.sh` 里**写死的 native 坐标**
  （`950 1500` 等，全部落屏中部），正向对照（tap 文本区 ⇒ OSK 弹起）每面都实测通过；判据只依赖 `sm.puri.OSK0 Visible` 与截图 sha，
  与映射误差无关。唯一要改口径的措辞：那条拖拽（`1600→500`）实际是**向下拖**（`ly 101→468`），r73 想写的是「上滑滚动」⇒ 方向被镜像反了，
  但「触摸按下落在已启用 text-input 的表面上」这条被测代码路径不变（`PITFALLS #895` 里记了这句）。
- **不影响 #436 号结论**（原件不复现 / T98 复现 / T114 修掉）：证据是 `Visible` 采样与件 sha，与触摸落点无关。
- **Firefox 侧不需要任何 issue/工单**。

## 5. 工具改动（本轮）

| 文件 | 改动 |
|---|---|
| `scripts/osk-retrigger-probe.sh` | `probe_geometry()` 解析 `Transform:`；`lg2ph()` 按 transform 分派并**补上镜像**；新增 `ph2lg()`；`--selftest` 增加坐标映射自证 |
| `scripts/touch-probe.html` | 新增：事件计数器 + 最近事件 client 坐标的标定页（本报告 §2/§3 的读数就是它） |

自证读数（离线，`scripts/osk-retrigger-probe.sh --selftest`，rc=0）：

```
PASS  造红1 / 造绿1 / 造红2（原有 OSK 判据）
PASS  锚点1: ph2lg(960,1500) = (500,315)
PASS  锚点2: ph2lg(1544,2400) = (800,120)
PASS  锚点3: ph2lg(1067,330) = (110,279)
PASS  逆映射1: lg2ph(500,315) = (959,1500)
PASS  往返 lg2ph/ph2lg（16 点，容差 2 px）
PASS  阴性对照: 屏幕底部 ly=600 新映射 nat_x=104，旧（漏镜像）映射=1800 ⇒ 判别力成立
PASS  transform=0 直映射（未旋转屏）: lg2ph(500,600) = (1500,1800)
```

## 6. 复现（最短路径）

```sh
scripts/device-lock.sh bash -c '
  scripts/osk-retrigger-probe.sh --prepare            # uinput 触摸屏 + /tmp/oskr73-drv.sh
  scp scripts/touch-probe.html root@192.168.7.1:/tmp/
  # 会话用户：WAYLAND_DEBUG=1 firefox --no-remote file:///tmp/touch-probe.html
  # 然后 . /tmp/oskr73-drv.sh; osk_tap 960 1500   → 页面上 click 计数 +1
  # 或：lg2ph 500 45 → 注入 → 地址栏聚焦 + OSK 弹起'
```

## 7. 未做 / 边界

1. `Transform: 90/180` 的映射是同一套轴互换推出来的，**本机没标定过**（脚本里已注明）；换屏向/换机时要先跑 §3 的三点标定。
2. 探针页里 `NAV-LINK` 点击后未跳转（`?nav=1` 没进 URL 栏）——**未查明**，与触摸投递无关（click 计数与坐标都对），留给需要时查。
3. 设备现态：`/tmp/oskr73-*` 已清、`oskr73-touch` 设备 0 个、Firefox 已关、OSK 已收；
   `dpkg -V` 4 行与 phoc/phosh 无关（`/etc/greetd/config.toml`、`/etc/systemd/system.conf` 为本地改动，
   `libgallium-26.2.7-1.so.dpkg-dist`、`libEGL_mesa.so.0.0.0.dpkg-dist` 缺失 = 其它 lane 的 mesa 本地件），phoc `345d1e64` / phosh `aadd2167` 未变。
