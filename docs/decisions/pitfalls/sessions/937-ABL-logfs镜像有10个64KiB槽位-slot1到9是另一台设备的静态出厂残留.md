# #937 ABL logfs 镜像有 10 个 64 KiB 槽位：slot1..9 是另一台 12+256 机的静态出厂残留

- **场景**：解析设备 `abl-current-logfs.img`（8 388 608 B）时，若只看前半会误以为有多次历史启动记录。
- **事实**：logfs 镜像按 10 个 64 KiB 槽位组织，只有最新槽位反映本次启动器；slot1..9 是另一台 12+256 设备的静态出厂残留（4 个镜像 sha 相同），**不可误读为本机历史**。本次四样本（dead / E3 / clean / planned）的 reset 行也逐字相同（`PM: Reset by PSHOLD` + `Hard Reset` + `cold boot`），不能区分正常与意外复位。
- **判据/口径**：引用 ABL 镜像必标来源 boot_id / btime 与槽位；跨样本比对只用最新槽位；启动瞬间 USB/充电差异（`usb: ldr`+`ICL 0mA` vs `SDP_CHARGER`+`UFP`+`ICL 1000mA`）目前只作观察位，不作触发者判据。
- **账**：`reports/reboot-investigation-20261215-b.md` §ABL、`out/reboot-inv-20261215-b/`。
