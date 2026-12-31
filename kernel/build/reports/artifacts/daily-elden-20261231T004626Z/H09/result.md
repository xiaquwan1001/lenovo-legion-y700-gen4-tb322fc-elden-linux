# H09 52/52

elden-20261231T004626Z · 仓库 77a59b0753 · vk216 · [内核、UTS 与成品摘要](../B01/identity.tsv) · 主机复核，无设备 boot_id。

[执行器增量](window.sh.diff.txt) 相对[原件](../../daily-elden-20261230T044140Z/H09/window.sh)，SHA-256 `a9e18b1ceb9e5cbc57a7cef2325519109badc22ecedcb51de78f6eacb0765041`。D01 首轮仅在目标缺失时部署；已存在则禁止覆盖，拒绝链接、临时残留、不足空间，仍逐件实读全量 SHA、vermagic 和 modules.dep。未降低门槛。GTK 探针主机 --build-only rc=0，AArch64 static。

[bwrap 桩增量](mock.py.txt.diff.txt) 与[52 项](mock.tsv)，真实设备调用 0。首试桩将 state 字典改成字符串，D01-ok 模拟 deploy rc=1；更名 presence 后新沙箱跑全量，复用正例对应 3/3、deploy=0，损坏及不安全目录分别 65/71、零临时启动。[原日志索引](private.sha256) 相对本批 device/out 下 H09。
