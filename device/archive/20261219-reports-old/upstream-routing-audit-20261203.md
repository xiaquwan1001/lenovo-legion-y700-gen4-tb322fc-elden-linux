# 上游投递「落点」审计（2026-12-03，只读）

> **本轮零外发**：未发任何邮件（无 `send-email`/`smtplib`）、未评论、未 push、未 `--mark-done`、未碰设备（未跑 `ssh`/`adb`/`fastboot`/`device-ctl`）。
> 全部动作 = 本地 `grep`/`get_maintainer.pl` + 匿名只读 GET（lore 经 `scripts/lore-fetch-raw.py` 过 Anubis、patchwork REST、cgit `plain/`+`log/`、`git ls-remote`、`vger-lists.html`/`subspace` 列表索引）。
> **未改动任何被核文件**（`patches/upstream/**`、`out/mail-**`、`receipts` 均只读）。新建文件仅本报告。
> 取数窗口 `2026-12-03T14:28Z – 15:20Z`。基线：mainline `7.4.0-rc5`（`Makefile` 现查）。

## 0. 一句话结论

**绝大多数件「位置是对的，人也在看同类件」，只是没人回我们**——只有 3 处可确证的落点缺陷（M4-c 漏 Mauro、M11 1/2 漏 linux-fsdevel/VFS、dwc3 1/3 漏 Felipe Balbi / roles 惯例上的 Heikki）。
另外本轮发现一条**比落点更急的事实**：M1-U6 的改动已被第三方在 2026-11-27 以几乎相同的形状投出（同 hunk），**再 ping 有撞车风险**。

## 1. 总表

| 件 | 我们投的 To/Cc（人数） | 权威要求的关键列表（`get_maintainer.pl` + MAINTAINERS） | 维护者树已漂 / 已被别人做掉？ | 判定 |
|---|---|---|---|---|
| **M2/A2** battmgr v3 | To linux-pm；Cc sre, konrad.dybcio, linux-arm-msm, lkml = 5 | sre / linux-pm / linux-arm-msm / lkml | sre:for-next 漂（Taoyao 落地）但特性未进 | **真静默** |
| **M2/P3** gamma LUT v2+ping | To linux-arm-msm, dri-devel, freedreno；Cc 8 人 + lkml | Rob Clark / Dmitry(Baryshkov,lumag) / arm-msm / dri-devel / freedreno / lkml | drm-misc-next 同 blob，未取件 | **真静默** |
| **M1-U6** q6v5_pas DTB fw v1 | To linux-remoteproc；Cc Bjorn, Mathieu, arm-msm, lkml = 5 | Bjorn / Mathieu / arm-msm / **linux-remoteproc** / lkml | rproc-next 与 for-next 均未合入；**但 11-27 有第三方同形补丁在飞** | **真静默（位置对）+ 撞车风险** |
| **M4-c** camss v2 | To Bryan(linaro), linux-media；Cc Loic, Vladimir, arm-msm, lkml = 6 | Bryan / Vladimir / Loic / **Mauro** / linux-media / arm-msm / lkml | next 两文件已漂，需 rebase | **投错位置（漏 Mauro + 旧地址）** |
| **M6** DSI PHY v3 | To linux-arm-msm；Cc dri-devel, freedreno, lkml + 9 人 | Rob / Dmitry(lumag) / arm-msm / dri-devel / freedreno / lkml | 三树未取件；已有 R-b | **真静默（已拿到 R-b，等取件）** |
| **M3-DTS** elden v10 | To andersson；Cc arm-msm, linux-devicetree, conor, krzk, robh, abelvesa, konrad(oss), lkml ≈ 8–11 | Bjorn / Konrad(`konradybcio@kernel.org`) / Rob / Krzysztof / Conor / arm-msm / devicetree / lkml | qcom `for-next` `grep elden`=0（41200 B），DTS 404 | **真静默** |
| **M11** pstore v1 + ping | To Kees(, Tony, Guilherme)；Cc lkml, **linux-arm-msm** = 5 | Kees / Tony / Guilherme / lkml —— **PSTORE 条目无 `L:`，不存在 pstore 列表** | kees `for-next/pstore` 未取件 | **部分投错（1/2 漏 linux-fsdevel+VFS）** |
| **G-E1** aw88461 v3 | To broonie；Cc 11 地址（含 linux-sound, alsa-devel, devicetree） | Liam / Mark / perex / tiwai / **linux-sound** / lkml（binding 另加 robh/krzk/conor/devicetree/Weidong） | sound `for-next` 404（未取件），树 2h 前仍在合并 | **真静默** |
| **G-E2** aw86927 v4 | To dmitry.torokhov；Cc robh, krzk, conor, devicetree, linux-input, lkml(+Joonhoe) | Dmitry / linux-input / lkml | **Lee Jones 11-27 起在改同一驱动（10 连发）** | **真静默 + 竞争** |
| **G-E3** nt36536-ts v5 | To dmitry.tokorkhov, hansg；Cc 9 地址 | Hans / Dmitry / linux-input / lkml | 未取件 | **真静默（政策点名不发）** |
| **M3** dwc3 v17 | To Thinh；Cc gregkh, linux-usb, robh, krzk+dt, conor+dt, devicetree, arm-msm, lkml = 8 | Thinh / Greg / linux-usb / lkml；yaml 另加 robh/krzk/conor/**Felipe Balbi**/devicetree | usb-next 漂 `roles/class.c` | **基本正确 + 漏 Felipe（1/3）** |

## 2. 逐件四列证据

### 2.1 M2/A2 `qcom_battmgr` power_now（power/supply）

**① 我们投到哪**
```sh
grep -h '^\(To\|Cc\):' out/mail-20261129/sent-ping-m2-a2-20261129.txt
```
```
To: linux-pm@vger.kernel.org
Cc: Sebastian Reichel <sre@kernel.org>,
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, linux-arm-msm@vger.kernel.org,
 linux-kernel@vger.kernel.org
```
（v3 本体：`patches/upstream/battmgr-sdp-20261129-v17/SENT.md` §「投递记录」= To `linux-pm`；Cc `sre`、`konradybcio@kernel.org`、`linux-arm-msm`、lkml。）

**② 权威要求**
```sh
cd build/daily && perl scripts/get_maintainer.pl --no-git --no-rolestats drivers/power/supply/qcom_battmgr.c
```
```
Sebastian Reichel <sre@kernel.org>
linux-arm-msm@vger.kernel.org
linux-pm@vger.kernel.org
linux-kernel@vger.kernel.org
```
→ **集合与我们的完全一致**（唯一的风格差异：把 `sre` 放在 To、`linux-pm` 放 Cc，业界同行反过来）。

**③ 维护者树 / 同类件**
```sh
curl -sS "https://git.kernel.org/pub/scm/linux/kernel/git/sre/linux-power-supply.git/log/?h=for-next"
```
```
36 hours power: supply: smb347: Make the APSD and AICL registers readable  for-next  Patrick Fischer
36 hours dt-bindings: power: supply: summit,smb347: Clarify the USB current limit
36 hours Merge tag 'ib-mfd-input-leds-power-v7.5'
```
→ 树**每天在动**（36 小时前）。同类 battmgr 件近两周流量（patchwork `project=linux-pm&q=battmgr&order=-date`）：
```
2026-12-02 [v2] ... treat a start threshold of 0 as none      To: sre, linux-pm   Cc: arm-msm, Konrad, Fenglin Wu
2026-12-01 [v2,2/3] ... Gate power supplies on battmgr-iface To: Bjorn,Konrad,Abel,Rob,Krzysztof,Conor,sre  Cc: arm-msm,devicetree,linux-pm
2026-11-29 [v2,5/5] ... Allow charger changes to wake up     To: Bjorn,Konrad,sre,Heikki,Greg  Cc: arm-msm,linux-pm,linux-usb,lkml
```
**④ 线程现态**：`20261013002124.332111-1-…/t/` 共 88 条作者-日期记录；**最后一条人类发言 = 2026-10-23 Konrad**，此后只有我方（10-27/28、11-29）。
→ **真静默**：Konrad 确实在 10-13…10-23 实质参与过（同一线程 24 封），之后单方面停下。

### 2.2 M2/P3 gamma LUT（drm/msm dpu）

**① 我们投到哪**（`out/mail-20261129/sent-ping-m2-p3-20261129.txt`）
```
To: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, freedreno@lists.freedesktop.org
Cc: Abhinav Kumar, Dmitry Baryshkov(oss), Jessica Zhang, Dmitry Baryshkov(lumag), Marijn Suijten,
    Rob Clark, Sean Paul, linux-kernel@vger.kernel.org
```
**② 权威要求**
```sh
perl scripts/get_maintainer.pl --no-git --no-rolestats drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c
```
```
Rob Clark <robin.clark@oss.qualcomm.com> / Dmitry Baryshkov <lumag@kernel.org> / Abhinav Kumar /
Jessica Zhang / Sean Paul / Marijn Suijten / David Airlie / Simona Vetter
linux-arm-msm@vger.kernel.org / dri-devel@lists.freedesktop.org / freedreno@lists.freedesktop.org / linux-kernel@vger.kernel.org
```
→ **地址集合完全覆盖**（差 David Airlie / Simona Vetter 两位 DRM 顶层 maintainer，dpu 子件同行普遍也不 Cc，见下）。

**③ 同类补丁实际落哪**（2026-11-30 `[v2] drm/msm/dpu: use single DSC encoder when slice_count is 1`，alex.andries）
```
To: Rob Clark, Dmitry Baryshkov(lumag), Abhinav, Jessica, Sean, Marijn, David Airlie, Simona Vetter
Cc: linux-arm-msm, dri-devel, freedreno, linux-kernel, stable
```
→ 列表确实在收这类件；同行把 Rob+Dmitry 放 **To**，我们放 Cc，**集合等价**。
**④ 反向证据（列表活的）**：同列表另一件 M6 v3（To `linux-arm-msm`）**在 11-27 拿到 Dmitry 的 `Reviewed-by`** —— 见 2.5。
→ **真静默**。

### 2.3 M1-U6 `qcom_q6v5_pas` DTB 固件（remoteproc）★本轮最急

**① 我们投到哪**（`patches/upstream/m1-pas-dtbfw-20261027/SENT.md`）
```
To:   linux-remoteproc@vger.kernel.org
Cc:   Bjorn Andersson <andersson@kernel.org>, Mathieu Poirier <mathieu.poirier@linaro.org>,
      linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org
```
**② 权威要求**
```sh
perl scripts/get_maintainer.pl --no-git --no-rolestats drivers/remoteproc/qcom_q6v5_pas.c
```
```
Bjorn Andersson / Mathieu Poirier / linux-arm-msm@vger.kernel.org / linux-remoteproc@vger.kernel.org / linux-kernel@vger.kernel.org
```
（`MAINTAINERS:23081` REMOTE PROCESSOR (REMOTEPROC) SUBSYSTEM：`M:` Bjorn + Mathieu，`L:` linux-remoteproc，`T:` `remoteproc/linux.git rproc-next`）
→ **逐地址命中，无遗漏**。回答问题 2：**该 Cc linux-remoteproc，而我们是把它放在 To**（同行也这么干，见 ③）。

**③ 同类补丁实际落哪 / 维护者树**
```sh
git ls-remote https://git.kernel.org/pub/scm/linux/kernel/git/remoteproc/linux.git 'refs/heads/*'
# rproc-next = 3d8552cabee7（MAINTAINERS 指定的分支）；for-next = 7147eb7efb17
curl -sS "…/remoteproc/linux.git/plain/drivers/remoteproc/qcom_q6v5_pas.c?h=rproc-next" | grep -c release_firmware
```
```
rproc-next 52800 B / for-next 52800 B（内容同为 1 处 release_firmware，行 284 = 失败分支）
→ 两支都还没收任何一方的修复
```
近两周同文件流量（patchwork `project=linux-remoteproc&q=q6v5 pas`）：
```
2026-11-30 remoteproc: qcom_q6v5_pas: Shut down the DTB PAS context on start failure  To: andersson,mathieu.poirier,konrad.dybcio,dmitry  Cc: arm-msm, linux-remoteproc
2026-11-30 [v2] remoteproc: qcom_q6v5_pas: Don't mask shutdown error with SMEM lock busy
2026-11-27 remoteproc: qcom_q6v5_pas: Release DTB firmware after loading it  ← ★
```
**★ 撞车**：`<20261127064025.1948456-1-gopikrishna.garmidi@oss.qualcomm.com>`（Gopikrishna Garmidi，2026-11-27 06:40Z）的 diff =
```
@@ -284,6 +284,10 @@ static int qcom_pas_load(...)
 		}
+
+		/* The image is in the carveout now, the firmware isn't needed anymore */
+		release_firmware(pas->dtb_firmware);
+		pas->dtb_firmware = NULL;
```
与我们 `0001` 的 `@@ -242/+241` 段**语义相同**（都只加"成功路径释放"），差别仅形状（我们改成局部变量并删掉 struct 成员，他保留成员 + 置 NULL）。该件 patchwork `state=new`、`commit_ref=None`、线程 **0 封回帖**。
**④ 列表活的证据**：同作者 11-30 的另一枚同一文件件当日拿到 **Konrad 3 封回帖**。
→ **真静默（位置对）**，但「再发 ping 说没人理这问题」已经不成立：**有第三方同题件在飞**。

### 2.4 M4-c camss v2（media）★可确证的漏人

**① 我们投到哪**（lore raw，`<20261031041154.308030-2-…>`）
```
To: 'Bryan O'Donoghue' <bryan.odonoghue@linaro.org>, linux-media@vger.kernel.org
Cc: Loic Poulain <loic.poulain@oss.qualcomm.com>, Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>,
    linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org
```
**② 权威要求**
```sh
perl scripts/get_maintainer.pl --no-git --no-rolestats drivers/media/platform/qcom/camss/camss-csid.c
```
```
"Bryan O'Donoghue" <bryan.odonoghue@linaro.org>
Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>
Loic Poulain <loic.poulain@oss.qualcomm.com>
Mauro Carvalho Chehab <mchehab@kernel.org>      ← 我们漏了
linux-media@vger.kernel.org / linux-arm-msm@vger.kernel.org / linux-kernel@vger.kernel.org
```
**③ 同类补丁实际落哪**（`[v6,2/3] media: qcom: camss: csid: Scale the clocks…`，nihal 2026-12-03）
```
To: Bryan O'Donoghue <bod@kernel.org>, Vladimir Zapolskiy, Loic Poulain, Mauro Carvalho Chehab, Rob Herring, Krzysztof…
Cc: linux-media, linux-arm-msm, devicetree, linux-kernel
```
→ 现行惯例：Bryan 用 **`bod@kernel.org`**（`bryan.odonoghue@linaro.org` 仍活，`f:` 查询 2026-09 起 33 命中，未退信），**Mauro 一定要在收件面**。
**④** Loic 2026-11-02 已实质回帖（`archive/20261219-reports-old/upstream-rebase-prep-20261201.md` §4）⇒ 列表活。
→ **投错位置（漏 Mauro）**；且地址是老地址（未死，但跟不上惯例）。

### 2.5 M6 DSI PHY v3（drm/msm phy）

**①**（`patches/upstream/m6-dsi-phy-v3-20261126/SENT.md`）To `linux-arm-msm`；Cc `dri-devel`/`freedreno`/lkml + robin.clark、lumag、abhinav、jesszhan、sean、marijn、dmitry.baryshkov、liujianfeng1994。
**②**
```sh
perl scripts/get_maintainer.pl --no-git --no-rolestats drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c
```
```
Rob Clark / Dmitry Baryshkov(lumag) / Abhinav / Jessica / Sean / Marijn / David Airlie / Simona Vetter
linux-arm-msm / dri-devel / freedreno / linux-kernel
```
（**不含 `linux-phy@lists.infradead.org`** —— 该文件在 `drivers/gpu/drm/msm/` 下，不归 PHY 子系统）
**③/④ 线程现态**（`20261126052049.1544229-1-…/t/`）
```
* [PATCH v3] drm/msm/dsi/phy: program PLL_SYSTEM_MUXES on the first PHY enable
@ 2026-11-26 5:20 Qianhui Xu
  2026-11-27 20:26  ` Dmitry Baryshkov      ← Reviewed-by
0 siblings, 1 reply; 2+ messages in thread
```
→ 位置对、审阅已发生、只在等取件 ⇒ **真静默（不该 ping）**。回答问题的旁证：`linux-arm-msm` **会**收非 DT 的驱动件（这件就是 To arm-msm 拿到 R-b 的）。

### 2.6 M3-DTS elden v10

**①**（`archive/topics/patches-upstream/elden-dts-v10-20261126/SENT.md`）To `andersson@kernel.org`；Cc `linux-arm-msm`/`linux-devicetree`/`conor+dt`/`krzk+dt`/`robh`/`abelvesa`/`konrad.dybcio@oss.qualcomm.com`/lkml（沿用 v9 `get_maintainer.pl` 结果）。
**②**
```sh
perl scripts/get_maintainer.pl --no-git --no-rolestats arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts
perl scripts/get_maintainer.pl --no-git --no-rolestats Documentation/devicetree/bindings/arm/qcom.yaml
```
两者都输出：`Bjorn Andersson / Konrad Dybcio <konradybcio@kernel.org> / Rob Herring / Krzysztof Kozlowski / Conor Dooley / linux-arm-msm / devicetree / linux-kernel`。
→ 差异仅 Konrad 的地址形态（`konradybcio@kernel.org` 是 MAINTAINERS 值，`konrad.dybcio@oss.qualcomm.com` 同行也在用；两者都活）。
**③ 维护者树**
```sh
curl -sS "…/qcom/linux.git/plain/Documentation/devicetree/bindings/arm/qcom.yaml?h=for-next" | grep -c elden
curl -sS "…/qcom/linux.git/log/arch/arm64/boot/dts/qcom?h=for-next"
```
```
qcom.yaml for-next = 41200 B，elden 命中 0；sm8750 命中 3
log 首条 11 hours / "arm64-for-7.5" —— 树每天在合新板（OmniBook / mahua-crd / talos-evk / sm8650-valve-deckard …）
```
**④ 线程**：`20261126052057.1544590-1-…/t/` 仅我方 2 条（+ sashiko）。patchwork devicetree `?q=elden` 最新仍是 `15024594 [v10,2/2]`，无新代次。
→ **真静默**（Bjorn 每天在合 qcom 板 DTS，我们的没进也没评）。

### 2.7 M11 pstore/ram initrd 重叠 ★回答问题 1

**① 我们投到哪**（`patches/upstream/pstore-ram-initrd-overlap-20261116/logs/40-sent.txt`）
```
To:  Kees Cook <kees@kernel.org>, Tony Luck <tony.luck@intel.com>, Guilherme G. Piccoli <gpiccoli@igalia.com>
Cc:  linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org
```
ping（`out/mail-20261125/ping-pstore-initrd-overlap.txt`）= `To: Kees`；`Cc: Tony, Guilherme, lkml, linux-arm-msm`。

**② 权威要求 —— `linux-pstore@vger.kernel.org` 根本不存在**
```sh
sed -n '21944,21957p' build/daily/MAINTAINERS
grep -n 'linux-pstore' build/daily/MAINTAINERS      # → 无命中（rc=1）
```
```
PSTORE FILESYSTEM
M:	Kees Cook <kees@kernel.org>
R:	Tony Luck <tony.luck@intel.com>
R:	Guilherme G. Piccoli <gpiccoli@igalia.com>
S:	Supported
T:	git git://git.kernel.org/pub/scm/linux/kernel/git/kees/linux.git for-next/pstore
F:	fs/pstore/  include/linux/pstore*  Documentation/admin-guide/ramoops.rst …
K:	\b(pstore|ramoops)
```
**没有任何 `L:` 行**。三重独立核对列表是否存在：
```sh
lore:      https://lore.kernel.org/linux-pstore/   → HTTP 404
vger:      https://vger.kernel.org/vger-lists.html → 100654 B / 304 个 linux-* 列表名，pstore 命中 0
subspace:  https://subspace.kernel.org/lists.linux.dev.html → 74618 B，pstore 命中 0
```
`perl scripts/get_maintainer.pl --no-git --no-rolestats fs/pstore/ram.c` → `Kees / Tony / Guilherme / linux-kernel`（**无列表**）。
**③ Kees 实际在哪看 pstore 补丁 —— 实证**
```sh
curl -sS "…/kees/linux.git/log/?h=for-next/pstore"
```
```
2026-09-21 pstore: publish big_oops_buf after max_compressed_size   pstore-v7.4-rc1  for-next/pstore   Jaidev Shastri
2026-09-21 pstore: reject persistent RAM zones too small for the buffer header      Andrea Parri
2026-09-21 pstore: don't leave an ERR_PTR in the ramoops zone pointer              Andrea Parri
```
被合入的那串（`<20260921202317.70595-1-parri.andrea@gmail.com>`）真实收件面：
```
To: Kees Cook, Tony Luck, "Guilherme G. Piccoli", Anton Vorontsov, Greg Kroah-Hartman, Colin Cross, John Stultz
Cc: linux-kernel@vger.kernel.org, Andrea Parri
X-Mailing-List: linux-kernel@vger.kernel.org
```
→ 与**我们的 To 完全一致**（我们只少了 Anton/Greg/Colin/John 这几位历史 M: 遗留）。
**④ 真正漏的那一面**：`0001` 改的是 `init/initramfs.c` + `include/linux/initrd.h`
```sh
perl scripts/get_maintainer.pl --no-git --no-rolestats init/initramfs.c
```
```
Alexander Viro <viro@zeniv.linux.org.uk> / Christian Brauner <brauner@kernel.org> / Jan Kara <jack@suse.cz>
linux-fsdevel@vger.kernel.org / linux-kernel@vger.kernel.org
```
`include/linux/initrd.h` → 只有 `linux-kernel`。
→ **`linux-fsdevel` + Viro/Brauner/Jan Kara 从未在我们的收件面上**；同时 `linux-arm-msm` 属于无关噪声（问题 3 的答案见 §3.3）。
**结论**：M11 的 v1 与 ping **没有落进死列表（我们压根没用过那张不存在的列表）**，落点就是 MAINTAINERS 指定的"人"。可判 **部分投错位置**：`0001` 缺 VFS 侧收件人。这是「真静默」与「投错」的**混合**，且 12-14 口径要求的 `initrd.h`/`initramfs.c` rebase 仍未做（引用 `upstream-ready-check-20261203.md` §2）。

### 2.8 G-E1 aw88461（ASoC）

**①**（`patches/upstream/aw88461-20261201-v3/logs/sent-20261201-140310.txt` 的 RCPT 原始行）
```
To: broonie@kernel.org
Cc: lgirdwood, robh, krzk+dt, conor+dt, wangweidong.a@awinic.com, perex, tiwai,
    linux-sound@vger.kernel.org, devicetree@vger.kernel.org, alsa-devel@alsa-project.org, linux-kernel
```
**②**
```sh
perl scripts/get_maintainer.pl --no-git --no-rolestats sound/soc/codecs/aw88461.c
perl scripts/get_maintainer.pl --no-git --no-rolestats Documentation/devicetree/bindings/sound/awinic,aw88395.yaml
```
→ `Liam / Mark / perex / tiwai / linux-sound / lkml`；yaml 另加 `Rob / Krzysztof / Conor / Weidong Wang / devicetree`。**逐地址命中**。
**③ 同类件**：`[1/6] ASoC: codecs: aw88395_lib: Reset the profile info on each load`（arina，2026-12-01）`To: perex, tiwai, wangweidong, anish, Liam, Mark；Cc: linux-sound` —— 同一批地址。
树：`…/broonie/sound.git/log/sound/soc/codecs?h=for-next` = `Merge asoc/for-7.5 into asoc-next`（**2 小时前**）；`plain/…/aw88461.c?h=for-next` → **404（未取件）**。
**④ 线程**：`20261201060310.2982169-1-…/t/` 只有我方 2 条，0 人类回帖。
→ **真静默**（位置对，Mark 的树每天在合 codec 件）。

### 2.9 G-E2 aw86927（input/haptics）

**①**（v4，`<2026112404504x.…>`）`To: dmitry.torokhov@gmail.com`；`Cc: robh, krzk+dt, conor+dt, devicetree, linux-input, linux-kernel`(+Joonhoe)。
**②**
```sh
perl scripts/get_maintainer.pl --no-git --no-rolestats drivers/input/misc/aw86927.c
```
```
Dmitry Torokhov <dmitry.torokhov@gmail.com> / linux-input@vger.kernel.org / linux-kernel@vger.kernel.org
```
**③ 竞争证据**（同一驱动，别人在改）：
```
2026-11-27 [04/10] Input: aw86927 - use devm_work_autocancel() for haptics play work
        To: lee@kernel.org, Dmitry Torokhov, Griffin Kroah-Hartman, linux-input, linux-kernel
        Cc: stable@kernel.org
```
→ Lee Jones 在做 10 连发的 aw86927 清理。**`lee@kernel.org` 不是 MAINTAINERS 里的 aw86927 owner**（那条目根本没有，只有 Dmitry），所以不算"漏人"；但**同一文件的并发改动**会让我们未来的版本撞上下文。
**④** 我方 v4 线程 0 人类回帖。
→ **真静默 + 竞争风险**。

### 2.10 G-E3 nt36536-ts（input）

`To: dmitry.tokorkhov@gmail.com, hansg@kernel.org`；`Cc: linux-input/devicetree/lkml + robh/krzk+dt/conor+dt/konrad.dybcio/kholk11/gchan9527`。
```sh
perl scripts/get_maintainer.pl --no-git --no-rolestats drivers/input/touchscreen/novatek-nvt-ts.c
```
```
Hans de Goede <hansg@kernel.org> / Dmitry Torokhov <dmitry.torokhov@gmail.com> / linux-input / linux-kernel
```
→ 命中。仅机器人回帖；且被 `TASKS/UPSTREAM.md` §7 发信政策点名挡着 ⇒ 本轮不改判，**真静默**。

### 2.11 M3 dwc3 v17

**①**（`patches/upstream/dwc3-v17-20261130/SENT.md`）
```
To: Thinh.Nguyen@synopsys.com
Cc: gregkh, linux-usb, robh, krzk+dt, conor+dt, devicetree, linux-arm-msm, linux-kernel   （8）
```
**②**
```sh
perl scripts/get_maintainer.pl --no-git --no-rolestats drivers/usb/dwc3/core.c
perl scripts/get_maintainer.pl --no-git --no-rolestats Documentation/devicetree/bindings/usb/snps,dwc3-common.yaml
perl scripts/get_maintainer.pl --no-git --no-rolestats drivers/usb/roles/class.c
```
```
core.c    → Thinh Nguyen / Greg KH / linux-usb / lkml
yaml      → Greg KH / Rob Herring / Krzysztof / Conor / Felipe Balbi <balbi@kernel.org> / linux-usb / devicetree / lkml
class.c   → Greg KH / linux-usb / lkml        （注意：不含 Heikki）
```
→ `1/3`（binding）**漏 `Felipe Balbi`**；`2/3`（roles/class.c）按 MAINTAINERS **不缺人**。
**③ 同类件**：`[v3,2/2] usb: roles: serialize registered checks and unregister`（2026-11-30）`To: heikki.krogerus@linux.intel.com, gregkh；Cc: linux-usb, …` —— 同行把 Heikki 当 roles 的实际审阅人放 To（MAINTAINERS 不要求）。
**④** 我方 v17 线程 5+ 封、0 人类回帖（11-30 投出，3 天）。
→ **基本正确，漏 1 人（Felipe）+ 惯例上缺 Heikki**。

## 3. 三个指定问题

### 3.1 `linux-pstore@vger.kernel.org` 是否仍活跃？我们是否落在死列表？
- **该列表不存在**：`lore.kernel.org/linux-pstore/` = **404**；`vger-lists.html`（304 个 linux-* 列表）**0 命中 pstore**；`subspace/lists.linux.dev.html` **0 命中**；`build/daily/MAINTAINERS` 的 PSTORE FILESYSTEM 条目**没有 `L:`**。
- **Kees 实际在哪看**：`kees/linux.git for-next/pstore` 的 head = `pstore: publish big_oops_buf after max_compressed_size`（tag `pstore-v7.4-rc1`，2026-09-21）；被合入的 Andrea Parri 串**只发到 lkml + 人**。
- **我们有没有落在死列表**：**没有**。M11 v1 与 11-25 ping 的收件面 = `To: Kees/Tony/Guilherme` + `Cc: lkml(+linux-arm-msm)`，与 MAINTAINERS 与同类件惯例**逐项一致** ⇒ pstore 侧的静默**不是落点问题**。唯一真缺陷在 `0001`（`init/initramfs.c`）缺 `linux-fsdevel` + VFS 三人。

### 3.2 remoteproc（M1-U6）该不该 Cc `linux-remoteproc`？我们投的是哪个？
- **该 Cc，而且我们更靠前**：我们是 `To: linux-remoteproc`，`Cc: Bjorn + Mathieu + arm-msm + lkml` —— 与 `get_maintainer.pl` 输出、MAINTAINERS `L:`、以及同行（Gopikrishna 11-27/11-30 用 `Cc: linux-remoteproc`）**完全对齐**。
- **落点无缺陷**；问题在内容竞争（§2.3 ★）。

### 3.3 `linux-arm-msm` 是否不接收「非 DT、非驱动」类件？M6/M11 该不该走专门列表？
- **前提不成立**：`linux-arm-msm` **会**收驱动件并被维护者读 —— M6 v3（`To: linux-arm-msm`，非 DT、是驱动）**在 11-27 拿到 Dmitry 的 R-b**；同列表近一周的 dpu/dsi/camss 驱动件也都拿它当 Cc 主力。
- **但它是 Cc 兜底，不是权威入口**：
  - `M6`（`drivers/gpu/drm/msm/dsi/phy/*`）真正的权威是 `dri-devel`+`freedreno`+arm-msm，**`linux-phy@lists.infradead.org` 不适用**（`get_maintainer` 不含）。
  - `M11`（`fs/pstore` + `init/`）与 arm-msm **无关**；我们 11-16/11-25 把它 Cc 上去是噪声（无害但不该）。
  - 所谓"专门列表"里，**pstore 没有**、DT 件必须走 `devicetree@vger.kernel.org`（我们做到了）。

## 4. 结论清单

### 4.1 「真静默」——这些才值得发 ping（位置对、列表活、同类件有人在收）
1. **M2/A2 battmgr v3**（Konrad 10-23 后停；sre 树每 36h 在动）——到期闸 12-09，ping 挂 v3。
2. **M2/P3 gamma LUT v2**（2 封线程，0 人类；但同列表 M6 有 R-b 证明可达）——12-09 ping。
3. **M1-U6 q6v5_pas**——**先别 ping**，见 4.2（撞车）。
4. **M6 DSI PHY v3**——**不要 ping**（已有 R-b，等取件）。
5. **M3-DTS elden v10**（Bjorn 每天合 qcom 板 DTS，我们没进也没评）——12-10 ping，不发 v11。
6. **G-E1 aw88461 v3**（sound 树 2h 前仍在合 codec 件）——按 12-02 政策暂不发。
7. **G-E2 aw86927 v4**——可 ping，但先看一眼 Lee Jones 11-27 的 10 连发是否已覆盖同一段代码（决定是 ping 还是 rebase）。
8. **G-E3 nt36536-ts v5**——政策点名不发，维持静默。

### 4.2 「投错位置」——这些先补发/转发，别再 ping 空气
| # | 件 | 缺口（与 `get_maintainer.pl` 的差） | 最小补救（**不执行，仅建议**） |
|---|---|---|---|
| 1 | **M4-c camss v2** | 漏 `Mauro Carvalho Chehab <mchehab@kernel.org>`（media 共同维护者）；Bryan 用旧地址 `bryan.odonoghue@linaro.org`（未死，但现行件用 `bod@kernel.org`） | 先答 Loic（11-02 的回帖欠 31 天），**同封**把 `mchehab@kernel.org` 补进 Cc、Bryan 双地址并列；不重投 v3（须先对 next rebase） |
| 2 | **M11 pstore 1/2** | `0001` 触碰 `init/initramfs.c`/`include/linux/initrd.h`，权威要求 `linux-fsdevel@vger.kernel.org` + Viro/Brauner/Jan Kara，而我们从未放过 | 若 12-14 决定投 v2：**必须**先 rebase（`initrd.h`/`initramfs.c` old blob 已漂），并把 `linux-fsdevel` + 三人补进 Cc；同时把 `linux-arm-msm` 从 Cc 去掉 |
| 3 | **M3 dwc3 v17 1/3** | yaml 的 `get_maintainer` 含 `Felipe Balbi <balbi@kernel.org>`，我们未 Cc；roles 惯例上 Heikki 是实际审阅人 | 下一封（若要 ping）补 `balbi@kernel.org` + `heikki.krogerus@linux.intel.com`；`2/3` 若需 v18 必须先对 `usb-next` 重切 |
| 4 | **M1-U6**（非落点、是内容） | 11-27 Gopikrishna 已投**同 hunk** 的 `Release DTB firmware after loading it`（state=new，0 回帖） | ping 前先在正文点明与那封的关系（"my v1 predates it / differs in scoping the pointer to the load function and dropping the struct member"），否则容易被判重复劳动；或改为回那封、把我们的 `-5+4` 形状作为替代方案 |

### 4.3 其余（不动）
- **G-E2 aw86927**：落点无缺陷，但 Lee Jones 11-27 起在改同一文件 ⇒ 12-09 的 ping 前先做一次内容对照（属"竞争"不属"投错"）。

## 5. 不可定 / 缺口（如实记账）
1. **`dri-devel` / `freedreno` 的 patchwork 索引未直查**：`patchwork.kernel.org` 无 dri-devel 项目（DRM 用 `gitlab.freedesktop.org` 的 patchwork，需登录），本轮"同类件 To/Cc"改由 lore raw 头 + `linux-arm-msm` 镜像项目取证 ⇒ **P3/M6 的"列表活"判据来自 M6 拿到 R-b 与同行收件面，非 patchwork 状态**。
2. **"维护者确实看过我们的件"无法判定**：lore 只暴露回帖，不暴露已读。本报告的"真静默"= 无回帖 + 同类件在被处理，**不等于**维护者没看。
3. **patchwork `state` 不作证据**（`PITFALLS #724`）；本轮只用 `commit_ref`（`None`）与 cgit blob 做合并判定。
4. **`bryan.odonoghue@linaro.org` 是否仍能投达未实测**（不外发；仅证其 2026-09 起在 lore 有 33 条命中）。
5. **`konrad.dybcio@oss.qualcomm.com` vs `konradybcio@kernel.org`** 哪个是首选未定；MAINTAINERS 写后者，lore 两者都活。
6. **A2 的 v3 是否已被 sre 取件**：patchwork `handled-elsewhere` 全批（含他人件）都显示该状态，无法区分 ⇒ 仍按 lore 0 回帖判静默。

## 6. 复现命令集（全部只读）
```sh
# 1) 权威收件人
cd build/daily && perl scripts/get_maintainer.pl --no-git --no-rolestats <file>
# 2) MAINTAINERS 条目
sed -n '21944,21957p' build/daily/MAINTAINERS          # PSTORE
sed -n '23081,23096p' build/daily/MAINTAINERS          # REMOTEPROC
# 3) 列表是否存在
python3 -c "import importlib.util,pathlib;s=importlib.util.spec_from_file_location('lq',pathlib.Path.home()/'.local/bin/lore-query.py');m=importlib.util.module_from_spec(s);s.loader.exec_module(m);print(m.fetch('https://lore.kernel.org/linux-pstore/'))"   # → 404
curl -sSL https://vger.kernel.org/vger-lists.html | grep -c pstore           # 0
# 4) 我方实际收件面
grep -h '^\(To\|Cc\):' out/mail-20261129/sent-ping-m2-a2-20261129.txt
sed -n '1,8p' patches/upstream/m1-pas-dtbfw-20261027/SENT.md
# 5) 维护者树
git ls-remote https://git.kernel.org/pub/scm/linux/kernel/git/remoteproc/linux.git 'refs/heads/*'
curl -sS "…/remoteproc/linux.git/plain/drivers/remoteproc/qcom_q6v5_pas.c?h=rproc-next" | grep -c release_firmware
curl -sS "…/qcom/linux.git/plain/Documentation/devicetree/bindings/arm/qcom.yaml?h=for-next" | grep -c elden
```

## 7. Sources
- 保留：`build/daily/MAINTAINERS`（PSTORE 无 `L:`、REMOTEPROC 有 `L:`）——权威落点判据。
- 保留：`https://vger.kernel.org/vger-lists.html`（304 列表，pstore 0）+ `https://subspace.kernel.org/lists.linux.dev.html`（pstore 0）+ lore `/linux-pstore/` 404 —— 三重证伪该列表存在。
- 保留：`https://lore.kernel.org/all/20260921202317.70595-1-parri.andrea@gmail.com/raw`（被合入的 pstore 件真实收件面）。
- 保留：`https://git.kernel.org/pub/scm/linux/kernel/git/kees/linux.git/log/?h=for-next/pstore`（Kees 2026-09-21 仍在取 pstore 件）。
- 保留：`<20261127064025.1948456-1-gopikrishna.garmidi@oss.qualcomm.com>`（M1-U6 撞车件原文）。
- 保留：`https://lore.kernel.org/all/20261126052049.1544229-1-xiaqinghuan@mail.ustc.edu.cn/t/`（M6 拿到 R-b = linux-arm-msm 可达的决定性反证）。
- 保留：patchwork REST `project=linux-pm|linux-remoteproc|linux-media|alsa-devel|linux-input|devicetree&order=-date`（同类件流量与收件面）。
- 保留：`https://git.kernel.org/pub/scm/linux/kernel/git/qcom/linux.git/log/arch/arm64/boot/dts/qcom?h=for-next` 与 `broonie/sound.git`、`sre/linux-power-supply.git` 的 log（树活跃度）。
- 舍弃：`patchwork.kernel.org` 的 pstore 项目（不存在）；`dri-devel` patchwork（在 fdo，需登录，改用 lore raw 头）。
- 舍弃：把 `patchwork.state` 当合并判据（`PITFALLS #724`）。
