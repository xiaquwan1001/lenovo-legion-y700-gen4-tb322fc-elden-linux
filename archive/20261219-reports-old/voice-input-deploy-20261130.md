# 语音输入链正式落位设备 + 桌面入口首跑 —— 报告（2026-11-30）

> 任务：把 `elden-voice-input` 两件从仓内落到设备 `/usr/local/bin` + `/usr/share/applications`，
> `update-desktop-database` 后用**桌面入口本身**跑通链，并给出磁盘口径。
> 上一轮（`archive/20261219-reports-old/voice-input-e2e-20261130.md`）只写了设备 `/tmp`，本轮做正式落位。
> 证据目录：`reports/artifacts/voice-input-deploy-20261130/`（每条命令原始输出）。
> **未重启、未换内核、未改音频服务/OSK/phoc/会话**；设备写面 = 两件 + `/var/lib/elden/voice/`。

---

## 0. 一句话结论

**落位完成 + 桌面入口首跑 PASS**：§22 `--check` 由 **4 MISS → 0 MISS**（4 ok），设备 `--selftest` **13/13**，
`gtk-launch elden-voice-input` 真跑一格（录 6 s 自动停 → 静音门 → STT → 注入）**墙钟 12.56 s**，
剪贴板读回与转写逐字一致；设备本地 fixture e2e **PASS**（STT=6050 / XFER=5540 / INJECT=1158 ms）。
落位过程实测出**两个仓侧缺陷**（§22 的 su 引号 bug、`pw-record` 无时长会永远录）——按总管放行各改 1 处，均已复验。
**仍有一处设计级问题未解**：静音门 −40 dB 挡不住真实房间底噪（实测 −15…−37.9 dB）⇒ 安静环境下网格入口会「录 6 s → 幻觉一句 → 上屏」（§5）。

---

## 1. 落位（设备写面，逐条对齐 `deploy-desktop-shell.sh` §22）

| 步 | 命令 | 结果 |
|---|---|---|
| 1 | `scp …/extra/usr/local/bin/elden-voice-input root@…:/usr/local/bin/` + `chmod 755` | 6 604 B / 7 055 B（改动后） |
| 2 | `scp …/extra/usr/share/applications/elden-voice-input.desktop root@…:/usr/share/applications/` + `chmod 644` | 517 B |
| 3 | `update-desktop-database /usr/share/applications` | **UDD=0** |
| 4 | sha256 对账（仓内 vs 设备） | bin `dc6783c6512c4ce3…`＝设备一致；desktop `5d264476870367eb…`＝设备一致 |
| 5 | 模型目录 `/var/lib/elden/voice/`（`install -d -m 755`） | `whisper-cli` 2 826 744 B、`model.bin` 190 085 487 B、`fixture-zh1.wav` 177 572 B |

**为什么模型放 `/var/lib/elden/voice/` 而不是 `/usr/local/share/`**：`elden-voice-input` 自己的注释与
`--selftest` 第 4/5 条写死的回退路径就是 `/var/lib/elden/voice/{whisper-cli,model.bin}`（"正式部署应放…"）；
放这里 = 与件内既有约定一致、`/usr/local/share` 未被任何判据引用。**`/tmp` 不是可接受的落位点**：本机 `/tmp` 是
tmpfs ⇒ 190 MB 模型吃的是**内存**且重启即失（见 §4）。

未跑整脚本真跑模式（那会重跑 §1–§23 的 apt/配置写入，超出本轮边界）；按 §22 写明的手工步等价执行
（`reports/artifacts/voice-input-deploy-20261130/22-install.log`）。

---

## 2. 判据（前后数字）

### 2.1 §22 `--check`

| 时刻 | §22 段 | 全脚本 |
|---|---|---|
| 部署前 | **4 MISS**（两件"缺"、desktop validate ok、selftest 红） | MISS=5 |
| 落位后、改 §22 前 | 3 ok / **1 MISS**（只剩 selftest —— §3 的 su bug） | MISS=3 |
| 改 §22 + 重新部署后 | **4 ok / 0 MISS** | MISS=2（均为既有、与本任务无关） |

最终原文（`22-check-final.log`）：

```
== 22) 语音输入一键入口（elden-voice-input + .desktop）==
  ok    elden-voice-input 与仓内一致（/usr/local/bin/elden-voice-input）
  ok    elden-voice-input.desktop 与仓内一致
  ok    .desktop 语法合法（desktop-file-validate）
  ok    设备上 --selftest 绿（PASS (13 checks)）
```

剩余 2 条 MISS（`grep MISS`）：`A/B mark-successful 未就绪`（脚本 sha 漂移，另一 lane）、`RIME 候选后端未就绪`——**与本任务无交集**。

### 2.2 设备 `--selftest` = 13/13

三种调用形态都绿（`selftest.log` / `run-branch-selftest.log` / `cleanup-final.log`）：
root 直跑 `RESULT PASS (13 checks)`；`su -l xuqianhui1001 -c '/usr/local/bin/elden-voice-input --selftest'` 同；
清掉 `/tmp` 引擎件后重跑仍 13/13（第 4/5 条走 `/var/lib/elden/voice/` 回退，`disk.log` 为证）。

### 2.3 桌面入口识别

- 设备 `desktop-file-validate /usr/share/applications/elden-voice-input.desktop` → **DFV=0**
- `gio info` 能按 URI/本地路径解析该件（`desktop-entry.log`）
- `gtk-launch elden-voice-input` → **真的把 Exec 拉起来了**（打印 `voice-input: 录音 6s…`），这是"应用网格识别"的硬证据；
  `update-desktop-database` rc=0 已把 `mimeinfo.cache` 刷新。

### 2.4 桌面入口真跑（`gtk-launch`，无 `--wav`，默认 6 s）

```
voice-input: 录音 6s（pw-record 16 kHz 单声道）…
voice-input: silence-gate: max_volume=-37.9（阈值 -40 dB）⇒ 有语音
voice-input: STT: [(字幕製作:貝爾)]
voice-input: 已注入剪贴板并 Ctrl+V 到当前焦点
gtk-launch 全链 墙钟 = 12562 ms ；wl-paste 读回 = (字幕製作:貝爾) —— 与转写逐字一致
录音文件 duration=4.776875 s（timeout 6 s 到点自动停；差的 ~1.2 s 是 pw-record 建流启动开销）
```

⚠️ 这次转写内容本身是**幻觉**（房里没人说话）——正是 §5 的设计问题，不是链路故障；链路（录音→门→STT→注入→读回）全通。

### 2.5 设备本地 fixture 端到端（`voice-stt.sh e2e --device-local --wav …/zh1_16k.wav`）

```
silence-gate: max_volume=-1.5 (阈值 -40 dB) ⇒ 有语音
STT: [欢迎大家来体验打磨院推出的语音识别模型]
TIMING ms: STT=6050 XFER=5540 INJECT=1158
CLIPBOARD OK: [欢迎大家来体验打磨院推出的语音识别模型]
E2E VERIFY: PASS
```

RTF = 6.050 / 5.5 s ≈ **1.10**（上轮 1.15，同量级）；XFER 5.54 s 仍是 185 MB 模型过 USB 的主导项。
读回文本与上轮完全一致（同音字差 4/20 已在上一轮判为可接受）。

---

## 3. 落位过程实测出的两个仓侧缺陷（已按总管放行修复并复验）

### A. §22 的 selftest 命令行引号 bug ⇒ `--check` 永远 MISS

裸写 `su -l <u> -c /usr/local/bin/elden-voice-input --selftest` 时，**`--selftest` 被 su 当成自己的选项**，
设备侧固定报（`/tmp/voice-st.log` 原文）：

```
su: 未识别的选项 "--selftest"
Try 'su --help' for more information.
```

⇒ 这一条**与部署无关、永远红**。修法与 §23 一致（命令串整体引起来）：

```diff
-		if "${SSH[@]}" 'su -l '$DEV_USER' -c /usr/local/bin/elden-voice-input --selftest >/tmp/voice-st.log 2>&1'; then
+		# ★2026-11-30 实修：命令串必须整体引起来（同 §23 写法）…
+		if "${SSH[@]}" "su -l $DEV_USER -c '/usr/local/bin/elden-voice-input --selftest' >/tmp/voice-st.log 2>&1"; then
...
-		"${SSH[@]}" "su -l $DEV_USER -c /usr/local/bin/elden-voice-input --selftest >/tmp/voice-st.log 2>&1" \
+		"${SSH[@]}" "su -l $DEV_USER -c '/usr/local/bin/elden-voice-input --selftest' >/tmp/voice-st.log 2>&1" \
```

复验：修后 `--check` §22 = 0 MISS；真跑分支那行单独手跑 `RUN_BRANCH_RC=0` + `RESULT PASS (13 checks)`。

### B. 件的默认录音路径会**永远录下去**（桌面入口挂死）

`cmd_run` 原本直跑 `pw-record`；本机 `pw-record --help` **没有任何时长/`--duration` 选项** ⇒ 不会自己停。
`gtk-launch` 实测：拉起后 **315 s / 10 090 792 B 仍在跑**（`desktop-entry-hang.log`），进程被 kill 前一直增长；
即"点了网格图标 → 一直录 → 永不 STT / 永不注入"，且写的是 **tmpfs 内存**。

```diff
-		pw-record --rate 16000 --channels 1 --format s16 "$WAV" || fail "pw-record 失败"
+		# pw-record 没有 --duration/时长选项（设备实测）⇒ 裸跑会永远录下去（2026-11-30 实测 315 s / 10 MB 仍在跑）
+		# timeout 到点 SIGTERM 的 rc=124 = 正常录满，不算失败；其余 rc 才算失败。
+		timeout "$REC_SEC" pw-record --rate 16000 --channels 1 --format s16 "$WAV"
+		_rc=$?
+		[ "$_rc" = 0 ] || [ "$_rc" = 124 ] || fail "pw-record 失败（rc=$_rc）"
+		[ -s "$WAV" ] || fail "录音为空（$WAV）"
```

`REC_SEC` 默认 6、仍由 `VOICE_INPUT_SECONDS` 覆盖（原有行为不变）。复验：见 §2.4——`gtk-launch` 全链 12.56 s 结束、
录音 4.78 s 有效、注入与读回一致。

两处改动使 `git diff --stat` **只有这两个文件**（12 insertions / 3 deletions）；`bash -n` / `sh -n` 均通过；
`scripts/doctor/22-desktop-chain.py` 静态门仍 PASS（5/5 反作弊自检）。

---

## 4. 磁盘口径（设备侧实测 `du -sh`）

| 件 | 路径 | du | 字节 | 可回收？ |
|---|---|---|---|---|
| whisper-cli（aarch64） | `/var/lib/elden/voice/whisper-cli` | 2.7M | 2 826 744 | 否（运行必需） |
| 模型 ggml-small-q5_1 | `/var/lib/elden/voice/model.bin` | 182M | 190 085 487 | 否（运行必需；换 base(148 MB) 可省 ~40 MB，RTF≈0.5×） |
| fixture wav | `/var/lib/elden/voice/fixture-zh1.wav` | 176K | 177 572 | 是（仅为无人复验留档） |
| **合计持久占用** | `/var/lib/elden/voice` | **185M** | — | 设备 `/` 现 30G/190G 用、**153G 可用** ⇒ 可接受 |
| `elden-voice-input` | `/usr/local/bin/` | 8.0K | 6 604 | 26 KB 级，无关紧要 |
| `.desktop` | `/usr/share/applications/` | 4.0K | 517 | 同上 |
| **`/tmp` 影子副本**（因件默认路径只认 `/tmp`） | `/tmp/voice-{whisper-cli,model.bin,stt-fixture.wav}` | **185M（tmpfs = 内存！）** | — | 清掉即释放 **184 MB RAM**（实测 `/tmp` 295M → 110M） |

结论：**模型与引擎件的持久副本放 `/var/lib/elden/voice/`（185 MB，`/` 上可接受）；`/tmp` 那份是"当前件默认路径"的临时影子，属可回收内存**。
本轮已清掉 `/tmp` 的测试残留（`voice-input.wav`、`voice-st.log`、`sil3.wav` 等），只留引擎影子副本 + fixture
（前者为让"出厂默认路径"的网格入口今天可用，后者是 selftest 第 8 条的唯一输入）；清后 `df -h /tmp` = `7.3G 295M 7.0G 4%`、
无 `pw-record`/`whisper-cli`/`wl-copy`/`ydotool` 残留进程（`ps -eo comm | grep -cx` 全 0）。

---

## 5. 设计与上游：静音门 −40 dB 挡不住真实房间底噪（**未改，待另派**）

实测（同一台机器、同一麦克风、房间里**没人说话**）：

| 样本 | `max_volume` | 门（< −40 dB 才拦） | whisper 输出 |
|---|---|---|---|
| `ffmpeg anullsrc` 数字静音 3 s | **−91.0 dB** | 拦住（exit 2） | 不转写 |
| 真机底噪 4 s（第一次） | **−15.0 dB** | **放行** | `字幕製作:貝爾`（字幕致谢幻觉） |
| 真机底噪 4 s（第二次） | **−29.0 dB** | **放行** | `(字幕製作:貝爾)` |
| 网格入口首跑 6 s | **−37.9 dB** | **勉强放行** | `(字幕製作:貝爾)` |
| fixture 真语音 | −1.5 dB | 放行 | 正确中文 |

⇒ 阈值 −40 dB 只等于"数字静音"；本机 `alsa_input…HiFi__Mic__source` 在安静房间就有 −15…−38 dB，
**网格入口在无人说话时会稳定幻觉一句并粘进当前输入框**（本轮 gtk-launch 两次都是这个现象）。
建议（都不在本轮改动范围内，交总管另派）：
① 首帧/静音标定——启动时先测 0.5 s 底噪，阈值取"底噪 + Δ"（如 +8 dB）而非绝对值；
② 用 whisper.cpp `--vad`（本构建已编出 `whisper-vad-speech-segments`）做语音存在判据，与能量门串联；
③ 能量门改判"语音段占比"（`astats`/`silencedetect` 的有声时长阈值），而非整段 `max_volume`；
④ 结果可信度门：`whisper-cli` 的 `--no-timestamps` 之外的输出置信度 / 已知幻觉黑名单（`字幕製作`、`哦`、`請不吝點贊` 等）；
⑤ 交互兜底：注入前在屏上给一句预览（或 `--dry-run` 式二次确认），而不是直接 Ctrl+V。

同时实测到的两条**已知不适**（记入报告，不新建 PITFALLS 编号，父代理统一收口）：

1. **`wl-clipboard 2.2.1-2` 的 `--paste-once` 在本机立即退出且不服务任何 paste**（fork/`--foreground`/后台均复现）；
   普通 `wl-copy` fork 常驻正常。脚本已统一改用普通 `wl-copy` + 收尾 `wl-copy --clear`。
   附带运维坑：`wl-copy` 守护会继承调用方 stdout ⇒ **经 ssh 跑 `gtk-launch` 时 ssh 永远等不到 EOF**（本轮实测卡到 400 s 超时才收；判据改法 = 落 `/tmp` 日志 + 轮询）。
2. **`su -l` 登录环境给 `WAYLAND_DISPLAY=wayland-1`，实际 socket 是 `wayland-0`** ⇒ 必须显式覆盖，否则
   `wl-copy`/`wl-paste` 报 "Nothing is copied"。件内 `WL=${VOICE_INPUT_WL:-wayland-0}`、`voice-stt.sh` 的 `DEVENV` 都已固化。

---

## 6. 残余风险 / 未解

1. **重启后网格入口会退化（未解，需第三条一行改动）**：件的 `BIN`/`MODEL` 默认硬指向 `/tmp/voice-*`，
   `/tmp` 是 tmpfs，重启即空 ⇒ 默认路径下 `stt()` 直接 `fail "whisper-cli 不在位（/tmp/voice-whisper-cli）"`。
   同理 `--selftest` 第 8 条只认 `/tmp/voice-stt-fixture.wav|voice-input.wav` ⇒ 重启后 selftest 12/13、§22 重新变红。
   建议（本轮**未**改，超出放行范围）：默认值改 `/var/lib/elden/voice/whisper-cli`、`/var/lib/elden/voice/model.bin`；
   第 8 条把 `/var/lib/elden/voice/fixture-*.wav` 也纳入（该文件已放好）。改完还能省掉 `/tmp` 那 185 MB 内存影子。
2. **真实房间底噪会幻觉上屏**（§5）：设计问题，未动阈值/未加过滤。
3. **网格入口在 `droidloom`（Android 容器）内应用的上屏仍未实测**（需真人聚焦，11-29 已列）。
4. **`timeout 6s` 里有效音频只有 ~4.78 s**（pw-record 建流 ~1.2 s）⇒ 6 s 档实际可听窗口偏短；如要 6 s 有效语音，需 `timeout $((REC_SEC+2))` + 裁剪。
5. **未跑 `scripts/trial.sh` record**：本轮是用户态落位、**未重启未换内核**，`--reset por|cold|warm` 无变量可声明，
   按"无 reset 类型即不适用"处理；证据以 `reports/artifacts/voice-input-deploy-20261130/*.log` 为准。
6. **仓内另有 lane 未收口**：本轮 `scripts/check-doctor.sh` 是 `FAIL=4`（§24 `scripts/README.md` 过期、§31 `reports/README.md` 过期、§33 孤儿 2 篇），
   全部来自另一 lane 的 `scripts/deploy-haptic-sound.sh`、`reports/comm-track-20261130-e.md`、`archive/20261219-reports-old/haptic-sound-fix-20261130.md`，
   与本轮两处改动无关（§24 的门是"新增脚本"对账，不是内容哈希）。

---

## 7. 回滚

```sh
# 设备侧（件 + 桌面入口 + 模型目录，一条一条跑）
ssh root@192.168.7.1 'rm -f /usr/local/bin/elden-voice-input'
ssh root@192.168.7.1 'rm -f /usr/share/applications/elden-voice-input.desktop'
ssh root@192.168.7.1 'update-desktop-database /usr/share/applications'
ssh root@192.168.7.1 'rm -rf /var/lib/elden/voice'            # 185 MB；只想省空间可只删 model.bin
ssh root@192.168.7.1 'rm -f /tmp/voice-whisper-cli /tmp/voice-model.bin /tmp/voice-stt-fixture.wav'
# 仓内（本轮两个文件）
git checkout -- scripts/deploy-desktop-shell.sh packaging/elden-userland/extra/usr/local/bin/elden-voice-input
```

## 8. 复现（最小集）

```sh
scripts/device-lock.sh bash -c 'scripts/deploy-desktop-shell.sh --check' | sed -n '/== 22)/,/== 23)/p'
ssh root@192.168.7.1 "su -l xuqianhui1001 -c '/usr/local/bin/elden-voice-input --selftest'" | tail -2
tools/voice-stt/voice-stt.sh e2e --wav build/voice-20261129/wav/zh1_16k.wav --device-local
ssh root@192.168.7.1 "su -l xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 gtk-launch elden-voice-input' >/tmp/grid.log 2>&1 & sleep 14; cat /tmp/grid.log"
du -sh /var/lib/elden/voice; df -h /tmp
```

## 9. 证据清单

`reports/artifacts/voice-input-deploy-20261130/`：`22-check-before.log`（4 MISS）、`22-check-after.log`（落位后 1 MISS＝su bug）、`22-install.log`、`model-install.log`、
`selftest.log`（13/13 两种形态）、`desktop-entry.log`（validate + gio + gtk-launch 首跑）、`desktop-entry-hang.log`（pw-record 315 s 不退出）、
`entry-fixture.log`（默认/持久 env + 静音门 exit 2）、`disk.log`（du + /tmp 清理 + 回退自检）、`e2e-device-local.log`（三段耗时）、
`rootcause.log`（su 报错原文 + timeout 对照）、`ambient-gate.log`（底噪 −15 dB → 幻觉）、`redeploy.log`（sha 对账）、
`grid-launch-after-fix.log`（修后 gtk-launch 12.56 s 全链）、`run-branch-selftest.log`、`22-check-final.log`（0 MISS）、
`cleanup-final.log`（进程/df/selftest）、`check-doctor.log`。
