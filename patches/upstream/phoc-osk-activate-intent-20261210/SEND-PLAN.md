# SEND-PLAN: T114 phoc 上游投递三步（2026-12-10）

> **本轮不外发**。phosh/phoc 面回帖口径待 `TASKS/HUMAN.md` H25 裁定。
> 本文件只记录投递步骤与前置门，供裁定后执行。

## 前置门（每步执行前全部必须为绿）

| 门 | 命令 | 通过条件 |
|---|---|---|
| msg-style-check | `python3 scripts/msg-style-check.py patches/upstream/phoc-osk-activate-intent-20261210/0001-*.patch` | rc=0 |
| git apply | `cd out/phoc-t114-upstream-r73/tree && git apply --check ../../../patches/upstream/.../0001-*.patch` | rc=0 |
| 编译门 | 见 check-r73.sh 的 compile 段 | PASS 或诚实 SKIP |
| send-preflight | `bash .pi/AGENT-OPS.md §7 send-preflight`（频门/冷却/身份门） | rc=0 |
| phoc CI 口径 | GitLab CI 的 commit-lint + shellcheck + meson build | 无红 |

## 三步

### 步骤 1: Issue（先问）

- 落点: `https://gitlab.gnome.org/World/Phosh/phoc/-/issues/new`
- 正文: `issue-body.md`（去 Title 行，直接贴 body）
- 标签: bug, input-method
- 引用: #409 #430
- 前置: msg-style-check PASS + send-preflight PASS + H25 裁定允许

### 步骤 2: MR（后写，关联 issue）

- 落点: 同仓 MR，branch `tap-im-activate`
- 补丁: `0001-input-method-Activate-on-tap-not-on-touch-down.patch` 唯一提交
- 描述: `mr-body.md`
- 前置: Issue 有人响应 或 7 天无反对 + CI 绿

### 步骤 3: 回帖（跟进）

- 触发: reviewer 提问 / CI 失败 / 需 rebase
- 口径: ≤12 行，interleaved，无 greeting（按 upstream-kernel-style R7-R10）
- 前置: send-preflight PASS + H25 裁定允许 phoc 面回帖

## 当前状态

- **H25 待裁**: phosh/phoc 面是否可直接回帖/新 MR，还是必须先走 issue 讨论。
- 本轮产物全部本地就绪，零外发。
