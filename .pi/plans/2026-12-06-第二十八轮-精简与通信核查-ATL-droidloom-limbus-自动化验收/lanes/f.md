# lane f — droidloom 代次排障（2026-12-06）

**gate**: `bash .pi/plans/2026-12-06-…/gate.sh --lane f` → `== gate rc=0 ==`（f1–f5 全 ok）。
**产物**：`reports/droidloom-generation-r28-20261206.md`、`out/droidloom-r28-20261206/generations.tsv`（16 行）、`out/droidloom-r28-20261206/{b,x3,x5,x6,x7,x8,x9,x10,x11,x12}/`。

## 命令（可复跑）
```
scripts/device-lock.sh -w 300 bash out/droidloom-r28-20261206/host-run.sh <b|x3|x5|x6|x7|x8|x9|x10|x11|x12>
# host-run.sh = device-ctl put（两侧 sha）+ 设备侧 POSIX sh dev-run.sh + 取证回拉
# dev-run.sh  = apply（KEEP_* 单变量开关）→ 读数 → --rollback → 55 复验
```
## 原始读数
```
b   （61 宿主件；runtime 树/vendor 全 55）  release=61 status=Android is ready adb=device sys.boot_completed=1  → PASS
x3  （61 树，vendor 55）                   6 次非 ready、adb 超时、无 InputFlinger connect                   → FAIL
x5  （61 树，bin 55）                                                                                      → FAIL
x6  （61 树，bin+framework+lib64 55）      8 判据全 PASS，apply rc=0                                       → PASS
x7  （bin+framework 55，lib64 61）                                                                         → FAIL
x8  （bin+lib64 55，framework 61）         8 判据全 PASS（修就绪判据后）                                   → PASS
x9  （55 树 + 61 libgui.so）                                                                               → PASS
x10 （55 树 + 61 7×dylib + libgui.so）                                                                     → FAIL
x11 （55 树 + 61 composer 对）                                                                             → FAIL
x12 （55 树 + 61 只 libdroidloom_composer.dylib.so）                                                        → FAIL
vendor.raw.img sha 每档回读 = c2750e00…（55 件，未动）
```
## 判据 / 结论
判据 = `Android is ready`（droidloomctl status）+ `adb -s 10.177.0.2:5555 get-state`=device；失败自动回滚 55。
**唯一变量 = image 包 `runtime/lib64/libdroidloom_composer.dylib.so`**（x6→x7 只换 lib64 即翻红；x8 证 framework 无辜；
x9→x10→x11→x12 收到单件）。宿主件（b）、vendor（x3）、bin（x5）、framework（x8）全排除。

## 回滚 / 收尾设备态（12:04 CST，`out/droidloom-r28-20261206/final-55-verify.txt`）
```
release=55   --failed=0   adb get-state=device
droidloomctl status = cell u1001 is running from /etc/droidloom/cell.json; Android is ready
host bins sha16 = 2f44f1b0… ab19b24b… 0f175d5c…（=55）   vendor sha = c2750e00…（=55）
```
备份 `/root/droidloom-backup-61-20261206-*`；回滚后自检「判据 5 FAIL」= 脚本期望 61 而设备已回 55，属预期。
## 工具修正（`scripts/droidloom-61-upgrade.sh`、`scripts/droidloom-58-vendor-only.sh`）
就绪主信号 = journal **或** adb `sys.boot_completed`（真机 journal 该串可 0 命中）；`READY_SETTLE_S`/`ADB_SETTLE_S` 防陈旧 ready 与假红；
`KEEP_IMAGES=1` 与 vendor-only 不再 `rm -rf $LIB/runtime`（上一轮假阴性根因）；新增 `KEEP_VENDOR`/`KEEP_RUNTIME_BIN|FRAMEWORK|LIB64`/`KEEP_RUNTIME_LIB64_TAKE`。`--selftest` 10/10 PASS。
