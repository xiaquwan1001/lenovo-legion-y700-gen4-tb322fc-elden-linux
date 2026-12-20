## #820 自编 Mesa 的 soname 必须带 Debian 修订号（`VERSION` = 全版本）

- 事实（2026-12-02 实测，T89）：把 forky 的 mesa 26.2.7 重编并替换两个文件后，`phoc` 的 GL renderer 正常
  （`Adreno (TM) 830v1`），但 `droidloom-wayland` 起不来：
  `MESA-LOADER: failed to open dri: /lib/aarch64-linux-gnu/libgallium-26.2.7-1.so: version 'libgallium-26.2.7-1.so' not found
   (required by /usr/lib/aarch64-linux-gnu/gbm/dri_gbm.so)`。
- 成因：mesa 的 `libgallium_name = 'gallium-@0@'.format(meson.project_version())`，而 `project_version` 来自 `VERSION` 文件。
  Debian 在 `debian/rules:228` 把 `dpkg-parsechangelog` 的**全版本**（`26.2.7-1`）写进 `VERSION`；
  我们保持上游的 `26.2.7` ⇒ soname 与链接期生成的 version node 都变成 `libgallium-26.2.7.so`。
  `gbm/dri_gbm.so` 是 Debian 编的，对 `libgallium-26.2.7-1.so` 有**符号版本依赖**，只改文件名无效（version node 已固化在 ELF 里）。
- 正确做法：`echo "$(dpkg-parsechangelog -S Version)" > VERSION` 再编；验收 = `readelf -d libgallium-*.so | grep SONAME`
  与 `readelf --version-info` 里出现同名 node，且 `ldd`/`gbm` 消费者不再报 `version ... not found`。
- 附带结论：只替换 `libEGL_mesa.so.0.0.0` + `libgallium-*.so` 两个文件就够（其余 mesa 组件继续用发行版件）；
  必须 `dpkg-divert` + `apt-mark hold`，否则 apt 升级会静默换回官方件（PITFALLS #654 同源）。
