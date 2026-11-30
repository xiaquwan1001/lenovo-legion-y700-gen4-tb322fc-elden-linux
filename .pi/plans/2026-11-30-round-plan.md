# 2026-11-30 本轮规划（父代理）

## 0. 起点事实（现查，非推断）

- 开工三件事已过：`scripts/recent-sessions.sh 3`（最近两篇 = lisgd `-g` 字段序修复 + D10 通信跟踪）；工作区 `git status --porcelain` = 0 行，分支 `main`。
- 设备：`ssh elden` 通，`uname -r` = `7.3.6-debug-vk189-suspend-ga6726a2def8f`（= **vk199** 树 `a6726a2def8f`，UTS 沿用 daily 命名），`/lib/modules` 有对应目录；
  `lisgd-edge-swipe` = active，日志末行 `transform=90(src=wlr-randr)` + 9 条 `-g` 表（本轮用户验收的就是这一版）。
- 用户本轮输入：**横竖屏转换时的侧边栏返回手势，真人验收已通过** ⇒ 关闭 `T36` 的「真人横持手感」一项（另两项 OSK 弹出/全屏视频仍需用户目视）。

## 1. 本轮 4 条并行 lane（主机侧，文件互斥）

| lane | 内容 | 写入白名单 | 验收 |
|---|---|---|---|
| **L1 D10**（常设必派） | 通信跟踪：USTC/Outlook 两箱 + lore 7 线程 + patchwork + GitLab(Mobian/phosh) + GitHub(hexagonrpc/droidloom)；**只读不外发** | `reports/comm-track-20261130-b.md` | 每个数字带命令；末段「欠动作/需用户裁决」 |
| **L2 dwc3 v17** | `patches/upstream/dwc3-v16-20261125/` 重放到最新上游（v7.4-rc* / next），解冲突 + checkpatch + 交叉编 dwc3 对象 | `patches/upstream/dwc3-v17-20261130/`、`reports/dwc3-v17-rebase-20261130.md` | apply 0 冲突 + 编译 rc=0 + checkpatch 0E/0W；**不发信**（发信由父代理报备后做） |
| **L3 appmenu MR** | D25 的 phosh 应用网格菜单补丁投上游 MR（`patches-userland/phosh-appmenu-20261130/mr-draft.md` 已备）；先核 `gitlab.gnome.org` 凭据可用性 | `patches-userland/phosh-appmenu-20261130/mr-submit.md`、`out/gl-20261130/SENT.md` | fork 分支 + MR URL + API 回读；凭据不可用则给出精确阻塞证据 |
| **L4 droidloom 常设 lane** | D24 第三轮：本地补丁（per-app 窗口 / nft DNS / 不可用 shim）漂移清单 + 升级保补丁机制 + 上游 #74/#75 跟进草稿 | `reports/droidloom-upstream-lane-20261130.md` | 清单每条带 file:line/sha；草稿不发送 |

## 2. 父代理串行（主会话）

1. 文档同步：`TASKS/next/T36.md` + `TASKS/dim/D13.md` 记「横竖屏转换手感真人验收通过」；`TASKS/sessions/2026-11-30-*.md` 一篇；`INDEX.md` §0 核对日期。
2. 设备窗口（串行，父代理自己做）：`T29` U3/U4 一次精确定位拖拽取 `pending_accept` 真值（`tools/uinput-touch`）；其余「真人手指」项（T49 keypad 切回、T55 ⌫）列给用户。
3. 收尾：`scripts/check-doctor.sh`（FAIL=0）+ 进度计数门 + 提交。

## 3. 不做（本轮显式排除）

- T69① a830 A 类删除：等 7.4 进 stable；T69 B3 speedbin：fuse 真值取不到（Android 槽通道已关）。
- T35/T37 协议层：等 wayland-protocols issue #343 / phoc #125 回复。
- T67 Mobian LTS MR 投递：需 salsa 凭据 + 维护者口径（`Source:` 命名、quilt 形态）裁决 ⇒ 先由 L1 报通道状态。
