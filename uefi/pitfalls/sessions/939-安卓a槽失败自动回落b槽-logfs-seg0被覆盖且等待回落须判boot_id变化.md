# #939 安卓 a 槽失败自动回落 b 时：`logfs` seg0 只剩 `_b` 记录（a 次被覆盖），且等待回落不能拿「ssh 可达」当判据

- **场景**：r110 lane A 在 U2 `HA2EXB0E` 做 a 槽启动尝试（E1/E3），reboot 后 ~60 s 自动回落 Linux `_b`。
- **坑 1（取证通道假空）**：回落 `_b` 后立刻读 `logfs` seg0 64 KiB，内容**只有 `_b` 那次启动**（`Booting from slot (_b)`/`Recovery:0`），a 槽尝试的 ABL 记录已被覆盖 ⇒ 按审计计划「回落当场采 seg0 判 `Recovery:1`」在本机自动回落形态下不可达（需在 a 槽失败到回落之间用别的通道，如串口/常驻监控）。
- **坑 2（等待判据假阳性）**：`reboot` 后一瞬间 ssh 仍可达（旧会话未断）⇒ 以「ssh 可达」判「已回落」会在 +0 s 误判，拿到的是旧 seg0。正确判据 = **`/proc/sys/kernel/random/boot_id` 变化**（`e1-attempt.sh` 首版因此拿错 seg0，`wait-fallback-capture.sh` 改判后补救）。
- **附**：`console=ttyGS0` 的 `boot_a` 件（E3）在 a 槽尝试期主机 USB **零枚举**（`/dev/ttyACM*` 消失 60 s），串口通道同样取不到 a 槽输出；`e3-attempt.sh` 重启后 `/tmp/slot-attr.py` 被清（/tmp 为 tmpfs）⇒ 写后工具需重新 `scp`。
- **证据**：`reports/android-a-slot-r110-20261215.md` §2–§3、`reports/artifacts/android-r110-20261215/`、`backup/android-a-slot-r110-20261215/`。
