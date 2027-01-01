# Limbus 1.122.0：cell / ZUXOS 的 app seccomp 与包内配置证据（2026-12-30）

**2/2** 份 arm64 app 静态规则允许 `socket(16,3,0)`；**3/3** 件 APK 的两侧 SHA-256 一致。实际扫描其中 **2** 件、**275** 个 ZIP 成员；有 **21** 个 AppSealing 资产，但运行表的 **30** 个型号名命中 **0** 个。**20063 的环境差异仍未解。**

对应任务 `t-20261230-5defc2`，使用 [bee2c1 只读窗](../reports/device-readonly-apk-lib-20261230.md) 的宿主副本与记录。仅离线复核，未连接设备、未部署、未外发；流式读 ZIP，不落解包件。所有 SHA-256、成员偏移和计数见 [逐项输出](../evidence/limbus-appsealing-config-source-20261230/comparison.txt)。

## C3：规则不同，但目标调用判决相同

| app 静态项 | cell（Android 17） | ZUXOS（Android 16） |
|---|---|---|
| libandroid_runtime.so 字节 / SHA-256 前缀 | 3,049,352 / `d1813f94` | 3,105,472 / `0bc74694` |
| ELF Build ID | `c03dc1794674efb0b54099259ed8bfa4` | `b25137d69d7e80c7fe11613692828f23`（ROM） |
| arm64_app_filter 条数 / 字节 / SHA-256 前缀 | 67 / 536 / `53a39888` | 69 / 552 / `f6445c63` |
| arm_app_filter（32 位兼容） | 147 / 1,176 / `8a88fe37` | 145 / 1,160 / `4b4cbec1` |
| arm64 参数加载指令 / nr=198 判决 | 0 / ALLOW | 0 / ALLOW |
| arm64 在 [0,2047] 内放行数 | 227 | 220 |

- [ZUXOS 实机两库](../evidence/device-readonly-apk-lib-20261230/raw/zuxos-lib-info.txt) 的哈希均与 [ROM 抽取记录](../evidence/zuxos-app-seccomp-host-20261230/artifact-hashes.txt) 一致；两系统的 libc 不同，app 规则来自 libandroid_runtime.so，不是 libc。cell 用实取 ELF；ZUXOS 核对 [ROM arm64 数组](../evidence/zuxos-app-seccomp-host-20261230/arm64-app-filter.hex) 的长度和哈希后重算。ZUXOS 的 32 位数据仅引用 [原解码输出](../evidence/zuxos-app-seccomp-host-20261230/analyze-output.txt)，没有用 cell 数据替代。
- 按 [既有 bionic 模拟器](../evidence/zuxos-app-seccomp-host-20261230/analyze-libandroid-runtime-seccomp.py) 求值，arm64 的放行集合仅 cell 多 437、439、452、463、464、465、466，反向差集为空。目标 `nr=198 (AF_NETLINK, SOCK_RAW, 0)` 两边都是 `SECCOMP_RET_ALLOW`。因此**随系统库提供的默认 app 过滤器拒绝该 socket** 不能解释两侧差异。
- 这不是运行期取样。`Seccomp:2 / Seccomp_filters:1` 只说明模式与数量，不证明实际 BPF 内容，也不能据此推断应用确实调用了 socket、系统调用成功或 SELinux 运行策略与磁盘文件相同。

## C1a：包内资产不等于运行配置

[三件 APK 对照](../evidence/cell-readonly-compare-20261230/raw/apk-compare.tsv) 的每条哈希均回查两侧采集日志。对宿主的 base.apk、split_config.arm64_v8a.apk 重算大小及 SHA-256，展开 ZIP 存储/Deflate 层并逐成员读至 EOF（含 CRC 校验）：249 + 26 个成员，合计 342,793,821 B。**split_UnityDataAssetPack.apk 仅对照两侧哈希，未扫描内容**。

1. base.apk 内 `assets/AppSealing/` 有 21 件共 563,638 B；另有 `assets/sealed1.dex`、`assets/sealed2.dex`。例：`aslc`、`di`、`si` 的 ZIP 本地头偏移分别为 263904、270762、366928，解压后分别 6,700、87,936、207,725 B。21 件中 9 件的字节经验熵超过 7.9 bit/B。**高熵和文件名都不足以判为加密或确认用途**。历史文件路径观测没出现成员名，与 APK 包含这些资产不矛盾。
2. arm64 split 内 `lib/arm64-v8a/libcovault-appsec.so` 解压后 1,774,064 B、SHA-256 `ddc0a18a…`，逐字节等于此前的分析件。全文件扫描包含 .rodata、.data.rel.ro、.data。`Emulator_Detection`、`Root_Detection`、`Emulator_ProductName`、`HoudiniSystem` 仅在该库命中，字面量位于 .rodata；`ENV_CPU_ABI` 也见于 classes.dex。**键名不提供配置值或表来源**。
3. 从 [cell 既有记录](../evidence/cell-uprobe-gates-20261230/device-results/capture/trace-raw.txt) 解析 139 行 / 30 个唯一型号。逐成员查 ASCII 与 UTF-16LE 子串（忽略 ASCII 大小写，跨读取块）：型号 0/30，`ALL_DEVICE`、`.sPK` 也均为 0。另按原顺序匹配 139 对小端 u32 字段 v8/v12（相邻、行距 20 B，其他字节不约束），0 个完整匹配。此检验不覆盖重排、变长编码、成员间分片、嵌套压缩或运行期生成。

**判断**：不同 APK 字节导致的静态配置差异与三件哈希证据不符。但未定位哪一项提供有效配置或该表，也没有证据区分包内非明文数据、运行时选择与服务端下发。不能把同包等同于同配置；C1a 的运行值差异、C2 和 ZUXOS 表同一性均**未证实**。若有发行方提供的同版本配置清单或诊断导出，可直接比对两侧生效的配置版本与表摘要。现有证据不足以把问题归因于某个包成员或系统调用。

## 复跑

仓根、Python 3.11+ 与 readelf，保留本地采集件。脚本先执行 [原窗口离线验收](../evidence/device-readonly-apk-lib-20261230/scripts/verify-host.py)，再做上述比较。预期退出 0、diff 无输出。

```bash
set -o pipefail
d=integrity/evidence/limbus-appsealing-config-source-20261230
python3 "$d/compare.py" | diff -u "$d/comparison.txt" -
```
