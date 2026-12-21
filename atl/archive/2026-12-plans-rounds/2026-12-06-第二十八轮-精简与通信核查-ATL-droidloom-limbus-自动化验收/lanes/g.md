# lane g — 自动化验收（触屏/音频/输入法）

状态：**完成**；`gate.sh --lane g` **rc=0**。

## 命令（关键）
```
bash scripts/acceptance-automation.sh --self-test      # 11/11 PASS
bash scripts/acceptance-automation.sh --all            # touch/audio/ime → run.tsv
bash scripts/device-ctl --selftest                     # 87/87 PASS
bash scripts/device-regression.sh --quick              # 8 PASS / 0 FAIL / 2 SKIP
bash <本轮>/gate.sh --lane g                           # rc=0
```

## 原始读数
- touch：geom `1904x3040 transform=90 scale=3 logical=1013x634`；靶心 grim `(1518,950)`→逻辑 `(506,316)`；
  正控 `CLICKS 0→1→2`，负控（空白 `20,594`）`2→2→2`（12:28 复跑同读数）。
- audio：`tone_rms=5276.8`（阈≥200）、`silent_rms=0.0`（阈<32）；parec raw 各 182400 B。
- ime：`client_enable=1 show_input_panel=1 Visible=true`；原始行
  `-> zwp_text_input_v3#58.enable()` / `-> ...show_input_panel()`。
- 复原：idle-delay `300`、lock `true`、ignore-hw-keyboards `true`、OSK Visible `b false`、`--failed=0`、
  sink 回 Speaker（vol 0.04）、acc module/靶子进程 0。

## 改动
- 新 `scripts/acceptance-automation.sh`（touch|audio|ime|--all|--self-test，退出码 0/1/2，诚实 SKIP）。
- `scripts/device-ctl`：tap/swipe/arc 收**逻辑坐标**，读 wlr-randr mode/transform/scale 换算成面板原生坐标并显式
  `VS_W/VS_H`；越界 rc=2；自检 +2（换算 689,1680 / 越界）。
- 报告 `reports/acceptance-automation-r28-20261206.md`；产物 `out/acceptance-r28-20261206/`。

## 判据
run.tsv 3 行无 FAIL；每条含阴性对照（touch 空白不计数 / audio 静音档低于阈 / ime 缺 enable 或 Visible=false 即 FAIL）。
`--self-test` 离线含 NEG 变异（正控不动、静音档超阈、空读数、无 enable 均必须红）。

## 已知边界
- 音频验收用 null-sink 的数字段（不吵用户、可重复）；声学段 `audio-path-verdict --go` 依赖用户音量（0.04 时红，
  0.45 时 acoustic_ok=1），故未纳入自动判据。
- 本机 `parec` 必须带 `--latency-msec/--process-time-msec`，否则 0 字节（已在脚本内固定）。

## 回滚
删 `scripts/acceptance-automation.sh` + `out/acceptance-r28-20261206/`；`git checkout -- scripts/device-ctl`；
未改设备系统件/槽位/boot/账号/PM。
