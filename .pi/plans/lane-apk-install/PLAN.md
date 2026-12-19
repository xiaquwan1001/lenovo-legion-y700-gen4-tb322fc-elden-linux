# PLAN: lane-apk-install — 2026-12-08

> 判类 = **B（工程面）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §2 行 `T51`。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。

## 1. 现状一句话

apk 基础设施已落地：`tools/apk-install/apk_install.py`（`plan`/`install`/`uninstall`/`verify`/`--self-test`，**12/12**）；
双击 `.apk` MIME 关联 + `apk-manager.desktop` 卸载入口（`deploy-desktop-shell.sh §21` 六件判据）；
**机判 roundtrip 已 PASS**（2026-12-01 13:0x：包数 138→139→138、`/data/data` 残留 0）⇒ **T51 人工面 2026-12-05 用户体检通过、T51 结项**
（源文件末节自述「**T51 结项**」；报告 §2「余 = roundtrip 机判串跑」为 12-01 之前口径，已被源文件正文覆盖）。

## 2. 开放项清单

- ① 常设回归维持：机判入口接在 `check-doctor §34`（ALL+FAST）+ GUI 脚本 `--selftest` 4/4。源：`TASKS/next/T51.md` L5 后段。
- ② 大包路径未覆盖：尺寸门 `> 8 MiB ⇒ FAIL`（当场拦「误指大包」）⇒ 182 MB / 1.34 GB 真包从未走过 roundtrip；
  是否立「大包用例」或明确声明不做，需在本 lane 内定（源：同文件「★2026-12-01」节判据段 + L5「剩」段）。
- ③ cell 内 UI 面固定 SKIP：装/卸提示窗在 cell 内，`wlrctl` 与 AT-SPI 都只覆盖宿主侧 ⇒ 脚本对该面固定 SKIP 并写明原因（`#753` 同源）。
  源：同文件「★2026-12-01」节「T51 人工项的边界因此收窄」段。
- ④ 状态漂移记录项：设备上 Waydroid 当前未初始化（`waydroid status` → `Waydroid is not initialized`，`/var/lib/waydroid/images` 不存在），
  与 `DEVICE/README.md` 旧快照不符。源：同文件 L5 末句「顺带记录状态漂移」。

## 3. 判据

- roundtrip 四条判据（同时成立才 PASS）：① 包名由 `apk_install.py plan --json` 现读（不写死）；
  ② 装后 `adb shell pm list packages` 逐字命中 `package:<pkg>` 且**包数 = n0+1**（`rc=0` 但列表没变 ⇒ 判红）；
  ③ 卸后查无且包数回 n0（卸不掉重试一次，仍不掉 ⇒ FAIL + `BLOCKED`，退码 3）；
  ④ 残留 0（`pm list packages -3` 无 + `/data/data` 无同名目录 + 包数 == n0）。
- 尺寸门：`> 8 MiB ⇒ FAIL`；已装着 ⇒ **SKIP**（覆盖装不算 roundtrip）。
- 离线自检：`python3 tools/apk-install/apk_install.py --self-test`（12/12，含兔子上位四连）+ B4 组四条必须判红的路 + `G-MUT3/4/5/6` 变异。
- 入口：`bash scripts/gesture-apk-flows.sh --go apk-roundtrip [--apk PATH] [--make-apk] [--keep-apk]`（无小包 ⇒ SKIP，绝不碰大包）。
- 常设门：`check-doctor §34`（ALL+FAST）。

## 4. 指针

- 源：`TASKS/next/T51.md`（L5 +「★2026-11-30 lane 产物裁决」/「★2026-12-01 真装/真卸改机判」/「★2026-12-05 用户体检」三节）。
- 报告：`archive/20261219-reports-old/apk-install-mvp-20261128.md`、`archive/20261219-reports-old/apk-install-verbs-20261129.md`、`archive/20261219-reports-old/gesture-apk-flows-20261201.md`、
  `archive/20261219-reports-old/t51-gui-duplicate-decision-20261130.md`、`archive/20261219-reports-old/native-apk-install-feasibility-20261128.md`。
- 件：`tools/apk-install/apk_install.py`、`scripts/apk-install-gui`、`apk-install.desktop`、`apk-manager.desktop`；测试包 `/home/xuqianhui1001/下载/elden-gui-test.apk`（8 538 B，`com.elden.roundtrip`）。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §2（T51 行）。
