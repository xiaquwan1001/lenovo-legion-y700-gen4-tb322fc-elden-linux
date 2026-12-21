# 复核：`archive/20261219-denial-line/denial-mainline-lessons-20261219.md`（只读二次核验 + 查漏补缺）

> 复核对象：`archive/20261219-denial-line/denial-mainline-lessons-20261219.md`（62 行，2026-12-19 16:39）。
> 主线依据：本机 `~/src/qcom-for-next`，实测 `git log -1` = `1745cacf8`（Merge branches … into for-next；`git describe` 无 tag，行号均按该 commit 现查）。
> 原始证据：`archive/20261219-denial-line/denial-k1-port-20261219.md`（204 行）、`archive/20261219-denial-line/denial-pr-prep-20261219.md`（113 行）、`archive/20261219-denial-line/denial-step2-r13{5,6,7,8}-20261219.md`、`archive/20261219-denial-line/denial-mobile-elden-20261218.md`、`reports/phosh-mobian-return-prep-20261219.md`、`out/denial-step2-20261219/**`、`reports/trials/index.tsv`、`~/src/denial/linux-perpetua`、`~/src/denial/phonewave`。
> 本轮只读：未改任何文件、未跑设备命令、未外发、未 commit。

**verdict = PASS-WITH-NOTES｜P0 = 0 / P1 = 4 / P2 = 7｜漏项 16（全部成立）**

---

## 1. L1–L10 逐条复核（引用/行号/口径）

| 条 | 报告行 | 报告引用 | 现查原文 | 结论 |
|---|---|---|---|---|
| L1 | :32 | `submitting-patches.rst:168-196` | 168 `Separate your changes`／171 `Separate each **logical change** into a separate patch`／190-194 bisect 论述／196-197 「only post say 15 or so at a time」 | 存在、支撑 |
| L1 | :32 | `bindings/submitting-patches.rst:13-16` / `:57-58` / `:68-73` | 13-16 Documentation+include/dt-bindings 单独 patch；57-58 binding patch 在实现代码之前；68-73 DTS 单独 posting 或系列末尾（否则 non-bisectable） | 三条全部逐字对得上 |
| L1 | :32 | `maintainer-soc.rst:182-186` | 句子实为 **181-183**（`submaintainers will do the same… Driver, defconfig and devicetree changes should…`） | 行号起点偏 1，符号级无误（见 P2-2） |
| L2 | :33 | `submitting-patches.rst:201-227` | 201 `Style-check your changes`；218-220 checkpatch 是 guide；222-225 三级；227 `justify all violations that remain` | 存在、支撑 |
| L2 | :33 | **`submit-checklist.rst:57-61`（checkpatch + justify）** | 57-58 = 「userspace 接口改 patch 要 Cc linux-api」；60-61 = ioctl 编号表；**checkpatch+justify 实为 66-69** | **P1-1 引用错行** |
| L3 | :34 | `maintainer-soc.rst:164-173` | 169-171 `make dtbs_check should not add any new warnings`；`For RISC-V and Samsung SoC, … W=1` | 支撑（W=1 平台面见 P2-5） |
| L3 | :34 | `maintainer-soc-clean-dts.rst:14-23`、`maintainer-devicetree.rst:29` | clean-dts 17-22 = W=1 不得新增 warning；devicetree 29-30 = 「DTS must pass schema checks… or at least do not add any new warnings」 | 支撑 |
| L4 | :35 | `1.Intro.rst:126-176`、`submit-checklist.rst:52`、`writing-bindings.rst:21-22` | 126「keeping code separate (out of tree) is a false economy」；52 `All new module parameters are documented with MODULE_PARM_DESC()`；21-22「DON'T refer to Linux or "device driver" in bindings」 | 三条全部对得上；`grep -rn of_machine_is_compatible Documentation/` = **0 命中**，故「非成文硬条」判断正确 |
| L5 | :36 | `submitting-patches.rst:168-196`、`bindings/submitting-patches.rst:57-73` | 同上 | 支撑「无成文条文、属推论」的判定 |
| L6 | :37 | `submitting-patches.rst:28-45`（获取当前树、基于主线/**linux-next**开发） | 28-42 只讲 mainline / 子系统树；**`grep -n linux-next submitting-patches.rst` = 0 命中** | 前半成立，linux-next 归因错文件（P2-3） |
| L6 | :37 | `submit-checklist.rst:135` | 135-137 `Tested with the most recent tag of linux-next` | 支撑 |
| L7 | :38 | `admin-guide/{pstore-blk,ramoops,serial-console}.rst` 存在、`kernel-parameters.txt:1407`、`submit-checklist.rst:116-135` | 三件 `ls` 在；1407 = `earlycon= [KNL,EARLY]`；116 = `Test your code` 小节，135 = linux-next | 支撑 |
| L8 | :39 | `submitting-patches.rst:45-83`、`:550-556`、`submit-checklist.rst:116-135` | 45 = `Describe your changes`；550-553 `A Tested-by: tag indicates that the patch has been successfully tested`；556 = `Reviewed-by:` 起 | 支撑（但漏了 `coding-assistants.rst:70-72` 的 MUST，见 L8′） |
| L9 | :40 | `writing-bindings.rst:51-71`、`bindings/submitting-patches.rst:60-66`、`arm/qcom.yaml:1385` | 51 `DO make 'compatible' properties specific`／53 禁通配与族名／70-72 SoC-specific + fallback；60-66 compatible 必须先在 binding 文档化（并注明 checkpatch 会告警）；`qcom.yaml:1385` = `# Board compatibles go above`（上方正是 enum 列表，1374-1383） | 支撑；`of_machine…` 无成文依据，砍 Denial 身份门的判定正确 |
| L10 | :41 | `submitting-patches.rst:396-443` | 396 `Sign your work - the Developer's Certificate of Origin`；409 `Developer's Certificate of Origin 1.1`；437 `Signed-off-by: …`；440 `git commit -s` | 行号区间正确；**但「直接成立」需加限定**（P1-3） |

---

## 2. Findings

### P1-1 `submit-checklist.rst:57-61` 是错行（报告 :33，L2 行）
现查：`Documentation/process/submit-checklist.rst:57-58` = 「Patches that change userspace interfaces should be CCed to linux-api@vger.kernel.org」，`60-61` = ioctl 编号表；checkpatch + justify 在 **66-69**（`1) Check for trivial violations with the patch style checker prior to submission (scripts/checkpatch.pl). You should be able to justify all violations that remain in your patch.`）。
最小修法：把 `submit-checklist.rst:57-61` 改为 `submit-checklist.rst:66-69`。

### P1-2 L3 口径过宽：「主线没有 known 白名单豁免机制」与成文冲突
报告 :34 与 §1 L3（:19）把主线口径写成「不得新增 warning」，并断言主线**没有**豁免机制。但 `Documentation/process/maintainer-soc-clean-dts.rst:18-20` 明文：
> `Warnings in a new board DTS, which are results of issues in an included DTSI file, are considered existing, not new warnings.`

这正是本次被 `dt-schema.known` 登记的两条「继承 SoC finding」（`archive/20261219-denial-line/denial-k1-port-20261219.md:60` #20「`dt-schema.known`（2 条继承 SoC finding）」）。同文件 :20-22 另给跨树判据：「For series split between different trees … warnings on **linux-next** are decisive」。
最小修法：L3 改述为「新板 DTS 自身引入的 warning 不得有；**因 include 进来的 DTSI 产生的 warning 主线视为既有**（clean-dts:18-20）」——即带走进「按 warning 归属分类」的方法，而不是带进 `dt-schema.known` 白名单文件。

### P1-3 L10「直接成立」漏掉主线对 AI 署名的成文禁令；§3 又把 AI 披露整体列为「不带走」
- `Documentation/process/coding-assistants.rst:34-41`：「**AI agents MUST NOT add Signed-off-by tags.** Only humans can legally certify the DCO. The human submitter is responsible for … Adding their own Signed-off-by tag」；同文件 :66-67 亦写「Commit the working fix … Do not add a Signed-off-by tag」。
- `Documentation/process/generated-content.rst:72-83` 要求「be transparent about the origin of content in **cover letters and changelogs**」，列出 what tools / input / which portions / how tested。
- 本次 `elden-port` 25 枚是我们（agent 侧）写的，`archive/20261219-denial-line/denial-k1-port-20261219.md` §6 记录 `checkpatch --no-signoff` 跑法 ⇒ 与主线成文要求直接相撞。
最小修法：L10 追加「SoB 必须由人类提交者加，AI/agent 不得自己加（coding-assistants:34-41）」；§3 第 4 条（:48）把「AI 披露格式」改成「Denial 的披露**格式**不带走，但披露**义务**在主线成文（generated-content:72-83）」。

### P1-4 §4「已执行并实测」无任何归档件，且与同镜像前三次读数冲突
- 目录与 record 层面：`out/denial-step2-20261219/` 只有 `r135 r136 r137 r138`（无 r139）；`reports/trials/index.tsv` 末条 = `2026-12-19T08:26:48Z denial-step2-bisect-s1-arm-smmu-20261219`（= 16:26 CST，NOROUTE），**s1 之后没有任何 PASS/回滚 record**；`reports/` 下亦无 r139 报告。
- 读数冲突：报告 :59 记 `systemctl --failed = 1（kdump-load.service）`，但同一 vk212 回滚件、同一 Denial 根在 `out/denial-step2-20261219/r136/vk212-post-rollback.log:3` 与 r137 同件读数为 **0**（r135:11/r136:11/r137:11 三份报告均记 `systemctl --failed`=0）。
- 「14 s」来源可疑：`archive/20261219-denial-line/denial-k1-port-20261219.md:152` 里 14 s 是作为**对照基线**引用的（「vk212 对照 14 s」），而三次有归档的回滚实测是 **21 s / 25 s / 12 s**（r135:11 / r136:11 / r137:11）。§4 的 `Sending 98304 KB OKAY 2.253s / Writing OKAY 0.043s`（:56）与 r135(2.250/0.038)、r138(2.254/0.061) 都不同 ⇒ 像是真跑但**未落日志**。
最小修法：把本次回滚的 host 日志补进 `out/denial-step2-20261219/r139/` + 一条 `reports/trials/…rollback-vk212-r139.json`，或在 §4 明标「读数未归档，系统提示词口径以实测为准待补证」；`kdump-load.service` failed=1 必须给出来源命令输出。

### P2-1（报告 :17 / :32）「config 片段单独」不是主线成文物
`ls ~/src/qcom-for-next/arch/arm64/configs/` = `defconfig  hardening.config  virt.config`（无按 feature 拆的片段）。Denial 那 10 个 `arch/arm64/configs/*.config`（`archive/20261219-denial-line/denial-pr-prep-20261219.md` §2.1）是 Denial 布局。主线对应条文只是 `maintainer-soc.rst:181-183`「driver / defconfig / devicetree 分**分支**」。→ 建议把「config 片段单独」从 L1 的可带走项降级为「Denial 布局，不带走」，主线保留「defconfig 改动与 driver、DTS 分开」。

### P2-2（:32）`maintainer-soc.rst:182-186` 应为 `181-183`；且该段是**给 SoC 维护者/子维护者的 pull request 拆分支**规则，普通投稿者面对的成文条文是 `bindings/submitting-patches.rst:68-73`。

### P2-3（:37）L6 把「基于 linux-next 开发」挂在 `submitting-patches.rst:28-45` 下，但该文件全文无 `linux-next`（grep 0 命中）；主线条文只在 `submit-checklist.rst:135`。

### P2-4（:18 / :33）「第二轮才拆成 25 枚并清零」：`archive/20261219-denial-line/denial-k1-port-20261219.md` §6 原文是「0 error / 0 warning（**仅 5 条新文件 MAINTAINERS advisory**）」——「清零」应写「0 error / 0 warning + 5 条 MAINTAINERS advisory（advisory 非硬项）」。

### P2-5（:34）「W=1 严格仅 RISC-V/Samsung」偏窄：`maintainer-soc.rst:170-171` 原文确是 RISC-V 与 Samsung，但 `MAINTAINERS` 的 `P:` 引用把 `maintainer-soc-clean-dts.rst` 挂给了 Samsung(3636)、Tesla FSD(3829)、Google Tensor(11425)，且该文档 `:12` 是「This document referenced in MAINTAINERS impose additional requirements」⇒ 正确表述是「按 MAINTAINERS 的 `P:` 条目生效的平台（现为 Samsung / Tesla FSD / Tensor，ARM64 QCOM 条目**未**引用）」——这对「我们走 qcom 树要不要 W=1」是有操作意义的。

### P2-6（:60）「已提 7 条上游 issue 台账」 vs `archive/20261219-denial-line/denial-issues-20261219.md:19`「**6 条**均已 `upstream-gate record` 写入 records.tsv」（:5 又说「拆 7 条」）。台账 7 / record 6 的口径差应沿用原报告写法，别合并成 7。

### P2-7（:17 / :32）L1 的四个子项被整体判「直接成立」，但「SoC dtsi 与板 DTS 分开」在主线**没有**成文条文（`maintainer-soc.rst:143-157` 只规定命名分层 `$soc.dtsi / $soc-$board.dts`，拆分 submit 层面只有 `bindings/submitting-patches.rst:68-73` 的「DTS 单独 posting」）。建议把它并入「维护者惯例」一栏，与 L4 同处理。

---

## 3. 漏项清单（本次暴露、报告未收、主线条文现查成立）

| # | 漏项（可复用经验） | 主线依据（现查 file:line） | 本次暴露来源 |
|---|---|---|---|
| G1 | 新/改 binding 必须过 `make dt_binding_check`（不是只看 `dtbs_check`）；`dtbs_check` 会**静默跳过**有错的 schema | `Documentation/devicetree/bindings/submitting-patches.rst:35-42`；`bindings/writing-schema.rst:218-225`、`:232-234`（"dtbs_check will skip any binding schema files with errors"）、`:238`（可两目标同跑） | `archive/20261219-denial-line/denial-k1-port-20261219.md:13`：全部门禁是 `devices/check`（含 dt-schema），报告 L3 只提 `dtbs_check` |
| G2 | **新 binding 必须双许可** `GPL-2.0-only OR BSD-2-Clause` | `bindings/submitting-patches.rst:47-48` | 本次新写 5 个 binding（`denial-k1-port:60` 「4 处 binding 拆成独立提交…共 5 枚」），报告零字 |
| G3 | binding 内 example DTS 必须过 `scripts/dtc/dt-check-style` **strict** 无 warning；新代码 dt-check-style『relaxed』零 warning、strict 应处理掉多数 | `bindings/submitting-patches.rst:44-45`；`process/maintainer-soc.rst:173-175` | `denial-k1-port:15`（`dtbs` 编译 0 warning 的读数）与 dtb-strict 面 |
| G4 | **AI/agent 不得自行加 SoB**；AI/工具生成内容的**披露义务**是成文 | `process/coding-assistants.rst:34-41`、`:66-67`；`process/generated-content.rst:72-83`（+ `:51` 把 `checkpatch.pl --fix` 也列入 in-scope） | `denial-k1-port:60`（`--no-signoff` 跑法）、`archive/20261219-denial-line/denial-pr-prep:90`（PR 必填 AI 披露） |
| G5 | AI 助手 MUST 流程：先读**整篇** process 文档（禁关键词取段）、非平凡 bug 先给 reproducer、找到就必须写 fix、**必须明说没做到/未上机测的** | `process/coding-assistants.rst:46-56`、`:57-65`、`:70-72`（"maintainers currently waste too much time analyzing unverified reports and untested fixes"） | 报告 L8「未实测必须写明」只引了 `submit-checklist:116-135`，漏了这条 MUST 强度更高的条文 |
| G6 | 修 bug 的提交要带 **`Fixes:` 标签**（至少 12 位 hash + 标题） | `process/submitting-patches.rst:146-151`、`:604-611`；`coding-assistants.rst:66-67`（"a Fixes tag"） | 系列里的 `cbe971771`（clk/iommu/backlight fixes，r138:44）一类修复无 Fixes（`denial-k1-port:56` 只有 subject） |
| G7 | backport 用 **`git cherry-pick -x`**（保留上游 commit id） | `process/backporting.rst:73`（"Don't forget to cherry-pick with ``-x``"）、`:31-32`、`:57` | `denial-pr-prep:30` 的 commit 顺序 ①「upstream backports（`git cherry-pick -x`）」 |
| G8 | 系列别一次发太多：**一次 ≤15 枚**，其余等评审；多枚必须有 cover letter | `process/submitting-patches.rst:196-197`（"only post say 15 or so at a time"）、`:865-871`（`git format-patch --base=auto --cover-letter`） | 本次 series = 25 枚（`~/src/denial/linux-perpetua` `git rev-list --count` = 25，实查）——直接撞线 |
| G9 | 基于**非主线/子系统树**的系列要带 `base-commit:` 信息 | `process/submitting-patches.rst:841-889`（`--base=auto` → `base-commit:` trailer） | 系列基于 `origin/perpetua/v7.3` `538e1ecdc`（`denial-k1-port:10`），不是 mainline |
| G10 | binding patch 的 subject 前缀与长度纪律：`dt-bindings: <binding dir>: ...`；别写 Documentation/doc/YAML/binding；80 字符 | `bindings/submitting-patches.rst:13-16`（报告只引 13-16 说明「单独 patch」）、`:23-29` | 5 枚 binding commit 的命名（`denial-k1-port:60`） |
| G11 | binding 是**对外 ABI**（非 Linux 项目也在用）、节点名不可当 ABI，改既有 binding 要额外谨慎 | `bindings/submitting-patches.rst:84-86`；`bindings/writing-bindings.rst:34-36` | `denial-k1-port:57` #18「dt-bindings: describe what the SM8750 tablet uses」（改既有 qcom/mdss/q6apm binding） |
| G12 | 新板 DTS 因 include 的 DTSI 产生的 warning 主线视为「既有」；跨树系列以 linux-next 判 | `maintainer-soc-clean-dts.rst:18-20`、`:20-22` | `denial-k1-port:60` #20 的两条「继承 SoC finding」 |
| G13 | 新/改 Kconfig 选项：不得打乱菜单、非例外默认 off、**必须有 help 文本** | `process/submit-checklist.rst:28-39`（28 `Review Kconfig changes`；31-33；35） | 本次新 Kconfig 符号 + `devices/elden/kernel.config`（`denial-pr-prep:32`）、`denial-k1-port:60` #6 ——报告对 Kconfig 零字 |
| G14 | 收件人：用 `scripts/get_maintainer.pl` 取名单，**Cc DT 维护者**，并发 devicetree 邮件列表 | `submitting-patches.rst:237-240`；`bindings/submitting-patches.rst:50-55` | `denial-pr-prep:88` 用 `upstream-gate --placement` 替代，报告未提主线这条 |
| G15 | 跨维护者树的**分支依赖**要显式说明；`include/dt-bindings/` 头文件缺失会让 DTS 分支 `make dtbs` 失败 | `maintainer-soc.rst:109-121`（`Driver Branch Dependencies`，:119-121） | L6 的「134 shared 修改 triage / 版本差」正属这一类 |
| G16 | **pstore/blk 的两条内核事实**应从「不带走」提回可复用经验：`=y` 时 `best_effort` 默认 false（不传 `pstore_blk.best_effort=Y` 什么都不 attach）；内建路径只认 `PARTLABEL=`/整设备，不认 `/dev/disk/by-partlabel/…` | `fs/pstore/blk.c:55-57`（`static bool best_effort; … default: off`）、`:291`（`if (!best_effort)`）；`block/early-lookup.c:236`、`:248`（`strncmp(name, "PARTLABEL=", 10) == 0`） | `denial-k1-port:154-158`（§8.2 三条硬事实）、`archive/20261219-denial-line/denial-step2-r137`（pstore-fixed 仍无记录） |

（未列的常见项经查不成立或已被报告覆盖，不凑数：`of_machine_is_compatible()` 禁令——`Documentation/` 0 命中，报告判断正确；`MAINTAINERS` 新增文件条目——`submit-checklist.rst` 无该条，只有 checkpatch advisory，报告「advisory」处理正确。）

---

## 4. §3「不带走清单」复核（报告 :43-49）

- 判定：**5 条中 3 条完全正确、2 条需微调**，无「把 Denial 专有项当可带走」的反向错误（除 L1 的 config 片段，见 P2-1）。
  - :45 fdt-handoff 三向契约 = Denial 私有（`denial-pr-prep:31-35`）✓ 正确不带走。
  - :46 `devices/{elden,config,check}`、`dt-schema.known`、`devices-N-elden` release 布局 ✓ 正确（`denial-k1-port:60`、`denial-pr-prep:26` 全为 Denial 工具面）。
  - :47 phonewave `device.toml`/`boot/tail/*` ✓ 正确（实查 `~/src/denial/phonewave/devices/elden` 5 件：`device.toml`、`README.md`、`boot/tail/{phone.conf,stock-firmware.conf,stock-firmware.sha256}`）。
  - :48 「AI 披露格式」——格式确为 Denial 私有，**但披露义务是主线成文**（generated-content:72-83）⇒ 见 P1-3。
  - :49 「pstore 路径」——它属于**主线内核行为**（fs/pstore/blk.c:55-57、block/early-lookup.c:236,248）⇒ 误列入「不带走」，见 G16。同句其余的二分结论（handoff 全段、arm-smmu s1、剩余候选）与设备侧局部状态确为 Denial 树/设备专有 ✓。

## 5. §4 与 r138 / phosh-mobian-return-prep 的一致性（报告 :51-62）

- **一致项（已逐项实查）**：
  - Denial 根 386.11 GiB、`LABEL=linux` ✓（`reports/phosh-mobian-return-prep-20261219.md:85-86`）。
  - 主机镜像 `sha256sum out/denial-rootfs/rootfs-denial-trixie-20261218.ext4.img` = `5d7af0fc617ddaedf78d9d0c9b5c8bf095366a791e012fe9ba5a59276c90353c` ✓；`elden-rootfs-20261218.tar.zst` mtime 12-18 21:20、7.9 亿字节 ✓（实测 `ls`）。
  - `~/src/denial/linux-perpetua` `elden-port` HEAD `232ef1ad5`、25 枚 ✓（`git rev-list --count` = 25）；phonewave `devices/elden/` 5 件未 commit ✓（`git status --short` = `?? devices/elden/`）。
  - §4 对下一步的引用准确：prep `:101-107` 的「通道 0 零写盘优先」与 `:107` 的 `fastboot boot` 写 Denial 根警告、`:114` 的 `ROOTSPEC=LABEL=linux` 覆盖写路线，与报告 :61 表述一致 ✓。
- **不一致/缺证项**：
  - P1-4（见上）：恢复动作无归档；`systemctl --failed=1` 与 r135/r136/r137 同镜像读数 0 冲突；「14 s」与归档的 21/25/12 s 不符。
  - 遗漏：`archive/20261219-denial-line/denial-step2-r138-20261219.md:52-60` 记明设备当时**停在 s1 挂死内核、需用户物理进 BL**；§4 只说「已执行」，未记这一步（谁做、何时做）与 rest 的 `slot-attr.py` 欠账落地与否（该欠账只出现在 §3 :49）。
  - 报告 :60 的「已提 7 条」与 `denial-issues-20261219.md:19` 的「6 条已 record」不一致（P2-6）。
  - 未夸大：§4 没有宣称 Step2 成功，也没有把 PR 说成已投（:53 明确「不投、不 push」）✓，与 r138 的「Step2 首启通过前禁止 push/开 PR」口径一致。

---

## 6. 建议修改清单（最小改动）

1. :33 `submit-checklist.rst:57-61` → `:66-69`（P1-1）。
2. :19 / :34 L3 补 clean-dts:18-20「DTSI 继承的 warning 视为既有」+ :20-22 linux-next 判据（P1-2）。
3. :41 L10 追加 `coding-assistants.rst:34-41`（AI 不得加 SoB）；:48 §3 改述 AI 披露（P1-3）。
4. :51-59 §4 补 r139 归档或用「未归档」标注 + 给 `systemctl --failed=1` 的来源（P1-4）。
5. :17/:32 把「config 片段单独」移出可带走项；`182-186` → `181-183`（P2-1/P2-2）。
6. :37 删掉 submitting-patches 与 linux-next 的绑定（P2-3）。
7. :18/:33 「清零」加「+5 条 MAINTAINERS advisory」；:34 补 MAINTAINERS `P:` 口径（P2-4/P2-5）。
8. :49 把「pstore 路径」从「不带走」移到可复用经验（G16）。
9. 新增一节「漏项 L11+」收 G1–G15（每条带现查 file:line，见 §3 表）。
