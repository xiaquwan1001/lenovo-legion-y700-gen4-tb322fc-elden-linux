# B21 板 DTS v13 投递件（第六十八轮 lane c，2026-12-09）—— **只备件，不实发，不 `--request`**

任务 = PLAN §2-c：把 r67 备料落成 `patches/upstream/elden-dts-v13-20261209/`（patch + README + SEND.sh + SENT 模板），
五门 + 补丁系列门 + 风格门 + 12-21 频门逐条实测贴原始读数，并写 12-21 当天 runbook。
**本轮零外发**：不 `--send`、不 `send-approval --request`、未生成任何审批申请单（L0 收口时串行做 request）。
**未放松任何一门**：频门 `--cap` 用默认 1、日期参数按任务书原样（`--date 2026-12-21`）、无 `--override-reason`、无 `--allow-verbose`。

## 0. 开工现状核实（PITFALLS #876：任务书代次当场核）

`ls -la patches/local/elden-dts-v13-20261209/`（r67 备料，代次与任务书相符）：

```
README.md
v13-0001-arm64-dts-qcom-sm8750-lenovo-elden-enable-iris-and-use-upstream-gmu.patch
negative-control/v13-neg-0001-broken-gmu-reg.patch
```

`patches/upstream/` 现状（开前）：`elden-dts-v9/v10/v11-20261126` 只剩重定向 README、
`elden-dts-v12-20261201` = README+GATES+1 枚未投、**无 `elden-dts-v13-*` 目录** ⇒ 本轮 = v13 首次落成上游投递件。
基线 `ca0eb21c2777` 在 `/home/xuqianhui/elden-cache/src/geekidos-linux` 可达
（`git rev-parse --short ca0eb21c2777` = `ca0eb21c27772`）；门禁 worktree
`~/elden-cache/trees/active/elden-dts-v13-20261209` 已在该 commit（开工时带 r67 残留改动，取收件面读数前先
`git checkout -- .` 归零；门脚本每次自行 `checkout --force + clean -xffd`）。

## 1. 成件（`patches/upstream/elden-dts-v13-20261209/`）

| 文件 | 说明 |
|---|---|
| `v13-0001-…enable-iris-and-use-upstream-gmu.patch` | r67 件正文逐字节相同；**2026-12-09 收口裁定把 Subject 改成 `[PATCH 1/1]`**（用户原话「改 [PATCH 1/1]」）⇒ 当前 sha256 = `6dccee11f4d8993c172f9a0d575d91107cb2764df42a0a278d7a3c007b0d7b3c`（见 §11） |
| `README.md` | 收件面（两条 get_maintainer 现算口径 + 存档路径）/ 基线 `ca0eb21c2777` / **为什么只 1 枚**（5 条理由）/ 12-21 五步 runbook |
| `BASELINE.tsv` | pre-image 取证：`qcom@for-next` + blob `73f4452`；并写明「preflight 别名表无 qcom 克隆映射 ⇒ 必须显式 `--base`，绝不回落 mainline」 |
| `SEND.sh` | 照 `../SEND-TEMPLATE.sh` 的 `send <patch> <to> <cc> <tag>` 形态；门 0/1/2 只在 `--yes` 硬拦（故 `--dry-run` 可跑，见 §5.4）；断言 = 件数 / Subject N/M（#812）/ From+SoB / 单文件 / 目标板文件 / `&iris` 在位 / **新增行不得出现 gmu** / 纯 ASCII / SENT.md 已填 MID 即拒重跑 |
| `SENT.md` | 发信后回填模板，**MID 留空** |
| `GATES.md` | G5 用的 DTB md5 可判记录（值来自 r67 独立测量 ⇒ r68 复算命中才算真回归判据） |

## 2. 收件面（基线树现算，非手抄）

| 命令（在 `~/elden-cache/trees/active/elden-dts-v13-20261209` @ `ca0eb21c2777` 树根跑） | 存档 |
|---|---|
| 树根下 `perl scripts/get_maintainer.pl --no-git-fallback --no-rolestats <v13-0001.patch>` | `logs/elden-dts-v13-r68-01-get-maintainer-patch.txt` |
| 树根下 `perl scripts/get_maintainer.pl -f arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts` | `logs/elden-dts-v13-r68-02-get-maintainer-file.txt` |

两条口径输出一致（2 QUALCOMM maintainer + 1 reviewer + 3 DT-binding maintainer + 3 列表）。
分工沿用 elden DTS 系列既有口径（`../elden-dts-v10-delta-20261205/SEND.sh`）：维护者进 To，
DT binding 维护者 + `R:`（`abelvesa@kernel.org` = MAINTAINERS `ARM/QUALCOMM SUPPORT` 的 reviewer）+ 列表进 Cc。

```
To: andersson@kernel.org,konradybcio@kernel.org
Cc: robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,devicetree@vger.kernel.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org,abelvesa@kernel.org
```

## 3. 五门（`scripts/gate-upstream-dtbs.sh`）

命令与退出码（原始日志 `logs/elden-dts-v13-r68-10-gate-dtbs.txt`，`GATE_RC=1`）：

```
$ bash scripts/gate-upstream-dtbs.sh patches/upstream/elden-dts-v13-20261209 --base ca0eb21c2777 --keep
  G1     GREEN 1/1 apply --check rc=0 + 成套 apply 落树
  G2     GREEN 1 枚 0 ERROR（W 合计 0；口径=只看 E，逐枚日志 g2-checkpatch-*.log）
  G3     SKIP 系列未改 Documentation/devicetree/bindings（无 binding 可检）
  G4     RED  4 条诊断（qcom/sm8750-lenovo-elden.dtb 4 条），见 g4-dtbs-check.log
  G5     GREEN 1 条 md5 记录一致（130efddd1d910c56e2df4f44437df36b；截断值已判=0）
RED=1 SKIP=1 日志=/home/xuqianhui/elden-cache/trees/gate-dtbs/elden-dts-v13-20261209-logs
```

成件全部落定（含 `BASELINE.tsv`、`GATES.md`、`logs/dry-run-…`）后**又原样重跑一次**：五门结果逐行相同
（`logs/elden-dts-v13-r68-29-gate-dtbs-finalstate.txt`，G5 仍 `记录(全量) 130efddd… = 一致`）。
G4 的 RED 在本节 §3.1 归因 = 存量，不当事、不洗绿。

逐门：

| 门 | 结论 | 原始读数 |
|---|---|---|
| G1 apply | 绿 | `--check … v13-0001-….patch rc=0`、`--check: 1/1`、`成套 apply: 1/1`、`改动文件 1 个（binding 0 / dts 1）` |
| G2 checkpatch | 绿 | `total: 0 errors, 0 warnings, 0 checks, 10 lines checked`（**0E/0W/0C**） |
| G3 dt_binding_check | 诚实 SKIP | 系列未改 `Documentation/devicetree/bindings`（无 binding 可检，原因由门脚本打印） |
| G4 dtbs_check | 门红 = **存量红，本补丁净增 0** | 见下方基线差分 |
| G5 DTB md5 | 绿 | 复算 `130efddd1d910c56e2df4f44437df36b qcom/sm8750-lenovo-elden.dtb` = `GATES.md` 记录一致 |

### 3.1 G4 基线差分（r68 现场复跑，不沿用 r67 结论）

无补丁基线（同一 obj、同一基线，`git checkout -- .` 后重编重校验）：
`logs/elden-dts-v13-r68-16-g4-baseline-nopatch.txt` ⇒ `grep -cE '^arch/[^:]*\.dtb: '` = **4**，
产物 md5 `20b128d6bb0d0c4629e7739d1cc39ac5`（= r67 记的无补丁值，逐位相同）。

```
$ diff <(无补丁 4 条 sorted) <(带补丁 4 条 sorted)      # logs/elden-dts-v13-r68-18-g4-baseline-diff.txt
diff rc=0（0 = 逐字节相同 ⇒ 本补丁净增诊断 0 条）
```

4 条存量诊断（`logs/elden-dts-v13-r68-18b-diag-baseline.txt` = `…18c-diag-withpatch.txt`）与归类：

| 诊断 | 归类 |
|---|---|
| `pmic@2f: failed to match any schema with compatible: ['willsemi,wl2868c']` | 上游 schema 缺口（板文件自带 camera PMIC，树内无该 binding） |
| `clock-controller@aaf0000 (qcom,sm8750-videocc): clocks: [[36], [108], [37]] is too long` | dtsi 存量（与本补丁无关） |
| `watchdog@16410000 (qcom,apss-wdt-sm8750): compatible: 'oneOf' conditional failed` | 上游 schema 存量 |
| `/soc@0/watchdog@16410000: failed to match any schema with compatible: ['qcom,apss-wdt-sm8750', 'qcom,kpss-wdt']` | 上游 schema 存量 |

⇒ **G4 的 RED 是门「0 诊断」口径下的存量红**：无一涉及 iris/gmu，本补丁净增 0。投递判据按
r67 同口径 = 「净增 0 且无本补丁相关诊断」；不修改门、不把 RED 说成 GREEN。

## 4. 阴性对照（必红 = 门非橡皮章）

对照件**由本轮投递件现场生成**（不是沿用 r67 文件）：pristine 树 @`ca0eb21c2777` → `git apply` 投递件本体
→ 给 `&gmu` 追加 `reg = <0x0 0x03d6c000 0x0 0x32000 0x0>`（多一 cell，即「reg 改错一位」类错）→ `git diff` 成件。
取证 = `logs/elden-dts-v13-r68-20-negctl-provenance.txt`：与 r67 对照件的 diff 体 `diff rc=0`（逐字节相同）；
件体 = `logs/elden-dts-v13-r68-19-negctl.patch`。

```
$ bash scripts/gate-upstream-dtbs.sh /tmp/r68-negctl/negative-control --base ca0eb21c2777 --keep   # logs/…-21-gate-negctl.txt
  G1 GREEN 1/1 | G2 GREEN 0 errors, 0 warnings, 0 checks, 17 lines checked | G3 SKIP
  G4     RED  11 条诊断（qcom/sm8750-lenovo-elden.dtb 11 条）
  G5     SKIP 系列目录无 README.md/GATES.md/logs ⇒ 无 md5 记录
GATE_RC=1
```

新增直指被改坏的那一处（`logs/elden-dts-v13-r68-22-g4-negctl.log`）：

```
arch/…/sm8750-lenovo-elden.dtb: soc@0 (simple-bus): gmu@3d6c000:reg:1: [0] is too short      （×2）
arch/…/sm8750-lenovo-elden.dtb: gmu@3d6c000 (qcom,adreno-gmu-830.1): reg: [[0, 64405504, 0, 204800], [0]] is too long
arch/…/sm8750-lenovo-elden.dtb: Warning (pci_device_reg): Failed prerequisite 'reg_format'   （+ i2c_bus_reg / spi_bus_reg / pci_device_bus_num 连锁）
```

⇒ 诊断 4 → **11**，G4 判红；G1/G2 仍绿属预期（该类错只有 dt-validate 抓得到）。

## 5. 补丁系列门（`scripts/send-preflight.sh`）

### 5.1 任务书字面写法（原样跑一次，记录为什么不能这么跑）

```
$ bash scripts/send-preflight.sh patches/upstream/elden-dts-v13-20261209
unknown arg: patches/upstream/elden-dts-v13-20261209        rc=2（usage；本脚本只收 --series/--patch）
```

### 5.2 只给 `--series`（不给基线）

```
$ bash scripts/send-preflight.sh --series patches/upstream/elden-dts-v13-20261209
baseline tree undeterminable: elden-dts-v13-20261209 的 tree_ref=qcom@for-next 别名 qcom 无本地克隆映射，请给 --tree/--base 或先克隆该树
rc=2                                                          # logs/elden-dts-v13-r68-24-preflight-nobase.txt
```

⇒ 与 `BASELINE.tsv` 里预先写明的限制一致：**板文件只存在于 qcom for-next**，回落 mainline 只会造出
「文件不存在」的假红，所以门必须显式给基线（这是给门喂对参数，不是放松门）。

### 5.3 正式跑（G1–G8 全跑，含 rcpt）

```
$ bash scripts/send-preflight.sh --series patches/upstream/elden-dts-v13-20261209 \
      --base ca0eb21c2777 --send-sh $PWD/patches/upstream/elden-dts-v13-20261209/SEND.sh
baseline_tag: ca0eb21c2777
tree: /home/xuqianhui/elden-cache/trees/active/send-preflight-apply-ca0eb21c2777
--G1 mode: single
[ok]   G1 applies clean on ca0eb21c2777
[ok]   G2 claim check rc=0            # patch-claim-check == RESULT: PASS (rc 0)，同一基线树取证
[ok]   G3 checkpatch 无 ERROR         # total: 0 errors, 0 warnings, 0 checks, 10 lines checked
[ok]   G5 msg-style 绿                # VERDICT: GREEN
[ok]   G4 rcpt check 无 REJECTED      # 10 个收件人：OK=0 REJECTED=0 UNKNOWN=10（探针出口 36.60.62.208 被 zen.spamhaus 列 ⇒ UNKNOWN 不作判据）
[ok]   G6 列表订阅状态全 confirmed/not-needed
[FAIL] G8 今日已给同一域/列表/系列族发过 ⇒ 拒发（等下一个 UTC 日）
VERDICT: FAIL（存在 [FAIL] 门 ⇒ 拒发）
PREFLIGHT_FAIL elden-dts-v13-20261209 /home/xuqianhui/y700-elden/reports/artifacts/send-preflight/elden-dts-v13-20261209-20261209T035554Z.txt 20261209T035554Z 5a967ef99c3e3422ea260f851a9d9e2870bc7819dab847cfe05bd66e39fa76f9
rc=1                                   # 全文 logs/elden-dts-v13-r68-28-preflight-after-edit.txt
```

→ 这份 receipt 是**改完 `SEND.sh`（`send` 行改成写字面文件名）后重跑的**，与当前件一致；
首次跑的全文 = `logs/elden-dts-v13-r68-25-preflight.txt`（receipt `…-20261209T035107Z.txt`，逐门读数相同）。
两次都是 `VERDICT: FAIL` + `PREFLIGHT_FAIL` 行（红门只印 FAIL，不印 OK = 设计如此）。

**唯一红门 = G8 频率**，读数 = 判定日 2026-12-09 的 `devicetree` / `kernel.org` / `linux-arm-msm` / `linux-kernel`
四键已被今天两封真实投递（`linux-firmware-sm8750-tplg-20261208` 01:55:42Z、`reply-loic` 03:23:58Z）占满
⇒ **本轮不发正好被门证实**，且 `family:elden-dts` / `mail.ustc.edu.cn` 两键 clear。
内容门（G1 apply / G2 claim / G3 checkpatch / G4 rcpt / G5 msg-style / G6 订阅）**全绿**。
不许用 `--override-reason`、不许改判定日绕过；**SEND 要求 receipt < 24 h ⇒ 12-21 当天必须重跑 preflight**
（本轮这份 receipt 到 12-21 必然过期，正是设计意图）。

### 5.4 `SEND.sh --dry-run`（不连 SMTP、不发信）

```
$ bash SEND.sh --dry-run            # 改 SEND.sh 前 = logs/elden-dts-v13-r68-26-send-dryrun.txt；改完重跑 = logs/elden-dts-v13-r68-27-send-dryrun-after-edit.txt；两次 rc=0
  门 0：无 PREFLIGHT_OK receipt ⇒ 先跑 …（今日 receipt 是 PREFLIGHT_FAIL ⇒ 正确拦住真发）
  门 1：未获用户二次核对批准（rc=1，status: no-approval）        # 本轮不 --request ⇒ 正确拦住
  门 2：频率门拒（rc=1，4 键 BLOCKED @2026-12-09）                # 与 §7 的 12-21 clear 形成对照
== dry-run v13-0001-iris-okay
  RCPT TO:<andersson@kernel.org> … RCPT TO:<abelvesa@kernel.org>（9 个，无多余 cc）
  Subject: [PATCH 1/1] arm64: dts: qcom: sm8750-lenovo-elden: enable iris video codec
  Subject 编号 ✓（#812）→ (dry-run only；真发：bash SEND.sh --yes)
```

三门在 dry-run 下只打印、不阻断，`--yes` 时全部硬拦（本轮**没有**跑过 `--yes`，一次都没有）。

## 6. 风格门（`scripts/msg-style-check.py --patch`）

```
$ python3 scripts/msg-style-check.py --patch patches/upstream/elden-dts-v13-20261209/v13-0001-*.patch
== patches/upstream/elden-dts-v13-20261209/v13-0001-….patch
   subject: arm64: dts: qcom: sm8750-lenovo-elden: enable iris video
   长度: 正文 9 行(不含 2 行 trailer) / 最长行 72 列 / 3 段
   OK
VERDICT: GREEN
rc=0                                   # logs/elden-dts-v13-r68-13-msg-style.txt
```

**WARN 清单 = 空（0 条）**；RED = 0。preflight 的 G5 同一判据独立跑出 `[ok] G5 msg-style 绿`（§5.3），两条一致。

## 7. 12-21 频门（`scripts/send-rate.py --check`，收件面同 §2）

```
$ python3 scripts/send-rate.py --check --date 2026-12-21 \
    --to "andersson@kernel.org,konradybcio@kernel.org" \
    --cc "robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,devicetree@vger.kernel.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org,abelvesa@kernel.org" \
    --series elden-dts-v13-20261209
send-rate: 判定日 2026-12-21（UTC）· 上限 1 次/天 · 收件人 9 个 · 键 5 个
  devicetree@vger.kernel.org                 clear
  family:elden-dts                           clear
  kernel.org                                 clear
  linux-arm-msm@vger.kernel.org              clear
  linux-kernel@vger.kernel.org               clear
rc=0                                       # logs/elden-dts-v13-r68-14-send-rate-1221.txt
```

`--cap` 未传 = 默认 1 次/天，未加 `--override-reason`。
对照读数（今天，`logs/elden-dts-v13-r68-15-send-rate-today.txt`）：**rc=1**、4 键 BLOCKED
（`kernel.org`/`devicetree`/`linux-arm-msm`/`linux-kernel` 命中今天两封已发）⇒ 今天不可发、12-21 可发，
两条都是实测而非推断。**待确认**：12-21 当天的键位只能当天再测（今天 clear ≠ 当天 clear）。

## 8. commit message 复核（只写直接相关内容 + 逐句可取证）

形状：subject 62 列（≤72）；正文 9 行 / 3 段 / 最长 72 列；`From:` + `Signed-off-by:` 齐；
checkpatch `0 errors / 0 warnings / 0 checks`（§3 G2、§5.3 G3 两条独立读数）。
废话扫描（`as you can see|this patch (does|adds|changes|will)|now we|in order to|please|thanks|note that|basically|simply|obviously|lenovo legion|y700` 等，大小写不敏感）
= **无命中**；无营销名/产品故事，只出现板文件自身的文件名。

逐句取证（树 = 基线 `ca0eb21c2777` 的 worktree）：

| commit message 里的论断 | 基线树证据 | 结论 |
|---|---|---|
| 「上游 `sm8750.dtsi` 有 iris 节点」 | `arch/arm64/boot/dts/qcom/sm8750.dtsi:3233` `iris: video-codec@aa00000 { compatible = "qcom,sm8750-iris";` | 成立 |
| 「照 `sm8750-mtp.dts` 的写法」 | `arch/arm64/boot/dts/qcom/sm8750-mtp.dts:982-984` = `&iris { status = "okay"; };` | 成立（逐字节同款） |
| 「驱动默认固件名即 `vpu35_p4.mbn`，无需 override」 | `drivers/media/platform/qcom/iris/iris_platform_vpu3x.c:50` `.fwname = "qcom/vpu/vpu35_p4.mbn"`；`sm8750.dtsi` 的 iris 节点**无** `firmware-name`（grep 0 命中） | 成立 |
| 「固件在 stock firmware 里可得」 | `DEVICE/CAPABILITIES.md` 桶② 行：`qcom/vpu/vpu35_p4.mbn` 在位（本机 rel0030，上游 `VIDEO.VPU.3.5-0040` 同名可替） | 成立（仓内既有取证） |
| 「a6xx gmu 驱动由 GPU 基址推导 mmio offset ⇒ 两种映射都可用」 | `drivers/gpu/drm/msm/adreno/a6xx_gmu.c:2286`（及 `:2446`）`/* Identify gmu base offset from gpu base address */ gmu->mmio_offset = (u32)(start - res->start);`（`res` = GPU 的 `kgsl_3d0_reg_memory`）+ `a6xx_gmu.h:139` `GMU_BYTE_OFFSET(gmu, offset) (((offset) << 2) - (gmu)->mmio_offset)` ⇒ 绝对地址 = GPU 基址 + offset×4，与 gmu reg 基址无关 | 成立（与 `archive/2026-12-21-old-reports/n5-gmu-dt-20261205.md` §58-67 同判） |

两个**边界项**（不改件，交 L0 定；改了必须重跑 §3–§7 全部并重算 sha）：

1. **第二段（gmu）在本枚 diff 里没有对应改动** —— 它是「为什么不写 reg 覆盖」的记录（N5 结论的落点，
   防后人把 vendor `0x3d37000/0x68000` 抄回板文件）。风格门判 GREEN、0 WARN，按「只写直接相关内容」的
   严口径它是可删项。**最小改法**（二选一，选一即可，不要都留）：
   ① 整段删除，把一句 why 压进首段末：`The GMU node keeps the sm8750.dtsi form.`；
   ② 保留但删去 vendor 数值（`0x3d37000/0x68000` 属下游树事实，pristine 树里取不到证）。
   ⇒ 状态：**待确认**（L0/用户决定；本轮不动投递件，以免 sha 变导致全部门读数作废）。
2. **「使能 iris 的收益」尚无实测** —— message 只说「已连线 + 固件可得 ⇒ enable」，未宣称解码可用
   （无 overclaim）；但 `archive/20261219-reports-old/dt-vk197-adsp-iris-20261127.md` + `TASKS` Q36 记的是
   「DT + 签名固件已活、**真解码仍红**」⇒ reviewer 可能问「enable 了能干什么」。
   ⇒ 建议 12-21 前决定是否补一句现状（或先做 Q36 上机验再投）；本轮不改件。状态：**待确认**。

## 9. 2026-12-21 发信日五步（本轮不执行；写全在此）

1. **频门 + 系列门（当天重跑，receipt 必须 < 24 h）**
   `python3 scripts/send-rate.py --check --date 2026-12-21 --to "$TO" --cc "$CC" --series elden-dts-v13-20261209` ⇒ rc 必须 0；
   `bash scripts/send-preflight.sh --series patches/upstream/elden-dts-v13-20261209 --base ca0eb21c2777 --send-sh $PWD/SEND.sh` ⇒ `VERDICT: OK` + `PREFLIGHT_OK` 行。
2. **审批门串行**（L0 收口/当天）：`bash scripts/send-approval.sh --request --series patches/upstream/elden-dts-v13-20261209 --send-sh $PWD/SEND.sh`
   ⇒ 把 `out/mail-20261221/APPROVAL-REQUEST.md` 呈用户 ⇒ 用户 `--approve --series … --by xuqianhui`
   ⇒ `--status` 必须 `approved` 且指纹与当前件一致（**改过任何一件都要重新 --request**）。
3. **实发**：`bash SEND.sh --yes` ⇒ SMTP 成功码 250（`Result:` 行按实际 stdout 记，不预写）× 1；**真 MID 只认该次 stdout / `logs/sent-v13-0001-iris-okay-<UTC>.txt`**，不猜。
4. **记账 + 归档复核**：`python3 scripts/send-rate.py --record --from-log logs/sent-….txt --series elden-dts-v13-20261209`
   （SEND.sh 已自动调，失败则下次 preflight G8 回填）→ `python3 scripts/mailctl.py lore-search "<Subject 片段>"`
   → 按 `t.mbox.gz` 状态码 + patchwork 复核（页面状态码不作判据）。
5. **回填 + 报备**：填 `SENT.md`（MID / Result / 认证 / patchwork / 机器人回复；填完 MID 后 SEND.sh 自动拒重跑）
   → 机器人 `[High]` 当轮处置或登记 → 报备 L0 更新 `TASKS/UPSTREAM.md` §7（M3-DTS/B21 行）与 `TASKS/NEXT.md` 指针。

## 10. 纪律与残留风险

**已守**：未 commit、未 push、未 `--send`、未 `--yes`、未 `send-approval --request`（`out/mail-20261209/APPROVAL-REQUEST.md`
里没有本系列，lane a 的 `reply-konrad` 行非本 lane 所写）；未改 `INDEX/TASKS/versions/ledger/RESOURCES/PITFALLS/AGENTS`、
未动别的 lane 的文件面、未动 `patches/local/**`（只读）与 `patches/upstream/elden-dts-v12-20261201`。
新写面 = `patches/upstream/elden-dts-v13-20261209/**`、`reports/elden-dts-v13-send-r68-20261209.md`、
`logs/elden-dts-v13-r68-*`、以及脚本自产的 `reports/artifacts/send-preflight/elden-dts-v13-20261209-20261209T03{51,55}Z.txt`（两份 receipt，后一份对应当前件）。

**残留风险**：
1. **12-21 键位待当天实测**：今天的 clear 不等于当天 clear（12-21 前后排期 B15=12-20 aw86927、B17=12-15 wcn7861 都占
   `kernel.org`/列表键 ⇒ 当天必须先跑频门再跑 preflight，红了就停手顺延，不许 `--override-reason`）。
2. **receipt 天然过期**：本轮 receipt 到 12-21 已失效 ⇒ 当天必跑（见 §9 步 1）；这也是 `SEND.sh` 门 0 的设计意图。
3. **G4 存量红**：4 条上游 schema 缺口若在上游被修掉，诊断数会变（那是好消息，但要重跑而不是引用本报告）。
4. **§8 两个待确认项**（gmu 段落取舍、使能收益未实测）未由 lane 擅自改动，需 L0/用户拍板后再决定是否出 v13b。
5. 树缓存：`--keep` 留了 `~/elden-cache/trees/{active,gate-dtbs}/{elden-dts-v13-20261209,negative-control,send-preflight-apply-ca0eb21c2777}*`
   供复跑（TTL=0 不自动回收）；`/tmp/r68-negctl/` 为一次性阴性对照目录，可随手删。

## 11. 收口后裁定（2026-12-09，用户「改 [PATCH 1/1]」）

- **Subject**：`[PATCH v13 1/1]` → `[PATCH 1/1]`。理由 = 内容首次公开；`v13` 是本地代次/目录名，公开线程只到 v10（v11/v12 从未投），
  写 v13 会让上游误以为跳过两版评审。patch 正文（含 Signed-off-by / commit message）零改动。
- **当前件 sha256** = `6dccee11f4d8993c172f9a0d575d91107cb2764df42a0a278d7a3c007b0d7b3c`。
- **重跑读数（同基线 `ca0eb21c2777`）**：
  - 五门 `logs/elden-dts-v13-r68-30-gate-after-subject.txt`：G1 GREEN / G2 GREEN（0E/0W/0C）/ G3 SKIP / G4 RED 4 条（存量，净增 0）/ G5 GREEN `130efddd…`；
  - 阴性对照 `logs/elden-dts-v13-r68-31-gate-negctl-after-subject.txt`：G4 4 → 11（仍判红，门非橡皮章）；
  - `msg-style-check --patch` = GREEN / 0 WARN；
  - `send-preflight`（`--series … --base ca0eb21c2777 --send-sh SEND.sh`）= 内容门全绿，仅 **G8 今日频率红**（12-21 当天重跑）；
    receipt = `reports/artifacts/send-preflight/elden-dts-v13-20261209-20261209T041540Z.txt`；
  - `SEND.sh --dry-run` rc=0，从 patch 头取到 `Subject: [PATCH 1/1]`（`logs/elden-dts-v13-r68-33-dryrun-after-subject.txt`）。
- **keep 树可回收**：`negative-control` 目录在 r68 未随件落 `patches/upstream/`，阴性对照件仍在 `patches/local/elden-dts-v13-20261209/negative-control/`。
