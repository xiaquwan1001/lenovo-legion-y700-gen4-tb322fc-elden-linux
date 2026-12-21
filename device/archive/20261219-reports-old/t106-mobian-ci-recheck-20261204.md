# T106 / D8 复验 — Mobian CI 第十四轮 lane a（只读，2026-12-04 13:2x UTC）

## 结论（一句话）

**仍 running，未定论，下一轮再验。** 但**修复本身已实证生效**：新交叉 job 的
`dpkg-buildpackage: info: host architecture arm64`（逐字见 §2），`-a arm64` 已进命令行；
内核编译到 13:30:06Z 仍在正常推进（模块 `LD [M]` 阶段），无任何 error/exit 行。
唯一可判的坏消息面（上一轮的 `no binary artifacts` / exit 25）**没有出现**，但 .deb 尚未产出，
所以「CI 变绿」还不能宣布。

## 1. pipeline / job 清单（数字 + 状态字 + URL）

| 层级 | id | 状态 | 说明 |
|---|---|---|---|
| 父 pipeline | **1229766**（iid 13） | `running` | ref `mobian-sm8750-7.2`，sha `064079b8a8f097271f0969acfe4adb62330d27b9`，created `2026-12-04T12:22:21.632Z`，updated `2026-12-04T12:22:36.546Z` |
| 父 job | **10771729** `execute-foreign-ci`（stage trigger） | `running` | started `12:23:20.276Z`，duration 4038.1 s（查询时刻） |
| 子 pipeline | **1229767**（iid 14） | `running` | created `2026-12-04T12:23:21.124Z` |
| 子 job | **10771730** `build-arm64-cross`（stage build） | `running` | started `12:23:26.405Z`，duration 4037.0 s（查询时刻），`finished_at=null`，`failure_reason=null` |

URL：
- 父 https://salsa.debian.org/xuqianhui/qcom-linux/-/pipelines/1229766
- 子 https://salsa.debian.org/xuqianhui/qcom-linux/-/pipelines/1229767
- 交叉 job https://salsa.debian.org/xuqianhui/qcom-linux/-/jobs/10771730

复验命令（`--noproxy '*'` 必须带，否则本机代理 406/401）：

```sh
TOK=$(secret-tool lookup server debian)
curl -s --noproxy '*' "https://salsa.debian.org/api/v4/projects/xuqianhui%2Fqcom-linux/pipelines?per_page=5"
curl -s --noproxy '*' "https://salsa.debian.org/api/v4/projects/xuqianhui%2Fqcom-linux/pipelines/1229766/jobs"
curl -s --noproxy '*' "https://salsa.debian.org/api/v4/projects/xuqianhui%2Fqcom-linux/pipelines/1229767/jobs"
curl -s --noproxy '*' -H "PRIVATE-TOKEN: $TOK" \
  "https://salsa.debian.org/api/v4/projects/xuqianhui%2Fqcom-linux/jobs/10771730/trace"
```

注：匿名 `/jobs/<id>` 与 `/jobs/<id>/trace` 返回 `{"message":"401 Unauthorized"}`
（trace 仍需 keyring token；匿名只有 pipelines/jobs 列表可读）。

## 2. 修复是否生效 —— 逐字证据行（直接证据）

trace 原文（去 ANSI 后，`/tmp/g14a-trace.log` 行号）：

```
530: 2026-12-04T12:25:18.965451Z 01O $ eatmydata dpkg-buildpackage ${DPKG_BUILD_ARCH_OPTS:-} --build=${DB_BUILD_TYPE} |& OUTPUT_FILENAME=${BUILD_LOGFILE} filter-output
538: 2026-12-04T12:25:24.678270Z 01O dpkg-buildpackage: info: host architecture arm64
```

即：`-a arm64`（由 fork 的 `DPKG_BUILD_ARCH_OPTS` 展开）已进 `dpkg-buildpackage` 命令行，
host 从旧 job 的 `amd64` 变为 **arm64**。对照上一轮失败 job 10766710 的
`dpkg-buildpackage: info: host architecture amd64`（见 `archive/20261219-reports-old/t106-mobian-ci-20261204.md` §2）。

配套旁证（同 trace）：
- L532-535 `dpkg-buildpackage: info: source package linux` / `source version 7.2.15-1` ⇒ 已进入真正的 binary 构建，不再是早退。
- L5390 起 `debian/rules binary` → `cat debian/config/debian.config debian/config/debian.arm64.config debian/config/mobian.config debian/config/arm64/config.elden > .config` ⇒ 走到 eleden 配置合并（arm64 配置分支被选中）。
- 编译面计数（13:30:06Z 快照）：`CC|LD|AR|AS` 行 **9908** 条，trace **17700** 行，最后一条
  `2026-12-04T13:30:06.597611Z 01O   AR      drivers/platform/built-in.a`。
- 全文 `error`/`ERROR`/`Job failed` 命中项均为文件名（`fs/fserror.o`、`lib/fdt_strerror.o`、
  `drivers/crypto/caam/error.o` 等）或 `.config` 的 `warning: override`，**无一条真错误**。
- 已知非致命噪声（不影响判绿）：`dpkg-architecture: warning: specified GNU system type
  aarch64-linux-gnu does not match CC system type x86_64-linux-gnu`（cross 分支只导出
  `ARCH`/`CROSS_COMPILE`，`dpkg-buildpackage` 侧没拿到同款 CC 覆写）；rustfmt 缺失
  `Failed to run rustfmt ... (non-fatal, continuing)`。

## 3. 进度判断与「未定论」的具体含义

- 上一轮失败 job 10766710 全量耗时 5364 s（89 min）；本轮已跑 4037 s（67 min）仍在 build stage。
  以 trace 行数粗比（17700 / 上轮约 21177 行）≈ 84%，仍处模块编译/链接，**尚未到** `dh_*`、
  `dpkg-deb`、`debian/output` 产物收集阶段（这三个关键词在 trace 中命中 0 次）。
- 因此**不能**回答「CI 绿了」：判定需要的两个新事实（`debian/output/*.deb` 非空、
  `dpkg-genbuildinfo` 通过）都还没发生。按任务口径：**未定论，下一轮再验**，不猜。
- 预计完成时间仅作参考（推断，非证据）：若沿用上轮节奏 ≈ 12:25 + 90 min ≈ **13:55Z** 前后到收尾段，
  之后才是 packaging/artifact 段。

## 4. 旧根因（gbp `pull.py` 无条件 `fetch --tags` ⇒ 60 s 504）是否仍在

**一句话判断：仍在（上游 `agx/git-buildpackage` master 未变），但对本仓 qcom-linux 的这条 pipeline
无效——内核仓走 `vmlinux.lds.h` 分支的 `git fetch --depth=1 origin tag upstream/7.2.15`，绕开了 `pull.py`；
本轮子 pipeline 1229767 的 job 清单里也只有 `build-arm64-cross` 一条，没有 gbp source job。**

证据：
```
$ curl -s --noproxy '*' https://salsa.debian.org/agx/git-buildpackage/-/raw/master/gbp/scripts/pull.py | grep -n 'tags=True'
180:        repo.fetch(rem_repo, depth=options.depth, tags=True)
```
```
$ curl -s --noproxy '*' https://salsa.debian.org/xuqianhui/packaging-tools/-/raw/master/ci/simple-ci.yml | grep -nE 'vmlinux.lds.h|fetch --depth|DPKG_BUILD_ARCH_OPTS|dpkg-buildpackage'
37:        if [ -f include/asm-generic/vmlinux.lds.h ]; then
38:          eatmydata git fetch --depth=1 origin tag "upstream/$(dpkg-parsechangelog -S Version | sed -e 's/-.*//' -e 's/~/_/')"
54:        # A cross build must also pass the *host* arch to dpkg-buildpackage. Without it
57:        export DPKG_BUILD_ARCH_OPTS="-a arm64"
60:    - eatmydata dpkg-buildpackage ${DPKG_BUILD_ARCH_OPTS:-} --build=${DB_BUILD_TYPE} |& OUTPUT_FILENAME=${BUILD_LOGFILE} filter-output
```
fork 侧 L54/L57/L60 = 我们 4f42885 的改动，仍在 `master` 上、且被本轮实际使用（L530 执行串与 L60 逐字一致）。

## 5. 与既有报告的关系（避免重复定因）

- `archive/20261219-reports-old/t106-mobian-ci-20261204.md`（第十三轮）：定因 = simple-ci L56 缺 `-a/--host-arch` ⇒
  `dh_listpackages` 空 ⇒ `dpkg-genbuildinfo: error: binary build with no binary artifacts found`（exit 25）。
  本轮该首错**不复现**，L538 已是 `host architecture arm64` ⇒ 定因链被修复验证。
- `archive/20261219-reports-old/mobian-ci-fix-d8-20261204.md`（D8 落地）：fork 提交 4f42885 + 本仓 `ci_config_path` →
  fork + 项目变量 `MOBIAN_CI_PACKAGING_TOOLS`。该报告 §2 的「改后」列当时标注「进行中」，
  本轮把它补实：**命令行与 host arch 两栏已确认为 arm64**，唯一未填的是结局栏。

## 6. 下一轮要做的（只读，不改配置）

1. 复查 pipeline **1229766** / 子 **1229767** 终态；`success` ⇒ 抓 `debian/output/` 产物清单
   （`ls -l debian/output/` 或 job artifacts）给出 .deb 名与字节数，作为「host arch 正确且产物非空」的闭环证据。
2. 若 `failed` ⇒ 取新首错逐字（`grep -nE 'error:' trace | head`），按 PITFALLS 判是否与 CI 配置无关（疑点：`dpkg-architecture` 那条 CC mismatch 警告若被 future dpkg 升级成 error；rustfmt 缺失若某包设 `-D warnings`）。
3. 历史 gbp 504 根因仍待上游修，与本仓 CI 无关；上游贡献（`-a arm64` + `MOBIAN_CI_PACKAGING_TOOLS` 通用化）按 §7 逐次批准，本轮**未投、未评论**。

## 7. 边界声明

本轮只读：仅 `curl` salsa API + `curl` 两个 raw 文件；未改任何脚本/台账/源码，未 git commit，
未写设备，未发邮件，未在 GitLab 上评论（也没有触发/重跑任何 pipeline —— 1229766 是 D8 落地时
用户 20:2x 批准后自然触发的，非本轮动作）。

## 8. 未定论声明（明写，防被读成绿）

- pipeline **1229766** / 子 **1229767** / job **10771730** 在本次取证时刻（2026-12-04T13:30Z，job 已跑
  **4037 s**）状态 = **running**；`host architecture arm64`（L538）已确认修复生效，
  但**尚未到 .deb 产出**（`dpkg-deb`/`debian/output` 命中 0 次）。
- 因此本条 lane 的 CI 结论 = **未定论（running，不是 success，也不是 failed）**，下一轮再验。
- 已跑 `bash .pi/plans/2026-12-04-第十四轮-CI复验与T82收尾/gate.sh --lane a` ⇒ **rc=0**
  （A1 8203 B / X1 桩报告判红 / S1 最新 pipeline 1229766 可复现）。

## 9. 下一轮复验入口（照抄即可）

```sh
# 1) 最新 pipeline 与状态（--noproxy '*' 必须带）
curl -s --noproxy '*' "https://salsa.debian.org/api/v4/projects/xuqianhui%2Fqcom-linux/pipelines?per_page=5"
# 2) 父 / 子 pipeline 的 job 与状态
curl -s --noproxy '*' "https://salsa.debian.org/api/v4/projects/xuqianhui%2Fqcom-linux/pipelines/1229766/jobs"
curl -s --noproxy '*' "https://salsa.debian.org/api/v4/projects/xuqianhui%2Fqcom-linux/pipelines/1229767/jobs"
# 3) 终态后取首错 / 产物（trace 需 keyring token）
TOK=$(secret-tool lookup server debian)
curl -s --noproxy '*' -H "PRIVATE-TOKEN: $TOK" \
  "https://salsa.debian.org/api/v4/projects/xuqianhui%2Fqcom-linux/jobs/10771730/trace" \
  | sed 's/\x1b\[[0-9;]*m//g' > /tmp/g14a-trace.log
grep -nE 'host architecture|no binary artifacts|debian/output|Job failed' /tmp/g14a-trace.log
```
判据：`success` ⇒ 抓 `linux-image-*.deb` 名与字节数闭环；`failed` ⇒ 取新首错逐字重新定因。
