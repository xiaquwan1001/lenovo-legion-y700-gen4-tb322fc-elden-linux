# droidloom#100 评估（第五十二轮 lane B，2026-12-08）

> 只读、零外发、零设备。读数来源 = GitHub API（`gh api`，默认代理，`timeout -k`）+ 仓内既有读数
> （`TASKS/next/T69.md`/`T70.md`、`archive/20261219-reports-old/t69-gpu-rc4-replay-20261203.md`、`archive/20261219-reports-old/driver-gap-device-audit-20261127.md`、
> `archive/20261219-reports-old/gpu-chipid-recheck-20261129.md`、`out/droidloom-59/`、`out/droidloom-r28-20261206/`）+ 本地源码树
> （`build/droidloom-61-src`、`build/replay-20261129/pristine-7.3.6`、`/tmp/w740` = upstream 7.4-rc5 快照）。

## §1 issue #100 读数（2026-12-08 现查）

| 项 | 值 |
|---|---|
| 标题 | `droidloom: recognise the mainline `adreno` GPU driver` |
| state | **open**（`status.name = Backlog`，无 label、无 assignee、无 milestone） |
| 评论数 | **0**（`comments: 0`，`/comments` 返回 `[]`） |
| 最新人类评论首句 | **无** —— 0 条评论，因此没有「最新人类评论」（`updated_at` 与 `created_at` 同为 `2026-12-05T11:46:04Z`，即开帖后无人动过） |
| 开帖人 | `Qipn`（`author_association = NONE`，非我方；r50 lane 已判「非我方」） |
| 我方参与 | **0** 条评论 / 0 次 reaction |

**该 issue 到底在要什么**：是 **droidloom 宿主层要识别 GPU**，不是安卓侧 GPU 驱动问题。
逐条对应正文：

1. 症状 = `Droidloom package setup failed: Droidloom needs an AMD, Intel, NVIDIA, Qualcomm Adreno or Arm Mali GPU:
   no GPU matches auto; found: none.`
2. 机理（作者自陈）= `host_gpu::vendor()` 的白名单只有 `msm | msm_dpu | msm_mdp5`，而他机器上
   `/sys/class/drm/renderD128/device -> /sys/devices/platform/soc@0/3d00000.gpu`、`DRIVER=adreno`
   （`OF_COMPATIBLE_0=qcom,adreno-44050a01`，Xiaomi 17 / SM8850）⇒ `vendor()` 返回 `None` ⇒
   `list()` 里因「非 PCI 地址且 vendor 不认」把这块 GPU 丢掉 ⇒ `auto` 找不到任何 GPU。
3. 索求 = **一行补丁** `"msm" | "msm_dpu" | "msm_mdp5" | "adreno" => Some(Vendor::Qualcomm)`，加一条单测，
   外加 `docs/INSTALL.md` 一句措辞（把 "kernel's `msm` driver" 改成 "`msm` driver (mainline 6.15+ names it `adreno`)"）。
   作者自报 `cargo test -p droidloom-supervisor --lib host_gpu` = 8 passed。

**上游是否已修（决定跟不跟的前提）**：

- `main` 上 `runtime/droidloom-supervisor/src/host_gpu.rs` 的 `vendor()` 到 **2026-12-08 仍未含 `"adreno"`**
  （`curl` 取 `raw.githubusercontent.com/.../main/.../host_gpu.rs`，第 76 行仍是 `"msm" | "msm_dpu" | "msm_mdp5"`）。
- 该文件最后一次改动 = `e7702cc9c5`（2026-12-03，"Sound on PipeWire before 1.6; …"），早于开帖。
- 最新 release = `v0.1.0-63`（2026-12-04T16:08:08Z）⇒ **v0.1.0-63 也不含该修复**；r51 lane b 说的「≥v0.1.0-63 之后唯一命中的新 issue」与读数一致。
- 搜索 `repo:denialwm/droidloom adreno` = 4 条命中，**没有一条是 PR**（另 3 条是已关的 25/55/57）⇒ 无人认领。

## §2 影响判词：**影响：无**（当前在机内核线 + 计划内核线；issue 讨论面与我们不重叠）

判据按「谁决定 droidloom 认不认这块 GPU」逐层拆：

**① 匹配面 = 内核 driver 名，与 chip id / 830v1 / Mesa 回移形态零交集（直接证据）**
我们手上的 droidloom 源码快照（`build/droidloom-61-src/runtime/droidloom-supervisor/src/host_gpu.rs`）里：

- `list()`（`:40-87`）= 枚举 `/sys/class/drm/renderD*`，取 `canonicalize(<node>/device)` 的 basename 作 `device`、
  取 `canonicalize(<node>/device/driver)` 的 basename 作 `driver`；
- `vendor()`（`:71-80`）只对 `driver` 字符串做 `match`；不在白名单 ⇒ `None`；
- `resolve()`（`:209-241`）在 `list()` 结果上过滤 `vendor().is_some()`，全被滤掉就报 `no GPU matches auto; found: none`。

⇒ droidloom **不读** `uevent` 的 `DRIVER=`、**不读** `OF_COMPATIBLE_*`、**不解析** chip id。
所以：issue 里的 `qcom,adreno-44050a01`（SM8850）与我们 DT 的 `qcom,adreno-44050001`（a830，`0x44050001`）
对 droidloom 的判断完全等价——**我们的 chip id / Mesa 830v1 回移形态不构成「被该问题覆盖」的差异项**，
issue 的覆盖面只由「render 节点的 device/driver 名」决定。

**② 我们设备的 render 节点仍挂在单一 msm DRM 设备上 ⇒ 驱动名仍在白名单内（结构证据）**
issue 的 `DRIVER=adreno` 只在内核把 GPU 拆成**独立 DRM 设备**时才出现（GPU 平台设备自己的 driver 名就是
`adreno`：`build/replay-20261129/pristine-7.3.6/drivers/gpu/drm/msm/adreno/adreno_device.c:412-415`
`.driver.name = "adreno"`；`/tmp/w740` 同处 `:415`）。两棵树里 GPU 是否独立由 `separate_gpu_kms` 决定：

| 树 | 形态 | 我们设备的后果 |
|---|---|---|
| 在机内核源 `pristine-7.3.6` | `msm_drv.c:57-59` `static bool separate_gpu_kms;` **默认 0**（单 DRM 设备）；`adreno_device.c:272-279` 走 `component_add()` ⇒ GPU 是 msm 的 component | renderD128 属于 msm 那台 DRM 设备，`device/driver` = msm 侧驱动名（`msm_dpu` 族），**白名单命中** |
| upstream 7.4-rc5（`/tmp/w740`） | `msm_drv.c:57-67` 改成 tristate `-1 = auto`；`msm_separate_gpu_kms_auto()`（`:113-123`）= **仅当 >1 GPU 或 >1 显示子系统**才拆 | 本机 DT 只有 1 个 `gpu@3d00000` + 1 个 `mdss: display-subsystem@ae00000` + 1 个 `display-controller@ae01000`（`pristine-7.3.6/arch/arm64/boot/dts/qcom/sm8750.dtsi:3320/3353/3772`）⇒ auto=false ⇒ **升级后仍单卡，仍不触发** |

**③ 实机反证（最硬的一条：我们在真机上跑过 droidloom，GPU 是被认出来的）**
`resolve(Auto)` 一旦拿不到可用 GPU 就直接 `Err`，`development.rs:1949` 那条日志根本不会打印。而我们在机跑过多次：

```
out/droidloom-59/device/journals-59-attempts.log:37
  elden droidloomd[…]: droidloom-supervisor: graphics: native Drm on /dev/dri/renderD128 (GPU choice auto); GPU forwarding is off
out/droidloom-r28-20261206/x10-run.log:108（release=61 那次 apply）
  同上（12-04 两次 + 12-06 x10 窗口多次，`out/droidloom-r28-20261206/ev-x10/snap-t180-journal.txt` 里 5 条）
```

⇒ 当场 `renderD128` 的 `device/driver` basename **落在 `{msm, msm_dpu, msm_mdp5}` 里**（否则日志不会出现）。
这条读数覆盖 55/59/61 三个版本、12-04 与 12-06 两个窗口，是「本仓读数优先」的直接证据。

**④ 与仓内另一处说法不冲突，但需要区分**（记录在此避免下轮误读）
`archive/20261219-reports-old/driver-gap-device-audit-20261127.md:28` 写 `3d00000.gpu → adreno`：那是 **GPU 平台设备绑定的 driver 名**
（`/sys/devices/platform/soc@0/3d00000.gpu/driver`），不是 render 节点 `device/driver` 的解析结果。两者不是同一读数。

## §3 结论的诚实边界（缺什么）

- **没有一条原始设备读数**直接写 `readlink /sys/class/drm/renderD128/device` 与 `basename(ridev/driver)`。
  现有最接近的是 `archive/20261219-reports-old/gpu-chipid-recheck-20261129.md:98`（`card0` 的 `DRIVER=msm_dpu`）与
  `archive/20261219-reports-old/droidloom-feasibility-20261110.md:100`（`renderD128` 的 `device/driver` → `msm_dpu`，2026-11-10 读数）。
  本轮纪律 = 零设备，故未补取。**要闭合只差这一条只读命令**：
  `readlink -f /sys/class/drm/renderD128/device; readlink -f /sys/class/drm/renderD128/device/driver`。
- issue 正文的前提与我们树里的形态**不完全一致**：正文称「mainline 6.15 把 adreno 从 msm 拆出来（msm 只剩 KMS）」，
  而我们 7.4-rc5 快照里是**条件拆**（`separate_gpu_kms` auto，单 GPU + 单 mdss 不拆）。作者的 7.3.7+ 树我们手里没有，
  不代为解释他为何拿到 `DRIVER=adreno`（可能其拓扑 >1 显示子系统，或 `separate_gpu_kms=1`）——**这条不定论**。

## §4 建议动作：**不跟**（本轮不评论、不出稿、不实发）

理由：

1. **问题面不覆盖我们**（§2）：今天和计划内核线都不触发；跟帖说「我们也一样」是错的，说「我们不一样」对作者也没有行动价值。
2. **我们没有可复现证据可给**：issue 的礼仪要求（我方 `upstream-pr-etiquette` 口径）是带可复现读数。要给出「单 GPU + 单 mdss
   的 mainline 手机不触发」这条反证，必须落到 §3 那条尚未取到的设备读数上；靠源码推断去纠正别人的实机读数不合规。
3. **成本/收益不对称**：该 issue 是「一行补丁 + 一条单测」，作者已给出可合并形态；维护者合不合与我们的意见无关，
   而我们发一条无证据的旁证会变成噪声（`upstream-kernel-style` 的「只写直接相关的内容」）。

**推翻条件（任一成立即改为「跟」，并按需出稿）**：

- **T-a**：拿到设备只读读数 `basename(readlink -f /sys/class/drm/renderD128/device/driver) == adreno` ⇒ 我们是受害者，
  立刻跟帖并提供 a830/`0x44050001`（SM8750，第二颗非 SM8850 SoC）的可复现读数。
- **T-b**：日常内核线切到会拆卡的形态（`separate_gpu_kms=1`，或 DT 出现第二个 GPU / 第二个显示子系统）⇒ 同上。
- **T-c**：该 issue 被维护者转成 RFC 而征求「其它纯 mainline 手机」的输入（出现 `needs-info`/`question` 类回复），
  或我们自己的 droidloom 排障撞到 `no GPU matches auto; found: none` ⇒ 那时以实测为准出稿。

**未发声明**：本轮 **零外发**——`droidloom#100` 未收到任何评论/reaction，也未向任何仓库提交 PR/issue；
因判「不跟」，`out/gitlab-20261208-r52/droidloom-100-draft.md` **未出稿**（无稿可误发）。全部动作 = `gh api` 只读 GET ×4 + 本地文件只读。

## §5 复跑命令（只读，均带 `timeout -k`）

```sh
timeout -k 5 60 gh api repos/denialwm/droidloom/issues/100            # state/comments/body
timeout -k 5 60 gh api repos/denialwm/droidloom/issues/100/comments   # []
timeout -k 5 60 gh api "repos/denialwm/droidloom/commits?path=runtime/droidloom-supervisor/src/host_gpu.rs&per_page=5"
timeout -k 5 60 gh api "repos/denialwm/droidloom/releases?per_page=3"
timeout -k 5 90 curl -sS https://raw.githubusercontent.com/denialwm/droidloom/main/runtime/droidloom-supervisor/src/host_gpu.rs | grep -n 'msm" | msm_dpu'
grep -n 'separate_gpu_kms' /tmp/w740/drivers/gpu/drm/msm/msm_drv.c
grep -n 'component_add\|\.name = "adreno"' build/replay-20261129/pristine-7.3.6/drivers/gpu/drm/msm/adreno/adreno_device.c
grep -rn 'graphics: native' out/droidloom-r28-20261206/x10-run.log out/droidloom-59/device/journals-59-attempts.log
```
