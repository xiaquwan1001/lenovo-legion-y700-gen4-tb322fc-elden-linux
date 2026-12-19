# LANE C — droidloom 58 主机侧取证与备料（L1 回执）

L1 = worker `custom.ustc-pool/ustc-glm`；L2 = 3 个 worker（C1 / C3 并行，C2 在 C1 后串行）。**零设备写、零外发。**

## 产物
- `scripts/droidloom-58-upgrade.sh`（M，C1）：判据三处缺陷修 + `--selftest`
- `scripts/fake-pkg-droidloom-58/`（新，夹具 ×4）
- `scripts/droidloom-58-vendor-only.sh`（新，C2）：`--dry-run/--apply/--rollback/--check/--selftest`
- `archive/20261219-reports-old/droidloom-58-prep-20261204.md`（新，C1 主体 §1–7 + C2 追加 §8–12 + L1 复核 §13）
- `archive/20261219-reports-old/droidloom-issues-reply-prep-20261204.md`（新，C3，13 165 B）

## 数字（全部可复跑）
| 项 | 读数 | 命令 |
|---|---|---|
| gate lane C | **rc=0** | `bash .pi/plans/2026-12-04-第八轮-派发/gate.sh --lane c` |
| `sh -n` | 两脚本 rc=0 | `sh -n scripts/droidloom-58-{upgrade,vendor-only}.sh` |
| selftest | C1 `6/6 PASS`、C2 `7/7 PASS`（断言数 改前 0→改后 6 / 0→7） | `… --selftest` |
| dry-run（宿主） | 两脚本 rc=0 | `… --dry-run` |
| base 代次 | **仅 `0.1.0-49`**（现查 201 资产，base 4 条全 49） | `gh api repos/denialwm/droidloom/releases/tags/packages --jq '.assets[].name' \| grep '^droidloom-base'` |
| 越界 | 空（lane C 名下 5 项，无 `TASKS/*`、无 `patches/upstream/**`、未动 55 脚本） | `git status --porcelain` |

## 三处判据缺陷（改后口径）
① `droidloomctl status` 统一 `ctl_ready()` + `timeout ${CTL_TIMEOUT_S:-20}`，连续 6 次非 ready 判失败（等待与判据 1 同路径）；
② 判据 7 弃 `grim>60KB`（本机恒 `no supported format found`）→ `wlr-randr --json` → 退化 `wayland-info` wl_output，取不到 = SKIP；三态 rc **0 PASS / 3 SKIP / 1 FAIL**，仅 rc=1 自动回滚；
③ 固定 `sleep 25` → `READY_TIMEOUT_S`(180)/`READY_POLL_S`(5) 参数化轮询。

## 一行执行单（vendor-only）
`scp scripts/droidloom-58-vendor-only.sh root@192.168.7.1:/tmp/droidloom-58/ && ssh root@192.168.7.1 'TAKE_VENDOR=58 sh /tmp/droidloom-58/droidloom-58-vendor-only.sh --apply'`
回滚：`ssh root@192.168.7.1 'sh /tmp/droidloom-58/droidloom-58-vendor-only.sh --rollback'`

## 待 L0（≤3 条 + 1 个决策）
1. `--dry-run` 核对新文案 → `--check` 验 55 现态 rc（预期 0 或 3）。
2. `--apply`（整包 58）观察「连续 6 次非 ready」是否 ~2 min 内干净判红并自动回滚，不再卡 250 s×N。
3. vendor-only 单变量：先 `TAKE_VENDOR=keep`（只换 runtime）再 `TAKE_VENDOR=58`（连 vendor 换），两次都要回滚可用。
4. **决策（非本 lane 可定）**：上游已发 **59**（`droidloom-image/runtime-0.1.0-59-aarch64` 在，`origin/main` = `7015879e`，lane H rebase 时是 `250fe9d`「release 58」）⇒ 58/59 跟哪个由 L0 定；本 lane 未擅自扩范围。
