# r116 lane C · STEVIASPLIT-D5D6 回执（2026-12-16）

## 结论

- **D5（q 行 hint 只画、不参与长按）= PASS（主机侧）**：新增 `PosOskKey:hint` 构造属性与 getter；`draw_key()` 先画 hint、无 hint 回退 `symbols[0]`（旧数组格式兼容）；`on_long_pressed()` 仍只读 `symbols`（空则提前 return、无弹窗）；`us-split.json` q 行 10 键改对象式 `{"symbol":"q","hint":"1"}`（e/u/i/o 保留变音 `"symbols"`）。静态门 A9 `--selftest` **15 NEG 全红**；旧布局臂 10 FAIL / 新布局臂 PASS（单变量）；几何门回归 PASS；`ninja` rc=0；qemu 行为测试证实 `q→hint=1,symbols=[]`、`e→hint=3,symbols=[è,é,ê]`、旧数组 `→symbols=[1]`。真机长按弹窗视觉未上机（设备写留父会话）。
- **D6（竖屏 tap 无 Transform 0 标定）= 根因/修法 PASS（离线）；真机标定+逐键回放 未证实**：根因 = `scripts/device-ctl touch_native()` 只认 Transform 270、其余 rc=1；设备 18:26 实读 `Transform: 90`（连当前横屏都 rc=1）。修法 = 0004 补丁按 wlroots `apply_output_transform` 补全 0/90/180/270 四支 + 逻辑尺寸随 transform（`--selftest` 100/100 PASS，未应用）。离线门 7 NEG 全红；r78 实测回归阳性 5.3 px / 阴性 3961 px / 判别比 298×；竖屏 v3 帧 5 个回放落点键面 fill 0.76–0.94、中缝阴性 0.00。真机竖屏标定/回放需旋屏+TouchPoints+注入（设备写），本轮只读边界内未做。
- **纪律**：零设备写（两次只读 ssh 持 `device-lock -w 1200`）；未部署；未改 `scripts/**`、`TASKS/**`、`versions/**`、`INDEX.md`、`reports/stevia-mr350-*`；未 commit/push。

## 产物

- 补丁/门脚本：`patches-userland/stevia-split-kbd-r116-20261216/`
  - `0003-osk-split-hint-field-not-longpress.patch`（D5，4 文件；`git apply --check` 过）
  - `0004-device-ctl-touch-transform-generic.patch`（D6，`scripts/device-ctl`；`git apply --check` 过；未应用）
  - `check-split-kbd-hint.py`（D5 A9 静态门，`--selftest` 15 NEG）
  - `check-split-kbd-touch-transform.py`（D6 离线门 + 回放计划，`--selftest` 7 NEG）
  - `README.md`
- 报告：`reports/stevia-split-kbd-d5d6-r116-20261216.md`
- 原始日志：`out/stevia-d5d6-r116-20261216/logs/01..10-*.log`
- 工作副本/行为测试：`out/stevia-d5d6-r116-20261216/work/{stevia-src,hint-deser-test.c,hint-deser-test,ctlcheck}`
- 索引：`reports/artifacts/stevia-r116-20261216/README.md`

## 关键数字

- D5 门：A9 布局 `keys=10 hints=['1','2','3','4','5','6','7','8','9','0']`；NEG 15/15 RED；旧布局臂 10 FAIL（A9.1）；几何门 `u=53 half=285 gap=419 (41.4%)` PASS（两臂一致）。
- D5 构建：`ninja` rc=0；件 sha `ac211f3480e541c577b5a76c014e64cc64065bd5e3f4bbe756b9d3e991590688`（未部署；设备在役 v3 = `fc67b798…a439`）。
- D5 行为：`q-hint-only → hint=1 symbols=[]`；`legacy-array → hint=(null) symbols=[1]`。
- D6：r78 回归阳性 5.3 px（<20），阴性 90/0/180 = 3961/1587/2572 px（>1000），判别比 298×；patched `device-ctl --selftest` **100/100 PASS**（基线 95/95）；竖屏回放 5 点帧 fill = 0.91/0.76/0.94/0.76/0.94，中缝 0.00；设备现态 `Transform: 90, Scale: 3`, OSK active、failed=0、本 boot `Split layout` 行=0。

## 复现

```sh
# D5 静态门（含旧布局阴性对照 + 15 NEG）
python3 patches-userland/stevia-split-kbd-r116-20261216/check-split-kbd-hint.py \
  --layout out/stevia-d5d6-r116-20261216/work/stevia-src/src/layouts/us-split.json \
  --widget out/stevia-d5d6-r116-20261216/work/stevia-src/src/pos-osk-widget.c \
  --key out/stevia-d5d6-r116-20261216/work/stevia-src/src/pos-osk-key.c \
  --header out/stevia-d5d6-r116-20261216/work/stevia-src/src/pos-osk-key.h \
  --baseline-layout ~/elden-cache/wt/stevia-rebase-20261202/src/layouts/us-split.json --selftest
# D5 几何门回归
python3 scripts/check-split-kbd-geometry.py \
  --layout out/stevia-d5d6-r116-20261216/work/stevia-src/src/layouts/us-split.json \
  --src out/stevia-d5d6-r116-20261216/work/stevia-src/src/pos-osk-widget.c --measured 240 --selftest
# D5 行为测试（qemu-aarch64）
(cd out/stevia-d5d6-r116-20261216/work && QEMU_LD_PREFIX=/home/xuqianhui/y700-elden/out/sysroot-sid-arm64 qemu-aarch64 ./hint-deser-test)
# D6 离线门（四支公式 + r78 回归 + stock/patched 单变量 + 竖屏帧像素）
python3 patches-userland/stevia-split-kbd-r116-20261216/check-split-kbd-touch-transform.py --selftest \
  --device-ctl out/stevia-d5d6-r116-20261216/work/ctlcheck/scripts/device-ctl \
  --stock-device-ctl scripts/device-ctl --frame out/stevia-split-v3/port_v3_zh.png
# D6 回放计划
python3 patches-userland/stevia-split-kbd-r116-20261216/check-split-kbd-touch-transform.py --replay-plan
# 补丁可打性（只读）
git -C ~/elden-cache/wt/stevia-rebase-20261202 apply --check $PWD/patches-userland/stevia-split-kbd-r116-20261216/0003-osk-split-hint-field-not-longpress.patch
git apply --check patches-userland/stevia-split-kbd-r116-20261216/0004-device-ctl-touch-transform-generic.patch
```
