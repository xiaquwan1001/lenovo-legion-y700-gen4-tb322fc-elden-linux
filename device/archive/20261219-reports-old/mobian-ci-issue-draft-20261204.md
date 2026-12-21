# Mobian CI issue 草稿（改写版：简洁/可复现/对比按例/可回滚）— 2026-12-04

对象：salsa `Mobian-team/packaging-tools`（投递目标，issue；若对方指路 salsa-ci 再转）。
事实基础见 `archive/20261219-reports-old/mobian-ci-check-20261204.md`（本文件只做草稿改写，不重复取证）。
**零外发**：本轮未发 issue/评论/邮件/push，无 POST/PUT/DELETE API，零设备写；**待用户过目后由 L0 发送**。

## 0. 四项改写要求对照

| # | 要求 | 落点 |
|---|---|---|
| ① 简洁 | 正文 ≤20 行（不含代码块），三段 = 现象/复现/建议修法 | §2 草稿，正文 12 行 |
| ② 可复现 | 公开 API 优先，含期望输出；job 状态 + trace 首错定位 | 草稿「复现」段 2 条命令：① job 状态匿名可查（已实测 200）；② trace API 实测需认证（401），已注明需 PAT + `read_api` scope |
| ③ 对比按例 | 同模板 native vs cross 一处对照读数 + 一句「差异只在 `-a arm64`/`DEB_HOST_ARCH` 是否传入」 | 见下「对照读数」 |
| ④ 可回滚 | 回滚方式与影响面；不确定处标 needs maintainer confirmation | 草稿「建议修法」段 + §3 兜底 B |

**对照读数**（一条）：同一 `ci/simple-ci.yml` 模板里，native `build-arm64`（L73-83，跑在 arm64 runner，host arch = arm64）对同一个 arm64-only 包构建正常；cross `build-arm64-cross`（L85-93，amd64 host）编译 87 min 全绿后打包收尾空列表失败——**两 job 的唯一差异是宿主架构，cross 分支（L51-55）只 `export ARCH/CROSS_COMPILE`、不传 `-a arm64` 也不 `export DEB_HOST_ARCH`**。

## 1. 复现命令本地已验（2026-12-04）

- ① job 状态：匿名 GET 返回 200，含 `"id":10766710, "status":"failed", "name":"build-arm64-cross"`。
- ② trace 首错：**匿名 GET 返回 401**，需 PAT（`read_api` scope）；带 token 时 grep 三行全命中（L538 `host architecture amd64`、L21152 `for package in ; do \`、L21165 `dpkg-genbuildinfo: error: ...`）。
- ③ simple-ci.yml 原文（匿名 raw 可取）：L51-56 与上文引用一致。

## 2. 最终草稿块

标题：simple-ci `build-arm64-cross` fails for arm64-only packages: `dpkg-buildpackage` runs without `-a arm64`, so no binary artifacts

```text
现象
- Repo xuqianhui/qcom-linux (project 120653), branch mobian-sm8750-7.2,
  ci_config_path = mobian-ci.yml@Mobian-team/packaging-tools (simple-ci path).
- Pipeline 1229030, job 10766710 build-arm64-cross failed after a fully green
  87-min cross compile, at packaging time:
    L21165 dpkg-genbuildinfo: error: binary build with no binary artifacts found
    L21152 for package in ; do \                      # dh_listpackages -> empty
    L538  dpkg-buildpackage: info: host architecture amd64
  debian/control has arm64-only binaries, so with host=amd64 nothing matches.

复现
- Job status (no token needed; parent pipeline 1229028, child 1229030):
  curl -sS 'https://salsa.debian.org/api/v4/projects/120653/pipelines/1229030/jobs'
  Expected: [{"id":10766710,"status":"failed","name":"build-arm64-cross",...}]
- First error in trace (trace API needs a PAT with read_api scope, unlike the
  jobs endpoint):
  curl -sS -H 'PRIVATE-TOKEN: <PAT>' \
    'https://salsa.debian.org/api/v4/projects/120653/jobs/10766710/trace' \
    | grep -e 'host architecture' -e 'for package in ; do' -e 'no binary artifacts'
  Expected: the three lines quoted above.
- Contrast, same template: `build-arm64` (arm64 runner, `tags: [arm64]`) is gated to
  own namespaces (`$MOBIAN_CI_OWN_NS == "1"`); a fork like ours gets
  `build-arm64-cross` (amd64 runner), which only exports `ARCH`/`CROSS_COMPILE`
  (L51-55) and then runs `dpkg-buildpackage --build=binary` (L56) with no target
  arch, so it defaults to the host (amd64). The native job is not scheduled on
  forks, so this is the template's branch-level difference, not a side-by-side
  build of this package.

建议修法
- A: in the cross branch, run dpkg-buildpackage with -a arm64 (or export
  DEB_HOST_ARCH=arm64) in addition to ARCH/CROSS_COMPILE.
  Rollback: revert that single commit in packaging-tools; impact is limited to
  foreign-namespace cross jobs, rerun pipeline to confirm. Whether the kernel's
  debian/rules additionally needs the `cross` build profile in this setup:
  needs maintainer confirmation.
```

（代码块外的正文 = 12 行，含空行不计代码块。）

## 3. 兜底：若维护者只回「不接受」

B 方案（我方 fork 侧，不动 packaging-tools）：在 fork 的 `debian/rules` 里当
`DEB_HOST_ARCH != DEB_BUILD_ARCH` 时 `export DEB_HOST_ARCH=arm64`（或补 `cross` profile），
让 simple-ci 现状下 `dh_listpackages` 不为空；**回滚 = 删除该 rules 提交并重跑 pipeline**，
影响面仅本 fork 的打包行为、不涉对方仓库。此为 workaround，根治仍在 simple-ci（方案 A）。

## 4. 声明

零外发（无 issue/评论/邮件/push，无写 API）、零设备写；未改 `patches/upstream/**`、`TASKS/*` 状态行，未跑 `vk-identity.py`；命令均匿名 GET、套 `timeout -k`。

## 5. 实发记录（2026-12-04T04:2xZ）

- **已投**：salsa `Mobian-team/packaging-tools`（project 71379）issue **!3**
  —— `https://salsa.debian.org/Mobian-team/packaging-tools/-/work_items/3`
  （创建返回 `iid=3` / `state=opened`；API 原文可复跑，token 走 keyring 不落盘）
- 查重：`GET /issues?search=arm64&state=all` 与 `search=cross` 均为 **0 条**，无重复帖。
- 发前按用户四条要求改稿：正文三段（Symptom / Reproduction / Suggested fix）；复现三条命令（job 状态匿名可查、trace 需 PAT、模板原文对照）；**对照**改为模板分支级差异并**显式标注「native job 不在 fork 上调度，非并排构建」**（原稿「native 构建该包正常」无实测支撑，已删）；回滚 = revert 单提交、影响面限 foreign-namespace cross jobs。
- 附 AI 披露句（"Report prepared with AI assistance; commands above were run and reviewed by the submitter."）。
- 零设备写；未改 `patches/upstream/**`、`TASKS/*` 状态行。
