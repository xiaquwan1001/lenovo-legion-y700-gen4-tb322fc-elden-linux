# Mobian CI 定因 lane B：salsa `xuqianhui/qcom-linux` 反复失败（pipeline 1229000 / 1229010）

2026-12-03 22:1x。**只读**：全程只有 `GET /api/v4/...`、`git fetch`（读）与本机 /tmp 复现；
**本轮零外发**（无 MR/issue/评论）、无 push、无仓内既有文件改动、未碰设备（无 ssh/adb/fastboot）、无 `git clone` 全仓。

项目：`xuqianhui/qcom-linux` = **120653**，分支 `mobian-sm8750-7.2`，sha `064079b8a8f0`。
`ci_config_path = mobian-ci.yml@Mobian-team/packaging-tools`（= Mobian 的**生成器**，产出 `generated-ci.yml` 再 include salsa-ci）。

## 0. 一句话

两条 pipeline **同因、同错行**：`gbp pull` 的 `git fetch` 在 salsa 侧 **60.5–60.8 s** 后返回 HTTP 504 ⇒ job 在 **fetch 阶段**死掉，**从未进入编译**。
旧定因（`archive/20261219-reports-old/mobian-ci-gbp-tags-rootcause-20261203.md`：无条件 `fetch --tags`）**仍成立**，但其中「`--depth=1` 不是解」那一条**已被新实测推翻**（见 §4）。

## 1. 总表

| pipeline | 子 pipeline | job id | job 名 | stage | status | allow_failure | 失败阶段 | 首错一行（原文） |
|---|---|---|---|---|---|---|---|---|
| **1229000** (12:44Z, 278 s) | — | 10766127 | generate-foreign-ci | prepare | success | false | — | — |
| | — | 10766128 | execute-foreign-ci (bridge) | trigger | failed | false | 子管线红 | —（下游 1229001 failed） |
| | 1229001 | 10766129 | **build** | build | **failed** | false | `gbp pull` → git fetch | `gbp:error: Error running git fetch: error: RPC failed; HTTP 504 curl 22 The requested URL returned error: 504` |
| | 1229001 | 10766130 | **build source** | build | **failed** | false | 同上 | 同上 |
| | 1229001 | 10766131 | test-build-any | test | success（90.7 s） | false | — | — |
| | 1229001 | 10766132 | test-build-all | test | success（93.0 s） | false | — | — |
| | 1229001 | 10766133–10766138 | lintian / test-uscan / autopkgtest / blhc / debrebuild / piuparts | test | skipped | false | 上游 build 红 ⇒ 不跑 | — |
| **1229010** (13:09Z, 249 s) | — | 10766208 | generate-foreign-ci | prepare | success | false | — | — |
| | — | 10766209 | execute-foreign-ci (bridge) | trigger | failed | false | 子管线红 | —（下游 1229012 failed） |
| | 1229012 | 10766238 | **build** | build | **failed** | false | `gbp pull` → git fetch | 同上一字不差 |
| | 1229012 | 10766239 | **build source** | build | **failed** | false | 同上 | 同上 |
| | 1229012 | 10766240/41 | test-build-any / all | test | success（81.8 / 80.9 s） | false | — | — |
| | 1229012 | 10766242–10766247 | 六个测试 job | test | skipped | false | 同上 | — |

两条 pipeline **job 集合完全相同**（i386 已因变量 `SALSA_CI_DISABLE_BUILD_PACKAGE_I386=1` 消失），失败 job 也一一对应。

## 2. 逐 job（trace 原文，每条 ≤25 行）

取法（可复跑，token 走 keyring，不落盘）：

```bash
TOK=$(secret-tool lookup server debian)
curl -sS -H "PRIVATE-TOKEN: $TOK" \
  https://salsa.debian.org/api/v4/projects/120653/pipelines/1229000/jobs
curl -sS -H "PRIVATE-TOKEN: $TOK" \
  https://salsa.debian.org/api/v4/projects/120653/jobs/10766129/trace -o build.log
```

### 2.1 10766129 `build`（1229000）— trace 行 414–426

```
$ chown -R 'salsa-ci:' ${WORKING_DIR}
$ gbp pull --ignore-branch --pristine-tar --track-missing
gbp:info: Fetching from default remote for each branch
gbp:info: Found detached head at '064079b8a8f097271f0969acfe4adb62330d27b9'
# [本地注解] 耗时 12:48:15.805 → 12:49:16.620 = 60.8 s（非 trace 原文）
gbp:error: Error running git fetch: error: RPC failed; HTTP 504 curl 22 The requested URL returned error: 504
fatal: expected 'packfile'
section_end:…:step_script
Running after_script
$ cd ${WORKING_DIR} / $ du -sh
4.0K	.
Uploading artifacts for failed job
ERROR: Job failed: exit code 1
```

判读：`gbp pull` 只有**一次** fetch 尝试就整体退出；`du -sh` = 4.0K ⇒ `debian/output/` 空，**orig tarball 都没导出**，`dpkg-buildpackage` 一次都没被调用。

### 2.2 10766130 `build source`（1229000）— trace 行 432–444

```
$ chown -R 'salsa-ci:' ${WORKING_DIR}
$ gbp pull --ignore-branch --pristine-tar --track-missing
gbp:info: Fetching from default remote for each branch
gbp:info: Found detached head at '064079b8a8f097271f0969acfe4adb62330d27b9'
# [本地注解] 耗时 12:47:47.907 → 12:48:49.489 = 60.5 s（非 trace 原文）
gbp:error: Error running git fetch: error: RPC failed; HTTP 504 curl 22 The requested URL returned error: 504
fatal: expected 'packfile'
ERROR: Job failed: exit code 1
```

### 2.3 10766238 `build`（1229010）— trace 行 414–426

```
$ gbp pull --ignore-branch --pristine-tar --track-missing
gbp:info: Fetching from default remote for each branch
# [本地注解] 耗时 13:12:49.245 → 13:13:49.923 = 60.7 s（非 trace 原文）
gbp:error: Error running git fetch: error: RPC failed; HTTP 504 curl 22 The requested URL returned error: 504
fatal: expected 'packfile'
ERROR: Job failed: exit code 1
```

### 2.4 10766239 `build source`（1229010）— trace 行 437–441

```
$ gbp pull --ignore-branch --pristine-tar --track-missing
gbp:info: Found detached head at '064079b8a8f097271f0969acfe4adb62330d27b9'
# [本地注解] 耗时 13:12:51.858 → 13:13:52.398 = 60.5 s（非 trace 原文）
gbp:error: Error running git fetch: error: RPC failed; HTTP 504 curl 22 …
```

**四次 504 的耗时 = 60.8 / 60.5 / 60.7 / 60.5 s** ⇒ 不是「慢慢超时」，而是 salsa 侧（GitLab workhorse/反向代理）对**单次 git 请求 60 s** 的硬闸；四个 job 撞在同一个闸上。

### 2.5 归类

| 失败模式 | 是否 | 依据 |
|---|---|---|
| **fetch/504/网络** | ✅ **唯一模式** | 4/4 失败 job 的首错 + 唯一环境错都是 `HTTP 504 … expected 'packfile'` |
| 交叉编译 | ✗（两条 pipeline 根本没编译） | `du -sh` = 4.0K；无 `CC`/`dpkg-buildpackage` 行 |
| 依赖安装 | ✗ | 无 `apt-get` 失败 |
| gbp/dpkg-buildpackage | ⚠ 载体：红在 `gbp pull` 这一步，但原因是它内部的 `git fetch` 撞 504 | `gbp:error: Error running git fetch` |
| 测试 | ✗ | `test-build-any` / `test-build-all` **success**；六个测试 job 是 `skipped`（被上游 build 红挡住） |
| 超时 | ✗（这两条） | job 时长 246 s / 219 s，远低于 3600 s |
| runner 资源 | ✗ | `salsa-runner-a.debian.net`（runner 792）online，`queued_duration` 1–7 s |

**两条 pipeline 是否同因**：**是**。同一 sha、同一批 job 名、同一首错行、同一 60.5–60.8 s 时序；差别只有时间戳（12:4x vs 13:1x）。两条都是「清空了 tag 之后（2015 个残留 tag）仍红」的重复采样。

### 2.6 「红在哪里停」的链条

```
[绿] generate-foreign-ci（18–34 s）：用 tree:0 稀疏克隆只取 debian/changelog，生成 generated-ci.yml
   → include  salsa-ci-team/pipeline/recipes/debian.yml（默认路径，因为 MOBIAN_CI_PIPELINE_TYPE 当时未设/未生效）
[绿] 子管线 clone（depth=1，38–49 s）
[绿] test-build-any / test-build-all（构建依赖解析，~90 s）
[红] build  / build source：gbp pull → gbp/scripts/pull.py L180 `repo.fetch(..., tags=True)`
      → salsa 侧 60 s 闸 → HTTP 504 → `fatal: expected 'packfile'` → gbp 退出 2
[不跑] lintian / test-uscan / autopkgtest / blhc / debrebuild / piuparts（6 个，全 skipped）
```

⇒ **不可继续点 = gbp 的 tag fetch**。在它之前全部绿，在它之后全部被挡（发布路径、lintian、autopkgtest 都被掐断）。

## 3. 本机复现（读操作，零外发；/tmp 内）

同一 fork、同一分支、干净空仓（`git init` + 只加 `origin`）：

| 命令 | 结果 | 说明 |
|---|---|---|
| `git fetch --depth=1 origin mobian-sm8750-7.2` | **74.7 s 成功**（另一次 3–5 s 量级，视负载） | runner 侧 38–49 s，同量级 |
| `git fetch origin`（无 refspec，= pull.py **L179**） | **2.84 s 成功** | 浅克隆不会被隐式加深 |
| `git fetch --tags origin`（= pull.py **L180**） | **504，63.6 s / 63.8 s（两次干净复现）** | 与 CI 的 60.5–60.8 s 同一闸 |
| `git fetch --depth=1 --tags origin` | **成功，74.3 s，取回 1165 个 tag** | ⇒ 见 §4，旧报告此条结论过期 |
| `git fetch --depth=1 origin tag upstream/7.2`（simple-ci 的内核特例写法） | **成功，秒级** | Mobian 已用这条绕开 |
| `git ls-remote --tags` 计数 | fork **2015** / 上游 `Mobian-team/devices/kernels/qcom-linux` **12069** | 上游 tag 多 6 倍却绿 ⇒ **tag 数量本身不是变量** |

⇒ A/B 落在**同一个仓、同一份本地对象**上：L179（2.8 s，绿）vs L180（63.6 s，504）⇒ 失败调用**就是 tags 那次 fetch**，与旧报告一致。

## 4. 旧定因复核：`archive/20261219-reports-old/mobian-ci-gbp-tags-rootcause-20261203.md`

| 旧结论 | 本轮判定 | 证据 |
|---|---|---|
| 根因 = `gbp pull` 无条件 `git fetch --tags`（pull.py L180） | ✅ **仍成立** | 同仓 A/B：`fetch origin` 2.8 s 绿 vs `fetch --tags origin` 63.6 s 504（§3） |
| 504 未消失、只是重试无效 | ✅ **仍成立** | 1229000 / 1229010 四次 job 全在同一行 504 |
| 删分支 / `tagOpt=--no-tags` 无效 | ✅ 一致 | 变量现在仍在（`GIT_CONFIG_*`），失败照旧 |
| 删 5007 个 tag 仍 504 | ✅ 一致 | 现在 2015 个 tag，照旧 504 |
| **「`gbp pull --depth=1` 也不是解，3 min 20 s 未完」** | ❌ **过期** | 现测 `git fetch --depth=1 --tags origin` **74.3 s 完成**（1165 tag）。旧数据取自删 tag 前（6172 tag）的仓，且当时是单次观测 |
| §6「上游 pipeline 绿是因为 linux-rebase 用了 `--depth=1`」 | ⚠ 需修正措辞 | 上游 `Mobian-team/.../qcom-linux` 的 `mobian-ci.yml` 路径在**自有命名空间**只跑 `linux-rebase`（job 10766553，174 s），**根本不跑 salsa-ci 的 build 组**——所以「上游绿」不能证明同路径可用 |

**新增事实（旧报告没有）**：设 `MOBIAN_CI_PIPELINE_TYPE=simple-ci` 后 pipeline **1229028 → 子 1229030 → job 10766350 `build-arm64-cross`**：
`status=failed`、`failure_reason=job_execution_timeout`、`duration=3605.8 s`，
trace 尾部：

```
CC [M] drivers/net/wireless/mediatek/mt76/mac80211.o
aarch64-linux-gnu-gcc: fatal error: Terminated signal terminated program cc1
make[8]: *** [scripts/Makefile.build:289: …mt76/mac80211.o] Error 1
make: *** [debian/rules:52: build-arch] Error 2
dpkg-buildpackage: error: debian/rules binary subprocess failed with exit status 2
WARNING: step_script could not run to completion because the timeout was exceeded.
ERROR: Job failed: execution took longer than 1h0m0s seconds
```

⇒ **504 已被 simple-ci 绕开**（trace 里没有任何 gbp/fetch，直接 `apt-get` → `dpkg-buildpackage … linux 7.2.15-1`），
**换成第二种失败：1 h job 超时**。原因可量化：`/usr/bin/make … -j2 olddefconfig` ⇒ runner 只给 **2 个编译 job**；
13:25:03→14:23:04 共 58 min 产出 **7836 个对象行（135 obj/min）**，超时时仍停在 `drivers/net/…`、`drivers/vfio` 一带，
按同速率外推整包需 **≈2.5–4 h**。项目 `build_timeout = 3600`（`GET /projects/120653`）。

## 5. 修复建议（按代价排序）

| # | 动作 | 代价 | 落在哪 | 能解决什么 | 残留风险 |
|---|---|---|---|---|---|
| 1 | **把项目 CI 超时 3600 → 14400**（Settings → CI/CD → Timeout，或 `PUT /projects/120653 build_timeout=14400`），再重跑 1229028 | 改 1 个设置，0 行代码 | **fork 侧**（本项目设置） | 让 `build-arm64-cross` 真正跑完（外推 2.5–4 h） | salsa 共享 runner 可能另有上限；`-j2` 下若超 4 h 仍需再想 |
| 2 | **确认 `MOBIAN_CI_PIPELINE_TYPE=simple-ci` 保持常开**（已在 120653 变量里） | 0（已设） | **fork 侧** | **504 消失**（已实测：10766350 进入编译） | 代价 = 失去 lintian/autopkgtest/uscan 等 6 个测试 job（simple-ci 只 build） |
| 3 | 若要走回默认 salsa-ci 路径（保留那 6 个测试 job）：让 `gbp pull` 带深度 | 改 1 行 CI 脚本 | **上游**（`Mobian-team/packaging-tools` 或 `salsa-ci-team/pipeline`；本仓 `ci_config_path` 不在自仓，**没有变量能注入**） | 治本，对所有 fork 生效 | `--depth=1` 仍有 ~74 s 的单次 fetch，慢但能过；需上游接受 |
| 4 | 给 `gbp` 本身加 `pull --no-tags` | 上游代码 + 回信 | **上游**（`agx/git-buildpackage`） | 内核仓场景根本不需要 tag | 周期长 |
| 5 | 换 `ci_config_path` 到自仓文件、include 上游模板后覆盖 build 的 script | 自建 CI 文件 + 跟进上游改动 | **fork 侧**（但要点“与上游生成器脱钩”的账） | 可立刻自己带 `--depth=1` | generate-foreign-ci 产出 `generated-ci.yml` 由**生成器**写死 include，覆盖要在自仓再包一层，维护成本高 |

**diff 草稿（不提交）**

3（上游最小改动，`ci/simple-ci.yml` 同款思路搬到默认路径，落在 `salsa-ci-team/pipeline` 的 build 脚本）：

```diff
--- a/recipes/debian.yml   (build 的 script 段, salsa-ci-team/pipeline)
+++ b/recipes/debian.yml
@@
-    - gbp pull --ignore-branch --pristine-tar --track-missing
+    # 内核仓的 tag 数上万，无深度的 tag fetch 会撞上服务端 60 s 闸
+    - if [ -f include/asm-generic/vmlinux.lds.h ]; then
+        gbp pull --ignore-branch --pristine-tar --track-missing --depth=1;
+      else
+        gbp pull --ignore-branch --pristine-tar --track-missing;
+      fi
```

4（gbp，`gbp/scripts/pull.py`）：

```diff
-    repo.fetch(rem_repo, depth=options.depth)
-    repo.fetch(rem_repo, depth=options.depth, tags=True)
+    repo.fetch(rem_repo, depth=options.depth)
+    if not options.no_tags:
+        repo.fetch(rem_repo, depth=options.depth, tags=True)
```

（正文规则见项目「外发策略」：任何上游补丁先走 `scripts/send-approval.sh --request`；本 lane 只出草稿。）

## 6. 一句结论 / 下一步

**504 这一层已解决**（`MOBIAN_CI_PIPELINE_TYPE=simple-ci` 已实测生效）；**下一步只做一件事：把项目 CI 超时从 1 h 调到 4 h 并重跑 pipeline 1229028**，用 10766350 的同一 job 验证 arm64 内核能否在 `-j2` 下编完；不要再去删 tag / 删分支 / 改 `tagOpt`（三项均已证伪）。

## 7. 复跑命令（全部只读）

```bash
TOK=$(secret-tool lookup server debian)   # 不 echo、不落盘
B=https://salsa.debian.org/api/v4/projects/120653
curl -sS -H "PRIVATE-TOKEN: $TOK" "$B/pipelines/1229000/jobs"        # 总表
curl -sS -H "PRIVATE-TOKEN: $TOK" "$B/pipelines/1229000/bridges"     # 子管线 1229001
curl -sS -H "PRIVATE-TOKEN: $TOK" "$B/jobs/10766129/trace"           # 首错
curl -sS -H "PRIVATE-TOKEN: $TOK" "$B/jobs/10766350"                 # simple-ci 超时
curl -sS -H "PRIVATE-TOKEN: $TOK" "$B"                               # build_timeout=3600
# 本机 A/B（§3，/tmp 内，不动工作树）
mkdir /tmp/simx && cd /tmp/simx && git init -q .
git remote add origin https://salsa.debian.org/xuqianhui/qcom-linux.git
git fetch -q --depth=1 origin mobian-sm8750-7.2     # 基线（74 s / 或秒级，视负载）
git fetch origin                                    # L179 → 2.8 s 绿
timeout -k 5 130 git fetch --tags origin            # L180 → ~63.6 s 504
timeout -k 5 200 git fetch --depth=1 --tags origin  # → 74 s 绿（1165 tag）
```
