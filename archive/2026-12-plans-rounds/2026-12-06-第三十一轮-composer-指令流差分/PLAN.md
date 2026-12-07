# PLAN: 2026-12-06 第三十一轮 — droidloom composer 指令流差分（T104 下一步 1/3 收口）

> 承接第三十轮交接（HEAD `2e66812ea0`，工作区 clean）。本轮两 lane（A：composer 指令流差分；B：m8-mdss 预检复跑），均纯主机离线。
> **零外发**；不改 `TASKS/README.md`、`INDEX.md`、`PITFALLS/*`、`DEVICE/*`、`RESOURCES/*`。
> 门禁：`bash .pi/plans/2026-12-06-第三十一轮-composer-指令流差分/gate.sh --all`（另有 `--selftest` 阴性控制）；lane B 的判据在 `--lane b`（receipt 存在 + 两条 verdict 行 + 基线等价性）。

## 0. 开工实测（父代理，2026-12-06 13:1x CST）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD=`2e66812ea0`；`git status --porcelain` = 0 行 | `git log --oneline -1` |
| 上轮门 | `gate.sh --all` rc=0（第三十轮 plan） | 见交接 brief |
| 物料 | `out/droidloom-composer-abi-20261206/composer-{55,61}.dylib.so` + `objdump-T-*.txt` 在 | `ls -la` |
| 61 源码 | 本地无（`build/droidloom-{51,52,54}-src` 均早于 `set_refresh_rates`） | `grep -rn set_refresh_rates build/droidloom-54-src` = 0 |

## 1. lane 表

| lane | 内容 | 文件边界 | gate | 资源 |
|---|---|---|---|---|
| **B** | m8-mdss v6 系列预检复跑（`send-preflight.sh --series`，`--no-rcpt`，零外发）：裸跑 vs 带既有 `--allow-verbose` 豁免两条 receipt；核基线 tag 与 BASELINE.tsv 的等价性 | `reports/send-preflight-m8-r31-20261206.md`、`reports/artifacts/send-preflight/m8-mdss-v6-20261202-2026*.txt`、`TASKS/UPSTREAM.md`（尾注一行） | `gate.sh --lane b` | 无 |
| **A** | 对 T104 §下一步 1 的三函数做同窗口指令流 diff，判「61 是否读 55 路径永不写入的字段偏移」；取 61 源码（`v0.1.0-61`）核 `configure` 与调用侧，落 x12 FAIL 的可检验机制 | `out/droidloom-composer-abi-20261206/fdiff/**`、`scripts/droidloom-composer-diff/**`、`reports/droidloom-composer-instruction-diff-r31-20261206.md`、`TASKS/next/T104.md`、`build/droidloom-61-src/**`（未跟踪） | `gate.sh --lane a` | 无（不占 build/mem slot） |

## 2. 判据要点（机器部分见 `gate.sh`）

- 报告有 `## 0. 结论行` ≥5 条编号项，且点名 `RefreshRates` / `DenialMessage`。
- 61 源码树在，`Composer::new` 里含 `refresh_rates: Vec<u32>` 与 `chosen_rate: Option<u32>`。
- 变体顺序（位移的源码判据）：`DenialMessage` 19→20 且 `RefreshRates` 在第 10 位；`AppliedDenialEvent` 11 变体且 `RefreshRates` 在第 3 位。
- 二进制形状 diff 必须能复跑出报告表格的数字：`present_display` = 4 行、`accept_display_changes` = 0 行。
- 工具链入仓 `scripts/droidloom-composer-diff/`（`extract2.sh`/`surface.sh`/`calls2.sh`/`run.sh`/`README.md`）。
- `reports-index --check` / `reports-orphan-check --check` rc=0、`docs-health` 0 FAIL、无跟踪件被删。

## 3. 本轮结论（详见报告）

1. `Composer` +0x20 = `refresh_rates: Vec<u32>`(24 B) + `chosen_rate: Option<u32>`(8 B)，与指令流的 `[32,56)`/`(144,264)` 插入逐项对应。
2. `present_display`/`accept_display_changes` 零新增形状（4 行/0 行形状 diff）。
3. **x12 FAIL 机制 = 两处按值枚举中段插入变体导致判别值位移**（`DenialMessage` 第 10 位、`AppliedDenialEvent` 第 3 位），aidl 与 composer 各静态链一份协议 crate ⇒ 消息流错位。
4. 61 升级必须整组换（composer + composer_aidl），与 x11 FAIL / 61-full PASS 一致。

## 4. 边界

- 只读设备面：本轮无设备动作（`ssh` 0 次）。
- 网络：仅一次只读取源码（`codeload.github.com` tarball 4.3 MB，`curl` 0.9 s），无外发。
- `out/**` 与 `build/**` 未跟踪，不提交二进制。

## 5. 遗留（非本轮）

- 机制的在机实时证据（x12 复跑 + denial 侧日志）属设备动作，留给下一轮/用户裁决。
- 本报告取代第三十轮 §下一步 1 的开项；T104 已同步。
