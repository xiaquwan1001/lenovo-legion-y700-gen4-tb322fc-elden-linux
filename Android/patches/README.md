# Android/patches — 补丁落点（当前无独立补丁件）

原生 Android 侧的改动目前都是**设备镜像块级读写**（super `system_a` capex 数据/bitmap、`system_a`/`vendor_a`
build.prop debug 块），不是可 git-am 的文本补丁，故本目录暂空。相关块级备份/读回与脚本指针：

- debug adb / 开发人员选项崩溃回退：见 `../android-aslot-redeploy-20261225.md` §3.6；块级备份在
  `device/out/phase0-redeploy-20261224/debug-revert-sysa/`（运行产物不入 git）。
- debug 镜像生成一次性脚本：`../reports/artifacts/android-aslot-invest-20261218/scripts/03-patch-debug-images.py`。
- 若后续出现可版本化的文本补丁/配置（如 init 脚本、fstab、AVB 配置），按 `<topic>/patches/<name>/` 落此并在
  `../README.md` 更新索引。
