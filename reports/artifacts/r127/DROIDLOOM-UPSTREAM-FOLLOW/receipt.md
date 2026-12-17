# r127 lane C 回执（DROIDLOOM-UPSTREAM-FOLLOW，2026-12-17T11:18Z）

## 1 结论一行

上游推进到 **`v0.1.0-67`（`7fc42b5`，2026-12-17T09:51:14Z）**；T110 22 行台账现算 **retire 15 / keep 7 / unknown 0**（keep 7 行逐条维持，自动退役判据 `held`/`key_target` 在 67 仍 0 命中）；四条我方 open issue 零维护者回复 ⇒ **本轮外发 0 条**（草稿标未发）；设备 66 与 67 差 3 提交（UnifiedPush + 后台开关），不触我方 keep 面，是否升级待裁。

## 2 产物绝对路径

- 报告：`/home/xuqianhui/y700-elden/reports/droidloom-upstream-follow-r127-20261217.md`
- 原始读数：`/home/xuqianhui/y700-elden/reports/artifacts/r127/DROIDLOOM-UPSTREAM-FOLLOW/`
  - `releases.txt` / `assets-66-67.txt` / `base-assets.txt` / `local-tree.txt` / `diff-66-67.txt` / `t110-recheck-67.txt` / `watchlist.txt` / `issues-all-by-updated.txt` / `upstream-check.log` / `issues-check.log` / `started.txt`
- 裸镜像（只读上游，含 67 对象）：`/home/xuqianhui/y700-elden/out/droidloom-r127-20261217/upstream.git`
- 草稿（未发）：`/home/xuqianhui/y700-elden/out/droidloom-r127-20261217/draft-106-not-sent.md`、`/home/xuqianhui/y700-elden/out/droidloom-r127-20261217/DRAFT-STATUS.md`
- `out/github-r127*/SENT.md`：**无**（本轮 0 外发）
- `patches-userland/droidloom-*-20261217/`：**未建**（未派生 67 补丁集）

## 3 关键数字 + 复现命令

| 数字 | 值 |
|---|---|
| 最新 release / tag / main | `v0.1.0-67` / `7fc42b5`（`7fc42b50a3d3395e761d0786dc3d0cc9d4268b0b`）/ `7fc42b5`「Package release 67」@ 2026-12-17T09:38:25Z；published 2026-12-17T09:51:14Z；`v0.1.0-67..gh/main = 0` |
| 66→67 | 3 commits、15 files、+1190/−5；`text_input.rs` 未动；`main.rs` +3（`mod push`）；新增 `push/mod.rs` +651 |
| packages/aarch64 | 总资产 289；aarch64 image/runtime 到 67；aarch64 base **仍 0.1.0-49**（903 293 629 B） |
| issue（现查 2026-12-17T11:10–11:18Z） | 全仓 135（open 32 / closed 103）；`#106` open/1（我方，零回复）；`#119` open/1（我方，零回复）；`#121` open/1（我方，零回复）；`#130` open/0（我方）；`#112` closed（bot by design）；`#74` closed/3（已拒）；`#65` closed/4 |
| T110 台账（22 行） | retire **15** / keep **7** / unknown **0**；keep 7 行本轮现算 retire **0** / keep **7** / unknown **0** |
| 自动退役判据 | 5 个已含 sha（8fea479/55ceff2/d6a695d/e22c6ff/63d0443）对 `v0.1.0-67` **5/5 YES**；`held`（text_input.rs）**0 命中**；`key_target`（全树）**0 命中**；`packaging/` 无 `debian/` |
| local 补丁重放预检 | 66 的 `0002`/`0003` 对 v0.1.0-67 `git apply --check` 各 **rc=0**，apply **rc=0** |
| 外发 / 设备动作 | **0 / 0** |

复现命令（代理 + timeout 已套）：

```sh
cd /home/xuqianhui/y700-elden
export https_proxy=http://127.0.0.1:7890 http_proxy=http://127.0.0.1:7890
timeout -k 5 60 gh api 'repos/denialwm/droidloom/releases?per_page=10' --jq '.[]|"\(.tag_name)\t\(.published_at)"'
timeout -k 5 60 gh api repos/denialwm/droidloom/commits/main --jq '"\(.sha[0:7]) \(.commit.committer.date) \(.commit.message|split("\n")[0])"'
timeout -k 5 60 gh api 'repos/denialwm/droidloom/releases/tags/packages' --paginate --jq '.assets[]|select(.name|test("base.*aarch64"))|.name'
for n in 106 74 65 112 119 121 130; do timeout -k 5 60 gh api repos/denialwm/droidloom/issues/$n --jq '"#\(.number) \(.state) c=\(.comments) u=\(.updated_at)"'; done
git -C out/droidloom-r127-20261217/upstream.git grep -n held v0.1.0-67 -- graphics/droidloom-wayland/src/text_input.rs; echo rc=$?
git -C out/droidloom-r127-20261217/upstream.git grep -n key_target v0.1.0-67; echo rc=$?
for s in 8fea479 55ceff2 d6a695d e22c6ff 63d0443; do git -C out/droidloom-r127-20261217/upstream.git merge-base --is-ancestor $s v0.1.0-67 && echo "$s YES"; done
git -C out/droidloom-r127-20261217/upstream.git diff --stat v0.1.0-66 v0.1.0-67 | tail -1
# 重放预检（临时树）
mkdir -p /tmp/dl67 && git -C out/droidloom-r127-20261217/upstream.git archive v0.1.0-67 | tar -x -C /tmp/dl67 && cd /tmp/dl67 && git apply --check /home/xuqianhui/y700-elden/patches/local/droidloom-66/0002-*.patch && git apply --check /home/xuqianhui/y700-elden/patches/local/droidloom-66/0003-*.patch
# gate
cd /home/xuqianhui/y700-elden && bash .pi/plans/2026-12-17-r127/gate.sh --lane c; echo gate_rc=$?
```

## 4 未决 + 待裁

1. **是否升 67（待裁）**：67 是功能增量（UnifiedPush + Settings 后台限制），不修我方任何 open issue，不触 keep 面；若沿用「跟上上游最新即可」口径 ⇒ 下一轮派生 `scripts/droidloom-67-upgrade.sh` + `patches/local/droidloom-67/`（重放已 rc=0）并在设备窗口升级；否则设备继续守 66（无已知缺陷压力）。本 lane 未派生脚本/补丁集、未动设备。
2. **外发触发条件未到（未决）**：`#106`/`#119`/`#121`/`#130` 全部零维护者回复；下一轮判据 = 对应 issue 评论数上升或出现非 `xiaquwan1001` 评论。草稿 `draft-106-not-sent.md` 已标未发。
3. **T110 台账 / TASKS / D24 未写**：按边界留给父会话收口（报告 §1.2 可直接抄入 T110 轮次记录：对 67 现算 retire 15 / keep 7 / unknown 0，无判词变化）。
4. **限制**：设备在役 66 读数取自上轮 r96 记录（本轮零设备）、67 未编译未上机、上游读数为 11:10–11:18Z 快照。
