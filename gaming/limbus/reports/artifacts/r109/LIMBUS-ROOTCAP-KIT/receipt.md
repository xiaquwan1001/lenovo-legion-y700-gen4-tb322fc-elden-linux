# r109 lane C · LIMBUS-ROOTCAP-KIT — 回执（2026-12-15）

## 1. 结论

- **PASS（备料完成；当时按旧口径记 U1 接线阻塞（卡 H56），该口径 2026-12-15 已按用户裁定作废并根除；设备侧 R1–R4 未执行、未取证）**。
- 当时按旧口径记某台 U1 不在 `adb devices -l` 列表（仅见 P40 Pro `MDX5T20730009849`，未对其发任何命令）⇒ 记录旧阻塞（卡 H56，**已作废**：设备等价不按 SN 区分；不存在单独 U1 可接；现 guard 无本机在线输出 `BLOCKED` rc=3）并继续主机侧备料。
- 捕获套件 6 个脚本 `--self-test` 全绿（当轮 6/6 脚本、83/83 检查项；2026-12-15 通用守卫改后重跑 host-r1 18/18 ⇒ 89/89 PASS；含 red-as-expected 阴性对照 + BLOCKED/reject 项：坏值必红、空/纯垃圾夹具不得 PASS）；设备侧脚本包 `SHA256SUMS` 20/20 OK。
- **未刷写 / 未重启 / 未切槽 / 未改镜像 / 未 launch limbus / 未取证**；未碰 vivo `10AF5J0FHQ0039G`、P40 `MDX5T20730009849`；未改 `out/limbus-rootcap/**` r108 件；未写 `TASKS/**`、`versions/**`、`INDEX.md`；不 git commit。

## 2. 产物路径

- 主机侧捕获套件（新目录）：`scripts/limbus-rootcap/`
  - `device-ftrace-rootcap.sh`、`device-mem-dump.sh`（设备侧 POSIX sh）
  - `host-r1-readonly.sh`（R1 只读闸；**已改为通用守卫**：自动认领唯一 TB322FC 本机单元/`--serial`，FORBIDDEN 保留，无本机在线输出 `BLOCKED`，无 SN 白名单/H56 钩子）
  - `host-parse-trace.py`、`host-diff-props.py`、`host-scan-memory-strings.py`（主机解析）
  - `run-selftests.sh`、`README.md`、`fixtures/`（15 件合成夹具）
- 设备侧脚本包（新）：`patches-userland/limbus-rootcap-20261215/`
  - `device-ftrace-rootcap.sh`、`device-mem-dump.sh`、`probes-stock-template.spec`、`fixtures/`、`README.md`、`SHA256SUMS`
- 捕获套件日志与演示输出（新）：`out/limbus-rootcap-r109-20261215/logs/`
  - `selftest-summary.tsv`、`{ftrace-rootcap,mem-dump,r1-readonly,parse-trace,diff-props,scan-strings}.selftest.log`
  - `r1-readonly-live.log`（本机单元现查；旧 U1 口径已作废）、`parse-trace-fixture-demo.log`、`diff-props-fixture-demo.log`、`scan-strings-fixture-demo.log`、`probes-stock-template-plan.log`
- 报告：`reports/limbus-rootcap-kit-20261215.md`（含 R1–R4 runbook、回退、边界）
- 原始产物副本：`reports/artifacts/limbus-r109-20261215/`
  - `r1-readonly-live.log`、`parse-trace-fixture.tsv`、`diff-props-fixture.tsv`、`scan-strings-fixture.tsv`、`ftrace-plan-fixture.log`、`logs/`（全部自测 + 演示原始日志）
- 本回执：`reports/artifacts/r109/LIMBUS-ROOTCAP-KIT/receipt.md`

## 3. 关键数字

- 改前按旧口径记 U1 adb 现查缺席 → 旧阻塞码 rc=3（**已作废**）；现 `host-r1-readonly.sh` 对本机单元缺席输出 `BLOCKED` rc=3（`adb devices -l` 仅 1 台 `MDX5T20730009849` P40，禁写，未触碰）。
- 自测：`ftrace-rootcap 19/19`、`mem-dump 17/17`、`r1-readonly 12/12`（改后 18/18）、`parse-trace 16/16`、`diff-props 12/12`、`scan-strings 7/7` ⇒ 当轮 **83/83 PASS，OVERALL PASS**（改后重跑全 PASS）。
- 阴性对照：43 项 red-as-expected 必红检查（缓冲 8192/0/非数字；窗口 0.1/3.5/反转；空/坏 probe spec；`TracerPid=1`/空 status；空/畸形/超 256 MiB maps；空/畸形/缺文件 props；空/纯二进制 strings；vivo/P40/空 serial）全部按预期 RED。
- 夹具预期判词：trace-good → `parsed=6 app=5 non_app=1 in_window=3 dump_window=1 out_of_window=1 verdict=OK`；props diff → `common=4 only_baseline=9 only_captured=2`；memory strings → `hits=9 keywords=9 verdict=HITS`（clean 夹具 `CLEAN` 0 命中）。
- 设备侧包：`SHA256SUMS` 20 行全 OK；包内脚本自测 19/19、17/17。
- 安全上限：ftrace 缓冲默认 2048 / 硬上限 4096 KiB/CPU（`PITFALLS #843`）；内存 dump 上限 256 MiB；窗口 0.2–2.8 s；bionic uprobe offset 未在 stock 上验证（模板中保持注释）。
- 未执行：R1 设备只读、R2、R3、R4 均 0 次；未登录/未写任何设备。

## 4. 复现命令

```sh
cd /home/xuqianhui/y700-elden
# U1 现查（只列设备）
timeout -k 10 30 adb devices -l
# 全量自测 + 原始日志
sh scripts/limbus-rootcap/run-selftests.sh
cat out/limbus-rootcap-r109-20261215/logs/selftest-summary.tsv
# R1 只读闸（无本机单元在线时输出 BLOCKED rc=3，不发设备命令；旧 H56 阻塞钩子已改）
timeout -k 5 60 sh scripts/limbus-rootcap/host-r1-readonly.sh \
  --log out/limbus-rootcap-r109-20261215/logs/r1-readonly-live.log
# 夹具演示
python3 scripts/limbus-rootcap/host-parse-trace.py scripts/limbus-rootcap/fixtures/trace-good.txt
python3 scripts/limbus-rootcap/host-diff-props.py scripts/limbus-rootcap/fixtures/props-baseline-droidloom.txt scripts/limbus-rootcap/fixtures/props-captured-good.txt
python3 scripts/limbus-rootcap/host-scan-memory-strings.py scripts/limbus-rootcap/fixtures/memory-strings-good.txt
sh scripts/limbus-rootcap/device-ftrace-rootcap.sh --plan patches-userland/limbus-rootcap-20261215/probes-stock-template.spec
# 设备侧包校验
( cd patches-userland/limbus-rootcap-20261215 && sha256sum -c SHA256SUMS )
# 设备动作（仅本机 a 槽切到 root 安卓目标后；无 USB 接线人项；runbook 见报告 §4）
# scripts/device-lock.sh -w 600 && timeout -k 5 120 sh scripts/limbus-rootcap/host-r1-readonly.sh --log out/limbus-rootcap-r109-20261215/run-r1/r1-readonly.log
```
