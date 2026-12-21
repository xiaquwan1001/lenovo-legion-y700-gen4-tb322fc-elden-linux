## #897 `build-boot.sh` 找不到 rootfs cpio 时**静默回退** 1 MB busybox initramfs（不含固件）⇒ 上机看到"无声卡/无传感器"，会误判成内核回归

**症状（2026-12-10 S1 抬 7.3.8 时）**

`fastboot boot` 新内核后：`phoc=1`、GPU 正常、`systemctl --failed`=0，但 **`/proc/asound/cards` = `--- no soundcards ---`**、
`sensor` 起不来，而**上一版同板内核（vk201）音频是好的** ⇒ 第一反应是"7.3.7/7.3.8 stable 回归"。

**真因在 boot.img 的打包参数，不在内核**

```
[initramfs] slim → out/initramfs-slim.cpio.gz  1067632 B
⚠️ 找不到 rootfs cpio，回退 busybox
```

- 内核在 **0.34 s** 就 `request_firmware("qcom/sm8750/adsp.mdt")`，此时根仍是 initramfs；
  slim ramdisk 里**没有 `/lib/firmware`** ⇒ `request_firmware failed: -2` ⇒ remoteproc 一直 offline
  ⇒ `q6apm`/音卡/传感器/相机整链不 probe（`sound: deferred probe pending: … error getting cpu dai name` 只是下游表象）。
- 换成 vk201 用的 `out/ramdisk-vk181-working.cpio.gz`（64 MB，含固件）重打同一内核：ADSP/CDSP = running、卡 = `sm8750 - Lenovo-Y700-Gen4`、`pw-play` rc=0。

**判据（上机前必看）**

- `grep -E '^ramdisk(=|_sha256)' out/boot-elden-vk<N>.manifest`：ramdisk 必须是自己认得的件（本机 = `ramdisk-vk181-working.cpio.gz`，sha `3282ae6c…`）；
- 看到日志里 `回退 busybox` 就当"这份镜像只能验引导/显示，**不能验固件相关面**"；
- 上机后先 `dmesg | grep -c 'request_firmware failed'`（必须 0）再看音卡/传感器，否则读数全是假阴性。

**指针**：`reports/lts-738-s1-20261210.md` §3.2。
