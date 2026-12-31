# 原生 Android 工具链与本机路径约定（指针）

> 2026-12-25 实查/转抄；工具本体都在仓内 `device/scripts/`（少量在 `uefi/{mu-silicium,grub-esp,slot-gpt-bcb}/scripts/`），
> EDL 工具链在仓外 `~/edl/`，Android SDK 平台工具在 `~/.local/opt/platform-tools/`。
> 本文件只给指针与约定，不复制工具；原脚本头注是权威用法。

## 0. 路径约定（写脚本/跑命令前先看）

1. **脚本相对项目根解析**：
   - `device/scripts/*` 内约定 `ROOT=$(cd "$(dirname "$0")/../.." && pwd)`（部分用 `cd "$(dirname "$0")/../.."`），默认产物 `/ 落点 = $ROOT/device/out/...`、备份 = `$ROOT/device/backup/...`。
   - `uefi/<小节>/scripts/*` 约定 `ROOT=$(cd "$(dirname "$0")/../../.." && pwd)`（`uefi/<小节>/scripts` 相对仓库根三层）。
2. **不入库目录**：`device/backup/*`、`device/out/*`、`device/logs/`、`device/runs/`、`device/wt/`、`kernel/cache/` 等按 `.gitignore` 排除（备份/镜像/构建产物不入 git；清单/报告/脚本才入库）。
3. **设备侧约定**：设备脚本只写 POSIX sh、整文件 `scp` 到 /tmp 再 `sh`；`slot-attr.py` 需连同 `partlun.py` 一起 scp 到设备 `/tmp`（`/tmp` 重启即清）。
   设备侧查进程 `ps -eo comm | grep -cx`（`pgrep -x` 在 busybox 语义有假阴性）；写字符组 + `grep -vw $$`。
4. **多设备/总线纪律**：fastboot/adb 永不猜设备（`-s SER` / `SER=`；`lib-fastboot.sh` 强制）；ssh 与 fastboot 不同时出现在一条命令链；外命令 `timeout -k`；fastboot 输出不进管道（避免 SIGPIPE）。
5. **本机设备入口**：当前判据 `device/scripts/device-ctl who`（平板恒在 Linux，`ssh 192.168.7.1`）；`adb` 非空 ≠ 在原生 Android（同总线其他手机也会枚举，写前先确认归属；`device/pitfalls/sessions/66-*`、`857-*`）。
6. **sha 取法**：主机侧文件身份优先 `device/scripts/odirect-sha.py --tsv`（O_DIRECT，绕页缓存；`uefi-a-slot-prepare.sh` 内部即此口径）；设备侧 `sha256sum /dev/disk/by-partlabel/<p>` 或 `dd` 读回。

## 1. super / LP / boot / AVB（镜像解析与自签）

| 工具（仓内路径） | 用途 |
|---|---|
| `Android/scripts/android-lpdump.py` | 只读解析原厂分段 super（`device/backup/official-rom-15.10.259/`、LP geometry/metadata 偏移、extents）；`--extract` 还原指定逻辑分区；`--verify` 校 checksum；`--probe` 判 fs。**offsets 按本机原厂包实测特殊布局，勿直接套通用 liblp 假设** |
| `Android/scripts/android-super.py` | 纯 Python liblp（无需 `lpunpack/lpdump`）：`list/size/extract/assemble --xml`；坐标系 `512 B` LP sector vs XML `4096 B` |
| `Android/scripts/android-super-scan.py` | 只读取证扫描：LP magic 的 checksum-valid 命中 + 段间空洞覆盖分析（防掺零拼错） |
| `device/scripts/tools/android-super-bin/{lpunpack,lpmake}` | 实际二进制；`simg2img/img2simg/append2simg` 是该目录下指向 `/usr/bin/` 的软链 |
| `Android/scripts/android-rom-segassemble.py` | 按 `rawprogram*.xml` 把分段 img（如 `metadata_1..8.img`）拼回整分区（空洞填 0） |
| [boot-img-cmdline.py](../../device/scripts/boot-img-cmdline.py) | boot v2/v3/v4 和 vendor_boot v3/v4；`--show/--dump/--verify`；只改参数窗口，窗外逐字节核对；[v2 分段参数只读](../../device/pitfalls/sessions/957-boot-v2-cmdline.md) |
| `device/scripts/mkbootimg.py` | 自研 boot v2 打包/解包/`--selftest`（取代丢失的 AOSP mkbootimg；注意 v3/v4 需配套工具） |
| `device/scripts/tools/avbtool.py` | AVB（`info_image` / `add_hash_footer` / `verify_image` 等；按报告实测不需 pycryptodome） |
| `Android/scripts/extract-avbpubkey.py` | 从 AVB 镜像提 public key blob（大端 header；自签链/公钥对账） |
| `device/scripts/sign-boot-b.sh`、`build-vbmeta-b.sh`、`build-locked-chain.sh` | b 槽自签（`bootslot-b/avb.key`）、vbmeta 构建、locked 链 testkey 重签（需原厂 key 时注意历史丢失说明） |
| `Android/scripts/android-ksu-avb-build.py`、`android-ksu-flash.sh` | KernelSU LKM 修补 `init_boot` + 自洽 `vbmeta_a`（纯主机）；刷机脚本含 GPT 护栏（现盘 18 项 vs canonical 可能 DRIFT，见 `route-plan-20261220-zuxos.md` §0.2） |

> `super` 写盘铁律：**逻辑分区必须按真实 LP extents 映射**（15 段 extents 等），不能按连续 LBA 写；写后要用真实 extents 挂载验证（2026-12-25 报告）。

## 2. 分区内容 / 精简 / 共存核对（主机侧，多为只读）

| 工具 | 用途 |
|---|---|
| `Android/scripts/android-img-inventory.py` | 用 `debugfs` 只读遍历 ext4 镜像，输出 TSV 清单（无需挂载/loop） |
| `Android/scripts/android-img-grepmap.py`、`android-img-lswalk.py` | 镜像内内容检索/路径遍历 |
| `Android/scripts/android-assets-extract-20261119.py`、`android-apk-pkgname.py` | 资产提取 / APK 包名解析 |
| `Android/scripts/android-launcher-db-check.py`、`android-launcher-db-trim.py` | launcher DB 检查/裁剪 |
| `Android/scripts/android-ext4-slim-test.py`、`android-min-build.sh`、`android-slim-v2-plan.sh` | 最小化线刷包：解包/debloat/mkfs/重建（`android-min-build.sh` 需 root mount/loop，stage 可重入） |
| `Android/scripts/android-linux-coexist-check.py` | Android/Linux 共存分区契约（纯主机读 LUN0 GPT 主表：`super`/`userdata`/`linux17` 区间、不重叠、无旧 `linux`/`elden-super`/`elden-data` 单分区） |

## 3. 槽 / GPT / ABL / fastboot 入口（设备侧）

| 工具 | 用途与要点 |
|---|---|
| `device/scripts/slot-attr.py` | 读/写 `boot_a/boot_b` GPT 属性 byte6（`retry/succ/unbootable/active`）；需带 `partlun.py` 部署到设备 `/tmp`；`--allow-wrong-lun`；**#695：`qbootctl` 看不见 retry/unbootable，a 槽起不来先查属性**（`device/pitfalls/sessions/327-*`）；#828 两处静默失效见 `828-*` |
| `device/scripts/slot-switch.sh` | A/B 槽一键往返（`status/a/b/a --reboot/b --reboot`）；fastboot 单条；回 Linux 用 `qbootctl -a/-n` 复核，明确未置位才单发 `-m` 后复读 |
| `device/scripts/lib-fastboot.sh` | fastboot/ssh 安全封装（`fbx`/`fbdevices`/`sshc`；`SER` 必填、`timeout -k`、输出不进管道、加载 `lib-hosttools.sh`） |
| `device/scripts/lib-soft-bootloader.sh` | Linux→bootloader 唯一软路径（`soft_to_bootloader [wait_s]`，默认 180 s；`systemctl reboot --reboot-argument=bootloader` 探测） |
| `device/scripts/lib-hosttools.sh` | 主机 fastboot/adb 落点解析（`PATH` → `~/.local/opt/platform-tools` → `/usr/lib/android-sdk/platform-tools`），导出 `FB_BIN/ADB_BIN` |
| `device/scripts/to-bootloader.sh`、`to-fastboot.sh`、`elden-to-bootloader.sh` | 其它入口（先查 `lib-soft-bootloader.sh` 是否已覆盖） |
| `Android/scripts/fix-ab-mark-successful.sh` | 回 Linux 后把 `boot_b` 置 successful |
| `Android/scripts/gpt-dump.sh`、`linux-gpt-dump.sh` | 4096 B 扇区 GPT dump（写前备份） |
| `device/scripts/linux-gpt-apply.sh` | 写 GPT 双表（`--gpt`/`--backup`/`--dry-run`/`--apply`；写前 CRC/互指/entries 一致、写后读回） |
| `Android/scripts/gpt-surgery-tb322fc.py`、`gpt-minimal-build.py`、`gpt-audit-tb322fc.py`、`gpt-preflight.py`、`elden-gpt-guard.py`、`make-stock-guarded-xml.py` | GPT 生成/审计/护栏（注意现盘 18 项与旧 canonical 差异，见 `route-plan-20261220-zuxos.md` §0.2） |
| `device/scripts/gpt-slot-flip-active.py`、`gpt-slot-swap-guids.py`、`recover-lun4-slotguid.sh` | `fastboot --set-active` 半完成态/`ValidateSlotGuids` 掉 fastboot 的修复工具（只改属性/搬 type GUID；写盘仍走 `linux-gpt-apply.sh`） |
| `Android/scripts/t2-stock-lun45.sh` | **STALE / 最高危**：原厂全量线刷 LUN4+LUN0（会吞 `linux17`，历史事故见 `device/reports/android-linux-destroyed-20261218.md`；再启用须先 `rawprogram-preflight.py`+全 LUN dump） |
| `device/scripts/flash-b.sh`、`flash-recovery.sh`、`hide-android-partitions.sh` | b 槽/`recovery_b`/隐藏 Android 分区等小入口 |
| `Android/scripts/android-linux-coexist-check.py` | 共存契约（同 §2） |
| `device/scripts/qemu-full-chain-smoke.sh` | QEMU 全链（AAVMF→GRUB→EFI-stub→内核→串口）烟测；UEFI/GRUB 线用，**判不了真外设/电源域，需上机** |

## 4. EDL 工具链（仓外 `~/edl/`，2026-12-25 实查）

| 项 | 实查/文档 |
|---|---|
| 根目录 | `~/edl/` → **现只有 `qdl/` 与 `survey/`**（`ls` 实查）；`device/docs/RESOURCES/README.md` 里提到的 `edl-ng/`、`bkerler-edl/`、`qdlrs/` 目录**已不在**，引用前先看盘 |
| qdl | `~/edl/qdl/build/qdl` 存在（linux-msm/qdl v2.9 源码构建；`~/.local/bin/qdl` 软链按文档）；用法 `qdl -s ufs write <lun>/<lba> <img>`、`qdl -s ufs read ...`、`qdl ... sha256 <lun>/<lba>+<sectors>`；`-R` = `--skip-reset` |
| EDL loader | `device/backup/fw/tb322fc-edl/xbl_s_devprg_ns.melf`（1 697 740 B）与 `~/下载/tb322fc/xbl_s_devprg_ns.melf` 为硬链接同 inode |
| 入口顺序 | `AGENTS.md`：能用 fastboot 就不进 EDL（`device/pitfalls/sessions/949-*`：fastboot 已通仍走 `qdl write` 且 `qdl reset` aborted 后设备不可枚举） |
| 会话生命周期 | **一条 qdl 命令结束 = 设备通常离开 9008**：除最后一条外每条加 `-R`，最后一条不带/或 `qdl reset`（`device/pitfalls/sessions/311-*` / #675；另 `t2-stock-lun45.sh` rc 被管道吞的历史事故） |
| 第二把尺子 | EDL 静默给错数据/静默不写/大块读失联 ⇒ 用 `qdl sha256` 设备端算摘要 + 分块读（`qdl -u/--out-chunk-size`）；bkerler `edl.py --lun` 用错不报错（`device/pitfalls/sessions/305-*` / #669） |
| 调用 EDL 的仓内脚本 | `Android/scripts/t2-stock-lun45.sh`（STALE）、`linux-gpt-apply.sh --apply`、`esp-apply.sh --apply`、`recover-lun4-slotguid.sh --apply`（写读回件落 `device/backup/.../edl-apply-readback-<时间>/`） |

> EDL 写盘前必须先 dump 将覆盖分区/GPT 双表并记回滚路径；写后读回校验（`AGENTS.md` 硬规则）。

## 5. UEFI / ESP / GRUB / BCB（Android 侧相关，原件在 `uefi/{mu-silicium,grub-esp,slot-gpt-bcb}/scripts/`）

| 工具（原件路径） | 用途 |
|---|---|
| `uefi/slot-gpt-bcb/scripts/uefi-a-slot-prepare.sh` | 备份并清空 `dtbo_a`（32 MiB 全 0），让 a 槽能跑自研件；**副作用：原生 Android 不能再从 a 槽启动**；支持 `--check`；备份落 `device/backup/dtbo_a-pre-uefi-<date>.img` + `ROLLBACK.txt` |
| `uefi/grub-esp/scripts/esp-install-grub.sh` | 把 standalone arm64 GRUB 装到 ESP `\EFI\BOOT\BOOTAA64.EFI`（默认 stage，`--activate` 切换、`--rollback` 回滚） |
| `uefi/grub-esp/scripts/esp-apply.sh` | 主机侧 ESP 目录 → FAT32 镜像 → 按 `--gpt` 找 `eldenesp` 写入并读回（默认 dry-run；`--build-only`；`--apply` 走 qdl） |
| `uefi/grub-esp/scripts/grubenv-set.sh` | 设备上直接改 1024 B `grubenv`（逐行跳过 `#`，不依赖 grub-editenv） |
| `uefi/grub-esp/scripts/grub-arm64-standalone.sh`、`grub-arm64-arming-build.sh`、`grub-bootfiles.sh` | 主机侧造 arm64 GRUB / 固定 default 两枚 EFI 切臂 / bootfiles |
| `uefi/mu-silicium/scripts/uefi-flashed-trial.sh` | 单发写 `boot_a` 等并观测的试飞入口 |
| `device/scripts/qemu-full-chain-smoke.sh` | 同上 QEMU 全链烟测 |

> Android 侧摘要指针见 `Android/reference/uefi-bslot/README.md`；原件统一在顶层 `uefi/`。

## 6. 相关报告与踩坑（读工具前先扫一眼）

- 报告：`device/reports/android-a-slot-r110-20261215.md`、`android-aslot-ea-r128-20261217.md`、`android-aslot-root-r121-20261217.md`、`android-aslot-rawdump-rootcause-20261218.md`、`android-boot-recovery-r127-20261217.md`、`android-gpt-audit-r111-20261215.md`、`android-clean-boot-route-20261219.md`、`android-linux-destroyed-20261218.md`、`route-plan-20261220-zuxos.md`；最新总结 `Android/android-aslot-redeploy-20261225.md`。
- 踩坑：`device/pitfalls/sessions/{327,600,828,857,949,305,311}-*`；`uefi/pitfalls/sessions/{76,191,939,304,...}-*`。
- 资源总表：`device/docs/RESOURCES/README.md` §2（工具落点/版本/丢失件）；`device/docs/DEVICE/README.md`；`device/docs/RUNBOOK-BRINGUP/README.md`。
