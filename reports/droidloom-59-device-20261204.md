# droidloom 59 上机：两次 apply 均未 ready（官方-only 也一样）⇒ 本机「追最新」卡在就绪判据而非 59 本身（2026-12-04）

> 设备面 = L0 串行。结论先说：**59 与 58 同命运——supervisor 起、Android 组件实际连上了，但 `droidloomctl status` 在窗口内从不报 ready，脚本按设计自动回滚**；
> 且**官方-only 59**（`host-bins` 换成 59 官方三件）**同样失败** ⇒ 与我方 3 个 `local:` 提交无关。
> 设备现态：**已回滚到 55 且健康**（`release 55` / `Android is ready` / `adb 10.177.0.2:5555 device` / `systemctl --failed` 空）。

## 1. 做了两次 apply，唯一变量 = 宿主件

| 轮 | 宿主件 | 结果 | 回滚 |
|---|---|---|---|
| ① 12:21:5x | 我方 3 件（`out/droidloom-59/runtime-bins/`，`elden-rebase-59` = 上游 `7015879` + 3 `local:`） | 判据 1（ctl ready）、判据 2（adb）FAIL；判据 5（`release=59`）PASS ⇒ **失败自动回滚**（备份 `/root/droidloom-backup-58-20261204-121956`） | 自动，回滚后 cell 5 s ready |
| ② 12:22:4x | **59 官方三件**（`runtime/usr/bin/{droidloomd,droidloom-supervisor,droidloom-wayland}`，sha `c3766255…`/`8f07f979…`/`120d16c8…`） | 同上 FAIL ⇒ 自动回滚（备份 `/root/droidloom-backup-58-20261204-122243`） | 自动，回滚后 cell 5 s ready |

物料：`runtime-0.1.0-59-aarch64`（11 887 847 B，sha `2f167b44…003b`，与 GitHub release digest 逐字一致）+ `image-0.1.0-59-aarch64`（68 522 399 B，sha `0cfe91d2…c0b2`）；设备侧 `/tmp/droidloom-59/` 解包后 runtime 36 M / image 1.2 G（含 `vendor.raw.img`）。
判据脚本 = **新 `scripts/droidloom-59-upgrade.sh`**（自 58 副本派生：`RELEASE=59`、`PKG_DIR=/tmp/droidloom-59`、日志前缀；**判据 8 按 59 上游形态改写**——59 的 helper 不再硬编码 `/usr/sbin/runuser`，改为「含 `runuser` 词元 + 搜索路径含 `/usr/sbin`」，两种形态都接受，`--selftest` 7/7 PASS）。

## 2. 关键读数：Android 其实起来了

设备侧 journal（原文存 `out/droidloom-59/device/journals-59-attempts.log`，150 行）：第①轮 apply 后 **~10 s 内**，`droidloom-wayland` 依次打印

```
12:22:29 Droidloom direct input: connected to InputFlinger, wire ABI 9
12:22:30 Droidloom clipboard: Android connected
12:22:30 Droidloom notifications: Android connected
12:22:30 Droidloom media: Android connected
```

即 InputFlinger / clipboard / notifications / media 四条宿主通道都已与 Android 侧握手；`droidloomd` 侧也有 `graphics: native Drm on /dev/dri/renderD128`。
而判据 1 的取值路径是 `droidloomctl status`（我们这边 `timeout 20` 轮询、连续 6 次非 ready 判失败），窗口内**从未**出现 ready 字样，判据 2 的 `adb devices` 同期也没出现 `device`。

⇒ 这可能不是「59 起不来」，而是**就绪判据与启动过程互相打结**：`droidloomctl status` 在 cell 启停进行中会打印 `Waiting for Droidloom to respond; another request may be in progress (up to 250 seconds)`（我们在 58 期实测过），轮询把这条当「非 ready」，6 次后判失败 ⇒ 回滚发生在 Android 真正 ready 之前。

## 3. 已排除 / 未排除

| 假设 | 判据 | 结论 |
|---|---|---|
| 我方 3 个 `local:` 提交导致起不来 | 官方-only 59 同样 FAIL（§1 ②） | **排除** |
| 59 的 runtime 坏了 | 该件 sha 与 release digest 一致；59 官方件在 55 base 上能起到「四通道连接」 | **排除**（至少不是二进制层面） |
| 缺 `vendor.raw.img` / image 代次 | 59 image 内只有 `vendor.raw.img`，与 58 同形态；58 期已确认 base 仍是 `0.1.0-49` | **未定**（base-49 与 58/59 runtime 的兼容性仍无对照组） |
| 就绪判据（`droidloomctl status` 轮询）在启停窗口内给出假阴性 | §2 的 journal 与 status 行为不一致 | **主要嫌疑**，但「轮询时 status 的具体输出」没留档 ⇒ 需下一轮把每次 poll 的原文写进日志 |

## 4. 下一步（一条最小实验，设备面一次）

1. 把 `wait_cell_ready` 的每次 poll **原文落日志**（`droidloomctl status` 的 stderr/stdout 头 3 行 + rc + 耗时），并**改用独立就绪信号**做主判据：
   `journalctl --user -u droidloom.service | grep -c 'Android is ready'` 或 `adb -s 10.177.0.2:5555 wait-for-device`（`timeout 120`），`ctl_ready` 降为辅助读数；
2. 用 ①（我方 3 件）与 ②（官方-only）各跑一次，判据集不变；任一 ready 即视为成功，随后补跑 `#74/#79` 复测协议；
3. 若独立信号也拿不到 ready ⇒ 转为「base 代次不匹配」方向：只换 runtime、保留 55 的 `vendor.raw.img`（`scripts/droidloom-58-vendor-only.sh` 已支持 `TAKE_VENDOR=keep`，59 只需改 `RELEASE`/`PKG_DIR`）。

> ⮡ 本节已实施（主机侧）：`scripts/droidloom-59-upgrade.sh` 判据改版 + selftest 反例 ⇒ 见 `reports/droidloom-59-ready-probe-20261204.md`（2026-12-04）。

## 5. 卫生

- 设备零 net-write 之外的写入全部在 `/tmp/droidloom-59`（约 1.2 G，重启即失）；`/root/droidloom-backup-58-*` 两份备份保留（回滚证据）。
- 下载教训：GitHub artifact 用 **rayburst/aria2 RPC** 走；本轮手拼 `aria2c` 出现「大小对但内容坏」的一次（sha 不符、zstd 解码错），最终用用户侧已下好的文件（sha 与 release digest 一致）解包；**校验一律以 release digest 为准**。
- 零外发。

## 6. 第三轮（就绪判据改版后重跑）+ 结论：59 卡在 boot phase，不是判据问题

改版脚本（`scripts/droidloom-59-upgrade.sh`，主信号 = `journalctl --user -u droidloom.service | grep 'Android is ready'`，`ctl_ready` 降为辅助、每次 poll 原文落 `logs/ready-probe-<UTC>.log`；`--selftest` **9/9**）后设备窗做了三次 apply：

| 轮 | 变量 | 结果（原始读数） |
|---|---|---|
| ③ 04:31Z | 我方 3 件 + 59 image | `poll ctl … Android boot phase: waiting for Android to complete boot (Android runtime: running; boot animation: not reported)`；`poll primary journal: not yet`；判据 1/2 FAIL ⇒ 自动回滚 |
| ④ 04:34Z | 官方-only 3 件 | 同③ |
| ⑤ 04:35Z | **`KEEP_IMAGES=1`（保留设备 55 的 images，只换 59 runtime/宿主件/package.json）** | `Android boot phase: waiting for Android's property service to respond`；仍 FAIL ⇒ 自动回滚 |

**⇒ 排除「就绪判据假阴性」这个假设**（journal 主信号与 adb 备用都红），也排除「59 image 的 vendor 坏」：
59 的 **Android runtime 在本机起得来但 boot 不完成**（property service 无响应 / boot 未完成），即使沿用 55 的 images 也一样。
结合上游事实（`droidloom-base` 至今只有 `0.1.0-49`，58/59 的 base 需求无对应发布）⇒ **本机追 59 的上游阻塞点 = base 代次**，不是我们的补丁、不是判据、不是 vendor。

证据：`out/droidloom-59/device/ready-probe-59-all.log`（42 行，含 4 条 boot-phase 原文）、`out/droidloom-59/device/journals-59-attempts.log`。设备每次均自动回滚，现态 = **55 健康**（`release 55` / `Android is ready` / `adb 10.177.0.2:5555 device`）。

## 7. 处置建议

1. **本机继续停在 55**（功能可用），不再重复 59 上机；等上游发 `base > 0.1.0-49` 再试（一条 issue/评论素材已具备：58/59 在 base-49 上 `Android boot phase` 停在 property service，`--check`/日志/三种变量矩阵都可复现）。
2. `scripts/droidloom-59-upgrade.sh` 与改版后的就绪判据保留在仓（`KEEP_IMAGES=1` 可做单变量），下次上游出新 base 时直接用。
3. 若要向上游报，落点建议 droidloom `#74`（作者已要求 57 复测与 `WAYLAND_DEBUG` 抓包）或新开 issue；**外发前按 §7 批准**。
