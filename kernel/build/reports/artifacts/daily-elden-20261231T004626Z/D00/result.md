# D00 4/4

elden-20261231T004626Z · 77a59b0753 · 00:56–00:58 UTC。生产 vk212 本轮独立测量；[身份基线](window-baseline.tsv) SHA-256 `22475e2024f1cea48fc58ac3a9f21c5a30b6014a4fd709dbfbfeea35e841536b`。未进 bootloader，未部署候选。

- [前检](round-1/pre.tsv) → 普通重启 → [读回](round-1/post.tsv)，b2f47fad → d6d4a515，原 UTS、b、boot_b d7265948 / GRUB 06c23a40、根 /dev/sda17 一致，failed=0，99%、27.1°C。 [命令](round-1/events.tsv) rc=0 restore=0；[熄屏](round-1/screen.txt) Off/4，租约空闲。
- [quick](round-1/quick.json) 8/0/2，windows 无前台窗口，ui-row 非 quick 项。[运行时](round-1/baseline/runtime.tsv) rc=0，双簇 SCMI、蓝牙上电。[清点](round-1/baseline/functions.tsv) Adreno 830 / Turnip 与声卡存在，FastRPC 权限拒绝及重启 0、监听 1。[本机原件摘要](round-1/baseline/private.sha256)；物理外设另测。
- failed 为空不代表服务齐备。进入本轮前独占只读确认 hapticd 原单元启用、二进制缺失、203/EXEC、自动重试计数 349 → 353，非新回退。本卡不改动生产，D01 将只在临时窗口补齐并记录撤销后的实际状态。
