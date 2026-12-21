# 内核私有改动收束（r80 lane A，2026-12-11）

> 派单 = `.pi/plans/2026-12-11-第八十轮/PLAN.md` lane A。设备本轮不可用 ⇒ 零 ssh/adb/fastboot，
> 所有需设备才能判的项显式标「未上机」。S1/S2 不重做（`reports/lts-74-s2-20261210.md`、`reports/s2-74-device-20261211.md`）。
> 现役树 = `~/elden-cache/wt/lts-74`（7.4-base + 本地增量）；台账机检默认树 = `build/replay-20261129/pristine-7.3.6`。
> 上游现态全部现查（torvalds master / linux-next plain blob、patchwork API；`curl -x 127.0.0.1:7890` + `timeout -k 5 30`；取数日 2026-12-11）。

## 0 一页结论（数字先行）

- **C5 覆盖红已修**：`--check` rc **1 → 0**（§2 17→18 行，M 覆盖缺 1→0）；唯一红件 `drivers/usb/typec/mux.c` 定性为
  **等抬基线**（等价上游 `03f220903fa4`，7.4 已带）——不投递、不删行，抬 ≥7.4 自然消失（§1）。
- **候选取证 TSV = 21 行 × 8 列**（`out/kernel-converge-r80/upstream-candidates.tsv`）：
  判定分布 = **可上游化 7**（其中 2 件本轮备料、1 件撞在途不投、1 件走 M4-b 台账、3 件低优先不占名额）、
  **无上游路径 9**、**需上机取证 4**（本轮一律未上机）。
- **上游备料 1 件（L0 补做）**：`patches/upstream/r80-q6apm-check-20261211/`（`ASoC: qcom: qdsp6: q6apm: check the
  return value of commands`，15+/4−）。**子代理两次（连接错误 / 502 断流）中断在 A3，本节原始版本声称的
  「2 件 series + 门读数」当时并未落盘（目录不存在），已按事实改写**；现仅 q6apm 一件真实存在，读数 = 该目录 `GATES.md`：
  `git apply --check` rc=0、checkpatch `--strict` **0E/0W/0C**、msg-style **GREEN**、patch-claim-check **rc=0**、
  单文件 kbuild **rc=0**（`slots run elden:r80-q6apm --mb 6000`，98 112 B `.o`）。**不出 SENT.md，零外发。**
- **DSC 行宽那件未出**：只做了判定（TSV 行「可上游化」）与改法描述，补丁/门读数**不存在**（不冒充）。
- **两处台账定性更正（重要，防下轮误判）**：
  ① `send_cmd_sync 返回值检查` ≠ `audioreach_send_cmd_sync()` 函数体（上游 7.3.6 起就有 `if (rc < 0) goto err;`），
  真差在 **q6apm.c 调用点弃返回值**（§2.1）；
  ② `backlight aw99706` 的 HWEN 先于 chip-id 修法**上游已有在途系列**（[v2,3/6]，2026-12-05，patchwork 现查）⇒ 不投。
- **零设备写 / 零外发**：`versions/send-log.tsv`、`out/mail-*` 无新增；无任何设备命令。

## 1 A1：C5 覆盖红（mux.c）

- 红件定位：`drivers/usb/typec/mux.c` 在默认机检树（pristine-7.3.6）是 M 档（`3a3f694f2` payload 里 1 行：
  `fwnode_typec_switch_get()` 的 `sw_devs[TYPEC_MUX_MAX_DEVS]` 加 `= {}` 零初始化）。
- 上游定性（现查）：上游 master `03f220903fa4` "usb: typec: mux: initialize orientation switch array"（Haobo Cheng，
  2026-11-20 合入，fixes `a53b4f9c51a9`）与本地 1 行**等价**（lore `20260804083434.20885-1-i@4t.pw`）；
  lts-74 树 `git diff v7.4-base..HEAD -- drivers/usb/typec/mux.c` = **空**（7.4-base 已带；S2 冲突裁决「仅 `{ }` vs `{}`，取上游」，
  `reports/lts-74-s2-20261210.md` §3）⇒ class = **等抬基线**。
- 台账动作：§2 补 1 行（path/symbol/class/note/owner/recheck，6 列同口径），**零删行**。

`--check` 前后原始读数：

```sh
$ python3 scripts/kernel-local-ledger.py --check
# 前：
[ledger] §1=26 §2=17 §2b=33 树内新增(A)=26 改动(M)=135 A覆盖缺=0 过期=0 M:覆盖缺=1
  FAIL C5 M 档文件没被 §2 path 或 §2b glob 覆盖: drivers/usb/typec/mux.c
== 1 项 FAIL ==            # RC_BEFORE=1
# 后：
[ledger] §1=26 §2=18 §2b=33 树内新增(A)=26 改动(M)=135 A覆盖缺=0 过期=0 M:覆盖缺=0
== PASS ==                 # RC_AFTER=0
```

## 2 A2：逐件判定（全表 = `out/kernel-converge-r80/upstream-candidates.tsv`，21 行）

### 2.1 两处更正（本轮现查推翻/收紧了台账旧定性）

1. **`audioreach.c send_cmd_sync 返回值检查`（§2 待上游化）**：`audioreach_send_cmd_sync()` 函数体的
   `if (rc < 0) goto err;` **上游 7.3.6 起就有**（pristine v7.3.6-base blob 与 master blob 同证）。真分叉在
   **q6apm.c 调用点**：上游 master `q6apm_get_audioreach_graph()`（:92）与 `q6apm_get_apm_state()` 都**弃返回值**，
   且 `q6apm_is_adsp_ready()` 会把 `-errno` 隐式转成 `true`。我们已修 → 本轮备料件 1（§3）。
   台账该行 class（待上游化）不变，note 的语义以本报告为准。
2. **`aw99706` HWEN 先于 chip-id（§2b 永久本地桶）**：master 仍是「先读 id 后取 HWEN（OUT_LOW）」，
   但 patchwork dri-devel **2026-12-05 已有在途 [v2,3/6] "backlight: aw99706: Enable the chip before reading its ID"**
   （6 枚系列，含 per-chip data / AW99703 / led-max-microamp）⇒ 同修法已有人在投，**不投**，退役条件 = 系列合入 + 抬基线。

### 2.2 判定分布与代表行

> 每行的**三问门**判定（①走主线子系统框架 ②复用/扩展同类芯片驱动 ③硬件事实进 DT、策略才进 C）在 TSV 的第 3 列，逐件已填；
> 下表只列分布与代表件，不复述三列原文。

| 判定 | 件数 | 件 |
|---|---|---|
| 可上游化（本轮备料） | 2 | q6apm 返回值检查、dpu_encoder_phys_vid 行宽推导 |
| 可上游化（撞在途/走既有台账/低优先，本轮不投） | 5 | aw99706（在途 v2）、ath12k PEACH（M4-b）、arm64 BUILTIN_DTB、usb roles 锁内检查、ucsi（**实为需上机**，见表注） |
| 无上游路径 | 9 | PSCI vendor-reset（撞在途 v23 不自投）、ptn3222、leds-qcom-flash NTC、ath12k MHI 3000、hci_qca/btqca（M3-6 已裁）、arm-smmu（H2）、msm_iommu（H2）、xhci 改名、板 DTS gpu 覆盖（Mesa 耦合）、ntsync selftest |
| 需上机取证 | 4 | gdsc HW_CTRL_SKIP、clk.c 孤儿 reparent、qmp-pcie suspend_noirq、ucsi role-switch 错误路径（**未上机**，本轮设备不可用） |

（表注：ucsi 在 TSV 里记「需上机取证」；上表把它从可上游化一行移出，分布以 TSV 为准。）

### 2.3 撞在途件清单（本轮现查命中 2 件）

| 本地件 | 在途对象 | 证据 |
|---|---|---|
| PSCI SYSTEM_RESET2 vendor-reset | Shivendra Pratap [PATCH v23 00/13] Implement PSCI reboot mode（linux-pm 2026-07-23；含 psci-reboot-mode + qcom DT `mode-bootloader=<0x80010001 0x2>` / `mode-edl=<0x80000000 0x1>`，与本板硬编码同源）；linux-next 尚无 psci-reboot-mode.c（plain 404 现查） | ratatoskr.run/linux-pm/2026/07/17258738/t |
| aw99706 HWEN | [v2,3/6] backlight: aw99706: Enable the chip before reading its ID（2026-12-05，dri-devel） | patchwork pw3-dri-devel-aw99706.json |

## 3 A3：上游备料（**实际只成 1 件**，零外发、无 SENT.md）

> 本节原稿（子代理写的）声称两件且附门读数 —— **与落盘不符**：两个目录当时都不存在。L0 复核时只重建了 q6apm 一件；
> dpu 那件**未出**（下面第 2 条只作判定与改法留档，不当作产物）。

1. **`r80-q6apm-check-20261211`（已落盘，L0 补做）**：`ASoC: qcom: qdsp6: q6apm: check the return value of commands`
   —— `q6apm_get_audioreach_graph()` 失败时清 idr/graph 并返回 `ERR_PTR`；`q6apm_get_apm_state()` 透传错误；
   `q6apm_is_adsp_ready()` 改 `> 0`（防 `-errno` 当 ready）。基线 = `v7.4-base`（`a2a317968`）；已剔除本地树的板级
   `audioreach_set_apm_src_port()` 与排版改动。门读数 = 同目录 `GATES.md`（apply/checkpatch/msg-style/claim-check/kbuild 全绿）。
2. **`r80-dpu-vid-dsc-width-20261211`（未出件，仅留判定）**：改动意图 = `drm/msm/dpu: derive the DSC-compressed width
   from dce_bytes_per_line`，只取行宽 hunk；本地同文件的「非 master disable 路径」属 M3 bonded 面在飞，不投。
   **未写补丁、未跑门、无目录**；下一轮若要投需重新出件（且属于显示面，建议配一次上机/或至少 lts-74 编译证据）。

## 4 未上机项清单（本轮设备不可用，全部「未上机」）

- gdsc HW_CTRL_SKIP（dispcc 两处 flag）的失败面复现；
- clk.c 孤儿 reparent 的 reproducer；
- qmp-pcie suspend_noirq awake path 的掉链场景；
- ucsi role-switch 缺失时 probe 泄漏面；
- q6apm 备料的**功能验证**（只做了编译 + 静态门；板上音频行为未验）；dpu 行宽件未出，无验证面。
- ath12k rescan 饥饿修复（r68）现状复核（历史设备证据 = `reports/ath12k-rescan-r68-20261209.md`）。

## 5 下一步（1–3 条，可执行）

1. q6apm 备料走 §7 口径：`send-preflight` → `send-approval --request`（呈用户），批准后才发；本轮**不发**。
   dpu 行宽件若要投，下一轮重新出件（当前无产物）。
2. 盯两个在途件：linux-next 出现 `psci-reboot-mode.c`（PSCI vendor-reset 退役触发）；patchwork 上 aw99706 v2 系列状态。
3. 下一轮上机轮排 4 项取证（§4 前四行），取证后再改判 TSV 对应行的「判定」列。
