# 双推审计与修补（2026-12-11 晚，平板侧改走 USTC GitLab 的前置）

> 背景：平板上 **github.com / codeload / gitee 的 443 全挡**（实测 TCP CLOSED），只能 ustcnet
> （校园网内：`api.llm.ustc.edu.cn`、`git.ustc.edu.cn`、mirrors、pypi、npmmirror 全通）。
> 所以平板上能拿到的代码只有 **USTC GitLab 镜像** ⇒ 本地仓必须"双推 + 镜像最新"。
> 判据脚本：`/tmp/dualpush-audit.sh`（逐仓 `git ls-remote` 对 ustc 与 github fork 两列取 sha）。

## 1. 审计结果（修补后，本地 = 两列 sha 即一致）

| 仓 | 分支 | 本地 | USTC | github fork | 未提交 | 结论 |
|---|---|---|---|---|---|---|
| Median | main | 83bce9a9 | 83bce9a9 | 15996311 | 0 | **新加镜像并同步**；github fork 落后 |
| PiliPlus | main | 571bcbca | 571bcbca | 571bcbca | 0 | **镜像分叉已合（见 §3）** |
| pi-plugins | main | 5c4d4c21 | 5c4d4c21 | 5c4d4c21 | 0 | 已补推 6 个提交 |
| pi-hub | master | dd0e941 | dd0e941 | — | 0 | 已补推 |
| Bettbox | chore/flutter-3.50.1-linux | 4fb58e4d | 4fb58e4d | — | 0 | **新加镜像** |
| coolapk-desktop-dev | fix/mobile-context-menu-labels | 45d3dd3f | 45d3dd3f | 45d3dd3f | 0 | 分支原先没推到 ustc，已补 |
| gopeed | fix/create-task-default-directory | 18da8201 | 18da8201 | 55e21223 | 1 | 新加镜像；fork 落后 |
| host-tools | master | ba9a670c | ba9a670c | — | 0 | 新加镜像（原无任何远端） |
| host-budget | main | 0ed78183 | 0ed78183 | 0ed78183 | 0 | 已补推 2 个提交 |
| hw-stability / mprime | master | de22134f | de22134f | fad753cb | 2 | 已补推 5 个；fork 落后 |
| limbus-auto | master | dcd81b93 | dcd81b93 | dcd81b93 | 8 | 已补推 89 个提交 |
| lobcorp-lcdevkit | r356-scroll-anim | 2b738ad5 | 2b738ad5 | a247a027 | 0 | 已补推 13 个；fork 落后 |
| lobcorp-remake-rs | master | ceab22cd | cf972f4b | 9e423f54 | 2 | 已补推 342 个（审计后又有新提交，见 §4） |
| litellm | main | 6eccf870 | 6eccf870 | 6eccf870 | 0 | 本就一致 |
| mpv-repro | feat/vendor-1466 | 5b7433a8 | 5b7433a8 | 5b7433a8 | 1 | 新加镜像 |
| netease-cloud-music-api | master | 7977bdf0 | 7977bdf0 | 无此分支 | 0 | 已补推；fork 缺分支 |
| netease-mini-player | main | ff343f4d | ff343f4d | ff343f4d | 0 | 本就一致 |
| P40pro | main | 40c9173b | 40c9173b | 4b3d5d3c | 0 | 已补推 14 个；fork 落后 |
| y700-elden | main | b77a71d2 | b77a71d2 | 68590d4b | 10 | 已补推 22 个；fork 落后 |
| android-dev | master | d3c2315f | — | — | 4 | 无任何远端（本地仓，244K），按"不入镜"处理 |
| Lightning-Browser / LTBox | main | — | — | — | 0 | 领先上游 0 提交 = 纯上游副本，**不需要镜像** |

## 2. 本次动作（全部在校内网、SSH、`timeout -k` 包住）

- 补推已有镜像（`git-ustc-sync HEAD`）：host-budget(2)、hw-stability(5)、limbus-auto(89)、
  lobcorp-lcdevkit(13)、lobcorp-remake-rs(342)、netease-cloud-music-api(3)、P40pro(14)、
  pi-plugins(6)、y700-elden(22)、coolapk-desktop-dev(新分支)。
- **新加 USTC 镜像**（push-to-create，`xqh/<name>`，私有）：Median、PiliPlus、pi-hub、Bettbox、
  gopeed、mpv-repro、host-tools；并给每个仓加了 `ustc` remote，以后 `git-ustc-sync` 直接可用。

## 3. PiliPlus 的分叉（这次唯一需要判断的地方）

- USTC 上 `main` 比本地多 2 个提交（`aabccb759` .gitignore 忽略 `.pi/fabric/`+`*.apk`、
  `b35ae9e68` 新增 `AGENTS.md` 本机事实层 32 行），本地 `main` 比共同祖先多 250 个提交且**没有** AGENTS.md
  ⇒ 直接推会被 gitlab 拒（`main` 是保护分支，禁止 force push；实测 `pre-receive hook declined`）。
- 处置：`git fetch` ustc → 打 `ustc-diverged-20261115` tag（已推，留档）→ `git merge ustc/main`
  （唯一冲突 `.gitignore`，取并集：保留 `!/test/**` 与 `.pi/fabric/`、`/*.apk`）→ 合并提交 `571bcbca`
  ⇒ 此时 ustc 已在本地历史中，**fast-forward 推送成功**（`b35ae9e68..571bcbca`）。

## 4. 平板上怎么用（已切换为 git，而非 rsync 铺）

- 平板 `~/.ssh/id_rsa` 与宿主**同一把 key**，已登记在 USTC GitLab：`git ls-remote git@git.ustc.edu.cn:xqh/Median.git`
  在平板上直接通 ⇒ 平板可以 clone/pull，不需要宿主中转。
- 平板现有三仓已加 `ustc` remote 并 `reset --hard ustc/<branch>`：Median `83bce9a9`（2.8.1 / versionCode 111）、
  PiliPlus `571bcbca`、pi-plugins `5c4d4c21`。

## 5. 遗留（需要你点头或由别的会话收）

1. ~~**github fork 落后**~~ ⇒ **用户裁定（2026-12-11 23:xx）：只补 `gopeed` 与 `Median`，其余 fork 不推**（其余仓的上游侧 CI 无用）。
   执行读数：`Median` fork 已等于本地 `83bce9a9`（无动作）；`gopeed` fork 原为 `55e21223`（比本地多 1 merge + 1 fix，
   该 fix 的内容本地已通过 `6332a106`（upstream #1752）具备，patch-id 同 `61d35e7a1ae11fcc`）⇒ 留档 tag
   `fork-diverged-20261208` 后 `--force-with-lease` 推到 `18da8201`，核对回读一致。
2. **未提交改动**：y700-elden 10、limbus-auto 8、android-dev 4、hw-stability/mprime 2、
   lobcorp-remake-rs 2（且审计后又出现新提交 `ceab22cd`，说明另有会话在动这个仓）、gopeed 1、mpv-repro 1。
3. `android-dev` 无远端；若还要留，建议单独建 `xqh/android-dev` 镜像（244K，可忽略）。
