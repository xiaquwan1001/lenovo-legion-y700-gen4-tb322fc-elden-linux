# 03 — OpenSLES 面：**备而不投**（RFC 级别的三行留言，不是补丁）

## 结论

不该新开 issue/MR。理由三条（都是本轮现查得到的）：

1. **上游已有实现，我们不是缺符号而是没装库**：ATL 仓内 `src/libopensles-standalone`（`doc/Build.md:84`
   的「### libOpenSLES / Optional (not required for Android Translation Layer itself but some apps depend on it)」）；
   我们那 7 枚符号（`slCreateEngine` + 6×`SL_IID_*`）在 `~/.local/atl-opensles-20261205` 里逐一命中，无版本差异。
2. **上游已知这个坑，只是记在代码注释里**：`bionic_translation` `cfg.d/bionic_translation.cfg:8`
   就写着 `# TODO: put in separate cfg file, installed by libsles_standalone` + `libOpenSLES.so libOpenSLES.so.1`
   ⇒ 缺的是「谁把被映射的文件装进前缀」，不是设计未知。开新 issue 会被反问「cfg.d 里不是写了吗」。
3. **已有在途的文档 MR**：`android_translation_layer!246 "Trying to improve Build.md"`（opened 2026-03-01，state=opened）
   ⇒ 同面**撞车**；正确动作是**去那里增量发言**，不是新开件。

## 若上游推进（或我们下一轮决定发）→ 用这条留言（3 行，可粘贴到 !246）

> While touching this section: apps that link against `libOpenSLES.so` fail with
> `cannot locate symbol "slCreateEngine"` unless that file is installed, because
> `bionic_translation`'s `cfg.d/bionic_translation.cfg` maps `libOpenSLES.so` to
> `libOpenSLES.so.1` and nothing installs it. A sentence in the `### libOpenSLES`
> section saying that apps needing audio will fail to link without it would save
> the debugging round; measured with `ndk_sample_endless_tunnel`
> (`failed to link libgame.so`, 7 symbols).

## 本地件怎么处理（"别让下游补丁越堆越多"的实质动作）

- `patches-userland/atl-opensles-audio-20261205/`（shim `.so` + 脚本 diff）= **本地兜底**，T107/第三十六轮已证明
  「装真库即解、无需 LD_PRELOAD」。**建议降级为 fallback-only**：只在 `OPENSLES_MODE=auto` 且前缀无真库时挂
  （`scripts/atl-sandbox.sh:70-76` 已是此口径），不再作为主路径维护。
- `scripts/atl-opensles-install.sh` / `scripts/atl-opensles-shim.sh` 不进上游（部署与判据属下游）。
