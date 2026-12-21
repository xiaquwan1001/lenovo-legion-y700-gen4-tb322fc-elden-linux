# 邮件投递目标复核（2026-12-06，第二十八轮 lane c）—— 零外发、只读

> 对象 = `out/mail-20261209/ping-01..04`（4 封 ping 草稿）+ 在飞系列 `patches/upstream/*/SEND.sh`
> （核 4 个：elden-dts-v10-delta / wcn7861-bt-v3 / aw88461-v3 / m8-mdss-v6；dwc3-v17 的 SEND.sh 与 ping-04 目标面逐地址相同，合并计）。
> **本报告全程未发信、未跑 SMTP 探针、未改草稿、未改任何 `SEND.sh`**（`git status` 只多出本 lane 的两个输出目录与本轮 plan 目录）。
> 判据来源一律是**本地/现取的 MAINTAINERS + 现跑的 `get_maintainer.pl`**，不是印象、不是旧报告转抄。

## §0 一句话结论

- 4 封 ping 草稿目标面 **错配 = 0 / 缺收件人 = 0 / 多发列表 = 0**（逐地址见 §1）；
  camss 那封的补 Cc（Mauro）已在草稿里落实，v2 的漏项已闭合。
- 在飞 `SEND.sh` 有 **3 条缺收件人 + 1 条多发列表**（§5），全部在**未投**脚本里，改脚本不影响任何已发线程；
  另有 5 处「MAINTAINERS 里不是这个地址」的规范项（不影响送达，建议统一）。
- 8 个受核系列里 **7 个没有 `BASELINE.tsv`**，`scripts/send-preflight.sh:199-203` 对「`--series` 且无 `--tree/--base`」直接 rc=2（树不可判）——
  `m8-mdss-v6/SEND.sh:44` 正是这种调用形状，**该脚本的 preflight 门会红**（§6）。

## §1 逐封目标表（4 封 ping 草稿）

role 说明：列表地址一律记 `list`，它在哪个头里写在「头」列。逐地址原始行见 `out/mail-audit-20261206/targets/targets.tsv`（69 行 / 8 系列）。

### ping-01 A2 battmgr（`out/mail-20261209/ping-01-a2-battmgr.txt`，触及 `drivers/power/supply/qcom_battmgr.c`）

| 头 | 地址 | 为什么是它 |
|---|---|---|
| To | linux-pm@vger.kernel.org (list) | 电源子系统标准列表 = MAINTAINERS `POWER SUPPLY CLASS/SUBSYSTEM and DRIVERS` 的 `L:` |
| Cc | sre@kernel.org | 该段 `M:`（Sebastian Reichel）；`get_maintainer.pl` 对 `qcom_battmgr.c` 的第 1 行 |
| Cc | konrad.dybcio@oss.qualcomm.com | **MAINTAINERS 无此地址**；同人 canonical 是 `konradybcio@kernel.org`（ARM/QUALCOMM SUPPORT `M:`）；本地址取自 10 月线程回帖 ⇒ 规范项（不影响送达） |
| Cc | linux-arm-msm@vger.kernel.org (list) | ARM/QUALCOMM SUPPORT `L:`，且 `get_maintainer.pl` 对该文件确实列出该列表 |
| Cc | linux-kernel@vger.kernel.org (list) | `get_maintainer.pl` 默认附加的 lkml |

### ping-02 P3 dpu gamma LUT（`ping-02-p3-gamma-lut.txt`，触及 `drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c`）

| 头 | 地址 | 为什么是它 |
|---|---|---|
| To | linux-arm-msm@vger.kernel.org (list) | `DRM DRIVER for Qualcomm display hardware` 的 `L:`；补丁是 msm/dpu 件 |
| To | dri-devel@lists.freedesktop.org (list) | 同上段 `L:`（DRM 子系统列表） |
| To | freedreno@lists.freedesktop.org (list) | 同上段 `L:`（msm/freedreno 列表） |
| Cc | robin.clark@oss.qualcomm.com | 同段 `M:`（Rob Clark） |
| Cc | lumag@kernel.org | 同段 `M:`（Dmitry Baryshkov canonical 地址） |
| Cc | dmitry.baryshkov@oss.qualcomm.com | **MAINTAINERS 无此地址**，且与本封 `lumag@kernel.org` 同一人 ⇒ 规范项（双投建议删） |
| Cc | abhinav.kumar@linux.dev / jesszhan0024@gmail.com / sean@poorly.run / marijn.suijten@somainline.org | 同段 `R:` 四人，逐个对得上 `get_maintainer.pl` 输出 |
| Cc | linux-kernel@vger.kernel.org (list) | lkml |

### ping-03 camss v2（`ping-03-camss-loic.txt`，触及 `camss-csid.c` + `camss-video.c`）

| 头 | 地址 | 为什么是它 |
|---|---|---|
| To | bryan.odonoghue@linaro.org | `QUALCOMM CAMERA SUBSYSTEM DRIVER` 的 `M:`（`get_maintainer.pl` 第 1 行） |
| To | linux-media@vger.kernel.org (list) | 同段 `L:` |
| Cc | mchehab@kernel.org | **本封唯一新增**，来源 = `MEDIA INPUT INFRASTRUCTURE (V4L/DVB)` 顶层 `M:`（camss 目录没有单独列 Mauro，`get_maintainer.pl` 由 media 顶层段带出他）⇒ v2 漏项已补 |
| Cc | loic.poulain@oss.qualcomm.com / vladimir.zapolskiy@linaro.org | 同段 `R:` 两人 |
| Cc | linux-arm-msm@vger.kernel.org / linux-kernel@vger.kernel.org (list) | qualcomm 平台法 + lkml |

### ping-04 dwc3 v17（`ping-04-dwc3-v17.txt`；`patches/upstream/dwc3-v17-20261130/SEND.sh:23-24` 的 TO/CC 与之逐地址一致）

| 头 | 地址 | 为什么是它 |
|---|---|---|
| To | Thinh.Nguyen@synopsys.com | `DESIGNWARE USB3 DRD IP DRIVER` 的 `M:`（`F: drivers/usb/dwc3/`） |
| Cc | gregkh@linuxfoundation.org | `USB SUBSYSTEM` 的 `M:`（`F: drivers/usb/`、`bindings/usb/`），且 Greg 是实际收树的 usb-next 维护者 |
| Cc | linux-usb@vger.kernel.org (list) | 上述两段的 `L:` |
| Cc | robh / krzk+dt / conor+dt + devicetree (list) | 系列 1/3 改 `Documentation/devicetree/bindings/usb/snps,dwc3-common.yaml` ⇒ `OPEN FIRMWARE AND FLATTENED DEVICE TREE BINDINGS` 的 3 个 `M:` + `L:` |
| Cc | linux-arm-msm@vger.kernel.org (list) | 系列带 qcom glue（0002/0003），平台法；`get_maintainer.pl` 对该 binding 不列它，故按「补丁集里有 qcom 路径」保留 |
| Cc | linux-kernel@vger.kernel.org (list) | lkml |

> 边界项（不计错配）：binding 的 YAML 里自带 `maintainers: - Felipe Balbi <balbi@kernel.org>`（`snps,dwc3-common.yaml:9-10`），
> `get_maintainer.pl` 会把他带出来，但他**已不在 MAINTAINERS**（两副本 grep 0 命中，只有一条 `T: git …/balbi/usb.git` 历史痕迹），
> Thinh 是现任 `M:`。⇒ 不补也不算缺；如要「不落人口实」可加一行 Cc，父代理裁。

## §2 MAINTAINERS 证据行（现查，≥5 处）

取证命令（可复现，全部只读）：

```bash
# 两份 MAINTAINERS 副本（本地树 + 2026-12-05 现取的 master 副本）
git -C build/elden-tree log --oneline -1        # aebb72744764 Linux 7.4-rc3
wc -l build/elden-tree/MAINTAINERS              # 31038 行
wc -l out/upstream-targets-20261205/02-MAINTAINERS-master.txt   # 31011 行（2026-12-05 取）
# 工具旁证（名单全集，逐文件）
perl build/elden-tree/scripts/get_maintainer.pl --no-git --no-rolestats -f <file>
perl build/elden-tree/scripts/get_maintainer.pl --no-git --no-rolestats < patch   # 新增文件走 git-mode
# 行号定位
grep -n '^POWER SUPPLY CLASS' out/upstream-targets-20261205/02-MAINTAINERS-master.txt
```

| 地址 / 列表 | MAINTAINERS 行（master 副本） | 同段角色 | 本地树对应行 |
|---|---|---|---|
| Sebastian Reichel <sre@kernel.org> | `:22348` | `POWER SUPPLY CLASS/SUBSYSTEM and DRIVERS` 的 `M:`（`:22347` 为段名） | `:22368` |
| linux-pm@vger.kernel.org | `:22349` | 同段 `L:` | `:22369` |
| Bryan O'Donoghue <bryan.odonoghue@linaro.org> | `:22953` | `QUALCOMM CAMERA SUBSYSTEM DRIVER` 的 `M:`（`:22952`） | `:22973` |
| linux-media@vger.kernel.org | `:22956` | 同段 `L:` | `:22976` |
| Mauro Carvalho Chehab <mchehab@kernel.org> | `:16954` | `MEDIA INPUT INFRASTRUCTURE (V4L/DVB)` 的 `M:`（`:16953`） | `:16958` |
| Rob Clark <robin.clark@oss.qualcomm.com> | `:8492` | `DRM DRIVER for Qualcomm display hardware` 的 `M:`（`:8491`） | `:8492` |
| Dmitry Baryshkov <lumag@kernel.org> | `:8493` | 同段 `M:` | `:8493` |
| dri-devel@lists.freedesktop.org / freedreno@lists.freedesktop.org | `:8499` / `:8500` | 同段 `L:` 两条 | `:8499` / `:8500` |
| Thinh Nguyen <Thinh.Nguyen@synopsys.com> | `:7595` | `DESIGNWARE USB3 DRD IP DRIVER` 的 `M:`（`:7594`，`F: drivers/usb/dwc3/`） | `:7595` |
| Greg Kroah-Hartman <gregkh@linuxfoundation.org> | `:29137` | `USB SUBSYSTEM` 的 `M:`（`:29136`） | `:29137` |
| Bjorn Andersson / Konrad Dybcio / Abel Vesa | `:3511` / `:3512` / `:3513` | `ARM/QUALCOMM SUPPORT`（`:3510`）`M:`/`M:`/`R:` | `:3512` / `:3513` / `:3514` |
| Marcel Holtmann / Luiz von Dentz / linux-bluetooth | `:4912` / `:4913` / `:4914` | `BLUETOOTH DRIVERS`（`:4911`） | `:4900` / `:4901` / `:4902` |
| Bartosz Golaszewski <brgl@kernel.org> | `:22944` | `QUALCOMM BLUETOOTH DRIVER`（`:22943`，`F: drivers/bluetooth/hci_qca.c`） | `:22964` |
| Mark Brown / Liam Girdwood / linux-sound | `:26330` / `:26329` / `:26331` | `SOUND - SOC LAYER / … (ASoC)`（`:26328`） | `:26351` / `:26352` 邻域 |
| Jaroslav Kysela / Takashi Iwai | `:26277` / `:26278` | `SOUND`（`:26276`）`M:`：`F: sound/` | `:26297` / `:26298` 邻域 |
| Rob Herring / Krzysztof Kozlowski / Conor Dooley / devicetree | `:21037` / `:21038` / `:21039` / `:21040` | `OPEN FIRMWARE AND FLATTENED DEVICE TREE BINDINGS`（`:21036`） | `:21058` / `:21059` / `:21060` / `:21061` 邻域 |

**阴性对照**（证明行号/地址匹配有牙）：`grep -n 'Felipe' MAINTAINERS`（两副本）= 0 命中，`get_maintainer.pl` 却仍输出他 ⇒ 输出里出现在 MAINTAINERS 之外的地址必然另有来源（本例 = binding YAML 的 `maintainers:` 字段），说明本报告的 `source` 列区分「MAINTAINERS 行号」与「其它来源」是必要的。

## §3 列表地址集合（本次 8 系列实际用到）

| 列表 | MAINTAINERS 依据 | 用它的系列 | 判断 |
|---|---|---|---|
| linux-pm@vger.kernel.org | `:22349 L:`（POWER SUPPLY） | ping-01 | ✔ 子系统标准列表 |
| linux-arm-msm@vger.kernel.org | `:3514 L:`（ARM/QUALCOMM SUPPORT）+ 各 qcom 段 | 全部 8 个 | ✔ 平台列表，凡 qcom 路径都该有 |
| linux-kernel@vger.kernel.org | `get_maintainer.pl` 默认附加（`:31034 L:` 为例） | 全部 8 个 | ✔ |
| dri-devel@lists.freedesktop.org | `:8499 L:`（Qualcomm display） | ping-02、m8-mdss | ✔ |
| freedreno@lists.freedesktop.org | `:8500 L:`（Qualcomm display） | ping-02 | ✔（**m8-mdss 缺，见 §5**） |
| linux-media@vger.kernel.org | `:22956 L:`（QUALCOMM CAMERA） | ping-03 | ✔ |
| linux-usb@vger.kernel.org | `:29138 L:`（USB SUBSYSTEM）+ `:7596 L:` | ping-04 | ✔ |
| devicetree@vger.kernel.org | `:21040 L:`（DTS BINDINGS） | ping-04、elden-dts、wcn7861、aw88461、m8-mdss | ✔（凡动 `Documentation/devicetree/bindings/` 都齐） |
| linux-bluetooth@vger.kernel.org | `:4914 L:`（BLUETOOTH DRIVERS） | wcn7861-bt-v3 | ✔ |
| linux-sound@vger.kernel.org | `:26331 L:`（ASoC）+ `:26279 L:`（SOUND） | aw88461-v3 | ✔ |
| **alsa-devel@alsa-project.org** | **MAINTAINERS 0 命中**（只有 `Q: patchwork…/alsa-devel/list/` 这类项目名） | aw88461-v3 | ✘ 同一底层列表的第二名字 ⇒ 多发（§5） |

## §4 三类错配计数（4 封 ping 草稿）

| 类 | 计数 | 说明 |
|---|---|---|
| 错配（收件人/列表与补丁子系统不匹配） | **错配 = 0** | 17 个地址 + 10 个列表位逐个对过 MAINTAINERS/get_maintainer；无一条落到不相干子系统 |
| 缺收件人 | **缺收件人 = 0** | 精确匹配段的 `M:`/`R:` 全覆盖；camss 的 Mauro 已在本封补齐 |
| 多发列表 | **多发列表 = 0** | 三封多列表信（ping-02 三列表、ping-04 三列表）均为不同子系统列表，无重复名 |

判定口径（写死，便于复核）：**「缺收件人」= get_maintainer 输出里、`F:` 精确匹配到被改文件的段落下的 `M:`/`R:` 全部缺席**；
umbrella 段（`DRM DRIVERS` 的 airlied/simona、`THE REST`）与 `K:` 正则段（`INPUT MULTITOUCH` 的 Henrik Rydberg，`S: Odd fixes`）**不计缺**——
msm 件走 msm-next 树、drm 核心维护者不是 msm/panel 件的必经收件人；这条口径同样用于 §5。

## §5 在飞 `SEND.sh` 目标面（4 个系列，未投、未改）

原始行：`out/mail-audit-20261206/targets/mismatch.tsv`（9 行：3 缺收件人 + 1 多发列表 + 5 地址规范）。

| 系列 | 类 | 地址 | 证据 | 建议 |
|---|---|---|---|---|
| elden-dts-v10-delta-20261205 | 缺收件人 | abelvesa@kernel.org (Abel Vesa) | `M:3513 R:`（ARM/QUALCOMM SUPPORT）；`get_maintainer.pl`（git-mode, 0001）输出含他；`SEND.sh:23-24` TO/CC 均无 | CC 末尾补一行 |
| m8-mdss-v6-20261202 | 缺收件人 | robin.clark@oss.qualcomm.com (Rob Clark) | `M:8492 M:`（Qualcomm display，`F: drivers/gpu/drm/msm/`）；`SEND.sh:42-45` 无 | CC 补 |
| m8-mdss-v6-20261202 | 缺收件人 | freedreno@lists.freedesktop.org | `M:8500 L:`（同段）；`SEND.sh:42-45` 无 | To/CC 补列表 |
| aw88461-20261201-v3 | 多发列表 | alsa-devel@alsa-project.org | MAINTAINERS 0 命中；`SOUND` 只 `L: linux-sound@vger.kernel.org`（`M:26279`） | 删该地址 |
| ping-01 / ping-02 / m8-mdss | 地址规范（5 处） | `konrad.dybcio@oss…`、`dmitry.baryshkov@oss…`、`abel.vesa@oss…` | MAINTAINERS 分别记 `konradybcio@kernel.org`(:3512)、`lumag@kernel.org`(:8493)、`abelvesa@kernel.org`(:3513) | 统一 canonical 地址；ping-02 的 `dmitry@oss` 与 `lumag@` 是同人双投，建议删一条 |

汇总：在飞面 **错配 0 / 缺收件人 3 / 多发列表 1 / 地址规范 5**。
其中 **wcn7861-bt-v3 三面全 0**（`get_maintainer.pl` 输出逐个对上，含 `QUALCOMM BLUETOOTH DRIVER` 的 brgl）。

> 送达性说明（避免误升级）：`@oss.qualcomm.com` 两个地址在本仓历史线程里出现过，**很可能能送达**；
> 本条不是「会退信」的判断，只是「MAINTAINERS 里不是这个地址」。是否改，父代理裁，本 lane 不动文件。

## §6 系列基线（BASELINE.tsv `tree_ref` 面）

| 系列 | BASELINE.tsv | tree_ref / 实测基线 | 说明 |
|---|---|---|---|
| battmgr-sdp-20261129-v17 | **无** | `torvalds@v7.4-rc4` = `b6a9fa34ce418`（`README.md:4-5`） | 目标树 = `sre/linux-power-supply for-next`；mainline rc4 是 pre-image 代理 |
| dpu-gamma-lut-v2-…-sent-20261117 | **无** | `666539eecd`（`README.md:26`） | 目标树 = msm-next（`drm/msm.git`）；基线取 mainline |
| m4-camss-v2-20261031 | **无** | `v7.3-rc7`（`v2-0000-cover-letter.patch:28`） | 目标树 = linux-media（linuxtv `media.git`，`M:16960 T:`） |
| dwc3-v17-20261130 | **无** | `torvalds@v7.4-rc5` = `fe6ff8d5d675c`（`README.md:5-6`） | 目标树 = `gregkh/usb usb-next` |
| elden-dts-v10-delta-20261205 | **无** | `ca0eb21c2777`（cover `base-commit:`，= qcom `for-next` applied 2/2） | 目标树 = qcom for-next |
| wcn7861-bt-v3-20261205 | **有** | `torvalds@v7.4-rc5`（`BASELINE.tsv` 1 行） | 目标树 = bluetooth-next（本地无克隆，已在该文件注明） |
| aw88461-20261201-v3 | **无** | `v7.4-rc3` = `aebb72744764`（`README.md:59,67`） | 目标树 = `broonie/sound for-next` |
| m8-mdss-v6-20261202 | **无** | `v7.3-rc7` = `24a19b953e2a`（`README.md:29`） | 目标树 = msm-next |

**这是一条会真挡门的缺口，不只是文档瑕疵**：`scripts/send-preflight.sh:199-203`
——「给了 `--series`、没给 `--tree/--base`、系列目录又无 `BASELINE.tsv`」⇒ 直接 `baseline tree undeterminable … exit 2`；
`m8-mdss-v6/SEND.sh:44` 正是 `--name X --series <dir>` 这种形状 ⇒ 该脚本的 preflight 门必红。
**修正建议**（不在本 lane 动）：给这 7 个系列补 `BASELINE.tsv`（照 `drm-panel-*`/`wcn7861-bt-*` 的两列形状：`<file>\t<tree_ref>\t<sha>`），
或在各自 `SEND.sh` 里显式传 `--base <tag>`。补哪个由父代理按「是否还会重投」裁。

## §7 方法与只读证明

- 收件人集合的来源：4 封草稿用 `email`/`awk` 解析信头（与 gate `c8` 的 RFC 解析同源），`SEND.sh` 用 `grep '^TO=\|^CC='` 逐行拼（含 `CC="$CC,…"` 的累加行）。
- MAINTAINERS：两份副本（本地 `build/elden-tree/MAINTAINERS` 7.4-rc3 / `out/upstream-targets-20261205/02-MAINTAINERS-master.txt` 2026-12-05 现取）；
  行号以 master 副本为准（更新的那份），本地树行号作旁证列在 §2 第 4 列。
- 工具：`perl build/elden-tree/scripts/get_maintainer.pl --no-git --no-rolestats (-f <file> | < patch)`，原始输出 = `out/mail-audit-20261206/targets/get_maintainer.txt`（116 行，18 个文件 / 4 个系列的 git-mode 结果）。
- **零外发**：未跑 `SEND.sh --send` / `send-approval` / `mailctl` / 任何 SMTP RCPT 探针；未生成 `SENT.md`；未改 `out/mail-20261209/**` 与 `patches/upstream/**`。
- 复现一遍：`bash .pi/plans/2026-12-06-第二十八轮-…/gate.sh --lane c`
