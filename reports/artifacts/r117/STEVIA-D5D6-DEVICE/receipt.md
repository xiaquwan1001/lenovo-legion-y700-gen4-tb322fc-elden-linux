# r117 lane A · STEVIA-D5D6-DEVICE 回执（2026-12-16）

## 结论

- **D5（hint 只画、不做长按候选）= PASS（真机）**：0003 落 r117 源树 → aarch64 `ninja` rc=0 → 备份在役 v3 `fc67b798…a439` → 部署新件 `8b13616a…19ab` + 重启 `mobi.phosh.OSK` → 布局菜单选 `英语（美国）(Split)`：**长按 q 无候选弹窗**（仅键预览 `q`，`symbols=[]` 语义）；**长按 e 对照只剩 `è é ê ë ē`（无 `3`）**；hint `1..0` 仍画在 q 行；逐键 `q e u i o` ⇒ `abqeuio`；横屏几何 = v3（u=53 / pitch 58 / 中央留白 ≈419 logical，静态门 `u=53 half=285 gap=419 (41.4%)` PASS）。
- **D6（竖屏 Transform 0 标定 + 逐键回放）= PASS（真机）**：0004 应用到 `scripts/device-ctl`（`--selftest` **100/100 PASS**，基线 95/95）；实机旋屏读到 `Transform: normal`（t=0，`Scale 3`）；TouchPoints 三点标定残差 **2.5 / 3.8 / 3.8 px**（<20，r78 t=270 同量级）；竖屏分栏 5 点回放 `q` + 左空格 + 左 `v` + 右空格 + 右 `v` ⇒ **`abq v v`**；中线 tap 无输入；越界 rc=2。**实机增量 0005**：`wlr-randr` NORMAL 打印 `normal`，旧 `printf %d` 还把 `flipped*` 静默当 0 ⇒ 改为只归一 `normal`、`flipped` 原样保留；实机 `--transform flipped` 时 `tap` rc=1 不注入、复原 normal 后正常。
- **收尾设备健康 = PASS**：在役 stevia = D5 新件 `8b13616a…19ab`（可回滚）；`systemctl --failed`=0、phoc=1、stevia=1、OSK active、greetd active；内核 vk212、`boot_id bccdb0eb…` 不变；朝向复原 `Transform: 90`、布局回 `英语（美国）`、TouchPoints=false、靶子已关。未触发回滚。
- **纪律**：整 turn 持 `scripts/device-lock.sh -w 3600`（holder pid 2664830；19:22:40 取锁 → 19:44:13 释放）；设备写前先备份（主机 + 设备侧 `/root/bak-stevia-pre-d5-r117-20261216`）；未物理按键/插拔；未写白名单外（TASKS/versions/INDEX/其他 lane 报告）；未 commit/push。

## 产物

- 报告：`reports/stevia-d5d6-device-r117-20261216.md`
- 补丁/部署记录/回滚：`patches-userland/stevia-split-kbd-r117-20261216/`
  - `0005-device-ctl-normalize-wlr-randr-normal.patch`（D6 实机增量）
  - `device-ctl-full-d6.diff`（scripts/device-ctl 相对 HEAD 完整 diff = r116 0004 + r117 0005）
  - `rollback-d5.sh`（回滚 v3 `fc67b798…a439`）
  - `README.md`
- 主机 out：`out/stevia-d5d6-device-r117-20261216/`
  - `phosh-osk-stevia.d5-r117`（sha `8b13616a…19ab`，2 304 944 B）
  - `backup/phosh-osk-stevia.v3-fc67b798`（sha `fc67b798…a439`，2 303 480 B）
  - `logs/00..12-*.log`（含 `12-device-ctl-full-d6.diff`）
  - `screenshots/01..15-*.png`、`touchcalib-portrait/`、`work/`
- 帧索引：`reports/artifacts/stevia-r117-20261216/README.md`
- 脚本：`scripts/device-ctl`（仅 D6：0004 + 0005；改前留档 `logs/00-device-ctl-pre-d6-diff.note`）

## 关键数字

- D5 构建：`ninja` rc=0（仅基线既有 `pos-input-surface.c:1011` warning）；件 `8b13616a04ace09d6a803a8e05c21097f11e45b4254874a202df092a3a7319ab`（2 304 944 B）；`.mo` 未变（`c534ab8f…85a8`）。
- D5 门：A9 `--selftest` PASS（15 NEG 全红；旧布局臂 10 FAIL）；几何门 PASS `u=53 half=285 gap=419 (41.4%)`。
- D5 设备：备份/回滚件 `fc67b798cdf5edee56f0d1e2aac4ee8f95d0d46c6d1cf75286b2cf50e738a439`；OSK 重启 rc=0、pid 93145；长按 q 无候选；长按 e 候选 `è é ê ë ē`（5 项、无 `3`）；`ab` → `abqeuio`；横屏 pitch 174 px（58 logical）、中央留白 ≈419 logical。
- D6 脚本：`--selftest` **100/100 PASS**（t0/t90/t180/t270 + 竖屏越界）；改后 sha `a58ac7cfdd2cd0cf5fff4748c104a7d7550497b5f831c51d78b1533b15c98e62`。
- D6 设备：`Transform: normal / Scale: 3`（竖屏 1904×3042）；TouchPoints 残差 2.5/3.8/3.8 px；回放落点逻辑→原生 `(32,814)→(96,2442), (212,970)→(636,2910), (240,918)→(720,2754), (422,970)→(1266,2910), (394,918)→(1182,2754)`；结果 `TEXT=7	abq v v`；中线 tap 无输入；越界 rc=2；flipped tap rc=1。
- 收尾：`failed=0`、`phoc=1`、`stevi=1`、OSK active、`greetd active`、内核 vk212、boot_id 不变、Transform 90、TouchPoints=false。

## 复现

```sh
# 主机侧 D5 门 + 构建（源树 = out/stevia-d5d6-device-r117-20261216/work/stevia-src，已 apply 0003）
python3 patches-userland/stevia-split-kbd-r116-20261216/check-split-kbd-hint.py \
  --layout out/stevia-d5d6-device-r117-20261216/work/stevia-src/src/layouts/us-split.json \
  --widget out/stevia-d5d6-device-r117-20261216/work/stevia-src/src/pos-osk-widget.c \
  --key out/stevia-d5d6-device-r117-20261216/work/stevia-src/src/pos-osk-key.c \
  --header out/stevia-d5d6-device-r117-20261216/work/stevia-src/src/pos-osk-key.h \
  --baseline-layout ~/elden-cache/wt/stevia-rebase-20261202/src/layouts/us-split.json --selftest
python3 scripts/check-split-kbd-geometry.py \
  --layout out/stevia-d5d6-device-r117-20261216/work/stevia-src/src/layouts/us-split.json \
  --src out/stevia-d5d6-device-r117-20261216/work/stevia-src/src/pos-osk-widget.c --measured 240 --selftest
ninja -C out/stevia-d5d6-device-r117-20261216/work/_b -j24
# D6 自检（100/100）
scripts/device-ctl --selftest
# 设备侧复跑（需先取锁 scripts/device-lock.sh -w 3600；命令序列见 logs/06-d5-verify.log 与 logs/08-d6-rotate-calib.log）
# 回滚
scripts/device-lock.sh -w 3600 bash patches-userland/stevia-split-kbd-r117-20261216/rollback-d5.sh
```
