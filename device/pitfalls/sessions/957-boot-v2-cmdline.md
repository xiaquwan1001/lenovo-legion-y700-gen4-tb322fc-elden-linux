# #957 boot v2 只改参数不能只比较载荷：重打包可能改 OS 版本、丢尾部

## 复现（2027-01-01）

在 `b27dab3f64` 上用[仓内打包器](../../scripts/mkbootimg.py)生成 v2：4096 B 页、kernel/ramdisk/DTB 各 5000/9000/3000 B、无 second 和 recovery、OS 字段 0x1e000198，末尾追加四字节 TAIL。将 quiet 追加 test，原工具退出 0，五段都报 SAME；但 28676 B 变成 28672 B，偏移 44 从 0x98 变为 0x33。旧路径用打包器的默认版本 0x1e000133 重建了头，也没有复制尾部，拆包临时目录未清理。三个载荷摘要不能证明只改了参数。

## 判据

[参数工具](../../scripts/boot-img-cmdline.py)现在复制原件，只替换 v2 的 [64,576) 并补零；写后核对整个窗口、前后全部字节和长度，不再豁免 id。非空 extra_cmdline 不改，避免把两段参数拼错。按页依次读取 second、recovery_dtbo、dtb，拒绝偏移不符和截断。保留尾部不代表签名仍有效。

仓根运行 `python3 -B device/scripts/boot-img-cmdline.py --selftest`。v2 合成例另含 second、recovery_dtbo 和尾部；与 boot v3/v4、vendor_boot v3/v4 一起检验往返及追加；另拒绝硬链接覆盖、UTF-8 按字节超长、坏头和分段参数等。实件离线往返 8/8（vk213–218、原 H2-C1、UFS 变体）；原 H2-C1 重做 ignore-serial 和 nosplash 后与既有两件全文件相同。未上机。
