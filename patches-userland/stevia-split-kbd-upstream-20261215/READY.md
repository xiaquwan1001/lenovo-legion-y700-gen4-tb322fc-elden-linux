# READY — stevia split layouts 上游动作台账（r106 lane C，2026-12-15）

> **状态更新（2026-12-15 r107 lane B）**：§的「网路可用后两步」**已做** ——
> MR 描述已换成多行版（回读逐字节核对）、CI 已可读：pipeline #1165722 failed 的阻塞 job `test-layouts`
> 已修（新 commit `bb9269d1f202053e7743ec89e7a0819aec148f15`），新 pipeline **#1165762 = success**。
> 详见 `SENT.md` 的 §r107 段与 `reports/stevia-ci-r107-20261215.md`。

**状态：Draft MR 已开（!350）**，本文件不是「没做成」的兜底，而是**后续一步的接续包**：
MR 描述目前是单行版（唯一可用通道 push option 禁换行），网路可用时可换成多行分段版；以及
API 读不到的部分（CI、描述文字回读）怎么补。实发记录见同目录 `SENT.md`。

## 精确卡点（实测，2026-12-15 11:1x–11:4x +08:00）

1. **gitlab.gnome.org HTTPS 全站 406**（本机 IP）：`api/v4/version`、`/-/merge_requests`、
   `/users/sign_in` 三条路径都 `HTTP 406`、0 字节；`glab api` 同结果。
   ⇒ GitLab API 与网页两条路都断（fork 创建/改描述/查 CI 都走不了）。
2. **`web_fetch` 渲染 MR 页面被 Fastly CAPTCHA 挡**（AnySearch/Tavily/Exa/浏览器全失败）⇒
   标题/描述文字**读不回**；但 `.diff` 能取（Exa，与本地 commit 同源）＋ SSH `ls-remote` 可取
   `refs/merge-requests/350/head`（= commit sha）⇒ 存在性与承载内容有硬证据，**描述文字不自证**。
3. **`git push --push-option` 的 option 值禁换行**（实测 `fatal: 推送选项不能有换行符`）⇒
   `merge_request.description` 只能单行，故 `MR-DESCRIPTION.md` 写成 1 行 / 950 字符。
4. 上游 `main` 需要 `libsoup-3.0 >= 3.6.6`，本机 sysroot 只有 3.6.5 ⇒ 本地构建用一行
   **build-env delta**（`meson.build` 133 行 `>= 3.6.6` → `>= 3.6.5`）在**工作树里未提交**；
   上游补丁不含这行。

## 已做步骤（可复查）

| # | 动作 | 证据 |
|---|---|---|
| 1 | 上游 `main` 现取（SSH `git fetch`）→ `8815209ccd967c4ea34f406e2fd44621f318b724` | `reports/artifacts/stevia-upstream-20261215/git-ls-remote.log` |
| 2 | `tree-lease take … stevia-upstream-20261215 --sha 8815209`（独立树，未碰原工作树未提交改动） | `~/elden-cache/trees/.leases/stevia-upstream-20261215.lease` |
| 3 | 从 13 枚本地补丁里剥离**只含 split** 的改动（见报告 §4：去掉 zh_CN.po 翻译、去掉本机草案路径注释、补 `po/POTFILES.in`、改 `tests/test-load-layouts.c` 认 `-split` 后缀） | `0001-osk-widget-Add-split-two-thumb-layouts.patch` |
| 4 | 单 commit `3a2176c`（`Closes: …/issues/72` + `Signed-off-by` + `Assisted-by`） | `artifacts/commit.log` |
| 5 | aarch64 交叉构建 `meson setup` + `ninja` rc=0 / 0 warning；`meson test` 11/11 rc=0 | `artifacts/{meson-setup,ninja-build,meson-test,build-summary}.log` |
| 6 | 几何自检 PASS（13 个负控制全红） | `artifacts/geometry-selftest.log` |
| 7 | `git apply --check` 对上游 main 纯树 rc=0 | `artifacts/apply-check.log` |
| 8 | 推 fork `osk-split-layouts` + push option 建 Draft MR | `SENT.md` / `artifacts/git-ls-remote.log` |

## 网路可用后的两步（可复制即用）

```sh
# A) 把 MR 描述换成多行分段版（iid 350；文件已备好，行/字符同量级）
glab mr update 350 --description "$(cat patches-userland/stevia-split-kbd-upstream-20261215/MR-DESCRIPTION-multiline.md)"
#   并回读比对：
glab mr view 350 --output json | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["title"], d["sha"], d["draft"], len(d["description"]))'

# B) 看 CI（sanity: ci-fairy check-commits --signed-off-by；check-po；test-layouts；format-check）
glab ci status --branch osk-split-layouts

# C) 若维护者要求改标题/正文（改 commit 时同时改描述；不要新开 MR）
cd ~/elden-cache/trees/active/stevia-upstream-20261215
git commit --amend -F -   # 改完
git push --force-with-lease git@gitlab.gnome.org:xuqianhui1001/stevia.git HEAD:refs/heads/osk-split-layouts
```

## 回滚 / 撤回

- 撤回 MR（网路可用）：`glab mr close 350`（需要时再 `git push --delete`）。
- 本机树：`bash scripts/tree-lease.sh release stevia-upstream-20261215`（树里 `meson.build`
  有一行未提交的 build-env delta；`release` 会 `worktree remove --force`，那是本 lane 的
  临时构建树，不是原工作树）。
- 设备的 v2/v3 自编件与 `dpkg-divert`/`apt-mark hold` 未被本 lane 触碰（本 lane **零设备写**）。
