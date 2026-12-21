# r109 lane A · ATL-FUNC 回执（2026-12-15）

## 结论

**PASS**（缺口落地 + 单变量 A/B + 阴性对照 + 判据自检全绿；零设备动作、零外发、未 commit/push）。

- 选中缺口 = T105 能力矩阵行 7「剪贴板 / 通知」的**剪贴板读半边**（ATL `ClipboardManager` 读路径五处桩 + `ClipData`/`ClipDescription` 三处桩）。
  语料 16 枚侧已无可达 framework/native 缺口（余 = 既定裁决：OpenXR runtime / Unity Vulkan WSI / 多进程 / 32 位），
  行 7 的通知半边 ATL 早已实现（GNotification，不是桩）⇒ 排除表见报告 §1。
- 三臂契约（同一次 `scripts/atl-clipboard.sh --run -t 40`）：
  `clip-baseline` **FAIL/clip-read-stub** ↔ `clip-fixed` **PASS/clip-roundtrip-ok** ↔ `clip-blank` **FAIL/negative-control-blank**（contract 三臂全 ok）。
- 判据自检：`scripts/atl-clipboard.sh --self-test` **PASS=31 FAIL=0**（含坏值必红 NEG）；
  `scripts/atl-sandbox.sh --self-test` **PASS=17 FAIL=0**（带新前缀与裸跑均绿，未回归）。
- 回归：新前缀上 `demo_app` / `gles3jni` 仍 `5-window / ran_ok / window_hit=1`；无残留进程（0）。

## 产物路径

- 报告：`reports/atl-func-r109-20261215.md`
- 判据脚本：`scripts/atl-clipboard.sh`（新；`--build-prefix/--build/--run/--all/--self-test`）
- 补丁 + 探针源码 + README：`patches-userland/atl-clipboard-20261215/{0001-clipboard-read-path.patch,README.md,probe/**}`
- 造件根：`out/atl-clipboard-20261215/`（1.6 G：`src/` 树副本、`prefix/` 已修前缀、`atl-clip-probe.apk`/`atl-clip-blank.apk`、
  `run-clip-{baseline,fixed,blank}/`、`run-clip-*-fail-20261215T07*Z/` 首跑失败证据、`reg/` 两枚回归、`build-prefix.log`、`summary.tsv`）
- 收件副本：`reports/artifacts/atl-r109-20261215/`（`clipboard-summary.tsv`、`clip-*-verdict.txt`、`clip-*-probe.log`、
  `clip-*-host-clipboard.tsv`、`selftest-clipboard.log`、`selftest-sandbox.log`、`prefix-vs-base.diff`、`dex-analyze.log`、
  `probe-apks.sha256`、`prefix-artifacts.sha256`、`build-prefix.log`、`reg-*-verdict.txt`、`leftover-procs.txt`、
  `dbus-notification-listnames.log`、`recon-wl-clipboard.log`）
- 账本：`versions/out-artifacts.tsv` **仅追写** `out/atl-clipboard-20261215` 一行（父会话授权，已跑 out-status --check 绿）

## 关键数字

| 项 | 读数 |
|---|---|
| 单变量（前缀 diff） | `out/atl-offset-size-20261214/prefix` vs `out/atl-clipboard-20261215/prefix` **只有 2 个文件不同**：`api-impl.jar`（`bab592a2…`→`af932035…`）与 `natives/libtranslation_layer_main.so`（`006c0130…`→`7307821e…`） |
| dex 面 | 类型表 **2127 项** 逐项相同；字符串表仅多 **1** 条 `native_get_clipboard`（baseline 39950 → fixed 39951） |
| clip-baseline | `get_text=<null>` `has_text=false` `get_primary=<null>` `has_primary=false` `count=-1` `desc=<null>`；X11 侧末值 `ATL-R109-CLIP-PRIMARY` |
| clip-fixed | `get_text=ATL-R109-CLIP-DEPRECATED` `has_text=true` `get_primary=ATL-R109-CLIP-PRIMARY` `has_primary=true` `count=1` `desc=1:text/plain`；X11 侧末值 `ATL-R109-CLIP-DEPRECATED` |
| clip-blank | 仅 `PROBE clip_skipped`（零读标记）；X11 侧空 |
| 探针 APK sha256 | probe `29ea6bd1…ccc0`（baseline/fixed 同枚）、blank `898f3eb0…997f` |
| 自检 | clipboard **31/31**；sandbox **17/0**（带前缀 + 裸跑）；out-status `--check` 第 25 项 `[ok]`；残留进程 **0** |
| 首次失败（已留档） | 三臂首跑 `clip-probe-not-run`/`no-probe-output` ⇒ 定因 ART stdout 行前置 `\0`（已修判据解析） |

## 复现命令

```bash
cd /home/xuqianhui/y700-elden
P=$PWD/out/atl-clipboard-20261215
bash scripts/atl-clipboard.sh --self-test                                         # PASS=31 FAIL=0
timeout -k 15 900 slots run y700-elden:ATL-clipboard-r109 --jobs 8 -- \
  bash scripts/atl-clipboard.sh --build-prefix --build -o $P                      # 前缀 + 两枚 APK
timeout -k 15 600 bash scripts/atl-clipboard.sh --run -t 40 -o $P                 # 三臂
ATL_PREFIX=$P/prefix timeout -k 10 180 bash scripts/atl-sandbox.sh --self-test    # PASS=17 FAIL=0
LC_ALL=C diff -rq --no-dereference out/atl-offset-size-20261214/prefix $P/prefix  # 只 2 个产物不同
python3 scripts/out-status.py --check | tail -2
```

## 边界与副作用（如实）

- 零设备动作（无 ssh/adb）；零外发；未 `git commit`/push；窗口只在 `vscreen` profile `lob-remake`（`:3`），未碰 `:0`。
- **副作用 1 条**：开工侦察的 `vscreen exec lob-remake -- sh -c 'printf recon-109-token | wl-copy; …'`
  因 `vscreen exec` 不传 profile 的 `WAYLAND_DISPLAY`/`XDG_RUNTIME_DIR`，实际写进了**用户真会话的 wayland-0 剪贴板**
  （`reports/artifacts/atl-r109-20261215/recon-wl-clipboard.log`）。发现后已停用 `wl-*`；判据不依赖宿主剪贴板，
  旁证改用 `DISPLAY=:3 xclip -o`（只碰无头屏的 XWayland）。未再触任何用户会话状态。
