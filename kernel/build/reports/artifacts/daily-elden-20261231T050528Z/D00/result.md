# D00 4/4

elden-20261231T050528Z · a5148e0bf9 · 05:24:31–05:26:24 UTC。生产 vk212，不进 BL。[基线](window-baseline.tsv) `98172a85264c07d03ca54ec30528da14ee84e2aeebf4b439b96930c43e55bb8f`。

- [前](round-1/pre.tsv) ada329a2 → 普通重启 → [后](round-1/post.tsv) 5997aa1b。原 UTS、b、boot_b d7265948、GRUB 06c23a40、/dev/sda17 一致，failed 0；充电 98→99%，26.5→27.1°C。[执行](round-1/events.tsv) rc=0 restore=0；[熄屏](round-1/screen.txt) Off/4，租约 free=1。
- [quick](round-1/quick.json) 8/0/2，windows 与非 quick 的 ui-row 跳过。[清点](round-1/baseline/functions.tsv) Adreno 830、Turnip、165 Hz、声卡，监听 1、拒绝和重启均 0；[双簇 SCMI 与蓝牙上电](round-1/baseline/runtime.tsv)。出发前 [dmesg 摘要](round-1/baseline/private.sha256) DSI PLL failed 4，vblank timeout 0；预检 hapticd 缺件、auto-restart 203，1044 次；不是无故障基线。
