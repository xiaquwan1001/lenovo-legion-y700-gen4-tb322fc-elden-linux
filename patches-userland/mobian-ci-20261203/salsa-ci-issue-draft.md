# 拟投 salsa-ci-team/pipeline（issue 或 Draft MR）

**标题**：`build jobs: gbp pull fetches all tags and times out on kernel repos (HTTP 504)`

**正文**：

`*build-script-extract-source` runs `gbp pull --ignore-branch --pristine-tar --track-missing`, and gbp's pull fetches twice (`gbp/scripts/pull.py`):

```python
repo.fetch(rem_repo, depth=options.depth)             # plain
repo.fetch(rem_repo, depth=options.depth, tags=True)  # all tags, unconditionally
```

On kernel packages (our repo has 6172 tags, most pointing into the full kernel history) the second fetch has to serve all of that. With the shallow clone CI creates, the server answers `HTTP 504` after 60 s, so every `build*` job dies while `test-build-any` / `test-build-all` pass.

Same repository, shallow clone, measured locally:

```
git fetch --depth=1 origin mobian-sm8750-7.2   3.1 s
git fetch origin                               3.2 s
git fetch --tags origin                       64.8 s, fails (HTTP 504)
```

`remote.origin.tagOpt=--no-tags` does not help, `--tags` overrides it, and `gbp pull --depth=1` does not help either (the tag fetch is depth-limited too: 3 min 20 s, still incomplete).

Would you accept either
- a `SALSA_CI_GBP_PULL_ARGS` passthrough (so projects can tune), or
- skipping the tag fetch when `git rev-parse --is-shallow-repository` is true?

I can send a patch for either.

---

## 附：为什么不投 Mobian packaging-tools

`mobian-ci.yml` 只是把 salsa-ci 的 `recipes/debian.yml` include 进来；`gbp pull` 的两次 fetch 都在 salsa-ci 里，改 packaging-tools 只能整体覆盖 build job（脆、且与上游 salsa-ci 版本脱钩），修不了本问题。
