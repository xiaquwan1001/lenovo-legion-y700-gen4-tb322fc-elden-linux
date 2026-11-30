# salsa fork `mobian-sm8750-7.2` 的 CI 为什么红 —— 定因（2026-11-30，主机侧，零外部写入）

> 触发：D10 g 轮发现 fork 新建分支后 pipeline `1226187` fail（Outlook 两条 `Failed pipeline` 通知）。
> 本报告只回答「红是不是我们内容的错」，并给后续推分支时的处置口径。
> 所有读数为 2026-11-30T03:4x–04:0xZ 匿名 API / 本地复跑；无 PAT，未点任何 `play`。

## §0 一页结论

1. **不是我们内容的错**：本地用分支头 `48bccc69` 复跑 `dpkg-source -b .`，立即报
   `cannot build with source format '3.0 (quilt)': no upstream tarball found at ../linux_7.2.15.orig.tar.*`
   ⇒ salsa 的 Debian 通用 CI（`build source` / `build` / `build i386`）对 **Mobian 式内核包装**结构性不适用
   （salsa-ci 期望 Debian 源包有 orig tarball；Mobian 树把源码整棵提交、由 Mobian 自己的 CI 只做 rebase 检查）。
2. **上游项目根本不跑这套 job**：`Mobian-team/devices/kernels/qcom-linux`（project `88694`）最近成功 pipeline 的 job 只有
   `generate-mobian-ci` + `execute-mobian-ci` → 下游 job **`linux-rebase` success**（不跑 Debian 构建）。
   我们的 fork（`120653`）跑的是 `generate-foreign-ci` → `execute-foreign-ci` → 下游 salsa-ci（`build`/`build source`/`build i386`）。
3. **fork 侧红是常态**：同实例其它 fork 的 mobian 分支同样红（`erebion/qcom-linux` 的 `mobian-6.7.2` 在更早的
   `extract-source` 阶段就 `script_failure`；`kimocoder` 的 `dev`、`agx` 的多个 ref 亦 failed）。
   ⇒ **结论：fork CI 红不构成对 `#61` 的技术否定**，下一轮推分支建议 `git push -o ci.skip`（或继续让它红并在 MR 说明里标一句）。

## §1 原始读数

| 项 | 命令 | 读数 |
|---|---|---|
| 我们的 pipeline | `GET /projects/120653/pipelines` | `1226187 failed mobian-sm8750-7.2 48bccc69 03:09:27Z→03:13:37Z` |
| bridge | `GET /projects/120653/pipelines/1226187/bridges` | `execute-foreign-ci failed → downstream 1226188 (project 120653)` |
| 下游 jobs | `GET /projects/120653/pipelines/1226188/jobs` | `build`(10743703) / `build i386`(10743704) / `build source`(10743705) = **failed/script_failure**；`test-build-any`(10743706) / `test-build-all`(10743707) = success；`lintian`/`blhc`/`autopkgtest`/`debrebuild`/`piuparts`/`test-uscan` = skipped |
| 上游同族成功例 | `GET /projects/88694/pipelines/1225932/{jobs,bridges}` | `generate-mobian-ci success` → `execute-mobian-ci success` → downstream `1225933` job = **`linux-rebase success`** |
| 上游最新几条 | `GET /projects/88694/pipelines` | `1225935 skipped mobian-sm6350-7.3` / `1225934 failed wip/tiol/7.3-sm6350` / **`1225932 success mobian-sm6350-7.2`** / `1225879 success mobian-sc7280-7.3` / `1225793 failed mobian-sdm845-6.12` |
| 其它 fork | `GET /projects/{109676,106321,105416,97337,94161,93635,92267,89444}/pipelines` | `106321 failed/dev`；`97337 failed/fp5-speaker`；`93635 canceled/mobian-sdm670-6.12`；`92267 failed/{lsm,cross-6.8,boot-vs-relr}`；`89444 failed/mobian-6.7.2`；其余无 pipeline |
| `89444` 下游 jobs | `GET /projects/89444/pipelines/642482/jobs` | **`extract-source` failed/script_failure**，其余 skipped |
| 本地复跑（决定性） | 见 §2 | `dpkg-source: 错误: cannot build with source format '3.0 (quilt)': no upstream tarball found at ../linux_7.2.15.orig.tar.{bz2,gz,lzma,xz}` |
| job trace | `GET /projects/120653/jobs/10743703/trace` | **401 Unauthorized**（匿名读不到；无 PAT ⇒ 不推断 trace 内容，改由本地复跑定因） |

## §2 本地复跑（工作树，不写 fork）

```bash
cd /home/xuqianhui/elden-cache/build/mobian-mr-20261129/qcom-linux   # 本地有 48bccc69 对象
git worktree add --detach /tmp/mobian-src 48bccc69
head -12 /tmp/mobian-src/debian/changelog
#  ⇒ linux (7.2.15-1) unstable; urgency=medium … 7.2 LTS package for Lenovo Y700 Gen 4 …
cd /tmp/mobian-src && dpkg-source -b .
#  ⇒ dpkg-source: 错误: cannot build with source format '3.0 (quilt)':
#     no upstream tarball found at ../linux_7.2.15.orig.tar.{bz2,gz,lzma,xz}
```

`debian/source/format` = `3.0 (quilt)` 且无 orig tarball ⇒ salsa-ci 的 `build source` 必红；`build`/`build i386`
依赖同一源包流程，同样在早期 `script_failure`（与 job 状态一致）。

## §3 处置口径（不动 fork 设置，无 owner PAT）

- **不修 fork 的 CI/CD 配置**：改它需要 Maintainer 权限的 PAT，本机没有 salsa PAT（`secret-tool` 仅 gnome/gitlab.com，`glab` 无 salsa host）。
- **下一轮推分支**：`git push -o ci.skip`（GitLab push option）即可不再产生红色通知；`#61` 的技术叙事不受影响。
- **若维护者问起 pipeline**：答案是「fork 跑的是 Debian 通用 salsa-ci，Mobian 包装格式为 `3.0 (quilt)` 无 orig tarball ⇒ 结构性红；
  上游项目用 `generate-mobian-ci`/`execute-mobian-ci` 只跑 `linux-rebase`」，并给本报告 §1/§2 的读数。
- **不做**：不开新 issue 解释 CI、不把 fork CI 红写进 `#61` 主叙事（维护者没问）。
