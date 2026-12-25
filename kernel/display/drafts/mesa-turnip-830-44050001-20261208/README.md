# mesa turnip a830 `0x44050001` 上游备料（2026-12-08，lane P）

> **非内核**：本目录归在 `kernel/display/drafts/`，但对象是 **Mesa（用户态图形栈）** 的上游备料，不是内核补丁
> （2026-12-25 从 `kernel/general/drafts/` 迁入；`kernel/general/` 只留 m1-m6/pstore 系列）。
>
> **状态：无补丁 / 未投递**。任务要求「若上游已支持则不改，只写已支持 + 验证方法」，
> 现查结论 = **上游已支持**（证据见 §1），本目录因此**不含 `.patch`**；
> 唯一还剩的上游动作是 §3 的 **26.2 稳定分支 backport 提名**（需批准，本轮未做）。
> 只读调研，全程未发 MR/邮件、未碰设备、未重编 Mesa。

## §1 上游现状（`gitlab.freedesktop.org/mesa/mesa`，现查 2026-12-08）

### 表里的位置

| ref | 文件:行 | 内容 |
|---|---|---|
| `main` | `src/freedreno/common/freedreno_devices.py:1581` | `GPUId(chip_id=0xffff44050000, name="Adreno (TM) 830"),` |
| `main` | `…:1582` | `GPUId(chip_id=0xffff44050001, name="Adreno (TM) 830"),` ← **即本项要的那一行** |
| `main` | `…:1583` | `GPUId(chip_id=0x44050001, name="Adreno (TM) 830"), # KGSL` |
| `main` | `…:1584` | `GPUId(chip_id=0x44050100, name="Adreno (TM) 831"), # KGSL` |
| `mesa-26.3.0` | `…:1512/1513/1514` | 同上三行，但 DRM 那条名字是 **`"Adreno (TM) 830v1"`** |
| `mesa-26.2.7` / `26.2` head(26.2.8) | `…:1388/1389` | 只有 `0xffff44050000` 与 KGSL `0x44050001`，**无 DRM `…0001`**（= `TASKS/next/T89.md` 的现象面） |

`add_gpus([GPUId(...), …], A6xxGPUInfo(...))` 这一块的表名是 `A6xxGPUInfo`（`CHIP.A8XX` 家族），
生成期展开成 `freedreno_devices.h` 里的 `fd_dev_recs[]`，运行期由 `fd_dev_info_raw()` 线性查（见下）。

### 谁加的、什么时候

| 事实 | 读数 |
|---|---|
| 引入提交 | `2061a5ee`（2026-08-19 合入）`freedreno: Add chip-id support for A830v1`，**+1 −0**，MR <!43878>，作者 Lakshman Chandu Kondreddy `<lkondred@qti.qualcomm.com>`（Qualcomm） |
| 该提交的 diff（全文） | `@@ -1404,6 +1404,7 @@` 在 `0xffff44050000` 之后插入 `GPUId(chip_id=0xffff44050001, name="Adreno (TM) 830v1"),` |
| 后续改名 | `712e23c1`（2026-11-25）`freedreno: name the a830 drm/msm reports "Adreno (TM) 830"`，**+1 −1**，MR <!44359>，Dmitry Baryshkov；理由「drm/msm lists the a830 as 0x44050001…The same GPU gets a different name under each kernel driver」 |
| 分支落地判据 | `26.3-branchpoint` = 2026-10-15（`mesa-26.3.0` = 2026-11-09）⇒ `2061a5ee`(08-19) 在 26.3 里；`26.2-branchpoint` = 2026-07-15 ⇒ **不在 26.2 里** |
| Debian 现态（`sources.debian.org/api/src/mesa/` 现查） | forky/sid = **26.2.8-2**（无该 id）；26.3.1-1 只在 **experimental** |

⇒ 本机 forky 打本地补丁这件事**不是**上游缺能力，而是「上游 26.3 有、Debian 还停在 26.2」。

### 「同一 chip 多 id」允许吗

允许，且是这张表的设计本意：
`src/freedreno/common/freedreno_dev_info.py:93-95`（main）
```python
def add_gpus(ids, info):
    for id in ids:
        s.gpus[id] = info
```
一个 `A6xxGPUInfo` 可以被任意多个 `GPUId` 指向；`CHIP` 枚举只有家族级
（`…:28-35`，`A8XX = 8`），**没有** `A830`/`A830v1` 这类 per-id 枚举 ⇒ 加 id 不需要动枚举。
a830 块内已经有 4 个 id（830-fuse / 830-无fuse / KGSL 830 / KGSL 831）共享同一 info，本项要加的就是第 2 条。

### 为什么内核报 `0xe844050001` 也能命中 `0xffff44050001`

| 侧 | file:line | 逻辑 |
|---|---|---|
| 内核 | `drivers/gpu/drm/msm/adreno/adreno_gpu.c:391-393` | `*value = adreno_gpu->chip_id;` 若 `ADRENO_QUERY_CHIP_ID_SPEEDBIN` 则 `|= speedbin << 32` ⇒ 本机 fuse `0xE8` 得到 `0xe844050001` |
| Mesa | `src/freedreno/common/freedreno_dev_info.c:25-66`（main 与本地 26.2.7 **同行号**） | `dev_id_compare()`：`#define WILDCARD_FUSE_ID 0x0000ffff00000000`(:45)，表项含该通配 ⇒ `id->chip_id \| WILDCARD_FUSE_ID` 后做 **(c) 精确匹配** ⇒ 命中 `0xffff44050001` |

即：表项里的 `0xffff` 段 = 「不关心 speedbin fuse」，`0x44050001` 才是硬件 id 本体。

## §2 三问门

| 问 | 答 |
|---|---|
| **为何这个形状** | 出不了补丁：上游已有逐字节相同的行。可验事实：本地树（`build/mesa-a830-26.2.7/mesa-26.2.7`，已打本地补丁）与上游 `mesa-26.2.7` tag 原文件 `diff` = **1 个 hunk / 1 行**，且那 1 行与 `mesa-26.3.0:1513` 完全相同 ⇒ 本地 workaround ≡ 上游 `2061a5ee`，无分歧、无需「另一种做法」 |
| **上游现状（file:line）** | `main:freedreno_devices.py:1582`、`mesa-26.3.0:…:1513`、引入提交 `2061a5ee`、改名 `712e23c1`、匹配逻辑 `freedreno_dev_info.c:45-66`（详见 §1 表） |
| **不做会怎样** | 上游侧：什么都不做，26.3 起自动修好。我方：forky/sid 现态 26.2.8-2 仍无该 id ⇒ 设备上那份自编 `libgallium-26.2.7-1.so` 必须继续 divert+hold（`PITFALLS #654`），mesa 每次升级后要重做（`VERSION` 与 sha 变，`T89.md` §3）；屏上表现 = greetd 起不来、`unsupported GPU id 0x0`、黑底转圈（`T89.md` §1） |

## §3 唯一还剩的上游动作（可选，未做）

把 `2061a5ee` **提名 backport 到 26.2**（这样 forky/sid 的下一个 26.2.9 就带上，不必等 26.3 进 unstable）：

- 合规性：`docs/submittingpatches.rst:497-503` 明确给硬件使能类开例外——「backports of new code to support a newly-developed hardware product can be accepted if they can be reasonably determined not to have effects on other hardware」；本提交 **+1 行纯表项**、只新增一条 id→info 映射，对其它硬件零影响，完全落在例外里。
- 做法：`docs/submittingpatches.rst:527-550`——MR base **和** target 都指向 `26.2`，`git cherry-pick -x 2061a5ee`；release manager 合入时自行把 target 改 `staging/26.2`；**不得自行 merge**；非原作者要 Cc 作者。
- 适用性已验（2026-12-08）：在 `26.2` head（= `mesa-26.2.8`）原文件上 `git apply --check` 该 hunk ⇒ **rc=0，offset −18 行**（上下文三行两侧相同）。
- 风险：26.2 已到维护尾段（`mesa-26.2.8` = 2026-11-25），release manager 有拒收裁量权；即使拒收也无损失（26.3 一到自然好）。

**未投递**：本轮只做备料，未建 MR、未发任何邮件。

## §4 上机验证判据（一条，够判生死）

在设备上（内核侧不动，只换 Mesa 件）：
```sh
# 1) 期望：GL renderer 出现 830；且本开机 0 次 unsupported
journalctl -b -t phoc | grep -E "EGL driver|Using OpenGL ES|GL renderer"
#   26.3.x（26.3 分支命名）⇒ GL renderer: Adreno (TM) 830v1
#   main / 26.4+       ⇒ GL renderer: Adreno (TM) 830      ← 两串都算通过，按所装分支判
journalctl -b | grep -c "unsupported GPU id"          # 必须是 0
journalctl -b | grep -c "fd_pipe_new2.*unsupported GPU"  # 必须是 0

# 2) 不动设备也能先判「这版 mesa 有没有那行」：名字串进不进 libgallium
strings /usr/lib/aarch64-linux-gnu/libgallium-<VER>.so | grep -c "Adreno (TM) 830"   # ≥1
#   自编件里 "830v1" 是本地补丁/26.3 的指纹（main 已改名为 "830"，此时改成
#   `strings … | grep -c "Adreno (TM) 830v1"` 期望 0 + 桌面仍正常）

# 3) 系统级回归（T89 §4 同款）
systemctl is-system-running        # running
systemctl --failed                 # 空
```
判据是**成对**的：`GL renderer` 有串 **且** `unsupported` 计数 0；只有前者可能是软渲染
（`/etc/elden-soft-render` 那种），只有后者可能是根本没走 phoc。

## §5 本目录为何没有 patch，以及收尾条件

- 上游 `main`/`26.3` 已有该行（§1）⇒ 再出一枚同名补丁 = 重复劳动，且会被 reviewer 直接 close。
- 本目录保留的唯一目的：占住这个系列名，并把 §1 的 file:line / §3 的 backport 步骤 / §4 的判据钉在一处。
- **收尾（撤销本地件）条件**：设备上 `dpkg -s mesa-libgallium | grep ^Version:` 报到 **≥ 26.3**（或 backport 落地后的 26.2.9+），
  且直接 `apt install --reinstall mesa-libgallium libegl-mesa0` 后 §4 全绿 ⇒ 撤 `dpkg-divert` + `apt-mark unhold`
  （步骤见 `TASKS/next/T89.md` §3 表中的 divert/hold 记录与 `PITFALLS #654`）。
