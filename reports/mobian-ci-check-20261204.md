# Mobian CI 定期检查 — 2026-12-04

对象 = salsa `xuqianhui/qcom-linux`（project id **120653**，分支 `mobian-sm8750-7.2`）。
全部只读（GET API / raw），**零外发、零设备写、零 git push、零写 API**。

## 0. 取证命令（每个数字可复跑）

```bash
TOK=$(secret-tool lookup server debian)
# pipeline 清单
curl -sS --max-time 30 -H "PRIVATE-TOKEN: $TOK" \
  'https://salsa.debian.org/api/v4/projects/120653/pipelines?per_page=10'
# bridge → 子 pipeline 1229030
curl -sS --max-time 30 -H "PRIVATE-TOKEN: $TOK" \
  'https://salsa.debian.org/api/v4/projects/120653/pipelines/1229028/bridges'
# 子 pipeline job 表
curl -sS --max-time 30 -H "PRIVATE-TOKEN: $TOK" \
  'https://salsa.debian.org/api/v4/projects/120653/pipelines/1229030/jobs?per_page=100'
# trace 尾部（本地已存 /tmp/trace_10766710.txt，1.8 MB）
curl -sS --max-time 80 -H "PRIVATE-TOKEN: $TOK" \
  'https://salsa.debian.org/api/v4/projects/120653/jobs/10766710/trace'
```

## 1. 现态表

| pipeline | job | status | 首错一行（trace 原文） |
|---|---|---|---|
| 1229028（bridge `execute-foreign-ci` 10766338）→ 子 **1229030** | **10766710 `build-arm64-cross`** | failed（2026-12-03T16:27:50Z，历时 5369 s） | `dpkg-genbuildinfo: error: binary build with no binary artifacts found; .buildinfo is meaningless` |
| 1229028 | 10766337 `generate-foreign-ci`（prepare） | success | — |
| （对照，默认 salsa-ci 路径）1229000 / 1229010 | build / build source | failed | `RPC failed; HTTP 504 curl 22`（2026-12-03 已定因） |

注：1229028 走的是 `MOBIAN_CI_PIPELINE_TYPE=simple-ci` 路径，子 pipeline 里**只有** `build-arm64-cross` 一个 job（`build-arm64` 只在我方命名空间跑、`build-source` 未生成）；**没有**再出现 `build`/`build source` 的 504。

## 2. 是否仍同一 504？—— **否，换错了（新事实）**

- fetch 阶段已**完全通过**：simple-ci 的内核特例（`git fetch --depth=1 origin tag upstream/<ver>`，`packaging-tools ci/simple-ci.yml` L34-42）生效，504 不再出现。
- job 真实跑完 **87 分钟编译**（`dpkg-buildpackage --build=binary`，source `linux 7.2.15-1`，trace L532–L21166），make 阶段零错误，一路到 `LD [M]` 收尾。
- 死点在**打包收尾**：`debian/rules binary-arch` 里 `for package in $(shell dh_listpackages)` 的列表为**空**（trace L21152：`for package in ; do \`），一个 .deb 都没产出 ⇒ `dpkg-genbuildinfo --build=binary` 报 "no binary artifacts found"（trace L21165）退出码 25。
- 空列表的直接原因（trace 证据）：
  - L531：`eatmydata dpkg-buildpackage --build=${DB_BUILD_TYPE}` —— **没有 `-a arm64`**；
  - L538：`dpkg-buildpackage: info: host architecture amd64`（buildinfo 也叫 `linux_7.2.15-1_amd64.buildinfo`）；
  - `debian/control` 两个二进制包均为 `Architecture: arm64`（raw `debian/control` @064079b8，L22/L33）⇒ host=amd64 时 `dh_listpackages` 过滤后为空。
  - 而 simple-ci L51-55 只 `export ARCH/CROSS_COMPILE` 并装 `gcc-aarch64-linux-gnu`，**没有导出 `DEB_HOST_ARCH` / 不传 `-a`** ⇒ kbuild 照 arm64 编译，但 debhelper 面仍以为是 amd64 宿主。
- 定因：**Mobian `simple-ci.yml` 的 `build-arm64-cross` job（L85-93 + L51-56）对 `Architecture: arm64` 的内核包不成立** —— 缺 `-a arm64`（或 `DEB_HOST_ARCH=arm64`）。这是 CI 基建新缺口，与 504 根因无关。

## 3. 两条规避面核对（只读）

| 面 | 有/无 | 证据 | 结论 |
|---|---|---|---|
| ① packaging-tools 生成器有无 gbp/构建参数透传变量（`SALSA_CI_GBP_PULL_ARGS` 类） | **无专用变量**；但有通用透传 | `Mobian-team/packaging-tools` raw `mobian-ci.yml` @master（170 行）：variables 段（L7-10）只有 `MOBIAN_CI_IMAGES_BASE` 等；trigger 段 `forward: pipeline_variables: true`（L144-145、L166-167） | 项目级 CI 变量会传进子 pipeline，但 `simple-ci.yml` 的 `dpkg-buildpackage`（L56）不读任何透传 args ⇒ 现状**无法**从项目变量注入 `-a arm64`；需对方改 simple-ci（或我方 fork 自带 CI 配置） |
| ② 上游 `agx/git-buildpackage` `pull.py` 是否已加 `--no-tags` | **无** | salsa raw `gbp/scripts/pull.py` @master L180 仍为 `repo.fetch(rem_repo, depth=options.depth, tags=True)`（与 2026-12-03 读数一致，未变） | 默认 salsa-ci 路径的 504 根因仍在上游未修；simple-ci 特例只对内核 source 构建绕开 |

## 4. 下一步建议（≤3 条）

1. **本机自证**：按 trace 证据在本地复现「`dpkg-buildpackage` 无 `-a` ⇒ `dh_listpackages` 为空」判定（一次性实验，不阻塞）；确认后新根因即可写入台账。
2. **issue 草稿改投递对象**：原备料（504/`--no-tags`）仍对 `agx/git-buildpackage`/`salsa-ci-team/pipeline` 有效；**新增**一条给 `Mobian-team/packaging-tools`：simple-ci `build-arm64-cross` 缺 `-a arm64`/`DEB_HOST_ARCH`，arm64-only 包（内核）必空列表失败。两者均**待用户批准后外发**。
3. 我方可先行自查项（不外发）：fork `debian/rules` 的 `ifneq (,$(filter cross,$(DEB_BUILD_PROFILES)))` 分支（rules L15-18）在无 `cross` profile 时从不触发——若对方修 simple-ci 传 profile 则自动受益；亦可考虑在我方仓库改用自带 CI 配置彻底脱离该 job（改动面大，先问用户）。

## 5. issue 草稿（备料，**待用户批准后外发**）

> 投递对象：`Mobian-team/packaging-tools`（issue；若对方指路 salsa-ci 再转）

标题：simple-ci `build-arm64-cross` fails for arm64-only packages (kernel): empty `dh_listpackages`

正文（≤15 行）：

- 现态：foreign-namespace kernel repo（`Architecture: arm64`-only 的 `linux-image-*`/`linux-headers-*`）走 `MOBIAN_CI_PIPELINE_TYPE=simple-ci`，`build-arm64-cross` 编译 87 min 全绿后死于收尾：
  `dpkg-genbuildinfo: error: binary build with no binary artifacts found; .buildinfo is meaningless`（job <id>，pipeline <id>）。
- 根因：`ci/simple-ci.yml` 的 cross 分支只 `export ARCH/CROSS_COMPILE` 并装交叉 gcc，`dpkg-buildpackage --build=${DB_BUILD_TYPE}` **未传 `-a arm64`**（也未 `export DEB_HOST_ARCH`）⇒ host arch 仍是 amd64，`dh_listpackages` 把 arm64-only 包过滤成空，`for package in $(shell dh_listpackages)` 一次都不执行 ⇒ 无 .deb ⇒ genbuildinfo 报错。
- 复现：任一 `Architecture: arm64`-only 包 + 项目变量 `MOBIAN_CI_PIPELINE_TYPE=simple-ci`；amd64 runner 上 trace 里可见 `host architecture amd64` 与空 `for package in ; do`。
- 修法 A：cross 分支里 `dpkg-buildpackage -a arm64 …`（或 `export DEB_HOST_ARCH=arm64`）。
- 修法 B（我方侧可同步做）：内核 `debian/rules` 在 `DEB_HOST_ARCH != DEB_BUILD_ARCH` 时自行 export `DEB_BUILD_PROFILES += cross` 并按 host arch 过滤——但根治在 A。

（外发时补 pipeline id 1229030 / job id 10766710 与 trace 摘录两行。）

## 6. 声明

本轮**零外发**（无邮件/MR/issue/评论/push，无 POST/PUT API），**零设备写**（无 ssh/adb/scp），未改 `patches/upstream/**`、`TASKS/UPSTREAM.md`、`G1.md`、`G2.md`，未跑 `vk-identity.py`；token 仅经 `secret-tool` 进 shell 变量、未落盘。
