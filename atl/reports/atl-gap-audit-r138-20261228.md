# ATL 本地补丁全集审计 + r69/r71/r74 丢失根因 + 常驻并回（r138，2026-12-28）

> 任务：taskboard `t-20261228-cf420d`（来源 `atl/reports/atl-coverage-rebaseline-r137-20261228.md` 与
> `atl/api-impl/reports/atl-gap-reapply-20261228.md`）。
> 纪律：**host-only**（GUI 只走 `vscreen` headless profile `lob-remake`）；**零设备动作、零外发**
> （未 push / 未建/改 MR / 未评论 / 未发邮件）；未改任何历史报告/历史前缀原件（nits 前缀只读）。
> 证据根：`device/out/atl-coverage-r138-20261228/`（`.gitignore` 排除）。

## 0. 数字结论（一页内）

| 读数 | 值（实测） | 证据 |
|---|---|---|
| 根因（r69/r71/r74 丢失点） | **r98/offset-size（2026-12-14）** 首次从 `out/atl-r96` 源树全量重编 `api-impl.jar`；r69/r71/r74 当年只以「换 jar」方式部署、从未进源树 ⇒ 新 jar 覆盖后丢失（`prefix-api-impl.jar.unpatched` sha `f007f359` = r96 带补丁 jar；新 jar `bab592a2` 两标记命中 0） | 本报告 §1；`device/out/atl-offset-size-20261214/` |
| 第二处同因丢失 | **r110（2026-12-15）** 从 `out/atl-r96` 树再全量重编 jar+main.so，把 r109 刚加的 **clipboard read path** 冲掉（r109 前缀 `native_get_clipboard=1` / `clipboard_read_ctx=3` → r110 `0/0`） | §1.3 |
| 本地补丁全集审计 | **27 行**（delivery 18 / upstream-draft 4 / diagnostic 2 / prefix-install 1 / script 1 / 其余分类见清单）；**required=18**；nits 基线缺口 **6 项**：alertdialog、r69、r71、r74×2、clipboard；累积前缀缺口 **0** | §2；`audit-nits.tsv` / `audit-cumulative.tsv` |
| 常驻并回 | 6 枚并回：r69/r71/r74×2/clipboard/alertdialog；新前缀 `prefix-cumulative`（只换 3 产物：`api-impl.jar` `f2ccc465…`、`libtranslation_layer_main.so` `b124f01e…`、`android-translation-layer` `ed2143ed…`；`diff -rq` 与 nits 前缀恰 3 文件不同） | §3 |
| 防回归点（可执行） | ① `atl/api-impl/patches/local-gap-manifest.tsv`（schema 27 行）② `atl-local-gap-audit.sh --gate`（缺 required 即 rc=1；自测 **PASS=8 FAIL=0**，含 4 组阳性/阴性对照）③ `atl-api-impl-patch.sh` 默认补丁链 `gap-chain.list` + dex 标记自检 ④ `--build-prefix` 全量构建并自动过 gate（复跑 rc=0） | §3 |
| 16 枚语料重跑（累积前缀 + 夹具 gl 噪声修） | **strict `ran_ok` = 11 / 16**（矩阵 `strict_ran_ok=1`）；`attribution=ran_ok` = **12 / 16**（另含 Moonlight） | §4；`matrix.tsv` 16 数据行 |
| 与期望 13/16 的差 | **−2**：① **−1** multitouch 新回归（r74/0002 `resources-sdk-from-targetSdk`；A/B 已定位）② **−1** Moonlight 口径（r137 报告把 `signal=1` 的 Moonlight 记进 11/16，但 `matrix.tsv` 口径 `strict = attribution=ran_ok 且 signal=0` 下它不算 strict） | §4.2–§4.3 |
| 上游化备料 | 仅落对照 + r135 描述骨架（**未定稿/未外发**）；r138 并回的 6 枚在上游已有 MR/已关闭/待方向，无新发件 | §5 |
| 残留进程 | `ps -eo comm \| grep -cx android-translation-layer` = **0** | 收尾实测 |
| 上机 | **未上机**（全部宿主 x86-64 + vscreen headless） | §6 |

---

## 1. 根因：r69/r71/r74 为何从最新前缀消失（以及 clipboard 同因丢失）

### 1.1 前缀派生链现查（只读命令/读数）

```bash
cd /home/xuqianhui/y700-elden
# 各前缀 api-impl.jar 的 gap 标记命中（setTransitionGroup + parseTargetSdkInt）
for p in device/out/atl-r96/prefix device/out/atl-offset-size-20261214/prefix \
         device/out/atl-clipboard-20261215/prefix device/out/atl-webview-js-r110-20261215/prefix \
         device/out/atl-webview-dialogs-nits-20261222/prefix; do
  J=$p/lib/x86_64-linux-gnu/java/dex/android_translation_layer/api-impl.jar
  printf '%s jar=%s gapHits=%s clipDex=%s clipNative=%s\n' "$(basename $p)" \
    "$(sha256sum $J | cut -c1-8)" \
    "$(unzip -p $J classes.dex | strings | grep -c -e setTransitionGroup -e parseTargetSdkInt)" \
    "$(unzip -p $J classes.dex | strings | grep -c -F native_get_clipboard)" \
    "$(strings -a $p/lib/x86_64-linux-gnu/java/dex/android_translation_layer/natives/libtranslation_layer_main.so | grep -c clipboard_read_ctx)"
done
```

| 前缀 | jar sha（前 8） | gap 标记（r69+r74/0002） | clipboard dex / native |
|---|---|---|---|
| `atl-r96/prefix`（r74 patch-chain jar） | `f007f359` | **2** | 0 / 0 |
| `atl-offset-size-20261214/prefix`（r98，首次全量重编） | `bab592a2` | **0** | 0 / 0 |
| `atl-clipboard-20261215/prefix`（r109） | `af932035` | 0 | **1 / 3** |
| `atl-webview-js-r110-20261215/prefix`（r110） | `9de90ed3` | 0 | **0 / 0** |
| `atl-webview-dialogs-nits-20261222/prefix`（最新，r137 基线） | `2eb41bba` | 0 | 0 / 0 |

关键 sha 对照（r98 拆换证据）：
```bash
sha256sum device/out/atl-offset-size-20261214/prefix-api-impl.jar.unpatched \
          device/out/atl-r96/prefix/lib/x86_64-linux-gnu/java/dex/android_translation_layer/api-impl.jar
# 两者均为 f007f35991ed0aafd27ec42b2ded67f79d075e7c4094e2968d5bb39d040bbc38
```

### 1.2 因果链（逐段有留痕）

1. **r69 / r71 / r74 的交付形态 = 只换 jar，不是源树补丁**：`atl/api-impl/patches/atl-gap-r69-20261209/README.md`
   明写「不是对源树的常驻改动：源树 `out/atl-20261204/src/...` 一字未动；改动只落在新前缀（`cp -a` 后仅替换一个 dex jar）」；
   r71 README 同口径。r74 的两枚也按同样方式 `javac + jar uf + dx` 后只换 `api-impl.jar`。
2. **r96 前缀沿用了 r74 的 jar**：`atl-r96/prefix` 的 `api-impl.jar` sha = `atl-r74/patch-chain/api-impl.jar`
   = `f007f359`（gap 命中 2）。
3. **r98（offset-size）首次从源树全量重编 `api-impl.jar`**：`atl/api-impl/drafts/atl-upstream-20261214-queueinput-offset-size/README.md`
   记录「在 `out/atl-r96/src/android_translation_layer` 打补丁后 `ninja -C build`（114/114）… 只取 jar」。
   而该源树是 `b87f0455` + 3 个本地改动（`git -C out/atl-r96/src/android_translation_layer status --short`：
   `MediaCodec.java`、`lib/android/input.c`、`lib/android/native_window.c`），**没有** r69/r71/r74 的 Java 改动
   （`ViewGroup.java:644` 只有 `isTransitionGroup()`；`Activity.onPostCreate` 只有 `Slog.i`）。
   全量重编产出的新 jar `bab592a2` 把 `f007f359` 替换掉（旧件留在 `prefix-api-impl.jar.unpatched`）⇒ **三枚本地补丁第一次丢失**。
4. **r110 再全量重编丢 clipboard**：r110 的 `build-prefix`（`atl/webview/scripts/atl-webview-js.sh`）复制
   `out/atl-r96/src/android_translation_layer` + 自己补丁 → `meson/ninja` → 装 jar 与 `libtranslation_layer_main.so`。
   基线前缀虽是 r109 的 clipboard 前缀，但源树里没有 clipboard 补丁（r109 只打在 `out/atl-clipboard-20261215/src` 副本上）
   ⇒ r110 的两个产物把 clipboard 的 Java + C 改动一起覆盖（读数见 §1.1：`1/3 → 0/0`）。
5. **为什么 r110 之后 r110/r116/r121/r127/dialogs 没再丢**：这些轮次都是**复制上一轮已打补丁的树**再打新补丁
   （nits 树 `git log` 只有 `b87f0455` + `004f7175 r110 state (copied from out/atl-webview-js-r110-20261215)`，
   工作树带 r116/r121/r127/dialogs(r136) 的未提交改动），树本身是累积载体。
   因为 r69/r71/r74/clipboard 从不在这个累积源树里，后续每轮全量构建都不会把它们带回来。
6. 另有两枚只在平行分支/独立仓，未进 nits 线：**r135**（x86 Accelerace 分支，`r127+0001` 基线，与 dialogs 0002 冲突）、
   **r22 pthread**（`bionic_translation` 独立仓，仅一次性前缀）；`alertdialog` 是 r127+0001/0002 基线的同批补丁但未进 nits 线。

### 1.3 防回归点（可执行，已落地）

- **单一事实源 schema**：`atl/api-impl/patches/local-gap-manifest.tsv`（27 行；列 `id/patch/class/required/apply/checks/note`；
  `checks` 支持 `tree=路径::固定子串`、`dex=固定子串`、`native=库:子串`、`prefix=路径`、`repo=路径::子串`）。
- **门（有牙）**：`atl/api-impl/scripts/atl-local-gap-audit.sh --gate [--tree T] [--prefix P]`
  —— 任一 `required=yes` 缺即 rc=1 并点名 id（当前 nits 基线 rc=1 缺 6 项；累积前缀 rc=0）。
- **默认补丁链**：`atl/api-impl/patches/gap-chain.list`（5 枚 Java-only：r69/r71/r74×2/alertdialog）；
  `atl-api-impl-patch.sh` 未给 `--patch` 时自动加载该链，并在装 jar 后校验每枚补丁的 dex 标记符号
  （`setTransitionGroup` / `ATL_LIFECYCLE_PROBE` / `parseTargetSdkInt` / `AlertDialog.Builder setOnDismissListener called`），缺则 fail。
- **全量并回构建入口**：`atl-local-gap-audit.sh --build-prefix`：复制基线树 → 按清单 `apply=yes` 依序打补丁（幂等）→
  `meson setup + ninja` 全量重编 → 只装 3 产物 → **自动跑 `--gate`**（失败即非零）。
- **验证**：`--self-test` **PASS=8 FAIL=0**；`--build-prefix` 复跑 rc=0；`atl-api-impl-patch.sh --dry-run` 默认链读到 5 枚并全部可打。

---

## 2. 全量本地补丁审计（对最新 nits 源码树 + 前缀；present/absent 逐项）

命令（可复现；输出已落 `device/out/atl-coverage-r138-20261228/audit-{nits,cumulative}.tsv`）：

```bash
cd /home/xuqianhui/y700-elden
bash atl/api-impl/scripts/atl-local-gap-audit.sh --audit                  # nits 树/前缀（基线）
bash atl/api-impl/scripts/atl-local-gap-audit.sh --audit \
  --tree   device/out/atl-coverage-r138-20261228/src/android_translation_layer \
  --prefix device/out/atl-coverage-r138-20261228/prefix-cumulative       # 累积并回后
```

列语义：`tree/dex/native/prefix/repo` 是该行各检查的命中计数（`-` = 该行未定义该类检查）；`status` = 全部检查 >0 才 present。
镜像说明：`atl/external/projects/armlinux-atl/patches-userland/` 是历史副本（共同目录与 `atl/*/patches` 内容相同，
`diff -rq atl/api-impl/patches .../patches-userland` 仅报各自独有目录）；本表以 `atl/` 规范路径为准。

| id | class | req | nits | 累积 | 读数（nits；累积后同 unless noted） |
|---|---|---|---|---|---|
| atl-input-accessors-r17-0001 | delivery | yes | present | present | tree=1 dex=- native=3 prefix=- repo=- |
| atl-input-accessors-r17-0002 | delivery | yes | present | present | tree=1 dex=- native=3 prefix=- repo=- |
| atl-alertdialog-dismiss-20261222 | delivery | yes | **absent** | present | tree=0 dex=0 → 累积 tree=1 dex=1 |
| atl-gap-r69-20261209 | delivery | yes | **absent** | present | tree=0 dex=0 → 累积 tree=1 dex=1 |
| atl-r25-input-trace | diagnostic | no | absent | absent | tree=0（只取证日志，非交付） |
| atl-r71-20261209 | delivery | yes | **absent** | present | tree=0 dex=0 → 累积 tree=1 dex=1 |
| atl-r71-diagnostic | diagnostic | no | absent | absent | tree=0（仅探针前缀） |
| atl-r74-20261210-0001 | delivery | yes | **absent** | present | tree=0 → 累积 tree=1（dex 以 dexdump 复核：`inset (IIII)Landroid/view/WindowInsets;` 在累积 jar 中） |
| atl-r74-20261210-0002 | delivery | yes | **absent** | present | tree=0 dex=0 → 累积 tree=1 dex=1 |
| atl-upstream-queueinput-offset-size | delivery | yes | present | present | tree=1 |
| atl-upstream-compose-stubs | upstream-draft | no | absent | present | tree=0 dex=0 → 累积 tree=1 dex=1（= r69+r74/0001 合并体备料） |
| atl-upstream-fragment-activity-created | upstream-draft | no | absent | present | tree=0 → 累积 tree=1（= r71 去探针备料） |
| atl-upstream-vk-null-handles | upstream-draft | no | absent | absent | tree=0（MR !369 仅草稿，未并回本地） |
| atl-clipboard-read-20261215 | delivery | yes | **absent** | present | tree=0 dex=0 native=0 → 累积 tree=7 dex=1 native=3 |
| atl-openxr-null-guards-draft | upstream-draft | no | present | present | tree=1（与 failfast 同源） |
| atl-runtime-r22-pthread | delivery | no | absent | absent | native=0（bionic_translation 独立仓，仅一次性前缀） |
| atl-runtime-r86-cfg | prefix-install | yes | present | present | prefix=5 repo=3 |
| atl-webview-js-r110 | delivery | yes | present | present | tree=2 dex=1 |
| atl-webview-bridge-r116 | delivery | yes | present | present | tree=1 dex=1 |
| atl-webchrome-client-r121 | delivery | yes | present | present | tree=1 dex=1 |
| atl-webview-state-r127 | delivery | yes | present | present | tree=1 dex=1 |
| atl-webview-dialogs-0001 | delivery | yes | present | present | tree=2 dex=1 |
| atl-webview-dialogs-0002 | delivery | yes | present | present | tree=1 dex=1 |
| atl-webview-client-r135 | delivery | no | absent | absent | tree=0 dex=0（平行分支；与 dialogs 0002 冲突，未并回） |
| atl-opensles-shim-r24 | script | no | present | present | prefix=1 repo=2（P0 step5 上游 libOpenSLES 已装，shim 脚本保留） |
| atl-openxr-failfast-r87 | delivery | yes | present | present | tree=1 native=1 |
| atl-openxr-forge-r96 | delivery | yes | present | present | tree=2 native=1（fork-local 探针，非上游） |

**汇总读数**：
- nits 基线：`rows=27 required=18 missing_required=6 absent_total=13`
  （6 缺口 = `atl-alertdialog-dismiss-20261222, atl-gap-r69-20261209, atl-r71-20261209,
  atl-r74-20261210-0001, atl-r74-20261210-0002, atl-clipboard-read-20261215`）。
- 累积并回后：`rows=27 required=18 missing_required=0 absent_total=5`
  （剩余 5 absent 均为 non-required：r25/r71 诊断、vk-null-handles 草稿、r22 独立仓、r135 平行分支）。

**未并回的 3 项及理由（不是漏审）**：
- `atl-webview-client-r135`：基线是 `r127+0001`（不含 0002），对 nits 树 `patch -p1` 在 `WebView.java` Hunk #5 冲突
  （dialogs 0002 在同文件尾部加了 native 声明），且 README 明写「缺独立真实 APK after 判据」⇒ 留待决策，不强行合并。
- `atl-upstream-vk-null-handles`：仅 MR !369 草稿（opened / need_rebase），从未进任何本地前缀链 ⇒ 只登记。
- `atl-runtime-r22-pthread`：改的是 `bionic_translation` 独立仓（不是 ATL 主树），只在一次性前缀
  `~/.local/atl-20261205-r22` 装过；nits/累积前缀的 `libpthread_bio.so.0` 无该标记（native=0）⇒ 登记为未解缺口（非本轮前缀链范围）。

---

## 3. 常驻并回与可复跑构建

### 3.1 新增/修改文件

| 文件 | 作用 |
|---|---|
| `atl/api-impl/patches/local-gap-manifest.tsv`（新） | 27 行补丁全集 schema（审计/门/构建共用） |
| `atl/api-impl/patches/gap-chain.list`（新） | `atl-api-impl-patch.sh` 默认 Java 补丁链（5 枚：r69/r71/r74×2/alertdialog） |
| `atl/api-impl/scripts/atl-local-gap-audit.sh`（新） | `--audit` / `--gate` / `--build-prefix` / `--self-test` |
| `atl/api-impl/scripts/atl-api-impl-patch.sh`（改） | 无 `--patch` 时默认读 `gap-chain.list`；装 jar 后校验 dex 标记（缺则 fail） |
| `atl/api-impl/drafts/atl-upstream-20261228-r138-gap-chain/`（新） | 上游对照表 + r135 MR 描述骨架（零外发） |

### 3.2 并回命令与读数

```bash
# 全量并回构建（带自动 gate；可复跑，幂等）
bash atl/api-impl/scripts/atl-local-gap-audit.sh --build-prefix \
  --out device/out/atl-coverage-r138-20261228
# 等价手工读数已落：prefix-artifacts.sha256 / prefix-vs-base.diff / audit-after-build.tsv
```

- 复跑验证（独立目录 `device/out/atl-r138-repro-test`，已用后清理）：rc=0，gate PASS，`classes.dex` sha 与主构建一致
  （`3498eed5…`；`api-impl.jar` zip 时间戳不同导致整包 sha 不同，内容 dex 相同）。
- 累积前缀 vs nits 基线：`diff -rq --no-dereference` **恰 3 个文件不同**（`api-impl.jar`、`natives/libtranslation_layer_main.so`、
  `bin/android-translation-layer`）——`prefix-vs-base.diff` 3 行。
- `--self-test`：**PASS=8 FAIL=0**（C1 阳性夹具 missing=0；C2 树缺 r69 必红；C3 dex 缺 parseTargetSdkInt 必红；
  C4 前缀缺 zlib-r86.cfg 必红；C5 清单 27/18/6 契约；C6 apply 集合；C7 gap-chain.list 5 枚；C8 真实 nits 基线缺 6 项）；
  日志 `device/out/atl-coverage-r138-20261228/selftest-audit.log`；门日志 `gate-cumulative.log` / `gate-nits.log`。
- `atl-api-impl-patch.sh` 默认链实跑 rc=0（输出前缀 `device/out/atl-coverage-r138-20261228/ab-default-chain/prefix`，
  `class 数=23`，dex 符号表 44901 行，日志 `ab-default-chain.log`）；`--dry-run` 显示读入 5 枚并全部打上。

---

## 4. 16 枚语料重跑 matrix（累积前缀 + 夹具 gl 噪声修复）

命令：`bash device/out/atl-coverage-r138-20261228/run-corpus.sh`（逐枚 `ATL_PREFIX=prefix-cumulative ATL_P2_OUT=runs
timeout -k 10 240 bash atl/runtime/scripts/atl-sandbox.sh --run <apk> -t 120`；16 枚 × ~2m08s，12:41→13:15）。
夹具 = 当前工作树 `atl/runtime/scripts/atl-sandbox.sh`（含 r137 的 `^HACK: eglCreateContext failed for GLES1` 剥离与 TMPDIR pin）。
`matrix.tsv` 由 `make-matrix.py` 从 `runs/<stem>/verdict.txt` 生成（列口径与 r137 相同：`strict = attribution=ran_ok 且 signal=0`）。

### 4.1 matrix（16 数据行，原样）

```
apk	stage	attribution	window_hit	atl_rc	counters	strict_ran_ok	quality
AdaptiveIconDemo.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
com.ashwin.example.accelerometerdemo.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=2 lifecycle=3 signal=0	1	ran_ok
com.leocardz.multitouch.test_19.apk	4-framework	system_service	1	134	java=0 native=0 gl=0 vulkan=0 webview=0 service=4 lifecycle=0 signal=1	0	non-ran_ok:system_service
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
spic-v1.4.0.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
Moonlight.V+.12.14.18.apk	5-window	ran_ok	1	134	java=0 native=0 gl=0 vulkan=0 webview=0 service=6 lifecycle=3 signal=1	0	non-ran_ok:ran_ok
```

**顶层**：`strict_ran_ok = 11/16`（62.5%→68.75%）；`attribution=ran_ok = 12/16`（含 Moonlight）。

### 4.2 与 r137 基线和期望 13/16 的逐枚归因

基线 r137（nits 前缀、无 gap 并回、夹具修前/修后）→ 本轮（累积前缀、夹具含 gl 剥离）：

| APK | r137 实测 | 本轮实测 | 差 | 归因 |
|---|---|---|---|---|
| `spic-v1.4.0` | `4-framework/java_class` | **`5-window/ran_ok`** | **+1**（如期望） | r69 `setTransitionGroup` 并回；dex `setTransitionGroup`=1 |
| `views_widgets_samples_flower_finder` | `4-framework/system_service` | **`5-window/ran_ok`** | **+1**（如期望） | r71 + r74×2 并回（`parseTargetSdkInt`=1，无 `Resources$NotFound`） |
| `com.leocardz.multitouch.test_19` | `5-window/ran_ok` | **`4-framework/system_service`** | **−1（意外）** | **r74/0002 `resources-sdk-from-targetSdk` 回归**，A/B 见 §4.3 |
| `Moonlight.V+.12.14.18` | 修前 `3-native/gl`；修后 `attribution=ran_ok`（`signal=1`） | `5-window/ran_ok`（`signal=1`） | 0（按 strict 公式） | gl 噪声已剥离（`gl=0`）；但 `signal=1`（arm64-only `libmoonlight-core.so`）⇒ `strict_ran_ok=0`。**口径差**：r137 §3.3 把 Moonlight 记入「14→? 11/16」时未按 `strict = signal=0` 公式，本轮以公式为准（见 §4.4） |
| `sample_unity_app` | `3-native/vulkan` | `3-native/vulkan` | 0（期望） | T105 决策③ |
| `oculus_vr_gl2hittestOXR` / `oculus_vr_gl2tri3dOXR` | `3-native/native_symbol` | 同 | 0（期望） | 无真 OpenXR runtime |
| 其余 9 枚 | `ran_ok` | 同 | 0 | 无回归 |

**期望 13 → 实测 11 的差 −2 算术**：`10（r137 strict 基线）+2（spic/flower）−1（multitouch r74-0002 回归）= 11`；
另 r137 报告期望里的 `+1（Moonlight 夹具修）` 与 `matrix.tsv` 的 `strict = attribution=ran_ok 且 signal=0`
定义不符（Moonlight `signal=1`），按公式不计入 strict ⇒ 与「13/16」还差这 1 枚口径。

### 4.3 multitouch 新回归：单变量 A/B 定位到 r74/0002（未解）

原始失败行（累积前缀 `runs/com.leocardz.multitouch.test_19/raw/atl.log:158`）：
`java.lang.UnsupportedOperationException: Failed to resolve attribute at index 0: TypedValue{t=0x2/d=0x7f010021 a=-1}`
→ `TypedArray.getDrawable` → `ImageView.<init>` → ActionBarView inflate → JNI pending exception → SIGABRT（`service=4 signal=1 atl_rc=134`）。
APK：`minSdkVersion:'7' targetSdkVersion:'20'`；`0x7f010021` = `attr/homeAsUpIndicator`；
`r74/0002` 把 `RESOURCES_SDK_INT` 从 `SDK_INT`(7) 改为 `max(minSdk,targetSdk)`(20)，资源匹配改选 `(v14)` 样式变体
（`style/App.ThemeMain (v14)` 等），暴露出 ATL 解析未处理的属性引用（`t=0x2` = TYPE_ATTRIBUTE）。

A/B（同 APK、同夹具、`-t 60`，只差前缀；证据 `device/out/atl-coverage-r138-20261228/ab-multitouch/`）：

| 臂 | 前缀（差异） | verdict | 关键读数 |
|---|---|---|---|
| A | `r137 prefix-gapfix`（r69+r71+r74/0001+r74/0002） | `4-framework/system_service` | `service=4 signal=1 atl_rc=134`；报错行 158 命中 |
| B | `ab-no-r74-0002/prefix`（nits jar + r69+r71+r74/0001，**无 0002**） | **`5-window/ran_ok`** | `service=0 signal=0`；`Failed to resolve attribute` 0 命中 |

⇒ 根因限定在 **r74/0002 `resources-sdk-from-targetSdk`**（r69/r71/r74/0001 无责；clipboard/alertdialog 不相关，因 B 臂不含它们也 pass）。
**未解**：修 r74/0002 与 multitouch 的兼容需要 ATL 的 `TypedArray` 对 `?attr` 引用解析（或 resource SDK 取值策略改判），属新缺口/决策，本轮不扩范围。
取舍提示：含 0002 ⇒ flower ran_ok / multitouch 失败；不含 0002（B 臂）⇒ multitouch ran_ok / flower 回失败（r71 报告已证 flower 仍需 0002），两种组合 strict 都为 11/16；需要父会话/维护者定夺（本轮 `apply=yes` 保持含 0002，因它是审计出的缺失项且 r74 有此前 after 判据）。

### 4.4 Moonlight 与 strict 口径

- 夹具 gl 剥离生效：Moonlight 本轮 `gl=0`、`attribution=ran_ok`、`window_hit=1`（`window_hits=|Moonlight V+|`）。
- 但其 `signal=1` / `atl_rc=134` 仍在（尾部 `UnsatisfiedLinkError: couldn't find "libmoonlight-core.so"`，arm64-only 库；
  r51 起既定项），按 `matrix.tsv` 的 strict 定义（`attribution=ran_ok 且 signal=0`）→ `strict_ran_ok=0`、`quality=non-ran_ok:ran_ok`。
- 若按「ran_ok 归因即算」的宽松口径，本轮是 12/16（r137 报文的 11/16 就是这种口径）；本报告以 `matrix.tsv` 严格口径 **11/16** 为顶层数字，两种读数都给出。

---

## 5. 上游化备料（零外发）

- 新增 `atl/api-impl/drafts/atl-upstream-20261228-r138-gap-chain/`：
  - `README.md`：并回的 6 枚 + 未并回项 → 上游件状态对照（!374 r69+r74/0001、!376 r71、!383 alertdialog、!373 queueinput、
    !375 openxr-failfast、!369 vk-null-handles need_rebase、!377 clipboard **已关闭**（维护者反对应用直读剪贴板，补丁留本地不重开）、
    r74/0002 仅有未发 issue 草案、r96 forge 不提上游）。
  - `MR-DESCRIPTION-r135-SKELETON.md`：唯一未投候选 `WebViewClient API 35 对齐` 的描述骨架
    （标注 **未定稿/不可直接投**：缺真实 APK 前后判据、与 `!379` 0002 冲突待 rebase）。
- **零外发**：本轮未调用任何 push/MR/comment/邮件通道；所有上游对象均维持原状态（记录来自此前报告/证据，本轮未现查远端）。

---

## 6. 边界 / 未证实 / 未上机 / 残留

- **未上机**：全部为宿主 x86-64 + `vscreen` headless profile `lob-remake`；设备（aarch64）侧未跑。
- **未证实**：r74/0002 与 multitouch 冲突的 ATL 内部深层原因（`TypedArray` 对 `TYPE_ATTRIBUTE` 引用的解析到哪一层缺）只到异常行 + A/B 归因；
  未改 ATL 解析器验证修法。上游 MR 状态（!368…!383）本轮未现查远端，沿用此前快照。
- **未解**：multitouch × r74-0002 回归（§4.3）；r135 与 dialogs 0002 的合并/冲突；r22 pthread 未进 nits/累积前缀（独立仓）；
  vk-null-handles 未并回本地树（仅上游草稿）。
- **未部署**：`prefix-cumulative` 在 `device/out/`（不入库），未替换 nits 前缀、未写任何系统路径/设备；历史报告/前缀原件未改。
- **纪律核对**：零设备动作；零外发；未 commit/push；无 staged 文件；收尾 `ps -eo comm | grep -cx android-translation-layer` = **0**。
- 残留进程读数在 §0；证据根 `device/out/atl-coverage-r138-20261228/`（`matrix.tsv`、`runs/`、`audit-*.tsv`、`prefix-artifacts.sha256`、
  `prefix-vs-base.diff`、`ab-multitouch/`、`runlog.txt`）。
