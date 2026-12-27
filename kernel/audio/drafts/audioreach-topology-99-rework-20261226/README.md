# audioreach-topology #99 rework — 本地清理备料（2026-12-26；2026-12-27 已外发）

> **2026-12-27 实际外发**：用户已推送 head `8237a66` 并按精简规范改发 PR 正文/评论；本目录 `PR-BODY.md`、`PING-COMMENT.md` 是投前旧稿，实际回读文本见 `SENT.md`。

> 编写时仅本地产物；**2026-12-27 已 push head `8237a66` 并按精简规范更新 PR 正文/评论（实际回读见 `SENT.md`）**。设备测试已由独立报告完成并回填本目录；
> 测试后设备已还原 stock（未留设备改动）。
> 上游 PR：`linux-msm/audioreach-topology#99`（open, ready），fork 分支
> `xiaquwan1001:sm8750-lenovo-y700-gen4`（head `9f4c0a4596ad`，父 `993a17dcb6`，2026-09-18）。
> 主报告：`kernel/audio/reports/audioreach-topology-99-rework-20261226.md`；
> 设备测试报告：`kernel/audio/reports/audioreach-topology-99-device-20261226.md`。

## 现状（2026-12-26 现查，`remote-pr99-20261226.json`）

- PR #99：`open / draft=false / mergeable=false / mergeable_state=dirty / rebaseable=false`；
  base `main` = `592149f12d16`；head `9f4c0a4596ad`；commits=1，+78/−0，2 文件；
  **0 评论 / 0 review**；checks 仅 `DCO: success`；`Builds` Actions runs = **0**。
- `git rebase main`（旧 commit 9f4c0a4 直接 rebase 到 592149f）：
  **CMakeLists.txt 冲突**（main 的 `c63fc87` per-SoC 重组改动了 TPLGS 邻行）。`logs/rebase-probe-pr99-on-main.log`。
- main 已无根 `sm8750/` 目录；SM8750 目标在 `CMakeLists.txt` 里复用 `sm8550/SM8550-HDK.m4`
  （`SM8750-MTP` / `SM8750-QRD`）；同仓 #100 把新板文件放 `sm8550/Samsung-Galaxy-Tab-S9.m4`。

## 重建结果（/tmp/art99 分支 `rework-99-y700`，commit `8237a66`）

干净克隆 `https://github.com/linux-msm/audioreach-topology`（main `592149f12d16`）→ 分支
`rework-99-y700`，单 commit `8237a665c7ae24d515900b3ad4010b8d112223ab`，
2 files，+74/−0（`CMakeLists.txt` +1 行，新增 `sm8550/SM8750-Lenovo-Y700-Gen4.m4` 73 行）。

改动（对照旧 PR 的 2 文件 / +78）：

1. **落位改 `sm8750/` → `sm8550/`**：与 main 的 per-SoC 布局及 #100 一致（SM8750 板基准模板在
   `sm8550/`）；`TPLGS` 项随之写成 `"sm8550/SM8750-Lenovo-Y700-Gen4\;Lenovo-Y700-Gen4\;qcom/sm8750\;"`，
   并插到 `SM8750-QRD` 之后（同 SoC 组）。输出名/固件路径不变（`qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin`）。
2. **删 MultiMedia2 备用路线**：删掉 `FRONTEND_DAI_MULTIMEDIA2` 的 stream subgraph（旧行 24–27）及
   mixer/route 里的第二条 FE；现 `STREAM_DEVICE_PLAYBACK_MIXER/ROUTE` 只列 `MultiMedia1`、
   `stream0.logger1`（无线下硬件需求，按「one thing only」删）。
3. **中文注释全改英文**（旧 4–9、24 行）；顺手把两处会误导/私有的注释改成事实：
   capture 段头原写「4x DMIC on the VA macro」改为 WCD939x 模拟麦（与段尾「no DMIC」不矛盾）；
   SD1 注释里删掉私有路径 `probe/result/devicetree.dts`。
4. **commit message**：改 `topology: qcom: add Lenovo Legion Y700 Gen4 topology`（对齐 main 的
   `topology: qcom: add ...` 惯例），含正文 AI 披露段 + `Assisted-by: pi coding agent (LLM)` +
   `Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`（`-s` 生成）。
5. 无其它格式 churn（未改 `CMakeLists.txt` 其它行、未重排既有板文件）。

`git apply --check` 在干净 main 上通过（`logs/apply-check-on-main.txt`）；`git diff --check` 无空白错误；
`logs/range-diff.txt` 留 `993a17d..pr99` vs `main..rework-99-y700` 对照。

## 构建/验证（宿主，cmake 3.x + m4 + alsatplg 1.2.15.2）

| 项 | 结果 | 日志 |
|---|---|---|
| `cmake -S /tmp/art99 -B /tmp/art99-build` | rc=0 | `logs/art99-build-configure.log` |
| `cmake --build /tmp/art99-build --target topology_Lenovo-Y700-Gen4` | rc=0；alsatplg 3 条 `undefined sink/source widget` route warning（同 SM8750-MTP） | `logs/art99-build-target.log` |
| 全树 `cmake --build /tmp/art99-build -j8`（CI 等价） | rc=0；61 个目标全建（60 个 tplg + topologies） | `logs/art99-build-all.log` |
| 新件 `Lenovo-Y700-Gen4-tplg.bin` | **13268 B**，`sha256 779a4465b8b6e6aa91c45fd1697417c7c46bd94be0ae98b2b9857c6eb68b6cda` | `logs/artifacts-sha256.txt` |
| 旧 PR 的 m4（含 MM2）在 main 上重编 | 18236 B，`sha256 c6fffdbc…73eb42` = **设备现跑件 / 仓内 `kernel/audio/scripts/audio-tplg/out/` 件** | 同上 |
| 旧件从 `993a17d` 复现 | `.conf sha256 05ca2770…6407ccb3` 与仓内件逐字节相同 | 同上 |

> 新件与设备现跑件不同是预期：差在**删掉 MultiMedia2**（头注释改动不进二进制）。

## 设备测试回填（2026-12-26，报告 `kernel/audio/reports/audioreach-topology-99-device-20261226.md`）

证据目录：`kernel/audio/reports/artifacts/audioreach-topology-99-device-20261226/`。

- **新件上机**：13268 B / `779a4465…` 经 `device-ctl put` 到设备 rootfs `/lib/firmware/qcom/sm8750/`，
  停 PipeWire 后 `snd-sc8280xp` unbind/bind 使新 tplg 生效：card **2 PCM**（`MultiMedia1 Playback` /
  `MultiMedia3 Capture`，**MultiMedia2 消失**）、mixer **129** 控件（原 130）。
- **裸 ALSA**：`audio-alsa-init playback` + cold/hot `aplay -D hw:0,0` rc=0；后台循环 **6/6 rc=0**（每次 4 s）。
  播放中 AW88461 寄存器 `SYSST=0x0315`、`SYSCTRL=0x7240`，与 v4 上机 PASS 读数逐值一致；dmesg 无
  tplg 加载失败 / underrun / amplifier fault。
- **声学**（`audio-path-verdict.sh --go`，PipeWire/UCM 默认 sink）：默认 vol 0.18 `digital_ok=1
  acoustic_ok=0`（+0.9 dB < 3 dB 门）；临时 vol 0.55 `digital_ok=1 acoustic_ok=1`（+15.9 dB、band 0.98、
  clip 0），跑完已还原 vol 0.18。
- **未证实 / 边界**：默认音量下声学不足判；sink 静音阴性对照 `mute_ctrl_ok=0` 在 stock tplg A/B 同样失败
  ⇒ 既有环境行为，非本件引入；TX3 模拟麦未直测（仅经 PipeWire/UCM 麦克风路径间接确认收音）；耳机 HPH /
  RX_CODEC 路由未上机；新 tplg 多出 `RX_CODEC_DMA_RX_0 Audio Mixer MultiMedia1`（numid=61），stock 控制表
  未见 RX_CODEC 控件，原因未查（仅观测）。
- **测试方法备注**：`audio-path-verdict.sh` 无执行位，需 `bash` 调用；宿主 `device-ctl ssh` 默认
  `S_TIMEOUT=10s` 会截断长命令（改用 `S_TIMEOUT=300` 后 6/6 通过，非设备/内核卡死）。
- **部署要求（重要）**：声卡在 initramfs `t=6.47 s` probe，`switch_root` 在 `t=8.07 s` ⇒ 开机加载的 tplg
  来自 boot 镜像内嵌 initramfs 的 `/lib/firmware`；**只改 rootfs + 重启不生效**（实测仍 3 PCM/130 控件旧 tplg）。
  本目录的验证路径是 rootfs 新件 + card rebind；boot 加载路径持久生效**未上机**（需改 boot 镜像 initramfs =
  写 boot 槽，本轮授权外）。
- **恢复与收尾**：stock `c6fffdbc…`/18236 B 已原子还原并读回校验，重启后回归 **3 PCM / 130 控件**；
  设备 `/tmp`、`/dev/shm` 与备份目录无残留，`systemctl --failed`=0。
- **旧草稿声称核对**：旧 PR body（`remote-pr99-20261226.json` 快照）称「旧件 hash matches the binary
  currently running on the device」——该件确为设备现 boot 的 stock `c6fffdbc…` 18236 B；新清理件
  `779a4465…` 13268 B 与之不同（删 MM2），不能沿用该句。新件已实测，但仅在 rootfs + card rebind 路径，
  开机加载件（initramfs）未换。旧 body 对 RX_CODEC 耳机 / TX3 采集的「可用」声称未经本轮设备测试重测，
  新草稿已改为未重测声明。

## 门禁 preflight（本地 `upstream-gate check`，未发；receipt TTL 4h）

- PR body 草稿 `PR-BODY.md`：channel github/kind pr → **rc=0 FAIL=0 WARN=4 SKIP=2**
  （WARN = U4 attach-decision 说明另起一线、U7 长度 51 行/2385 字符超软线、U10 无 Fixes/#99）；
  receipt `logs/receipt-pr-body.json`（`ttl_until=2026-12-26T08:26:08Z`），日志 `logs/preflight-pr-body.log`。
- ping 草稿 `PING-COMMENT.md`：channel github/kind reply → **rc=0 FAIL=0 WARN=3 SKIP=3**
  （WARN = U4、U7 15 行、U10 无 Signed-off-by；U13 SKIP 因默认 mail-style-audit 路径不存在）；
  receipt `logs/receipt-ping.json`（`ttl_until=2026-12-26T08:26:08Z`），日志 `logs/preflight-ping.log`。
- dedup 证据 `logs/dedup-pr99.json`（5 命中：本 PR + 4 条已关 PR）。
- **外发前重跑**：receipt 绑定草稿 sha256 且 TTL 4h，过期或改 1 字节都须重跑 `upstream-gate check`
  （`PUSH-COMMANDS.sh` 放行分支带 `upstream-gate verify` 闸）；`--offline` 未核通道可用性/24h 刷屏，
  正式投递前补 `probe`/`flood`。

## 待用户放行的外发（均未执行）

见 `PUSH-COMMANDS.sh`（默认打印说明并退出 2；须显式 `AUDIOREACH_99_RELEASE=1` 才执行）：

1. force-push 覆盖 fork 的 `sm8750-lenovo-y700-gen4`：
   `git -C /tmp/art99 push --force-with-lease=refs/heads/sm8750-lenovo-y700-gen4:9f4c0a4596ad422d3e5d9f1a1a90bac4cb26ee60 https://github.com/xiaquwan1001/audioreach-topology.git rework-99-y700:refs/heads/sm8750-lenovo-y700-gen4`
2. `PATCH /repos/linux-msm/audioreach-topology/pulls/99` 更新标题 + body（`PR-BODY.md`）。
   **注意**：`PR-BODY.md` 已回填设备实测读数（新 13268 B 在 rootfs + card rebind 路径生效；默认音量
   声学不足、静音负对照既有失败、initramfs 部署要求、耳机/TX3 未重测均已如实写明）。
   外发前 receipt 须在 4h TTL 内重跑。
3. `POST /repos/linux-msm/audioreach-topology/issues/99/comments` 发 ping（`PING-COMMENT.md`）。
4. CI：push 后看 `Builds`（`.github/workflows/ci.yml`，on `pull_request`）是否生成 run；
   旧 head 0 run 的原因**未证实**；若 `action_required` 需维护者批准（`POST .../actions/runs/<id>/approve`，需 owner 权限，我方无权）。

## 文件

| 文件 | 作用 |
|---|---|
| `0001-topology-qcom-add-Lenovo-Legion-Y700-Gen4-topology.patch` | 清理后的单补丁（`git format-patch`） |
| `PR-BODY.md` | PR body 更新草稿（英文，含 Assisted-by + Signed-off-by） |
| `PING-COMMENT.md` | PR 英文 ping 草稿 |
| `PUSH-COMMANDS.sh` | 待用户放行的 push/API 命令封装（默认拒绝执行） |
| `remote-pr99-20261226.json` | 现查 PR #99 API 原始状态 |
| `logs/` | 构建、冲突探针、range-diff、sha256、preflight 日志与 receipt（TTL 4h）、dedup 证据 |
| `SHA256SUMS` | 上述文件哈希 |
