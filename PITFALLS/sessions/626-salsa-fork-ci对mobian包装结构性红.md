## #794 salsa fork 的 CI 红 ≠ 分支内容有问题：Debian 通用 salsa-ci 与 Mobian 包装结构性不兼容

**日期**：2026-11-30（D10 g 轮发现，父代理本地复跑定因）

### 现象

`salsa.debian.org/xuqianhui/qcom-linux` 新推的 `mobian-sm8750-7.2`（`48bccc69`）pipeline `1226187` **failed**：
`generate-foreign-ci` → `execute-foreign-ci` → 下游 salsa-ci `build` / `build i386` / `build source` = `script_failure`，
而 `test-build-any` / `test-build-all` = success。Outlook 收到两条 `Failed pipeline` 通知。

### 根因（两层）

- **① 包装格式**：Mobian 式内核树把源码整棵提交，`debian/source/format` = `3.0 (quilt)` 但**没有 orig tarball**
   ⇒ salsa-ci 的 `build source` 必红，`build`/`build i386` 走同一源包流程同样在早期失败。**本地复跑即可定因**：
   ```bash
   git worktree add --detach /tmp/mobian-src 48bccc69 && cd /tmp/mobian-src && dpkg-source -b .
   # dpkg-source: 错误: cannot build with source format '3.0 (quilt)':
   #   no upstream tarball found at ../linux_7.2.15.orig.tar.{bz2,gz,lzma,xz}
   ```
- **② CI 归属**：上游项目 `88694` 的 pipeline 只有 `generate-mobian-ci` + `execute-mobian-ci` → 下游 job **`linux-rebase`**
   （只做 rebase 检查，不跑 Debian 构建）；**fork 继承的是 Debian 通用 salsa-ci**，所以 fork 侧必跑 `build*`。

### 判据 / 事实

| 项 | 读数 |
|---|---|
| 上游成功例 | `88694` pipeline `1225932 success mobian-sm6350-7.2`；下游 `1225933` job = `linux-rebase success` |
| 我们的 fork | `120653` pipeline `1226187 failed`；下游 `1226188`：`build`(10743703)/`build i386`(10743704)/`build source`(10743705) `script_failure` |
| 别的 fork 同样红 | `89444` `mobian-6.7.2` 在 **`extract-source`** 阶段 `script_failure`；`106321 dev`、`92267 lsm/cross-6.8/boot-vs-relr` 均 failed |
| job trace | 匿名 `GET /jobs/10743703/trace` = **401**（无 salsa PAT）⇒ 不靠 trace，靠本地复跑 |

### 处置

- **不改 fork CI 配置**（需 Maintainer PAT，本机没有 salsa PAT）。
- 后续推分支用 `git push -o ci.skip`，不再产生红色通知；维护者若问，答「fork 跑 Debian 通用 salsa-ci vs Mobian 包装」并给本条目判据。
- 全账 = `archive/20261219-reports-old/mobian-fork-ci-diagnosis-20261130.md`。
