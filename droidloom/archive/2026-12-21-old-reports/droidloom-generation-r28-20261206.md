# droidloom 代次排障（T104）——唯一变量面 = image 包的 `runtime/lib64/`（第二十八轮 lane f，2026-12-06）

> **ROOTCAUSE: `droidloom-image-0.1.0-6x` 的 `runtime/lib64/libdroidloom_composer.dylib.so`**（55 代 `eb3787b07e72a27f…`
> 103 864 B → 61 代 `f39934fa46d7c516…` 103 928 B）。把这一件（或含它的 composer 对 / 7 件 dylib 组 / 整包 lib64）叠到 55 的
> 运行时树上 ⇒ Android 停在 boot phase、adb 不上（x7 / x10 / x11 / x12 四档复现）；lib64 留在 55、其余（宿主件/package.json/
> runtime bin/framework/vendor）全换 61 ⇒ `Android is ready` + adb device（x6 / x8 / x9）。
>
> 上一轮（12-04/12-05）「`KEEP_IMAGES=1` 只换 runtime 也起不来」与「vendor-only 也起不来」两条**是判据工具缺陷造成的假阴性**：
> 两个脚本都 `rm -rf $LIB/runtime` 却用只带 `droidloom-package-helper` 的 runtime 包回填 ⇒ Android 运行时树被删空，任何版本都起不来。
> 本轮先修工具（§4）再重跑，结论因此反转。
>
> 设备收尾 = **release 55 健康**（`Android is ready` / adb `device` / `--failed`=0 / 三件宿主件 sha 回 55 值，§5）。

## 1. 主机侧三面差分（55 vs 57/58/59/61；物料 = 各代 aarch64 runtime/image 包，sha 对 release digest）

| 面（包内路径） | 55 | 57 | 58 | 59 | 61 | 55→57 起是否变 |
|---|---|---|---|---|---|---|
| base 发布件（`droidloom-base-*`） | 0.1.0-49 | 49 | 49 | 49 | 49 | **否（唯一常量）** |
| runtime 包 `/usr/bin/*`（9 件） | 55 代 | 其余各代 | 同 | 同 | 同 | 是（每代重编） |
| runtime 包 helper / package.json / systemd units | 004 我方件 | 官方 runuser 形态 | 同 | 同 | 同 | 是 |
| image `runtime/bin/`（6→7 件） | 6 | 6 | **7（+`installd`）** | 7 | 7 | 58 起变，57 未变 |
| image `runtime/lib64/` 文件数 | **20** | **21（+`libgui.so`）** | 21 | 21 | 21 | **是（57 起）** |
| 同类 lib64 内重建件 | — | 7 个 `libdroidloom_*.dylib.so` + `libgallium_dri.so` + `libinputflinger.so` 全部换 sha | 同 | 同 | 同 | 是 |
| image `runtime/framework/services.jar` | `7d394af7a4cf` | `86259728be32` | `887b979a2136` | `887b979a2136` | `887b979a2136` | 是（57 起） |
| image `images/vendor.raw.img` | `c2750e008cf286ab…` | 未解包（每代不同） | 未解包 | `e9815bd83619bbfd…` | `33894388d071f6f1…` | 每代不同 |
| vendor 内 `/etc/init/`、`/etc/selinux/`、`/build.prop`（property 默认值、init 顺序） | — | — | — | **与 55 零差异**（仅 `droidloom-power.rc` 多一个 socket 行） | 同 | **否** |

判据：三面里 **runtime 包、image-runtime-tree、image-vendor** 三项都在 55→57 起变，base 恒定 ⇒ 主机侧只能收窄到「image 包树内」，
无法单靠包证据定死。真正判决靠下面设备侧的单变量矩阵。原始清单/差异表沿用
`out/droidloom-61-base-diff-20261205/`（manifest-{55,59,61}、image-diff-55-59-61.tsv、runtime-diff-*），本轮补了 57/58 的
`lib64/`、`bin/`、`framework/services.jar` 读数（解包于 `/tmp/dl5758/ex{57,58}/`，未入仓）。

## 2. 设备侧单变量矩阵（每行只动一个维度；判据 = `Android is ready` + `adb -s 10.177.0.2:5555 get-state`=device）

`gen<TAB>runtime<TAB>base<TAB>verdict` 全表见 `out/droidloom-r28-20261206/generations.tsv`；本轮新增 8 档：

| 档 | 变了什么（相对 55） | 判定 | 关键读数 |
|---|---|---|---|
| **b** | 61 宿主件 + `package.json`（runtime 树/images 全 55） | **PASS** | `release 61`、`Android is ready`、adb `device`、`sys.boot_completed=1`；cell 起后 ~40 s ready（`b/state-61host55image.txt`） |
| x3 | 61 宿主件 + 61 runtime 树（vendor 留 55） | FAIL | 6 次非 ready、adb 超时；journal 有 wayland 起来但**无** `direct input: connected to InputFlinger`（`x3/during.txt`） |
| x5 | 61 树，`bin/` 留 55 | FAIL | 同上（`x5/apply.log`） |
| x6 | 61 树，`bin/`+`framework/`+`lib64/` 留 55 | **PASS** | 8 判据全 PASS，apply rc=0 |
| x7 | `bin/`+`framework/` 留 55，**`lib64/` 换 61** | FAIL | 6 次非 ready（`x7/apply.log`） |
| x8 | `bin/`+`lib64/` 留 55，`framework/` 换 61 | **PASS** | 8 判据全 PASS（修好判据后；`x8/apply.log`） |
| x9 | 55 树，`lib64/` 只叠 61 的 `libgui.so` | **PASS** | 8 判据全 PASS（`x9/apply.log`） |
| x10 | 55 树，`lib64/` 叠 61 的 7 个 dylib + `libgui.so` | FAIL | 6 次非 ready（`x10/apply.log`） |
| x11 | 55 树，`lib64/` 只叠 61 的 `libdroidloom_composer_aidl.dylib.so` + `libdroidloom_composer.dylib.so` | FAIL | 6 次非 ready（`x11/apply.log`） |
| x12 | 55 树，`lib64/` 只叠 61 的 `libdroidloom_composer.dylib.so`（单件） | FAIL | 6 次非 ready、adb FAIL（`x12/apply.log`） |

判决链：x6（lib64 55）PASS → x7（仅 lib64 换 61）FAIL ⇒ **lib64 单独足以复现**；x8（framework 61）PASS ⇒ framework 无辜；
x5（bin 55 + lib64 61）FAIL ⇒ bin 不是解；x9（只加 libgui.so）PASS + x10（7 dylib + libgui）FAIL + x11（composer 对）FAIL + x12（只加 `libdroidloom_composer.dylib.so`）FAIL
⇒ 元凶单点到 **`libdroidloom_composer.dylib.so`**（61 代单件即可复现 boot 卡死）；其余 5 个 dylib 与 `libgui.so` 不在关键路径上。
vendor 每档都保持 55（`vendor_sha=c2750e008cf286ab…` 每档回读一致，见各 `during.txt`），故 vendor 已排除。

## 3. 上游面（只读，本轮零外发）

`#67` 仍 open，维护者 12-04 只要求「try release 61」+ 5 份取证清单；其点名 health HAL 在 55↔61 逐字节相同且 55 能起 ⇒ 与本机矩阵不相容，
本机证据把边界推到 **lib64 内 droidloom 自有的 7 个 dylib**（composer / surface_bridge / denial_ipc / denial_protocol / syncobj / task_control / composer_aidl）。
七件在 57 已全部重建（57 的 lib64 = 55 + `libgui.so` + 9 件换 sha），与「57 起挂」的时间边界一致。

## 4. 判据工具缺陷与修正（`scripts/droidloom-61-upgrade.sh`，本轮实测驱动）

1. **`journal 'Android is ready'` 恒 0 命中**：健康 55 与已 ready 的 61 宿主件组合上都是 0（`journalctl --user -u droidloom.service | grep -c` = 0）。
   该字符串只在 `droidloomctl status` 输出里 ⇒ 旧 `primary_ready` 是死信号，把全部就绪判断压到会阻塞 250 s 的 ctl 上。
   **修**：主信号 = journal 命中 **或** `adb -s 10.177.0.2:5555 shell getprop sys.boot_completed` = 1（8 s 超时，非阻塞）。
2. **start 后立即读 ctl 会读到上一轮 ready 的陈旧态**：实测一次 `cell ready（ctl 辅助读数，第 0 s）` 之后判据 2 adb FAIL（x8 首跑）。
   **修**：新增 `READY_SETTLE_S`（首轮 poll 前沉降）+ 判据 2 的 `ADB_SETTLE_S`（默认 60 s 内轮询 `adb devices`）。
3. 另修两处**实验工具缺陷**（直接造成上一轮假阴性）：`KEEP_IMAGES=1` 与 `droidloom-58-vendor-only.sh` 都 `rm -rf $LIB/runtime`
   却只回填 helper ⇒ 删空 Android 运行时树。现 `KEEP_IMAGES=1` 不动 runtime 树；vendor-only 变体不再删树；
   新增细分开 `KEEP_VENDOR` / `KEEP_RUNTIME_BIN` / `KEEP_RUNTIME_FRAMEWORK` / `KEEP_RUNTIME_LIB64` / `KEEP_RUNTIME_LIB64_TAKE`。
   `--selftest` = **10/10 PASS**（新增 `primary_adb_boot` 用例守新信号）。

## 5. 回滚记录与 55 健康回读

每档都走 `sh droidloom-61-upgrade.sh --rollback`（apply 判据 rc=1 时还会自动回滚），备份目录
`/root/droidloom-backup-61-20261206-{105846,110030,110807,111652,112413,112821,113049,1141xx}`（设备侧保留）。
最终回读（`out/droidloom-r28-20261206/b/rollback-55.txt` 与各 `after.txt`）：

```
release              = 55
droidloomctl status  = cell u1001 is running from /etc/droidloom/cell.json; Android is ready
adb -s 10.177.0.2:5555 get-state = device
systemctl --failed   = 0
host bins sha16      = droidloomd 2f44f1b0ab1ebf51 / droidloom-wayland ab19b24b21cf1b65 / supervisor 0f175d5c15cdaa06
vendor.raw.img sha   = c2750e008cf286ab80c14fe5c0decf6529f7ef0f0e6868f83560fac8a15c6ba8
runtime/bin          = 6 件（无 installd）
```

注：回滚后自检的「判据 5 FAIL」是脚本期望 `release=61` 而设备已回 55 的**预期**读数，不是设备异常。

## 6. 下一刀（未做，留给下一窗）

1. **已单点到文件**：`libdroidloom_composer.dylib.so`（x12）。下一步是查它与 55 的 `runtime/bin/android.hardware.graphics.composer3-service.droidloom`
   之间的 ABI/符号差（`readelf -d`/`nm -D` 两端对账，纯主机侧），判断 61 dylib 是否要求 61 composer3-service（bin 档）——若是，则「bin+lib64 同代」是**不可拆的原子对**，
   而不是 lib64 单独坏。工装已就绪：`KEEP_RUNTIME_LIB64_TAKE="<文件名…>"` + `KEEP_RUNTIME_BIN=0/1` 可做该对拆合。
2. **可用组合已经拿到**：61 宿主件 + 61 runtime bin/framework + 55 lib64 + 55 vendor 能起（x8）；要不要把它当「能用的最新代」取决于
   上面 7 件 dylib 的用途（composer/surface_bridge 属图形链，缺失会在新版功能面留缺口）⇒ 先点名再决定，不要盲目停在这个拼装态。
3. 上游：本机矩阵与 `#67` 的 health 指认不相容，可作回帖证据（外发另批，本轮零外发）。

## 6b. 设备终态回读（收尾，2026-12-06 12:04 CST，`out/droidloom-r28-20261206/final-55-verify.txt`）

```
release                          = 55
systemctl --failed               = 0 行
adb -s 10.177.0.2:5555 get-state = device
host bins sha16                  = 2f44f1b0ab1ebf51 / ab19b24b21cf1b65 / 0f175d5c15cdaa06   （= 55 值）
vendor.raw.img sha256            = c2750e008cf286ab80c14fe5c0decf6529f7ef0f0e6868f83560fac8a15c6ba8（= 55 值）
runtime/bin                      = 6 件（无 installd）
droidloomctl status              = cell u1001 is running from /etc/droidloom/cell.json; Android is ready
```

## 6c. 本轮最终判据表（代次 → 结论）

| 代次 | 结论 |
|---|---|
| 55 | 唯一可用（`Android is ready` + adb device） |
| 57 / 58 / 59 / 61（整包） | 全挂（本轮未复跑 57/58/59；61 有 12-05 原始读数） |
| 61 宿主件 + 55 运行时树/vendor（b） | **PASS** ⇒ 宿主面无辜 |
| 61 树 + 55 vendor（x3） | FAIL ⇒ vendor 不是解 |
| 61 树 + 55 bin/framework/lib64（x6）、61 树 + 55 bin/lib64 + 61 framework（x8） | **PASS** ⇒ bin/framework 无辜 |
| 61 树 + 61 lib64（x7/x10/x11/x12） | FAIL ⇒ **lib64 内的 `libdroidloom_composer.dylib.so` 是唯一充分变量** |

## 7. 卫生

只读主机 + 设备单变量替换（cell 重启/回滚，均由官方脚本路径执行）；未动分区/槽位/boot；未 `pm clear`；未写账号；未解锁桌面；
`adb` 一律 `-s 10.177.0.2:5555`；外部命令 `timeout -k` 全覆盖；整笔设备窗由 `scripts/device-lock.sh -w 300` 持有；零外发；未 `git commit`。
