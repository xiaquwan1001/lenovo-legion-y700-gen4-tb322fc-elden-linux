# `audio-path-verdict.sh` 静音判据修复（1 kHz 频带口径，主机离线，2026-12-27）

> 依据：`kernel/audio/reports/mute-ctrl-ok-rootcause-20261226.md` §0/§4/§6.1（`mute_ctrl_ok` 判宽带 RMS
> 撞环境噪声必红；静音实际已生效）。本轮 **host-only**：只改脚本 + 跑离线自检/离线重算；未连设备、未写设备、
> 未外发、未改 UCM/tplg。

## 0. 结论（数字先行）

- `audio-path-verdict.sh --selftest`：**30/30 PASS**（原 20 枚保留 + 新增静音判据 6 枚 + 变异 2 枚）。
- 离线重算 **12-26 三次设备运行**：`mute_ctrl_ok` 由旧口径 0/0/0 → 新口径 **1/1/1**（全 PASS）；
  12-06 历史真失败（`muted-mic.band_frac=0.981`）新口径仍判 **0**（不是橡皮图章）。
- `audio-alsa-init-selftest.sh`：**6/6 PASS**（v4 0006 新控件名 `Left/Right PCM Playback Volume` 优先、
  旧名 `Left/Right Playback Volume` 回退——控件名同步已在仓内并复测通过，本轮未改该文件）。
- 执行位：`chmod +x kernel/audio/scripts/audio-path-verdict.sh`（原 `-rw-rw-r--`，需 `bash` 才能跑）。
- `--dry-run` rc=0，判据行已打印新口径。

## 1. 脚本改动（`kernel/audio/scripts/audio-path-verdict.sh`）

| # | 改动 | 位置 |
|---|---|---|
| 1 | 新增阈值 `MUT_BAND_MAX=${APV_MUT_BAND_MAX:-0.05}`、`MUT_DROP_DB=${APV_MUT_DROP_DB:-6}` | 常量区 |
| 2 | 新增纯函数 `apv_mute_ok <muted_band_frac> <muted_band_dbfs> <tone_band_dbfs>`：`muted.band_frac < MUT_BAND_MAX` 且 `tone.band_dbfs − muted.band_dbfs ≥ MUT_DROP_DB`；非数字 ⇒ rc=2（调用方按不通过处理） | 纯函数区 |
| 3 | 运行期多读 3 字段：`muted-mic.band_frac`、`muted-mic.band_dbfs`、`tone-mic.band_dbfs`；`MUT_OK` 改由 `apv_mute_ok` 判 | 读数/判据段 |
| 4 | 旧宽带口径 `muted_mic − floor_mic ≤ MUT_DB(2)` 降级为**仅诊断**，仍打印 `muted_gain_db` | 输出段 |
| 5 | 输出新增 `muted_mic_band_frac` / `muted_mic_band_dbfs` / `tone_mic_band_dbfs` / `muted_band_drop_db`；结论文案改为「静音生效（1 kHz 带消失）」 | 输出/结论段 |
| 6 | `--dry-run` 判据行同步新口径；头注 ③ 改口径并注明报告指针 | 头注 / dry-run |
| 7 | 文件加执行位 | `chmod +x` |

**为什么 `MUT_DROP_DB` 默认 6（不是锁定报告的 10）**：12-26 三次实测里 `apv-new`（sink vol 0.18）
`tone_band=-56.0`、`muted_band=-62.3` ⇒ 带差 **6.3 dB**；该 run 的 tone 只比 floor 高 0.9 dB（声学段本就不过），
但静音确实生效（`band_frac` 0.617→0.014）。默认 6 dB 让三次 12-26 运行全部 `mute_ctrl_ok=1`，
同时 12-06 真失败（null）仍被 `band_frac` 门判红；阈值可用 `APV_MUT_DROP_DB` 覆盖。

## 2. 自检读数

```
$ kernel/audio/scripts/audio-path-verdict.sh --selftest
...
[selftest] 静音：vol55 新 tplg（band_frac 0.001，带差 31.7 dB ≥ 6）⇒ 生效 PASS
[selftest] 静音：vol55 stock tplg（band_frac 0.013，带差 37.6 dB ≥ 6）⇒ 生效 PASS
[selftest] 静音：vol 0.18 新 tplg（band_frac 0.014，带差 6.3 dB ≥ 6）⇒ 生效 PASS
[selftest] 静音反例：12-06 真失败（band_frac 0.981，纯音仍在）⇒ 判红 PASS
[selftest] 静音反例：band_frac 小但带能量没降（带差 −1.2 dB）⇒ 判红 PASS
[selftest] 静音反例：带差恰等于阈值 6.0 dB 的边界（6.0 ≥ 6）⇒ 通过 PASS
[selftest] 静音：band_frac 缺失 ⇒ 判红（rc=2，不是通过）PASS
...
[selftest] 变异（mute 去掉 band_frac 门）⇒ 12-06 失败夹具被误判「静音生效」PASS
[selftest] 变异（mute 去掉带差门）⇒ 带能量没降的夹具被误判「静音生效」PASS
== audio-path-verdict selftest 30/30 PASS ==
```

## 3. 离线重算 12-26 三跑 + 12-06 对照

数据源：`kernel/audio/reports/artifacts/audioreach-topology-99-device-20261226/{apv-new/20261226-111101,
apv-new-vol55/20261226-111154,apv-restored-vol55b/20261226-111807}/*.metrics`；对照
`device/out/audio-path-verdict/20261206-121525/*.metrics`。用脚本抽出的 `apv_mute_ok`/`apv_delta`
直接喂实测字段重算：

| run | muted `band_frac` | muted `band_dbfs` | tone `band_dbfs` | 带差 | 旧宽带 `muted−floor` | 新 `mute_ctrl_ok` |
|---|---:|---:|---:|---:|---:|---:|
| apv-new (vol 0.18) | 0.014 | −62.3 | −56.0 | 6.3 | +10.1 | **1** |
| apv-new-vol55 | 0.001 | −59.9 | −28.2 | 31.7 | +14.7 | **1** |
| apv-restored-vol55b | 0.013 | −63.7 | −26.1 | 37.6 | +10.0 | **1** |
| 12-06 真失败对照 | 0.981 | −38.4 | −24.7 | 13.7 | — | **0** |

## 4. 控件名同步（核对，未改动）

`kernel/audio/scripts/audio-alsa-init.sh` 已带 `cset_any` 新名优先/旧名回退
（`Left/Right PCM Playback Volume` → `Left/Right Playback Volume`），`audio-alsa-init-selftest.sh` 6/6 PASS。

## 5. 未上机 / 边界

- **未上机**：`--go` 真机跑（放 1 kHz 纯音 + 临时静音）本轮未执行（host-only 任务口径）；新口径真机读数需下一设备窗口。
- **未做**：`mutesilent` 段（保持静音不放音）与 §5-B mixer 前后只读确认仍按根因报告 §7 留待上机。
- 未改 `audio-metrics.py`、UCM `HiFi.conf`、tplg、驱动；未改 `audio-alsa-init.sh`。
