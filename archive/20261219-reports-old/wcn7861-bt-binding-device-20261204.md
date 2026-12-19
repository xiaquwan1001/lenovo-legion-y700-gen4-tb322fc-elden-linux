# wcn7861-bt binding：机械门 + 零写盘上机 + 邮件草稿（第十四轮 lane g）

> 账 = `.pi/plans/2026-12-04-第十四轮-CI复验与T82收尾/`（lane g）。
> 备料来源 = lane d（`patches/upstream/wcn7861-bt-binding-20261204/`，报告 `archive/20261219-reports-old/t82-wcn7861-bt-binding-20261204.md`）。
> 用户 22:2x 指令：「让他编译+上机+生成邮件草稿+可复现证据+回滚手段」。
> **本轮未投递任何邮件/MR**；草稿明确标 `DRAFT ONLY`。

## 0. 一句话结论

binding 本体过三道机械门（apply / checkpatch **0 ERROR** / **`dt_binding_check` rc=0**），
板级 DTS 在纯上游 schema 下诊断 **45 → 44**（D07 消失、**无任何新增**），零写盘上机后
`hci0` **UP RUNNING** 且 `brhbtfw20.tlv` / `brhbtnv20.bin` 真加载 —— 但**不能单独投**：
7.4-rc5 的 `drivers/bluetooth/hci_qca.c` 里没有任何 `qcom,wcn7861-bt` 条目（只有 `wcn7850`），
本机可用的驱动支持来自下游 payload squash，没有可投的 commit 出处。

## 1. 机械门（原生日志 `reports/g-wcn7861-binding-20261204/G1-G4-gate.log`）

命令（build-slot `-j16` 授予值，`--keep` 复用 obj）：

```
JOBS=$SLOT_JOBS GATE_DTBS_REPO=/home/xuqianhui/elden-cache/src/geekidos-linux \
  timeout -k 10 2400 scripts/gate-upstream-dtbs.sh \
    patches/upstream/wcn7861-bt-binding-20261204 --base fe6ff8d5d675c --keep
```

| 门 | 结果 | 证据 |
|---|---|---|
| G1 apply | **GREEN** 1/1 `--check` rc=0 + 成套 apply 落树 | 同上日志 |
| G2 checkpatch `--strict` | **GREEN** 1 枚 **0 ERROR**（1 W，`total: 0 errors, 1 warnings, 83 lines checked`） | 同上 |
| G3 `make dt_binding_check` | **GREEN** rc=0（含 CHKDT/LINT/STYLE/examples；日志 10867 行） | `/tmp/gate-dtbs/wcn7861-bt-binding-20261204-logs/g3-dt-binding-check.log` |
| G4/G5 | **SKIP（诚实）** 系列只改 binding、不改 dts ⇒ 无 dtb 可检 | 同上 |

### 1b. 板级 DTS 的纯上游 schema 对照（`CHECK_DTBS=1` 口径，G4 的等价替代）

脚本 `gate-upstream-dtbs.sh` 的 G4 只对「系列自己改的 dts」判，本系列不改 dts ⇒ 另跑
（该脚本内部即 `make CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb`，W=1 与报告 §6 C4 同口径）
`scripts/gate-board-dts-pure-upstream.sh`（run A = 树内 binding / run C = 纯上游 schema）：

```
# 测量用临时分支：pristine-7.3.6 + 只加本 binding（tmp/wcn7861-bind，非发布树）
scripts/gate-board-dts-pure-upstream.sh --tree build/replay-20261129/pristine-7.3.6 --jobs 12 --keep
```

| 口径 | 诊断数 | 说明 |
|---|---|---|
| 基线（`v7.3.6-base`，无本 binding） | **45** | `versions/dt-pure-upstream-baseline.tsv` 2026-12-01 行 |
| 加本 binding 后 | **44** | 现查 `run C = 44`，run A = 1 |
| 差 | **−1，无新增** | 消失的正是 D07（`bluetooth` 节点 `failed to match any schema ['qcom,wcn7861-bt']`）；`grep -c wcn7861-bt run-c.log` = **0** |

日志 = `check-dtbs-after.log`（含 run A/run C 汇总与树 sha `eafc1e5b4`）。
账本已加注：该 sha 是**测量用临时分支**，不是发布树，勿当 ratchet 起点。

## 2. 零写盘上机（`fastboot boot`，不碰任何槽）

全部读数原件在 `reports/g-wcn7861-binding-20261204/`（`pre-state.txt` / `to-bl.txt` /
`fb-devices.txt` / `fb-boot.txt` / `boot-hci.log` / `regression.txt` / `post-state.txt`）。

| 步 | 命令/结果 | 证据 |
|---|---|---|
| 出件 | `out/boot-elden-vk200.img`（sha `4947b447b399ec97…`，85 848 064 B，UTS 与在机同串，**零模块部署**） | `lane-g-runner.log` |
| Linux→BL | `scripts/to-bootloader.sh` rc=0（15:11:43Z） | `to-bl.txt` |
| **投放** | `fastboot -s HA2EXB0E boot <img>` → `Sending 'boot.img' OKAY [1.899s]` / `Booting OKAY [10.107s]` | `fb-boot.txt` |
| SSH 回 | 15 s 到手 | `lane-g-runner.log` |
| 系统面 | `uname -r` = `7.3.6-debug-vk189-suspend-ga6726a2def8f`；`--failed` = 0；`phoc` = 1；`card0-DSI-1` = `connected` | `boot-hci.log` |
| **蓝牙面** | `hci0: Type Primary Bus UART / UP RUNNING`；`RX 1772 / TX 320706, errors 0` | `boot-hci.log` |
| **固件真加载** | `QCA Product ID 0x21 / SOC Version 0x40210200 / ROM 0x200`；`Downloading qca/brhbtfw20.tlv` → `Downloading qca/brhbtnv20.bin` → `QCA FW build version: BTFW.BRAHMA.2.0.0-00306…` → `QCA setup on UART is completed` + `HFP non-HCI data transport is supported` | `boot-hci.log` |
| 回归 | `device-regression --quick` **8 PASS / 0 FAIL / 2 SKIP**（SKIP = 无 toplevel / 未跑 `--ui`） | `regression.txt` |

> 注：`dmesg` 里的 `setting up wcn7850` 是**预期**的 —— 驱动侧 wcn7861 复用 wcn7850 的 UART 路径
> （本机 DT 节点注释亦如此写）；这也正是第 4 节「不能单独投」的根因。

## 3. 回滚手段

本件是**零写盘**（`fastboot boot` 只进 RAM，不写 `boot_a/boot_b`，不改 slot 元数据）：

1. **失败自愈**：cmdline 有 `panic=15` ⇒ RAM 核 panic 15 s 后自动复位回 `boot_b` 生产件。
2. **主动回程**：`ssh root@192.168.7.1 'sync; echo b > /proc/sysrq-trigger'`（本轮实际使用，
   15:12:25Z 发起、15:12:53Z SSH 回，5 s）。
3. **回程后必核**（`post-state.txt`）：`slot_suffix=_b` + 生产 UTS + `phoc`=1 + `--failed`=0 ⇒
   本轮全部满足。
4. 若 ABL 侧异常（不回 b 槽）：`scripts/device-ctl who` 确认位置 → `fastboot reboot` 或按
   `DEVICE/README.md` §1.1 的槽恢复口径；未写任何槽 ⇒ 不需要刷回。

## 4. 邮件草稿（**DRAFT ONLY，不可单独投**）

目录 `out/mail-20261204/wcn7861-bt-binding/`：

| 文件 | 内容 |
|---|---|
| `body.txt` | 正文草稿（含 AI 辅助披露 + 三条已核门），顶部有阻断项声明 |
| `recipients.txt` | `To`/`Cc`，由上游 7.4-rc5 `scripts/get_maintainer.pl --no-git --separator ", " <patch>` 现算 |
| `README.md` | 投递包说明 + punch list |

**阻断项（必须先解）**：

1. `drivers/bluetooth/hci_qca.c:2832` 只有 `{ .compatible = "qcom,wcn7850-bt" }`，
   **无 `qcom,wcn7861-bt`**；本机可用支持来自下游 payload（`3a3f694f2` 的 squash），
   需先拆出可投的 driver 补丁（`of_device_id` + `qca_soc_data_wcn7861` +
   `qca_wcn7861_uses_current_baudrate()` 判据），与 binding **成对**投。
2. 真机证据（本节 §2 的蓝牙面）需在 driver 补丁定稿后重取一次（判据口径不变）。
3. 投递闸：`scripts/send-approval.sh --request --series patches/upstream/wcn7861-bt-binding-20261204`，
   用户批准后才可发（`AGENTS.md` ★外发策略）。

## 5. 复现入口（一条一条可跑）

```sh
# 机械门（需内核真源；obj 复用后 G3 很快）
JOBS=12 GATE_DTBS_REPO=/home/xuqianhui/elden-cache/src/geekidos-linux \
  scripts/gate-upstream-dtbs.sh patches/upstream/wcn7861-bt-binding-20261204 \
  --base fe6ff8d5d675c --keep                     # 期望 RED=0 SKIP=2

# 板级 schema 对照（需像本轮一样在上游树里加该 binding 的临时分支）
scripts/gate-board-dts-pure-upstream.sh --tree <tree> --jobs 12 --keep   # 期望 run C 45→44

# 上机（零写盘；全程持设备锁）
bash scripts/device-lock.sh -w 300 bash reports/g-wcn7861-binding-20261204/lane-g-runner.sh

# 复核落盘
bash .pi/plans/2026-12-04-第十四轮-CI复验与T82收尾/gate.sh --lane g   # 期望 rc=0
```
