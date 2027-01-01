# 耳机 HPH / TX3 模拟麦夹具

[2026-12-31 设备报告](../../reports/audio-headset-fixture-20261231.md)区分 P1 机检与 P2 硬件环回；下方 P0 自测无需设备。

来源 = `kernel/audio/drafts/fixture-draft-20261226.md`（§0/§3/§4/§5 P0/§7）。本目录只放**夹具**；
既有指标件/裁决件（`../audio-metrics.py`、`../audio-path-verdict.sh`）不动。

## 文件

| 文件 | 作用 |
|---|---|
| `audio-fixture.sh` | runner：`--list` / `--selftest` / `--dry-run --case <id>` / `--go --case <id>` / `--calibrate` / `--restore`；退出码 0 PASS / 1 FAIL / 2 用法 / 3 SKIP / 4 BLOCKED；设备访问只经 `device/scripts/device-ctl` |
| `thresholds.env` | 门表（§4.2 T1–T14，机器可读，`FX_*` 可覆盖）+ 未标定门清单 + 恢复读回必查键 |
| `cases/cases.tsv` | 用例表：`id / layer / device / hil / human / inject / metric / thresholds / desc` |
| `gen-tones.py` | 确定性信号件生成（`tone1k` / `tone1k-L` / `tone1k-R` / `sweep` / `silence` / `noise` / `clip` / `harmonic`；`--all <dir>` 写标准 6 件 + `SHA256SUMS.txt`） |
| `dev/*.sh` | 设备侧 POSIX sh：`dev-probe.sh` `dev-restore.sh` `dev-mixer-snapshot.sh` `dev-mixer-restore.sh` `dev-play-record.sh` `dev-loopback.sh` `dev-aloop-probe.sh` `dev-dmesg.sh` `dev-tx3-capture.sh` `dev-jack-probe.sh`（整文件 `device-ctl put` 到 `/tmp/eld-fx/` 再 `sh`） |
| `../audio-fixture-metrics.py` | 指标补件：`--split`（逐通道不混音 + `sep_db`）/ `--thd`（THD+N）/ `--sweep`（频响）/ `--selftest`（合成夹具 + 变异）；numpy 缺失时自动降级到标准库（`wave`+`math`+radix-2 FFT） |

## 常用命令（P0 = 0 设备窗口）

```sh
python3 kernel/audio/scripts/audio-metrics.py --selftest              # 既有 12 条回归
python3 kernel/audio/scripts/audio-fixture-metrics.py --selftest      # 新件（numpy 路径）
python3 kernel/audio/scripts/audio-fixture-metrics.py --selftest --no-numpy   # 标准库降级路径
python3 kernel/audio/scripts/fixture/gen-tones.py --selftest
bash kernel/audio/scripts/fixture/audio-fixture.sh --selftest         # 含「阴性对照必红」「恢复读回缺一必红」
bash kernel/audio/scripts/fixture/audio-fixture.sh --list
bash kernel/audio/scripts/fixture/audio-fixture.sh --go --case c1-metrics-selftest --evidence /tmp/fx-ev
```

设备窗口（P1/P2，需先 `device/scripts/device-lock.sh --status` 与 `device-ctl who`）：

```sh
bash kernel/audio/scripts/fixture/audio-fixture.sh --dry-run --case c3-playback-capture   # 先看计划
bash kernel/audio/scripts/fixture/audio-fixture.sh --go --case c2-userspace-loopback \
     --evidence kernel/audio/reports/artifacts/audio-headset-fixture-<UTC>
bash kernel/audio/scripts/fixture/audio-fixture.sh --go --case c3-playback-capture --calibrate \
     --evidence kernel/audio/reports/artifacts/audio-headset-fixture-<UTC>
bash kernel/audio/scripts/fixture/audio-fixture.sh --restore --go \
     --evidence kernel/audio/reports/artifacts/audio-headset-fixture-<UTC>
```

## 边界（别把夹具读数当听感）

* 机判只回答「信号在不在、是不是我们放的那段、纯不纯、通路有没有恢复」；**听感（L4）不写机判 PASS**。
* L3（HIL 电声环回 / 假麦头）只证明**电信号通路**；需 USB 声卡 + 3.5 mm 环回线等硬件（草案 §6），
  未接硬件时 `--go` 返回 rc=4 BLOCKED（不冒充 PASS）。
* 未标定门（`T3/T9/T10/T11/T12` 的 `*_CALIBRATED=no`）默认只记录不判；`FX_STRICT_UNCALIBRATED=1` 才参与判。
* C6（`c6-tx3-capture`）走 bare-ALSA `hw:0,2` + 内置麦声学耦合（`dev-tx3-capture.sh`）；C7（`c7-jack-dmesg`）机检 jack input/控件/dmesg 洁净，物理插拔为 L4/HIL 抽检项不参与 PASS。L3 HIL 电声 case 未接硬件时 `--go` 仍返回 rc=4 BLOCKED（不冒充 PASS）。
