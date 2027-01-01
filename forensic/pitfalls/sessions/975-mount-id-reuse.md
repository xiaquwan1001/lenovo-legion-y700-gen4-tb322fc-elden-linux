# #975 卸载再挂同一 ext4 会复用 mountinfo 编号

[UFS2 客体第一组](../../reports/artifacts/h2-c1-early-mount-20270102/set1.txt#L84)和[第二组](../../reports/artifacts/h2-c1-early-mount-20270102/set2.txt#L84)都在切根前卸载再挂同盘。两次均看到挂载 ID 31 → 31、设备号和 inode 不变、文件内容正确；从新根打开文件也没跨挂载。**不能据此认为原先的直接挂载仍在。** 同一启动内，唯一挂载 ID 从 2147483680 变成 2147483681。

[取样](../../scripts/h2_early_mount.c)在同一个已打开的 fd 上分别请求两种 statx 掩码并核返回位；两者共用一个输出字段，不能合并成一次请求。[核对](../../scripts/h2_early_root.py)时用普通 ID 对 mountinfo，用唯一 ID 对本次切根前的直接挂载和切根后的根、文件 fd，另核 PID 1 挂载命名空间。缺项拒收，不能用一次 NO_XDEV 成功补齐。只在同一启动内比较，不能用编号跨启动认盘；[对照范围](../../reports/h2-c1-early-root-20270101.md#b15-只读-ext4-切根对照)不含真机。
