# 第七十七轮（2026-12-11 15:0x–17:4x）一页读数 — UX 四件 / elden8 上机 / phoc 隔离门 / 验收机判化立项

> 派单 = `.pi/plans/2026-12-11-第七十七轮/{PLAN.md,gate.sh}`；`gate.sh --all` = **PASS=22 / FAIL=0 / SKIP=0**（脚本现跑，17:5x）。
> 收尾（L0 机检）：`check-doctor` **FAIL=0 / WARN=18**（墙钟 22.8 s > 20 s 预算，只 WARN）· 工作区 clean · 零外发 · 设备只读。

## 0 数字结论

| 项 | 读数 | 判据 |
|---|---|---|
| lane U 帧序列采样器 | `scripts/ux-capture.sh` 833 行，`--selftest` **32 PASS**；注入默认关（`--allow-input` 才动设备） | `reports/ux-capture-harness-r77-20261211.md` |
| lane A 卡片滑清 | 定因 = libhandy snap 点靠「progress + 速度投影」，鼠标 6/7 判 `to=0` 弹回；补丁 = `\|progress\|≥0.25` 按方向收尾 | `reports/ux-swipe-away-r77-20261211.md` · `patches-userland/phosh-swipe-away-20261211/` |
| lane B OSK 下滑 | 两条根因：① 鼠标被 `MIN_Y_VELOCITY 1000` 拦（改「位移+方向」，件 `55a7aba7…` 在役）② docked 打开无条件写 `screen-keyboard-enabled=false` | `reports/ux-osk-swipe-r77-20261211.md` |
| elden8 上机 | `/usr/libexec/phosh` = `daba3194…`（包内同 sha），`dpkg -V` 空，1×phoc+1×phosh+1×OSK；**行为待 H41** | `reports/phosh-elden8-r77-20261211.md` |
| phoc 隔离门 | 在役 `acfd3d9e` 不崩 / 旧件 `109518b4` 崩 / 候选 `a9ea1617` 不崩；instrumented 取证 `is_libinput=0 / is_keyboard=0` | `reports/phoc-extkbd-isolation-r77-20261211.md` · `PITFALLS #904` |
| lane C 外接键盘收敛 | 出件完成（phoc `a9ea1617` + stevia `bbd507ef` + schema `d6cdc639`），**上机 = H42**（须 H41 之后，避免混变量） | `reports/ux-extkbd-candidate-bar-r77-20261211.md` |
| lane D 验收机判化 | 可行；三种输入源两种现成（`uinput-touch` 在役 `f1f874e8…` / `wtype`），假物理键盘只剩 **uhid**；可机判率 ≈ **70%** | `reports/input-sim-feasibility-r77-20261211.md` · `TASKS/next/T127.md` |

## 1 设备在役件（16:0x–17:4x，全部 divert + `apt-mark hold`）

| 件 | sha256 | 来源 |
|---|---|---|
| `/usr/bin/phoc` | `acfd3d9e…` | T125 指针拖拽（`#904` 事故后回滚到此件） |
| `/usr/bin/phosh-osk-stevia` | `55a7aba7…` | T125 `touch-only` + B 的「位移+方向」判据 |
| `/usr/libexec/phosh` | `daba3194…` | **elden8**（卡片 25% 收尾 + docked 键盘门） |
| 内核 | `7.4.0-rc6-debug-vk189-suspend-g06781135fc2d` | `device-ctl who` |

## 2 事故与坑

- `PITFALLS #904`：phoc「uinput 不算物理键盘」补丁首版上机 **SIGABRT + greetd `start-limit-hit` 双锁**，90 s 回滚；补记一条「README 说重编了但**件 mtime 早于源**」⇒ 判据 = 件 mtime > 源 mtime（已进 r77 gate）。
- `PITFALLS #903`：worktree 里躺未部署补丁时 `ninja` 会编进去；schema 与二进制**必须同批装**（C 的上机前置）。
- 未解矛盾（T127 §2 ①）：`has_hw_kb` 机制叙述与用户实测「键盘能弹能收」并存 ⇒ 需 E3（停/起 `ydotoold` A/B）当场测。

## 3 未完 / 交下一轮

- **H41**（elden8 3 分钟）→ 通过才做 **H42**（lane C 插拔）；两者都在 `TASKS/HUMAN.md`。
- T127 §3 的 D1/D2/D4 三条可自主推进（`ds-probe`+`uhid-kbd` 出件、E5 触屏标定修 `device-ctl`、`ux-capture` 的 mouse 动词改 `wlrctl pointer`）⇒ r78 派发。
- B23（aw88461 v2 替换件，12-13 独占日）⇒ r78 备料。
- 12-12 = ping-06（信封已备；当日第 0 步 `gate.sh --refresh-guard`）。
