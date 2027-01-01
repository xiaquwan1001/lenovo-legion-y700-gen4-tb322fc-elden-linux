# kernel/upstream/cpg — 跨项目门禁（cpg）y700 收录副本

## 定位与来源

- **定位**：cpg 是对外发送门（`kernel/upstream/scripts/send-gate.sh` → `send/preflight.sh` G10 →
  `send/gate.sh` ④b）的机检后端，随 `kernel/upstream/` 一并维护；它不是独立部署的外部工具。
- **来源**：从唯一副本 `~/.pi/agent/tools/upstream-gate/`（360K）收编于 **2026-12-29**。
- **真源**：本目录 `kernel/upstream/cpg/` 自收编日起为 y700 门禁真源；`~/.pi/agent/tools/upstream-gate`
  不再被引用（host 清仓可删，本目录不依赖它）。
- **调用点**：
  - `kernel/upstream/scripts/send/preflight.sh` G10：`command -v cpg` 后调用
    `cpg upstream check --profile y700-kernel --channel kernel-mail --kind patch --exit-style cpg --json --receipt-file ... --series ...`；
  - `kernel/upstream/scripts/send/gate.sh` ④b：`cpg upstream verify --receipt ... --series ...`；
  - [回信执行器](../scripts/mail-schedule-run.sh)：`upstream-gate verify --kernel-reply --draft ... --receipt ...`。整信与原信的检查用无 profile 的 `--channel kernel-mail --repo kernel-mail --kind reply --thread ... --strict`。U15 用通道证据中的 `thread` 和 `reply_scope` 分流；普通讨论不设独立审阅人，发送器另核同版批准。见[操作步骤](../../../upstream/etiquette/upstream-mail-ustc/SKILL.md#1-内核原线程回信)。

## 目录与入口

```
kernel/upstream/cpg/
├── bin/cpg                 # 主入口（bash 薄 wrapper，自动取父目录为 REPO）
├── bin/upstream-gate       # 兼容旧 CLI 名（默认 legacy 退出码 0/1/2）
├── cpg/upstream_gate.py    # 规则引擎（U1-U26 + y700-kernel profile）
├── cpg/cli.py              # 子命令：upstream/wiring/gates/projects/differential/fixtures/selftest
├── config/projects.json    # 只保留 profiles["y700-kernel"] 与 projects["y700"]
├── config/gates.json       # 只保留 project=="y700" 的 3 条门登记
├── data/blocklist.tsv      # 只保留 denialwm/droidloom（evidence 指向当前仓 596-*.md）
├── fixtures/manifest.json  # 只保留 y700-real-series 项
├── oracle/ORACLE.lock.json # oracle-upstream-gate + 3 个 y700 脚本（sha256 已校验）
├── oracle/upstream-gate.bak# 旧版对拍 oracle（differential good-pr / drift 自检需要）
├── extensions/upstream-gate.ts # pi 扩展源码（未安装，按需见下）
└── EXPECTED_DIFFS.tsv      # differential 已登记差异（只留 good-pr U26 + y700 两项）
```

### PATH 软链

`~/.pi/agent/bin/cpg` 与 `~/.pi/agent/bin/upstream-gate` 已改为软链，指向仓内入口：

```
~/.pi/agent/bin/cpg           -> ~/y700-elden/kernel/upstream/cpg/bin/cpg
~/.pi/agent/bin/upstream-gate -> ~/y700-elden/kernel/upstream/cpg/bin/upstream-gate
```

保留软链是刻意为之：preflight G10 与 preflight `--self-test` 例 6 的阴控依赖
`command -v cpg`（PATH 无 cpg ⇒ `[FAIL] G10`、rc=1），调用方式不改硬编码路径。

### 扩展安装（按需，不自动安装）

`extensions/upstream-gate.ts` 只读 receipt 目录
`~/.pi/agent/state/upstream-gate/receipts`，无硬编码 `~/.pi/agent/tools/upstream-gate` 路径。
需要写前拦截（`gh pr create` / `git send-email` / `send-gate.sh send` 等）时，由用户决定软链到
`~/.pi/agent/extensions/upstream-gate.ts`；本仓不主动安装。

## y700 用法

```bash
# v19 系列（或任意系列）门禁
cpg upstream check --profile y700-kernel --channel kernel-mail --kind patch \
  --exit-style cpg --json --series kernel/dwc3/usb/drafts/dwc3-v19-20261229

# 自测（含 wiring 阴控 + gates 登记表自检 + oracle lock）
cpg selftest

# 门登记表机检（4 条 y700 门）
cpg gates audit

# 生产接线审计（preflight G10 / gate ④b / --no-cross-gate 透传 / 回信快照）
cpg wiring audit --project y700

# 与旧 clean/msg-style 后端在真实系列上对拍
cpg differential

# fixture/数据 PII 扫描
cpg fixtures verify
```

## 路径与配置适配（2026-12-29 收编时）

- `cpg/upstream_gate.py` 的默认风格后端从脚本所在工作树解析：[msg-style-check](../scripts/msg-style-check.py) 与 [mail-style-audit](../scripts/mail-style-audit.py)。
- `STATE_DIR` 默认仍为 `~/.pi/agent/state/upstream-gate`（`receipts/`、`records.tsv` 继续留在外部
  state，host 侧不删；`--receipt-file` 仍会同时写一份到该 receipts 目录供扩展消费）。
- `blocklist.tsv` 查找顺序：`CPG_BLOCKLIST` > `STATE_DIR/blocklist.tsv`（若存在）>
  仓内 `data/blocklist.tsv`（回落，保证 y700-only 收录可直接生效）。
- `cpg/cli.py` differential 的 y700 实跑目录按分仓后实际位置更新：
  - `kernel/camss/camera/drafts/camss-20261209`
  - `kernel/aw88461/audio/drafts/aw88461-v2-20261220`
  - `kernel/m8-mdss/display/drafts/m8-mdss-v9-20261218`
  - `kernel/power/archive/topics/patches-upstream/wl2868c-v5-20261102`
  - `kernel/power/drafts/wl2868c-v5-20261102`
- `config/projects.json` 的 `projects["y700"].adapters` 中 clean-camss/clean-aw88461/clean-m8 路径同步更新；
  `config/gates.json` 证据路径 `~/y700-elden/scripts/send/...` 改为
  `~/y700-elden/kernel/upstream/scripts/send/...`。
- `cpg/upstream_gate.py` selftest 的 `blocklisted-repo` 阴控改用收录后的 `denialwm/droidloom`。
- `oracle/ORACLE.lock.json` 仅保留 oracle-upstream-gate + 3 个 y700 脚本；**2026-12-29 校验 sha256
  全部与当前文件一致，未重算**。
- `oracle/upstream-gate.bak` 保留：`cpg differential` 的 good-pr 合成样本与 oracle drift 自检需要它。

## 未收录项（y700-only 边界）

- `cpg/npm_gate.py`：未拷贝。`cpg npm-gate ...` 返回 rc=2 并给出清晰提示；
  `cpg selftest` 对 npm-gate 自检打印 `[SKIP]`，不计 fail。
- `config/projects.json` 其它 profile（`gopeed` / `pili`）与 projects（`pili` / `gopeed` /
  `pi-plugins` / `pi-hub` / `netease-mini-player`）。
- `config/gates.json` 非 y700 门（host / pi-plugins / pi-hub / pili / gopeed / lobcorp /
  limbus / Median / P40pro / netease / cross-project-gate 等）。
- `fixtures/real/` 的 gopeed/pili 夹具：未拷贝；`cpg differential` 对 gopeed-1287 / gopeed-1754 /
  pili-commit-no-trailer 记录为 skipped（`non-y700 fixture not vendored`）。
- `data/escalation.tsv`、`data/preferences.tsv`、`data/gates-survey-20261218.json`：均非 y700 内容，未拷贝。
- `oracle/ORACLE.lock.json` 的 pi-plugins / pi-hub 条目删除。

## 已知限制

- `cpg selftest` 在 y700-only 收录下 upstream selftest 为 `56/56`（缺 gopeed 真实夹具导致 2 例
  真实样本自测自动不纳入），npm-gate 显式 SKIP。
- `cpg differential` 的 gopeed/pili 用例为 skipped；y700 实跑项要求对应系列目录存在（夹具缺失则记
  `skipped: real oracle missing`）。
- `cpg projects run` 只覆盖 y700 adapters；`extensions/upstream-gate.ts` 未安装到 pi。
- `cpg gates audit` 的 `last_measured` 新鲜度窗口为 30 天；到期后需按实际重跑刷新，不许伪造。
