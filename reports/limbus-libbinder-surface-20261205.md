# limbus `libbinder` 内容面单变量实验（2026-12-05，第二十一轮 lane a）——**该面不可用此法测（中性化后 cell 起不来），已按预案立刻回滚**

> 承接 `reports/limbus-keys3-20261205.md`（属性面 brand/flavor/device 三键全阴性）与 `reports/limbus-t57-next-20261205.md` §2（libbinder 内容串取证）。本轮把登记的最后一面——**`libbinder.so` 内容里的品牌串**——做成单变量实验：等长中性化 `DROIDLOOM_CELL` 与 `u:r:droidloom_unconfined:s0` 两串。
> **结果：等长替换本身使 cell 无法启动**（`droidloomctl status` 20 分钟不出 `Android is ready`，supervisor 静默不 ready、无报错行），按 PLAN §2-a 第 4 条预案**立刻回滚**，判「该面不可用此法测」。设备侧全程零分区/零槽位写入、无 `pm clear`、无重装、不 commit。
> 驱动脚本 = `out/limbus-libbinder-20261205/lane-a-run.sh`（整笔持 `device-lock`，lib-device-lock fd 9，全命令 `timeout -k` 套壳）；`ssh elden` → `adb -s 10.177.0.2:5555`；`MDX5T…` 未触碰；设备侧进程查法 `ps -eo comm | grep -cx` 口径未违反。

## §0 结论先行

| 项 | 读数 |
|---|---|
| 两串位置 | `DROIDLOOM_CELL` @ file offset **0x2dc5e**（十进制 187486）、`u:r:droidloom_unconfined:s0` @ **0x3017d**（196989），均在 **`.rodata`**（[0x25a10, 0x30518)）内，全文件各仅 1 处 |
| 等长替换 | `DROIDLOOM_CELL`(14 B) → `NEUTRALCELL000`(14 B)；`u:r:droidloom_unconfined:s0`(27 B) → `u:r:unconfined_neutral00:s0`(27 B)。**两串替换均与原串逐字节同长**；文件字节数改前改后均 **985760**（`wc -c`/`stat`），`cmp -l` 差异字节 33（替换位上实际不同的字节） |
| sha 前后 | 原 `82165e0e9b12dc210cbac8a5a9fc68b1718b6da69ed8488613410b8ff508c665` → 中性化 `a630b620f5211b0e06c2b7b2edc5903567dad27fc8be6911d751907f62d58edd` → 回滚后 `82165e0e9b12dc210cbac8a5a9fc68b1718b6da69ed8488613410b8ff508c665`（与原件逐字节同，`cmp` IDENTICAL 路径 + 双侧 sha256 复核） |
| cell 启动 | **中性化件部署后 20 分钟无 `Android is ready`**（17:03:26 `started cell u1001` 后一直挂起；17:22 实测 `ps -eo comm` 无 `droidloom-supervisor`、`droidloomctl status` 卡 "Waiting for Droidloom to respond"） |
| `.hkr` `Root_Detection` | 改前（baseline）= **1**；中性化态**未跑到 launch**（无新 `.hkr`）；回滚后阴性对照 = **1** |
| `Kill Process` 计数 | baseline = **2**（均 `[20059]`）；中性化态未跑到；阴性对照 = **2** |
| 存活秒 | baseline **3.98 s**；阴性对照 **4.01 s**（t+70s pidof 均 空） |
| 判定 | **libbinder 内容串面「不可用等长替换法测」**：两串疑似被 cell 自身启动路径依赖（`DROIDLOOM_CELL` 是 droidloom 运行时的发现/握手标记），动它 ⇒ supervisor 不 ready，判据链根本到不了 AppSealing。**不能据此判这两串是/不是 AppSealing 判据**——阴性结果不可达。 |

## §1 取证：哪一份 libbinder 被 app 加载

- `cell.json` `android_file_overrides` 含 `{"source": "/usr/lib/droidloom/current/lib64/libbinder.so", "target": "/system/lib64/libbinder.so"}`（`11-maps-libbinder.txt`）。
- app 进程 maps 实证（宿主 root 经 procfs，home app pid 702209）：`/system/lib64/libbinder.so` 四段映射（r–p/r-xp/r–p/rw-p，inode 1966586），与 limbus 必映射同路径（上一轮 t57 已抓到 limbus 自身 maps 含 `/system/lib64/libbinder.so`）= `11-maps-libbinder.txt`。
- 三点 sha 一致（宿主在役件 / cell 内 `/proc/<cell-init>/root/system/lib64/libbinder.so` / 本轮取证件）均 `82165e0e…`（`baseline-libbinder-sha.txt`、`80-final-state.txt`）。
- 串取证全文 = `12-libbinder-strings.txt`（grep -aob 偏移、readelf -S section、上下文字节）。

## §2 单变量改动与等长实证

本地 `python3` 单点替换（`lane-a-run.sh` 头注记录映射）：

```
0x2dc5e  DROIDLOOM_CELL(14)            -> NEUTRALCELL000(14)
0x3017d  u:r:droidloom_unconfined:s0(27) -> u:r:unconfined_neutral00:s0(27)
```

等长实证（`12-libbinder-strings.txt`）：`stat -c %s` 两者均 **985760**；`cmp -l | wc -l` = **33**（两串共 41 字节位中实际不同的字节数；逐字节等长替换、无长度变化）。设备侧改前备份 = `/root/droidloom-libbinder-backup-20261205/libbinder.so.orig`（`10-device-backup.txt`，sha 同原件）。

## §3 前置门与启动读数

- 改前 `resolve-activity`：`com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity`（`00-pregate-resolve-activity.txt`）。
- baseline launch（17:02:09）：launch ok → **存活 3.98 s**、`Kill Process` 计数 **2**（`E AppSealing: Kill Process [20059]` 两条）、`.hkr` `Root_Detection=1` / `ErrCode=20059`（`baseline-launch.txt`、`baseline-hkr.txt`）。
- **中性化件部署**（`neutral-deploy.txt`）：stop → scp → install（sha `a630b620…` 双侧核对）→ start rc=0，`started cell u1001`（17:03:26）——但此后 **20 分钟 `droidloomctl status` 始终不出 `Android is ready`**；`ready()` 40×(30 s 超时+5 s) 耗尽后判失败。journal 全窗（`42-neutral-startup-journal.txt`）**无任何 error/denied/died 行**：supervisor 静默挂起，不上报 ready。17:22 旁证：`ps -eo comm | grep droidloom-supervisor` = 0（进程已不在）、`droidloomctl status` 60 s 超时无输出。
- getprop：中性化态 cell 未 ready、adb 不回连，**无中性化态 getprop**（`20-getprop-neutral.txt` 为空、`21-pregate-neutral.txt` 记 resolve-activity 未跑）。

## §4 立刻回滚（预案第 4 条）

17:23:47 判「cell 起不来」→ `40-unusable.txt` 登记 → 立即回滚：install 原件 → sha 双侧 `82165e0e…` 一致（`rollback-on-fail-deploy.txt`）→ `droidloomctl status` 恢复 `Android is ready` → `resolve-activity` 可解析（`rollback-on-fail-resolve-activity.txt`）。回锁窗内完成，收尾 `device-lock.sh --status` = **free**（17:33 复核）。

## §5 阴性对照（回滚后复跑，判据仍有牙）

`negative-control-launch.txt` / `negative-control-hkr.txt` / `negative-control-libbinder-sha.txt`（17:31:10，锁窗 `lock-window-negctl.txt`）：
`Root_Detection=1`、`ErrCode=20059`、`Kill Process` 计数 **2**、**存活 4.01 s**、t+70s pidof 空、在役 libbinder sha = `82165e0e…`（与原件同）。⇒ 回滚干净，判据未被本轮改动吞掉。

## §6 判读与下一步（如实登记）

1. **该面不可用「文件级等长替换」测**：两串在 droidloom 自身启动链上有功能角色（最可能是 `DROIDLOOM_CELL` 作为运行时标记被 supervisor/init 握手消费；SELinux 串同理），动它 ⇒ cell 不 ready，AppSealing 判据链不可达。**本轮对「AppSealing 是否扫 libbinder 内容」不给结论**。
2. 若要继续这一面，唯一可行路径是**上游侧改**：在 droidloom 源里把两串改成中性值并同步改所有消费点后重编镜像（超出本轮「不重编 cell 镜像」裁决，须父代理另立项）。
3. 属性面三键（上轮）+ 本轮 libbinder 内容面都走完后，AppSealing 20059 判据的候选面已按台账清空文本级可测项；下一个可测档 = `libinputflinger.so` 的 `android::DroidloomInput::*` 符号面 / `libclang_rt.hwasan` 串，同属「动了可能起不来」的高风险面，建议先做只读符号引用分析再决定。

## §7 锁窗与证据索引

- 锁窗 **2026-12-05 17:02:07 – 17:24:06 CST**（`lock-window.txt`，第一次可用的整笔跑；两次更早的启动因脚本 `local` 行 `set -u` 未绑定变量在 step1/step2 入口自退出、未触设备写，日志 = `run.log.aborted1/2`）；阴性对照补跑锁窗 17:31 附近（`lock-window-negctl.txt`）。收尾 `device-lock.sh --status` = free。
- `out/limbus-libbinder-20261205/`（≥6 件）：`lane-a-run.sh`、`lock-window.txt`、`00-pregate-resolve-activity.txt`、`10-device-backup.txt`、`11-maps-libbinder.txt`、`12-libbinder-strings.txt`、`baseline-{launch,hkr,libbinder-sha}.txt`、`neutral-deploy.txt`、`42-neutral-startup-journal.txt`、`40-unusable.txt`、`rollback-on-fail-deploy.txt`、`rollback-on-fail-resolve-activity.txt`、`negative-control-{launch,hkr,resolve-activity,libbinder-sha}.txt`、`80-final-state.txt`、`libbinder.so.orig`、`libbinder.so.neutral`、`run.log`。
- 未用补丁形式（直接等长字节替换 + install），故无 `patches-userland/` 产物。
