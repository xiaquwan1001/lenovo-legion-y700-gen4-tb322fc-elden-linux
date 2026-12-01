> **口径更正（2026-12-01 用户）**：文中引用的「T79 投递 hold」已被用户本人称为当时的夸大其词；现行口径 = 外发默认允许 + 发完报备（`AGENTS.md` 上游发信条）。

# M 系列 12-09 到期件 · rebase 备料（2026-12-01 lane，纯本地，零投递）

> **口径**：本轮**不发任何邮件**（`TASKS/UPSTREAM.md` §7 允许外发，但用户 T79 19:x 裁决：投递 hold，等逐字确认）。
> 产物 = `patches/upstream/rebase-20261201/`（新目录，`README.md` + `GATES.md` + 5 个已 rebase 补丁）与本报告。
> **★父代理独立复核（2026-11-30T14:1xZ）**：数字口径修正 —— 目录内**实为 5 个补丁文件**（A2 1 / P3 1 / M1-U6 1 / M4-c 2），非 6；父代理在独立 worktree（`mainline/master` = `fe6ff8d5d675c`，`make kernelversion` = 7.4.0-rc5）上复跑 `git apply --check` **5/5 rc=0**、`checkpatch --strict --ignore BAD_SIGN_OFF` **5/5 0 ERROR**，与报告其余结论一致。
> 读数时刻 **2026-11-30T13:45:09Z**（下文所有「天数」都按这个 now 计算，算式写死）。

## §0 三行结论

1. **4 组在飞件（5 个补丁文件）在当前上游基线上 5/5 干净应用、5/5 `checkpatch --strict` 0 ERROR，全部仍未被上游覆盖 ⇒ 4 件可 rebase、0 件判废**（存量件 A1 另计，见 §2.5）。
2. **⚠️ 任务背景里有一条已过时**：A2 battmgr **已经在 2026-11-29T09:19:17Z 以 `[PATCH v3]` 实发**（基线 `7.4-rc4` `b6a9fa34ce418`，patchwork `15033864` state=`new`，0 回复）⇒ 12-09 对 A2 的正确动作是 **ping，不是重投**；本轮把 v3 的 rc5 兼容性也验了（rc=0，零偏移）。
3. **M4-c camss 的「静默」口径也要改**：线程 11 封里 **Loic Poulain 在 2026-11-02T09:22:10Z 有实质回帖**（28.18 天前），不是「零人类回复」；12-09 的动作顺序应为「先在 M4 lane 逐条回 Loic ⇒ 再 ping」，**不能盲目重投 v3**。

## §1 数字结论

| 指标 | 值 |
|---|---|
| 本轮检查的在飞件 | **4 组 / 5 个补丁文件** |
| `git apply --check` 干净 | **5/5 rc=0**（一个含 21+28 行偏移，见 §2.3） |
| `git am` 干净 | **5/5 rc=0**（`git diff --stat` = 5 files, +132 −75） |
| `checkpatch.pl --strict` 0 ERROR | **5/5**（1 个 W = 浅克隆假阳性，见 `GATES.md` §1） |
| 内容级仍未被上游覆盖 | **4/4**（torvalds / linux-next / 维护者树 三处取数，见 §2 与 `GATES.md` §4） |
| **可 rebase 件数** | **4** |
| **判废件数（本轮）** | **0** |
| 存量件判废确认 | 1（A1 DPU GC 块，上游 `3389406e6a03` 已含） |

## §2 逐件

共同基线：`mainline` remote（`https://github.com/torvalds/linux`，HTTP）`fetch --depth=50`，commit
**`fe6ff8d5d675c01793b9f051d16055dd4aa75244`** = `Linux 7.4-rc5`，`make kernelversion` = **`7.4.0-rc5`**，
`git describe --tags` = `v7.4-rc4-512-gfe6ff8d5d675c`；工作树 = `wt/rel-20261130-rebase`（**build/daily 未 checkout/reset**，收工已删）。

### 2.1 A2 —— `power: supply: qcom_battmgr: do not report power_now on SM8750`

| 项 | 值 |
|---|---|
| 现役已发件 MID | **v3** `20261129091917.1324744-1-xiaqinghuan@mail.ustc.edu.cn`（2026-11-29T09:19:17Z）<br>前史：v2 `20261027132949.242685-1-…`（10-27）、v1 `20261013002124.332111-1-…`（10-13） |
| 静默天数 | 维护者最后一次发言 = `2026-10-23T13:57:29Z` ⇒ **37.99 天**<br>算式：`2026-11-30T13:45:09Z − 2026-10-23T13:57:29Z = 37 d 23 h 47 m = 37.99 d`<br>自方 v3 重发以来 = `−2026-11-29T09:19:17Z = 1 d 04 h 25 m = 1.18 d` |
| 基线 vs 件 | v3 写的是 `7.4-rc4`；本件在 **rc5 上 `apply --check` rc=0、5/5 hunk 零偏移**，`git am` rc=0 |
| checkpatch | `0 errors, 0 warnings, 0 checks, 61 lines` |
| patchwork | `15033864` state=`new`、series `1225623`（A2 SDP v3） |
| 内容级判定 | 三树 `qcom_battmgr.c`：torvalds 200/51204 B、next 200/56351 B、`sre/linux-power-supply ?h=for-next` 200/56367 B；`grep -c 'QCOM_BATTMGR_SM8750\|qcom,sm8750-pmic-glink\|sm8750_bat_psy_desc'` = **0 / 0 / 0** ⇒ **未合入，仍值得重做** |
| DT 前提 | `sm8750-mtp.dts` 200/34155 B 第 203–206 行仍列 `"qcom,sm8750-pmic-glink"`（+ `sm8550-pmic-glink` 第二） ⇒ 现象可复现 |
| **建议动作** | **12-09 只发 ping**（v3 才 1.2 天，重投会与自己在审件重复）。本目录件留作「v3 之后若被要求再 rebase」的现成输入 |

### 2.2 P3 —— `drm/msm/dpu: reject undersized gamma LUT blobs`

| 项 | 值 |
|---|---|
| 现役已发件 MID | **v2** `20261117052046.32092-1-xiaqinghuan@mail.ustc.edu.cn`（2026-11-17T05:20:46Z）；11-29 ping `179591275120.1950387.…`（`2026-11-29T00:39:11Z`） |
| 静默天数 | 自 v2 = `−2026-11-17T05:20:46Z = 13 d 08 h 24 m = 13.35 d`；自 ping = `1 d 13 h 05 m = 1.55 d`；**线程 2 封，0 人类回复** |
| 基线 vs 件 | rc5 `apply --check` **rc=0**（零偏移）、`git am` rc=0 |
| checkpatch | `0 errors, 1 warnings, 21 lines` —— W = `Unknown commit id '39a750ff5fc9'`，**浅克隆假阳性**（cgit commit 页 200；该提交 = `drm/msm/dpu: Add DSPP GC driver…`，2026-01-22） |
| patchwork | `14991578` state=`new`（同名副本 `14991581` 亦 `new`） |
| 内容级判定 | `dpu_crtc.c` torvalds/next **均 54528 B 且 md5 相同**（`01a772dcfa8401de2670a2159a5c22b9`）、`drm/msm msm-next`（gitlab）54532 B；`grep -c 'gamma_lut->length\|DPU_GAMMA_LUT_SIZE \* sizeof'` = **0/0/0** ⇒ **未合入**（`_dpu_crtc_get_gc_lut()` 仍无长度校验） |
| **建议动作** | **12-09 仍零回复 ⇒ 发 v3**（零代码改动，只是 rebase 确认）。现成件 + 既有草稿 `out/mail-20261129/p3-gamma-v3-resend-draft.txt` 可直接用 |

### 2.3 M1-U6 —— `remoteproc: qcom_q6v5_pas: release the DTB firmware after loading it`

| 项 | 值 |
|---|---|
| 现役已发件 MID | **v1** `20261027132944.242550-1-xiaqinghuan@mail.ustc.edu.cn`（2026-10-27T13:29:44Z）——**从未 ping 过** |
| 静默天数 | `2026-11-30T13:45:09Z − 2026-10-27T13:29:44Z = 34 d 00 h 15 m = 34.01 d`；线程 **1 封**（只有我们自己那封） |
| 基线 vs 件 | rc5 `apply --check` **rc=0**、`git am` rc=0；偏移 hunk#1 → 115（+21）、hunk#2 → 269（+28），**正文未改** |
| checkpatch | `0 errors, 0 warnings, 30 lines` |
| patchwork | Linux Remoteproc `14918444` state=`new`；**Linux ARM MSM 副本 `14918450` state=`handled-elsewhere`**（同一 msgid 的跨项目重复条目，无 comment、无 delegate）⇒ 读作「arm-msm 侧把它指给 remoteproc 项目」，**不是合入信号** |
| 内容级判定 | `qcom_q6v5_pas.c` torvalds 52404 B、next 52857 B、`remoteproc/linux.git ?h=for-next` 52800 B；`grep -c dtb_firmware` = **30/30/30**，成员仍在第 118 行，`release_firmware()` 仍只在失败分支（for-next 第 284 行）⇒ **未合入** |
| **建议动作** | **12-09 发首封 ping**（34 天、从未 ping；直接重投 v2 会被当催稿）。若维护者要求 rebase 再用本目录件重投 |

### 2.4 M4-c —— camss v2 系列（series `1197609`，2 枚）

| 项 | 值 |
|---|---|
| 现役已发件 MID | `20261031041154.308030-1/2/3-xiaqinghuan@mail.ustc.edu.cn`（cover + 1/2 + 2/2，2026-10-31T04:11:54Z） |
| 静默天数 | 自 v2 cover = `−2026-10-31T04:11:54Z = 30 d 09 h 33 m = 30.40 d`；**自最后人类回帖 = `−2026-11-02T09:22:10Z = 28 d 04 h 22 m = 28.18 d`**（Loic Poulain，10:22 +0100） |
| 线程 | 11 封：我方 5、**Loic 3、Bryan O'Donoghue 1**（10-29 那轮）+ 我方 v2 三封 + Loic 11-02 末封 ⇒ **不是零人类回复** |
| 基线 vs 件 | rc5 `apply --check` **2/2 rc=0**（零偏移）、`git am` 2/2 rc=0 |
| checkpatch | 1/2 = `0E/0W/70 lines`；2/2 = `0E/0W/134 lines` |
| patchwork | `14928873` / `14928872` 均 state=`new`（series 级 `state`/`check` 字段为 `null`，不采信，按 patch 级读） |
| 内容级判定 | `camss-csid.c` torvalds/next **均 32305 B、md5 同**（`75da63c01b444d2be7716294f1fd8588`），`grep -c '^disable_clocks:\|^put_parent:'` = **0/0**；`camss-video.c` 两树 **20045 B、md5 同**（`ce4b9027f0bdb1419827cb0af0c47117`），`camss_video_subdevs_set_stream` = **0/0** ⇒ **未合入** |
| 维护者树 | **取不到**（真 media tree 在 git.linuxtv.org，Anubis 反爬挡住；`mchehab/linux-media.git` 是 6 年前古树）⇒ 记缺口，见 §4 |
| **建议动作** | **顺序：先回 Loic（M4 lane）⇒ 12-09 再 ping**。Loic 11-02 的意见未被 v3 处理前重投等于无视 review |

### 2.5 存量件确认判废：A1（`m2-2026-10-13/0001-drm-msm-dpu-add-the-missing-GC-block…`）

`git apply --check` 在 rc5 上 **rc=1**（`dpu_hw_catalog.c:428` 冲突），原因 = 内容已在上游：
rc5 的 `sm8750_dspp_sblk`（第 428–433 行）已有

```
	.gc = {.name = "gc", .base = 0x17c0,
		.len = 0x40, .version = 0x10008},
```

即 2026-10-13 撤稿所依据的 `3389406e6a03` 已进 mainline。**判废维持，不从 `m2-2026-10-13/` 复制任何东西进新目录。**

## §3 现成可发件 + 独立复跑命令

现成件（新目录，未 commit）：

```
patches/upstream/rebase-20261201/
├── README.md
├── GATES.md
├── a2-battmgr/0001-power-supply-qcom_battmgr-do-not-report-power_now-on.patch
├── p3-dpu-gamma/0001-drm-msm-dpu-reject-undersized-gamma-LUT-blobs.patch
├── m1-u6-pas-dtbfw/0001-remoteproc-qcom_q6v5_pas-release-the-DTB-firmware-af.patch
└── m4-c-camss-v2/0001-media-camss-csid-unwind-the-power-on-path-through-a-.patch
                   0002-media-camss-video-factor-pipeline-stream-on-off-into.patch
```

**父代理可独立复跑（一条串，rc5 基线 + 6 件 apply/am + checkpatch；期望 `6/6 rc=0`、`0 ERROR`）**：

```sh
cd /home/xuqianhui/y700-elden
timeout -k 5 300 git -C build/daily fetch --depth=50 mainline master
W=/home/xuqianhui/y700-elden/wt/chk-$(date +%s)
timeout -k 5 300 git -C build/daily worktree add "$W" mainline/master   # 绝对路径
( cd "$W" && make kernelversion && git describe --tags HEAD )
for f in /home/xuqianhui/y700-elden/patches/upstream/rebase-20261201/*/*.patch; do
  ( cd "$W" && timeout -k 5 60 git apply --check "$f" ; echo "apply rc=$? $f" )
done
( cd "$W" && timeout -k 5 300 git -c user.name=chk -c user.email=chk@local am --keep-cr \
    /home/xuqianhui/y700-elden/patches/upstream/rebase-20261201/*/*.patch; echo "am rc=$?" )
for f in patches/upstream/rebase-20261201/*/*.patch; do
  perl build/daily/scripts/checkpatch.pl --strict --no-tree - < "$f" | tail -1
done
timeout -k 5 120 git -C build/daily worktree remove --force "$W" && ls wt/
```

（`git am` 那行只对**不同文件**的 5 个补丁有效，顺序无关；如需按件验，删掉 glob 逐个跑。）

内容级三树 grep 的完整可复跑命令见 `patches/upstream/rebase-20261201/GATES.md` §4（含每个 URL 与期望计数）。

静默天数复算（写死不依赖本报告）：

```sh
now=$(date -u +%s); for t in 2026-10-23T13:57:29Z 2026-11-29T09:19:17Z 2026-11-17T05:20:46Z \
  2026-10-27T13:29:44Z 2026-10-31T04:11:54Z 2026-11-02T09:22:10Z; do
  awk -v a=$now -v b=$(date -u -d "$t" +%s) -v t=$t 'BEGIN{printf "%s %.2f d\n", t, (a-b)/86400}'; done
```

## §4 诚实缺口

1. **未编译**：本轮只做到 apply + checkpatch。理由与补跑命令在 `GATES.md` §3（5 个补丁正文与已发件逐字节相同，11-29 一轮已在 rc3/rc4 编译干净，且 5 个目标文件在 rc5 上 md5/字节数与 rc4 同）。**没有 `build-slot take/drop` 动作**。
2. **DT 门 N/A 但有前提**：5 个补丁 0 个 DT/yaml 文件 ⇒ `dt_binding_check`/`dtbs_check` 无输入；A2 的 DT 前提（`sm8750-mtp.dts` compatible）已单独核 200。
3. **M4-c 的维护者树取数失败**：`git.linuxtv.org/media_tree.git` 被 Anubis（"Making sure you're not a bot"）挡住，`/plain/` 各种写法都返回 7044 B 挑战页；kernel.org 上的 `mchehab/linux-media.git` 是 6 年前古树（`camss-csid.c` 1394 行、旧宏名）⇒ 该类判据只到「torvalds + next + patchwork state」，**缺维护者树一环**。
4. **remoteproc 维护者树有两个陷阱，已在本轮避开但要留在台账**：`andersson/remoteproc.git ?h=for-next` 是 **5 年前废弃树**（文件 843 行、`dtb_firmware` 0 命中），用它会把 M1-U6 误判成「已被上游做掉」；正确树是 `remoteproc/linux.git ?h=for-next`（52800 B）。
5. **A2 v3 的存在说明任务背景过时**：本报告按现查事实改写动作建议（12-09 = ping）。若父代理台账仍按「A2 待重投 v3」记，需要同步改 `TASKS/UPSTREAM.md` M2 行与 D10 表口径。
6. **P3 的 1 个 checkpatch W 未「修掉」**：它是 `Fixes:` 指向的提交在浅历史里查不到（cgit 200 已证存在）。若 12-09 真发 v3，建议在发送机用**完整历史**的树跑 checkpatch，把 0/0 写进 cover，避免它出现在 lore 里被误读。
7. **M4-c 的 Loic 意见未读全文**：本报告只确认了时间戳与作者（线程 11 封），意见条目归 M4 lane（`TASKS/UPSTREAM.md` M4 行 + `reports/m4-camss-*`）；本轮未重读正文、未起草回复。

## §5 台账同步建议（只写建议，不改 TASKS）

| 行 | 现文 | 建议改成 |
|---|---|---|
| M2 / A2 | 「12-09 仍静默则 rebase 重做」 | 「11-29T09:19:17Z 已发 v3（rc4 基线）；rc5 `apply` rc=0；**12-09 只 ping**」 |
| M2 / P3 | 同上 | 「12-09 仍零回复 ⇒ 发 v3（零代码改动）；现成件 = `patches/upstream/rebase-20261201/p3-dpu-gamma/`」 |
| M1-U6 | 「12-09 仍静默则 ping 或判废」 | 补「**从未 ping**（线程 1 封）；rc5 `apply` rc=0；arm-msm 副本 patchwork = `handled-elsewhere`」 |
| M4-c | 「在审 28.9 天、零人类回帖」 | **错**：Loic 2026-11-02T09:22:10Z 有实质回帖 ⇒ 「等我方回 Loic（28.18 天）」 |
