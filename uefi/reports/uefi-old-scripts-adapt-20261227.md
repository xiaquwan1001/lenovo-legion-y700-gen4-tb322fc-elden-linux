# UEFI 旧脚本适配现盘 + 守卫 + dry-run 离线自检（2026-12-27）

任务：`t-20261226-bd63f1`（`uefi/README.md` 使用警告 + `uefi/reports/uefi-dual-boot-survey-20261225.md` §6 #9）。
范围：纯主机侧脚本改造，不触设备、不写分区/GPT/槽。

## 改动清单

| 脚本 | 改动 |
|---|---|
| `uefi/grub-esp/scripts/esp-install-grub.sh` | ESP 默认 `/dev/sda18` → `/dev/disk/by-partlabel/vendor_boot_b`；拒绝 `/dev/sda18`、`/dev/disk/by-partlabel/pstoreblk`（含解析到 `/dev/sda18` 的路径）；新增 `--dry-run`（不 scp/不 ssh/不写设备） |
| `uefi/grub-esp/scripts/esp-put-loader.sh` | `ESP_PART` 默认同改；同上守卫；`--dry-run` 提前退出（不再先 `ssh true`）；`--verify --dry-run` 也不触设备 |
| `uefi/grub-esp/scripts/esp-apply.sh` | 默认 `PART=vendor_boot_b`、`LUN=4`；拒绝 `--part eldenesp` / `pstoreblk`；默认镜像名 `vendor_boot_b.img`；修正 `--help` 截断行 |
| `uefi/grub-esp/scripts/grub-bootfiles.sh` | 生成 grub.cfg 的 `search --label linux17` → `linux`、`root=LABEL=linux17` → `root=LABEL=linux` |
| `uefi/grub-esp/scripts/grub-arm64-standalone.sh` | 嵌入前缀桩 cfg 的 `search --label` 改 `linux`；自校验 need 串改为完整 `search --no-floppy --label --set=root linux`（避免 `linux` 子串误命中旧 `linux17`） |
| `uefi/grub-esp/scripts/uefi-grubcfg-arming.sh` | 生成 cfg 全部 `search --label linux`、`root=LABEL=linux`、`elden_root=LABEL=linux` |
| `uefi/slot-gpt-bcb/scripts/uefi-a-slot-prepare.sh` | 默认不再直接写 dtbo_a：无 `--check` 且无 `--yes-wipe-dtbo-a` 时在任何加锁/设备访问前 rc=2 拒绝；缺 `SER` 也在触设备前 rc=2；`--check` 行为不变 |
| `uefi/grub-esp/scripts/selftest-uefi-scripts.sh` | 新增离线自检（不触设备，临时目录夹具） |
| `uefi/README.md` | 使用警告同步为已适配口径 |

## 离线自检证据

命令：`uefi/grub-esp/scripts/selftest-uefi-scripts.sh`

- 结果：**35 PASS / 0 FAIL**。
- 覆盖：
  - `esp-install-grub.sh` / `esp-put-loader.sh` 默认 ESP=`vendor_boot_b`、`--dry-run` rc=0，并用会写标记的 `ssh`/`scp` 桩确认 dry-run 零调用；
  - `/dev/sda18`、`/dev/disk/by-partlabel/pstoreblk` 均被拒绝；
  - `esp-apply.sh` 用合成 24576 B GPT 主表（`gpt4-primary.bin` 含 `vendor_boot_b`）验证默认 LUN4 + 分区名、dry-run 不写盘、`--part eldenesp`/`pstoreblk` rc=2；
  - `grub-bootfiles.sh` 用合成 Android boot v2 img 离线解包，生成 cfg 含 `search ... linux` / `root=LABEL=linux` 且无 `linux17`；
  - `grub-arm64-standalone.sh` 用临时 `WORK` 实际 `grub-mkstandalone` 打包 + 自校验通过（不覆盖共享缓存产物）；
  - `uefi-grubcfg-arming.sh` cfg 模板静态校验 `LABEL=linux`；
  - `uefi-a-slot-prepare.sh` 无 `--yes-wipe-dtbo-a` / 缺 `SER` 均 rc=2 且不触设备。

## 未做 / 边界

- 未上机、未运行任何真实 `--apply`/flash/EDL 写盘路径（本任务验收为纯主机侧）。
- 旧文档/archive 内仍有 `/dev/sda18`/`eldenesp`/`linux17` 历史示例，按历史证据保留；现役入口以 `uefi/README.md` 警告与本报告为准。
