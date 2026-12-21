# T89 余项：turnip a830 `0x44050001` 上游备料（lane P，2026-12-08）

任务：只读取证上游 Mesa 是否已支持 DRM 侧的 `0xffff44050001`，出（或不出）上游补丁草案 + 验证判据。
**结论一行：上游已支持（`main` 与 `26.3` 都有），因此不出补丁；forky 上的本地件仍要留，直到 Debian 跨过 26.3。**

未发 MR / 未发邮件 / 未碰设备 / 未重编 Mesa。产物 = 本报告 +
`patches/upstream/mesa-turnip-830-44050001-20261208/{README.md,REVIEW-NOTES.md}`（**无 `.patch`**，理由见 §2）+
`TASKS/next/T89.md` 末尾新增 `★2026-12-08 上游备料` 块。

## §1 上游现状（现查 2026-12-08，只读）

### 1.1 表里到底有没有那一行

| ref | 文件:行 | 内容（逐字） |
|---|---|---|
| `main` | `src/freedreno/common/freedreno_devices.py:1582` | `GPUId(chip_id=0xffff44050001, name="Adreno (TM) 830"),` |
| `mesa-26.3.0`（tag） | `…:1513` | `GPUId(chip_id=0xffff44050001, name="Adreno (TM) 830v1"),` |
| `mesa-26.2.7`（tag）/ `26.2` head(=26.2.8) | `…:1388-1389` | 只有 `0xffff44050000`（830）与 `0x44050001 # KGSL`，**无 DRM `…0001`** |

同一 `add_gpus([…], A6xxGPUInfo(CHIP.A8XX, …))` 块（`main:1580-1600`）里现有 4 个 id：
830-fuse(`0xffff44050000`)、830-无fuse(`0xffff44050001`)、KGSL 830(`0x44050001`)、KGSL 831(`0x44050100`)。

### 1.2 引入时间线（谁提的、落在哪个分支）

| 事实 | 读数（GitLab API 现查，project 176） |
|---|---|
| 引入提交 | `2061a5ee` 2026-08-19 `freedreno: Add chip-id support for A830v1`，**+1 −0**，MR <!43878>，作者 Lakshman Chandu Kondreddy（QTI），正文写「Verified weston,glmark2-es2-wayland」 |
| 该提交 diff 全文 | `@@ -1404,6 +1404,7 @@` 单行插入 `GPUId(chip_id=0xffff44050001, name="Adreno (TM) 830v1"),` |
| 后续改名 | `712e23c1` 2026-11-25 `freedreno: name the a830 drm/msm reports "Adreno (TM) 830"`（+1 −1，MR <!44359>，Dmitry Baryshkov）：把 DRM 那条从 `830v1` 改叫 `830` |
| 分支落地 | `26.2-branchpoint` = 2026-07-15 < 08-19 ⇒ **26.2 永不带**；`26.3-branchpoint` = 2026-10-15 ⇒ 26.3 带（`mesa-26.3.0` = 2026-11-09） |
| Debian 现态 | `sources.debian.org/api/src/mesa/`：forky/sid = **26.2.8-2**（无）；26.3.1-1 只在 **experimental** |

⇒ T89 的现象根因不是「上游缺能力」，而是**版本窗口错位**：上游 08-19 就加好了，比 26.2 分支点晚 5 周，
Debian 又还在 26.2 线上。forky 上那枚 1 行本地补丁的正确生命周期 = 「等 Debian 26.3 进 unstable 后撤」。

### 1.3 「同一 chip 多 id」是允许的（并非常态特例）

- `src/freedreno/common/freedreno_dev_info.py:93-95`（main）：`def add_gpus(ids, info): for id in ids: s.gpus[id] = info`
  ⇒ 一份 `A6xxGPUInfo` 可被任意多个 `GPUId` 指向；a830 块本身就是 4 个 id 共享 1 份 info。
- `CHIP` 枚举只有家族级（`…:28-35`，`A8XX = 8`），**没有** per-id 的 `A830/A830v1` ⇒ 加 id 不动枚举。
- 运行期匹配在 `src/freedreno/common/freedreno_dev_info.c:25-66`（main）`dev_id_compare()`：
  `WILDCARD_FUSE_ID = 0x0000ffff00000000`(:45)，表项带通配 ⇒ 先 `id->chip_id | WILDCARD_FUSE_ID` 再精确比(:49-53)。
  内核侧 `drivers/gpu/drm/msm/adreno/adreno_gpu.c:391-393` 把 speedbin 左移 32 位拼进 id ⇒ 本机 fuse `0xE8`
  报 `0xe844050001`，被表项的 `0xffff` 段吃掉，剩 `0x44050001` 命中。

### 1.4 本地补丁与上游是否等价（这次顺带钉死）

`diff -u`（上游 `mesa-26.2.7` tag 原文件 vs 本地已打补丁的
`build/mesa-a830-26.2.7/mesa-26.2.7/src/freedreno/common/freedreno_devices.py`）= **1 个 hunk、1 行**：

```diff
@@ -1386,6 +1386,7 @@
 add_gpus([
         GPUId(chip_id=0xffff44050000, name="Adreno (TM) 830"),
+        GPUId(chip_id=0xffff44050001, name="Adreno (TM) 830v1"),
         GPUId(chip_id=0x44050001, name="Adreno (TM) 830"), # KGSL
```

这一行与 `mesa-26.3.0:1513` **逐字节相同**（含 `830v1` 命名）⇒ 本地 workaround ≡ 上游 `2061a5ee`，
没有任何「我们另一种做法」需要上游采纳。

## §2 补丁形状：不出补丁（条件分支未触发）

任务的条件是「若未支持才出补丁」；现查已支持 ⇒ 不写 `.patch`。为避免空目录失去线索，系列目录保留
`README.md`（三问门 + file:line + 投递前步骤 + 上机判据）与 `REVIEW-NOTES.md`（Mesa 规范自查），**均未投递**。
再出一枚同名补丁的后果是可预期的：与 `2061a5ee` 重复，reviewer 直接 close。

**唯一还剩的上游动作（需批准，本轮没做）** = 把 `2061a5ee` 提名 backport 到 `26.2`：
合规依据 `docs/submittingpatches.rst:497-503`（硬件使能类例外：「new code to support a newly-developed hardware product
can be accepted if they can be reasonably determined not to have effects on other hardware」，本提交纯表项 +1 行，零回归面）；
流程 `:527-550`（MR base/target 都填 `26.2`，`git cherry-pick -x`，RM 自行改 target 到 `staging/26.2`，**不得自行 merge**，
非原作者要 Cc 作者）。适用性已实测（§3）。

## §3 验证

### 3.1 `git apply --check`（本机无 mesa git 仓，故用临时仓 + 上游 26.2 head）

`build/mesa-a830-26.2.7/mesa-26.2.7` 是 tarball 展开（`git rev-parse` = 不是 Git 仓库），本机也无 mesa clone，
所以「顺带 check」的做法是：取 `26.2` 分支 head 原文件（= `mesa-26.2.8`）建临时仓，用 `2061a5ee` 的 hunk 做
`git apply --check`：

```
$ grep -n 0xffff44050000 src/freedreno/common/freedreno_devices.py
1388:        GPUId(chip_id=0xffff44050000, name="Adreno (TM) 830"),
$ git apply --check -v 2061a5ee.patch
正在检查补丁 src/freedreno/common/freedreno_devices.py...
块 #1 成功应用于 1386（偏移 -18 行）
apply-check rc=0
```

⇒ backport 候选在 26.2 上**零冲突**（offset 只是行号漂移）。

### 3.2 上机判据（一条，成对；引自 `TASKS/next/T89.md` §4 那套命令）

```sh
journalctl -b -t phoc | grep -E "EGL driver|Using OpenGL ES|GL renderer"
#   26.3.x ⇒ GL renderer: Adreno (TM) 830v1
#   main/26.4+ ⇒ GL renderer: Adreno (TM) 830      ← 两串都算过，按实际装的分支判（上游 712e23c1 改过名）
journalctl -b | grep -c "unsupported GPU id"        # 必须 0
journalctl -b | grep -c "fd_pipe_new2.*unsupported GPU"  # 必须 0
systemctl is-system-running; systemctl --failed      # running / 空
```
配一条「不动设备先判」的静态件检查：`strings /usr/lib/aarch64-linux-gnu/libgallium-<VER>.so | grep -c "Adreno (TM) 83"` ≥1
（`830v1` 是本地补丁/26.3 的指纹；main 已改名成 `830`）。注意判据必须成对：只 有 `GL renderer` 可能来自软渲染
（`/etc/elden-soft-render` 那种），只有 `unsupported=0` 可能是 phoc 没起。

## §4 投递前还差什么

| # | 事项 | 状态 |
|---|---|---|
| 1 | 判定「是否需要新补丁」 | ✅ 不需要（上游已有，§1） |
| 2 | 判定「是否值得提 backport」 | ✅ 值得：Debian forky/sid 现态 26.2.8-2 仍缺，用户面 100% 复现黑屏；例外条款覆盖（§2） |
| 3 | backport 适用性 | ✅ `git apply --check` rc=0（§3.1） |
| 4 | 发信闸 | ⛔ `.pi/AGENT-OPS.md` §7（`scripts/send-approval.sh --request`）——**未发起**，本次任务明确只备料 |
| 5 | MR 描述/正文定稿人 | ⛔ 须作者本人写（`docs/submittingpatches.rst:67-75` 明确禁 AI 代写 commit message/GitLab 评论；agent 只提供事实与骨架） |
| 6 | Cc 名单 | ✅ 已列：原作者 `lkondred@qti.qualcomm.com`、改名者 `dmitry.baryshkov@oss.qualcomm.com` |
| 7 | 系列目录登记进 `patches/upstream/README.md` 之类索引 | ⏸ 本轮禁改其它文档，留给父代理裁决（若判定为「备料目录」需登记） |

**撤销本地件（收 T89）的触发条件**：设备 `dpkg -s mesa-libgallium | grep ^Version:` ≥ 26.3（或 backport 落地后的 26.2.9+），
重装发行版件后 §3.2 全绿 ⇒ 撤 `dpkg-divert` + `apt-mark unhold`（`PITFALLS #654`）。

## §5 风险 / 未覆盖

- 26.2 已到维护尾段（`mesa-26.2.8` = 2026-11-25），backport 提名有被 RM 拒收的裁量空间；拒收也不影响结论（26.3 一到自然修好）。
- 本报告的 `main` 行号会随后续提交漂移，引用以**提交号 + 搜 `44050001`** 为准，不以保证行号稳定为前提。
- 未验证「Debian 26.3 进 unstable 后 ABI/soname 迁移」的具体包名变化（那属于升级验证，不在本项）。
