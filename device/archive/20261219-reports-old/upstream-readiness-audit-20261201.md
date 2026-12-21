# 上游化完成度审计（对抗「AI 建议清单」逐条核对，2026-12-01）

> **性质**：主机侧**只读复核 + 一处独立重跑**。零投递、零 `git commit`、未改 `TASKS/**` 与 `patches/**`；
> 唯一写入 = 本文件 + `reports/artifacts/upstream-readiness-20261201/`（4 份原始日志）。
> **输入**：外部给的一份「做到规范 / 天花板 / 社区杠杆」通用建议（用户转述，2026-12-01）+ 本仓既有台账
> （`TASKS/UPSTREAM.md` §7、`archive/20261219-reports-old/upstream-status-20261125.md`、`archive/20261219-reports-old/upstream-backlog-audit-20261129.md`、`DEVICE/CAPABILITIES.md`）。
> **窗口**：`2026-12-01T06:47Z`（`date -u` 实测）→ `07:1xZ`。基线 = **torvalds `7.4.0-rc5`**（本轮现查 `Makefile` 200 / 81790 B）。
> **证据等级**：本文件所有数字都注明了「本轮实测」或「引自某文件」；未实测的写「未证」。

---

## §0 结论（六个数字）

**一句话**：**流程规范度已经高过那份建议的模板**（checkpatch/dtbs_check/binding 三门全绿、AI 披露与证据链标准化），
真正的完成度瓶颈**不在「怎么写补丁」，而在「上游板 DTS 只描述了 6 个 compatible」**——即「板级能力覆盖」而非「提交纪律」。

| 指标 | 本轮实测值 | 判据 |
|---|---|---|
| 真进 `torvalds/master` 的我方提交 | **0** | `qcom.yaml`（39790 B）`elden`=0；`sm8750-lenovo-elden.dts` 404 |
| 进维护者树 + linux-next | **1 系列 / 3 枚**（wl2868c） | `broonie/regulator` commit 页 200 且含 `Qianhui Xu`；next 的 `willsemi,wl2868c.yaml` 200/2444 B；torvalds 两文件 404 |
| `patches/upstream/` 规模 | **109 目录 / 318 枚 / 28 个系列行** | `ls -d …|wc -l`；recon §2 归并 |
| 独立重跑门禁（本轮） | **apply 2/2 rc=0；`CHECK_DTBS` 1 诊断→0；DTB md5 = `50f7cede…`（与包内 GATES 逐字节同）** | §2 |
| 批量 checkpatch（本轮） | **30 枚 / 15 系列 → 0 ERROR**，5 条 W 全属提示类 | §2 |
| 上游板 DTS 能力覆盖 | **136 行 / 6 个 compatible**（日常线 **3178 行 / 35 个**）⇒ 行覆盖 **4.3%**、兼容类 **17%** | §1-A、§3 |

---

## §1 逐条核对那份建议

### A. 设备树 / binding（对方建议的第 1 条，也是「最可控」那条）

| 建议 | 本仓实况 | 判 |
|---|---|---|
| 按主线 binding 重写 DTS、`dt_binding_check`/`dtbs_check` 全绿 | 现状**确实全绿且可复现**（§2 本轮独立跑出同结果）；`dt-doc-validate` + `yamllint -c bindings/.yamllint` + `dt-check-style --mode strict` 三门也全 rc=0 | ✅ |
| 用标准 compatible、不写私有属性 | 板件唯一残留诊断 = `willsemi,wl2868c` **schema 未进 mainline**（依赖上游取件，不是私有属性）；vendor-only 属性（`usb-psy-name` 等）已在 v8 前清掉（`archive/20261219-reports-old/upstream-policy-20261013.md` §3 D7） | ✅ |
| ——但这条建议**没覆盖真正的缺口** | **上游板 DTS 只有 136 行、6 个 compatible**（`lenovo,elden`、`qcom,sm8750`、2×fixed-clock、1×fixed-factor-clock、`regulator-fixed`、`willsemi,wl2868c`），来源 = wl2868c v6 系列里拆出的「最小板文件」；本地日常线 3178 行 / 35 个 compatible ⇒ 显示/触屏/USB-PD/音频/WiFi-BT/传感器/相机 sensor 全都不在上游 DT 里 | ⚠ **最大缺口** |

> 也就是说：上游 CI 永远会绿，因为**板文件只描述了板上 6 类节点**。合规 ≠ 完整，这两件事在本项目里已经分叉。

### B. 驱动「用主线子系统框架重写」

| 建议 | 本仓实况 | 判 |
|---|---|---|
| 优先用现有框架 | 已有成文红线（`archive/20261219-reports-old/upstream-policy-20261013.md` §1 强制框架 17 项）与三问门；本轮 checkpatch 全绿说明「形状」层面已过 | ✅ |
| 把 BSP 私有驱动改写后提交 | 已完成 8 类中的一部分（wl2868c 进树；aw88461/aw86927/dwc3/mdss/dsi-phy/camss/coresight 在飞或备料） | 🟡 |
| 仍树外的能力 | **`DEVICE/CAPABILITIES.md` §0 桶④ = 8 类**：iris DTS、novatek 触屏、aw88461、WCN7861(WiFi+BT)、GPS/`gmu@3d37000` 形态、传感器 fastrpc 1 行、tplg、camss sm8750 | 🟡（其中 4 类**在 §7 无台账行**，见 §3） |

### C. U-Boot（对方建议第 3 条）

**不适用，且已论证过**：本机引导链 = 原厂 XBL/ABL → **UEFI（Mu/EDK2）→ GRUB/EFI-stub**，
不是「自己写 defconfig + DDR 初始化 + `OF_UPSTREAM`」。依据 `archive/20261219-reports-old/bootloader-alternatives-survey-20261030.md`
F-06/F-08/F-09：① coreboot 的 Qualcomm 端口全是 ChromeOS/WoA、`sm8750` 0 命中；② Mu-Silicium 同 SoC（OnePlus 13）
已能 Linux Boot，但仍是 L1 形态（XBL/ABL 在位）；③ 截至 2026-10-31 无任何公开项目在 SM8750 上替换 ABL。
⇒ 这条建议在本项目里应改写为「**把 UEFI payload 与 DT 传递链写成可复现文档 + 上推 Mu-Silicium issue**」，成本可见、收益小。

### D. 提交规范（一个 patch 一件事 / commit message / 附门禁结果）

| 建议 | 本仓实况 | 判 |
|---|---|---|
| 一枚一件事 | 有 `archive/20261219-reports-old/upstream-policy-20261013.md` 三问门 + 各 `GATES.md`；v9/v10 拆分即按 Krzysztof「one logical action」要求做过 | ✅ |
| commit message 写清硬件行为 | 台账里逐系列有 `claims.tsv`/`RESPONSE-*.md` 体例 | ✅ |
| 附 dtbs_check 结果 | 31 个目录带 `GATES*`，本轮抽验 1 个包（elden v10）**逐字节复现**其 md5 | ✅ |

### E. 天花板（对方列的 4 条，逐条对本项目事实）

| 对方说的天花板 | 本板实况（`DEVICE/CAPABILITIES.md` + `DEVICE/README.md` §1.2） | 判 |
|---|---|---|
| GPU/ISP/Modem/WiFi-BT blob 只能加载 | GPU：`gen80000_{gmu,sqe,aqe}` 与上游**同 sha**（比对方预期的乐观）；WiFi/BT：`ath12k/PEACH/*` 8 件 + `qca/brh*` 5 件 vendor-only；ISP：走 camss + ADSP blob；Modem 不投入 | ✅ 一致 |
| 安全启动 / TEE / AVB 不能替换 | Vendor TEE/SPU/Modem/Gunyah 已裁决「不立项」；ABL 不可替换已论证（§C） | ✅ 一致 |
| 私有电源管理只能绕过 | PMIC 走 `qcom-rpmh-regulator`×6 正常；唯一「私有协议」= ADSP 充电 ICL（已被上游 `be5e7367bceb` 覆盖，本机实测通过） | ✅ 一致（且已收口） |
| 面板 init 序列只能照搬 | `csot,pp8807hb1-1` 面板驱动**已在 mainline**（`panel-novatek-nt36536.c` 14107 B，本轮 200）；未投的是 4 枚增强（40/24Hz + prepare/attach 修） | ⚠ 比对方预期好，但增强件卡在本地 |

**固件边界数字**：`versions/firmware-manifest.tsv` 122 行；能力表口径 = 请求 **27/27 在位**、linux-firmware 逐字覆盖 **5/27**、
**3 块 16 件不可分发**（WCN7861 全家 / 触屏 / awinic ACF）。⇒ 「用标准 `request_firmware` 机制封装」这条**已经做到**。

### F. 社区与工具杠杆（对方第 2 节）

| 对方建议 | 本仓实况 | 判 |
|---|---|---|
| dtbs_check CI 门禁 | **没有**：仓库无 `.github/`、无 `.gitlab-ci.yml`，`scripts/` 里也**没有**任何 `dtbs_check`/`CHECK_DTBS` 脚本（本轮 `grep -rl` 空）。门禁全部靠报告里手敲命令 | ❌ **真缺口，且是自己能补的** |
| DTS lint 脚本 | 无自研 lint；`checkpatch` 用法已踩坑成文（`PITFALLS #725`） | ❌ |
| 设备兼容性数据库 | `DEVICE/CAPABILITIES.md`（32 块 × 五桶 + 复现入口 `scripts/capability-audit.sh`）= 对方说的「事实标准」雏形 | ✅ |
| 缺 binding 的驱动补 YAML | 已在做（aw86927/aw88461/dwc3/mdss/tnoc…），且逐条有 `dt-doc-validate` 记录 | ✅ |
| 操作手册 | `RUNBOOK-BRINGUP/`（Phase −1…9）+ `INDEX.md` 入口阶梯 | ✅ |
| 参与 LKML/协议层讨论 | 有（Marc Zyngier 的 kexec-LPI 回信即反例教学、Dmitry 的 R-b 线程） | ✅ |

---

## §2 本轮独立复核（命令 + 结果，父进程亲手跑）

环境：`git worktree add /tmp/w740 fe6ff8d5d675c`（7.4-rc5，从 `~/elden-cache/build/daily` 的 partial clone 取，5 秒）、
`O=/tmp/w740-out`、`build-slot take y700-elden:upstream-audit-dtbs -j10`（已 `drop`）。

| 门 | 命令（摘要） | 结果 |
|---|---|---|
| 基线 | `curl .../torvalds/.../plain/Makefile` | `7.4.0-rc5`，81790 B |
| elden v10 应用 | `git apply --check` + `git apply` ×2 | **2/2 rc=0** |
| `dtbs_check`（无 wl2868c binding） | `make … CHECK_DTBS=y qcom/sm8750-lenovo-elden.dtb` | rc=0，**恰 1 条**：`pmic@2f: failed to match any schema with compatible: ['willsemi,wl2868c']` |
| `dtbs_check`（补 next 的 binding 后） | 同上 | **0 诊断**；DTB `104158 B`，md5 **`50f7cede1d01a45f9c1eb647b4577cc4`** = 包内 `GATES.md` G7 记录值**逐字节相同** |
| binding 三件套 | `dt-doc-validate` / `yamllint -c Documentation/devicetree/bindings/.yamllint` / `scripts/dtc/dt-check-style --mode strict` | 2 文件全 **rc=0** |
| 批量 checkpatch | `perl scripts/checkpatch.pl --strict --no-tree - < <patch>`，15 个最新在飞系列 | **30 枚 0 ERROR**；5 条 W = `Unknown commit id`（`--no-tree` 假阳性，sha 真实存在）、`added…MAINTAINERS?`（提示）、pstore 0002 的 `LINUX_VERSION_CODE`（重排既有打印行，非新增用法） |
| 合入状态（内容级） | torvalds plain 抓 11 个文件 | 见 §0 表；`aw88461.c` 404、`aw86927.c` `AW86937`=0、`camss-csid.c` 无 unwind、`coresight-ctcu` 无 `MODULE_DEVICE_TABLE`、`dsi_phy_7nm.c` `PLL_SYSTEM_MUXES`=2、`mdss-common.yaml` 单 `resets` |

原始日志：`reports/artifacts/upstream-readiness-20261201/{dtbs1.log,dtbs2.log,dtbcheck.log}`。
复跑：`/tmp/w740`（1.9 G，留着可续；不要了就 `git -C ~/elden-cache/build/daily worktree remove /tmp/w740`）。

---

## §3 新发现（§7 台账**没有行**的缺口，按成本排）

| # | 缺口 | 现查证据 | 建议形状 |
|---|---|---|---|
| **N1** | **novatek NT36536 SPI 触屏**：本地 `drivers/input/touchscreen/novatek-nvt36xxx-spi.c` **926 行**在树外；上游 `novatek-nvt-ts.c` **9061 B** 仅 I2C/NVT-TS 协议 | `grep -ci novatek TASKS/UPSTREAM.md` = **0**；`patches/upstream/` 无该目录；v10 板 DTS 无触屏节点 | 扩上游 `novatek-nvt-ts`（新增 SPI 通道 + no-flash fw 上传），binding 复用；这是「板子合入了也用不了触屏」的直接原因 |
| **N2** | **nt36536 panel 4 枚增强**已写「upstream-ready」却**从未投** | `patches/upstream/m3-4-2026-10-13/` 无 `SENT.md`；上游 panel 仍只有 120/60/30 Hz（本轮 200 抓取） | 重放 7.4-rc5（62+/18−）→ 投 dri-devel；24/40 Hz 是本机刷新率特性的上游化本体 |
| **N3** | **iris 板级 DTS**（`&iris{okay}` + 上游 `vpu35_p4.mbn`）未提交 | `grep -ci iris TASKS/UPSTREAM.md` = 0；`DEVICE/CAPABILITIES.md` 桶④ 已列 | 并进下一版板 DTS（与 Q36 的签名固件上机一起） |
| **N4** | **tplg 二进制投 linux-firmware**（建议路径 `qcom/sm8750/LENOVO/…`） | `TASKS/UPSTREAM.md` 仅 1 句提及，无 M 行；`DEVICE/CAPABILITIES.md` §2 有建议 | 走 linux-firmware 的 `qcom/` 路径 + 许可证声明；可与音频 dai-link 板件同批 |
| **N5** | **`gmu@3d37000` 节点形态**（本板 0x68000 vs 上游 0x6c000，跟随 vendor 未证） | `grep -ci 'gmu@3d37000' TASKS/UPSTREAM.md` = 0 | 先做单变量取证（GPU 频率表），再决定是 DT 差异还是驱动 quirk |
| **N6** | **仓库自身没有 `dtbs_check` 自动门** | 无 `.github/`、无 `.gitlab-ci.yml`；`grep -rl 'CHECK_DTBS\|dtbs_check' scripts/ tools/` 空 | 把 §2 的四条命令固化成 `scripts/gate-upstream-dtbs.sh <series-dir>`（worktree + apply + checkpatch + dtbs + md5 对照），每系列出件前跑一次 |

> N1/N2 是「能力面」缺口（合入了也缺功能），N3/N4 是「板文件覆盖面」，N5 是取证前置，N6 是工具债。

---

## §4 与那份建议的差异（该采纳 / 不该采纳）

- **该采纳**：① CI/lint 门禁（N6，自己仓库先有牙齿）；② 把「设备兼容性事实标准」继续做成机器可读（`CAPABILITIES.md` 已有，建议加 `--json` 出口供门禁消费）；③ linux-firmware 打包（N4）。
- **不适用**：U-Boot defconfig/DDR/`OF_UPSTREAM`（本项目走 UEFI 链，且同 SoC 无先例）；「从零写驱动」类（主干驱动基本已在 mainline，缺的是板件与增量）。
- **必须顶回去的一句**：对方把「dtbs_check 全绿」当成完成度指标 —— 在本项目里这已经成立，而**上游板文件只覆盖 6 个 compatible**，
  所以「绿」只证明没写错，不证明写全。完成度的分母应改为 **`DEVICE/CAPABILITIES.md` 的 ⑤ + ④ 清单**（17 达成 / 8 类未上游化）。

---

## §5 建议下一步（成本升序，均不阻塞现有 12-09 批次）

1. **N6（小时级）**：`scripts/gate-upstream-dtbs.sh`，输入 `patches/upstream/<系列目录>`，输出 rc + `GATES.md` 片段；首个消费者 = elden v11/下一版板 DTS。
2. **N2（半天）**：panel 4 枚重放 + 门禁 + 投 dri-devel（与 M6 DSI 线同一批 reviewer）。
3. **N1（1–2 天）**：novatek SPI 扩展现有 `novatek-nvt-ts`，先在 QEMU/单变量上机验，再投。
4. **N3/N4（随板件批次）**：iris 节点 + 音频 dai-link + tplg 一并进 v11 板系列（需先解决 `willsemi,wl2868c` 取件依赖）。
5. **N5（取证前置）**：`gmu@3d37000` 单变量测量，出结论再决定是否进 DT 系列。
