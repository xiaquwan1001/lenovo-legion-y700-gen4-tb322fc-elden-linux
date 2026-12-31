# B2-E · 注销 ancillary 实体时拆除入链（2026-12-31 UTC）

**24 种注销顺序中，基线模型有 19 种在至少一步留下悬空关系，增加反向查找后为 0 种。** 这是链表模型，不是内核运行结果。[单枚英文草稿](0001-media-mc-remove-incoming-ancillary-links.patch)只改 MC 核心 1 个文件，+14/−0。未上机、未部署；并发安全与实际释放后访问未证实。暂不投递。

## 来源和查重

- 按[复核报告第四节](../../../upstream/reports/vk216-downstream-review-20261231.md)和 [H06 第 39 行](../../../build/reports/artifacts/daily-elden-20261230T044140Z/H06/decisions.tsv#L39)拆件。`drivers/media/mc/mc-entity.c` 在目标 `f69035c81d74` 和日用父基线 `8e6c3adc3a61` 同为 blob `7938f785e2e3`。后者至 vk216 `69c52fc03802` 只增 9 行，和[日用件](../../patches/daily-elden-20261230T044140Z/H06/0002-media-ancillary.patch)的 stable patch-id 同为 `507d4014fd35e399f016d54ecc679ca0c2e8cc97`。草稿直接针对目标，**不叠加**日用件。
- 离线核对目标的 MC entity/device 实现及头文件、UAPI 标志、V4L2 async/device 路径，没看到等效反向清理。查本仓相机 drafts/reports/patches 与上游 reports/versions 的 `ancillary`、`mc-entity.c`，未见另一枚独立投递的证据。未查线上维护者树、lore 或 Patchwork，不能排除在途替代；引入提交和 Fixes 标签仍需核对。

## 为什么要从另一端找

以下行号均指目标版本。注册 API 的注销约定是自动移除全部关联链接，实体内存由驱动释放（`include/media/media-device.h:343–361`）。

1. `mc-entity.c:1649–1669` 只把 `link->list` 挂到 primary，`gobj1` 指向 ancillary 的 graph object；另由 `media_gobj_create()` 把 `graph_obj.list` 挂到 primary 的设备。没有 sink backlink。V4L2 的实际入口是 `v4l2-async.c:316–372`（lens/flash）；解绑可经 `v4l2-device.c:263–295` 走到 MC 注销。
2. `mc-device.c:575–601` 先清接口，再清实体链接，最后销毁 pads 和实体。primary 先走，原遍历就能拆掉它的出链；lens 先走，原遍历看不到该入链。只要 sensor 和 media node 仍在，`MEDIA_IOC_G_TOPOLOGY` 复制链接时就可能读到已注销实体的 ID（`mc-device.c:338–367`，须提供足够的链接输出缓冲区）；若驱动已释放它，读指针就不再有效。无需假设并发即可形成这个顺序。
3. 保持本地清理和计数归零不变，再安全遍历剩余设备链接。先用类型掩码精确匹配 ancillary，再比对 `gobj1`；按 `gobj0` 还原真正的 owner，不把 sink 冒充 owner。既不误删另一颗 flash，也不在首个匹配后退出。当前 helper 只在 data 分支使用 owner，日用件传 sink 并非此处已证实的故障。
4. `mc-entity.c:1078–1114,1194–1199`：data 分支才拆 reverse、减 pad 和对端计数；ancillary 创建不增这些计数，删除只摘 owner 节点、销毁图对象并释放一次，`topology_version` 因该链接增加一次（173–187）。因此本轮不会连带释放安全迭代器预存的下一项。interface 也可能指向同一实体，不能只看地址；其删除仍归接口路径。独立调用 `media_entity_remove_links()` 不代替接口注销。

## 边界与代价

- `media_entity_remove_links()` 和 `media_device_unregister_entity()` 在未注册时直接返回，正常调用持 `graph_mutex`；注册回滚和整机注销也在锁内（`mc-device.c:630–678,821–852`）。`G_TOPOLOGY` 同锁（430,463–468），锁不消除前一次注销留下的指针。导出的双下划线函数不自行加锁，实体销毁会置空 mdev；日用件直接解引用。草稿只在新增扫描前判空，保留原处理，前提仍是实体和本地链表有效。未发现上述正常路径传空，不声称复现了空指针故障。
- 限同一 mdev、有效端点、图修改串行化。创建 helper 不自行取图锁，async 的 `list_lock` 不能代替全图锁；未审计所有外部调用者。安全迭代只处理本轮删除，不保护并发修改。每次多扫剩余 E 个链接，整图卸载最坏 O(VE)，即便没有 ancillary 也有成本。投前须评估大图和并发建链；若不能接受，可比较专用入链索引，代价是新增存储和创建/销毁维护，不按 lens/flash 类型硬裁通用 API。
- [模型](check-orders.py)枚举两颗 sensor S/T、lens L、flash F，边为 S→L、S→F、T→L，另留独立边、接口和双向表示的 data。每步与“删去所有已注销端点的关联边”比较。基线仅 S 先于 L/F 且 T 先于 L 的 5 种顺序全程无残留。单独拆 L 链接时还检查同目标接口和所有 data 保留。共享是直接构造的 MC 场景，async 仅在首次注册分支建链，不能推成自动建两条。模型不执行 C、不模拟锁、内存或计数；计数结论来自源码。
- 下一步需要独立内核对照：每步核对两张链表、pad/实体计数、版本增量及拓扑导出的端点集合，再做反复解绑/重绑与大图时延检查。未编译，未跑 KUnit、KASAN、lockdep 或设备试验。无作者或签署行，未过 DCO 和发信门。

## 主机复跑

在项目根设置 `LINUX` 指向含目标提交的内核 Git 仓。只给临时副本建独立索引。1/1 试贴、实贴、`git diff --check` 和逆向试贴均返回 0，结果 blob `e0ae7f2ee7c47899a291cbf884c1336ae33e4153`；目标 checkpatch 0 errors / 0 warnings / 0 checks（26 行，跳过签署），[正文门](../../../upstream/scripts/msg-style-check.py) GREEN。最初独立文件的 `git diff --no-index --check` 无输出、返回 1，故以上述独立索引的检查为准。

~~~sh
set -eu
card=kernel/camera/drafts/mc-ancillary-b2-20261231
p="$PWD/$card/0001-media-mc-remove-incoming-ancillary-links.patch"
f=drivers/media/mc/mc-entity.c
t=$(mktemp -d)
trap 'rm -rf -- "$t"' EXIT
git -C "$LINUX" archive f69035c81d74 "$f" scripts/checkpatch.pl \
    scripts/type_macros.checkpatch scripts/spelling.txt \
    scripts/const_structs.checkpatch | tar -x -C "$t"
(
    cd "$t"
    git init -q --template=
    git add -- "$f"
    git apply --check "$p"
    git apply "$p"
    git diff --check
    git diff --stat
    git hash-object "$f"
    git apply --reverse --check "$p"
    perl scripts/checkpatch.pl --no-tree --strict --no-signoff "$p"
)
python3 kernel/upstream/scripts/msg-style-check.py "$p"
python3 "$card/check-orders.py"
~~~
