# B01 7/7 · 原构建同树重新打包

[身份](identity.tsv) SHA-256 794c7d579c4c58783d3d1d0267d1b8d4aebdd87c445dd8424a82dc58268379d4。[清理](../../../../../../device/reports/repo-slim-audit-20261230.md)后重建传输包，独立 RUN elden-20261230T044140Z-hw；不是第二次内核构建，不重分号。与[原验收](../../daily-elden-20261230T044140Z/B01/result.md)仅 BUNDLE 路径及包摘要不同。H00–H08 仍为该次构建，引用原报告而不复制；逐条复算 13 份报告、24 枚补丁、HEAD 源树与 tag，候选和 NEG 同配置、仅差 v3 三文件。历史版本账问题未解。

从同次解包副本取 RD，SLIM 对原 cpio 执行 gzip -9nc；从原树取 Image、DT、NEG 和 Image.gz，用 mkbootimg.py 重打三个镜像，vk213/214/215 均与原 SHA 相同。assert-kernel-sane.sh rc=0，ABI 27/27。deploy-modules.sh --stage rc=0；全量 1522 个 ELF 与原树逐字一致，依序逐件 sha256sum 清单摘要 acf52d113a815148c6f056c79ed31ce2c4e6c67b36d96f3c76ae4420e3f26ddb。odirect-sha.py --tsv --require-odirect 核[新件](assets.tsv) 7/7，未上机。
