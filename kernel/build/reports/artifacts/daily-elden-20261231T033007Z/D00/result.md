# D00 4/4

elden-20261231T033007Z · 仓库 675ccff018（候选 vk217 构建提交 55ffcb044b）· 03:35–03:37 UTC。生产 vk189，未进 BL。[身份基线](window-baseline.tsv) SHA-256 `196dc42521e96364204d3228d536bc5988ea312959fb716e07b76e6c6e916fdd`。

- [前](round-1/pre.tsv) b7f0c425 → 普通重启 → [后](round-1/post.tsv) 8614a51b。原 UTS、b、boot_b d7265948 / GRUB 06c23a40、根 /dev/sda17 均一致；failed 0，充电 97%、32.3→32.5°C。[命令](round-1/events.tsv) rc=0 restore=0，[熄屏](round-1/screen.txt) Off/4、租约空闲。
- [quick](round-1/quick.json) 8/0/2（windows、ui-row SKIP），topbar-color、a11y、audio、lock-state、screenshot 全 PASS。[清点](round-1/baseline/functions.tsv) Adreno 830、Turnip、165 Hz、声卡，FastRPC 监听 1 拒绝 0 重启 0。[运行时](round-1/baseline/runtime.tsv) 双簇 SCMI、蓝牙上电。[出发前 dmesg](round-1/baseline/private.sha256) 无 vblank timeout、DSI PLL 或提交 -110 故障词；前检 hapticd 缺件、203 auto-restart 仍为原态，不是无故障。
