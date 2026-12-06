# 第三十四轮：61 档首跑（合并 recipe 覆盖项）全绿 —— b2a 关单；物料清单/串口取证/回滚三处补洞

- 轮次：2026-12-06 第三十四轮（承接第三十三轮 `reports/droidloom-b2a-recipe-override-r33-20261206.md`）
- 设备窗：`out/droidloom-r34-20261206/`（`window.sh` = v1 有缺陷版、`window2.sh` = 修正版；`apply2.log`、`post2.txt`、`b2a-verdict.txt`、`serial-window2.log`、`rollback2.log`、`final2.txt`）
- 设备终态：`release=55`、`cell.json` 51 条 md5 `2fe597f2a811a5a06c6ae09e673565cf`、设备侧 `adb sys.boot_completed=1`、`systemctl --failed=0`、`surfaceflinger/composer3 = 1/1`、`boot_id` 全程未变（无主机重启）

## 0. 结论行

1. **b2a 关单（61 档首跑 PASS）**：把 61 recipe 的 2 条覆盖项（`bin/installd`、`lib64/libgui.so`）合并进 `cell.json`（51→53）后，
   61 档 `--apply` **rc=0**，11 条机器判据全绿（§2）：`adb boot_completed=1`（Android 17）、`surfaceflinger=1`、
   `composer3=1`、`system_server=1`、`logcat -b crash` 无 `CANNOT LINK … surfaceflinger`、`dmesg` 无 `exited 4 times`、
   `diff-recipe rc=0`、`status = Android is ready`。⇒ #852 的通路（数据面 bind）是 b2a 的完整解，
   **不需要改 Android 分区、不需要给 surfaceflinger 打 RUNPATH**。
2. **61 起来得很快**：用户单元 journal 里 `started cell u1001` 后 8 s 内四通道全连（direct input / clipboard / notifications / media），
   `wait_cell_ready` 在**第 5 s** 由主信号（journal `Android is ready`）判绿——不是 ctl 陈旧态（§3）。
3. **就绪判据再修一刀（#854 收口）**：v1 窗口实测到「ctl 单绿 → 第 0 s 判 ready」的假绿路径（`apply.log`）；
   本版 `wait_cell_ready` 对 ctl 单绿只记 WARN 继续轮询，`judge1` 把 ctl 单绿降为 **SKIP（rc=2）**，只有主信号（journal/adb 地面真相）才判 PASS。
4. **物料清单补洞**：`cell-spec-arm64.json` **不在任何发布包**（runtime 678 条 / image 305 条文件里 grep 0 命中），
   新增 `scripts/droidloom-61-stage.sh`（`--check/--mirror/--push/--selftest`）+ doctor §48 A5（含「recipe 缺 ⇒ 判红」反作弊）。#856
5. **串口取证：通道早就在役**（`elden-serial-logger.service` + `/var/log/elden-serial/ttyACM0.log`），14:0x abrupt 主机复位的
   尾巴就在日志里（shutdown/panic 标记 0）；pstore 不是备选（`record_size=0` + #733 DDR 不跨复位）。新增 doctor §49 防静默失效。#855
6. **回滚语义补洞**：61→55 回滚原先不恢复 `cell.json` ⇒ 55 runtime 里没有 61 覆盖项的源件 ⇒ cell `start-limit-hit`、整机没有 Android，
   而 `status`/`--failed` 都看不出。修 = `backup_all` 备份 + `rollback` 在 start 前恢复；doctor §48 A6（含反作弊）+ 单测 12/12。#858
7. **`bin/installd` 覆盖项影响面已评估**（`out/droidloom-r34-20261206/installd-impact.md`）：AOSP android-17.0.0_r1 的 installd
   + 单条补丁 0040（`kHostFolderRe` 正则）；DT_NEEDED/符号/protocol 与 base-49 原件同构，装与不装都不影响启动/装包/dexopt，
   差别只在「卸载/清理时不把宿主共享文件夹当 app storage」。⇒ 不是 b2a 的因果件，也不需要首跑前特殊处理。

## 1. 机制回顾与本次改动的因果

| 环节 | 之前 | 本轮 |
|---|---|---|
| 升级路径是否合并覆盖项 | 第三十三轮已接进 `droidloom-61-upgrade.sh`（`merge_cell_overrides()`） | 首次真跑：`MERGED 2 条（51→53）`、`diff-recipe rc=0` |
| recipe 是否进物料 | 靠人记着手拷（`build/droidloom-61-src/packaging/`） | `scripts/droidloom-61-stage.sh --push` 统一下发 + 校验 sha/结构 |
| 就绪判据 | ctl 单绿可判 PASS（r33 #854 已指出假绿，但升级脚本未改） | 主信号优先；ctl 单绿 = SKIP；单测 `ctl_stale_ready` |
| 回滚 | 只恢复文件 | 文件 + `cell.json`（缺一即 cell 起不来） |
| 重启取证 | 文档写「先接 pstore/串口」 | 核实串口通道在役 + doctor §49 机检 + 串口切片进窗口产物 |

## 2. b2a 关单判据（机器可读，`out/droidloom-r34-20261206/b2a-verdict.txt`）

```
PASS  release=61
PASS  adb boot_completed=1
PASS  no logcat CANNOT LINK surfaceflinger
PASS  no dmesg exited 4 times
PASS  no dmesg CANNOT LINK sf
PASS  surfaceflinger=1
PASS  composer3=1
PASS  system_server=1
PASS  status ready
PASS  cell.json 53 entries
PASS  diff-recipe rc=0
VERDICT PASS
```

读数出处：`post2.txt`（全部**设备侧**：`adb` 经 `scripts/device-ctl ssh "adb -s 10.177.0.2:5555 …"`；#857 记录了宿主直连为什么恒空）。

`apply2.log` 关键行：

```
[cell-override] merge: MERGED 2 条（合并后共 53 条）
[droidloom-61] WARN: ctl 单绿（主信号未绿），按 #854 继续轮询（第 0 s）
[droidloom-61] cell ready（journal 主信号，第 5 s）
[droidloom-61] 判据1 PASS: 主信号绿 + droidloomctl status ready（双绿）
[droidloom-61] 判据2 PASS: adb 10.177.0.2 device（沉降 0s）
… 判据 3–8 全 PASS
[droidloom-61] 升级成功；备份保留在 /root/droidloom-backup-61-20261206-150357
```

## 3. 就绪判据的假绿（v1 实测，已修）

v1 窗口（`window.sh`，修正前的脚本）`apply.log`：

```
[droidloom-61] cell ready（ctl 辅助读数，第 0 s）
[droidloom-61] 判据1 PASS: droidloomctl status ready（journal 主信号未绿）
[droidloom-61] 判据2 PASS: adb 10.177.0.2 device（沉降 5s）
```

第 0 s 就绿 = cell 重启后 `droidloomctl status` 吐上一轮陈旧态的已知形态（r33 exp3）。本轮把这条路径改成
「ctl 单绿 = 继续轮询 / judge1 返回 2=SKIP」，v2 实测生效（先 WARN，5 s 后主信号绿）。
单测：`--selftest 12/12 PASS`（新增 `ctl_stale_ready`、`rollback_restores_celljson`）。

## 4. 串口取证（#855）与 14:0x 复位

- `elden-serial-logger.service` 在役（`serial-fanout.sh`，`Restart=always`），日志 `/var/log/elden-serial/ttyACM0.log`。
- 14:02:57 那次 abrupt 复位：切窗内 `systemd-shutdown|Reached target Shutdown|Kernel panic|Oops:|watchdog: BUG` **0** 命中；
  最后 40 行是 `surfaceflinger exited 4 times before boot completed` 循环，下一行直接 `Booting Linux`。
  ⇒ 与 b2a 同窗口发生，但**没有可证的因果链**（b2b 成因仍未定，按硬件面/下次复现再判）。
- pstore 备选被证否两次：`ramoops` 参数 `mem_size=4 MiB = pmsg 2 MiB + console 2 MiB` ⇒ `record_size=0`（无 record 区）；
  且 #733 已证 DDR 不跨复位。
- 机检：`scripts/doctor/49-serial-evidence.sh`（unit active / 日志新鲜 ≤600 s / 最近开流后必须有内核启动头 / 两条反作弊）。

本轮窗口的串口切片：`serial-window2.log` 1410 行，`shutdown/panic/oops = 0`、`surfaceflinger CANNOT LINK = 0`。

## 5. 物料清单（#856）

```sh
scripts/droidloom-61-stage.sh --check     # 包 sha / host-bins SHA256SUMS / recipe 结构（53 条，含 b2a 两条）/ 工具 selftest
scripts/droidloom-61-stage.sh --push      # /tmp/droidloom-61/{runtime,image,host-bins,cell-spec-arm64.json} + /tmp/{upgrade,override}
scripts/droidloom-61-stage.sh --selftest  # 1 正路 + 3 负路
```

`--push` 自带持久副本：升级脚本/合并工具/recipe 同时 `cp -a` 到设备 `/root/droidloom-61-material/` 并 `sync`（`/tmp` 是 tmpfs，复位即丢；窗口另留一份 `/root/droidloom-r34/` 兼容旧用法）。

## 6. 回滚路径自证（#858）

v2 窗口在 61 全绿后显式回滚（本轮不改变项目默认版本）：

```
[droidloom-61] 回滚：从 /root/droidloom-backup-61-20261206-150357 恢复
[droidloom-61] 回滚：cell.json 覆盖项已恢复到备份态（51 条）
```

回滚后核实（`final2.txt` + 复读）：`release=55`、`cell.json` 51 `2fe597f2…`、`adb sys.boot_completed=1`、
`failed units=0`、`surfaceflinger=1`、`boot_id` 未变。

## 7. 未闭合

1. **61 是否转正**：61 档现在可复现地健康（30 s 窗口内全绿），但项目默认基线仍是 55（limbus/自动化验收基线）。
   转正要单独评估（audio/相机/输入法/持久性），本轮只关 b2a，不改变默认版本。
2. **b2b 成因**：14:0x 复位仍无 shutdown/panic 标记；串口通道已可机检，下次复现优先看 `serial-window*.log` 与 `/root` 侧 phase 记录。
3. **61 的 x7/x10（混装档）**：本轮证明「61 自洽 + 覆盖项」可行；x7/x10 属 bin/lib64 代次混装（b1），仍是独立失败类，不要与本轮混账。
4. **`droidloom-package-helper setup` 从未重跑**（`package-state.json` 记 54 而在役 55）：`--from-recipe` 是最小修法；
   是否在升级末尾恢复「跑 setup」仍是产品决策。
5. **仓内 `packaging/debian/.work/payload49/base/…/images/*.img` 是 48 MiB 截断副本**（不是 base-49 取证源；见 `installd-impact.md` §0）。

## 8. 通信 lane（只读，D10 常设）

`reports/comm-lane-r34-20261206.md`：窗内人类待回应 **0**；补扫 D10 未监区间（12-05T12:43:31Z→12-06T06:00Z）有 3 件需动作——
Krzysztof 对 wcn7861 v2 的实质技术质询（我方回信只答了频率）、sashiko `[Medium]`（复用 `qca_soc_data_wcn7850` 会灌错固件）、
droidloom `#67`（Gibbz 要宿主日志 + 补丁 0043）。**本轮零外发**；这些留作下一轮外发批次的输入（发信仍需三件前提 + `send-approval`）。

## 9. 机器人评审（wcn7861 系列，2026-12-06 判读）

`scripts/bot-review-check.py` 现读（**一次扫描**，未连跑）：`wcn7861-bt-20261205` 8 条、`wcn7861-bt-v2-20261205` 4 条，
其中 **1×[High] + 2×[Medium] + 7×[Low]** 未处理 → 已逐条判读并登记 `versions/bot-review-handled.tsv`：

| 评级 | 结论 | 处置 |
|---|---|---|
| [High] 8 Mbps `max-speed` 被静默映射成 115200 | **判真**：上游 `qca_get_baudrate_value()` 无 8 Mbps 项（v7.4-rc5 最高 3500000），本机 8M 依赖未提交的 peripheral 协商 | v4 = binding 例子与 dts 降到 3000000（方向 `patches/candidate-bt-maxspeed-3000k.patch`）；cover 明说 8M 属另一系列 |
| [Medium] fallback 会灌 WCN7850 默认固件（v2/v3 各一条） | **判真**：`firmware-name` 可选 + `qca_serdev_probe()` 忽略返回值 | v4 = fallback 对 `if/then` 要求 `firmware-name` 必填（driver 0 行，见 `reports/wcn7861-reply-draft-r34-20261206.md` §2.1） |
| 7×[Low]（重复 schema / redundant `firmware-name` / subject 措辞 / description 写 schema 理由 / required 排序 / 例子速率 / 大小写） | 判真或随 v4 消失 | v4 删独立 schema 折叠进 `qcom,wcn7850-bt.yaml` ⇒ 重复类三条消失；其余按草稿 §4.3 重写 |
| bluez.test.bot CI（无评级，v2/v3 各一条） | 机械项：新增文件触 MAINTAINERS 提示 + gitlint `create mode` 行 88>80 | v4 不新增文件 ⇒ 消失 |

**工具侧修正（本轮）**：空正文机器人回帖不再算 finding；**无评级但有正文**的机器人回帖（lkp/bluez CI 类）现在有可登记 key
（之前 `key=None` ⇒ 判读了也登记不上，全扫恒 rc=3）；`--selftest` 67/67。
**频率**：用户 2026-12-06 裁定同一系列 ≥30 min 才重扫（全扫 ≈80 次 lore 请求，不连跑），已写进 `TASKS/NEXT.md` §4.0 与脚本头注。
