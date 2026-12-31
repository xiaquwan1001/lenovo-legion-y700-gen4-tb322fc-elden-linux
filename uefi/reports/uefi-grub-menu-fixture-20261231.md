# UEFI/GRUB 菜单夹具机检验收（t-20261226-890034，2026-12-31）

> 结论先行：**机检 PASS**（L2 QEMU/QMP 阳性+阴性臂 Q-1..Q-6 全绿；host 自检 35/0 + 32/32 + 44/44 + OCR/dry-run 全过）；**真机 HIL 未执行/未上机**（无 HIL_PRESS_CMD/HIL_CAPTURE_CMD 硬件；真机写面未获用户逐步批准，按 2026-12-27「转机检」口径仅作抽检标签，不参与 PASS 判定）。本轮**设备写操作=0**（未写分区/GPT/槽/BCB、未重启）；仅做设备只读基线读回。L2 QEMU PASS **不得**写成真机 UEFI/双系统已验。

## 1. 证据目录

`uefi/reports/artifacts/uefi-grub-qemu-20261231T093901Z/`

- QEMU/QMP 全臂：`summary.txt`（`result=PASS`）、`serial.log`、`menu-00/01/02.png`、`diff-00-01.txt`、`diff-00-02.txt`、`diff-still.txt`、`qmp-transcript.jsonl`、`serial-assert.txt`；
  阴性臂子目录 `negative-wrong-entry/`、`negative-timeout/`、`negative-reboot/`。
- 机检汇总：`fixture-summary.txt`。
- 主机自检：`host-checks/{selftest-uefi-scripts,hil-ocr-selftest,hil-dry-run,fixture-run-selftest,assert-lib-selftest}.txt`。
- 设备只读基线：`baseline-readback.txt`（`hil-device-readback.sh`，经 `device-ctl put/ssh`，只读）。

## 2. L2 QEMU/QMP 机检（本轮新跑，不复用旧产物）

命令（显式喂入现盘内核 63 MiB Image；旧默认 `device/out/vk188-bootfiles/Image` 已不在盘上）：

```sh
bash device/scripts/qemu-full-chain-smoke.sh --menu-qmp \
  --artifacts uefi/reports/artifacts/uefi-grub-qemu-20261231T093901Z \
  device/out/gtk4-row-vk218-20261231T061644Z/Image device/out/initramfs-slim.cpio.gz
```

| 判据 | 结果 | 读数 |
|---|---|---|
| Q-1 菜单就绪（screendump 非黑占比+两帧稳定） | PASS | ratio=0.0579 size=7662 dim=800x600 |
| Q-2 高亮移动（down/up 像素差） | PASS | AE(00,01)=24778，AE(00,02)=1004（limit=6194），still=0 |
| Q-3 正臂选 Linux 项 | PASS | J1–J4 全绿；`Kernel command line` 含 `elden_bootmenu=grub` + `elden_grub_token=20261225`×1 |
| Q-4 阴性：错项 | PASS | cmdline token=`WRONG_ENTRY_20261226`×1 且不含 `20261225` |
| Q-5 阴性：不按键超时选默认项 | PASS | J1 + cmdline token=`20261225`×1 + `elden_bootmenu=grub` |
| Q-6 阴性：reboot 项无 Linux | PASS | 串口无 `Linux version` 且无任何 GRUB 令牌 |
| 残留 qemu 进程 | 0 | `qemu_system_aarch64_residual_procs=0`；screen_teardown=N/A（L2 无 Linux 面板） |

Image sha256=`411782781119f20d2753f16a63f4f7022c63ec40896ee47133bf6df0b729eddf`（与设备 `/boot/Image` 现读回一致），
initrd sha256=`48d950591f75855ee8e735ee6d74811759a6024b1409143660132893466910c8`。

## 3. 主机侧夹具/脚本自检（零设备写）

| 检查 | 结果 |
|---|---|
| `uefi/grub-esp/scripts/selftest-uefi-scripts.sh`（ESP=vendor_boot_b/LUN4、拒绝 `/dev/sda18`/`pstoreblk`、dry-run 不触设备、`LABEL=linux` 等） | 35 PASS / 0 FAIL |
| `uefi/grub-esp/scripts/hil-grub-menu.sh --selftest-ocr`（合成菜单图 + tesseract 命中 `Elden\|GRUB\|Linux`） | PASS |
| `uefi/grub-esp/scripts/hil-grub-menu.sh --dry-run` | rc=0，零 ssh/adb/fastboot/device-ctl 调用 |
| `device/scripts/fixture-run.sh --selftest` | 32/32 PASS |
| `device/fixtures/asserts/assert_lib.py --selftest` | 44/44 PASS |

## 4. 设备只读基线读回（未写设备，恢复读回=基线即现状）

设备现态（`device-ctl who`）：在线（Linux），内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，active 槽 `_b`。

| 字段 | 本轮读回 | 备注（对 SURVEY §5.2 基线） |
|---|---|---|
| active 槽 | `_b`（`Current slot: _b`；a Active=0，b Active=1 Successful=1 Bootable=1） | 与 SURVEY 12-25 的 `_a` 已变；现盘为 Linux b 槽 |
| `misc` 头 4K sha | `8ac9baa0ce2f52dda6debef8f8ffb4fcd8e85d44bf05882dbcb552dd06b46881`（头 32B `626f6f746f6e63652d626f6f746c6f61646572…`=`bootonce-bootloader` 前缀） | 非清态 `ad7facb2…`；未写/未清 BCB，本轮不触发恢复 |
| `boot_b` | `d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41`（首4B `ANDR`） | 与 SURVEY 基线一致 |
| `dtbo_a` | `45f517902d2271abe9c8bf6cab2cfa43a3126d89684fc7f956b823f03e0929a7`（首4B `d7b7ab1e`） | 与 SURVEY 一致 |
| `dtbo_b` | `dee38066ce2716c528274494dfb9cae27d9386c62b8d9abadd3eb951a7beb8a6`（首4B `00000000`） | 与 SURVEY 一致（非合法 Android DTBO；active=b 槽闸允许 `fb-boot`） |
| `recovery_b`（前 16405×4096 B） | `38202e129af58cc9d20881115de192d5f988e05e08ed50a39992a761940c4fcc` | 已是 p69 件（SURVEY 备份基线 `dfaf3dde…` TWRP） |
| `vendor_boot_b` | `af97b799153fc5207cee83f579d03267855d6273bf0de347991656a51ffc46bd`，`LABEL=ELDENESP` FAT, 4K 扇区，100663296 B | 已是 ESP 件（SURVEY 备份基线 `9202b2f4…` 空 ESP） |
| `vbmeta_b` | `906e69221701805c3d84890f80b9df59d3d13767331d87f7fe8cccdbde09678c` | 与 SURVEY 一致 |
| GPT 双表 LUN0（`/dev/sda`） | primary `d903f4bb…01fc6`，backup `bd68a833…46766` | 本轮只读 |
| GPT 双表 LUN4（`/dev/sde`） | primary `55fc1d57…e2ac6`，backup `6011acce…4d014` | 本轮只读 |
| `/boot`（`linux17`，`LABEL=linux`，root `/dev/sda17` ext4） | Image 65364480 B sha `41178278…9eddf`；initrd.img 64595425 B sha `3282ae6c…0706e`；elden.dtb 153467 B sha `0a4452ac…ff53d`；grub/grub.cfg 1126 B sha `06c23a40…3ab`（`--label linux`×2，`linux17` 0 次，token `20261225` 0 次） | 已部署现盘件；非初始空 |
| `/sys/firmware/efi` | 不存在 | 与常规 ABL 直启一致 |
| 屏态 | `drm_dpms=Off` `bl_power=4` `actual_brightness=1024` | 收尾终态 Off |
| dmesg | `broken padding`=0，`no cpio magic`=0 | 与 SURVEY 判据一致 |

## 5. 未执行 / 边界

- **HIL 未执行/未上机**：`HIL_PRESS_CMD`/`HIL_CAPTURE_CMD`（继电器/舵机/Pico HID + USB 摄像头 OCR）硬件未到货/未验证；
  `hil-grub-menu.sh --device-window --yes` 会以 rc=4 BLOCKED 拒绝，未碰设备、未写 BCB、未重启。
- **真机写面 0 次**：`vendor_boot_b`/`recovery_b`/`/boot`/BCB 的写盘形态部署与逐步用户批准窗口未发生；本报告不构成「双系统菜单写盘形态已上机」。
- 现盘已由历史 p71 报告确认菜单/启动真机 PASS（`uefi-dual-boot-survey-20261225.md`），但该证据不替本轮 `recovery_b`+BCB 写盘形态与 HIL 看屏/按键抽检。
- `qemu-full-chain-smoke.sh` 默认 IMAGE（旧 vk188）已不在 `device/out/`，本轮显式传入 vk218 形状 Image；后续复跑需显式传参或更新默认。
