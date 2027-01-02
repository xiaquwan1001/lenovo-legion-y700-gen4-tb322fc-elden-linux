# dwc3 v20 候选备料（2027-01-02）—— 离线与 QEMU 全绿，**未上机、未签 DCO、未外发**

> 对应调查决策：[dwc3-v20-design-investigation-20270102.md](../../../../usb/reports/dwc3-v20-design-investigation-20270102.md)。
> **当前状态**：已完成 **WP1**（核查仓内无 Y700 Gen4 开关 IC 型号/原理图证据 → 锁定路线 C）与 **WP2**（在最新 `gregkh/usb` `usb-testing` 上压平生成 4 枚候选并通过全部离线/DT/构建/QEMU 门禁）。**WP3（真机物理插拔与 `-EBUSY` 实测）未上机**（任务板 `[需后续上机]` 卡 `t-20270102-341820`），**WP4（用户 DCO 签署与 `send-gate.sh` 实发）未执行**；cover 保留 `@@V20_HWTEST_PENDING@@` 占位符且四枚补丁未代签 `Signed-off-by`。

## 1. 基座与文件清单

- 目标基座：`gregkh/usb` `usb-testing` = `4282ca8931bb8199f569bb2bb46752b22b6b31f4`（2027-01-02 现取，较 v19 基座 `190437dbf8` 更新了 `MAINTAINERS`）。
- 干净重放基线树：`/tmp/dwc3-v20-base`；补丁生成树：`/tmp/dwc3-v20-work`（HEAD `19f039d139`，tree `d6a7cc1ae628fc4111a1018686ed6accfb5de707`）；构建验证树：`/tmp/dwc3-v20-build`。
- 已发 v19（[dwc3-v19-20261229](../dwc3-v19-20261229/)）与本地 S1（[dwc3-v19-sashiko-20261229](../dwc3-v19-sashiko-20261229/)）均保持原样未改。

| 件 | 主题 | 变更摘要 |
|---|---|---|
| [v20-0000-cover-letter.patch](v20-0000-cover-letter.patch) | `usb: roles: support two connectors sharing one HS data bus` | 正文 11 行（不含占位符），逐条 changelog 闭合 Rob v18、Sashiko v19 1/3/2/3/3/3 与 krzk 反馈；明确说明 `mux-controls` + port `reg` 与路线 A 切换门；含 `@@V20_HWTEST_PENDING@@` 占位 |
| [v20-0001-dt-bindings-usb-usb-drd-add-boolean-type-to-usb-.patch](v20-0001-dt-bindings-usb-usb-drd-add-boolean-type-to-usb-.patch) | `dt-bindings: usb: usb-drd: add boolean type to usb-role-switch` | `usb-drd.yaml` +1 行 `type: boolean`（同时满足 Rob #4 不在 `usb-hs-mux.yaml` 重复定型与 Sashiko L2 独立校验） |
| [v20-0002-dt-bindings-usb-add-USB-HS-connector-mux.patch](v20-0002-dt-bindings-usb-add-USB-HS-connector-mux.patch) | `dt-bindings: usb: add USB HS connector mux` | 路线 C：`usb-hs-mux.yaml`（164 行）显式 `port@0/1/2` + `reg: const` + `ports.additionalProperties: false`，清零全部 OS/驱动/查找 prose，明写控制脚与 `mux-supply` 归 `mux-controls` provider；`MAINTAINERS` +6 |
| [v20-0003-usb-roles-support-port-scoped-lookup-and-group-r.patch](v20-0003-usb-roles-support-port-scoped-lookup-and-group-r.patch) | `usb: roles: support port-scoped lookup and group registration` | 压平 v19 0002 + S1 0002 + S1 0003；保持既有 `usb_role_switch_register()` 14 行 kerneldoc 原位不动（`class.c` +102/-4，`usb-hs-mux.h` +12，`MAINTAINERS` +1） |
| [v20-0004-usb-roles-add-USB-High-Speed-connector-multiplex.patch](v20-0004-usb-roles-add-USB-High-Speed-connector-multiplex.patch) | `usb: roles: add USB High Speed connector multiplexer driver` | 压平 v19 0003 + S1 0004（`usb-hs-mux.c` 279 行 + Kconfig/Makefile/MAINTAINERS）；单活口互斥、重叠 `-EBUSY`、无在线自动交接，诚实声明快速连续换口受异步 `NONE` 限制 |
| [BASELINE.tsv](BASELINE.tsv) / [SEND.conf](SEND.conf) / [SEND.sh](SEND.sh) | pre-image 基线与投递规格 | AI 披露严格置于各补丁与 cover 的 `---` 下方（已修复 S1 commit message 夹带披露的回归） |

## 2. WP2 离线与 QEMU 验证结果（2027-01-02）

| 检查项 | 命令摘要 | 结果 |
|---|---|---|
| 干净基线顺序重放 | 临时 index 从 `4282ca8931bb` 逐枚 `git apply --cached --check` + `--cached` | **4/4 通过**；`write-tree` 与工作树同为 `d6a7cc1ae628fc4111a1018686ed6accfb5de707`；`git diff --cached --check` 0 诊断；`8 files changed, 571 insertions(+), 4 deletions(-)` |
| `checkpatch --strict` | `perl scripts/checkpatch.pl --no-tree --strict --no-signoff -` | **4/4 均为 `0 errors, 0 warnings, 0 checks`**（7 / 176 / 197 / 304 行；`Signed-off-by` 刻意留待用户本人签署） |
| `msg-style-check.py` | `python3 kernel/upstream/scripts/msg-style-check.py kernel/dwc3/usb/drafts/dwc3-v20-20270102/` | **5/5 OK，`VERDICT: GREEN`，rc=0**（cover 11 行/3 段，1/4..4/4 为 5/8/8/9 行） |
| `dt_binding_check` | `build-kernel.sh CHECK_DTBS=y DT_SCHEMA_FILES=usb/usb-drd.yaml dt_binding_check` 与 `usb/usb-hs-mux.yaml` | **2/2 通过，0 诊断**；`dt-doc-validate`、`dt-check-style`、`yamllint` 均 0 诊断 |
| 负例与板 DTB 校验 | `python3 kernel/usb/scripts/hs-mux-schema-test.py .../bindings --board .../sm8750-lenovo-elden.dtb` | **8/8 PASS**（example、board DTB、extra port、wrong reg、missing endpoint、missing flag、u32 flag、string flag） |
| 裁剪 schema 独立对照 | 仅含 `usb-drd.yaml` + `usb-hs-mux.yaml` + `mux-consumer.yaml` 的最小 schema 校验 `<42>` | **修前复现漏报**（`usb-drd.yaml: usb-role-switch: missing type definition`，0 诊断放行）；**修后精准拒收**（`usb-role-switch: size (4) error for type flag`） |
| 源码桩与故障注入 | `python3 kernel/usb/scripts/hs-mux-test.py /tmp/dwc3-v20-work`（GCC 与 `HOST_CC=clang` 各跑一轮） | **GCC 55/55 PASS**（core 45/45 + retry/reverse 10/10）、**Clang 55/55 PASS** |
| 内核编译 | `build-kernel.sh W=1 drivers/usb/roles/` 与 `Image.gz` | `class.o` + `usb-hs-mux.o` **0 warning / 0 error**；`Image.gz` 22,037,138 B，UTS `7.4.0-hs-mux-v20-0102+`，符号守卫 PASS，`vmlinux.symvers` 含 `usb_role_switch_register_group`（`EXPORT_SYMBOL_GPL` `module:usb-hs-mux`） |
| QEMU 全链冒烟 | `BOOT_WAIT=120 bash device/scripts/qemu-full-chain-smoke.sh --keep /tmp/dwc3-v20-build/arch/arm64/boot/Image device/out/initramfs-slim.cpio.gz` | **4/4 PASS（12 s）**（J1 Linux version、J2 EFI-stub、J3 `/init`、J4 ramfb/simpledrm）；不覆盖板 DT、GPIO29、UCSI、DWC3、UDC，**需上机** |

## 3. 发送前剩余硬门（WP3 + WP4）

1. **WP3 真机实测（未上机，卡号 `t-20270102-341820`）**：
   - 将本 v20 4 枚叠加板级 DTS/模块打包后，经 b 槽闸 `fb-boot.sh` RAM 启动（零写盘），配合人工物理插拔完成：
     - 长边/短边 × device/host 四格单口枚举（GPIO29 0/1 跟随、UDC `configured/high-speed`、xHCI 枚举）；
     - 双向先拔后插（确认拔出稳定后再插另一口）；
     - 双伙伴重叠接入触发 `-EBUSY` 且不破坏已占口会话，独立拔插后方可接管；
     - 正常 `reboot` 回生产槽、pstore=0、device-lock free。
   - 完成后用实测结果替换 `v20-0000-cover-letter.patch` 中的 `@@V20_HWTEST_PENDING@@`。
2. **WP4 用户 DCO 签署与投递（人工门，未执行）**：
   - 用户审阅定稿并为 4 枚补丁签署 `Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`；
   - 跑通 `kernel/upstream/scripts/send-gate.sh check --series kernel/dwc3/usb/drafts/dwc3-v20-20270102 --tree /tmp/dwc3-v20-base --base 4282ca8931bb8199f569bb2bb46752b22b6b31f4`；
   - 用户明确核对定稿后经 `send-gate.sh send --yes` 新线程发送。在此之前对 krzk 保持静默，不发空承诺回信。
