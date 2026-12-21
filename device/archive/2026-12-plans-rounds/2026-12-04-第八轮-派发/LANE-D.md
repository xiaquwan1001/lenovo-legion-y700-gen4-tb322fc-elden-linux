# LANE-D（T105 ATL P0）— L0 收口记录

> 状态：**L1 被中断收口**。lane D 的 L1（`0c186eb3`）在等一个**已退出**的编件（step3 于 10:56:44 rc=2 结束），
> 连续 30 min 无推进、steer 未能投递 ⇒ 按「子代理空转，父代理自己做」收口；证据全部取自它落盘的日志。

## L2 拆分与实际执行

| 步 | worker | 结果 |
|---|---|---|
| D1 wolfSSL `--enable-jni` + bionic_translation | `c85dff6d`（complete） | **PASS**（`WOLFSSL_JNI` 2 处；`lib*_bio.so` 三件 install） |
| D2 art_standalone | `b7453f55`（stalled → 被中断） | **FAIL rc=2**：`bionic_dlsym/dlopen/dlerror` undefined ⇒ `dex2oat` 链接失败 |
| D3 ATL 本体 + demo APK | 未启动 | **NOT RUN**（`step4_atl()` 仍是 `:;` 占位） |

## 产物

- `archive/20261219-reports-old/t105-atl-p0-20261204.md`（四步读数、根因、最小下一步、决策②取证、零外发声明）
- `scripts/atl-p0-build.sh`（`--step 1..4`；step4 待填）
- `out/atl-20261204/`（2.9 G，含三棵源树与日志）、`~/.local/atl-20261204`（348 M）

## L0 复核

- 读日志原文核对（不是引 L1 转述）：`step3-driver.log` 的时间线与 rc、`step3-art-build.log` 的三条 undefined、`options.h` 的 `WOLFSSL_JNI`、`step2-ninja-install.log` 的 symlink 行。
- 磁盘：`df` = 651 G 已用 / 239 G 可用（增量 ≈ 5 G），与产物体量一致。
- 越界：空（未碰 `patches/upstream/**`、`TASKS` 状态行、设备、外发）。
