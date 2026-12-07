# droidloom 上游跟进 · 第四十九轮（2026-12-08，零设备、零外发）

> lane C（`.pi/plans/2026-12-08-第四十九轮/PLAN.md`）。只读 `git fetch` + `gh api`，未发 issue/评论/MR，未碰设备。

## 1. 上游代次读数（数字先行）

- `timeout -k 300 600 git -C ~/src/droidloom fetch --all --tags` ⇒ rc=0；唯一增量 = `fork/feat/fedora-desktop` eb0b246..9ddaa25（fork 侧，非上游主线）。
- **origin/main head = `708779d`「Package release 63」——与第三十六轮基线完全相同，上游零推进。**
- **`git rev-list --count v0.1.0-63..origin/main` = 0**。
- tag 清单（`git tag -l 'v0.1.0-*'` 最新四个）：`v0.1.0-60 / 61 / 62 / 63`；**63 之后没有任何新 tag**。
- 最新两个 tag 日期（`git log -1 --format='%h %ad %s' --date=short <tag>`）：
  - `v0.1.0-62` = `da5bf35` 2026-12-04「Package release 62」
  - `v0.1.0-63` = `708779d` 2026-12-04「Package release 63」（两个均为 12-04 已知发布，非本轮新增）
- 结论：**无新 tag ⇒ 无逐 tag 变更摘要可写**（本轮要求项空转，本身就是读数）。63 顶部附近实质提交仍是 `2f85dda`（跨 Android/host 开链接）、`b2df579`（仅闹钟唤醒）、`c45de83`（只编 Rust 文档）。

## 2. 四个 issue 现查（`timeout 60 gh api repos/denialwm/droidloom/issues/<n>` + `/comments`）

| issue | state | 最后更新 | 最后一条人类评论首句 | 是否改变我们的判词 |
|---|---|---|---|---|
| #106（Debian/arm64 打包） | open, 1 comment | 2026-12-06T12:15:50Z（= 我方那条评论，此后零回复 ~2 天） | 我方：「The Ubuntu/Debian packages in `dist/distros` are converted from the x86_64 pacman packages…」 | **否**。仍 open、仍只有我方一条评论，按口径不催；T110 #21 判词不变 |
| #74（键路由） | closed, 3 comments | 2026-12-04T12:38:29Z | 维护者（synthia-si[bot]）：「The backspace problem is #75, fixed in release 57, so I'm closing this one.」 | **否**。维持「上游已拒」，T110 #9 判词不变（keep） |
| #79（横竖屏拉伸） | closed, 4 comments | 2026-12-04T12:23:43Z | 维护者：「Thanks for the capture, it settled this. It isn't a phoc bug…」 | **否**。已由 `63d0443`（57 内，T110 #16）收口 |
| #65（text input） | closed, 4 comments | 2026-11-28T22:25:57Z | 我方：「Retested on `0.1.0-52`… confirmed fixed」 | **否**。52 收口但 `b30e8d8` 不触 `text_input.rs`，T110 #8 判词不变（keep） |

### ≥63 之后新开的 issue / PR 扫描（`gh api …/issues?state=open&sort=created` + `pulls`）

- 新开（12-05/12-06）：#100（识别 mainline `adreno` GPU 驱动——**与我们 SM8750 主线化相关**）、#101（LaneWatcher JNIEnv abort）、#102（空 inset 占位 34dp/17dp）、#103（重聚焦黑闪）、#104（Chrome 首绘不刷新）、#105（CRIWARE/Unity）、#107（`presentation_time.rs:136` panic）、#108（NixOS）、#109（图片剪贴板挂起）。
- **text input / key routing / packaging 三类：0 命中**（#94「input mapping」为 12-04 = 63 同日，且是键位映射不是路由）。
- `gh api repos/denialwm/droidloom/pulls?state=open` ⇒ **HTTP 404**（该仓不开 PR 面或无开放 PR，历来如此）。
- 重点关注候选：**#100**（mainline adreno）是上游首条直接命中我们主线 GPU 场景的 issue，值得下轮跟读其进展。

## 3. T110 七条 keep 逐条复核（判据全部现查，非旧读数）

判据命令（`git -C ~/src/droidloom`）：
- `git grep -n held v0.1.0-63 -- '*text_input*'` ⇒ **0 命中（rc=1）**；对 origin/main 同样 0（rc=1）。
- `git grep -n key_target v0.1.0-63` ⇒ **0 命中（rc=1）**；对 origin/main 同样 0（rc=1）。
- `git merge-base --is-ancestor` 对 8fea479/55ceff2/d6a695d/e22c6ff/63d0443 × origin/main ⇒ **5× YES**。
- `ls ~/src/droidloom/packaging/` ⇒ **无 `debian/`**（只有 fedora/nixos/arch 等）。

| T110 # | 判词 | 依据 |
|---|---|---|
| #8 text_input `held` | **keep** | `held` 在 63 与 origin/main 均 0 命中；上游无跟踪 issue |
| #9 `key_target` | **keep** | 同上 0 命中；#74 已拒，重开需 ≥61 的 `WAYLAND_DEBUG` 复现 |
| #18 61-upgrade 夹具注释 | **keep** | 部署夹具不进上游；注释第二轮已修，本轮无漂移证据（无新代次） |
| #19 supervisor-repro | **keep** | 自检夹具；r1-mounts 已 retire 且脚本有 skip 分支，无需动 |
| #20 构建/部署脚本 | **keep** | 本机编译/历史代次夹具；63 后无新代次，55 仍是回滚目标 |
| #21 Debian packaging（上游候选） | **keep（上游候选）** | origin/main `packaging/` 仍无 `debian/`；#106 仍 open 且零回复 |
| #22 本机 main 领先提交 | **keep** | `origin/main..main` = `3908d66` 1 条（本机特例，不可上游） |

**计数：retire 0 / keep 7 / unknown 0** —— 与第三十六轮基线一致，无判词变化（上游零推进是唯一原因）。

## 4. 本地 main vs origin/main（风险核对）

- `git log --oneline origin/main..main` = 1 条（`3908d66`，2026-11-28，本机 AGENTS.md 提示）⇒ **仍领先 1 提交、未 push**，与 T110 #22 记载一致。
- `git log --oneline main..origin/main` = 63 的 708779d 等（本地 main 停在 11-28，落后上游多提交，属台账预期状态）；`fetch` 后无合并冲突动作（本轮零写入到工作区）。

## 5. 下一动作（≤2）

1. **继续等**：触发条件不变 =「上游发布 >v0.1.0-63」或「#106 有回复」；在此之前 T110 无可退役项。
2. **下轮跟读 #100**（mainline `adreno` GPU 驱动识别）：这是首个直接命中我们主线 GPU 场景的上游 issue，若上游动了 GPU 后端选择，需回查 T110 #20/#22 的部署夹具是否受影响。

## 纪律自检

零设备写入、零外发（本轮所有 gh 调用均为只读 GET）；`TASKS/next/T110.md` 只追加轮次记录一节；其它 TASKS/INDEX/NEXT 未触碰。
