# IME/OSK 判据脚本 N4：stock 0.59 / overlay 两态适配（2026-12-27 收口，主机侧）

任务：`t-20261226-da2eaf`。来源：`ime/reports/route-plan-20261220-ime-osk.md` §3 N4 + `ime/TRAJECTORY.md` 路线 4。
现役口径：sid 官方 0.59 四包（`phoc/phosh/phosh-mobile-settings/phosh-osk-stevia 0.59.0`），无 trixie `/usr/local` overlay；
旧 fcitx5/Rime/focusd/squeekbox 路为 obsolete。本轮只改主机侧判据脚本与文档，零设备写、零外发。

## 1. 两态口径（`IME_STATE`）

| 状态 | 判定（默认 auto） | 判哪些 |
|---|---|---|
| `stock` | 无 `/usr/local/bin/phosh-osk-stevia` 且无 `/usr/local/share/glib-2.0/schemas/mobi.phosh.osk.Completers.Rime.gschema.xml` | 协议/全局/引脚/事件：C1 screen-keyboard-enabled、C2 Completers default/Pipe command、C3 Rime schema N/A、C7 OSK 进程/sm.puri.OSK0/无 `Input method unavailable` |
| `overlay` | 上述本地旧补丁件任一在位，或 `IME_STATE=overlay` | 全量 C1–C9（含 C8 lfb 震动链、C9 ELDEN_PINYIN_LIMIT） |
| `obsolete` | 标签（不属于状态）：旧 fcitx5 / fcitx5-indicator / elden-ime-focusd / 应用网格入口 / 旧 phoc popup | stock 根只输出 SKIP（不把「无本地旧路」判红） |

## 2. 逐检查标签表

| 脚本 | 检查 | 标签 | stock 行为 | overlay 行为 |
|---|---|---|---|---|
| `ime/zh-ime/scripts/ime-single-stack.sh` | C1 screen-keyboard-enabled | `[stock]` | 判全局开关+lock | 同左 |
| 同上 | C2 Completers default/Pipe | `[stock]` | pipe 须可执行；default 空 ⇒ SKIP（stock 允许） | 同左（另 pipe_fix） |
| 同上 | C3 Rime user-data | `[stock]` | 无 Rime schema ⇒ SKIP/N/A | schema 在则判 |
| 同上 | C4 fcitx5 进程/自启 | `[obsolete]` | SKIP（允许 fcitx5 --disable waylandim 并存） | 原判据 |
| 同上 | C5 指示器/focusd | `[obsolete]` | SKIP | 原判据 |
| 同上 | C6 应用网格 Fcitx5 入口 | `[obsolete]` | SKIP | 原判据 |
| 同上 | C7 OSK 进程/OSK0/事件 | `[stock]` | 原判据 | 原判据 |
| 同上 | C8 每键震动 lfb 链 | `[overlay]` | SKIP | 原判据 |
| 同上 | C9 ELDEN_PINYIN_LIMIT | `[overlay]` | SKIP | 原判据 |
| `ime/zh-ime/scripts/ime-candidates-check.sh` | OSK 进程/GTK_IM_MODULE | `[stock]` | 判 | 判 |
| 同上 | fcitx5/focusd/kimpanel/profile/im-module 等旧路 | `[obsolete]` | SKIP | 原 DEFER/判据 |
| `ime/zh-ime/scripts/check-ime-candidates.sh` | gsettings/Completers 接线 | `[stock]` | 判 | 判 |
| 同上 | pipe helper 词库/候选质量 | `[overlay]` | helper 不在 ⇒ SKIP（rc=0） | 原判据 |
| `ime/zh-ime/scripts/tools/ime-text-input-capture.sh` | 前提检查/干跑计划 | `[stock]`（环境/协议） | 会话用户/UID/HOME/OSK comm 自动发现，env 可覆盖；phoc 0.59 stock/0.46 overlay 注释对齐 | 同左 |
| `phosh/stevia/scripts/osk-flows.sh` | backspace T55 | `[stock]` | 判 delete 语义（协议） | 判 |
| 同上 | keypad T49 | `[overlay]` | 依赖本地 layout 0003/0004；标签标注 | 判 |
| 同上 | completion T58 | `[stock]` | 判真指针点击+提交 | 判 |
| 同上 | popup T28 | `[obsolete]` | 固定 SKIP + 点名仍需人 | 固定 SKIP |

## 3. 改动文件

- `ime/zh-ime/scripts/ime-single-stack.sh`：`IME_STATE` 自动/强制两态；每检查 `[stock]/[overlay]/[obsolete]` 标签；stock 只判协议/全局/引脚/事件，旧路与 overlay 件不误红。
- `ime/zh-ime/scripts/ime-candidates-check.sh`：新增 `### ime-state` 与 `IME_STATE`；旧 fcitx 检查标 `[obsolete]`，stock 下 SKIP；新增 SKIP 计数。
- `ime/zh-ime/scripts/check-ime-candidates.sh`：`TARGET`/`E` 参数化；`[stock]` 协议检查与 `[overlay]` helper 检查分离；helper 不在 stock 根 SKIP（rc=0）。
- `ime/zh-ime/scripts/tools/ime-text-input-capture.sh`：会话用户/UID/HOME/运行时/OSK comm 按 `/etc/passwd`+运行进程自动发现（env 可覆盖，去个人家目录硬编码）；`IME_STATE` 两态与 `[stock]` 标签；旧 `/usr/local/bin` OSK 回退改 `/usr/bin`。
- `phosh/stevia/scripts/osk-flows.sh`：四 check 标签（backspace/completion=stock、keypad=overlay、popup=obsolete）；plan/record 输出带 `[tag=…]`。

## 4. 离线自检读数（零设备）

| 命令 | rc | 读数 |
|---|---|---|
| `bash -n ime/zh-ime/scripts/ime-single-stack.sh` | 0 | OK |
| `bash -n ime/zh-ime/scripts/ime-candidates-check.sh` | 0 | OK |
| `sh -n ime/zh-ime/scripts/check-ime-candidates.sh` | 0 | OK |
| `bash -n / dash -n / sh -n ime/zh-ime/scripts/tools/ime-text-input-capture.sh` | 0 | OK |
| `bash -n phosh/stevia/scripts/osk-flows.sh` | 0 | OK（bash 专有 `<<<`，dash 不适用； selftest 为 bash） |
| `TAB=root@127.0.0.1 SSH_OPTS='-o ConnectTimeout=1 …' bash ime/zh-ime/scripts/ime-single-stack.sh --check` | 0 | 打印 9 项标签表 + `结果: SKIP（无设备/无会话；列出检查项，不误红）` |
| `bash phosh/stevia/scripts/osk-flows-selftest.sh` | 0 | `62/62 PASS`（全桩，不连设备） |
| `bash phosh/stevia/scripts/osk-flows.sh all`（默认 dry-run） | 0 | 4 项计划均带 `[stock]/[overlay]/[obsolete]` 标签 |
| `sh ime/zh-ime/scripts/tools/ime-text-input-capture.sh --dry-run` | 0/2 | host 无 root/会话按前提检查 FAIL（非误通过）；只读、不连设备 |

## 5. 边界 / 未验证

- 未上机跑任何 `--apply`/`--run`/`--go`；stock/overlay 真机 `IME_STATE` 自动判定与 C1-C9 读数留待设备窗口（本轮验收为纯离线主机侧）。
- `osk-flows.sh` 的 stock/overlay/obsolete 仅做标签与文档口径，行为判定逻辑未改（selftest 62/62 不变）；真机 UI 流程仍需人工窗口。
- `deploy-zh-ime.sh` 属旧部署路，未纳入本轮判据两态改造（其路径保留为历史部署资产）。
