# MR 描述 — 01 `libandroid: fail cleanly when no OpenXR runtime is present`

> **状态：未外发（草案）**。投递入口 = 本目录 `SEND.sh`（默认 dry-run；加 `--yes` 才推分支 + 开 MR）。
> 粘贴正文 = 下方 `PASTE-BEGIN` … `PASTE-END` 之间的逐字文本，实测 **15 行 / 1193 字符**
> （`upstream-pr-etiquette` 硬线：≤30 行、≤1200 字符）。`PASTE-END` 之后是**投前核查记录，不上 MR**。

---PASTE-BEGIN---
Closes #129.

`xr_lazy_call()` calls whatever `dlsym()` returned without checking `dlopen()` or `dlsym()`, so every OpenXR entry point jumps to address 0 when `libopenxr_loader.so.1` is absent. `bionic_xrGetInstanceProperties()` also `strncat()`s into `runtimeName` after a failed call, reading a struct the runtime never filled.

Return `XR_ERROR_RUNTIME_UNAVAILABLE` / `XR_ERROR_FUNCTION_UNSUPPORTED` instead, and skip the meta-layer suffix on failure; the success path is unchanged.

Measured on b87f0455f with `oculus_vr_gl2hittestOXR` / `oculus_vr_gl2tri3dOXR` (host without an OpenXR runtime):

- before: SIGSEGV, `#00 pc 0x0`, `#01 libandroid.so.0 (bionic_xrCreateInstance+581)`;
- after: `xr: cannot load libopenxr_loader.so.1 (...); returning XR_ERROR_RUNTIME_UNAVAILABLE for xrCreateInstance` (same for the other wrapped calls), the sample logs `[OXR ERROR] ... xrCreateInstance`, nothing faults in `libandroid.so`;
- `gles3jni`, `demo_app`, `ndk_sample_endless_tunnel` keep their `5-window / ran_ok` verdicts.

The samples ignore `XrResult` and then crash inside `libopenxr_app.so` on an uninitialised `XrInstance`; app-side, not addressed here.

Assisted-by: pi coding agent (LLM)
---PASTE-END---

## 投前核查记录（不外发；投递前逐条复核）

### 1. 贡献要求（目标仓原文，读于 `master@2db81583`，`out/atl-upstream-r109-20261215/clean`）

- 根树**无 `CONTRIBUTING*`、无 `.gitlab/` 目录/模板**（`git ls-tree -r --name-only HEAD | grep -iE '^\.gitlab|CONTRIBUT'`
  → 只命中 `.gitlab-ci.yml`）。
- `doc/CodeStyle.md` 原文摘：
  > "#### clang-format rules
  > We use two custom clang-format rules (TODO: attempt to upstream). You can get a static binary
  > of clang-format with our patches here: https://gitlab.com/android_translation_layer/clang-format/-/artifacts."
  >
  > "#### manual formatting rules
  > - aim for ~100 columns
  > - only add blocks for `case` if you need to create a scope
  > - omit blocks for if/for etc IF AND ONLY IF every single branch contains a single statement;
  >   nested if/for etc DO NOT count as single statements"
  >
  > "clang-format can be applied on an entire folder with
  > `find src/ -type f -exec /path/to/bin/clang-format -i {} +`"
- `README.md` §Contribute 原文摘：
  > "If you are trying to launch a random app, chances are that we are missing implementations for some stuff that it needs,
  > and we also don't have (sufficiently real looking) stubs for the stuff it says it needs but doesn't really."
  > "The workflow is basically to see where it fails (usually a Class or Method was not found) and to create stubs which
  > sufficiently satisfy the app so that it continues trying to launch."
- `doc/QuickHelp.md` 原文摘：
  > "If you wish to help improve the translation layer by adding support for the missing APIs (and if not you, who will),
  > then read ahead :)"
- **硬门 = `.gitlab-ci.yml` 的 `lint` 作业**（只对 MR 跑）：
  `find src/ -type f -exec clang_format_artifact/build/bin/clang-format -Werror --dry-run {} +`
- commit 惯例：最近 20 条上游 commit `Signed-off-by` 计数 **0** ⇒ 不加 SOB；subject `<subsystem>: <祈使句>`（本件 `libandroid:`），
  正文短（1–3 段）。`doc/CodeStyle.md` 的 manual rule「单语句分支省略块」本件已遵守（`if (!openxr_loader_handle) {…}` 里多语句 ⇒ 保留块；`if (ret != XR_SUCCESS) return ret;` 单语句 ⇒ 无块）。

### 2. 查重（`state=all`，含 closed；全量落盘后本地 grep）

```bash
python3 out/atl-upstream-r109-20261215/dedup_fetch.py
#   = glab api --hostname gitlab.com "projects/23475119/{issues,merge_requests}?state=all&per_page=100&page=N"
#   （bionic_translation=50630543 同法落盘，作邻近仓对照）
```

分母（2026-12-15 现取）：ATL **issues 130（1..130）+ MRs 374（1..374）**；bionic issues 8 + MRs 30。

| 正则 | ATL issues | ATL MRs | 命中明细 |
|---|---|---|---|
| `xr_lazy_call` | **2** | **0** | `#129`(opened, 同题 = 本 MR 的 `Closes` 目标，本账号 2026-12-13 开，0 评论)、`#55`(closed, 2025-06-30 编译报错「too many arguments」，无关) |
| `openxr` | 5 | 2 | issues `#129` `#83`(依赖安装命令) `#55` `#15`(Beat Saber 上下文) `#5`(meson 检查)；MRs `!81`(docs/Build.md Fedora) `!3`(ARSClib 资源加载)——均无关 |
| bionic 两表 | 0 | 0 | `xr_lazy_call` / `openxr` 在 bionic 无命中 |

⇒ 无在途 MR 撞车；issue 已有 `#129` ⇒ **不另开 issue**，MR 首行 `Closes #129.`（commit 末尾同句）。

### 3. AI 辅助披露 + 可复现证据

- commit message 正文首段：`AI assistance: drafted with an AI assistant; reviewed, measured and decided by the author.`
- MR 描述末行：`Assisted-by: pi coding agent (LLM)`（与 !373/!374 同形）。
- 证据 = 本仓已落盘 A/B（pin `b87f0455f`，`reports/atl-openxr-failfast-r87-20261212.md` §0/§1/§4/§7）。
  MR 描述里只写读数（APK 名、符号、错误码、verdict），**不写本机路径/机型**。

### 4. 门读数（原始日志在 `reports/artifacts/atl-r109-20261215-upstream/`）

| 门 | 读数 | 原始日志 |
|---|---|---|
| 基线 sha（固定） | `2db81583224fa23503ef38ada9dcc25340a5652a`（上游 `master`，2026-12-15 `git ls-remote` 现查仍是它） | — |
| 干净树 `git apply --check -v` | **rc=0** | `03-git-apply-check.log` |
| `git am --3way`（2 枚草案连打） | rc=0 | `04-lint-clang-format.log` |
| CI 同版本 clang-format | `22.1.0-rc3`（工件 zip sha256 `d085e745e6f9…a38`；二进制 sha256 `2388c1ca0674…0d0d`）；`-Werror --dry-run` 对改后文件与全仓 `find src/` 均 **rc=0** | `04-lint-clang-format.log` |
| 语法 | `gcc -fsyntax-only`（cflags/cppflags 取自既有 build 的 `compile_commands.json`）**rc=0**；唯一 warning = 既有的第 656 行 `-Wdiscarded-qualifiers`（与本补丁无关） | `05-syntax-check-native_window.log` |
| 与 A/B 实测树一致 | 对 `out/atl-gap-r87`（产生 before/after 读数的那棵树）`diff` 只差 1 行注释 + 1 处多余 `(xr_func)` cast（上游原行本就无 cast） | `06-diff-vs-r87-tested-tree.log` |

备注：`scripts/msg-style-check.py` 是本仓**内核邮件列表**风格门，对本补丁报 `RED: 段落 4 > 3`（AI 披露段 + 2 正文段 + `Closes` 行 = 4 段），
与已投的 !374 补丁同读数（同工具对 `patches-userland/atl-upstream-20261215-compose-stubs/0001-*.patch` 亦 RED）⇒ 不作 ATL GitLab MR 的判据。
