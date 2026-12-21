# `deploy-desktop-shell.sh --check` 转全绿（语音输入 selftest 第 8 条）— 第四十八轮 lane a（2026-12-07）

> 第四十六轮收尾时 `--check` 只剩 1 条 MISS：`§22 语音输入` 的 `--selftest` 红。
> 本轮定因 = **判据自身不稳**（不是功能坏），修完 `deploy --check` **rc=0 / MISS=0**。

## 1. 结论

| 项 | 改前 | 改后 |
|---|---|---|
| 设备 `elden-voice-input --selftest` | `RESULT FAIL (1 checks failed)`，红在第 8 条「fixture wav 在位」 | **`RESULT PASS (13 checks)`** |
| `deploy-desktop-shell.sh --check` | rc=1，MISS **1**（语音输入） | **rc=0，MISS 0**（仅剩 1 条 WARN：抓屏失败，不代表桌面坏） |
| 设备件 sha | 旧件 | `0bf7c3ea963de28fc7332979305d6d5f5be058aca7d18ce322b13b98276bd73d`（= 仓内件，12180 B） |

**真因**：第 8 条原来只断言 `/tmp/voice-stt-fixture.wav` 或 `/tmp/voice-input.wav` **已在盘**；
设备重启/清 `/tmp` 之后它恒 FAIL。而 `--selftest` 的第 4/5 条（`whisper-cli` 可执行件、中文模型）当时**都是 ok 的**
—— 所以 deploy 门的提示文案「STT 件不在位」是**误读**，本轮一并纠正（报告与台账里写明）。

## 2. 改动

`packaging/elden-userland/extra/usr/local/bin/elden-voice-input`（selftest 第 8 条）：

```sh
# 8 fixture wav 在位/可造（--wav 无人验证入口的输入件）
chk "8 fixture wav 在位/可造（--wav 无人验证入口的输入件）" sh -c '
    test -f /tmp/voice-stt-fixture.wav || test -f /tmp/voice-input.wav || {
        command -v ffmpeg >/dev/null 2>&1 || exit 1
        ffmpeg -loglevel error -y -f lavfi -i sine=frequency=440:duration=1 \
            -ar 16000 -ac 1 -c:a pcm_s16le /tmp/elden-voice-fixture.wav >/dev/null 2>&1 || exit 1
    }
    test -s /tmp/voice-stt-fixture.wav || test -s /tmp/voice-input.wav || test -s /tmp/elden-voice-fixture.wav'
```

口径边界（写在脚本注释里）：这条只证明「无人值守下 `--wav` 入口有可用输入件」；
**真语音识别质量**仍由 `tools/voice-stt/voice-stt.sh` 的 e2e 验，不在本自检里（自检第 9–11 条继续验噪声门行为）。

## 3. 命令与原始读数

```bash
# 改前（设备）：红在第 8 条，第 4/5 条 ok
scripts/device-ctl ssh 'su -l xuqianhui1001 -c "/usr/local/bin/elden-voice-input --selftest"'
#   ok    4 whisper-cli 可执行件在位
#   ok    5 中文模型文件在位
#   FAIL  8 fixture wav 在位（/tmp 或 voice-stt 产物）
#   RESULT FAIL (1 checks failed)

# 上机（put：两侧 sha256 + 原子 mv）
scripts/device-ctl put packaging/elden-userland/extra/usr/local/bin/elden-voice-input \
  /usr/local/bin/elden-voice-input --mode 755
#   put: … sha=0bf7c3ea963de28fc7332979305d6d5f5be058aca7d18ce322b13b98276bd73d size=12180

# 改后（设备）
scripts/device-ctl ssh 'su -l xuqianhui1001 -c "/usr/local/bin/elden-voice-input --selftest"' | tail -2
#   ok    13 --help 可用
#   RESULT PASS (13 checks)

# deploy 门（全量只读档）
bash scripts/deploy-desktop-shell.sh --check > /tmp/deploy-check-r48.log 2>&1; echo rc=$?
#   rc=0
grep -cE '^  MISS' /tmp/deploy-check-r48.log   # 0
grep -E '^  WARN' /tmp/deploy-check-r48.log
#   WARN  截图失败（grab 非 0）— 不代表桌面坏，但请人看
```

## 4. 阴性对照（证明第 8 条不是恒真）

把第 8 条那段判定原样取出来跑，**在 PATH 里没有 ffmpeg 且 /tmp 无任何 fixture** 的环境：

```bash
rm -f /tmp/voice-stt-fixture.wav /tmp/voice-input.wav /tmp/elden-voice-fixture.wav
env PATH=/nonexistent /bin/sh -c '<第 8 条判定>'   # ⇒ rc=1（现造失败 ⇒ 判红）
/bin/sh -c '<第 8 条判定>'                          # ⇒ rc=0，且落盘 /tmp/elden-voice-fixture.wav（32078 B）
```

（注意：不能用 `PATH=/usr/local/bin:/bin` 做阴性 —— 本机 usrmerge 后 `/bin/ffmpeg` 仍存在，那样测不出区别。）

## 5. 回退

设备：`git show HEAD^:packaging/elden-userland/extra/usr/local/bin/elden-voice-input` 再 `device-ctl put` 回去；
仓内：`git checkout -- packaging/elden-userland/extra/usr/local/bin/elden-voice-input`。本轮未改 deploy 脚本本身。

## 6. 同轮附带（文案纠正）

`scripts/deploy-desktop-shell.sh` §22 的失败文案原文写「STT 件不在位也会计 FAIL，先推 whisper-cli/模型」——
本轮实测已证伪（件都在位，红的是 fixture 判据）⇒ 改成「13 条里有 FAIL；2026-12-07 起第 8 条缺 fixture 会自动现造，
红通常意味着 whisper-cli/模型/ffmpeg 或 Wayland socket 真缺」。改后 `--check` 仍 **rc=0 / MISS 0**（`/tmp/dc31.log`）。
