# #977 页 0x83 的内容不一定标识逻辑单元

[虚拟 UFS 三臂](../../reports/artifacts/h2-c1-early-vpd-20270102/set1.jsonl#L1-L3)都有页 0x83，却只有取自虚拟盘名的厂商自定义项。读控制器序列显示串还各增加 2 条查询，结果同为字面量 `(null)`。[虚拟 USB 三臂](../../reports/artifacts/h2-c1-early-vpd-20270102/set2.jsonl#L5-L7)只换目标端口就能改变整页；另一次只换 LU 标识，页 0x80 的序列却没变。

[B17 离线核对](../../scripts/h2_early_root.py#L124)只认与缓存 wwid 一致、唯一且明确关联到 LU 的受支持 NAA，前后核父盘代次，再和独立预期比较。缺失或冲突就拒收，不改读控制器序列或主动探测。见[控制器轨迹和限制](../../reports/h2-c1-early-root-20270101.md#b17-缓存-vpd-与主动查询)及[回放](../../scripts/test-h2-early-vpd.py)。[B18 真机读数](../../reports/h2-c1-early-cache-device-20270102.md)：生产根仅有 LU EUI，合格 NAA 为 0，B17 不适用。
