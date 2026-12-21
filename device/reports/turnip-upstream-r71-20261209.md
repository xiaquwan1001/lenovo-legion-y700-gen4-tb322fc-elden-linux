# Turnip / Mesa 上游现查 — lane b（第七十一轮，2026-12-09）

**判词（一行）**：上游 `main` / `26.3` / `mesa-26.3.1` **都已经收了** DRM 侧 `0xffff44050001`
（`freedreno_devices.py`，`main:1582` 名为 `Adreno (TM) 830`，`26.3.1:1549` 名为 `Adreno (TM) 830v1`）
⇒ **上游侧不需要我方再维护那 1 行补丁**；但本机载体是 Debian **26.2 线**（forky/sid `26.2.8-2`，
trixie-backports `26.1.6-1~bpo13+1`），**`26.2` 分支到 2026-12-09 仍未收该行**（`26.2:1388` 只有 `…0000`）
⇒ **本地重编件（自维护）继续留**，撤销触发 = 设备上的发行版件跨到 **26.3**（现仅在 experimental：`26.3.1-1`）。

只读作业：未投 MR、未发信、未碰设备、未重编 Mesa。原始抓取 = `out/turnip-r71/`（见 §6）。

---

## 1 chip id 现查（`src/freedreno/common/freedreno_devices.py`）

抓取时间 2026-12-09（CST 晚），`gitlab.freedesktop.org/mesa/mesa/-/raw/<ref>/…`，HTTP 200，落盘 `out/turnip-r71/devices-<ref>.py`。
`main` tip = `802e5b9e`（2026-12-09）。

| ref | 文件:行 | 该行（逐字） | 结论 |
|---|---|---|---|
| `main` | `src/freedreno/common/freedreno_devices.py:1582` | `GPUId(chip_id=0xffff44050001, name="Adreno (TM) 830"),` | **有**（DRM 路径，名字已由 `830v1` 改为 `830`） |
| `mesa-26.3.1`（tag，`fec8830e`，2026-11-18） | `…:1549` | `GPUId(chip_id=0xffff44050001, name="Adreno (TM) 830v1"),` | **有**（命名仍 `830v1`） |
| `mesa-26.3.0`（tag，`0a6fa60a`，2026-11-09） | `…:1513` | `GPUId(chip_id=0xffff44050001, name="Adreno (TM) 830v1"),` | **有** |
| `26.3`（分支 tip `f367ac0d`，2026-11-18） | `…:1549` | 同上 | **有** |
| `26.2`（分支，head = `mesa-26.2.8`） | `…:1388` | `GPUId(chip_id=0xffff44050000, name="Adreno (TM) 830"),` 之后直接是 `0x44050001 # KGSL` | **无**（缺 DRM `…0001`） |

同块 `add_gpus([...], A6xxGPUInfo(CHIP.A8XX, [a7xx_base, a7xx_gen3, a8xx_base, a8xx_gen1, a8xx_vpc_cache_lg], gmem_size = 12*1024*1024, num_ccu = 6, num_slices = 3, …, raw_magic_regs = a8xx_base_raw_magic_regs))`（`main:1579-1597`）：
a830 的 4 个 id（`0xffff44050000` DRM-fuse / `0xffff44050001` DRM-无fuse / `0x44050001` KGSL / `0x44050100` KGSL-831）共享一份 `A6xxGPUInfo`。

**引入与改名（GitLab API project 176 现查）**

| 提交 | 日期 | 内容 | MR |
|---|---|---|---|
| `2061a5ee6184` | committed **2026-08-19**（authored 08-13） | `freedreno: Add chip-id support for A830v1`，+1 −0，正文「Verified weston,glmark2-es2-wayland」，作者 Lakshman Chandu Kondreddy（QTI） | <https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/43878>（merged 2026-08-19） |
| `712e23c1b302` | **2026-11-25** | `freedreno: name the a830 drm/msm reports "Adreno (TM) 830"`（+1 −1），作者 Dmitry Baryshkov；理由是 drm/msm 报 `0x44050001`，无 speed-bin 时成 `0xffff44050001` | <https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/44359> |

- **分支窗口（推断，基于上面两条日期 + 分支 tip 日期）**：`26.3` 分支 tip 停在 **2026-11-18**（`f367ac0d`，
  = 26.3.1 发布日），早于改名 `712e23c1`（11-25）⇒ **26.3.x 全系报 `Adreno (TM) 830v1`；`main`/26.4 起报 `830`**。
  这与 `TASKS/next/T89.md` §★2026-12-08 的判据一致。
- **26.2 永不带**（直接证据：`26.2` 分支 head 文件现查无该行；branchpoint 2026-07-15 早于 08-19）。

## 2 Turnip（freedreno Vulkan）对 a8xx 的现状

### 2.1 总体
- 官方文档仍写「Turnip is a Vulkan **1.3** driver for Adreno **6xx** GPUs」，且把「支持哪些 chip」指向
  `freedreno_devices.py`（<https://docs.mesa3d.org/drivers/freedreno.html>，抓取 2026-12-09）——**文档文本滞后**
  （直接证据 = 该句原文；判 a830 支持与否必须看设备表，不能看这句）。
- gen8（a8xx）初始支持 = MR <https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/38450>
  `freedreno: Initial Adreno gen8 (Kaanapali/Glymur) support`，merged **2025-12-08**；描述里当时明说
  「Performance features (lrz/etc), **and turnip support will come over time**」——即 gen8 的 Turnip 面是后续逐步补的，
  不能引用该 MR 当作「a8xx Vulkan 已完备」。
- a830 专门的三步落地（均已 merged）：`!39874` `freedreno/common: set up a830 properties`（2026-02-17）、
  `!40283` `freedreno: Rename a830, and split up device table`（2026-03-11）、
  `!40458` `freedreno: a830 bringup fixes`（2026-03-19）。

### 2.2 上游已在真机跑 a830 + Turnip 的活证据
- issue <https://gitlab.freedesktop.org/mesa/mesa/-/issues/17166>（**opened 2026-12-07**，label `turnip`）：
  「turnip: Cyberpunk 2077 hangs on Adreno 830 (RBBM: GPC error)」——报告者在 **Adreno 830 + KGSL** 上跑
  GFXReconstruct 复现，并写「So far only Adreno 830 is affected: Adreno 825 (same `a8xx_gen1`) and Adreno 840
  have been tested and do not show it」⇒ a830 已是上游测试面内的器件（高置信）。
- `!44352` `tu/a8xx: Split large indirect draws`（created 2026-09-10，**merged 2026-10-22**）：
  「On A8xx GPUs, large indirect draws may trigger GPU faults」⇒ 已有 a8xx 专用 workaround 进主线。
- issue 17166 描述里还给了本地分支修复（split indexed draws，6144 索引分块 + `CP_WAIT_FOR_IDLE`），**未合**。

### 2.3 WSI
- `src/freedreno/vulkan/tu_wsi.cc`（main 全文 1.9 KB）走通用 `wsi_device_init()`，
  `supports_modifiers = true`、`can_present_on_device = wsi_common_drm_devices_equal`，
  **全文件无任何 chip/gen 分支**（直接证据，`grep -n 'A8XX\|chip' out/turnip-r71/tu_wsi.cc` 无命中）⇒ WSI 层对 a8xx 无特例门。
- 与安卓竖屏相关的 WSI 能力：`!44689` `tu: implement VK_QCOM_rotated_copy_commands`（**merged 2026-10-01**），
  描述明写「important for handhelds with vertical mounted panels」。
- 未找到任何 a8xx 专属 WSI 未支持项（`issues` 搜索 `a830`/`gen8`/`8xx` 现查见 §2.6）。

### 2.4 geometry / tessellation
- a8xx 有**自己的 device dispatch table**：`src/freedreno/vulkan/tu_device.cc:2921-2923`
  `case 8: vk_device_dispatch_table_from_entrypoints(&dispatch_table, &tu_device_entrypoints_a8xx, false);`
  ⇒ 不是「无入口」，而是 gen8 指令/寄存器差异走独立入口。
- **tess 的 GMEM 路径仍未合**：`!46729` `tu: Implement GMEM rendering with tessellation on A7XX+`
  （**opened 2026-11-25，未 merged**），描述里点名 a8xx：「on A8XX it seemingly considers only `PC_TF_BUFFER_SIZE`」、
  「TCS/TES doesn't have special binning variants」⇒ **直接证据：a8xx 的 tess 目前是 sysmem 可用、GMEM 分块路径在评审中**。
  （这是「工程状态」，不是说 tess 在 a8xx 上不能用。）

### 2.5 `TU_DEBUG` 与 KGSL / DRM 路径差异
- `TU_DEBUG` 选项表 = `docs/envvars.rst:2411-2460`（`nobin`/`sysmem`/`gmem`/`forcebin`/`noubwc`/`perfc`/`nolrz`/
  `nolrzfc`/`flushall`/`syncdraw`/`rast_order`/`unaligned_store`/`dynamic`/`3d_load`/`fdm`/`noconcurrentresolves`/
  `noconcurrentunresolves`/`nobinmerging`/`perfcraw`…），**列表本身无 a8xx 例外**；
  `tu_device.cc` 里全部 `A8XX` 分支只有 3 处（`:1045` fp16 denorm 能力、`:2259` sample-rate 补 `2x4`、`:3072`
  `lower_draw_id = chip >= A8XX`），**没有一处是 TU_DEBUG 开关门**（直接证据 + 轻推断：选项对 a8xx 等价可用）。
- KGSL vs DRM(msm)（直接证据，行号为 `main` 抓取）：
  | 面 | kgsl | drm/msm |
  |---|---|---|
  | 打开设备 | `tu_knl.cc:371` `/dev/kgsl-3d0`（`tu_knl_kgsl_load`，`:383`） | `tu_knl.cc:409-447` DRM render node，按 `version->name == "msm"` 走 `tu_knl_drm_msm_load` |
  | `VK_EXT_physical_device_drm` | **不暴露**（`tu_device.cc:381` `.EXT_physical_device_drm = !is_kgsl(instance)`） | 暴露 |
  | sparse VMA | 不允许 userspace 控 iova，需建 "virtual BO"（`tu_knl.h:96-113`） | 自己 reserve iova 再映射 |
  | rd 抓取（`TU_DEBUG=rd`） | **不支持**（`docs/drivers/freedreno.rst` 原文：「currently only integrated in the **MSM** backend of Turnip」，`out/turnip-r71/freedreno-doc.txt:425-427`） | 支持 |
  | 光追探测 | fuse 缺失的器件（如 a740）kgsl 恒 false，需忽略 fuse（`tu_device.cc:214-220`） | 同理但无此坑 |
  | 新后端 | — | 另有 `tu_knl_drm_virtio.cc`（virtio-gpu，`tu_knl.cc:441/451`） |
  本机走 **DRM(msm)** 路径（内核 msm + `qcom,adreno-44050001`），故上表「kgsl 列」只在 G2/安卓面相关。

### 2.6 现查到的 a8xx 未合/开放项（GitLab issues/MR 快照 2026-12-09）
| 号 | 状态 | 日期 | 内容 |
|---|---|---|---|
| issue [17166](https://gitlab.freedesktop.org/mesa/mesa/-/issues/17166) | **open** | 2026-12-07 | a830 Cyberpunk 2077 直接 indexed draw 触发 `RBBM: GPC error`（825/840 不复现） |
| MR [!46729](https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/46729) | **open** | 2026-11-25 | A7XX+ 的 GMEM tessellation（点名 a8xx 补丁打包差异） |
| issue [17095](https://gitlab.freedesktop.org/mesa/mesa/-/issues/17095) | open | 2026-12-02 | Adreno 825 gmem CCU depth 默认 256 KB，对 2.4 MB gmem 过大 |
| issue [16284](https://gitlab.freedesktop.org/mesa/mesa/-/issues/16284) | open | 2026-09-09 | Turnip: X2-90(8xx) 多款游戏花屏 |
| issue [16460](https://gitlab.freedesktop.org/mesa/mesa/-/issues/16460) | open | 2026-09-30 | [Turnip/A840] D3D12 标题 CP opcode error 挂死 |
| issue [16935](https://gitlab.freedesktop.org/mesa/mesa/-/issues/16935) | **closed** | 2026-11-19 | a830 KGSL 光追 `EDEADLK`（当天关，未给结论摘要） |
| MR [!44352](https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/44352) | merged 2026-10-22 | 2026-09-10 | a8xx 大 indirect draw 拆分（防 GPU fault） |

## 3 本机相关面（只读现查，未改）

| 项 | 读数 | 来源 |
|---|---|---|
| 宿主（x86 本机）Mesa | `26.2.4-1ubuntu1~26.04.1`（`mesa-libgallium`/`libegl-mesa0`/`mesa-vulkan-drivers`），**与本项无关**（a830 在设备侧） | `dpkg -l` 现查 2026-12-09 |
| 设备侧件 | 自编 `mesa 26.2.7-1`：`libgallium-26.2.7-1.so` + `libEGL_mesa.so.0.0.0`，`dpkg-divert` 到 `.dpkg-dist` + `apt-mark hold mesa-libgallium libegl-mesa0` | `TASKS/next/T89.md` §3-§4；`versions/local-bins.tsv:12`（`/usr/lib/aarch64-linux-gnu/libEGL_mesa.so.0.0.0  local  archive/20261219-reports-old/forky-baseline-claim-audit-20261202.md  2027-03-31`） |
| 补丁件 | `~/elden-cache/src/Y700-elden-linux/mesa-26.1.6/a830-chip-id.patch`（1 hunk / +1 行，内容 = `GPUId(chip_id=0xffff44050001, name="Adreno (TM) 830v1"),`） | 本机 `cat` 现查 |
| 已打补丁树 | `build/mesa-a830-26.2.7/mesa-26.2.7/src/freedreno/common/freedreno_devices.py:1389` 该行存在；`VERSION` = `26.2.7-1` | 本机 `grep`/`cat` 现查 |
| 发行版窗口 | forky/sid = `26.2.8-2`（**无**该行）；trixie-backports = `26.1.6-1~bpo13+1`（无）；`26.3.1-1` **仅 experimental** | <https://sources.debian.org/api/src/mesa/> + <https://api.ftp-master.debian.org/madison?package=mesa&table=all>（两者一致，2026-12-09） |

## 4 结论（判词）

### ① 那 1 行 device table 补丁还要不要自维护？
**分两层，不能一句话答**：

- **上游侧：不要。** `main:1582` / `26.3.1:1549` / `26.3:1549` 都有 `0xffff44050001`；
  本地补丁与上游 `2061a5ee` 逐字节等价（`830v1` 命名 = 26.3 线；main 已被 `712e23c1` 改名 `830`）。
  **再往上投同名补丁 = 与 `2061a5ee` 重复，会被 close** ⇒ 不立项、不写 `.patch`。
- **本机侧：还要留着。** 设备件是 Debian `26.2.7-1`（forky 线），`26.2` 分支到 2026-12-09 仍无该行，
  forky/sid 也只有 `26.2.8-2` ⇒ 一旦撤 `dpkg-divert` 重装发行版件，`0xe844050001` 立刻回到
  `unsupported GPU id` + phoc 无 EGL（= `TASKS/next/T89.md` §1 现象）。
- **撤销触发（可核）**：设备 `dpkg -s mesa-libgallium | grep ^Version:` ≥ `26.3`（Debian 现仅在 experimental 有
  `26.3.1-1`）⇒ 重装原件后按 T89 §4 成对判据全绿 ⇒ 撤 `dpkg-divert` + `apt-mark unhold`。
  注意命名：26.3.x 报 `Adreno (TM) 830v1`，26.4/main 起报 `Adreno (TM) 830`，判据两串都算过。

### ② 若上游仍未收，可投路径（**本轮不投**）
唯一还有意义的上游动作 = **把 `2061a5ee` 提名 backport 到 `26.2`**（不是为了我们「加能力」，而是让 forky/sid 用户
装发行版件就能亮屏）：

| 项 | 内容 |
|---|---|
| 目标文件/行 | `src/freedreno/common/freedreno_devices.py`（26.2 head 上 `1386` 附近，`git apply --check` offset −18，rc=0；见 `reports/t89-turnip-upstream-prep-20261208.md` §3.1） |
| 提交 | `2061a5ee6184`（2026-08-19，+1 −0），`git cherry-pick -x` |
| 目标分支 | `26.2`（MR base/target 都填 `26.2`，RM 自改到 `staging/26.2`，**不得自行 merge**） |
| reviewer / Cc | 主要 reviewer = **Dmitry Baryshkov**（a830 命名作者、freedreno 常驻 reviewer）；Cc 原作者 **Lakshman Chandu Kondreddy** `<lkondred@qti.qualcomm.com>` |
| 该带的证据 | ① 纯表项 +1 行、零回归面（`docs/submittingpatches.rst:497-503` 硬件使能例外原文）；② `git apply --check` rc=0；③ 用户面复现：forky `26.2.8-2` 上 `unsupported GPU id 0xe844050001` + greetd `start-limit-hit` 日志；④ 判据成对（`GL renderer` + `unsupported GPU id` 计数 0） |
| 现查「有没有人已经在做」 | `GET /projects/176/merge_requests?target_branch=26.2&search=freedreno&state=all` = **0 命中**（2026-12-09）⇒ 无人提名 |
| 闸 | `.pi/AGENT-OPS.md` §7（`scripts/send-approval.sh --request`）+ 外发策略「默认允许、发完报备」，且 commit message/MR 正文**须作者本人写**（`docs/submittingpatches.rst:67-75`）。**本轮明确不投。** |

（备选、优先级更低：什么都不做，等 Debian 26.3 进 unstable —— 但 26.2 尾巴会长期带这个黑屏面。）

## 5 矛盾 / 未确认

- **文档 vs 源码矛盾**：`docs.mesa3d.org/drivers/freedreno.html` 仍称 Turnip 只支持「Adreno 6xx」，
  与 `freedreno_devices.py`（含 a8xx 大量条目）+ issue 17166（a830 真机）矛盾 ⇒ 取源码与 issue 为准，文档按滞后处理。
- **未确认**：a8xx 的 tess/GS 在 **GMEM** 路径的确切行为（`!46729` 未合，只能读到作者描述，未跑）。
- **未确认**：issue 16935（a830 KGSL 光追 EDEADLK）关闭原因无公开结论摘要，未推断。
- **未上机**：本 lane 无设备，故「撤销本地件」与「判据全绿」均**未执行**，只给触发条件。
- **时间敏感**：Debian `26.3.x` 何时进 unstable、26.2 是否会出现 `26.2.9+` 带该行 —— 均为 2026-12-09 快照，
  下轮需重查 `madison` 与 `26.2` 分支文件。
- **命名双轨**：`830v1`（26.3.x）vs `830`（26.4/main）会让「静态件 `strings` 判据」在跨版本时误判，务必按实际分支判。

## 6 产物与复现

- 原始抓取（未加工）：`out/turnip-r71/`
  `devices-{main,26.3,26.2,mesa-26.3.0,mesa-26.3.1}.py`、`commits-devices.json`、`mr38450.json`、`mr44352.json`、
  `mr46729.json`、`mr44689.json`、`mr-a830.json`、`mr-262.json`、`issues-{a830,gen8,8xx}.json`、`issue17166.json`、
  `issue16935.json`、`tu_device.cc`、`tu_wsi.cc`、`tu_knl.cc`、`src_freedreno_vulkan_tu_knl{,_kgsl,_drm_msm}.{h,cc}`、
  `docs_envvars.rst`、`freedreno-doc.{html,txt}`、`madison.txt`、`debian-mesa.json`、`evidence.log`。
- 复现一条：`curl -s --max-time 40 -o devices-26.2.py https://gitlab.freedesktop.org/mesa/mesa/-/raw/26.2/src/freedreno/common/freedreno_devices.py && grep -n 0xffff44050 devices-26.2.py`

## 7 来源（全部 2026-12-09 现查）

1. <https://gitlab.freedesktop.org/mesa/mesa/-/raw/main/src/freedreno/common/freedreno_devices.py> — `main:1582` 有 DRM `0xffff44050001`（名 `830`）。
2. <https://gitlab.freedesktop.org/mesa/mesa/-/raw/mesa-26.3.1/src/freedreno/common/freedreno_devices.py> — tag 26.3.1 `:1549` 有（名 `830v1`）。
3. <https://gitlab.freedesktop.org/mesa/mesa/-/raw/26.2/src/freedreno/common/freedreno_devices.py> — `26.2:1388` **无**该行。
4. <https://gitlab.freedesktop.org/mesa/mesa/-/commit/2061a5ee6184> — 引入提交，2026-08-19，+1 −0。
5. <https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/43878> — 该提交的 MR（merged 2026-08-19）。
6. <https://gitlab.freedesktop.org/mesa/mesa/-/commit/712e23c1b302> / <https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/44359> — 2026-11-25 改名 `830`。
7. <https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/38450> — gen8 初始支持，merged 2025-12-08，描述自陈「turnip support will come over time」。
8. <https://gitlab.freedesktop.org/mesa/mesa/-/issues/17166> — a830 真机 Turnip 报告（2026-12-07，open）。
9. <https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/44352> — `tu/a8xx: Split large indirect draws`（merged 2026-10-22）。
10. <https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/46729> — A7XX+ GMEM tessellation（open，2026-11-25）。
11. <https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/44689> — `VK_QCOM_rotated_copy_commands`（merged 2026-10-01，WSI/旋转）。
12. <https://gitlab.freedesktop.org/mesa/mesa/-/blob/main/src/freedreno/vulkan/tu_device.cc> — `:381` kgsl 不暴露 `EXT_physical_device_drm`；`:1045/:2259/:3072` a8xx 门；`:2921-2923` a8xx dispatch table。
13. <https://gitlab.freedesktop.org/mesa/mesa/-/blob/main/src/freedreno/vulkan/tu_knl.h> — `:96-113` kgsl/msm sparse VMA 差异。
14. <https://docs.mesa3d.org/drivers/freedreno.html> — Turnip 章节（「Adreno 6xx」滞后句）+ rd 抓取「only integrated in the MSM backend」。
15. <https://gitlab.freedesktop.org/mesa/mesa/-/blob/main/docs/envvars.rst> — `TU_DEBUG` 选项表（`:2411-2460`）。
16. <https://sources.debian.org/api/src/mesa/> 与 <https://api.ftp-master.debian.org/madison?package=mesa&table=all> — forky/sid `26.2.8-2`、experimental `26.3.1-1`。
