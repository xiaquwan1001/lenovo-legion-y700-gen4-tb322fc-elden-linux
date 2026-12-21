# M3 板支持系列（2026-10-13）

> ⚠️ **本目录 = v1，已被 `../m3-v2-2026-10-17/` 取代（2026-10-17）**。v1 的 3 枚补丁中，`0001`
> （`usb-psy-name` 文档化）按 Krzysztof 意见**整体撤回**；`0002`/`0003` 重做为 v2 的两枚（去掉属性顺序踩踏、
> 修 lkp 告警、修 sashiko 的 4 条）。评审意见与逐条处置见 `../m3-v2-2026-10-17/README.md` §1。

上游基线：
- **pristine 参照 = tag 提交** `24a19b953e`（`Linux 7.3-rc7`）。「以 `build/m2-worktree` 当 pristine」是错的——它是工作树，当前 = pristine + 本片补丁（tip `6d73764570`）。重建 pristine 参照：`git -C geekidos-linux worktree add --detach <dir> 24a19b953e`。
- 本片工作树 = `build/m2-worktree`，分支 `m3/usb-psy-name`（tip `6d73764570`）；独立复核树 = `build/m3-verify-0001`。
规则 = `archive/20261219-reports-old/upstream-policy-20261013.md`；分片与验收口径 = `archive/20261219-reports-old/m3-series-plan-20261013.md`。

## M3-1 USB 双连接器片 —— 3 枚已投（2026-10-13，cover MID `20261013102927.1141696-1..4`；后被 `../m3-v2-2026-10-17/` 取代，见文首）

| 补丁 | 主题 | 内容 |
|---|---|---|
| `0001-dt-bindings-usb-snps-dwc3-document-usb-psy-name.patch` | `dt-bindings: usb: snps,dwc3: document usb-psy-name` | 补上游文档缺口：驱动已读该属性而 `Documentation/` 无任何描述 |
| `0002-dt-bindings-usb-snps-dwc3-describe-the-two-connector.patch` | `dt-bindings: usb: snps,dwc3: describe the two-connector HS data path` | `port-select-gpios` + `ports` 端点 `mux-state`/`usb-role-switch` + `$defs/hs-port` + 条件校验 |
| `0003-usb-dwc3-support-two-connectors-sharing-one-HS-data-.patch` | `usb: dwc3: support two connectors sharing one HS data bus` | `core.h`（`dwc3_role_mux`/`dwc3_role_port`）、`core.c`（`__dwc3_set_mode` 在旧 host/gadget 拆除后切数据通道）、`drd.c`（每连接器一个 role switch + 互斥仲裁 + 状态机）、`debugfs.c`（mux 存在时拒写 `mode`） |

**验收证据（全部本机实跑）**

| 门 | 命令 | 结果 |
|---|---|---|
| checkpatch | `scripts/checkpatch.pl --strict --no-tree patches/upstream/m3-2026-10-13/*.patch` | 3/3 **0E/0W/0C**「ready for submission」 |
| binding 自检 | `dt-doc-validate …/snps,dwc3-common.yaml` | **rc=0** |
| 编译 | `make -j8 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- drivers/usb/dwc3/` | **rc=0**，无 error/warning（`core.o`/`drd.o`/`debugfs.o` 重编） |
| 对板 DTB 的效果（三点对照，pristine binding 为 `24a19b953e`） | 板 DTB `dt-validate -s <pristine>/Documentation/devicetree/bindings` | pristine **382 行 / usb 节点 3 / endpoint 2** → +0001 **380 / 2 / 2**（`usb-psy-name` 诊断 2→1）→ +0001+0002 **372 / 0 / 0**（`usb-psy-name` 0）⇒ `UPSTREAM-REVIEW` §3.4 点名的红点由 **0002 消掉**，0001 只去掉 `dt-core.yaml` 的冗余类型诊断 |

**设计取舍（重要，供 review 与后续片复用）**

- **不改 `pre_set_role` 签名**：payload 原版把 `struct dwc3_glue_ops.pre_set_role` 改成返回 `int` 并导出 `dwc3_qcom_glue_ops`；而上游 v7.3-rc7 已把 `dwc3_qcom_set_role_notifier` 重写为 `void` + `current_role` 去抖。直接移植会**回退上游新代码**，故本系列保留上游 `void` 签名——mux 路径不依赖该返回值，只影响单连接器路径的错误上报（可另立小补丁）。
- **`usb-psy-name` 的归属**：它是上游驱动在用、上游 binding 未文档化的属性 ⇒ 补在 `snps,dwc3-common.yaml` 是对的（不是"vendor 私货写进通用文件"）。
- **板 DTS 侧**：`&usb` 的 `port-select-gpios` / `ports` 段随 **M3-2 板基础片** 一起发（板本身尚未上游）。
- payload 的 `dwc3_check_halted()` 未纳入（payload 私有辅助），若 review 需要可另议。

## 独立复核（lane D / `ustc-audit`，2026-10-13）

复核报告：`archive/20261219-reports-old/m3-1-0001-verify-20261013.md`（编排者已对关键项二次复跑，见下）。

| 项 | 结论 |
|---|---|
| 补丁可干净应用到 pristine | ✅ `git am` rc=0（审计树 `build/m3-verify-0001`） |
| `dt-doc-validate` / `checkpatch --strict` / `send-email --dry-run` | ✅ 与本文数字一致 |
| 0001 的效果 | ✅ 复核确认：**仅** −2 行、`usb-psy-name` 诊断 2→1；**单独 0001 不能让该节点合规** |
| 「`qcom,sm8750-dwc3` 未在上游登记 ⇒ 节点根本不合规」 | ❌ **已被编排者复跑推翻**：pristine `qcom,snps-dwc3.yaml` 第 77/228/576 行已列该 compatible；节点残留诊断在 +0002 后归零 |
| 环境说明需限定 | ✅ 采纳：`git send-email` 在 git 2.53 无 `--no-confirm`，用 `--confirm=never`；`get_maintainer.pl` 须在树根运行 |
| 反证（改名后诊断数回到基线） | ✅ 测量方法有效 |

## 待做

| 片 | 内容 |
|---|---|
| M3-2 | 板基础片（UFS/PMIC regulator/TLMM/gpio-keys/ramoops/framebuffer/pmic-glink + `&usb` 段）；切分台账 = `archive/20261219-reports-old/m3-2-board-basics-split-20261013.md`（⛔ 空骨架，待重建），依赖面 = `archive/20261219-reports-old/m3-missing-support-matrix-20261013.md` |
| M3-3..M3-6 | 音频/显示/相机/无线；依赖面与 Q2 偏离 = `archive/20261219-reports-old/m3-missing-support-matrix-20261013.md` |

## 发送纪律

英文 commit + `Signed-off-by: Xu Qianhui <xiaqinghuan@mail.ustc.edu.cn>`；在**树根**跑 `scripts/get_maintainer.pl` 取收件人；`git send-email --dry-run --confirm=never`（git 2.53 无 `--no-confirm`）通过后发送；lore 复核归档（技能 `upstream-mail-ustc`）。

## 投递记录（2026-10-13 18:29 +0800，**已发送**）

系列用 `git format-patch --cover-letter -3` 重生成（补 cover letter，编号 0/3–3/3），发送前 checkpatch 4/4 = 0E/0W。

| 邮件 | Message-ID | 归档（lore 独立取回） |
|---|---|---|
| [PATCH 0/3] 封面 | `20261013102927.1141696-1-xiaqinghuan@mail.ustc.edu.cn` | 已归档 |
| [PATCH 1/3] document usb-psy-name | `20261013102927.1141696-2-xiaqinghuan@mail.ustc.edu.cn` | 见 §归档复核 |
| [PATCH 2/3] describe the two-connector HS data path | `20261013102927.1141696-3-xiaqinghuan@mail.ustc.edu.cn` | 见 §归档复核 |
| [PATCH 3/3] support two connectors sharing one HS data bus | `20261013102927.1141696-4-xiaqinghuan@mail.ustc.edu.cn` | 见 §归档复核 |

- 收件人：To = Greg Kroah-Hartman / Thinh Nguyen / linux-usb@vger.kernel.org；Cc = Rob Herring / Krzysztof Kozlowski / Conor Dooley / devicetree@vger.kernel.org / linux-arm-msm@vger.kernel.org / linux-kernel@vger.kernel.org。
- 发送命令：`git send-email --confirm=never --suppress-cc=self --to=... --cc=... patches/upstream/m3-2026-10-13/*.patch`（dry-run 先过、Result: OK）。
- 本地正文字节 sha256（与归档 raw 逐字比对用）：

```
1878412fdba242291e740e0f26cc35d7e3010a997120bc5d5e60791e32f3ebab  0000-cover-letter.patch
605b54f6ea5b915fff109822ee596f43d261e6beecc7570f24f88d686035edf3  0001-dt-bindings-usb-snps-dwc3-document-usb-psy-name.patch
368ae7c84d657019d38f87e73e1a40f74fbf627c6e77b116f9d989a75fd2a061  0002-dt-bindings-usb-snps-dwc3-describe-the-two-connector.patch
19bd4b7b4de24876d6a45bcb0a4a318b4cdaad4c4e1d4422bf51d1df3bc9771d  0003-usb-dwc3-support-two-connectors-sharing-one-HS-data-.patch
```
- 回信跟踪：`read-mail-ustc.py --days 7 --replies-only`。
