# SENT — stevia MR !350 评审处理实发记录（2026-12-15，r111 lane B）

- MR：**https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350**（Draft，仍 opened）
- 源分支：`osk-split-layouts`（fork `xuqianhui1001/stevia`，project 41784）→ `main`（project 19269）
- 旧 head：`bb9269d1f202053e7743ec89e7a0819aec148f15`（r107）
- 新 head：**`d9e43aa63c94f8cf2a282e2030a08ea2b8d5e85c`**
- 提交结构（3 枚，均 `Signed-off-by` + `Assisted-by: pi coding agent (LLM)`）：
  - `887cee21be9ec33cbe678be1c20aa2bf92f9da14` fixes — `osk-widget: Don't add NULL symbols to the symbol list`
  - `0690e08005f0308514bd6e5d8fe35e043da9ce7d` prep — `osk-widget: Make PosOskWidget derivable`
  - `d9e43aa63c94f8cf2a282e2030a08ea2b8d5e85c` feature — `osk-widget: Add split (two thumb) layouts`（`Closes: …/issues/72`）

## 推送（SSH，仅 fork 分支，force-with-lease，未推上游 default）

1. 第一次：`git push --force-with-lease=refs/heads/osk-split-layouts:bb9269d1… fork HEAD:refs/heads/osk-split-layouts`
   → `+ bb9269d...bd76c9c (forced update)`（rc=0，`reports/artifacts/stevia-r111-20261215/git-push.log`）。
   pipeline **1165958**（sha `bd76c9c0`）**failed**：阻塞 job `test:native-debian-forky` 的
   `test-osk-widget` 报 `symbols[2] should be NULL` + asan `heap-buffer-overflow`（测试直接读
   `GPtrArray` 未加 NULL 终止符；CI `MALLOC_PERTURB_=125` 暴露）。
2. 修测试（`g_ptr_array_add (osk_widget->symbols, NULL)`，并入 fixes 提交；fixup+autosquash 重写三枚 sha）
   后第二次推送：`--force-with-lease=refs/heads/osk-split-layouts:bd76c9c03a69…`
   → `+ bd76c9c...d9e43aa (forced update)`（rc=0，`git-push-2.log`）。
3. `ls-remote` 回读（`lsremote-after-push2.log`）：
   - fork `refs/heads/osk-split-layouts` = `d9e43aa63c94f8cf2a282e2030a08ea2b8d5e85c`
   - upstream `refs/merge-requests/350/head` = `d9e43aa63c94f8cf2a282e2030a08ea2b8d5e85c`

## 新 pipeline（回读 `api-final/pipe1165969*.json`）

**#1165969** https://gitlab.gnome.org/xuqianhui1001/stevia/-/pipelines/1165969
sha `d9e43aa6`，created 2026-12-15T10:45:46Z，finished 10:51:16Z，**status = success**。

| job | 状态 | 耗时 |
|---|---|---|
| check-meson / check-po / sanity / doc / build:native-debian-forky / test:native-debian-forky / asan-test-native-debian-forky(allow_failure) / **test-layouts** / **format-check**(allow_failure) | success | 3–182 s |
| build:native-alpinelinux-edge | failed（allow_failure=true，Alpine `so:libxml2.so.2` 断链，同 r107 基础设施问题） | 10 s |

- `test-layouts` #7533107 trace 含 `Screenshotting layout 'us-split'` ... `Job succeeded`；
- `test:native-debian-forky` #7533104 trace：`Ok: 78` / `Fail: 0`（含 `test-osk-split-widget`、`test-osk-widget`）；
- `format-check` #7533109 success（本地 `check-style.py --sha 8815209 --dry-run` rc=0）；
- 过渡 pipeline #1165958 failed 的 trace 留档在 `out/stevia-mr350-r111-20261215/api-fresh/`（`job-7533020/21/18-trace.log`）。

## 回帖（GitLab API，`PRIVATE-TOKEN` 只在内存中，未落盘）

| 回复 | discussion | note id | 时间（UTC） | HTTP |
|---|---|---|---|---|
| `` `test_` ? `` | `7ad7f78b87181bfc99da199510aa735918dbab12` | **2966723** | 2026-12-15T10:38:09Z | 201 |
| 设计/拆分/测试 | `a4ada0dcb0cc4b21a1a80c574de0e39ea9c37f19` | **2966724** | 2026-12-15T10:38:10Z | 201 |
| `us-split.json` / !351 | `a4f8acb92f68654582817dea8285a5669c9c7183` | **2966725** | 2026-12-15T10:38:11Z | 201 |

回读文件：`out/stevia-mr350-r111-20261215/api-fresh/reply-{test,design,mr351}.json`；
全量 notes 回读：`out/stevia-mr350-r111-20261215/api-final/notes.json`。

## MR 描述更新（PUT `/projects/19269/merge_requests/350`，HTTP 200，10:38Z）

- 本地 `MR-DESCRIPTION.md`：18 行 / 1160 字符（sha256 `010458dc…a7286c7`）；
- 回读 `api-final/mr350.json`：`description` 与本地去尾换行逐字节一致（1159 字符 / 18 行）；
  `sha` = `d9e43aa6…`，`draft` = `true`，`title` 未变。
- 原始 API 返回已用脚本删去含 `token/secret/password` 的键后落盘（`api-*` 目录），
  全产物 grep `glpat|PRIVATE-TOKEN|runners_token|ggop` = 0 命中。
