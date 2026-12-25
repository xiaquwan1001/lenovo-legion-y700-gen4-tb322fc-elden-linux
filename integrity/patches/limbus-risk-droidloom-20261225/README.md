# limbus-risk-droidloom-20261225 — ZUXOS 风控探测面 → droidloom 只读对照探针

来源：`integrity/reports/limbus-risk-control-zuxos-20261225.md`（2026-12-25，ZUXOS a 槽 1.122.0 ftrace 复析 + 风险面采集 + SPIC 实测）。

## 内容

- `device-droidloom-surface-probe.sh`：POSIX sh、只读、无需 root。在 droidloom cell 的 Android shell 里运行，
  逐项输出 AppSealing 在 ZUXOS 上真实读到的面：legacy root 路径、模拟器/VM 路径（BlueStacks/LD/MuMu/Nox/
  Redfinger/RemixOS/TianTian/VBox/Andy/houdini/qemu_pipe）、属性、`/proc/modules`+`/sys/module`、mounts/
  mountstats/environ/status/hosts、可疑包、`/system/xbin` 等。
- 输出 TSV：`check_id<TAB>status(OK|RISK|INFO|UNKNOWN)<TAB>value`。

## 运行（Linux 分区/droidloom cell 上线后）

```sh
# 目标示例：cell adb（按现场实际 serial/ip 替换；绝不用 vivo/P40）
ADB="adb -s 10.177.0.2:5555"
$ADB push integrity/patches/limbus-risk-droidloom-20261225/device-droidloom-surface-probe.sh /tmp/
$ADB shell sh /tmp/device-droidloom-surface-probe.sh > integrity/evidence/droidloom-surface-$(date +%Y%m%d).tsv
```

判读：先看 `root_paths` / `emulator_paths` / `proc_modules` / `proc_kallsyms` / `prop.ro.*` / `proc_mounts` /
`proc_environ` / `hosts`。**不要**在没有基线读数前改 droidloom；每一项都要与 ZUXOS 采集
（`integrity/evidence/zuxos-risk-20261225/collect/checks.tsv`）对照后再做单变量。

## 边界

- 不写设备、不改 props/mounts、不读/删 `.sealing_reports`；只在 cell shell 内做 `getprop`/`ls`/`grep`/`wc`。
- 不承诺"补齐即过"；ZUXOS 上 `/system/bin/su`、`kernelsu` 模块、`ksud`、ADB/开发选项全在盘面仍 `Kill Process=0`，
  说明 droidloom 的既有 `Root_Detection=1/20059` 不能只用"root 路径可见"解释（见报告 §3/§4）。
