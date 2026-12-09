## #885 自检脚本（selftest）对环境变量敏感：继承 `GIT_DIR` 会把临时夹具仓指回外层仓，pre-commit 上必假红

**日期**：2026-12-09（跨会话上报 + 本会话修复实测）
**类别**：门禁/selftest 设计 / git 环境隔离

## 事实

- **现象**：`scripts/doc-sink-verify.py --selftest` 在 `GIT_DIR=<仓库绝对路径>` 下第 8 例（`--baseline-rev` 临时仓 `git show`）必红（9/10，rc=1）；
  同一命令干净环境 10/10。复现：`env GIT_DIR=/home/xuqianhui/.git scripts/check-doctor.sh --staged-fast` ⇒ rc=1（`GIT_DIR=.git` 不复现）。
  后果 = pre-commit 钩子在纯文档提交上误报 `[FAIL] S1 真值件 --selftest`（今天 20:5x 上报人命中两次；手工全量 `check-doctor` rc=0）。
- **根因**：selftest 在 `tempfile.mkdtemp()` 里 `git init/add/commit` 并用 `git show`，但**沿用调用方的 env**；
  `GIT_DIR` 一旦被继承，临时仓的三条 git 命令全部指向外层仓 ⇒ `git show HEAD:base.md` 取不到夹具内容（或 `commit` 无事可做）。
- **修法**（本轮已落）：新增 `_git_env()`，剥掉 `GIT_DIR / GIT_WORK_TREE / GIT_INDEX_FILE / GIT_OBJECT_DIRECTORY /
  GIT_ALTERNATE_OBJECT_DIRECTORIES / GIT_COMMON_DIR`；`git_show_text()` 与 `_rev_case()` 全部改用它；
  每个 rev 用例改 `tempfile.mkdtemp(prefix='revrepo-', dir=tmp)`（原实现固定 `revrepo` 目录，第二次调用会踩已存在的仓）。
  并**新增自检用例 8b**：「继承 `GIT_DIR=<repo>` 时 `--baseline-rev` 仍须 rc=0」——即把复现条件写进门里。
- **验收**：`--selftest` **11/11**（干净环境与 `env GIT_DIR=<repo>` 两个环境都 11/11）；
  `env GIT_DIR=<repo> bash scripts/check-doctor.sh --staged-fast` **rc=0**（上报的复现不再成立）。

## 判据（一分钟自查）

- **①** 任何 selftest 里起 `git`/`hg`/`svn` 的夹具，先 `unset` 该工具的定位类环境变量；或一律 `git -C <tmpdir>`。
- **②** 把「已知的外部环境噪声」写成一条显式 selftest 用例（本例 8b）；只修不断言 = 下次重构会静默退回去。
- **③** 临时目录/仓库名必须唯一（`mkdtemp`），固定子目录名会让「同一用例跑两次」变成新的假红源。

## 指针

- 修正件 = `scripts/doc-sink-verify.py`（`_git_env()` / `_rev_case()` / 用例 8b）
- 上报原文与旁证 = 本会话转述（`GIT_DIR` 相对/绝对之差、pre-commit 两次命中、手工全量 rc=0）
- 同族 = `PITFALLS #97`（门禁脚本全仓 grep 与 grep rc 误判）
