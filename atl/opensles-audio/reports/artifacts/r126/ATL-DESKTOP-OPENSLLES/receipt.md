# r126 lane D（ATL-DESKTOP-OPENSLLES）回执 — 2026-12-17

## 1. 结论

**PASS（主机侧全兑现；真机/设备侧真音频未做=零设备动作）**。D15/T107 余项在主机侧闭环：
① 开工核对发现任务假设的 `~/.local/atl-opensles-20261205` 与默认前缀 `~/.local/atl-wrap-20261205` **都不在盘上**（r104 §5.1 已记，12-15 起缺），
   现役真库在 `out/atl-webchrome-client-r121-20261217/prefix/.../libOpenSLES.so.1.0.1`（md5 `c0f73fe1…`，`atl-opensles-install.sh --check` rc=0 / `atl-wrap-repro.sh --check` 缺项=0）；
   `atl-sandbox.sh` 的 `auto` 判据**本来就优先真库**（真库在 ⇒ `opensles=off`、不挂 shim、dry-run argv `LD_PRELOAD` 计数=0）⇒ **脚本零改动**；
   缺的一环是默认前缀探不到 ⇒ 最小接上 = `cp -a` 现役 r121 前缀到 `~/.local/atl-wrap-20261205`（784M）+ 还原源库路径 `~/.local/atl-opensles-20261205`（565 768 B），
   恢复后无 env 的 `atl-sandbox.sh --dry-run` rc=0、`OpenSLES shim：关`。
② 桌面集成入口实跑：`atl-desktop.sh --install` 出 `.desktop`+`bin/atl-*`，**按 `.desktop` 的 `Exec=` 逐字实跑**（无 ATL_PREFIX/OPENSLES_MODE）⇒
   `stage=5-window attribution=ran_ok`、`native=0 gl=0 lifecycle=3 signal=0`、`window_hits=|Endless Tunnel|`、`opensles=off`、`exec_rc=0`。
③ 真音频（宿主 PipeWire 可达，非 SKIP）：真库档（桌面默认路径）**audible RMS=4875.9**（peak=30054 ratio=0.0617）vs shim 档（`OPENSLES_MODE=on`）
   **audible RMS=4632.4**（peak=32768 ratio=0.0568，与 r26/r27 历史值一致）；两档同 `5-window ran_ok / lifecycle=3 / signal=0`。
④ 既有脚本 `--self-test` 8/8 全 GREEN（desktop 8/0 · sandbox 17/0 · audio-probe 2/0 · audio-matrix 9/0 · opensles-install 7/0 · opensles-shim 14/0 · sandbox-matrix 5/0 · run 5/5）。
⑤ D15/T107 余项结论 + shim 转正/退役判据落报告 §5：**shim 不转正（真库已是上游实现且默认可用、RMS 更高），当前不建议退役（矩阵 `--opensles` + self-test S11/S12 仍依赖），定档 dormant fallback**。
零设备动作、零外发、未 commit/push、未改系统路径、未装 apt。

## 2. 产物路径

- 报告：`reports/atl-desktop-r126-20261217.md`
- 证据逐 step：`reports/artifacts/r126/ATL-DESKTOP-OPENSLLES/{00-state-audit,01-default-prefix,02-selftests,03-desktop-install,04-desktop-exec,05-audio-real,06-audio-shim,07-verbose-evidence,08-zero-external}.log`
- 造件：`out/atl-desktop-r126-20261217/`（`emit/`、`desktop-prefix/{share/applications,bin}/`、`run-desktop-exec/`、`audio-real/`、`audio-shim/`、`verbose-real/`、`verbose-real.log`）
- 本地前缀（写面内，可回退）：`~/.local/atl-wrap-20261205`（784M，= cp -a 现役 r121 前缀）、`~/.local/atl-opensles-20261205/lib/x86_64-linux-gnu/libOpenSLES.so{,.1,.1.0.1}`
- 脚本改动：**无**（`git diff --stat scripts/atl-*.sh` 空）

## 3. 关键数字

- 前缀/真库：`atl-opensles-install.sh --check -p ~/.local/atl-wrap-20261205` rc=0（565768 B / SONAME `libOpenSLES.so.1` / 7/7 符号 / cfg.d 映射）；
  `atl-wrap-repro.sh --check` 缺项=0 rc=0；`sha256sum -c out/…r121…/prefix-artifacts.sha256` 3/3 OK（拷贝源）
- 桌面 Exec 实跑：`exec_rc=0` · `stage=5-window` · `attribution=ran_ok` · `counters=java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0` ·
  `atl_rc=124 inner_rc=124 window_hit=1` · `window_hits=|Endless Tunnel|4070826` · `opensles=off`
- 音频 A/B（同 APK `ndk_sample_endless_tunnel`、`--tap`、阈值 200/0.02、专用 null-sink monitor + parec 14 s）：
  真库档 `verdict=audible rms=4875.9 peak=30054 ratio=0.0617`（probe rc=0，沙箱 `opensles=off`）；
  shim 档 `verdict=audible rms=4632.4 peak=32768 ratio=0.0568`（probe rc=0，`opensles=shim:…/libopensles_shim.so`）
- 符号取证（verbose 档）：`Loaded libOpenSLES.so with glibc dlopen` + 7/7 `hooked symbol`、`cannot locate symbol` = 0；
  `*:v` 抬 gl（gl 计数 0→36；`glGetError|GLESv` 64 行）⇒ 该档归因 `3-native gl` 是 r36 §3(c) 已知假阳性，干净档（§2 的 04）为 `5-window ran_ok`
- 自检：desktop 8/0 · sandbox 17/0 · audio-probe 2/0 · audio-matrix 9/0 · opensles-install 7/0（修前 3/1=环境性：源库路径缺失，恢复后 7/0）· opensles-shim 14/0 · sandbox-matrix 5/0 · atl-run 5/5
- 清理自证：`pactl list short modules | grep -c null-sink` = 0；`/usr/lib/x86_64-linux-gnu/libOpenSLES*` 不存在；`ldconfig -p | grep -c OpenSLES` = 0；staged=0

## 4. 复现命令

```bash
cd /home/xuqianhui/y700-elden
# 前缀接上（默认前缀 = 现役 r121 前缀的拷贝；源库路径还原）
timeout -k 30 600 cp -a --reflink=auto out/atl-webchrome-client-r121-20261217/prefix "$HOME/.local/atl-wrap-20261205"
bash scripts/atl-opensles-install.sh --check -p "$HOME/.local/atl-wrap-20261205"          # rc=0
bash scripts/atl-wrap-repro.sh -p "$HOME/.local/atl-wrap-20261205" --check                # 缺项=0 rc=0
bash scripts/atl-sandbox.sh --dry-run out/atl-20261204/src/atl_test_apks/demo_app.apk | head -4   # 无 env：rc=0, OpenSLES shim：关
# 桌面集成入口：emit/install + 按 .desktop 的 Exec 逐字实跑
APK=$PWD/out/atl-20261204/src/atl_test_apks/ndk_sample_endless_tunnel.apk
D=$PWD/out/atl-desktop-r126-20261217
bash scripts/atl-desktop.sh --install "$APK" --prefix "$D/desktop-prefix"
EXEC=$(sed -n 's/^Exec=//p' "$D/desktop-prefix/share/applications/atl-ndk_sample_endless_tunnel.desktop")
env -u ATL_PREFIX -u OPENSLES_MODE ATL_P2_OUT="$D/run-desktop-exec" timeout -k 20 180 bash -c "$EXEC"   # 5-window ran_ok / opensles=off
# 真音频 A/B
env -u ATL_PREFIX -u OPENSLES_MODE -u ATL_OPENSLES_SHIM timeout -k 20 400 \
  bash scripts/atl-audio-probe.sh --run "$APK" --tap -o "$D/audio-real" -t 12     # audible RMS=4875.9
env -u ATL_PREFIX OPENSLES_MODE=on timeout -k 20 400 \
  bash scripts/atl-audio-probe.sh --run "$APK" --tap -o "$D/audio-shim" -t 12     # audible RMS=4632.4
# 自检
for s in atl-desktop atl-sandbox atl-audio-probe atl-audio-matrix atl-opensles-install atl-opensles-shim atl-sandbox-matrix atl-run; do
  timeout -k 10 180 bash scripts/$s.sh --self-test >/dev/null 2>&1; echo "$s rc=$?"; done
# 回退：rm -rf ~/.local/atl-wrap-20261205 ~/.local/atl-opensles-20261205 out/atl-desktop-r126-20261217
```
