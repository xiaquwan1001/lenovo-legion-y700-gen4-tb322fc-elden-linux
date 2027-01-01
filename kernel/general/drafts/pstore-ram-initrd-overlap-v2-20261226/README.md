# pstore/ram: skip zones overlapping initrd — v2（struct range）

**2027-01-01：已在 [v2 原线程](https://lore.kernel.org/linux-fsdevel/179879612053.2089272.13075932643942864559@mail.ustc.edu.cn/) 请求不要合入。** 只跳过相交的 zone 不能覆盖整块 no-map 预留失败的情况。[投递和归档](SENT.md)。

状态（2026-12-31 核账）：**已发送**。`mail-schedule.timer` 于 **2026-12-30T01:07:02Z** 投出 3 封，SMTP 回执均 `Result: 250`，Message-ID `<20261230010704.522760-1-xiaqinghuan@mail.ustc.edu.cn>`；实发账已回填 `kernel/upstream/versions/send-log.tsv`，原始日志 `device/reports/artifacts/send-gate/logs/pstore-ram-initrd-overlap-v2-20261226-sent-20261230T010704Z.txt`。12-27 批准指纹与 `SEND.conf` 未变。独立基线预检和模拟投递见[排期记录](../../../upstream/reports/mail-schedule-recovery-20261229.md)。下方 12-27 机械读数是批准前的历史快照。

## 交付物

| 文件 | 说明 |
|---|---|
| `0000-cover-letter.patch` | `[PATCH v2 0/2]` cover，含 v2 变更、v1/review 链接（t.mbox.gz 均 200）；2026-12-27 修复：补回 From/Date/Subject、shortlog/diffstat/SoB/base-commit、`---` 后 AI 披露/Changes/Links |
| `0001-init-initrd-add-initrd_phys_range.patch` | `[PATCH v2 1/2]` `struct range` 接口（闭区间 end） |
| `0002-pstore-ram-skip-zones-overlapping-the-initrd.patch` | `[PATCH v2 2/2]` 用 `range_overlaps()`；注释一行 |
| `SEND.conf` / `SEND.sh` | send-gate 规格（To Kees/Tony/Guilherme；Cc VFS + fsdevel + arm-msm + lkml；`PATCH_VERSION=2`） |
| `BASELINE.tsv` | pre-image blob 基线（`torvalds@master` `8e6c3adc3a61`） |
| `SHA256SUMS` | 投出件 + SEND.conf 摘要 |
| `reply-to-guilherme.draft.txt` | 未见发送记录；不在投出件内，不建议单发 |
| `logs/` | checkpatch / 构建 / boot 打包 / preflight / msg-style / clean-check |
| 真机证据 | `device/reports/artifacts/pstore-guard-v2-20261226/` |

## 机械门读数

- `msg-style-check.py <dir>`（2026-12-27 修复后重跑）：**VERDICT: GREEN**（cover 3 段/26 行；0001 2 段/9 行；0002 3 段/17 行）→ `logs/22-msg-style.log`
- `checkpatch --strict --no-tree`：**0 ERROR**；1 CHECK（头文件 `extern`）+ 1 WARNING（既有行 `LINUX_VERSION_CODE`）→ `logs/00-checkpatch.log`
- `git mailinfo` 3/3 OK；commit message 纯 ASCII；两枚补丁各 1 个 SoB
- `send/preflight.sh --series $PWD/$D --tree /tmp/linux-master-check --base 8e6c3adc3a61... --no-rcpt`：**PREFLIGHT_OK**，G1 累积 apply/am、G2 claim、G3、G5、G6、G10 全绿；G9 仅 warn（回退叙述项）、G11 warn（无维护者树映射）→ `logs/20-preflight.log`
- `send-gate.sh check --series $D --tree /tmp/linux-master-check --base 8e6c3adc3a61...`：preflight 全绿，但 **send-rate 频率门拒**：
  - `family:pstore-ram-initrd-overlap` 上一封 = 2026-12-25T05:11:31Z（ping-08 末封 ping）⇒ 同族两版间隔 ≥2 天 ⇒ 最早可发 **2026-12-27T05:11:31Z**（UTC）
  - 其他键（igalia/intel/kernel.org/suse.cz/zeniv/fsdevel/arm-msm/lkml）均 clear；fsdevel 窗口 1/2
  - 出口：等窗口滑过，或用户批准 `--override-reason`（需在 check/request/approve 同一条理由串下去）
  - 原始输出：`logs/21-send-gate-check.log`
- G9 clean-check：**WARN**（0 red；剩 `narr-rollback` 三项缺项；cover 已提供系列级 test-env/test-results）→ `logs/23-clean-check.log`

## 真机/QEMU 验证（2026-12-26）

- **QEMU full-chain**：PASS 4/4
- **QEMU ramoops/initrd（v2 守卫版）**：PASS — `ignoring console zone=2`、`Run /init=2`、`unpack failed=0`、`panic/oops=0`（`device/reports/artifacts/qemu-pstore-ab-v2-20261226/`）
- **真机（SM8750 / HA2EXB0E）**：active slot 必须为 Linux `_b`（stock Android `_a` 的 `dtbo_a` 会把 overlay 合并进 fastboot boot 的 DT，卡 Lenovo logo 回 fastboot）
  - `fastboot boot boot-elden-pstore-guard-v2-20261226.img`（sha256 `f8d711…`）→ 92 s SSH up；boot_id `bdfbc0a7-98ab-4169-8907-4b642f7f5f42`
  - initrd `0xb4264000-0xb7ffe5e1`；测试 DT `ramoops@b3000000`（`0xb3000000-0xb7ffffff`，record 1M / console 32M / pmsg 16M）
  - dmesg：`ignoring dmesg zone` / `ignoring console zone` / `ignoring pmsg zone` 三条 + `every zone overlaps the initrd; ramoops disabled for this boot`；`Unpacking initramfs...` 后进用户态；`/sys/fs/pstore` 空
  - 证据：`device/reports/artifacts/pstore-guard-v2-20261226/arm-pstore-guard-v2.remote.txt`
  - 测试前 GPT 备份：`device/backup/HA2EXB0E-16+512/edl-20261226-v2-pre/`；切槽 `a -> b` 后测试，测试完已回生产 Linux `_b`（`qbootctl -a` = `_b`，无 `-dirty` 生产核 boot_id `ab11fe54-…`）

## 给 Guilherme 的答复（2026-12-29 核账）

[完整线程](https://lore.kernel.org/all/20261116040049.434247-1-xiaqinghuan@mail.ustc.edu.cn/T/)共 7 封。12-25 [最后一次催询](https://lore.kernel.org/all/179817548819.2753143.2141894663996874486@mail.ustc.edu.cn/)早于他的两封审稿，线程没有其后我方的回信。Sent Items 近 7 天按 pstore/initrd 检索也只命中这次催询。

- [1/2 评审](https://lore.kernel.org/all/3e4fd991-3342-a389-9d09-62b456f614a9@igalia.com/)建议 `struct range`；[v2 1/2](0001-init-initrd-add-initrd_phys_range.patch)改为输出闭区间，保留 bool 表示 initrd 是否仍有效。
- [2/2 评审](https://lore.kernel.org/all/26a1f761-3885-214d-9e9f-0feaadaf659f@igalia.com/)建议简化注释并用 `range_overlaps()`；[v2 2/2](0002-pstore-ram-skip-zones-overlapping-the-initrd.patch)已采用。
- [cover](0000-cover-letter.patch)点名并逐条说明两处变化，[收件设置](SEND.conf)直接 To Guilherme。另稿写着 “I've sent v2”，当前并不成立，也没有独立问题要追问，故不单发。定时器当天重跑门禁；实发后再核对 SMTP 回执、[实发账](../../../upstream/versions/send-log.tsv)和 lore。
