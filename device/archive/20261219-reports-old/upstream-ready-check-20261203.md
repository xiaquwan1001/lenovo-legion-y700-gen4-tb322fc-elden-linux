# D2 上游化 · 可发性与基线漂移现查（2026-12-03，lane A / L1）

> **性质**：纯只读。全过程只有匿名 HTTP GET（cgit `plain/`、`git ls-remote`、patchwork REST、lore 过 Anubis 取档）与本地 `grep` / `git apply --check`。
> **零改动**：未碰任何 `patches/upstream/**/*.patch`、`.pi/plans/**`、`TASKS/**`；零 `git push` / `git send-email` / `glab|gh` 写 / `curl -X POST`；零设备操作（未跑 `ssh`/`adb`/`fastboot`，连 `device-ctl who` 都没跑）。
> **取数时刻**：`2026-12-03T13:37Z – 14:05Z`（= 21:37–22:05 CST）；下文所有「静默天数」按 `now = 2026-12-03T14:00Z` 算。
> **判定口径**（四态）：**可发** = 内容级未进树 + old blob 与目标基线逐字节相同（`git apply --check` rc=0）；**等回信** = 在飞且未到我方自设到期闸；**需 rebase** = 目标基线 blob 已漂 ⇒ 在途件不能原样应用；**作废** = 已被上游覆盖 / 被维护者否定到无可改。
> **重要前提（会压过本报告一切「可发」判定）**：`TASKS/UPSTREAM.md` §7 末「发信频率政策（2026-12-02 用户裁决，**当前生效**）」= **Linux 上游暂时不发邮件**，被它点名挡住的件含 `nt36536`/`novatek`/`aw88461` 后续版本。本报告只判**技术可发性**，外发一律要该政策先解除 + `send-approval.sh --request/--approve`。

## §0 基线现查（不抄文档，本轮自取）

| 项 | 读数 | 命令（§R0 有原始输出） |
|---|---|---|
| **mainline** | **`7.4.0-rc5`**，`master` HEAD = **`d06ce6f1eb5eeffd4ebcfde345dc34a98131d106`**（`Merge tag 'for_linus' … mst/vhost`，2026-12-02 17:16:28 -0800） | cgit `plain/Makefile` + `git ls-remote refs/heads/master` |
| mainline 最新 tag | **`v7.4-rc5`** → commit `fe6ff8d5d675c01793b9f051d16055dd4aa75244`（**rc6 未出**） | `git ls-remote refs/tags/v7.4-rc*` |
| **linux-next** | **`7.4.0-rc5`** 基，快照 = **`next-20261202`** → commit `799dd936553182df5770dde7f38d94c8337df75a`（`Add linux-next specific files for 20261202`，2026-12-02 15:03:22 +0000） | cgit `plain/Makefile?h=master` + `git ls-remote --tags refs/tags/next-202612*` |
| 相对 12-01 报告的漂移 | 12-01 记 mainline HEAD `19cc08c1a6a6`（2026-11-30T21:12Z）→ 本轮 `d06ce6f1eb5e`（2026-12-02T17:16Z）= **+2 天**；tag 仍是 rc5 ⇒ **合并窗口内没有新 rc**，漂移只发生在 master 内容上 | 差值 |

**结论先行（数字）**：本轮核 **14 个对象 / 26 个被改文件**；对 **mainline `d06ce6f1eb5e`** 逐枚 `git apply --check` = **21/21 rc=0（零漂移，单一 worktree 一次跑完，读数见 R15）**；对 **linux-next `next-20261202`** 另有 3 处**真实漂移**（A2 的 `qcom_battmgr.c`、M8 的 `sm8750.dtsi`、dwc3 的 `roles/class.c`）⇒ 见 §R9/R10/R11。

## §1 现查读数（每条 = 命令 + 原始输出 + 判定）

### R0 · 基线（mainline / linux-next 版本号）

```sh
curl -sS "https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/Makefile" | head -6
curl -sS "https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git/plain/Makefile" | head -6
git ls-remote https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git refs/heads/master 'refs/tags/v7.4-rc*'
git ls-remote --tags https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git 'refs/tags/next-202612*'
```
```
VERSION = 7 / PATCHLEVEL = 4 / SUBLEVEL = 0 / EXTRAVERSION = -rc5     ← torvalds
VERSION = 7 / PATCHLEVEL = 4 / SUBLEVEL = 0 / EXTRAVERSION = -rc5     ← linux-next
d06ce6f1eb5eeffd4ebcfde345dc34a98131d106	refs/heads/master
fe6ff8d5d675c01793b9f051d16055dd4aa75244	refs/tags/v7.4-rc5^{}
799dd936553182df5770dde7f38d94c8337df75a	refs/tags/next-20261202^{}
```
**判定：基线成立 —— 两树同为 `7.4.0-rc5`；mainline 无 rc6，next 最新快照 = `next-20261202`。**（任何以 `7.4-rc3/rc4/rc5` 为基线的旧备料，落 mainline HEAD 仍可，见 §R1。）

### R1 · 「12-09 到期件」4 组 / 5 枚（A2 v3 · P3 · M1-U6 · M4-c v2）对 mainline = 零漂移

```sh
for f in patches/upstream/rebase-20261201/*/*.patch; do
  sed -n 's/^index \([0-9a-f]*\)\.\..*/\1/p' "$f" | head -1   # 补丁记录的 old blob
done
# 取 mainline HEAD 当前 blob，本地重算 git hash-object 比对
curl -sS "https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/<path>" -o /tmp/urc/<n>
git hash-object /tmp/urc/<n>
```
```
drivers/power/supply/qcom_battmgr.c        patch_old=58e238e6fb2a1  mainline=58e238e6fb2a157c7c8b94ab10bcef90332df075 (51204 B)
drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c   patch_old=77a2d1f6700d0  mainline=77a2d1f6700d0a956b95785c40e3f0eabf0ba967 (54528 B)
drivers/remoteproc/qcom_q6v5_pas.c         patch_old=e7dfad27e5263  mainline=e7dfad27e526331f1fb9debe9ef3294ed723b8fd (52404 B)
drivers/media/platform/qcom/camss/camss-csid.c   patch_old=51f20907ffde6 mainline=51f20907ffde6ad2a40b787fdee6d6525e7603a2 (32305 B)
drivers/media/platform/qcom/camss/camss-video.c  patch_old=0852eb6f13154 mainline=0852eb6f13154cfae7147ce39d22de64d14a5cba (20045 B)
```
内容级（是否已被上游用别的写法做掉）：`grep -c 'do not report power_now' mainline:qcom_battmgr.c` = **0**、`grep -c 'blob->length' mainline:dpu_crtc.c` = **0**、`_dpu_crtc_get_gc_lut()`（mainline 行 818）仍是 `lut = (struct drm_color_lut *)state->gamma_lut->data;` 后无长度校验、`qcom_q6v5_pas.c` 的 `release_firmware()` 仍只在失败分支（行 284）。
**判定：四件全部「未进树 + 零 rebase」⇒ 技术面可发（但见 §3 的发信政策与「只 ping 不重投」口径）。**

### R2 · A2 battmgr v3（M2/A2）= 等回信；但对 **linux-next / sre:for-next 已漂移**

```sh
timeout 240 python3 scripts/lore-fetch-raw.py all 179591275120.1950387.17579495841689048012@mail.ustc.edu.cn -o /tmp/lore-p3   # 过 Anubis
# 线程页 /all/<mid>/t/ 的 outline + "N+ messages in thread"
```
```
A2 v3 (new thread): 25+ messages in thread   v3 = 2026-11-29 09:19，我方 ping = 2026-11-29 00:39
>= 2026-11-29 的作者计数: Counter({'Qianhui Xu': 2, '[PATCH v3]': 2})      ← v3 之后 0 封人类回帖
维护者最后发言（线程内日期列表）: 2026-10-23（Konrad Dybcio）⇒ 已 41 天未发言
```
```sh
cd /tmp/ac4/w && cp <linux-next 的 qcom_battmgr.c> drivers/power/supply/qcom_battmgr.c
git apply --check patches/upstream/battmgr-sdp-20261129-v17/0001-*.patch
```
```
error: 打补丁失败：drivers/power/supply/qcom_battmgr.c:24
error: drivers/power/supply/qcom_battmgr.c：补丁未应用
```
（真 rc=1。上面两行 `error:` 即失败原文；我脚本里的 `echo rc=$?` 取到了管道尾端 `head` 的退出码 ⇒ 该处 rc 不作证据，按 stderr 判读。同一坑在 M4-c 的一次重跑里也出现过，已用干净的 worktree 重取。）
`git ls-remote --heads …/sre/linux-power-supply.git | grep for-next` → `d0ba35a63e51`；`sre:for-next` 的 `qcom_battmgr.c` = **56367 B**、`grep -c QCOM_BATTMGR_TAOYAO` = **4**，与 `linux-next` 的 56351 B **只差一行**（`devm_kzalloc_obj()` ↔ `devm_kzalloc()`）；`grep -c 'QCOM_BATTMGR_SM8750|sm8750_bat_props|sm8750_bat_psy_desc'` = **0** ⇒ **A2 未被上游覆盖**，漂移纯粹来自 Xiaomi Taoyao 支持落地（enum 新增 + `of_variants` 新增表项）。
**判定：等回信（到期闸 2026-12-09）。12-09 若仍静默 = 发第二封 ping，不重投；真要出 v4 必须先 rebase 到 `next/sre:for-next`（两处上下文，11-29 已记账）。**

### R3 · P3 gamma LUT（M2/P3）= 等回信（唯一一件「重发即投」零障碍）

```sh
timeout 240 python3 scripts/lore-fetch-raw.py all 20261117052046.32092-1-xiaqinghuan@mail.ustc.edu.cn -o /tmp/lore-p3t
```
```
P3 v2 (base): 2+ messages in thread
  2026-11-17  5:20 [PATCH v2] drm/msm/dpu: reject undersized gamma LUT blobs   Qianhui Xu
  2026-11-29  0:39 ` Qianhui Xu            ← 唯一回帖 = 我方 ping；人类回帖 0
```
`drm-misc-next` 的 `dpu_crtc.c` hash = `77a2d1f6700d0…`（与 mainline 逐字节相同）；`grep -c blob->length drm-misc-next:dpu_crtc.c` = **0**。
**判定：等回信（ping 至今 4 天）⇒ 12-09 前不动。技术面 = 对 mainline 与 `drm-misc-next` 双基线 `git apply --check` 均 rc=0，届时若要重发是最省事的一件。**

### R4 · M1-U6 `qcom_q6v5_pas` DTB fw = 需首封 ping（34 天、从未 ping）；三树均未合入

```sh
curl -sS …/remoteproc/linux.git/plain/drivers/remoteproc/qcom_q6v5_pas.c?h=for-next   # 正确树（andersson 树是 5 年前废弃树，见 12-01 报告 §4.4）
```
```
remoteproc/linux.git  for-next = 7147eb7efb17
mainline        52404 B  hash=e7dfad27e526331f1fb9debe9ef3294ed723b8fd  const struct firmware *dtb_firmware; → 1（仍在 struct 里）
linux-next      52857 B                                                  release_firmware() 仅失败分支（行 284）
remoteproc for-next 52800 B                                               dtb 成员命中 1 ⇒ 未做
```
`git apply --check`（对 mainline blob）：**rc=0**（12-01 记的 `@@ -115/+21`、`@@ -269/+28` 是相对当年 rc3 基线的既有偏移，本轮 blob 未变 ⇒ 偏移不变）。
**判定：需动作 = 12-09 发**首封** ping（挂 v1，不重投 v2）；未合入 + 零 rebase ⇒ 不构成「作废」证据。**

### R5 · M3-DTS v10：`qcom.yaml` `grep -c elden` **三处全 0** = 1/2 未被取件

```sh
for t in torvalds/linux next/linux-next; do curl -sS …/$t.git/plain/Documentation/devicetree/bindings/arm/qcom.yaml; done
curl -sS "…/qcom/linux.git/plain/Documentation/devicetree/bindings/arm/qcom.yaml?h=for-next"
grep -c elden <每个文件>
```
```
mainline (39790 B)  grep -c elden → 0        lenovo 命中 9 条（yoga/thinkpad/miix/…）无 elden
linux-next (41024 B) grep -c elden → 0
qcom/linux for-next (41200 B) grep -c elden → 0        for-next HEAD = 1efdc78dced9
mainline / linux-next 的 arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts → HTTP 404 / 404
```
lore `elden-dts v10` 线程（cover `20261126052057.1544590-1`）= `4+ messages`，非我方回帖只有 `2026-11-26 5:30 sashiko-bot`；patchwork devicetree `?q=elden` 最新 = `15024594 2026-11-26T05:20:57 [v10,2/2]`（其后无新代次）。
**判定：等回信 + 观察判据未触发 ⇒「12-10 发一封 ping（不发 v11）」的原口径成立。发信政策未解除 ⇒ 该 ping 属需用户批准事项。**

### R6 · M3-DTS v10 2/2 的「等 binding」前提**已经变了（正向）**

```sh
curl -sS -o /dev/null -w "%{http_code}\n" …/torvalds/linux.git/plain/Documentation/devicetree/bindings/regulator/willsemi,wl2868c.yaml
curl -sS …/next/linux-next.git/plain/Documentation/devicetree/bindings/regulator/willsemi,wl2868c.yaml
curl -sS "…/broonie/regulator.git/plain/…willsemi,wl2868c.yaml?h=for-7.5"
```
```
mainline  HTTP 404
linux-next HTTP 200 size 2444
broonie/regulator for-7.5 / for-next HTTP 200 size 2444
```
v10 cover 原文（`archive/topics/patches-upstream/elden-dts-v10-20261126/v10-0000-cover-letter.patch` 行 13–21）：`2/2 waits on willsemi,wl2868c … not in v7.4-rc3, the base of this series … Taking 1/2 now and 2/2 after 7.5-rc1 is fine with me and needs no repost.`
**判定：可发的条件在变好 —— binding 已进 `linux-next`（rc5 基）⇒「等 7.5-rc1」的时钟已开始走；v10/v11 都不需要为此重投（cover 已写明合并顺序）。**

### R7 · M4-c camss v2 = 等我方回 Loic（不是等上游）；且 next 已把 camss 动了

```sh
curl -sS --http1.1 "http://patchwork.linuxtv.org/api/1.2/patches/?q=camss&series=32920"
```
```
168136 2026-10-31T04:11:53 new pending | [v2,1/2] media: camss: csid: unwind the power-on path through a single
168139 2026-10-31T04:11:54 new pending | [v2,2/2] media: camss: video: factor pipeline stream on/off into a hel
```
内容级 + 漂移：`mainline camss-csid.c 32305 B / camss-video.c 20045 B` → 两枚 `git apply --check` **rc=0**；但 **`linux-next camss-csid.c` = 34137 B、`camss-video.c` = 20490 B**（与 old blob 不同 ⇒ 在 rc5→next-20261202 之间被改过）。
`state=new` 按 `PITFALLS #724` 不作证据，只取「`comments` 计数 + 日期」这一项：v2 在 list 上已 **33.9 天**，而台账既有事实 = **Loic Poulain 2026-11-02T09:22:10Z 已给实质回帖**（`archive/20261219-reports-old/upstream-rebase-prep-20261201.md` §4 口径更正）。
**判定：等我方回复（欠 31 天）——先回 Loic，再谈 ping；重投 v3 需要先 rebase 到 next。这不是「零人类回复所以可以 ping」的一件。**

### R8 · M6 DSI-PHY v3 = 拿到 R-b、零回复 ⇒ 不发 v4（判定=等，不是可发）

```sh
grep -c PLL_SYSTEM_MUXES <mainline dsi_phy_7nm.c>   # 以及 mainline / next / drm-misc-next 三处 hash 对照
```
```
mainline       47664 B hash=ce86dbf618893021164dbe99792620a3f311dd30  PLL_SYSTEM_MUXES=2（行 417/439）
linux-next     同 hash=ce86dbf618…                                   ← 未取件
drm-misc-next  同 hash=ce86dbf618…                                   ← 未取件
git apply --check v3 → rc=0（obs：v3 的 +writel(0xc0,…) 在 dsi_7nm_phy_enable() 的 CMN_CTRL_0 写之后）
lore v3 线程: 2+ messages，非我方回帖 = [('2026-11-27','Dmitry Baryshkov')]   ← Reviewed-by，已 6 天
```
**判定：等（不发 v4，零代码改动；`Cc: stable` 已按 11-29 定稿处理）。观察判据不变：`dsi_7nm_phy_enable()` 内出现该写 = 已取件；本轮三树计数仍 2 ⇒ 未取件。**

### R9 · M3 dwc3 v17（在飞第 3 天）对 mainline 干净、但 **`usb-next` 已漂 `roles/class.c`**

```sh
grep '^index ' patches/upstream/dwc3-v17-20261130/v17-000{1,2,3}*.patch      # 记录 6 个 old blob
for f in …snps,dwc3-common.yaml drivers/usb/roles/class.c drivers/usb/dwc3/{core.c,core.h,debugfs.c,drd.c}; do
  curl -sS "…/torvalds/linux.git/plain/$f"; git hash-object <下载件>; done
git ls-remote --heads "…/gregkh/usb.git" | grep -E 'next'
```
```
v17-0001 yaml    old=6c0b8b653824  mainline=6c0b8b6538246adf746fe7ccd6df936131c61444  ← 同
v17-0002 class.c old=edec139b68b5  mainline=edec139b68b52f26d3480649bb45bbf230d24cad  ← 同
v17-0003 core.c/core.h/debugfs.c/drd.c  old=f4aa6a01e500/267c922ca11b/01ebd73198e0/f3e37d383627  ← 4/4 同
git apply --check v17-000{1,2,3} → rc=0 / rc=0 / rc=0
gregkh/usb usb-next: class.c = 8ea703e63ffbd38c500f69a63fcfd01c25a021df   ← 与 mainline 不同 ⇒ 2/3 落在 usb-next 上会冲突
lore v17 线程: 5+ messages，非我方回帖 = 无（Greg KH / Thinh 均未回，2026-11-30 投出后 3 天）
```
**判定：等回信（3 天，不动）。备料注记：若将来需要 v18，`drivers/usb/roles/class.c` 要对着 `usb-next` 重切，而不是对着 mainline。**

### R10 · M8 mdss v6（12-02 已投）对 mainline 干净，但 3/3 的 `sm8750.dtsi` 相对 **next 已漂**

```sh
grep -h '^index ' patches/upstream/m8-mdss-v6-20261202/000{1,2,3}*.patch
curl -sS "…/torvalds/linux.git/plain/<4 files>"; git hash-object …
cd <worktree with next 的 sm8750.dtsi> && git apply --check patches/upstream/m8-mdss-v6-20261202/0003-*.patch
```
```
0001 mdss-common.yaml      old=c6305a6e03346 mainline=c6305a6e033467b9a089d16aad27128f49427e78  ← 同
0001 qcom,sm8750-mdss.yaml old=46dc0d28da29a mainline=46dc0d28da29a84c40b809d693e7f988edb41495  ← 同
0002 msm_mdss.c           old=9087c4b290dba mainline=259d362475c81f6ab5d5103e0ce3a05c74fab880  ← 不同（但 apply --check 仍 rc=0，纯上下文）
0003 sm8750.dtsi          old=dd738d13df    mainline=cf947acc5760… / next=d8a853c31eeb…        ← 均不同
git apply --check 0001/0002/0003（mainline blob）→ rc=0 / rc=0 / rc=0
lore v6 线程: 6+ messages，非我方回帖 = [('2026-12-02','sashiko-bot')]（人类 0）
mainline/next 的 msm_mdss.c 均 15679 B、mdss-common.yaml `resets:` 仍 1 条；next 的 sm8750.dtsi 有 `mdss_mdp: display-controller@ae01000` ⇒ 我方形状未进
```
**判定：等回信（1 天）+ 备料风险登记：12-09 前后若要动 M8，只能动 message，diff 得对 next 重验。**（本轮不改任何补丁。）

### R11 · G-E1 aw88461 v3 = 等回信，且**对 mainline 与 `sound/for-next` 双基线均可用**

```sh
grep -h '^index ' patches/upstream/aw88461-20261201-v3/000{1,2}*.patch
curl -sS "…/broonie/sound.git/plain/sound/soc/codecs/Kconfig?h=for-next"; git hash-object …; grep -c aw88461 …
```
```
0001 awinic,aw88395.yaml  old=b9abb10942ba  mainline=b9abb10942badc81629e8446c3d932b27b30d747   ← 同
0002 Kconfig             old=ba59dabeeccd  mainline=ba59dabeeccde59e3ed257db5f8f14c395b32b5c   ← 同
0002 Makefile            old=3826f9e4fce8  mainline=3826f9e4fce8a219ac06ae2496fed83d5cd273ec   ← 同
sound/soc/codecs/aw88461.c                       mainline HTTP 404
sound for-next Kconfig   hash=169427d43898…  grep -c aw88461 → 0      ← 未取件
sound for-next awinic,aw88395.yaml  hash=b9abb10942ba…                ← 与 mainline 同 ⇒ binding 侧无漂移
git apply --check 0001 → rc=0；lore v3 线程 3+ messages，非我方回帖 = 无（2026-12-01 投出，2.9 天）
```
**判定：等回信；12-09 口径按台账「无评论则不主动 ping」不变。**

### R12 · G-E3 nt36536 触屏 v5 与 G-E2 aw86927 v4：机器人之外 0 人类回帖

```sh
curl -sS "…/torvalds/linux.git/plain/drivers/input/touchscreen/novatek-nvt-ts.c"; git hash-object …
curl -sS "…/dtor/input.git/plain/drivers/input/misc/aw86927.c?h=next"; grep -c AW86937 …
```
```
novatek-nvt-ts.c mainline = fa718a99e2ba5f08ae7e4c3bffff136dcd516c0c（9061 B）== v5 0001 的 old blob；novatek-nvt-ts-spi.c → HTTP 404
git apply --check 0001（v5）→ rc=0
lore v5 线程: 9+ messages，非我方回帖 = 无；lore v4 线程: 9+ messages，非我方 = [sashiko-bot]（机器人）
dtor/input master==next（0d4a5266e498）aw86927.c 24592 B，grep -c AW86937 → 0；aw86927 v4 线程 7+ messages，人类回帖 0
```
**判定：G-E3 = 等回信，且 v5/v6 属发信政策点名「不发」的件；G-E2 aw86927 v4 = 等 Dmitry 回信（9.7 天）⇒ 12-09 是它的第一次 ping 候选。**

### R13 · 新事件：`novatek-nt36536-panel` v3 于**今天**收到 Neil Armstrong 3 封（2× R-b + 1× 否定）

```sh
# lore /all/20261202090911.3987891-1-…/t/ 逐消息抽取（过 Anubis，非二手）
```
```
FROM: Neil Armstrong | 2026-12-03 10:18  → "Reviewed-by: Neil Armstrong <neil.armstrong@linaro.org>"   （v3 2/4）
FROM: Neil Armstrong | 2026-12-03 10:19  → "Reviewed-by: Neil Armstrong <neil.armstrong@linaro.org>"   （v3 3/4）
FROM: Neil Armstrong | 2026-12-03 10:20  → "This is a hack, fix it in the core instead"                （v3 4/4）
mainline 与 drm-misc-next 的 panel-novatek-nt36536.c 均 hash=8bd1256501680543fd95a9649f5da33d1508793e（未取件，也未漂）
```
**判定：1/4–3/4 = 可发（已拿 R-b，无需我方动作，等维护者取件）；4/4 = 需按评审改向** —— 它否掉的正是我们 12-02 写在 commit message 里「不采纳搬到 core」的那条决定（`out/mail-20261202/panel-4of4-reply-A.draft.txt` 是当时准备的答复，属外发 ⇒ 需批）。

### R14 · 已否定件复核：`sm8250 widgets`（已撤）与 `spmi-flash-led`（已撤）均未悄悄进树

```sh
curl -sS "http://patchwork.kernel.org/api/1.2/patches/?msgid=20261201130828.3644649-1-…"        # withdraw 回执
curl -sS "…/lee/leds.git/plain/Documentation/devicetree/bindings/leds/qcom,spmi-flash-led.yaml?h=for-leds-next"; grep -c battery- …
```
```
widgets 线程: 5+ messages = [我方 patch, Srini NAK 12-02 08:50, Mark Brown 10:28, 我方 15:18, Mark Brown 17:52]  ← 无 v2
qcom,spmi-flash-led.yaml  mainline 3388 B / for-leds-next 3388 B，grep -c 'battery-' → 0（两树同）
```
**判定：两件 = 作废（维持），无需动作。Mark Brown 的硬约束仍在：**重做 `widgets` 时必须沿用 `audio-graph.yaml` 里已有的 description 措辞**，不自撰。**

### R15 · 投递前漂移总读数（21 枚一次跑完，可整段复现）

```sh
rm -rf /tmp/final/w && mkdir -p /tmp/final/w && cd /tmp/final/w && git init -q .
# 先把 21 待核补丁碰到的文件从 mainline 取到工作区（用 §R0/R1 的 curl 命令），再逐枚：
for p in <§R15 覆盖集里的 21 枚补丁>; do git apply --check "$p" || echo "FAIL $(basename $p)"; done
```
```
git apply --check vs mainline d06ce6f1eb5e: 21/21 rc=0     ← 无 FAIL 行
```
覆盖集 = `rebase-20261201/{a2-battmgr, p3-dpu-gamma, m1-u6-pas-dtbfw, m4-c-camss-v2×2}` + `m4-camss-v2-20261031/v2-000{1,2}` + `battmgr-sdp-20261129-v17` + `dpu-gamma-lut-v2-20261113-sent-20261117` + `m1-pas-dtbfw-20261027` + `pstore-ram-initrd-overlap/0002` + `m6-dsi-phy-v3` + `dwc3-v17-20261130×3` + `aw88461-20261201-v3/0001` + `nt36536-ts-…-v5/0001` + `novatek-nt36536-panel-v3/0001` + `m8-mdss-v6×3`。
**判定：现役/备料件对当前 mainline 头部零 rebase；「需 rebase」只出现在维护者树 / `linux-next` 基线上（§R2/R7/R9/R10）——⇒ 投递前必须先定目标树（mainline vs 维护者 for-next）。**

## §2 判定汇总（14 对象）

| 对象 | 最新代次 | 对 mainline `d06ce6f1eb5e` | 对 next / 维护者树 | 人类回帖 | 判定 |
|---|---|---|---|---|---|
| M2/A2 battmgr | v3（11-29） | apply rc=0 | **next / sre:for-next 漂移**（Taoyao 落地） | 0（v3 后） | **等回信**（12-09 ping；出 v4 需 rebase） |
| M2/P3 gamma LUT | v2 + ping（11-29） | rc=0 | `drm-misc-next` 同 blob | 0 | **等回信** |
| M1-U6 q6v5_pas DTB fw | v1（10-27，从未 ping） | rc=0 | remoteproc/next、next 均未合入 | 0 | **等回信 → 12-09 首封 ping** |
| M4-c camss | v2（10-31） | rc=0 | **next 两文件已漂** | Loic 已回（欠我方 31 天） | **等我方回 Loic**（先回再 ping） |
| M3 dwc3 | v17（11-30） | 3/3 rc=0 | **usb-next 漂 `roles/class.c`** | 0 | **等回信** |
| M3-DTS elden | v10（11-26） | （binding 门另判） | `qcom.yaml elden=0` ×3 处；DTS 404 | 0（仅 sashiko） | **等回信**（12-10 ping，不发 v11） |
| M6 DSI-PHY | v3（11-26） | rc=0 | mainline/next/drm-misc-next 未取件 | Dmitry **R-b**（11-27） | **等**（不发 v4） |
| M8 mdss | v6（12-02） | 3/3 rc=0 | **next `sm8750.dtsi` 已漂** | 0（仅 sashiko） | **等回信** |
| M11 pstore | v1 + ping（11-25） | `ram.c` `apply` rc=0；`initrd.h`/`initramfs.c` **old blob 已漂** | kees `for-next/pstore` ram.c 与 mainline 同、`initrd_phys_range` 命中 **0** | 0 | **等回信**（12-14 再评估；不补 ping） |
| G-E1 aw88461 | v3（12-01） | 3/3 rc=0 | sound `for-next` 未取件、binding 无漂 | 0 | **等回信**（不 ping） |
| G-E2 aw86927 | v4（11-24） | — | dtor `next` `AW86937`=0 | 0 | **等回信**（12-09 ping 候选） |
| G-E3 nt36536-ts | v5（12-02） | 0001 rc=0 | mainline 无 spi 变体 | 0（仅机器人） | **等回信**（政策点名不发） |
| N2 nt36536-panel | v3（12-02） | 1/4 rc=0 | `drm-misc-next` 同 blob | **Neil 3 封：2×R-b + 「This is a hack」** | **1/4–3/4 可发/等取件；4/4 需改向** |
| T82 0001/0002 | 已撤 | — | 均未进 leds 树 | — | **作废** |

## §3 2026-12-09 到期动作表

「门禁」= 是否需要**新**门禁（现有 `send-preflight.sh` G1–G6 + `send-approval.sh` + `patch-claim-check.sh` 视为已有，不计「新」）。

| # | 对象 | 触发条件（到 12-09 时的现态判据） | 动作 | 需要新门禁？ | 需用户批准？ |
|---|---|---|---|---|---|
| 1 | **M2/A2 battmgr v3** | lore 线程 v3 之后仍 0 人类回帖（复算 `≥ 2026-11-29 的作者计数`） | 发**第二封 ping**（挂 v3；不重投） | 否 | **是**（发信政策未解除） |
| 2 | **M2/P3 gamma LUT** | 同上（v2 线程仍 2 封） | 第二封 ping；若维护者要 rebase ⇒ 用 `rebase-20261201/p3-dpu-gamma`（本轮 rc=0） | 否 | **是** |
| 3 | **M1-U6 q6v5_pas** | 从未 ping 且 v1 线程仍 1 封 | 发**首封 ping**（挂 v1） | 否 | **是** |
| 4 | **M4-c camss v2** | Loic 11-02 回帖仍未答 | 先回 Loic（逐条答），再决定是否 ping；**不重投 v3**（要重投须对 `next` rebase） | 若重投 ⇒ 需「对维护者树重切 + 复跑 apply」的判据（可用现成 `gate-upstream-dtbs.sh` 之外的 apply 门） | **是**（回信按政策也在暂缓面内） |
| 5 | **G-E2 aw86927 v4** | dtor/next 仍 `AW86937=0` 且线程仍 0 人类回帖 | 一封礼貌 ping（挂 v4） | 否 | **是** |
| 6 | **M3-DTS v10**（12-10 闸） | `grep -c elden qcom.yaml` 三处仍 0 + 线程无人类回帖 | 一封 ping（**不发 v11**） | 否 | **是** |
| 7 | **M11 pstore**（12-14 闸，非 12-09） | kees/next/mainline 三树 `initrd_phys_range` 仍 0 命中；ping（11-25）仍无回复 | 12-14 再评估：只投一次 v2 或维持静默；`initrd.h`/`initramfs.c` old blob 已漂 ⇒ **v2 必须先 rebase** | **是**（「old blob 漂移 ⇒ 强制 rebase 后才允许重投」目前无机器门） | **是**（若要 v2） |
| 8 | **N2 nt36536-panel 4/4** | Neil「This is a hack, fix it in the core instead」未答 | 二选一：(a) 回信说明 core 的 `drm_panel_prepare/enable` 是 void 的事实；(b) 撤 4/4，保留 1/4–3/4 等 R-b 取件 | 否 | **是**（两者都是外发） |
| 9 | **发信政策本身** | 前置 = 本地测试方案落地并在 ≥1 个系列跑通「编译 + 上机 + 判据」 | 逐系列恢复发送（上表 1–8 全被它挡着） | 否 | **是（这是本轮唯一的总闸）** |
| 10 | 12-08/12-09 定稿前的复核 | — | 重跑 §R0 + §R1 的 blob 比对（约 6 次 GET，零克隆）；若 `v7.4-rc6` 已出或 blob 变了 ⇒ 相应件改判「需 rebase」 | 否 | 否（只读） |

## §4 诚实缺口 / 矛盾

1. **`patchwork.state` 全程未作证据**（`PITFALLS #724`）；本轮只用它取「日期 + comments 计数」，合并判定一律走 cgit blob hash / 内容 grep。
2. **未跑 `checkpatch` / `dtbs_check` / 编译**：本轮口径只到「apply + blob 漂移 + 未合入」三件；`elden-dts v10` 的 DTB md5（`50f7cede…`）与 `dt_binding_check` 未重跑（那是投递前的门，本轮不投递）。
3. **elden v10 1/2「自 v8 起未变」这条台账声明没能在本轮直接验证**：`patches/upstream/elden-dts-v10-20261126/` 只剩 `README.md`（补丁本体在 `archive/topics/patches-upstream/elden-dts-v10-20261126/`），v8/v9 的 `diff --git` 段对照未做 ⇒ 该条按**引用台账**处理，不算本轮实测。
4. **`patchwork.kernel.org/api/1.2/patches/?q=<人>` 不支持按 submitter 过滤**（实测 `?q=xiaqinghuan` 全 0 命中）⇒ 「我方在飞全清单」没法靠一条 API 拿到，本轮是逐 MID/逐项目查的；下轮别再用这条偷懒口径。
5. **`patchwork.linuxtv.org` 的 HTTPS 会 TLS 中断**（`curl (35) unexpected eof`，重试 6 次），换 `--http1.1` + `http://` 才通 ⇒ 已在 §R7 的复现命令里固化。
6. **gitlab.freedesktop.org / anongit 的 msm-next 取不到文件**（302 到 sign_in / 404）⇒ M6 的「维护者树」一侧改用了 `linux-next` + `drm-misc-next` 两棵树做替代证据（两树 hash 均 == mainline ⇒ 未取件），msm 私有 `msm-next` 分支未直接读数。
7. **A2 的 12-09 口径有两处并存**（台账「届时仍静默则 rebase 重做」 vs 12-01 报告「A2 v3 已投 ⇒ 届时改 ping」）：本轮按后者（事实是 v3 已于 11-29 投出）；两处措辞的收敛归 L0 改 `TASKS/UPSTREAM.md`（本 lane 无权改）。

## §5 一句话给 L0

技术面**没有任何一件需要今天重投**（对 mainline 21/21 rc=0）；真正在动的是三处维护者/next 漂移（`sre:for-next` 的 battmgr、`next` 的 camss 与 `sm8750.dtsi`、`usb-next` 的 `roles/class.c`）和两件**今天/昨天新到的人类信号**（Neil 的 2×R-b + 1×「This is a hack」、aw88461/aw86927/M6 的静默计数）；而**发信政策（12-02 用户裁决）是当前唯一把所有 12-09 动作挡住的闸**，要不要恢复、按哪个系列恢复，需要用户点头。
