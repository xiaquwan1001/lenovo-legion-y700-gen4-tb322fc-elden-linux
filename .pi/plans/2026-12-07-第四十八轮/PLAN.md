# 第四十八轮（2026-12-07）PLAN —— 语音输入 selftest 第 8 条改为「缺就现造」⇒ deploy 门转全绿

> 第四十六轮收尾时 `deploy-desktop-shell.sh --check` 只剩 1 条 MISS（语音输入 `--selftest` 红）。
> 本轮定因：MISS 文案说「STT 件不在位」，**实际 whisper-cli 与中文模型都在位**，红的是第 8 条
> 「fixture wav 在位」—— 设备重启/清 `/tmp` 后那条恒 FAIL（判据本身不稳，不是功能坏）。

## lane 表

| lane | 目标 | 执行者 | 写面 | gate |
|---|---|---|---|---|
| **a** | `packaging/elden-userland/extra/usr/local/bin/elden-voice-input` 的 selftest 第 8 条改成「在位或**现造**」（ffmpeg 造 1 s 正弦落 `/tmp/elden-voice-fixture.wav`），并注明「真语音识别质量由 `tools/voice-stt` 的 e2e 验」；`device-ctl put` 上机后 `--selftest` 13/13、`deploy --check` 全绿 | L0（设备单写者） | 该脚本、`reports/deploy-check-green-r48-20261207.md`、`TASKS/NEXT.md` | `bash gate.sh --lane a` |

## 判据

- ① 设备上 `su -l xuqianhui1001 -c '/usr/local/bin/elden-voice-input --selftest'` ⇒ `RESULT PASS (13 checks)`；
- ② 设备件 sha = 仓内件 sha（`put` 的 sha 对齐读数）；
- ③ `bash scripts/deploy-desktop-shell.sh --check` ⇒ **rc=0 且 MISS=0**（改前 1 条）；
- ④ **阴性对照**（证明第 8 条不是恒真）：把同一段判定放进「无 fixture 文件 + PATH 里没有 ffmpeg」的环境跑 ⇒ 必须 rc≠0；
- ⑤ 报告含 ①②③④ 的原始命令行与输出摘录。

## 收尾（L0）

`gate.sh --all`、`docs-health --brief`、`check-doctor.sh` ⇒ FAIL=0；reports 索引/孤儿双 rc=0；`git commit`。
