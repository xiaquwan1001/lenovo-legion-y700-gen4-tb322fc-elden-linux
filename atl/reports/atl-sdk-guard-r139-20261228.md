# ATL r139：方案 C（r74/0002 guarded）并入常驻链 + 16 枚语料复跑 + `--sdk-int` 探针 + 上游化备料（**已完成；2 枚 APK 输入缺失未证实**）

> 任务：taskboard `t-20261228-b240b1`（来源 `atl/reports/atl-r74-0002-triage-20261228.md`、
> `atl/reports/atl-gap-audit-r138-20261228.md`）。
> 纪律：**host-only**（GUI 只走 `vscreen` headless profile `lob-remake`）；**零设备动作、零外发**
> （未 push / 未建改 MR / 未评论 / 未发邮件）；未改历史报告/历史前缀原件（r138 `prefix-cumulative` jar sha
> `f2ccc465…` 复测未变，r139 jar `a6523f18…`）。
> 说明：本报告替代 2026-12-28 15:03 的中间版（磁盘清理通告暂停时的 3/16 版本）；`matrix-partial-3of16.tsv`
> 保留为该暂停点的小件快照。

## 0. 数字结论（先说结论）

| 项 | 读数（实测/查证） | 证据 |
|---|---|---|
| 0002 guarded 补丁入库 | **完成**：`atl/api-impl/patches/atl-r74-20261210/0002-resources-sdk-from-targetSdk.patch` 原位更新为 guarded 综合补丁（①minSdk≥14 才用 targetSdk 抬 `RESOURCES_SDK_INT` ②`--sdk-int` 分支 `resourcesSdkTmp = SDK_INT_tmp`） | 补丁文件；`atl/api-impl/drafts/atl-upstream-20261228-r139-sdk-guard/{upstream-master-sdk-guard.patch,delta-vs-r138-unguarded.patch}` |
| 常驻链/清单更新 | **完成**：`local-gap-manifest.tsv` 27 行（`atl-r74-20261210-0002` checks 含 guarded 标记 `if (SDK_INT_tmp >= Build.VERSION_CODES.ICE_CREAM_SANDWICH)`，required=18/apply=6 不变）；`gap-chain.list` 5 枚不变；`atl-api-impl-patch.sh` 默认链无需改映射 | `atl/api-impl/patches/{local-gap-manifest.tsv,gap-chain.list}` |
| 审计自检/门/默认链 dry-run | **PASS**：`--self-test` **PASS=9 FAIL=0**（含 C9 阴性：只有 unguarded 0002 的树必红并点名 `atl-r74-20261210-0002`）；`--gate` 对 r138 树正确 FAIL（missing_ids=`atl-r74-20261210-0002`）；`atl-api-impl-patch.sh --dry-run`（nits 树）默认链 5 枚全可打 rc=0 | `device/out/atl-coverage-r139-20261228/{selftest-audit.log,gate-r139.log,patch-chain-dryrun.log}` |
| r139 常驻前缀重建 | **完成**：`device/out/atl-coverage-r139-20261228/prefix-cumulative`（nits 树按 manifest apply=yes 全链重打 + meson/ninja 全量 144 步）；构建后 `--gate` **PASS**（rows=27 required=18 missing_required=0）；源树与 r138 树差异仅 `Build.java`；jar sha `a6523f18…` | `device/out/atl-coverage-r139-20261228/{audit-after-build.tsv,prefix-artifacts.sha256,prefix-vs-base.diff,ninja.log}` |
| `--sdk-int` 分支修复读数 | **PASS 4/4（FAIL=0）**：guarded default `sdk_int=14 resources_sdk_int=29`；`--sdk-int 20` **`20/20`**（修撕裂）；`--sdk-int 9` `9/9`；r138 基线对照 `--sdk-int 20` **`20/9`**（旧撕裂复现） | `atl/reports/artifacts/atl-sdk-guard-r139-20261228/sdk-int-check.log`；运行产物 `device/out/atl-sdkint-probe-20261228/check.log` |
| 16 枚语料复跑 | **14/16 实测 + 2 枚 `missing`（APK 输入缺失）**：14 枚中 strict `ran_ok` = **11/14**（multitouch 回 `5-window/ran_ok`、flower 保持 `ran_ok`、demo/gd 不回归、glmark2 缺 minSdk 走 pre-14 档仍 `ran_ok`、unity/oculus×2 维持原失败档）；`spic-v1.4.0` 与 `Moonlight.V+.12.14.18` 两枚 APK 在复跑期间从盘上消失（`device/out/apk/` 整目录被外部清理删除，~15:21）⇒ r139 **无实测读数（未证实）** | `device/out/atl-coverage-r139-20261228/{matrix.tsv,runlog.txt,runs/}`；小件 `atl/reports/artifacts/atl-sdk-guard-r139-20261228/matrix-full-16of16.tsv` |
| strict 目标对比（12/16） | r138 基线 **11/16**；r139 实测 14 枚内 **11/14**（= r138 11 枚中 10 枚 + multitouch +1，spic 不在实测内）；**12/16 未证实**：仅当 `spic-v1.4.0`（minSdk 26，走 ge-14 分支，与 r138 同代码路径）不回归时成立；`Moonlight` 按 strict 定义（`signal=1`）即使跑也 0 | 本报告 §3 |
| 上游化备料 | **完成（零外发）**：`atl/api-impl/drafts/atl-upstream-20261228-r139-sdk-guard/{README.md,RATIONALE.md,MR-DESCRIPTION-DRAFT.md,upstream-master-sdk-guard.patch,delta-vs-r138-unguarded.patch}`；未 push/未建改 MR/未评论/未发邮件 | §5；该目录文件 |
| 历史证据/前缀原件 | **未改**：r138 `prefix-cumulative` jar sha 复测 `f2ccc465…` 未变；r138/r137 历史报告与 r74 triage/原型未改 | §6 |
| 残留进程 | `ps -eo comm \| grep -cx android-translation-layer` = **0**（收尾实测） | §6 |
| 上机 | **未上机**（全部宿主 x86-64 + vscreen headless） | §6 |

---

## 1. 方案 C 落地：guarded 0002 并入常驻链

### 1.1 改动面（均在本任务范围）

| 文件 | 变更 |
|---|---|
| `atl/api-impl/patches/atl-r74-20261210/0002-resources-sdk-from-targetSdk.patch` | 原位更新为 guarded 综合补丁（相对 nits 上游树，`Build.java` + `EarlyPackageParser.java`；在 r138 原 0002 基础上并入：`SDK_INT_str` 分支 `resourcesSdkTmp = SDK_INT_tmp;`；`SDK_INT_tmp >= ICE_CREAM_SANDWICH` 才抬资源 SDK，否则 `resourcesSdkTmp = SDK_INT_tmp`） |
| `atl/api-impl/patches/local-gap-manifest.tsv` | `atl-r74-20261210-0002` 的 `checks` 增 guarded 树标记（置首，保证幂等跳过只在 guarded 树生效）；行数/required/apply 计数不变（27/18/6） |
| `atl/api-impl/patches/gap-chain.list` | 注释标注 0002 为 guarded 形态；链仍 5 枚 |
| `atl/api-impl/scripts/atl-local-gap-audit.sh` | 自检合同同步：C7 增「0002 链文件为 guarded 形态」断言；新增 C9 阴性对照（假树只有 unguarded 0002 ⇒ 必红点名 `atl-r74-20261210-0002`） |
| `atl/api-impl/scripts/atl-api-impl-patch.sh` | **无净改动**（r138 既有默认链机制可直接用） |

> 设计取舍：选**原位更新 0002**（保持单一规范补丁、`--dry-run` 可一次性重放全链，上游 MR 直接取该文件）；未新增 0003。

### 1.2 验证读数（原样）

```text
$ bash atl/api-impl/scripts/atl-local-gap-audit.sh --self-test
  ok:   C1 POS：阳性夹具（全 required 检查命中）missing_required=0
  ok:   C2 NEG：树缺 r69 标记 ⇒ absent 且 missing_required=1（含 atl-gap-r69-20261209）
  ok:   C3 NEG：dex 缺 parseTargetSdkInt ⇒ 点名 atl-r74-20261210-0002（missing=1）
  ok:   C4 NEG：前缀缺 zlib-r86.cfg ⇒ 点名 atl-runtime-r86-cfg（missing=1）
  ok:   C5 契约：清单 rows=27 required=18 apply=6，所有 patch 文件在位
  ok:   C6 契约：apply=yes 集合 = r69/r71/r74×2 + clipboard + alertdialog
  ok:   C7 契约：gap-chain.list 5 枚 Java 补丁在位，0002 链文件为 guarded 形态
  info: 真实 nits 基线 missing_required=6 ids=atl-alertdialog-dismiss-20261222,atl-gap-r69-20261209,atl-r71-20261209,atl-r74-20261210-0001,atl-r74-20261210-0002,atl-clipboard-read-20261215
  ok:   C8 真实基线：nits 前缀确有 required 缺口（missing=6 = 本轮并回对象）
  ok:   C9 NEG：树缺 guarded Build.java 标记（只有 unguarded 0002）⇒ 点名 atl-r74-20261210-0002（missing=1）
== self-test: PASS=9 FAIL=0 ==
```

- `--gate`（r138 树/前缀）→ `summary rows=27 required=18 missing_required=1 missing_ids=atl-r74-20261210-0002`，rc=1。
- `--gate`（nits 树/前缀）→ missing_required=6，rc=1（同 r138 预期）。
- `atl-api-impl-patch.sh --dry-run`（nits 树）→ 默认链 5 枚全命中、要重编 7 个 Java 文件、rc=0。

## 2. r139 常驻前缀（全量重建）

```bash
bash atl/api-impl/scripts/atl-local-gap-audit.sh --build-prefix \
  --base-tree   $PWD/device/out/atl-webview-dialogs-nits-20261222/src/android_translation_layer \
  --base-prefix $PWD/device/out/atl-coverage-r138-20261228/prefix-cumulative \
  --out         $PWD/device/out/atl-coverage-r139-20261228
```

- 补丁应用：`alertdialog -p1`、`r69 -p4`、`r71 -p1`、`r74/0001 -p1`、`r74/0002(guarded) -p1`、`clipboard -p1`；meson/ninja 144 步；`EXIT=0`。
- `gate PASS：rows=27 required=18 missing_required=0`（`audit-after-build.tsv`）。
- 产物 sha256（`prefix-artifacts.sha256`）：
  - `api-impl.jar` `a6523f18ca8474dd072291594f36afaa59dbbac23d40a8bbfeab321d1eb01bd5`
  - `natives/libtranslation_layer_main.so` `7555ab18ad6069c23765c646c6089e70f904942b05e4a8aa637cb11b47a98cf1`
  - `bin/android-translation-layer` `e611d7bd7884f0024e8f19ccc72be8b93a53639a1c2fd78d36e3cecde1ea4760`
- 源树与 r138 累积树 `diff -rq --exclude=build`：除 `.git/index` 外仅 `Build.java`；与 r138 前缀 `diff -rq` 3 文件（jar、native so、bin，因路径/重建）。
- r139 jar 由 meson 全量构建（javac 带 `-g`），`classes.dex` sha `11a74200…` 与 triage 原型 `prefix-guard`（`d6d5307d…`）不同；语义同为 guarded 0002。

## 3. 16 枚语料重跑（14 枚实测 + 2 枚 APK 输入缺失）

- 命令：`bash device/out/atl-coverage-r139-20261228/run-corpus.sh`（`ATL_PREFIX=r139/prefix-cumulative`，
  `atl-sandbox.sh --run <apk> -t 120`，逐枚串行）。
- 第一段 14:54–15:01 跑完 3 枚（暂停点）；续跑段 15:34–15:57 从第 4 枚继续跑完第 4–14 枚，第 15–16 枚因 APK 不存在 `rc=2`。
- matrix 16 数据行（`matrix.tsv`，`make-matrix.py` 从 `runs/<stem>/verdict.txt` 生成）：

```
apk	stage	attribution	window_hit	atl_rc	counters	strict_ran_ok	quality
AdaptiveIconDemo.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
com.ashwin.example.accelerometerdemo.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=2 lifecycle=3 signal=0	1	ran_ok
com.leocardz.multitouch.test_19.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
compose_demo_app.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
demo_app.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
gles3jni.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
glmark2.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
ndk_sample_endless_tunnel.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
oculus_vr_gl2hittestOXR.apk	3-native	native_symbol	1	134	java=0 native=6 gl=0 vulkan=0 webview=0 service=4 lifecycle=0 signal=1	0	non-ran_ok:native_symbol
oculus_vr_gl2tri3dOXR.apk	3-native	native_symbol	1	134	java=0 native=6 gl=0 vulkan=0 webview=0 service=4 lifecycle=0 signal=1	0	non-ran_ok:native_symbol
org.happysanta.gd_29.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
sample_sdl2_app.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=4 signal=0	1	ran_ok
sample_unity_app.apk	3-native	vulkan	1	10	java=0 native=0 gl=0 vulkan=1 webview=0 service=0 lifecycle=3 signal=2	0	non-ran_ok:vulkan
views_widgets_samples_flower_finder.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
spic-v1.4.0.apk	missing	missing	0	0		0	non-ran_ok:missing
Moonlight.V+.12.14.18.apk	missing	missing	0	0		0	non-ran_ok:missing
```

### 3.1 逐枚归因（对 r138 基线 11/16，strict = `attribution=ran_ok 且 signal=0`）

| APK | r138 实测 | r139 实测 | 差 | 归因（guard 分支） |
|---|---|---|---|---|
| `com.leocardz.multitouch.test_19` | `4-framework/system_service`（signal=1） | **`5-window/ran_ok`**（signal=0，`window_hits=|Multitouch Test|`） | **+1** | **方案 C 目标 1 达成**：minSdk 7 < 14 ⇒ pre-14 档 `resourcesSdkTmp=SDK_INT_tmp=9`，不再选 `-v14` 主题变体 |
| `views_widgets_samples_flower_finder` | `5-window/ran_ok` | **`5-window/ran_ok`** | 0 | minSdk 21 ≥ 14 ⇒ `max(21,30)=30`，与 r138 同（无 `-v24` 回归） |
| `demo_app` | `5-window/ran_ok` | **`5-window/ran_ok`** | 0 | minSdk 19 ≥ 14 ⇒ 同 r138 |
| `org.happysanta.gd_29` | `5-window/ran_ok` | **`5-window/ran_ok`** | 0 | minSdk 8 < 14 ⇒ 回 pre-14 档（资源 sdk 19→9），仍 `ran_ok`（对照通过） |
| `glmark2` | `5-window/ran_ok` | **`5-window/ran_ok`** | 0 | 无 `minSdkVersion` 字段 ⇒ 缺省 9 < 14 走 pre-14 档，资源 sdk 23→9，**未引入回归**（此前列为未证实项，本轮实测确认） |
| `sample_unity_app` | `3-native/vulkan`（signal=2） | `3-native/vulkan`（signal=2） | 0 | 维持既定 T105 决策③失败档 |
| `oculus_vr_gl2hittestOXR` / `oculus_vr_gl2tri3dOXR` | `3-native/native_symbol`（signal=1） | 同 | 0 | 无真 OpenXR runtime，维持原失败档 |
| 其余 6 枚（`AdaptiveIconDemo`、`accelerometerdemo`、`compose_demo_app`、`gles3jni`、`ndk_sample_endless_tunnel`、`sample_sdl2_app`） | `5-window/ran_ok` | 同 | 0 | minSdk ≥ 14 ⇒ 同 r138（无回归） |
| `spic-v1.4.0` | `5-window/ran_ok`（strict=1） | **`missing`（未跑/未证实）** | — | APK 输入缺失（`device/out/apk/spic-v1.4.0.apk` 被外部清理删除）。静态推断：minSdk 26 ≥ 14 ⇒ ge-14 分支与 r138 相同，预期仍 `ran_ok`；**未证实** |
| `Moonlight.V+.12.14.18` | `5-window/ran_ok`（signal=1 ⇒ strict=0） | **`missing`（未跑/未证实）** | — | APK 输入缺失；静态推断 minSdk 22 ≥ 14 ⇒ 同 r138（`ran_ok` 但 `signal=1`，strict=0 不变）；**未证实** |

**strict 算术**：实测 14 枚内 `11/14`（r138 对应 14 枚内 `10/14`：少了 spic；multitouch +1 抵消 spic 缺测）；若补齐两枚按 r138 不变，则 **12/16**（11 基线 +1 multitouch），与 triage 预估一致——但因两枚 APK 缺失，**12/16 整体未证实**。

### 3.2 两枚 APK 输入缺失说明（未解/外部原因）

- `device/out/apk/` 目录在 15:21 左右从盘上消失（全盘 `find` 无 `spic-v1.4.0.apk` / `Moonlight.V+*.apk` 残留；回收站无；网络重取 GitHub 直连与代理均超时不可达）。非本任务删除动作（本轮未删任何输入件）。
- 影响：这两枚在 r139 上无实测读数；已如实记 `missing`，未用旧读数冒充。
- 收尾复查（2026-12-28，taskboard `t-20261228-a2b44c`）：两枚 APK 仍不可取回（来源尝试与错误见
  `atl/reports/atl-r139-close-20261228.md` §1），本报告未证实结论不变；上游 #131 只读现查仍 opened/0 评论（同报告 §3）。

## 4. `--sdk-int` 分支修复读数/测试

- 补丁修复：guarded 0002 在 `Build.VERSION` 静态块 `SDK_INT_str != null` 分支补 `resourcesSdkTmp = SDK_INT_tmp;`
  （r138 原 0002 该分支不赋值 ⇒ `RESOURCES_SDK_INT` 落回 `GINGERBREAD`(9)，与 `SDK_INT=N` 撕裂）。
- 探针：`atl/api-impl/probes/atl-sdk-int/{AndroidManifest.xml,java/com/example/atlsdkintprobe/SdkIntProbeActivity.java}`
  （minSdk=14/targetSdk=29；反射读 `RESOURCES_SDK_INT` 与 `SDK_INT`，打印 `PROBE sdk_int=…` / `PROBE resources_sdk_int=…`）；
  运行器 `atl/api-impl/scripts/atl-sdk-int-probe.sh`（`--build` / `--run` / `--check`）。
- APK：`device/out/atl-sdkint-probe-20261228/atl-sdk-int-probe.apk` sha `cbfe9462df0aa3cfdf2dce2541fc3d3a436db5040139594092a296bd7b2624ae`。
- 命令与读数（`--check --prefix r139/prefix-cumulative --baseline r138/prefix-cumulative`，EXIT=0）：

```text
  ok:   guarded default (minSdk14/target29) ⇒ sdk_int=14 resources_sdk_int=29
  ok:   guarded --sdk-int 20 ⇒ sdk_int=20 resources_sdk_int=20
  ok:   guarded --sdk-int 9 ⇒ sdk_int=9 resources_sdk_int=9
  ok:   unguarded(r138) --sdk-int 20（旧撕裂读数） ⇒ sdk_int=20 resources_sdk_int=9
== sdk-int-probe: FAIL=0 ==
```

- 小件证据：`atl/reports/artifacts/atl-sdk-guard-r139-20261228/sdk-int-check.log`；运行产物 `device/out/atl-sdkint-probe-20261228/`。

## 5. 上游化备料（完成；零外发）

- 目录：`atl/api-impl/drafts/atl-upstream-20261228-r139-sdk-guard/`
  - `upstream-master-sdk-guard.patch`：相对上游 nits/master 树的综合补丁（= guarded 0002）；
  - `delta-vs-r138-unguarded.patch`：相对 r138 unguarded 0002 的 guard-only 增量（`Build.java`）；
  - `README.md`（状态/文件/实测指针）；
  - `RATIONALE.md`（变更理由、阈值 14 论证、`--sdk-int` 探针 4/4 读数、边界/未证实）；
  - `MR-DESCRIPTION-DRAFT.md`（英文标题/描述、before/after 读数、risk、AI 披露、Signed-off-by TODO、投递前 `upstream-gate` 命令）。
- 上游现状（来自 triage 只读快照，本轮未现查远端）：`#131` opened/0 评论 ⇒ 维护者方向**未证实**；本目录一切**未外发**。
- 遗留指针不一致（属其他任务产物，本轮未改）：`atl/api-impl/drafts/atl-upstream-20261228-r138-gap-chain/README.md` 的
  r74/0002 行仍写「issue 草案（未发）」（#131 实际已 12-20 投出）。

## 6. 边界 / 未解 / 未证实 / 未上机 / 残留

- **未上机**：全部宿主 x86-64 + `vscreen` headless profile `lob-remake`；零设备动作。
- **未外发**：未 push / 未建改 MR / 未评论 / 未发邮件。
- **未改历史报告/前缀原件**：r138 `prefix-cumulative` jar sha 复测 `f2ccc46552f96ec4a3d161bca132a056235bf46ce0fdc46943106dc00cece9fd` 未变；r139 jar `a6523f18…`；r139 全部运行产物在 `device/out/atl-coverage-r139-20261228/` 与 `device/out/atl-sdkint-probe-20261228/`（均 `.gitignore` 排除）。
- **未证实**：
  1. `spic-v1.4.0`、`Moonlight.V+.12.14.18` 两枚 r139 读数（APK 输入缺失，见 §3.2）⇒ strict 12/16 未证实；
  2. `#131` 维护者方向未证实；
  3. 真机（SDK≥14 / pre-ICS）行为未证实（同 triage §1.3）。
- **未解**：两枚 APK 输入缺失的外部清理来源（非本轮）；阈值 `minSdk>=14` 的长期正当性（沿用 triage 判定）。
- **残留进程**：`ps -eo comm | grep -cx android-translation-layer` = **0**（收尾实测）；`run-corpus.sh` 已结束（rc=0，脚本 `ALL DONE`）；仅存 r139 之前已启动的 vscreen headless `sway`（未杀，属既有环境）。
- **自产临时件**：`/tmp` 无本轮残留（仅只读尝试的 0 字节文件已删）。

## 7. 产物与指针

- 补丁/清单/脚本：`atl/api-impl/patches/atl-r74-20261210/0002-resources-sdk-from-targetSdk.patch`、
  `atl/api-impl/patches/{local-gap-manifest.tsv,gap-chain.list}`、`atl/api-impl/scripts/{atl-local-gap-audit.sh,atl-sdk-int-probe.sh}`、
  `atl/api-impl/probes/atl-sdk-int/`、`atl/api-impl/drafts/atl-upstream-20261228-r139-sdk-guard/`。
- 报告：本文件；小件证据：`atl/reports/artifacts/atl-sdk-guard-r139-20261228/`
  `{matrix-full-16of16.tsv,matrix-partial-3of16.tsv,apk-sdk-table.tsv,sdk-int-check.log}`。
- 运行产物（gitignored）：`device/out/atl-coverage-r139-20261228/{src,prefix-cumulative,runs,pc,matrix.tsv,runlog.txt,audit-after-build.tsv,gate-r139.log,selftest-audit.log,patch-chain-dryrun.log,prefix-artifacts.sha256,prefix-vs-base.diff}`；
  `device/out/atl-sdkint-probe-20261228/{atl-sdk-int-probe.apk,check.log,check-default,check-sdk20,check-sdk9,baseline-sdk20}`。
- `atl/README.md`：`api-impl/` 小节指针已更新（r139 完成）。
