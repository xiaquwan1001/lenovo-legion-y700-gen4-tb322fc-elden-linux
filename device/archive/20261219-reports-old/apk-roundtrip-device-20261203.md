# APK 全链一条命令：真装真卸 roundtrip **PASS**（2026-12-03 18:53 CST）

> 来源 = `TASKS/next/T102.md` 第 2 件（`archive/20261219-reports-old/android-no-aosp-executable-route-20261203.md` §C.1 的第 3、7 步此前从未上机串跑）。
> 命令 = `scripts/gesture-apk-flows.sh --go apk-roundtrip --make-apk`（造 8 538 B 假包，不碰大包）。

## 1. 判据与读数

| 判据 | 读数 |
|---|---|
| 包名现读 | `com.elden.roundtrip`（造包时写入，装后回读一致） |
| 装后 `pm list packages` | **逐字命中**，包数 **149 → 150** |
| 卸后 | **查无**，包数回 **149** |
| 残留 | **0**（三方列表无该包、`/data/data/com.elden.roundtrip` 不存在） |
| 全链结论 | **PASS（1 PASS / 0 FAIL / 1 SKIP）** |

SKIP = `apk-gui`（装/卸提示窗在 **cell 内**，`wlrctl` 只覆盖宿主侧 toplevel、AT-SPI 也只看宿主 ⇒ 本机判不了；要判需 cell 内 `uiautomator dump`，与 `#753` 同源）。

原始日志：`out/gesture-apk-flows/20261203-185322/`（`pm-*.txt` / `install.json` / `uninstall.json` / `frames/*.png`）。

## 2. 所以「不编译 AOSP 用安卓包」这条链现在是**逐段有判据**的

| 段 | 判据 | 状态 |
|---|---|---|
| 取包 + sha 记账 | `sha256sum -c` | 流程在报告里，无自动件 |
| 分片/ABI 判定 | `tools/apk-install/apk_install.py plan --json` | self-test 13/13（2026-12-03 复跑） |
| 装 | `pm list packages` 逐字 + 包数 n0+1 | ✅ 本报告 |
| 卸载/回滚 | 包数回 n0 + 残留 0 | ✅ 本报告 |
| cell 出网（在线类 App 前提） | `scripts/droidloom-cell-net.sh check` 三连 | ✅ 跨重启保持（`T102`，trial `20261203T103534Z`） |
| 装/卸 **GUI 目视** | — | ❌ 本机判不了（cell 内无 a11y 通道，见上 SKIP） |

## 3. 余

- 唯一还缺机器的面 = **cell 内 GUI 判据**（`uiautomator dump` 方案未做）；给人看的验收仍是「点开图标能起、卸完图标消失」。
- 真包（如小红书 / Limbus）不在本判据内：它们要过的是**身份/反作弊**档位，不是安装链。
