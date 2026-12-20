# #781 自编 Mesa 必须用 Debian 的版本化 soname/VERDEF —— 否则 phoc 照样起、`gbm` 消费者全废（假绿）

- **日期**：2026-11-29（T70 上机，父代理实测两次装/两次回滚）
- **现象**：给 trixie 的 Mesa 26.1.6 backport 回移一行 a830v1 表项后用自编件替换 `libgallium`，
  桌面 phoc/phosh 正常、`grim` 出图、`Vulkan device: 'Adreno (TM) 830v1'` 也对；
  但 `droidloom-wayland` 起不来，`journalctl --user -u droidloom.service` 里：
  `MESA-LOADER: failed to open dri: …: version 'libgallium-26.1.6-1~bpo13+1.so' not found (required by …/gbm/dri_gbm.so)`
- **根因**：Mesa 的库名/符号版本都来自源码根 `VERSION` 文件（`src/gallium/targets/dri/meson.build` 用
  `meson.project_version()` 拼名）。Debian 打包把 `VERSION` 写成 `26.1.6-1~bpo13+1`，
  于是文件、`SONAME`、`.gnu.version_d` 的 VERDEF 名**三处都是** `libgallium-26.1.6-1~bpo13+1.so`；
  自编时若 `VERSION` 只写 `26.1.6`，三处变成 `libgallium-26.1.6.so`。
  **按文件名调用能过（phoc），按符号版本查（gbm 的 dri loader）必挂。**
- **判据（装完必跑两条，缺一不可）**：
  1. `readelf -V <lib> | grep -A2 'Version definition'` 的名字 = Debian 文件名；
  2. 真正走 `gbm` 的消费者能起：`systemctl --user status droidloom.service` 到 `Android is ready`
     （只有 phoc + grim 绿 = 假绿，本轮就是这样被骗过一次）。
- **修**：编前 `printf '26.1.6-1~bpo13+1\n' > VERSION`（本地构建改，不投上游），`meson configure` 后重编。
- **附带口径**：「NEEDED 缺失 0 / GLIBC ≤ 2.41」**不足以**判可上机（同一天还踩了 #782）。
