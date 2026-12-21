# STEVIA-MR350-REPLY 回执（r111 lane B，2026-12-15）

## 结论

**PASS**。Stevia MR !350 的 guido 评审（`test_` ? / 设计问题 / fixes·prep·feature 拆分 / 补测试 + 新增 09:30Z
`us-split.json`「See !351」inline 评论）全部处理并回帖；新 head `d9e43aa63c94f8cf2a282e2030a08ea2b8d5e85c`
已 force-with-lease 推 fork `osk-split-layouts`，MR 描述已更新并回读一致，回帖 3 条（note 2966723/4/5）回读在案，
新 pipeline **#1165969 success**（阻塞 job 全绿，含 `test-layouts`、`test:native-debian-forky` 78/78、`format-check`）。
未变更 `TASKS/**`、`versions/**`、`INDEX.md`，未推上游 default，未碰设备。

## 产物路径

- 报告：`reports/stevia-mr350-r111-20261215.md`
- 补丁/草稿/实发记录：`patches-userland/stevia-split-kbd-r111-20261215/`
  （`0001-fixes`、`0002-prep`、`0003-feature` patch；`MR-DESCRIPTION.md`；`REPLY-{test-inline,design,mr351-inline}.md`；`README.md`；`SENT.md`）
- 工作树/构建/API：`out/stevia-mr350-r111-20261215/`（`stevia` clone、`_build`、`fixes-*`、`prep-*`、`api-fresh/`、`api-final/`）
- 日志：`reports/artifacts/stevia-r111-20261215/`（meson/ninja、12 个本地测试、harness、check-style、fixed/prep 构建、push、CI job trace）
- 回执：`reports/artifacts/r111/STEVIA-MR350-REPLY/receipt.md`

## 关键数字

- MR head：旧 `bb9269d1…` → 新 **`d9e43aa63c94f8cf2a282e2030a08ea2b8d5e85c`**（fork 分支与 `refs/merge-requests/350/head` 一致）
- 提交：`887cee2` fixes（NULL symbol + 回归测试）→ `0690e08` prep（`PosOskWidget` 可派生/vfunc）→ `d9e43aa` feature（`PosOskSplitWidget` + `us-split.json`，`Closes: #72`）
- 回帖：note **2966723**（`test_` 解释）、**2966724**（派生类设计 + 拆分 + 测试）、**2966725**（照 !351 改 key 对象），HTTP 201，10:38Z
- pipeline：**#1165969 success**（10 jobs：9 success + 1 allow_failure alpine failed）；中间态 #1165958 failed（`test-osk-widget symbols[2]` + asan heap-buffer-overflow，已修）
- 本地门：meson setup rc=0、ninja rc=0/0 warning；**12/12 单测 rc=0**（`test-osk-split-widget` 6 子测）；`check-style --dry-run` rc=0；3 patch `git apply --check` rc=0
- 本地 harness `POS_TEST_LAYOUT`：`us` rc=0、`us-split` rc=0（visible-child `xkb:us:split`）、`bogus` rc=134（阴性对照保持）
- 凭据扫描：产物目录 `glpat|PRIVATE-TOKEN|runners_token|ggop` 0 命中

## 复现命令

```console
# 构建 + 12 单测（本地；cross file 带 libsoup 3.6.5→3.6.6 pc-shim，不改源树）
slots run y700-elden:stevia-mr350-r111 --jobs 8 --mb 4000 -- \
  meson setup --wipe --cross-file out/stevia-mr350-r111-20261215/cross-aarch64-stevia.ini \
    -Dtests=true -Dgtk_doc=false -Dman=false -Dbuildtype=debugoptimized \
    out/stevia-mr350-r111-20261215/_build out/stevia-mr350-r111-20261215/stevia
slots run y700-elden:stevia-mr350-r111 --jobs 8 --mb 4000 -- ninja -C out/stevia-mr350-r111-20261215/_build
vscreen exec geom-ci -- env QEMU_LD_PREFIX=$PWD/out/sysroot-sid-arm64 GSETTINGS_BACKEND=memory \
  GSETTINGS_SCHEMA_DIR=$PWD/out/stevia-mr350-r111-20261215/_build/data NO_AT_BRIDGE=1 \
  G_DEBUG=gc-friendly,fatal-warnings MALLOC_CHECK_=2 MALLOC_PERTURB_=125 \
  bash -c 'cd out/stevia-mr350-r111-20261215/_build && for t in tests/test-*; do qemu-aarch64 "$t"; done'

# 风格门 / 补丁 apply / 回读（证据见 reports/artifacts/stevia-r111-20261215/ 与 out/stevia-mr350-r111-20261215/api-final/）
( cd out/stevia-mr350-r111-20261215/stevia && python3 .gitlab-ci/check-style.py \
    --sha 8815209ccd967c4ea34f406e2fd44621f318b724 --dry-run )
( cd out/stevia-mr350-r111-20261215/applycheck && for p in ../../../patches-userland/stevia-split-kbd-r111-20261215/000*.patch; do git apply --check "$p"; done )
git -C out/stevia-mr350-r111-20261215/stevia log --format='%H %s' 8815209..HEAD
git ls-remote git@gitlab.gnome.org:xuqianhui1001/stevia.git refs/heads/osk-split-layouts
```
