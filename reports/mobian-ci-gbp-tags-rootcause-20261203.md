# Mobian CI：504 的最终根因 = `gbp pull` 无条件 `git fetch --tags`

2026-12-03 21:1x，实测链（全部可复跑）。

## 1. 源码读数（不要再猜）

`git-buildpackage` 的 `gbp pull` 主循环（`gbp/scripts/pull.py`，取自 salsa `agx/git-buildpackage` master）：

```python
repo.fetch(rem_repo, depth=options.depth)            # L179
repo.fetch(rem_repo, depth=options.depth, tags=True) # L180  ← 无条件抓全部 tag
```

⇒ 在**内核仓**（本仓 6172 个 tag，绝大多数指向整棵历史）里，第二次 fetch 等于把全部 tag 指向的对象拉下来；`--tags` 会**覆盖** `remote.origin.tagOpt=--no-tags`，所以项目变量改 tagOpt 无效（已实测）。

## 2. 本机复现（同一 fork、同一浅克隆）

```bash
git init sim && cd sim && git remote add origin https://salsa.debian.org/xuqianhui/qcom-linux.git
git fetch --depth=1 origin mobian-sm8750-7.2     # 3.1 s
git fetch origin                                  # 3.2 s   （= pull.py L179）
git fetch --tags origin                           # 64.8 s 后失败（= pull.py L180）← CI 的 60 s 上限
git fetch --depth=1 --tags origin                 # 3 min 20 s 仍未完（更深，不是解）
```

CI 侧时间线一致：`gbp:info: Fetching from default remote` → **60 s** → `RPC failed; HTTP 504`。

## 3. 已排除的假设

| 假设 | 反证 |
|---|---|
| fork 分支太多（53 条） | 删到 1 条后仍 504；runner 浅克隆耗时 38 s→49 s 无改善 |
| tag 自动跟随可被禁 | `remote.origin.tagOpt=--no-tags` 项目变量已生效，仍 504（被 `--tags` 覆盖） |
| 加 `--depth=1` 可解 | `gbp pull --depth=1` 对 L180 同样带 tags ⇒ 本机 3 min 20 s，更慢 |
| 删掉 5007 个内核 tag 可解 | 已删（剩 2015 个 mobian/upstream/其他），**仍 504** —— 剩余 tag 仍指向老历史 |

## 4. 长期修法（真正的上游落点）

1. **gbp（agx/git-buildpackage）**：给 `pull` 加 `--no-tags`，内核仓场景默认不抓 tag（一行 `if not options.no_tags:`）。
2. **salsa-ci（salsa-ci-team/pipeline）**：`SALSA_CI_GBP_PULL_ARGS` 一类的透传变量，或「`git rev-parse --is-shallow-repository` 为 true 时跳过 tag fetch」。
3. **mobian packaging-tools**：等 1/2 落地后，在 `generated-ci.yml` 里设置该变量即可；单独改 packaging-tools 无法绕开 L180。

## 5. 本次已做、可复现的动作

- fork `xuqianhui/qcom-linux`：删 52 分支（台账 `out/mobian-fork-branches-20261203/ledger.tsv`）、删 5007 个非 mobian/upstream tag（restore = 从上游/`kernel.org` 重抓）。
- 项目变量：`SALSA_CI_DISABLE_BUILD_PACKAGE_I386=1`（有效：i386 job 不再出现，失败 3→2）。
- 每次改动的 pipeline 读数：1226187（原始）→ 1228977 → 1228995 → 1229000 → 1229010，均为 `test-build-any/all` success + `build`/`build source` 504。
