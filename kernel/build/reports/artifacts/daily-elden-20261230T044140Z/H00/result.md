# H00 5/5

RUN `elden-20261230T044140Z` · 项目 HEAD `6e2c1cc155`（有既有改动；本批输入按摘要锁定）。仅主机冻结，不分配 vk。候选 UTS / boot SHA 未生成，boot_id 未上机。旧成品 SHA 见 [输入表](source.tsv) VK213、VK214。子代理流中断时两目录均空，父会话接办，以下为重新取证结果。

1. **源码**：[记录](controls.txt#L1-L23) 2026-12-30 04:44:20–23 UTC。主仓 `kernel/cache/src/mail-schedule-linux`（相对仓根），BASE `38d060ca77529cafec597c5858bb937b4a774b27`，父 `8e6c3adc3a617e5bc13163945af4cbece30ee0f3`。status 无输出，diff 仅 fs/pstore/ram.c、include/linux/initrd.h、init/initramfs.c；v3 反向检查 rc=0。日志中 git -C 的 patch 参数已去掉仓根前缀，复验须用补丁绝对路径。
2. **构建输入**：两份 initrd gzip -t 均 rc=0；生产 RD SHA-256 `3282ae6c0c4dbf2de55ad1be3b04f9a4ec1db9478ce2b8c6b1c5b38cf9b0706e`。配置、补丁与工具版本见 [source.tsv](source.tsv)。磁盘可用 167 GiB、内存可用 16 GiB、构建槽 26/26 空闲；build-slot 不在默认 PATH，须加 `$HOME/agent-utility/local-scripts/host-budget`，严格取槽。各用独占树，至多两棵同时编译。
3. **镜像对照**：[实测](controls.txt#L28-L44) vk213 rc=0、0 项；原 vk214 rc=1、9 项，各缺口原文见日志；两成品仅 kernel 不同。vk212 断链不能回滚；vk213 不是生产基线，需 D00 另取。
4. **重放**：从 0001–0012 实际 diff 路径和 replay.tsv 双向核集合。对每路径分别 git apply --check 正反向共 312 次，逐条退出码在 [owners.tsv](owners.tsv)。156/156 单一归属，119 正、7 反、30 review（H01 5 / H03 4 / H04 7 / H05 1 / H06 10 / H08 3），不等同于语义或编译通过。
5. **补充归属**：[additional.tsv](additional.tsv) 24 条，含 0013–0016、0017/18 语义、0019/19.1、PON、blk、no-map、ramoops、v3。跨表共 164 个唯一路径。0019 系列与早期绑定同路径时由原驱动卡处理绑定，H08 核对并独占板级；PSCI 新位置仍归 H05。无新候选，无设备操作或需恢复的更改；未部署。

| 本卡新增证据 | SHA-256 |
|---|---|
| [source.tsv](source.tsv) | 1b3ee7df9f581f390606aa951cf5ea61d72d267729f2a9c4f6ae40dca6079f6a |
| [owners.tsv](owners.tsv) | 9f2357346b731f8cc71df145becfc4d3fa9fffea420acb272c07fad49bb6e465 |
| [additional.tsv](additional.tsv) | 7a41d452c42e0d8f3d3ee3be2f9e7bb8c97183217949887c28228e34db120580 |
| [controls.txt](controls.txt)（本地 controls.log 同内容） | d70b9c15d2f1e6191b55866e9c40a80ac70cca9b522df48e3743f92f8ef1affd |
