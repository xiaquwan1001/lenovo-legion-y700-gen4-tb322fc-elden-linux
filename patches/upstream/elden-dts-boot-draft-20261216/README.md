# elden DTS — Konrad v10 review draft (2026-12-16, **未发、未回信**)

> 本地草稿，**未发送**、未跑 `send-gate`/`send-approval`、未改任何在飞系列目录或台账。
> 处理对象：Konrad 对 `[PATCH v10 2/2]` 的 3 条意见（无 USB/serial/framebuffer；
> LDO 电压注释 superfluous；`gpio-reserved-ranges` 未知外设）。基线 =
> `ca0eb21c27772`（qcom `for-next` 已合入的 129 行板 DTS）。

## 1. 范围裁决变化（要求 1 的落点）

`archive/20261219-reports-old/dts-v10-sashiko-20261126.md` §5/§6 原裁 (A)「不扩、写进 cover」，但 §6 明写发信/改口径
触发条件之一 = **人类维护者重提 core 节点**。Konrad 这次正好重提，故本稿按触发条件改为
**补证据充分的 core boot 节点**，并保留无证据项的空缺 + 诚实依赖说明（要求 2）。

## 2. 件

| 文件 | 内容 |
|---|---|
| `0001-arm64-dts-qcom-sm8750-lenovo-elden-add-board-power-a.patch` | 加 PMIC include（pm8550/pm8550ve/pmih0108/pmk8550/sm8750-pmics）、`chosen`（空节点）、`vph_pwr`、`&apps_rsc` 6 个 regulator bank、`&ufs_mem_phy`/`&ufs_mem_hc`；更新 `wl2868c_vsys` 占位注释 |
| `0002-arm64-dts-qcom-sm8750-lenovo-elden-fix-two-DTS-comme.patch` | 删 LDO 电压冗余注释；`gpio-reserved-ranges` 加 `/* reserved for secure world */` |
| `reply.txt`（working copy；正式草稿在 `out/mail-20261216/reply-konrad-elden-dts/reply.txt`） | 交错引用回信草稿（无问候/无空话；已回填 Konrad v10 回复 MID `<ca8e1fe0-b849-4301-8363-66d4b528f2c2@oss.qualcomm.com>`） |
| `SEND.conf` / `SEND.sh` / `BASELINE.tsv` | 投递规格（TO/CC/族名/glob）、send-gate shim、基线 `ca0eb21c2777` |

## 3. 证据账（要求 2：无凭据不添加）

| 项 | 来源（可复跑） | 结论 |
|---|---|---|
| PMIC include 段 + `PMK8550VE_SID 8` | `out/dwc3-v18-20261216/board-dts-v18.dts:9-20`；`reference/upstream-pengyuluo/sm8750-lenovo-elden.dts:9-18` | 两份本地来源一致；PMIC 地址另与原厂 overlay `backup/stock-elden/elden.dts` 的 spmi fragment 一致 |
| `&apps_rsc` 6 bank（13,109 B） | 同上两份文件 `python` 抽块逐字节相等；`&apps_rsc` 仅引用 `vph_pwr` | 采用 |
| `vph_pwr`（3.7 V always-on） | `out/dwc3-v18-20261216/board-dts-v18.dts:1534-1543` | 采用 |
| `&ufs_mem_phy` / `&ufs_mem_hc`（109 B / 207 B） | 同上两份文件抽块逐字节相等 | 采用；依赖上述 RPMh 电源 |
| `chosen` 空节点 | `out/dwc3-v18-20261216/board-dts-v18.dts:1204`「mandatory, ABL requires the chosen node (not the fb) to boot」 | 采用；不写 `stdout-path`、不写选择值 |
| `gpio-reserved-ranges` 语义 | 原厂 boot FDT `<0x27 1 0x4a 1>` = `<39 1>, <74 1>`；`sm8750-mtp.dts:1294-1295` / `sm8750-qrd.dts:1081-1082` 同款 `/* reserved for secure world */`；原厂 overlay 对 39/74 无 consumer；无 NFC/FP 硬件证据 | 只写 secure world，不写具体外设名；`reference/upstream-pengyuluo/…dts:969` 的 `For CDT: <32 3> <37 2> <77 1>` 与 39/74 不符，**未采用** |

## 4. 明确未添加（无可靠资料 / 在飞依赖）

| 项 | 不添加的理由 |
|---|---|
| `stdout-path` / 串口 | 原厂/下游/Pengyu 三份 DT 均无 `stdout-path`；原厂只启 `uart14`（蓝牙）；本机 console 走 USB gadget `ttyGS0`。写哪个 UART 是猜 |
| `simple-framebuffer` | `out/dwc3-v18-20261216/board-dts-v18.dts:1210-1216`：MDSS 的 `DISP_CC_MDSS_CORE_BCR` 复位会抽掉 ABL 交接的 framebuffer，故工作 DT 故意不描述；显示/fbcon 随 panel 系列来 |
| USB | 两个 Type-C 连接器共享 HS 数据总线，依赖在飞的 dwc3/mux 系列（`M3`）；不写猜测形状 |
| `reserved-memory/splash_region` | 属显示交接；且上游会有 `unit_address_vs_reg` 冲突（已知，见 `archive/20261219-reports-old/driver-dt-upstream-conformance-20261201.md:115`），本稿不铺显示 |
| camera PMIC 真实输入轨 | 布线未文档化（v10 已声明）；保留固定 regulator 占位，只更新注释。**注意**：`patches/upstream/elden-dts-delta-v2-prep-20261206/` 的 one-line 占位注释若先落地，本稿的注释应与之一致后 rebase |

## 5. 本地门禁读数（2026-12-16，草稿轮）

| 门 | 结果 |
|---|---|
| `scripts/msg-style-check.py <本目录>` | **GREEN**（0001 正文 8 行/最长 73 列；0002 正文 5 行/最长 70 列） |
| `scripts/msg-style-check.py --reply reply.txt` | **GREEN**（自有正文 9 行 / 引用 6 行）；`mail-style-audit.py` 无 `--thread` 时 M1/M6 SKIP（发送前带 reviewer 原信重跑） |
| `checkpatch.pl --no-tree --strict --no-signoff` | 0001 **0E/0W/0C**；0002 **0E/0W/0C** |
| `git apply --check`（`ca0eb21c27772`） | rc=0（两枚顺序应用；来自同基线 worktree） |
| `CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb`（criteria: 诊断增量） | RC=0；**base vs patched 诊断 diff 为空（新增 0）**；两轮共有既有诊断：`sm8750.dtsi` dsi 2 条 `avoid_unnecessary_addr_size`、`wl2868c` 缺 schema、`videocc` clocks 长度、`apss-wdt-sm8750` schema（均非本稿引入） |
| 上机 | **未做**（草稿；数值取自已在机验证的 board DT 与上游前作两份一致来源） |

## 5a. 投递状态（2026-12-16 14:00Z）

- **未发**：当日 04:23Z `m4-camss-v3-20261215` 已用满 `kernel.org` / `linux-arm-msm@vger.kernel.org` / `linux-kernel@vger.kernel.org` 的 series 额度（`send/rate.py` 判 **BLOCKED**，下个 UTC 日 `2026-12-17T00:00Z` 才放行）。
- **补丁系列**：`send-gate check --series patches/upstream/elden-dts-boot-draft-20261216 --base ca0eb21c2777 --date 2026-12-17` 已 **PREFLIGHT_OK**（receipt `reports/artifacts/send-gate/elden-dts-boot-draft-20261216-20261216T140006Z.txt`，<24h 有效到 2026-12-17T14:00Z）。**request/approve 仍被频门挡**（`send-approval` 无 --date），须 2026-12-17T00:00Z 后跑。
- **回信**：`out/mail-20261216/reply-konrad-elden-dts/` 已 `send-approval --approve --by user`（note = 用户 2026-12-16「可以发送」；指纹 `b65126…`）；**同样排到 2026-12-17T00:00Z 后与补丁同发**（避免回信引用尚未投出的 1/2）。
- **下一会话投递序**：等 UTC 日界 → `send-gate.sh check/request/approve/send --yes` 发 2 枚补丁 → 回读 Result 250 / lore → `~/.local/bin/send-mail-ustc.py out/mail-20261216/reply-konrad-elden-dts/reply.txt --send` → 回填 `SENT.md` 与 `versions/send-log.tsv`（rate.py --record 或 manual-reply）。

## 6. 纪律

- **零外发**：无 `SENT.md`、无 `SEND.sh`、无 `send-approval` 申请；`reply.txt` 的 `In-Reply-To` 是占位。
- 未改 `TASKS/`、`PATCHES/` 既有件或任何在飞系列目录；只新增本目录。
- 临时 worktree/构建物在 `/tmp/elden-boot-draft`、`/tmp/elden-draft-obj`（可删，不属仓库）。
