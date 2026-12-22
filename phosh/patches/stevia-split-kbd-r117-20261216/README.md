# stevia 分栏键盘 D5/D6 上机实验 — r117 lane A（2026-12-16）

**报告 = `reports/stevia-d5d6-device-r117-20261216.md`**（判词/读数/截图/日志指针）。
**回执 = `reports/artifacts/r117/STEVIA-D5D6-DEVICE/receipt.md`**。
输入补丁 = `patches-userland/stevia-split-kbd-r116-20261216/`（r116 产出，本轮不改该目录）：
`0003-osk-split-hint-field-not-longpress.patch`（D5）、`0004-device-ctl-touch-transform-generic.patch`（D6）。

## 文件

| 文件 | 说明 |
|---|---|
| `0005-device-ctl-normalize-wlr-randr-normal.patch` | **D6 实机增量**（叠在 r116 0004 上，`scripts/device-ctl`）：`display_geom()` 只把 wlr-randr 的 `normal` 归一为 `0`，并以 `%s` 输出 transform ⇒ `flipped*` 原样保留、被 `touch_native()` 拒绝（旧 `%d` 会把 `flipped` 静默变成 `0`，与 0004 注释「FLIPPED_* 不猜直接报 1」不符；2026-12-16 真机 `--transform flipped` 实测暴露）。 |
| `rollback-d5.sh` | D5 回滚脚本：把设备 `/usr/bin/phosh-osk-stevia` 换回 v3（`fc67b798…a439`，备份在 `out/stevia-d5d6-device-r117-20261216/backup/` 与设备 `/root/bak-stevia-pre-d5-r117-20261216`），重启 `mobi.phosh.OSK` 并核健康。 |
| `../out/stevia-d5d6-device-r117-20261216/` | 本 lane `out`：`phosh-osk-stevia.d5-r117`（新件 sha `8b13616a…19ab`）、`backup/`、`logs/`、`screenshots/`、`touchcalib-portrait/`、`work/`（源树+构建树）。 |

## 本轮设备操作摘要（全部在 `scripts/device-lock.sh -w 3600` 整 turn 持锁下）

1. **备份**：设备在役 v3 `fc67b798cdf5edee56f0d1e2aac4ee8f95d0d46c6d1cf75286b2cf50e738a439`
   → 主机 `out/stevia-d5d6-device-r117-20261216/backup/phosh-osk-stevia.v3-fc67b798`（sha 校验一致）
   + 设备 `/root/bak-stevia-pre-d5-r117-20261216`。
2. **D5 部署**：`device-ctl put phosh-osk-stevia.d5-r117 /tmp/stevia-d5-r117 --mode 755` → `install -m755` 覆盖
   `/usr/bin/phosh-osk-stevia`（divert `elden-stevia-059-override` + `apt-mark hold` 在位）→
   `systemctl --user -M xuqianhui1001@.host restart mobi.phosh.OSK`（会话重启最小入口；rc=0，active，pid 93145）。
3. **D5 真机验证**（Transform 90 横屏）：布局菜单选 `英语（美国）(Split)` →
   长按 q 无候选弹窗（只有键预览 q；`symbols=[]`）→ 长按 e 弹窗只剩 `è é ê ë ē`（无数字 3）→
   逐键 tap `q e u i o`（`ab` → `abqeuio`）→ 布局菜单回 `英语（美国）` 复原。
4. **D6 真机验证**：`wlr-randr --output DSI-1 --transform normal`（`wlr-randr` 打印 `Transform: normal`，实际 t=0）→
   TouchPoints 三点标定（注入 (50,50)/(550,60)/(60,400) → 色块中心残差 2.5/3.8/3.8 px）→
   竖屏分栏逐键回放 `q` + 左空格 + 左 `v` + 右空格 + 右 `v` ⇒ 目标串 **`abq v v`**（PASS）→
   中线阴性 tap 不输入；越界 tap 逻辑 x=700 rc=2；`--transform flipped` 时 `tap` rc=1 不发注入（0005 修）。
5. **收尾**：设备转回 `Transform: 90`、布局回 `英语（美国）`、关实验窗口、TouchPoints=false；
   在役件 = D5 新件 `8b13616a…19ab`（可回滚）；`systemctl --failed`=0、phoc=1、stevia=1、内核/`boot_id` 不变。

## 回滚命令

```sh
# D5 件回滚到 v3（fc67b798…a439）
scripts/device-lock.sh -w 3600 bash patches-userland/stevia-split-kbd-r117-20261216/rollback-d5.sh
# 或手工：
scripts/device-ctl put out/stevia-d5d6-device-r117-20261216/backup/phosh-osk-stevia.v3-fc67b798 /tmp/x --mode 755
scripts/device-ctl ssh 'install -m755 /tmp/x /usr/bin/phosh-osk-stevia; systemctl --user -M xuqianhui1001@.host restart mobi.phosh.OSK'
# D6 脚本回滚（本仓 scripts/device-ctl 回到 HEAD，r116 0004 + r117 0005 一起撤）：
git checkout -- scripts/device-ctl
```

## 复现（主机侧）

```sh
# D5 源树 = out/stevia-d5d6-device-r117-20261216/work/stevia-src（<build-cache>/wt/stevia-rebase-20261202 复制 + 0003）
git -C out/stevia-d5d6-device-r117-20261216/work/stevia-src apply --check $PWD/patches-userland/stevia-split-kbd-r116-20261216/0003-osk-split-hint-field-not-longpress.patch
python3 patches-userland/stevia-split-kbd-r116-20261216/check-split-kbd-hint.py \
  --layout out/stevia-d5d6-device-r117-20261216/work/stevia-src/src/layouts/us-split.json \
  --widget out/stevia-d5d6-device-r117-20261216/work/stevia-src/src/pos-osk-widget.c \
  --key out/stevia-d5d6-device-r117-20261216/work/stevia-src/src/pos-osk-key.c \
  --header out/stevia-d5d6-device-r117-20261216/work/stevia-src/src/pos-osk-key.h \
  --baseline-layout <build-cache>/wt/stevia-rebase-20261202/src/layouts/us-split.json --selftest
scripts/device-ctl --selftest        # 100/100 PASS
```
