# D00 4/4

elden-20261231T020934Z · 55ffcb044b · 02:23–02:25 UTC。生产 vk212，未进 BL。[身份基线](window-baseline.tsv) SHA-256 `6a09966c77f79fb8c53095e0858dfc80c4d3e5204a7a1838ae7b7fd4b59dee79`。

- [前](round-1/pre.tsv) 75022ab5 → 普通重启 → [后](round-1/post.tsv) 9d9e7e8a。原 UTS、b、boot_b d7265948 / GRUB 06c23a40、根 /dev/sda17 均一致；failed 0，充电 99%、26.1°C。[命令](round-1/events.tsv) rc=0 restore=0，[熄屏](round-1/screen.txt) Off/4、租约空闲。
- [quick](round-1/quick.json) 8/0/2，windows 无 toplevel，ui-row 非 quick。[清点](round-1/baseline/functions.tsv) Adreno 830、Turnip、165 Hz、声卡，FastRPC 监听 1 拒绝 0 重启 0。[运行时](round-1/baseline/runtime.tsv) 双簇 SCMI、蓝牙上电。[出发前 dmesg](round-1/baseline/private.sha256) DSI PLL lock failed 4、vblank timeout 和提交 -110 均 0；不是重启后的日志。前检 hapticd 缺件、203 auto-restart 已 481 次，不是无故障。
