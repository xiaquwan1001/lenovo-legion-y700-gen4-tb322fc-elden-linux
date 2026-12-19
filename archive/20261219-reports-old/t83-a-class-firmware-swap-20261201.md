# T83 · A 类「零成本减负 3 件」离线备件 + 可回滚脚本（2026-12-01，未上机）

> **范围**：只做 `archive/20261219-reports-old/firmware-blob-reimplementation-feasibility-20261201.md` §0/§1 里 A 类 7 件中的这 3 件——
> `qcom/vpu/vpu35_p4.mbn`、`qcom/sm8750/gen80000_zap.mbn`（上游同位件）、`skl_hda_dsp_generic-tplg.bin`（可移除件）。
> 另 4 件 A 类（`qdss_trace_config.bin`、两个 awinic、Lenovo tplg）需要「自造内容/自编」，不在本轮。
>
> **硬边界（本轮实际遵守）**：不 commit；**不写设备**（不装、不删、不改 `/lib/firmware`）；不改 `versions/firmware-manifest.tsv`（只给建议 diff，见 §6）；
> 唯一写入 = `scripts/firmware-swap-a-class.sh`（新）+ 本报告 + `reports/artifacts/t83/`（2 个上游件 2.4 MB + sha 清单 + README）；
> 设备侧只用 `ssh elden-root` 的 `sha256sum/stat/ls/dpkg -S/dpkg -V/cat/dmesg/lsmod`（零写）；未派二级代理。
>
> **证据等级**：`[实测]` = 本轮命令输出（贴在下文）；`[上游]` = 外网取回并核 HTTP/内容；`[文件]` = 引本仓文件:行；`[推断]` = 推理；`[未证]` = 明确缺证据。

---

## 0. 一页结论

| # | 设备件（`/lib/firmware/`） | verdict | 上游件 | 设备 size / sha | 上游 size / sha | 关键结论 |
|---|---|---|---|---|---|---|
| 1 | `qcom/vpu/vpu35_p4.mbn` | **replace** | `qcom/vpu/vpu35_p4_s7.mbn`（**同名由 WHENCE `Link:` 提供**，裸名 raw = 404） | 2392776 / `9f6352d5…e6c7` | 2409160 / `26c92bd0…e0fc` | 上游件是 **vfw-3.5:rel0040**，设备件是 **rel0030** ⇒ 上游更新一个 build；**但签链不同（§3.2）⇒ 换装必须上机验 PAS** |
| 2 | `qcom/sm8750/gen80000_zap.mbn` | **replace** | `qcom/sm8750/gen80000_zap.mbn`（同路径） | 12088 / `8cf41914…e04ae` | 12088 / `0e3ae03f…96cf` | 同尺寸、**phdr 三元组逐字节同构**、2187 B 差异；设备件 = **Lenovo/Elden attestation 链**签名，上游件 = **QC SecTools test key** ⇒ 同上，**必须上机验** |
| 3 | `skl_hda_dsp_generic-tplg.bin` | **remove-candidate** | 无（`plain/` = 404） | 67152 / `9db7ccea…3bab` | — | `dpkg -S` → **`alsa-topology-conf 1.2.5.1-3`**，`dpkg -V` 干净，`/lib` → `usr/lib` 同 inode；全树 `git grep` **零命中**，本机 `CONFIG_SND_HDA_INTEL is not set` 且 Intel ASoC 全未启用 ⇒ **本机永不请求** |

**本轮最重要的更正（与 feasibility 报告 §1 #18/#19 的「直接换、可分发」口径不一致）**：
两件的上游件确实存在且**可以自由再分发**（这条成立），但它们的**签名锚与设备现件不同**——
设备件尾部 hash/签名段里是 `Elden Root CA / Elden Attestation CA / LENOVO / BEIJING` 链，
上游件是 `#SECTOOLS SECP384R1 CURVE TEST ROOT / General Use Test Key (for testing only)` 链。
`[文件]` `drivers/firmware/qcom/qcom_pas.c:52-207` + `qcom_scm.c:599-654` 的逻辑是「把镜像交给 TZ 由 TZ 验签」，
**TZ 认哪条链是设备熔丝决定、宿主看不见** ⇒ 「换上游件」不是零风险动作，而是**必须上机验 TZ auth 的可回滚实验**。
所以本轮把它落成 `replace`（有候选、有备份、有回滚），**而不是**「直接换」。

---

## 1. 复现命令（一条不漏）

```
# ① 上游目录/文件（默认代理，逐条 timeout）
timeout -k 5 60 curl -sS 'https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/tree/qcom/vpu' | grep -oE 'vpu[0-9a-zA-Z_.-]+\.mbn' | sort -u
  → vpu20_p1.mbn … vpu33_p4_s7.mbn  vpu35_p4_s7.mbn  vpu36_p4_s7.mbn  vpu40_p1_s8.mbn …      # 有 vpu35_p4_s7.mbn，无 vpu35_p4.mbn
timeout -k 5 90 curl -sSfL -o vpu35_p4_s7.mbn  '…/plain/qcom/vpu/vpu35_p4_s7.mbn'     # rc=0 → 200
timeout -k 5 90 curl -sSfL -o gen80000_zap.mbn '…/plain/qcom/sm8750/gen80000_zap.mbn'  # rc=0 → 200
timeout -k 5 30 curl -sS -o /dev/null -w '%{http_code}\n' '…/plain/qcom/vpu/vpu35_p4.mbn'            # 404
timeout -k 5 30 curl -sS -o /dev/null -w '%{http_code}\n' '…/plain/skl_hda_dsp_generic-tplg.bin'     # 404
timeout -k 5 60 curl -sSfL -o WHENCE '…/plain/WHENCE'   # 200；映射就在下面 §2.1 两行

# ② 设备侧（只读）
ssh elden-root 'sha256sum /lib/firmware/qcom/vpu/vpu35_p4.mbn /lib/firmware/qcom/sm8750/gen80000_zap.mbn /lib/firmware/skl_hda_dsp_generic-tplg.bin'
ssh elden-root 'dpkg -S /usr/lib/firmware/skl_hda_dsp_generic-tplg.bin; dpkg -V alsa-topology-conf; ls -ld /lib'
cd build/replay-20261129/pristine-7.3.6 && git grep -n 'skl_hda_dsp_generic-tplg'   # 零命中

# ③ 脚本
scripts/firmware-swap-a-class.sh --check
scripts/firmware-swap-a-class.sh --selftest
```

---

## 2. 逐件证据

### 2.1 `qcom/vpu/vpu35_p4.mbn` ← 上游 `qcom/vpu/vpu35_p4_s7.mbn`（**同名靠 Link 别名**）

「上游有没有**同名**件」的答案不是「200」也不是「404」，而是 **有，但它是 WHENCE 里的符号链接**：

```
$ curl -sSfL …/plain/WHENCE → 200；相关行：
7187  Version: VIDEO.VPU.3.4-0054
7188  File: qcom/vpu/vpu35_p4_s7.mbn
7189  Link: qcom/vpu/vpu35_p4.mbn -> vpu35_p4_s7.mbn      ← 同名件 = 这个名字
```

所以映射是：**本机 `qcom/vpu/vpu35_p4.mbn` ⇒ 上游 `qcom/vpu/vpu35_p4_s7.mbn`**（`plain/qcom/vpu/vpu35_p4.mbn` 本身 404，因为它是链接不是 blob）。
`WHENCE` 的 `Version:` 行与文件内部版本串**不一致**（`[实测]`）：WHENCE 把它标成 `VIDEO.VPU.3.4-0054`，而文件内嵌 `QC_IMAGE_VERSION_STRING=vfw-3.5:rel0040-…`。
**以文件内嵌串为准**（WHENCE 的 Version 行是人工维护、常滞后/串行），并在报告里两个都留档。

ELF 结构对比（`[实测]`，python 解 phdr）：

| | size | `e_machine` | phnum | 尾部签名段（PT_NULL） | 最后一个 PT_LOAD 止点 |
|---|---|---|---|---|---|
| 设备 `vpu35_p4.mbn` | 2392776 | 94 = **Xtensa** | 22 | `PT_NULL off=2387968 size=4808` | 2386216 |
| 上游 `vpu35_p4_s7.mbn` | 2409160 | 94 = Xtensa | 22 | `PT_NULL off=2404352 size=4808` | 2403736 |

⇒ **同架构、同段布局、同 4808 B 签名段长度**（都带 hash/签名段 = 都是 signed 版，不是 `vpu35_4v_unsigned.mbn` 那种）。
差 16384 B 全在代码段（`rel0030 → rel0040`），不是格式差异。

### 2.2 `qcom/sm8750/gen80000_zap.mbn`（同路径、同尺寸、不同 build）

| | size | `e_machine` | phnum | phdr 三元组（type,off,filesz） |
|---|---|---|---|---|
| 设备件 | 12088 | 164 = **QDSP6** | 3 | `(PT_NULL,0,148) (PT_LOAD,4096,948) (PT_NULL,8192,3896)` |
| 上游件 | 12088 | 164 | 3 | **完全同上** |

`cmp -l` 差异 = 2187 B，散布在 `0x2054…0x2a7f`（第一处 8276 = 0x2054）⇒ **同一签名工具的两次 build**，不是两个不同东西。
两个文件的 hash 表段长度也一样 ⇒ 结构等价、内容不同 build。

### 2.3 签名链差异（本轮新增的、也是最要紧的发现）

把两个文件的「签名/cert 段」（zap：尾部 `PT_NULL @8192 size=3896`；vpu：尾部 `PT_NULL size=4808`）里可打印串拉出来（`[实测]`）：

```
设备 gen80000_zap.mbn  @0x225b: 'Elden Attestation CA'  'LENOVO'  'BEIJING'  有效 250307-450302
                               @0x2474: 'Lenovo Root CA' 'Lenovo Company' 'Elden Root CA'
上游 gen80000_zap.mbn  @0x224e: '#SECTOOLS SECP384R1 CURVE TEST ROOT'  'QUALCOMM'
                               @0x22bf: 'General Use Test Key 0 (for testing only)'
设备 vpu35_p4.mbn  tail @0x2475eb: 'Elden Attestation CA' / 'Lenovo Root CA' / 'Elden Root CA'
上游 vpu35_p4_s7.mbn tail @0x24b5de: '#SECTOOLS SECP384R1 CURVE TEST ROOT' / 'General Use Test Key 0 (for testing only)'
```

结论（`[实测]` 事实 + `[推断]` 后果）：
- 事实：**设备现件用 Lenovo/Elden attestation 链签**（不是 QC 测试 key），上游件用 **QC SecTools test key**（证书主体自述 "for testing only"）。
- 后果（`[推断]`，无 TZ 内部证据）：PAS/TZ 认证（`qcom_pas_init_image` / `qcom_pas_auth_and_reset` → `PAS_INIT_IMAGE`/`PAS_AUTH_AND_RESET`）
  只认设备熔丝里的受信根。零售机被 Lenovo 签过 ⇒ 上游 test-key 件大概率**过不了 auth**。
- 因此：**「可分发」成立（清版权/再分发没问题），「可直接换」不成立（要过 TZ）**。feasibility 报告 §1 #18/#19 的「直接换」应降级为「换装候选 + 上机判据」。
- 反过来说，这两件的**真正收益**是：`replaceability` 可以从 `vendor-only/unknown` 抬到上游（去掉不可分发问题）——**即使最后决定不换字节**。

### 2.4 `skl_hda_dsp_generic-tplg.bin` 的三条「可移除」判据

**判据 A（来源）**：`[实测]` 它在 Debian 包 `alsa-topology-conf 1.2.5.1-3` 里，不是我方手工注入的厂商件：

```
$ ssh elden-root 'ls -ld /lib'                        → lrwxrwxrwx /lib -> usr/lib
$ ssh elden-root 'dpkg -S /usr/lib/firmware/skl_hda_dsp_generic-tplg.bin'
alsa-topology-conf: /usr/lib/firmware/skl_hda_dsp_generic-tplg.bin
$ ssh elden-root 'dpkg -V alsa-topology-conf'         → 无输出（rc=0，包内容未被改）
$ ssh elden-root 'stat -c "%i %s %n" /lib/firmware/skl_hda_dsp_generic-tplg.bin /usr/lib/firmware/skl_hda_dsp_generic-tplg.bin'
17545 67152 /lib/firmware/skl_hda_dsp_generic-tplg.bin
17545 67152 /usr/lib/firmware/skl_hda_dsp_generic-tplg.bin     ← 同一 inode（/lib 是符号链接）
$ dpkg -L alsa-topology-conf  → 只有 5 个文件：这一个 .bin + 4 个 /usr/share/alsa/topology/*.conf
```

**判据 B（内核从不请求）**：三条独立证据都指向零命中：

1. `[实测]` 全树 `git grep 'skl_hda_dsp_generic-tplg'`（`build/replay-20261129/pristine-7.3.6`，HEAD `a6726a2de`）= **0 行**。
   注意：`sound/soc/intel/boards/skl_hda_dsp_generic.c:166` 里的 `skl_hda_dsp_generic` 是**平台驱动名**（`.name = "skl_hda_dsp_generic"`），
   **不是固件名** —— feasibility 报告 §1 #20 把它当成「请求者」是误读（`[实测]` 该文件里没有任何 `request_firmware`/`MODULE_FIRMWARE`）。
2. `[实测]` 这条 tplg 名在现代内核里根本没有人拼：Intel 侧现在只剩 AVS 用 `hda-%08x-tplg.bin`/`hda-8086-generic-tplg.bin`
   （`sound/soc/intel/avs/board_selection.c:603`、`pcm.c:1028-1039`），legacy SKL SST 路径在本树已无 `request_firmware`
   （`git grep 'tplg_name\|request_firmware' -- sound/soc/intel/skylake` = 0 行）；HDA ACPI match 只给 `sof_tplg_filename = "sof-hda-generic"`（`soc-acpi-intel-hda-match.c:16`）。
3. `[实测]` 设备 `zcat /proc/config.gz`：`# CONFIG_SND_HDA_INTEL is not set`，且 `grep -E 'CONFIG_SND_SOC_INTEL_(SKYLAKE|AVS|BROADWELL|SST)'` 零命中（这些符号在本核 config 里根本不存在）
   ⇒ **没有 Intel HDA 控制器/SST/AVS 驱动**，板上连请求方都不存在；`cat /proc/asound/cards` 只有 `Lenovo-Y700-Gen4`（q6apm 侧），与 Intel HDA 无关。
   （`ls /sys/module/snd_hda_intel` = 不存在，`[实测]`。）

**判据 C（上游无同位件）**：`[实测]` `plain/skl_hda_dsp_generic-tplg.bin` = **404**；`WHENCE` 里也没有该路径 ⇒ 它不是 linux-firmware 件。

⇒ verdict = **remove-candidate**；但**具体动作要分两层**（这一点与「删文件」直觉不同）：

- 账务层（零风险，本轮主张做的）：把它从「厂商/不可分发 blob」口径里**剔除**（它是 GPL/BSD 类发行版包内容，可自由分发，根本不是厂商 blob）。
- 文件层（可选、有副作用）：`/usr/lib/firmware/` 下这个 .bin 是 **dpkg 拥有**的文件，`mv`/`rm` 会让 `dpkg -V` 报缺、
  且 `apt upgrade alsa-topology-conf` 会**静默回填**（同 `PITFALLS #654` 那类坑）。要做持久移除必须 `dpkg-divert` + `apt-mark hold`；
  为了 67152 B 的磁盘去动包管理器，收益为负 ⇒ **建议不动文件**。
  脚本因此默认对该件 **SKIP + WARN**（`FW_ALLOW_DPKG_REMOVE=1` 才允许搬走），见 §4.2。

---

## 3. 下载件 sha256 与表格逐字一致（Verify ③）

```
$ cd reports/artifacts/t83 && sha256sum -c SHA256SUMS.txt
vpu35_p4_s7.mbn: OK
gen80000_zap.mbn: OK
```
两个值与脚本件表（`scripts/firmware-swap-a-class.sh` 的 `a_class_table()`）里登记的
`26c92bd0e62a131e487431cf63a1b50fee83d8f7094f04df4dfbc523881ce0fc` / `0e3ae03f7dd3170621e7b231802639535410bbc2a1c3ba0829c15ab4cf3996cf`
以及本报告 §0 表、`reports/artifacts/t83/README.md` 三处一致（`--check` 每次都会重算并比对，不一致即 `ERROR-candidate`）。

---

## 4. 脚本契约与实跑

### 4.1 契约

`scripts/firmware-swap-a-class.sh`（POSIX sh，`sh -n` 过，`shellcheck` 只剩 info 级）：

| 模式 | 语义 | 退出码 |
|---|---|---|
| `--check`（默认） | 只 `ssh` 读 `sha256sum/stat/dpkg -S`，逐件打 verdict：`same` / `replace` / `remove-candidate` / `absent` / `ERROR-candidate` | 0 全绿；1 有 ERROR/待决策；77 设备不可达 |
| `--apply`（不带 `--yes`） | **dry-run**：打印每件的 `before→after` 与动作（replace/quarantine），**不动设备** | 0 |
| `--apply --yes` | 真执行：`--check` 全绿才许 → `cp -a` 备份到 `/root/fw-backup-20261201/<rel>` + 备份 sha 复核 → push 到 `/tmp` + 上传件 sha 复核 → 同目录写 `.new` 后 `mv` 原子落位 → 落位后 sha 复核 → 写 `ledger.tsv`（rel/before/after/UTC/action）；任一步失败 = 先原子回滚本件，再按 done 清单回滚本轮已改件 | 0/1 |
| `--rollback` `[--yes]` | 读设备 `ledger.tsv`，**倒序**逐件用备份 `install`+`mv` 复原并复核 sha；dry-run 只打印 ledger | 0/1 |
| `--selftest` | mktemp 夹具（`FW_DEV_STUB=1` 时设备命令在本机跑）：三类 verdict 正例 + apply/rollback 往返 + 幂等 + **错误 sha 负例（必须 rc=1）** + 候选缺失负例 | 0/1 |

安全细节（都是本轮实测踩出来的）：
- `ssh` 必须 `</dev/null`：否则 ssh 吞掉 `while read` 的 stdin，件表第 2/3 行**静默漏读**（本轮第一版就中招，`--check` 只出一行）。
- 属主设置与原子性解耦：`install -m 644` + `chown root:root … || true` + `mv`；`install -o root` 在非 root 夹具里会直接失败（实测报 `changing ownership: Operation not permitted`）。
- 删除类 = **quarantine**（搬进备份目录，不 `unlink`），回滚 = 搬回；dpkg 拥有件默认 SKIP。

### 4.2 `--check` 实跑（设备在场，`[实测]`）

```
$ scripts/firmware-swap-a-class.sh --check
PATH(/lib/firmware)                VERDICT          dev_size  cand_size dev_sha / cand_sha
---------------------------------  ---------------  --------  --------  ----------------
qcom/vpu/vpu35_p4.mbn              replace          2392776   2409160   9f6352d526f39bc3f25b6d670ba9f4a18ebd9dea57e043683b70a301e22ee6c7 / 26c92bd0e62a131e487431cf63a1b50fee83d8f7094f04df4dfbc523881ce0fc
qcom/sm8750/gen80000_zap.mbn       replace          12088     12088     8cf4191428da972095df365f1d3b171f45bbed806d6c0f3310cfc4dee00e04ae / 0e3ae03f7dd3170621e7b231802639535410bbc2a1c3ba0829c15ab4cf3996cf
skl_hda_dsp_generic-tplg.bin       remove-candidate 67152     -         9db7ccea4edb16bebff53ea4c99d953ec862db951fb6f2ec90c3e81ee6083bab  [dpkg: alsa-topology-conf: /usr/lib/firmware/skl_hda_dsp_generic-tplg.bin]
RC=0
```

`--apply`（dry-run，本轮**只演示，不真执行**）：

```
$ scripts/firmware-swap-a-class.sh --apply
[info] 计划（备份目录 /root/fw-backup-20261201；动作前 cp -a 备份 + sha 两侧复核）：
  qcom/vpu/vpu35_p4.mbn              replace     before=9f6352d5…e6c7 after=26c92bd0…e0fc
  qcom/sm8750/gen80000_zap.mbn       replace     before=8cf41914…e04ae after=0e3ae03f…96cf
  skl_hda_dsp_generic-tplg.bin       quarantine  before=9db7ccea…3bab after=-
[info] dry-run：未动设备。真执行加 --yes（设备窗执行；判据见报告 §4）。
RC=0
```

`--rollback` 现态 = `无 ledger`（rc=1），符合预期：本轮没 apply 过，设备侧不存在 `/root/fw-backup-20261201/`。

### 4.3 `--selftest` 实跑（`[实测]`，含负例）

```
$ scripts/firmware-swap-a-class.sh --selftest
…（正例 1：三类 verdict 全中；正例 2：apply 备份/落位/ledger/quarantine 全绿；
   正例 3：二次 check 全 same、plan 为空（幂等）；正例 4：rollback 复原且 quarantine 件搬回）
--- 负例 1：候选件 sha 与登记值不符（模拟下载被篡改）必须 rc=1
[ ok ] selftest: 错 sha ⇒ rc=1
[ ok ] selftest: 报 ERROR-candidate
[ ok ] selftest: 错 sha 时 --apply 拒绝（rc=1）
--- 负例 2：候选件缺失必须 rc=1
[ ok ] selftest: 候选缺失 ⇒ rc=1
[ ok ] SELFTEST PASS
RC=0
```

---

## 5. 真上机时的「四步判据」（设备窗执行时逐条核）

前置：`--apply --yes` 后**不 reboot 就不生效**（三个件都在 probe 时一次性读取），所以判据分「换装前基线」与「reboot 后」。

### 步 1 · 换装前把基线拍照（`--apply --yes` 之前，`[实测]` 现态）

```
dmesg | grep -E 'fw_version|QCA setup|zap|adreno_request_fw' | tail   > /tmp/t83-before.txt
sha256sum /lib/firmware/qcom/vpu/vpu35_p4.mbn /lib/firmware/qcom/sm8750/gen80000_zap.mbn >> /tmp/t83-before.txt
```
本轮实测的**绿基线**（reboot 后必须一模一样或更强）：

| 面 | 现态绿基线（`[实测]` 2026-12-01） |
|---|---|
| WiFi | `ath12k_wifi7_pci 0000:01:00.0: fw_version 0x100effff … QC_IMAGE_VERSION_STRING=WLAN.GNG.1.0-03869-…`；`ip -br link` 有 `wlan0 UP` |
| BT | `Bluetooth: hci0: QCA FW build version: BTFW.BRAHMA.2.0.0-00306-PATCHZ-1_DEF` + `QCA setup on UART is completed`；`hciconfig hci0` 有 BD Address |
| 声卡 | `/proc/asound/cards` = `0 [LenovoY700Gen4 ]: sm8750 - Lenovo-Y700-Gen4`；`aplay -l` = **2** 个 card 行 |
| 触屏/输入 | `novatek-nvt36xxx-spi … firmware SRAM transfer complete / boot-ready asserted / firmware version 1a.01`；`/dev/input/event0..4` 齐 |
| GPU | `adreno_request_fw: loaded qcom/gen80000_{sqe.fw,gmu.bin,aqe.fw} from new location`；`bound 3d00000.gpu (ops a3xx_ops)`；`/sys/class/drm/card0` + `renderD128` 存在 |
| 视频解码 | `qcom_iris` 已绑 `aa00000.video-codec`，V4L2 节点 = `/dev/video17 qcom-iris-decoder`、`/dev/video18 qcom-iris-encoder`；**本轮 dmesg 里 `zap` 命中数 = 0**（GPU 走的是 GMU 路径，zap 段没打印，不能当判据） |

### 步 2 · 换装后 reboot，四条「必须保持绿」（任一红 ⇒ 立刻 `--rollback --yes` + 再 reboot）

1. **GPU（zap 这件唯一真正的判定面）**：`dmesg | grep -iE 'zap|adreno'` 里**不出现** `failed to load zap shader` / `-EINVAL` / `PAS` 相关错误；
   `ls /sys/class/drm/renderD128` 存在；`cat /sys/class/drm/card0/device/gpu_busy_percent` 或跑一次 `glmark2-es2`/`kmscube` 有画面。
   **TZ 拒绝的典型症状**：`msm_dpu …: [drm:adreno_load_gpu] *ERROR* failed to load zap shader: -22`（此时 GPU 完全不可用，但系统仍能起）⇒ 属「可回滚、不致命」。
2. **视频解码（vpu 这件唯一真正的判定面）**：`dmesg | grep -i iris` 无 `failed to load firmware`/`auth` 错误；
   `gst-launch-1.0 filesrc location=<h264> ! h264parse ! v4l2h264dec ! fakesink`（或 `v4l2-ctl -d /dev/video17 --list-formats-out`）能出帧。
   **TZ 拒绝的典型症状**：`qcom-iris aa00000.video-codec: failed to authenticate …` + 节点消失/打不开。
3. **四条与这两件无关、但必须当回归护栏的面**：WiFi 那行 `fw_version` 与 wlan0 UP；`QCA setup on UART is completed` + hciconfig 有 MAC；
   `/proc/asound/cards` 仍是 `LenovoY700Gen4` + `aplay -l` 仍 2 行；`novatek-nvt36xxx-spi … boot-ready asserted` + `/dev/input/event*`。
4. **账务面**：`scripts/firmware-swap-a-class.sh --check` 此时两件 replace 应转 `same`，`remove-candidate` 件因 dpkg 守卫仍是 `remove-candidate`（属预期）；
   `scripts/firmware-audit.sh --check` 会因两件 sha 变化**报 FAIL**（台账未改）⇒ 这是**预期**，上机通过后再按 §6 改台账，二者必须同轮完成。

### 步 3 · 记录与判定

- 通过：把 `/tmp/t83-*.txt` + 对应 dmesg 段落到 `reports/artifacts/t83/` 或设备窗日志，然后按 §6 改台账 + 提交。
- 不通过（TZ 拒绝 / 功能面红）：`--rollback --yes` → reboot → 复核步 1 基线 → 结论写成「上游件签名锚不被本机 TZ 接受」，**保留 vendor 件**，
  并把 `replaceability` 只抬到「可分发（上游有件）」而不做字节替换。

### 步 4 · 回滚判据（什么时候必须回滚，不留"再观察"）

TZ auth 类失败是**静默降级**（GPU/VPU 不可用但系统正常起），所以判据必须是**功能性**而非"没 panic"：

- 步 2 第 1 或第 2 条任一为红 ⇒ 立即回滚（不要等"下次开机看看"）。
- 回滚后必须复核 `sha256sum` == 步 1 记录的 before sha（脚本 `--rollback` 自动做），并再 reboot 确认功能面回到步 1 基线。

---

## 6. `versions/firmware-manifest.tsv` 建议 diff（**本轮未改**，待裁决）

```diff
-qcom/sm8750/gen80000_zap.mbn	8cf4191428da972095df365f1d3b171f45bbed806d6c0f3310cfc4dee00e04ae	12088	android-vendor:vendor_a:/vendor/firmware/qcom/sm8750/gen80000_zap.mbn	2026-09-28	unknown	对齐报告未判定 zap.mbn 上游有无，待人工确认
+qcom/sm8750/gen80000_zap.mbn	8cf4191428da972095df365f1d3b171f45bbed806d6c0f3310cfc4dee00e04ae	12088	android-vendor:vendor_a:/vendor/firmware/qcom/sm8750/gen80000_zap.mbn	2026-09-28	upstream	上游同路径件存在(12088B, sha 0e3ae03f…96cf, QC SecTools test-key 签)；本机件为 Lenovo/Elden attestation 链签 ⇒ 可分发，换装需过 TZ 实测(T83)

-qcom/vpu/vpu35_p4.mbn	9f6352d526f39bc3f25b6d670ba9f4a18ebd9dea57e043683b70a301e22ee6c7	2392776	android-vendor:vendor_a:/vendor/firmware/qcom/vpu/vpu35_p4.mbn	2026-11-27	vendor-only	上游只有 vpu35_p4_s7.mbn，裸名件 404；与 _s7 是否等同待 sha 比对（Q36 链按在机件验证）
+qcom/vpu/vpu35_p4.mbn	9f6352d526f39bc3f25b6d670ba9f4a18ebd9dea57e043683b70a301e22ee6c7	2392776	android-vendor:vendor_a:/vendor/firmware/qcom/vpu/vpu35_p4.mbn	2026-11-27	upstream	上游同名件 = WHENCE Link vpu35_p4.mbn -> vpu35_p4_s7.mbn(2409160B, sha 26c92bd0…e0fc, vfw-3.5 rel0040)；本机 rel0030，签链不同 ⇒ 换装需上机验 TZ(T83)

-skl_hda_dsp_generic-tplg.bin	9db7ccea4edb16bebff53ea4c99d953ec862db951fb6f2ec90c3e81ee6083bab	67152	unknown	2024-05-31	unknown	对齐报告未判定上游有无，待人工确认
+skl_hda_dsp_generic-tplg.bin	9db7ccea4edb16bebff53ea4c99d953ec862db951fb6f2ec90c3e81ee6083bab	67152	alsa-topology-conf:1.2.5.1-3:/usr/lib/firmware/skl_hda_dsp_generic-tplg.bin	2024-05-31	distro-package	Debian alsa-topology-conf 包文件(dpkg -S 命中/dpkg -V 干净)，上游 linux-firmware 无此路径(404)；本机内核零请求 ⇒ 非厂商 blob，可从不可分发账剔除(T83)
```

**需要裁决的一点**：第 3 行的 `replaceability` 用了新枚举值 `distro-package`。现有枚举只有 `upstream|vendor-only|unknown`
（`scripts/firmware-audit.sh` 只做 `sort | uniq -c` 统计、不校验枚举，所以技术上不会炸，但会改变计数口径）。
替代方案（不改枚举）：`replaceability` 保持 `unknown`，只把 `source` 改成 `alsa-topology-conf:1.2.5.1-3:…` 并在 note 写清「发行版包、非固件、本机零请求」。
两条我都能落，选哪条属台账口径决策，**等裁决后再改**。

---

## 7. 残留风险 / 未证

1. **TZ 是否接受上游 test-key 件**：`[未证]`，且**宿主侧无法预判**（熔丝在设备侧）。这是本轮最大风险，也是 §5 四步判据存在的理由。
2. **第二来源未证**：GitHub `kernel-firmware/linux-firmware` 的 `raw.githubusercontent.com/.../{main,master}/…` 对这两个路径都 404，
   所以上游 sha 只有 `git.kernel.org` 单来源。若日后要提上游 PR/引用，需要补一次 `git clone --filter=blob:none` 取 blobs 复核（本轮按「≤10 MB、不克隆」约束没做）。
3. **vpu 版本落差 1 个 build（rel0030→rel0040）**：上游更新，但本设备 iris 是否依赖 rel0030 的某个私有行为 = 不知道；只有 §5 步 2 第 2 条能判。
4. **iris 的判据面比 GPU 弱**：本机 iris 已 bind 且节点在（`/dev/video17/18`），但**没有现成解码用例脚本**，上机窗要先准备一个 H.264 样本 + `v4l2-ctl`/`gst` 命令，否则窗口会空转。
5. **`skl_hda` 的 action 语义**：脚本默认 SKIP（dpkg 守卫）。也就是说「可移除」在文件层**本轮不落地、且我建议永不落地**；如果台账想表达"已清理"，只能表达为账务剔除（§6 第 3 行）。
6. **台账 diff 未应用**（按硬约束）：在应用之前，`scripts/firmware-audit.sh --check` 与设备实际 sha 的关系不变；一旦设备窗真换了字节，两者会同轮变红，必须同步改。

---

## 8. 本轮改动清单

| 文件 | 性质 |
|---|---|
| `scripts/firmware-swap-a-class.sh`（新，可执行） | 三件换装的 check/apply(dry-run)/rollback/selftest |
| `archive/20261219-reports-old/t83-a-class-firmware-swap-20261201.md`（新） | 本报告 |
| `reports/artifacts/t83/{vpu35_p4_s7.mbn,gen80000_zap.mbn}`（新，2.4 MB，`.gitignore` 不入库） | 上游候选件 |
| `reports/artifacts/t83/{SHA256SUMS.txt,README.md}`（新，入库） | sha 清单 + 来源/映射 |
| `versions/firmware-manifest.tsv` | **未改**（建议 diff 见 §6） |
| 设备 `/lib/firmware/**` | **未改**（只用只读命令） |
