# dwc3 v18 host role 实测准备（2026-12-18）

- 原因：Thinh 2026-12-18 回信（MID `<ayR69kwk7o5kTlHi@vbox>`，存
  `out/mail-r-thinh-dwc3-v18-20261216/thinh-20261218.eml`）要求 v18 投递前
  “make sure it's tested in both host and device roles”。
- 现状：既有 run4 只有 device role（UDC configured/g1、High Speed gadget）。
  host role 样本 = 0；`patches/upstream/dwc3-v18-20261216/v18-0000-cover-letter.patch`
  中保留 `@@HOST_ROLE_TEST@@` 占位，实测后替换才可发送。

## 判据（两个 connector 各一次）

| 项 | 预期 |
|---|---|
| 插 USB 设备（OTG）后 `typec/portX/data_role` | 方括号在 `[host]` |
| `dmesg` | 出现 xhci 枚举 / `usb 1-1` 之类设备行；无 `usb-hs-mux` 报错/panic/oops |
| 换到另一个 connector 后 | 同一判据重复成立；`boot_id` 全程不变 |
| `gpio29` | 随 connector 翻转（长边常 low / 短边常 high，以 run4 记录为准） |

## 步骤（需用户物理插拔 + fastboot 窗口）

1. 用 v18 测试镜像 `out/dwc3-v18-20261216/boot-elden-v18-wip-b.img` 起机（同 run4），
   确认 `boot_id` 并记录基线。
2. 设备侧起 watcher：
   ```sh
   timeout -k 5 30 scp out/dwc3-v18-20261216/v18-host-watch.sh root@192.168.7.1:/tmp/
   timeout -k 5 20 ssh root@192.168.7.1 'nohup sh /tmp/v18-host-watch.sh /var/tmp/v18-host-watch >/dev/null 2>&1 &'
   ```
3. 用户把一个 USB 设备（U 盘/键盘，经 OTG 转接）依次插到长边、短边 connector，
   每次停留数秒；两侧都看到 `[host]` 与 xhci/usb 枚举行后拔下。
4. 回读归档：
   ```sh
   timeout -k 5 30 scp -r root@192.168.7.1:/var/tmp/v18-host-watch \
     out/dwc3-v18-20261216/device-watch-host/
   ```
5. 把实测结果填进 cover 的 `@@HOST_ROLE_TEST@@`，重跑
   `send-gate.sh check` → `request`；**未测前不发送**。
