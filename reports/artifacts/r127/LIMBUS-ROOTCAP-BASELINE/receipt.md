# LIMBUS-ROOTCAP-BASELINE — r127 lane E receipt

## 1. 结论一行

主机自检全绿（r109 套件 6/6 脚本 89/89 PASS、r121 设备包 4/4、runblocks 5/5、新 U3/U4/U5 分类器 22/22 含坏值必红）；stock 259 真值补齐（default.prop / build.prop×2 / recovery.fstab / libc sha+7 偏移 / libbinder sha / init.rc）；U3/U4/U5 判读矩阵与 G0+R0–R8 总表落盘；本 lane 零设备，运行期采样仍待 root 目标上线。

## 2. 产物绝对路径

- 报告：`/home/xuqianhui/y700-elden/reports/limbus-rootcap-baseline-r127-20261217.md`
- 回执：`/home/xuqianhui/y700-elden/reports/artifacts/r127/LIMBUS-ROOTCAP-BASELINE/receipt.md`
- U3/U4/U5 判读表：`/home/xuqianhui/y700-elden/out/limbus-rootcap-r127-20261217/u345-baseline-matrix.tsv`
- G0+R0–R8 总表：`/home/xuqianhui/y700-elden/out/limbus-rootcap-r127-20261217/rootcap-run-master.tsv`
- stock 真值表：`/home/xuqianhui/y700-elden/out/limbus-rootcap-r127-20261217/stock-259-baseline-facts.tsv`
- 采样命令块（未执行）：`/home/xuqianhui/y700-elden/out/limbus-rootcap-r127-20261217/u345-sample-blocks.sh`
- libc 偏移/spec（独立重算）：`/home/xuqianhui/y700-elden/out/limbus-rootcap-r127-20261217/stock-259-libc-offsets.tsv`、`/home/xuqianhui/y700-elden/out/limbus-rootcap-r127-20261217/probes-stock-r127.spec`
- build.prop 副件：`/home/xuqianhui/y700-elden/out/limbus-rootcap-r127-20261217/stock-dumps/{system-build.prop,vendor-build.prop}`
- 新主机包：`/home/xuqianhui/y700-elden/patches-userland/limbus-rootcap-r127-20261217/{host-u345-classify.py,README.md,SHA256SUMS}`
- 原始日志：`/home/xuqianhui/y700-elden/out/limbus-rootcap-r127-20261217/logs/`（副本 `/home/xuqianhui/y700-elden/reports/artifacts/r127/LIMBUS-ROOTCAP-BASELINE/logs/`）

## 3. 关键数字 + 复现命令

| 项 | 数字 | 复现命令 |
|---|---|---|
| r109 套件自测 | 6/6 脚本，**89/89 PASS**（19+17+18+16+12+7），0 FAIL | `sh scripts/limbus-rootcap/run-selftests.sh out/limbus-rootcap-r127-20261217/logs` |
| r121 设备脚本自测 | **14/14 + 21/21 = 35/35 PASS** | `sh patches-userland/limbus-rootcap-r121-20261217/device-preflight.sh --self-test`；`…/device-window-sampler.sh --self-test` |
| 包校验 | r109 **20/20**、r121 **4/4**、r127 新包 **2/2** OK | `( cd <pkg> && sha256sum -c SHA256SUMS )` |
| r121 runblocks / 新采样块 | **5/5** + 1/1 `bash -n` OK | `for f in out/limbus-rootcap-r121-20261217/runblocks/*.sh; do bash -n "$f"; done` |
| 新分类器自测 | **22/22 PASS**（11 项坏值必红） | `python3 patches-userland/limbus-rootcap-r127-20261217/host-u345-classify.py --self-test` |
| stock libc | sha `62aaee6b74567fcb6c9e604bc3ef5f8b287f15b91fde33a3cbd8a1060a47c970`，1 226 152 B；7 偏移与 r121 一致 | `sh out/limbus-rootcap-r121-20261217/fetch-stock-libc-offsets.sh --workdir /tmp/limbus-r127-stock --out-tsv …/stock-259-libc-offsets.tsv --out-spec …/probes-stock-r127.spec` |
| stock libbinder | sha `3b2fb3da9932ad0c30550a9cb747be99ce25692fde5d7aae475e6a2f49f7e696`，772 424 B；品牌串 `DROIDLOOM_CELL/droidloom/u:r:droidloom_unconfined/kernelsu/magisk = 0` | 官方 ROM `system_a.img` → `debugfs -R "dump /system/lib64/libbinder.so …"` |
| stock default.prop / recovery.fstab | sha `62208f81…f010c`（31 408 B）/ `f3372489…4bec6`（4 150 B）；system build.prop sha `94990531…ecda0`（display.id 含 `ZUXOS_1.5.10.259`） | `grep … backup/android-aslot-root-r121-20261217/post-a-recovery/pull{,_2}/…`、`out/…/stock-dumps/` |

## 4. 未决 + 待裁

- **未决（上机才可判）**：U3 `/proc/self/environ`、U5 `mountstats` 内容、U4 root 目标 `/proc/modules`+`kallsyms`+`/sys/module` 均未采（root Android 目标未上线；r121 a 槽落 recovery 无 shell）；运行期 `getprop` 真值未采。采样命令与判据见 `u345-baseline-matrix.tsv` + `u345-sample-blocks.sh`。
- **待裁（父/用户）**：① R5a–R5f 单变量注入（设备写）；② R6 droidloom 环境修；③ R8 a 槽 KSU 刷写 / R7 纯 stock 对照（含 H57/E2 物理 wipe data）；④ SELinux 挡 tracefs 写或 `/proc/<pid>/mem` 读的处置（KSU sepolicy vs `setenforce 0` vs 弃面，遇阻即停）；⑤ KSU Manager 授权 shell / 首启点屏（人在屏上）；⑥ R2 若未装 limbus 是否 `INSTALL_APK=1`；⑦ SSOT 更新（T57/INDEX）交父会话。
- **边界自证**：本 lane 零设备动作（未 ssh/adb/fastboot/qdl/device-lock/launch/重启）；未写 `scripts/limbus-rootcap/**`、`TASKS/**`、`INDEX.md`、`PITFALLS/**`、`versions/**`、`AGENTS.md`；未 git commit/push。
