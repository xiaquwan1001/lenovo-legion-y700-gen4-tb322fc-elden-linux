# U3 — phoc `!828`：补「1904×3040 触摸屏上的拖拽接受跳变」实测（T29 U3）

> **来源**：`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §4.1（!828 行）、§5（P3）、§6（U3）。
> **状态**：**BLOCKED** —— 文案骨架齐，**缺一份设备实测数据**（跳变位移量/曲线或慢动作视频）。
> 本 lane 无设备授权、无设备窗 ⇒ **不编造任何数值**；`mr-draft.md` 里所有测量位点都是显式占位符。
> **形态**：`World/Phosh/phoc` **MR 评论（复现数据补充）**，不是新 MR、不是 issue。

## 1. 问题陈述

拖拽**被接受**的那一刻，表面会跟手跳一下（因为「接受」发生在触摸点已移动一小段之后，而 phoc 直接把表面同步到当前手指位置）。

- 上游修法件：**phoc `!828`** `layer-shell-effects: Compensate for offset when accepting drag gesture`
  （作者 guidog，opened，`updated_at 2026-11-20T18:35:50Z`，2 notes，milestone **Phosh 0.60.0**，
  head sha `3e432b38f032cfadeeec8e401a0fc289c77a4bef`，`Closes: .../work_items/374`；**2026-11-29 本 lane API 现查**）。
- issue 侧：**phoc `#374`** `dragable-layer-surface: Avoid jump when gesture gets accepted`
  （opened，created 2024-06-10，**0 notes**，2026-11-29 现查）。
- 代码事实（本机 0.46.0 逐行核对）：拖拽接受阈值 `src/gesture-swipe.c:21`
  `#define CAPTURE_THRESHOLD_MS 150`（`clear_backlog()` 在 `:96-112` 按它裁事件）；
  0.46 的 drag 路径在 `src/cursor.c` 的 drag-begin/update/end + `gesture-drag.c`，
  **0.46 无 !828 的补偿逻辑**（该件 2026-11-19 才开）。

## 2. 现状证据（本仓已有 / 尚缺）

| 项 | 现状 |
|---|---|
| 代码级 | **有**：0.46 的接受阈值/追帧语义（`gesture-swipe.c:21`、`clear_backlog()` `:96-112`），且 `CAPTURE_THRESHOLD_MS` 与 phoc `view.c:28` 的 150 ms 淡入同值（两处共用一个数，容易混） |
| 现象级（本机） | **仅定性**：`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §5 P3 记「本机 phoc 0.46 无补偿」，**未测位移量** |
| 设备/分辨率 | 有：`card0-DSI-1` **1904×3040**、`scaling-factor=0`（自动缩放）、phoc 0.46.0-1、wlroots 0.18.2-3（`reports/artifacts/phosh-gestures-20261128/device-probe.log`） |
| 人眼判定 | `archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §5.1 / §9：跳变**是否可感**属「需设备窗 + 人目视」，**未判** |
| 结论 | ⇒ **能给上游的是「这台设备 + 这个分辨率 + 这套缩放」的复现面与量化数据，而这一半还没取** |

## 3. 拟改文件与函数

**本项不改我们仓里的任何代码**（我们不是提交者，只在别人的 MR 下补数据）。
若日后要自行 backport 到 0.46（下游），落点 = `src/layer-shell-effects.c` / `src/cursor.c` 的
drag-begin 路径（!828 触及面）；**本轮不写这个补丁**（0.46 与 main 的层效果代码差异大，且 !828 已在 0.60 milestone 内，backport 性价比低）。

## 4. 风险与兼容性

- **纯评论**，无代码风险。
- 唯一的社交风险：在维护者的 MR 下贴「我们也碰到」而无量化数据 = 噪音。`mr-draft.md` 因此把测量位点写成硬占位符，
  **未取到就不发**（见 §7 R1）。
- 若日后 backport：与 `draggable-layer-surface` 的 `animated` vs `dragged` 语义（phoc **!806**，merged 2026-09-17）强耦合，
  必须与 phosh 侧 **!1950**（merged 2026-10-12）同代，否则「解耦后动画由谁推」会错。

## 5. 验收判据（可复核命令）

数据怎么取（一次设备窗即可，**全部只读/不写盘**）：

```sh
# A. 设备指纹（发评论时必须带）
ssh elden 'phoc --version; dpkg -l phoc phosh | tail -2; wlr-randr | head -5'
ssh elden 'gsettings get org.gnome.desktop.interface scaling-factor; gsettings get sm.puri.phoc auto-maximize'

# B. 跳变的量化候选路径（二选一，都是「同时记录两个量的时间序列」）
#   B1 服务端：WAYLAND_DEBUG 抓 phosh home-bar 的 layer surface 提交序列
#      （看守的是 wl_surface frame/margin 与输入事件的时间差）
#      systemctl --user stop phosh 不可取 ⇒ 改为对 phosh 单独开 debug 环境（需一次会话重启）
#   B2 客户端侧：用我们自己的 harness 复现（不依赖 phosh 私有协议）
#      tools/uinput-touch.c hold-swipe（已在仓内，D13 用过）产生已知轨迹
#      + 一个最简 zwlr_layer_shell_v1 + zphoc_draggable_layer_surface_v1 的测试客户端
#      ⇒ 断言「surface 位移 - 手指位移」= 常数还是 0（!828 主张前者应为 0）
#   判定式：jump_px = |surface_offset(t_accept) - finger_offset(t_accept)|
#           !828 修好 ⇒ jump_px ≈ 0；未修 ⇒ jump_px = 接受时的手指位移（0 < x ≤ 阈值）
# C. 主观判定（需人目视）：跳变是否可感 + 幅度档位（不可感 / 轻微 / 明显）
```

**发评论的门**：B 有数 + C 有一句人目视，二者缺一即视为未就绪。

## 6. 上游化三问门

### Q1 — 是否重复（同一件事已有 issue/MR？）

**重复：已有人在修，且已开 MR**。issue = **#374**（2024-06-10，0 notes，open）；修法 = **!828**（guidog，opened 2026-11-19，
milestone 0.60.0，`Closes: work_items/374`）。
⇒ 我们**不能**再提一个「同题 MR」（那是重复劳动 + 抢别人工作），唯一合法形态 = **在 !828 下补复现数据**。

### Q2 — 是否上游已在做（in-flight）

**在做，且是本项的作者本人在做**。`!828` 的维护者复现面 = 他自己的设备；他说「This avoids flicker when pulling up phosh's bottom bar」，
说明**已知场景 = 底部手柄上拉**。我们唯一的增量价值 = **1904×3040 @ `scaling-factor=0`（自动缩放）+ 触摸屏**这个分辨率/缩放组合
（上游 phoc **#293**：缩放会引入步进 ⇒ 高分辨率 + 自动缩放可能让「接受偏移」的观感显著不同）。
⇒ 增量成立但**弱**；补数据可以，**不建议**再写「我们设备上也跳」（无量化即噪音）。

### Q3 — 归属层（phosh / phoc / wlroots / 协议）

**phoc**，无争议：接受偏移是 `layer-shell-effects` 在合成器内部同步表面位置造成的
（wlroots 只提供 `wlr_layer_surface_v1`，不决定「何时把表面贴到手指」；协议层更没有「接受」概念）。
phosh 侧 **不能**修（它只是被同步的一方）；`!806`（user-driven vs compositor-driven 解耦）已把语义搬到 phoc。

### 门结论（三问合成 ⇒ 该不该投、按什么顺序）

**不该投，只该「补数据或观望」**：
① 同题已有人在办（!828 / #374）⇒ 不能提 MR；② 我们的增量只有分辨率/缩放这一个维度，**且该维度还缺量化** ⇒ 现在是噪音；
③ 本机**并不需要**这个修复就能用（用户 2026-11-28 裁决 home-bar 手势「保持默认即可，是正常的」⇒ `TASKS/NEXT.md` T29 的 home-bar 项已关闭）。
⇒ **建议：不进投递队列**。若哪天 !828 合入而我们升级 phoc 后仍能感知跳变，再拿 B/C 的数据去开**新** issue（届时是「!828 不完整」的新命题，不是重复）。

## 7. 残留 / 未证实

| # | 项 | 状态 | 需要什么 |
|---|---|---|---|
| R1 | 跳变位移量（`jump_px`）与可感性 | **BLOCKED** | 一次设备窗：B1 或 B2 任一条跑通 + 人目视一句 |
| R2 | `!828` 在 1904×3040 自动缩放下是否已足够（= 后续是否要开新 issue） | **未证实** | 需升到含 !828 的 phoc（≥0.60 或自 backport）后复测 |
| R3 | 「`CAPTURE_THRESHOLD_MS` 150 ms 与 `view.c` 淡入 150 ms 是否同一参数」 | 未证实（数值相同，语义不同；0.46 `gesture-swipe.c:21` vs `view.c:28`） | 读 !828 上下文即可，不需设备 |
| R4 | 本机 phoc 0.46 的 drag 路径精确行号（`cursor.c:1028-1120`） | 沿用 `archive/20261219-reports-old/gesture-animation-feasibility-20261128.md` 的「未复验」标注 | 一次 grep（本 lane 未做） |

## 8. 复现（只读）

```sh
# 上游现态（列表端点；单件端点本轮 406）
curl -sS --noproxy '*' "https://gitlab.gnome.org/api/v4/projects/16763/merge_requests?state=opened&per_page=5" \
  | python3 -c 'import json,sys; [print(m["iid"],m["state"],m["draft"],m["updated_at"],m["sha"][:8],m["milestone"] and m["milestone"]["title"],m["title"]) for m in json.load(sys.stdin)]'
# 代码事实
grep -n "CAPTURE_THRESHOLD_MS" -A3 /tmp/ph046/phoc-0.46.0/src/gesture-swipe.c
```
