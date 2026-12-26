# audioreach-topology #99 本地整改报告（2026-12-26）

> 状态口径：本轮**只读上游 + 本地重建/编译/门禁**；未 push、未改 PR/评论/issue。
> 备料目录：`kernel/audio/drafts/audioreach-topology-99-rework-20261226/`。
> 审计来源：`upstream/reports/inflight-mr-audit-20261226/lane-c-github-and-synthesis.md` §2.2。
> **设备测试（后续独立报告）**：`kernel/audio/reports/audioreach-topology-99-device-20261226.md`
> （证据 `kernel/audio/reports/artifacts/audioreach-topology-99-device-20261226/`）；
> 本报告 §6 的「未上机/未证实」已由该报告更新，摘要见 §8。

## 0. 结论（先数字）

- 现查 PR #99：`open / draft=false / mergeable_state=dirty / rebaseable=false`，head `9f4c0a4596ad`，
  base main `592149f12d16`（ahead=1 / behind=41），0 评论 / 0 review，checks 仅 `DCO success`，
  `Builds` Actions runs = **0**。
- 本地清理分支（/tmp/art99 `rework-99-y700`）：单 commit `8237a66`，2 files / **+74 −0**，基于当前 main
  `592149f`；`git apply --check` 干净 main 通过；`git diff --check` 干净。
- 编译验证：`cmake --build --target topology_Lenovo-Y700-Gen4` **rc=0**（3 条 alsatplg route warning，
  同 SM8750-MTP）；全树 `cmake --build -j8` **rc=0，61 目标全建**；新件 **13268 B /
  sha256 `779a4465…68b6cda`**。旧 PR 内容在 main 上重编 = **18236 B / `c6fffdbc…73eb42`**（= 设备现跑件
  = 仓内 `kernel/audio/scripts/audio-tplg/out/` 件）。
- 门禁 preflight：PR body 草稿 **rc=0 FAIL=0 WARN=4**；ping 草稿 **rc=0 FAIL=0 WARN=4**。
- 待放行外发 4 件（force-push / PR body / ping / CI 确认）全部**未执行**；上机验证已由设备报告补充
  （见 §8：新件 rootfs+card rebind 生效；boot 加载路径未上机）；撤回件状态**未证实**。

## 1. 只读复核（现查事实）

- **分支/冲突**：`git rebase main`（旧 commit 9f4c0a4 → 592149f）在 `CMakeLists.txt` **冲突**
  （main `c63fc87cbb "topology: reorganize board sources into per-SoC directories (#94)"` 改了 TPLGS 邻行）；
  见 `logs/rebase-probe-pr99-on-main.log`。
- **目录约定**：main 根无 `sm8750/`；`CMakeLists.txt` 里 SM8750 两个目标
  （`SM8750-MTP` / `SM8750-QRD`）均 `"sm8550/SM8550-HDK\;…\;qcom/sm8750\;"`；同仓 open PR #100
  把新板文件放 `sm8550/Samsung-Galaxy-Tab-S9.m4`（与 PR #99 同期、维护者可接受形态）。
- **diff 事实（旧 head 9f4c0a4）**：2 文件 +78 −0：`CMakeLists.txt +1`、`sm8750/SM8750-Lenovo-Y700-Gen4.m4` 77 行；
  中文注释在旧文件第 4–9、24 行；MultiMedia2（「备用第二路」）在旧 24–27 行 stream subgraph + 54–57 行
  mixer/route 第二条 FE；commit 只有 `Signed-off-by`，body 有 AI 文字披露但**无 `Assisted-by:` trailer**。
- **CI**：`.github/workflows/ci.yml` = `Builds`（cmd: apt install alsa-utils + cmake build），
  events = `pull_request/push/schedule/workflow_dispatch`；对 9f4c0a4 过滤 `/actions/runs` = **0**；
  `/check-runs` 仅 `DCO success`。对照：同仓 open #100 head `45358327c424` 的 `Builds` run = `action_required`
  （fork 首投需维护者批准），本 PR 连 run 都没有（原因**未证实**：dirty → merge ref 不可建 or 未触发）。
- **本地备料**：`kernel/audio/scripts/audio-tplg/SM8750-Lenovo-Y700-Gen4.m4` 与旧 PR 文件逐字相同；
  `scripts/audio-tplg/out/Lenovo-Y700-Gen4-tplg.bin` = `c6fffdbc…73eb42`；从上游 `993a17d` 用宿主 m4 重展开得
  `.conf sha256 05ca2770…6407ccb3`（与仓内件一致）→ Dec 8 复现链闭合。

## 2. 清理分支（/tmp/art99，未入仓 root）

- 干净克隆 upstream `main@592149f12d16` → 分支 `rework-99-y700`，单 commit
  `8237a665c7ae24d515900b3ad4010b8d112223ab`（2 files，+74 −0）。
- 变更明细：
  1. **落位**：`sm8750/SM8750-Lenovo-Y700-Gen4.m4` → `sm8550/SM8750-Lenovo-Y700-Gen4.m4`；TPLGS 项
     `"sm8550/SM8750-Lenovo-Y700-Gen4\;Lenovo-Y700-Gen4\;qcom/sm8750\;"` 插在 `SM8750-QRD` 之后。
     理由：main 已 per-SoC 重组、SM8750 板复用 `sm8550/SM8550-HDK.m4`（同 #100 先例）；输出路径/固件名不变。
     （若维护者偏好独立 `sm8750/` 目录，仅需移动文件 + 改 TPLGS 首段，已在 ping 草稿里点名请其裁决。）
  2. **删 MultiMedia2 备用路线**：删 `FRONTEND_DAI_MULTIMEDIA2` stream subgraph 与 mixer/route 第二 FE；
     现仅 `MultiMedia1`（播放）/ `MultiMedia3`（采集）。无线下硬件需求，符合 one-thing-only。
  3. **注释英文化**：旧 4–9、24 行中文 → 英文；capture 段头误写的「4x DMIC on the VA macro」改为
     WCD939x 模拟麦；SD1 注释删私有路径 `probe/result/devicetree.dts`。
  4. **commit message**：`topology: qcom: add Lenovo Legion Y700 Gen4 topology`（对齐 main 的
     `topology: qcom: add …`）；正文含 AI 披露段 + `Assisted-by: pi coding agent (LLM)` + `Signed-off-by`。
  5. 无额外格式 churn（CMakeLists 只加 1 行、未动其它板文件）。
- 产物：`0001-topology-qcom-add-Lenovo-Legion-Y700-Gen4-topology.patch`；
  `logs/range-diff.txt`（旧 vs 新 commit 对照）、`logs/apply-check-on-main.txt`（apply rc=0）。

## 3. 构建/静态验证（宿主 cmake + m4 + alsatplg 1.2.15.2）

| 命令 | 结果 |
|---|---|
| `cmake -S /tmp/art99 -B /tmp/art99-build` | rc=0 |
| `cmake --build /tmp/art99-build --target topology_Lenovo-Y700-Gen4` | rc=0；3 条 dapm warning：`undefined sink 'Secondary MI2S Playback'`、`undefined sink 'RX_CODEC_DMA_RX_0 Playback'`、`undefined source 'TX_CODEC_DMA_TX_3 Capture'`（全树普遍现象，含 SM8750-MTP） |
| `cmake --build /tmp/art99-build -j8`（CI 等价全量） | rc=0；61 个目标；全树 dapm warning 与既有板一致 |
| 新件 `build/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin` | 13268 B，`sha256 779a4465b8b6e6aa91c45fd1697417c7c46bd94be0ae98b2b9857c6eb68b6cda`；`.conf sha256 354db301…92492d5` |
| 旧 PR m4（含 MM2）在 main 上重编 | 18236 B，`sha256 c6fffdbc…73eb42` = 设备现跑件；alsatplg 同 3 条 warning |
| 旧件从 `993a17d` 复现 | `.conf sha256 05ca2770…6407ccb3` = 仓内件 |

> 二进制差异来源 = **删 MultiMedia2**（头注释不进二进制）。main 上 `audioreach/tokens.m4` 较 `993a17d` 多
> 15 个 token，但旧 m4 在 main 上重编仍与设备件逐字节相同 ⇒ token 增补不影响该板二进制。

## 4. 门禁 preflight（`upstream-gate check`，本地离线；receipt TTL 4h）

> 设备证据回填后重跑（2026-12-26）：两份 receipt `ttl_until=2026-12-26T08:26:08Z`（生成后 4h），
> 外发前须在 TTL 内重跑（草稿改 1 字节即需重跑，receipt 绑定 `draft_sha256`）。

- `PR-BODY.md`（channel github / kind pr，含 `--dedup-evidence logs/dedup-pr99.json`、
  `--attach-decision "new: …"`）：**rc=0，FAIL=0，WARN=4，SKIP=2**。
  WARN：U4 另起一线说明、U7 长度 51 行/2385 字符（软线 30 行/1200）、U10 正文无 `Fixes/#99`。
  receipt `logs/receipt-pr-body.json`；日志 `logs/preflight-pr-body.log`。
- `PING-COMMENT.md`（channel github / kind reply，同 dedup/attach）：**rc=0，FAIL=0，WARN=3，SKIP=3**。
  WARN：U4、U7 长度 15 行、U10 无 Signed-off-by；U13 SKIP（默认 `mail-style-audit.py` 路径不存在）。
  receipt `logs/receipt-ping.json`；日志 `logs/preflight-ping.log`。
- `upstream-gate dedup --forge github --repo linux-msm/audioreach-topology --keywords "Y700,Lenovo-TB322FC,sm8750,Lenovo Legion"`：
  5 命中（#99 本 PR + #41/#33/#11/#8 均已关且为别的板/工作），`logs/dedup-pr99.json`。
- 描述/评论正文项 U7/U8/U9(披露)/U11(单主题/files=2)/U14/U16/U17/U18/U20/U21/U26 全 PASS。
- 未做：`probe`/`flood`（离线模式跳过 U6/U12）；正式投递前补跑并取 receipt（TTL 绑定草稿哈希）。

## 5. 待用户放行的外发动作（全部未执行）

封装：`PUSH-COMMANDS.sh`（默认退出 2；显式 `AUDIOREACH_99_RELEASE=1` 才执行）；token 读
`~/.config/pi-auto/tokens.env` 的 `GH_TOKEN`（不打印/不落盘）。

1. force-push 覆盖 fork 分支：
   `git -C /tmp/art99 push --force-with-lease=refs/heads/sm8750-lenovo-y700-gen4:9f4c0a4596ad422d3e5d9f1a1a90bac4cb26ee60 https://github.com/xiaquwan1001/audioreach-topology.git rework-99-y700:refs/heads/sm8750-lenovo-y700-gen4`
   （已核 fork 分支现 head = `9f4c0a4…`，lease 可用）。
2. `PATCH https://api.github.com/repos/linux-msm/audioreach-topology/pulls/99`：标题
   `topology: qcom: add Lenovo Legion Y700 Gen4 topology` + body = `PR-BODY.md`。
   *放行前注意*：`PR-BODY.md` 已回填设备实测读数与边界（见 §8）；外发前须在 receipt TTL 4h 内重跑
   `upstream-gate check`（receipt `logs/receipt-pr-body.json` / `logs/receipt-ping.json`）。
3. `POST https://api.github.com/repos/linux-msm/audioreach-topology/issues/99/comments`：body = `PING-COMMENT.md`。
4. CI 确认：push 后 `gh run list -R linux-msm/audioreach-topology --branch sm8750-lenovo-y700-gen4`；
   若 0 run 或 `action_required`：`POST /repos/linux-msm/audioreach-topology/actions/runs/<RUN_ID>/approve`
   仅 owner 权限可批 ⇒ **需维护者点同意**（我方 token 无 upstream 写权限，不得代批）。

## 6. 上机/未证实清单（状态词限定）

| 项 | 状态 | 判据/待办 |
|---|---|---|
| 重编 sha256 对设备 binary | **已上机**（见 §8） | 新件 13268 B / `779a4465…` 经 rootfs 部署 + `snd-sc8280xp` unbind/bind 生效：2 PCM / 129 控件 / MM2 消失 |
| AW88461 真机播放 / 声学；WCD939x 耳机、TX3 模拟麦 | **已上机（AW88461 播放 + vol 0.55 声学）；耳机/TX3 采集未上机** | 裸 ALSA 6/6 rc=0；AW88461 寄存器同 v4 基线；默认 vol 0.18 声学不足（+0.9 dB）；细节见 §8 |
| alsatplg 3 条 dapm route warning 的影响 | **已上机（新 tplg dmesg 无 tplg 失败/underrun/fault；播放通过）** | 仅覆盖已测播放/声学路径；逐条路由切换未穷举 |
| linux-firmware 撤回件是否仍在队列 | **未证实** | `lore.kernel.org` 403、`patchwork.kernel.org` 的 linux-firmware 项目查询返回空（该项目无索引）⇒ 无法判定；PR body 沿用原作者对 Dmitry Baryshkov message-id 的引用 |
| PR #99 旧 head Actions runs=0 的原因 | **未证实** | 可能 dirty/merge ref 不可建 or fork 首投审批；rebase/push 后重看 |
| 落点 `sm8550/` 是否被维护者接受 | **未证实（待维护者口径）** | 已按 #100 先例 + `CMakeLists.txt` 的 `sm8550/SM8550-HDK` 复用；若维护者要独立 `sm8750/`，改动 = 移动文件 + 改 TPLGS 首段 |

## 7. 建议下一步

1. 设备实测已完成并回填（见 §8）；放行前在 receipt TTL 4h 内重跑 gate preflight（`PUSH-COMMANDS.sh` 已带 verify 闸）。
2. 放行 `PUSH-COMMANDS.sh` 步骤 1–3；随后看 CI 是否生成 run，必要时请维护者批准。
3. 维护者若选独立 `sm8750/` 目录，按 ping 里那句调整路径再推。

## 8. 设备测试回填（2026-12-26，详见设备报告）

设备报告指针：`kernel/audio/reports/audioreach-topology-99-device-20261226.md`；证据目录
`kernel/audio/reports/artifacts/audioreach-topology-99-device-20261226/`。

已回填到 `PR-BODY.md` / `PING-COMMENT.md` / `README.md` / `PUSH-COMMANDS.sh` 的实机读数：

- 新件：13268 B，sha256 `779a4465b8b6e6aa91c45fd1697417c7c46bd94be0ae98b2b9857c6eb68b6cda`（与 §3 构建产物一致）；
  设备当前 boot 件（stock）仍为 18236 B / `c6fffdbc…73eb42`。
- 生效路径：只改 rootfs `/lib/firmware` + 重启**不生效**（声卡在 initramfs `t=6.47 s` probe、`switch_root` `t=8.07 s`）；
  实测路径为 rootfs 新件 + `snd-sc8280xp` unbind/bind（先停 PipeWire）⇒ 新 tplg 生效：
  **2 PCM**（MultiMedia2 消失）、mixer **130→129**；裸 ALSA playback cold/hot rc=0、重复 **6/6 rc=0**；
  播放中 AW88461 寄存器 `SYSST=0x0315` / `SYSCTRL=0x7240` 与 v4 上机 PASS 读数一致；
  dmesg 无 tplg 失败 / underrun / amplifier fault。
- 声学：`audio-path-verdict.sh --go`，默认 vol 0.18 `digital_ok=1 acoustic_ok=0`（+0.9 dB < 3 dB 门）；
  临时 vol 0.55 `digital_ok=1 acoustic_ok=1`（+15.9 dB、band 0.98、clip 0），已还原 vol 0.18。
- 未证实 / 边界：默认音量下声学不足判；sink 静音阴性对照 `mute_ctrl_ok=0` 在 stock tplg A/B 同样失败
  ⇒ 既有环境行为，非新件引入；TX3 模拟麦未直测（仅经 PipeWire/UCM 麦克风路径间接确认）；耳机 HPH /
  RX_CODEC 路由未上机；boot 加载路径（initramfs 内件）持久生效未上机（需写 boot 槽，本轮授权外）；
  新 tplg 多出 `RX_CODEC_DMA_RX_0 Audio Mixer MultiMedia1`（numid=61），stock 控制表未见 RX_CODEC 控件，原因未查。
- 方法备注：`audio-path-verdict.sh` 无执行位需 `bash` 调用；宿主 `device-ctl ssh` 默认 `S_TIMEOUT=10s`
  截断长命令（`S_TIMEOUT=300` 重跑 6/6 通过，非设备/内核卡死）。
- 恢复：stock `c6fffdbc…`/18236 B 已原子还原并读回校验，重启后回归 **3 PCM / 130 控件**；残留 0、
  `systemctl --failed`=0、sink vol 0.18 未静音。
- 旧草稿声称核对：旧 PR body（`remote-pr99-20261226.json` 快照）的「hash matches the binary currently
  running on the device」描述的是旧件 `c6fffdbc…`（= 设备现 boot stock 件）；新清理件 `779a4465…`
  不同，已在 `PR-BODY.md` 分开写两个 hash 并写明新件实测路径与未证实边界。
