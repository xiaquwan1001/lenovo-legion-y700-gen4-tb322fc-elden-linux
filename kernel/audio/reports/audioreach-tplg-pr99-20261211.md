# audioreach-topology PR #99（第七十五轮续，2026-12-11）— 已提交并回读

> 授权：用户 2026-12-11 会话内「h37、h35可发」（H37 = PR push + 开 PR）。
> 背景：Dmitry Baryshkov 2026-12-10T12:17Z 要求 TPLG 改投该仓；我方 12-11T02:11:50Z 回信已声明会提。
> 备料 = `out/audioreach-topology-pr-20261211/`（lane U）；本轮只做 push 与开 PR。

## 1 读数

| 项 | 读数 |
|---|---|
| PR | **#99** `sm8750: Add Lenovo Y700 Gen4 topology` — https://github.com/linux-msm/audioreach-topology/pull/99 |
| 状态 | `OPEN`、`head=sm8750-lenovo-y700-gen4`、author `xiaquwan1001` |
| 文件 | `CMakeLists.txt`（+T1 行）、`sm8750/SM8750-Lenovo-Y700-Gen4.m4`（77 行） |
| 提交 | `9f4c0a4`（基点 `993a17d` = r65 复现点），作者/分支 tip = `xiaquwan1001/audioreach-topology` |
| 正文 | 与 `PR-BODY.md` **逐字相等**（1359 B；`gh pr view --json body` 回读比对 True） |
| 构建硬判据 | 仓内 `cmake --build build --target topology_Lenovo-Y700-Gen4` ⇒ **18236 B / sha256 `c6fffdbc…73eb42`**（与设备在跑件 `cmp` 相等；阴性对照见 `BUILD-LOG.txt` §5） |

## 2 动作序列（可复现）

```sh
# 仓 = out/audioreach-topology-pr-20261211/repo（全量克隆，基点 993a17d）
git checkout -B sm8750-lenovo-y700-gen4 9f4c0a4596ad422d3e5d9f1a1a90bac4cb26ee60
gh repo fork linux-msm/audioreach-topology --clone=false        # → xiaquwan1001/audioreach-topology
git remote add fork https://github.com/xiaquwan1001/audioreach-topology.git
git push -u fork sm8750-lenovo-y700-gen4                        # [new branch]
gh pr create --repo linux-msm/audioreach-topology --base main \
  --head xiaquwan1001:sm8750-lenovo-y700-gen4 \
  --title "sm8750: Add Lenovo Y700 Gen4 topology" --body-file PR-BODY.md
gh pr view 99 --repo linux-msm/audioreach-topology --json number,url,state,title,body,files,headRefName,author
```

## 3 回读

- `out/audioreach-topology-pr-20261211/pr-99-readback.json`（`gh pr view --json` 全量落盘）
- 台账：`TASKS/UPSTREAM.md` N4 行、`TASKS/HUMAN.md` H37 行已改「已提」。

## 4 待办 / 风险
- 维护者若要求 m4 中文注释英文化、或问 `SKIPSYNC` 为何不加 `qcom/sm8750`（README §4 已备理由）⇒ 按评论改分支再 push（同 PR，不新开）。
- linux-firmware 侧不再重投（撤回信在档）；该仓维护者会在下次 release 带入二进制。
