# 审计：`xiaquwan1001/tb322fc-r2-kernel-public-build`（2026-12-07，只读）

> 审计问题：① 现在还**在用**吗？② 里面有哪些**我们的提交**？纪律：未改任何已跟踪文件；凭据取自 `~/.config/pi-auto/tokens.env`，只 `export` 不打印。

---

## §0 两行结论

1. **不再作为现行构建通道使用**（现行 `TASKS/` 全库零引用；全部引用只在 `archive/topics/`，最后一次项目侧使用 = **2026-10-02**，且该仓唯一一次 `workflow_dispatch` 就是那次）。
2. **我们的提交 = 1 个**：`8351369f6f59` `ci: build TB322FC 6.6.118 with SUSFS (ReSukiSU)`（`elden-ci <ci@local>`，2026-10-02T06:15:17Z）。其余 24 个 = 上游 bot 的 `chore: update GKI kernel version data` 快照。

---

## §1 本仓内证据（grep 全仓，排除 `.git/` 与 `.pi/sessions/`）


| 文件:行 | 内容（摘） | 用途 / 时间 | 性质 |
|---|---|---|---|
| `archive/topics/SUSFS-KERNEL-2026-10-02.md:60` | `\| CI \| xiaquwan1001/tb322fc-r2-kernel-public-build，workflow …6.6.118 (SUSFS)，run 36972722387 \|` | SUSFS 内核的**构建来源登记**（2026-10-02 夜） | 历史资产台账 |
| `archive/topics/SUSFS-KERNEL-2026-10-02.md:81` | `gh workflow run "TB322FC R2 ReSukiSU 6.6.118 (SUSFS)" --ref main`（约 28 分钟） | 「重跑/微调 CI 编译」操作口径 | 同上（一次性动作） |
| `archive/topics/SUSFS-KERNEL-2026-10-02.md:54-56` | `env-pass/build/boot-susfs-6.6.118-signed2.img`（sha256 `3fa5deab…`，**当前运行**）、AK3 包 | 该 CI 产物的本地存放点 | 同上 |
| `archive/topics/资料汇总-2026-09-30.md:78` | `qianmingzi7-coder/tb322fc-r2-kernel-public-build`（**非本仓**，upstream） | 调研清单里的社区内核 | 上游线索，不是我们在用 |

补充判据（"是否还在用"的负面证据）：
- `grep -rln "SUSFS\|ReSukiSU" TASKS/` → **0 命中**（现行台账无此线）；
- `grep -rn "tb322fc-118\|enable_susfs" -I .`（排除 sessions）→ **0 命中**（本仓无 copy/patch）。
- `TASKS/G1.md:21`：`env-pass/` **只剩 `scripts/`+`tools/`**（2026-11-21 现查），`env-pass/build` 已按 `RESOURCES/sessions/2026-11-03-资产瘦身优先级-1002审计.md:41`（`494 M → 0`，P2）删除 ⇒ **本地 boot 镜像已不存在**；
- `DEVICE/README.md:350`（U1 行）：a 槽 = `stock 259 **已 root**（SUSFS 6.6.118+KSU+ZN/Shamiko/PIF）` ⇒ 台账仍记着"用的是这颗内核"，但设备**当前在 Linux**（`scripts/device-ctl who`：`在线（Linux）内核=7.3.6-debug-vk189…`）⇒ 该通道处于**休眠**状态。

---

## §2 远端取证（`gh api`，token 走环境变量）

```bash
set -a && . ~/.config/pi-auto/tokens.env && set +a
gh api repos/xiaquwan1001/tb322fc-r2-kernel-public-build --jq '{...}'
```
原始输出：
```json
{"archived":false,"created_at":"2026-10-02T06:14:10Z","default_branch":"main",
 "description":"Sanitized public CI mirror for Lenovo TB322FC Android 15 GKI 6.6.111 ReSukiSU build",
 "disabled":false,"fork":true,"forks_count":0,"full_name":"xiaquwan1001/tb322fc-r2-kernel-public-build",
 "parent":"qianmingzi7-coder/tb322fc-r2-kernel-public-build",
 "permissions":{"admin":true,"maintain":true,"pull":true,"push":true,"triage":true},
 "private":false,"pushed_at":"2026-12-04T16:44:35Z","size":14736,
 "source":"qianmingzi7-coder/tb322fc-r2-kernel-public-build","stargazers_count":0,
 "updated_at":"2026-10-31T14:25:29Z"}
```
- **public**、非 archived、`default_branch=main`、**fork=true**（parent/source = `qianmingzi7-coder/tb322fc-r2-kernel-public-build`）、我们对该仓是 **admin**。
- `pushed_at` 最新 = **2026-12-04T16:44:35Z**，但该 push 的内容 = bot 的 `chore: update GKI kernel version data`（见 §3）。
- 分支 2 条：`main` = `2289377caa0a`、`tb322fc-118` = `8351369f6f59`（= 我们的提交）。**tags 0 个，releases 0 个**。
- `commits?sha=main&per_page=1` 的 `Link: … page=25; rel="last"` ⇒ main **25 个 commit**。
- 该仓**定时 workflow 仍在跑**（actor = `xiaquwan1001`）：`Update Data & Deploy Pages` 2026-12-04 成功（`run=47379120653`）；`Auto Trigger on SukiSU Update` 最新 2026-12-07T05:26:36Z（`skipped`，`run=47756311338`）。⇒ 仓还活着，但是我们没在消费它。

---

## §3 提交归属（全量 + 判据）

`gh api "repos/…/commits?sha=main&per_page=100"`（25 条，按时间倒序；sha 前 12）：

| # | sha | 日期(UTC) | author | subject | 归属 |
|---|---|---|---|---|---|
| 1-11 | `2289377caa0a`(12-04) `2b412e8c39cb`(12-02) `59da67ddf68a`(11-28) `989c90c19572`(11-25) `eb7bdaca666b`(11-19) `e682da1b6261`(11-16) `cf6000dda4f8`(10-31) `9a594a5e59f7`(10-28) `daabd0fe2291`(10-25) `d10814291e89`(10-16) `66f41e424d41`(10-04) | 见左 | `github-actions[bot]` | `chore: update GKI kernel version data` | 上游 bot（非我们） |
| **12** | **`8351369f6f59`** | **2026-10-02T06:15:17Z** | **`elden-ci <ci@local>`** | **`ci: build TB322FC 6.6.118 with SUSFS (ReSukiSU)`** | **★ 我们的** |
| 13-25 | `efb0d342bae9`(10-01) `ded020abf482`(09-19) `bfff2cf63dfd`(09-16) `3a797c0056c1`(09-13) `aab85032e56f`(09-04) `46b00c2e9181`(09-01) `777e59557a94`(08-28) `cd513e1c9e7b`(08-25) `e9559df1dd13`(08-13) `544432d2d5c5`(08-07) `ca7b75d6caab`(07-25) `7c40ff3edd61`(07-22) | 见左 | `github-actions[bot]` | 同上 | 上游 bot |
| 26 | `80f8abac5299` | 2026-07-19T17:54:25Z | `Codex Build Lab <codex-build-lab@users.noreply.github.com>` | `TB322FC R2 sanitized public build mirror` | 上游（fork 起点） |

分支 `tb322fc-118`（head = 我们的提交，14 条）= `8351369` + 13 条 bot/起点提交；**除 `8351369` 外与 main 同源，无其他我方提交**。

判据（逐条，不用印象）：
1. **author 命中（弱）**：`elden-ci <ci@local>` 不是我们的邮箱（`xiaqinghuan@mail.ustc.edu.cn`/`xuqianhui1001@localhost` 见本仓 `git log --all --format='%ae'` 聚合，2058/376 条）。⇒ 单凭 author **不足以**认定。
2. **diff/subject 命中（强）**：该提交 = `modified .github/workflows/build.yml (+7-7)` + `added .github/workflows/tb322fc-118.yml (+32)`，内容为 `name: TB322FC R2 ReSukiSU 6.6.118 (SUSFS)`、`enable_susfs: true`、`sub_level: "118"` —— 与 `archive/topics/SUSFS-KERNEL-2026-10-02.md:81` 逐字同名的 workflow 对应；同提交把 `build.yml` 的 6.6.111 死硬编码改成按 `sub_level` 取 tag（通用化）。
3. **run id 命中（强）**：`gh api …/actions/runs/36972722387` → `{"name":"TB322FC R2 ReSukiSU 6.6.118 (SUSFS)","event":"workflow_dispatch","actor":"xiaquwan1001","conclusion":"success","created_at":"2026-10-02T06:15:55Z"}`，与归档文书 :60 的 run id **逐字相同**；该 workflow 历史 **total_count=1**（唯一一次运行就是我方账号触发）。
4. **时间/所有权命中**：fork `created_at = 2026-10-02T06:14:10Z`，比该提交早 **67 秒** ⇒ 这个 fork 就是为这次 SUSFS 构建当天建的（`permissions.admin=true`，owner = 我方账号）。
5. **patch 文件交叉匹配：阴性**。`patches/`、`patches-userland/`、`patches/upstream/` 里 `grep -rn "enable_susfs\|tb322fc-118"` = **0 命中**；本仓 `git log --all --author='xiaqinghuan\|xuqianhui\|Qianhui'` 也不含该 sha（该仓不是本仓 remote）。⇒ 归属靠判据 2/3/4，**不靠** patch 文件。

与上游差多少（`gh api repos/qianmingzi7-coder/…/compare/main...xiaquwan1001:main`）：
```
status=diverged  ahead_by=12  behind_by=11  total_commits=12
ahead 列表首条 = 8351369f6f59 ci: build TB322FC 6.6.118 with SUSFS (ReSukiSU)   ← 我方唯一实质提交
其余 11 条 ahead = bot 的 chore 提交（两边各自跑 bot，sha 不同 → 才形成 11 behind / 11 ahead）
```
⇒ **我方净贡献 = 1 个提交（2 个文件、±39 行）**；其余"分叉"是两侧定时 bot 各自生成的同题数据提交。上游仓同 description、`size=14768`、`pushed_at=2026-12-04T16:34:00Z`（比我们早 10 min，同一 bot 轮次）。

---

## §4 结论

**① 现在是否还在用？——不用于现行工作，但留了两条"活的尾巴"。**
依据：现行面零引用（`grep -rln "SUSFS\|ReSukiSU" TASKS/` = 0）；项目侧最后引用 = `archive/topics/SUSFS-KERNEL-2026-10-02.md:60/81`（2026-10-02，且该文件已归档）；唯一 dispatch 运行也停在 2026-10-02（§3 判据 3）；本地产物已删（`env-pass/build` 不在，`TASKS/G1.md:21`）。
尾巴一：仓仍在**我方账号下按定时器自跑**（`pushed_at=2026-12-04T16:44:35Z`、12-07 05:26 仍有 `Auto Trigger` 运行）——不是我们在用，但它持续往 `main` 推 bot 提交。
尾巴二：**产物仍可取**——`actions/runs/36972722387/artifacts` = `ReSukiSU_kernel-android15-6.6-118`，**65,490,924 B，`expired=false`**（创建 2026-10-02）。本地镜像已删 + `DEVICE/README.md:350` 仍记 U1 a 槽 root 用这颗 6.6.118 SUSFS 内核 ⇒ 要重刷 U1 的 Android root 态时，**这是唯一现存源**（GitHub 保留期到期即断）。

**② 我们的提交清单：1 条。**

| sha | 日期 | author | subject | 判据 |
|---|---|---|---|---|
| `8351369f6f595cdcb8e93452ab04a38631fda6e6` | 2026-10-02T06:15:17Z | `elden-ci <ci@local>` | `ci: build TB322FC 6.6.118 with SUSFS (ReSukiSU)`；`+32 .github/workflows/tb322fc-118.yml`、`+7-7 .github/workflows/build.yml` | diff/工作流名命中归档 :81（判据 2）+ run 36972722387 逐字命中归档 :60（判据 3）+ fork 创建早 67 s（判据 4）；author 非我方邮箱，**不作为判据** |

---

## §5 矛盾 / 缺失证据

- `updated_at`(2026-10-31) 早于 `pushed_at`(2026-12-04)：GitHub 语义差异（前者不含 push 事件），**非**数据冲突。
- 归档 `:54` 的 `boot-susfs-6.6.118-signed2.img`（sha256 `3fa5deab…`）与 `env-pass/build` 均已删 ⇒ **无法本地哈希复核 artifact 内容**（未下载，65 MB/需鉴权）。U1 a 槽"已 root"是台账值，本轮未上机读 `uname`（设备在 Linux）⇒ **未实证**。

## §6 复现命令

```bash
set -a && . ~/.config/pi-auto/tokens.env && set +a   # GH_TOKEN，不打印
G=repos/xiaquwan1001/tb322fc-r2-kernel-public-build
timeout -k 10 120 gh api $G --jq '{fork,parent:.parent.full_name,created_at,pushed_at,size}'        # §2 全量字段
timeout -k 10 120 gh api "$G/commits?sha=main&per_page=100" --jq '.[]|"\(.sha[0:12]) \(.commit.author.date) <\(.commit.author.email)>"'
timeout -k 10 120 gh api $G/actions/runs/36972722387 --jq '{name,event,actor:.actor.login,conclusion}'
timeout -k 10 120 gh api "repos/qianmingzi7-coder/tb322fc-r2-kernel-public-build/compare/main...xiaquwan1001:main" --jq '{status,ahead_by,behind_by}'
timeout -k 10 120 gh api $G/actions/runs/36972722387/artifacts --jq '.artifacts[]|"\(.name) \(.size_in_bytes) expired=\(.expired)"'
```

**通道状态**：`gh api` 全程可达（token 来自 `~/.config/pi-auto/tokens.env:GH_TOKEN`，`admin:true`）；未降级到 `git ls-remote`/clone。无凭据打印。
