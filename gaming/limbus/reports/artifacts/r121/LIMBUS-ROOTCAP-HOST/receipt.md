# 回执 — r121 lane C · LIMBUS-ROOTCAP-HOST（主机侧；零设备动作）

## 一、结论

- **PASS（主机侧全部目标达成）**：
  1. r109 套件重跑自测 **6/6 脚本、89/89 检查项 PASS（0 FAIL，含 NEG）**；r109 设备包 `SHA256SUMS` **20/20 OK**；r121 新设备包 **4/4 OK**。
  2. **stock 6.6.118 GKI bionic libc.so 符号偏移已实测拿到并脚本化**（不编数字）：从仓内官方 ROM 解包出 stock 259 `libc.so`，sha256 `62aaee6b…c970`、1 226 152 B，7 个 `__system_property_*` 偏移（`0x8cf20/0x8cf6c/0x8cf50/0x8cf34/0x8d01c/0x8d008/0x8cfc4`）；`fetch-stock-libc-offsets.sh` 可一键重生成，`probes-stock-r121.spec` 已离线 `--plan` 验。
  3. R1–R4 执行单 + 命令块 + 设备侧增量脚本已落盘并自测：`RUNBOOK.md`、`runblocks/r{0-deploy,1,2,3,4}.sh`（`bash -n` OK）、`device-preflight.sh`（14/14 PASS）、`device-window-sampler.sh`（21/21 PASS），含前置门/判据/阴性对照/清理/回滚/七条不做边界。
  4. r109 套件假设核对 12 条（成立 4 / 已修已解 5 / 需上机核 3）；判词：R0–R4 在 B 成功后可直跑，R5a–R5f / R6 / R7 / R8 与「SELinux 遇阻处置 / APK 安装 / KSU 授权点屏」需父/用户裁定或人动手。
  5. 零设备动作自证：未调用 `ssh`/`adb`/`fastboot`/`qdl`/`device-ctl`/`device-lock`；未 launch、未刷写；未改 `scripts/limbus-rootcap/**`、`patches-userland/limbus-rootcap-20261215/**`、`TASKS/**`、`versions/**`、`INDEX.md`；未 git commit/push。
- **未证实（待 B 成功后上机）**：a 槽 root 目标是否在线与系统态；`su` 是否被 KSU 自动授权；`/sys/kernel/tracing` 挂载与 SELinux 可写；SELinux 对 `/proc/<pid>/mem` 的 ptrace 授权；R1–R4 的任何真实设备读数；新设备脚本在 stock mksh/toybox 上的实跑（`r0-deploy.sh` 会先跑 4 个设备侧 selftest）。

## 二、产物路径

- 执行单（R1–R4：gate/命令清单/判据/阴性对照/清理/回滚/不做边界/需裁定项/假设核对）：`out/limbus-rootcap-r121-20261217/RUNBOOK.md`
- 可执行命令块：`out/limbus-rootcap-r121-20261217/runblocks/r0-deploy.sh`、`r1.sh`、`r2.sh`、`r3.sh`、`r4.sh`
- stock libc 偏移：`out/limbus-rootcap-r121-20261217/fetch-stock-libc-offsets.sh`、`libc-symbol-offsets.tsv`、`probes-stock-r121.spec`、`stock-259-bionic-libc.so`
- 主机日志：`out/limbus-rootcap-r121-20261217/logs/`（r109 自测汇总 89/89、新脚本自测 35/35、libc 提取、stock 身份、serial 谓词、plan 校验、包校验、`*.selftest.log`）
- 设备侧增量包（新目录，POSIX sh，整目录 scp/push 到 `/tmp/limbus-rootcap`）：`patches-userland/limbus-rootcap-r121-20261217/`（`device-preflight.sh`、`device-window-sampler.sh`、`probes-stock-r121.spec`、`README.md`、`SHA256SUMS`）
- 报告：`reports/limbus-rootcap-host-r121-20261217.md`
- 艺术件副本：`reports/artifacts/limbus-r121-host-20261217/`（tsv/spec + `logs/` 14 件）
- 本回执：`reports/artifacts/r121/LIMBUS-ROOTCAP-HOST/receipt.md`

## 三、关键数字

- r109 自测：**89/89 PASS**（ftrace-rootcap 19 / mem-dump 17 / r1-readonly 18 / parse-trace 16 / diff-props 12 / scan-strings 7；6/6 脚本 rc=0）
- r121 新脚本自测：**14/14**（preflight）+ **21/21**（window-sampler）= **35 PASS / 0 FAIL**
- 包校验：r109 `SHA256SUMS` **20/20 OK**；r121 `SHA256SUMS` **4/4 OK**；r109 `scripts/` 与 `patches/` 两设备脚本逐字节相同
- stock 259 官方 ROM 段 sha 校验：**4/4 MATCH**（`super_3 9fa82c7f…`、`super_4 756f288d…`、`super_6 780e33b4…`、`super_7 9f3f4057…`）；组装 super 15,607,586,816 B；`system_a.img` 12,273,176,576 B
- stock 259 bionic `libc.so`：sha256 `62aaee6b74567fcb6c9e604bc3ef5f8b287f15b91fde33a3cbd8a1060a47c970`、`1 226 152 B`、BuildID `85a1677149dd58c9bc79f641cb77adea`
- stock 259 偏移：`__system_property_find 0x8cf20`、`get 0x8cf6c`、`read_callback 0x8cf50`、`read 0x8cf34`、`foreach 0x8d01c`、`find_nth 0x8d008`、`serial 0x8cfc4`（PT_LOAD 2，`file_off==st_value`）
- droidloom 对照（不混用）：libc sha `ca50882f…`、1 362 528 B、偏移 `0x9e230/0x9e290/…`
- 内核串：`Linux version 6.6.118-android15-8-g350f378eb496-ab14943902-4k`；`ro.product.model/device=TB322FC`、`ro.product.vendor.name=TB322FC_PRC`
- 环缓：默认 `2048 KiB/每 CPU`、硬上限 `4096 KiB/每 CPU`（`PITFALLS #843` 事故值 = 单 CPU 256 MB；preflight 上限 65536 KiB 双口径）
- 仓内 APK 件：`out/limbus-howto-20261205/base.apk` sha `32cbf497…d22da`、`split.arm64_v8a.apk` sha `ce2c8ca3…f4e8aa`
- 设备动作计数：**0**（无 ssh/adb/fastboot/qdl 调用）

## 四、复现命令

```sh
cd /home/xuqianhui/y700-elden
# 1) r109 套件自测（89/89）与 r109/r121 包校验
sh scripts/limbus-rootcap/run-selftests.sh out/limbus-rootcap-r121-20261217/logs
( cd patches-userland/limbus-rootcap-20261215 && sha256sum -c SHA256SUMS )   # 20/20 OK
( cd patches-userland/limbus-rootcap-r121-20261217 && sha256sum -c SHA256SUMS )   # 4/4 OK
# 2) r121 新设备脚本自测（14/14 + 21/21）
sh patches-userland/limbus-rootcap-r121-20261217/device-preflight.sh --self-test
sh patches-userland/limbus-rootcap-r121-20261217/device-window-sampler.sh --self-test
# 3) stock 259 libc 偏移重算 + spec 校验（复用已解压工作区；去掉 --reuse-workdir 则全量重跑 ~1m45s）
sh out/limbus-rootcap-r121-20261217/fetch-stock-libc-offsets.sh --workdir /tmp/limbus-r121-libc-run --reuse-workdir
TRACE_ROOT=/tmp/no-such-trace-root BUF_KB=2048 \
  sh scripts/limbus-rootcap/device-ftrace-rootcap.sh --plan out/limbus-rootcap-r121-20261217/probes-stock-r121.spec
# 4) runblocks 语法
for f in out/limbus-rootcap-r121-20261217/runblocks/*.sh; do bash -n "$f" || echo "SYNTAX FAIL $f"; done
# 5) 上机（B 成功后）：见 out/limbus-rootcap-r121-20261217/RUNBOOK.md §1 env 块 + §3–§7
```
