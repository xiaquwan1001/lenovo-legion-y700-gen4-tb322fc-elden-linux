# #841 `pw-record --target <非节点名>` 静默回退默认 monitor ⇒ 音频隔离判据假通过（假 audible + 假 silent）

> 发现：2026-12-05 第二十四轮 lane b（`reports/atl-audio-r24-20261205.md` §6①）。父代理复核亲跑复现。

## 现象

本机 pipewire 里，pipewire-pulse 建出的 null-sink monitor **不是独立 pw node**：

```sh
pw-record --target atl-audio-probe-r23.monitor a.wav     # 不报错，rc=0
pw-record --target atl-audio-probe-rXX.monitor b.wav     # 同上
sha256sum a.wav b.wav                                    # 逐字节相同
```

两次「不同 target」采到的是**同一个**流——即默认 sink 的 monitor（当时实测 RMS 1231.6 = 用户 Firefox 的声音）。

## 两次误判（都有真实读数，都会骗人）

- **假 audible**：`atl-audio-probe.sh` 首轮没遮蔽 `pw-record` 时收到 RMS=445.8 ⇒ 被判 `audible`，实际是用户桌面声音。
- **假 silent**：靶 App 真发声时，若默认 sink 当时静音，也会判 `silent`。

## 判据 / 修法

- 真隔离采集必须走 `parec -d <sink>.monitor --file-format=wav`：`atl-audio-probe.sh` 已实现「`pw-record` 不可用 ⇒ 兜底 `parec`」；要触发兜底就**PATH 遮蔽** `pw-record`（放一个 rc≠0 的同名脚本，或把 `pw-record/pw-cat/pw-play` 从 PATH 里剔掉）。
- 自检必须含「同一 monitor 不播放 ⇒ RMS≈0」的 NEG（本脚本 S7），只有这样才能证明采集面本身有牙。

## 规则

音频/采集类判据先证「**采集面确实指向目标节点**」：`--target` 不报错 ≠ 生效。
用「两个不同 target 采集应不同」「不播放应静音」两条对照，任一不成立即判采集面不可信。
