# limbus/rootcap 套件缺陷修复（run 报告 §11 八条，主机侧，2026-12-27）

> 依据：`gaming/limbus/reports/limbus-rootcap-run-20261225.md` §11 表 1–8（12-25 上机轮记的套件/脚本缺陷）。
> 本轮 **host-only**：只改主机侧脚本/文档 + 跑离线 selftest/重解析；**未连设备、未写设备**、未改 r109 部署包快照
> （`gaming/limbus/patches/limbus-rootcap-20261215/` 原样保留）。

## 0. 结论（数字先行）

- 8 条全部修复/同步；离线自检：`run-selftests.sh` **6/6 PASS（OVERALL PASS）**；
  `device-preflight.sh --self-test` **17/17 PASS**；`device-window-sampler.sh --self-test` **23/23 PASS**。
- 12-25 原始 trace（`device/out/limbus-rootcap-20261225/r3/trace-rcap2.txt`，40.7 MB）用新 parser 直接重解析：
  `parsed_rows=416723`、**`malformed_rows=0`**、`verdict=OK`（旧 parser 见 3381 malformed / RED；12-25 当时靠
  `sed` 归一出 `trace-rcap2-norm.txt` 才 `malformed=0`——现在原文件直接过）。

## 1. 逐条修复

| # | 位置 | 修法 | 自检 |
|---|---|---|---|
| 1 | `Android/scripts/android-ksu-flash.sh` §2b | `partition-size` 两边 `tr 'A-F' 'a-f'` 后比较（`0x402FE53000` vs `0x402fe53000` 不再假 DRIFT） | `bash -n` OK |
| 2 | 同 §2c | `product` 接受 `TB322FC` **或** `elden_prc_wifi`（ABL 恒返后者）；失败信息打印实得值 | `bash -n` OK |
| 3 | `gaming/limbus/scripts/limbus-rootcap/device-ftrace-rootcap.sh` | 新增 `probe_evpath`；`--plan`/`--place` 在写每条 KPROBE/UPROBE 后**显式 `enable=1`**（`events/{kprobes,uprobes}/<name>/enable`），不再依赖 spec 里的 `s:` 行 | `--self-test` 20/20（新增 plan 含 per-probe enable 断言） |
| 4a | `patches/limbus-rootcap-r121-20261217/device-preflight.sh` | `events/syscalls` 组不存在 ⇒ 单条 **WARN** 并跳过（stock 259 无该组）；组在但个别 event 缺仍 FAIL | 自检新增 missing-group ⇒ rc=0 + WARN |
| 4b | 同上 | `buffer_total_size_kb` 门改 `MAX_BUF_KB × NCPU`（`NCPU` 数 `$PROC_ROOT/cpuinfo` 的 `processor:` 行，缺省 1；`MAX_TOTAL_BUF_KB` 可覆盖）；8 CPU × 16387=131096 不再与 `--cleanup` 还原值冲突 | 自检 8-CPU 131096 ⇒ OK；524289 ⇒ RED（单 CPU 旧用例仍 RED） |
| 5 | `patches/limbus-rootcap-r121-20261217/device-window-sampler.sh` `find_pid` | comm 匹配 `first15` / **`tail15`**（stock 259 实见 `n.LimbusCompany`）/ 全包名；再回退 `/proc/<pid>/cmdline` 首 token 前缀匹配 | 自检 23/23（新增 tail15 与 cmdline 回退两例） |
| 6 | `gaming/limbus/scripts/limbus-rootcap/host-parse-trace.py` `LINE_RE` | `task` 允许空格：`(?P<task>.+?)-(?P<pid>\d+)`（`BckgrndExec HP-2342` 不再记 malformed） | `--self-test` 18/18（新增 task-with-space 夹具） |
| 7 | `gaming/limbus/scripts/limbus-rootcap/device-mem-dump.sh` | 新增 `MAPS_PATTERN` 定向模式（env，regex on path）：设置时只选 `r` 且 path 匹配的区域（如 `libcovault-appsec\.so\|base\.apk`），不再 `^rw`/`[anon:` 全收 ⇒ Unity 2.47 GiB 不炸 256 MiB cap | `--self-test` 20/20（新增 big+so 无 pattern RED / 有 pattern 选 1 区 16 MiB / 不匹配 RED） |
| 8 | `device/out/limbus-rootcap-r121-20261217/RUNBOOK.md` §5 | split apk 大小 `3 164 608 B` → **`63 989 568 B`**（sha 不变，与实物一致） | 只读核对 12-25 报告 §2 的 63,989,568 B |

## 2. 复现命令与读数

```sh
sh gaming/limbus/scripts/limbus-rootcap/run-selftests.sh /tmp/limbus-selftest-20261227
#   ftrace-rootcap PASS / mem-dump PASS / r1-readonly PASS / parse-trace PASS / diff-props PASS / scan-strings PASS
#   OVERALL PASS
sh gaming/limbus/patches/limbus-rootcap-r121-20261217/device-preflight.sh --self-test
#   SELFTEST result=PASS total=17 pass=17 fail=0
sh gaming/limbus/patches/limbus-rootcap-r121-20261217/device-window-sampler.sh --self-test
#   SELFTEST result=PASS total=23 pass=23 fail=0
python3 gaming/limbus/scripts/limbus-rootcap/host-parse-trace.py \
  device/out/limbus-rootcap-20261225/r3/trace-rcap2.txt \
  --app-match 'com\.ProjectMoon|LimbusCompany|AppSealing'
#   parsed_rows=416723 malformed_rows=0 verdict=OK
bash -n Android/scripts/android-ksu-flash.sh   # rc=0
```

## 3. 未做 / 边界

- 未上机：4a/4b/5/7 的真机行为（新 preflight 在 stock 259 上出 WARN 而非 FAIL、cleanup 后 total 门读回、
  截断 comm 的 find_pid、`MAPS_PATTERN` 定向 dump）**未上机复验**；下一设备窗口按新自检 + r4 步骤复跑确认。
- 未改 r109 部署包快照 `patches/limbus-rootcap-20261215/`（含 SHA256SUMS，历史包不动）；新脚本在
  `scripts/limbus-rootcap/` 与 r121 补丁目录（下次推设备时同步 SHA256SUMS 按既有流程）。
- 未改 12-25 报告/证据（`device/out/...` 冻结件），未外发。
