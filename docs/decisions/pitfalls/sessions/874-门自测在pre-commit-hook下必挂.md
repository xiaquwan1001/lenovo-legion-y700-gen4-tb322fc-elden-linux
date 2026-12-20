## #874 新的门自测在 pre-commit hook 下必挂：hook 注入 `GIT_INDEX_FILE`/`GIT_DIR` ⇒ 夹具 `git init` / `worktree add` 建不出来

**现象（2026-12-08 实测，一个半小时的假红）**：新写的两条门自测（`scripts/tree-lease.sh --selftest`、
`scripts/doctor/62-tree-lease.sh --selftest`）手工跑 **5/5、3/3 全绿**，但 `git commit` 被 `.githooks/pre-commit`
拦下，报 `[FAIL] 本门 selftest 失败（判据可能空转）` —— 同一份代码，两条路结论相反。

**根因**：`.githooks/pre-commit` 用 `check-doctor.sh --staged-fast` 跑门，而 git 在执行 pre-commit 时
**导出 `GIT_INDEX_FILE=.git/index`（以及 `GIT_DIR`/`GIT_PREFIX` 等）**。自测在 `/tmp` 造夹具仓时继承这些变量：

```sh
cd /home/xuqianhui/y700-elden
bash scripts/doctor/62-tree-lease.sh --selftest                      # 3/3 通过
GIT_INDEX_FILE=.git/index bash scripts/doctor/62-tree-lease.sh --selftest   # 1/3（X2/X3 抓 0 条）
GIT_INDEX_FILE=.git/index bash scripts/tree-lease.sh --selftest      # 1/5（N4 建 dirty 树时文件不存在）
```

`git init` 会写进父仓的 index 路径、`worktree add` 会认父仓的 `GIT_DIR` ⇒ 夹具仓根本不是独立仓，
断言随之失真（且**方向随机**：有时假绿有时假红，比稳定红更坑）。

**判据（怎么认）**：门自测手工绿、hook 红，或反过来 ⇒ 先按上面第三/四条命令**带上 `GIT_INDEX_FILE` 复跑**；
一致 = 真问题，不一致 = 本坑。

**修法（每个造 git 夹具的自测入口都适用）**：

```sh
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY \
      GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_PREFIX GIT_QUARANTINE_PATH
```

**影响面（下次要扫的）**：任何 `--selftest` 里 `git init` / `git worktree add` / `git clone` 的判据。
现役已修 = `scripts/tree-lease.sh`、`scripts/doctor/62-tree-lease.sh`；其余可用
`grep -ln 'git init\|worktree add' scripts/*.sh scripts/doctor/*.sh scripts/*.py` 自查，

**教训**：门的自测必须**在它真实被调用的环境里**也绿一次 —— 「手工跑绿」不等于「门绿」，
因为 hook 会改环境（同族：`PITFALLS #872` 的 `timeout "$f"` 在非可执行位下把门变成空转）。
