# T83 haptic 件的真实设备窗（2026-12-03）

对象 = `awinic/y700-gen4-haptic.bin`：厂家原件（5881 B / `6413c0c0…`）→ 自造波形
`reports/artifacts/t83-fwgen/haptic-gen-sine4.bin`（429 B / `7f81d4b16e5b5a0c…f74440`，4 条波形，
DT `awinic,ram-waveform-index=<4>` 选中第 4 条 = 1.0 峰值）。执行通道 = `scripts/fw-device-window.sh`
（`--apply`/`--verify`，先 `--plan haptic` 对齐）。**全绿，新件保留。**
唯一设备写入 = 该一个文件；备份目录 = `/root/fw-backup-20261203/`；未 reboot（rebind 生效）；未 commit。

## 1. 前置只读（步骤 1）——全过

```console
$ ssh elden-root 'uname -r; sha256sum /lib/firmware/awinic/y700-gen4-haptic.bin; \
    ls -l /sys/bus/i2c/drivers/aw86927-haptics/ | grep "6-00"; \
    dmesg | grep -iE "aw86927|haptic"; \
    for f in /sys/class/input/input*/name; do cat "$f"; done | grep -cx aw86927-haptics'
7.3.6-debug-vk189-suspend-ga6726a2def8f                      ← 仍在 7.3.6 基线
6413c0c0eed1edf406c7b5988ed60216a49745ef5d0248a9205027af6212cff3  …y700-gen4-haptic.bin  ← 与取证一致
6-005a -> …/a98000.i2c/i2c-6/6-005a                          ← 两路 bound
6-005b -> …/a98000.i2c/i2c-6/6-005b
[    2.265448] input: aw86927-haptics as …/6-005a/input/input3
[    3.818167] input: aw86927-haptics as …/6-005b/input/input4
2                                                            ← input ×2
```

## 2. 备份（步骤 2，由 `--apply haptic` 内联完成，两侧 sha 复核）

```console
$ scripts/fw-device-window.sh --apply haptic
[info] haptic：设备件 6413c0c0…cff3（5881 B）→ 候选 7f81d4b1…f74440（429 B）
[info] 备份：/lib/firmware/awinic/y700-gen4-haptic.bin → /root/fw-backup-20261203/awinic/y700-gen4-haptic.bin
get: …/before.y700-gen4-haptic.bin sha=6413c0c0… size=5881
put: /root/fw-backup-20261203/awinic/y700-gen4-haptic.bin sha=6413c0c0… size=5881
[ ok ] haptic：备份 OK（6413c0c0…）                        ← 设备侧备份 sha == 原件 sha
[info] 落位：…/haptic-gen-sine4.bin → /lib/firmware/awinic/y700-gen4-haptic.bin
put: /lib/firmware/awinic/y700-gen4-haptic.bin sha=7f81d4b1… size=429
[ ok ] haptic：写后回读 OK（两侧 == 7f81d4b1…f74440）
[ ok ] haptic：apply 完成（before=6413c0c0… after=7f81d4b1…）
```

写后两侧 sha（步骤 3 复核，收尾时再读一次）：

```console
$ ssh elden-root 'sha256sum /lib/firmware/awinic/y700-gen4-haptic.bin /root/fw-backup-20261203/awinic/y700-gen4-haptic.bin'
7f81d4b16e5b5a0c473b8c6abbd6fef6fb463f614b5b311796f81211a3f74440  /lib/firmware/awinic/y700-gen4-haptic.bin   ← == 候选
6413c0c0eed1edf406c7b5988ed60216a49745ef5d0248a9205027af6212cff3  /root/fw-backup-20261203/awinic/y700-gen4-haptic.bin ← == 原件
```

ledger（`/root/fw-backup-20261203/ledger.tsv`）：
`haptic	awinic/y700-gen4-haptic.bin	6413c0c0…	7f81d4b1…	20261201T125843Z	apply`

## 3. 生效 = rebind 两路（未 reboot）

```console
$ scripts/fw-device-window.sh --verify haptic
[ ok ] haptic：设备件 sha == 候选件（7f81d4b1…）
[info] rebind 两路控制器（6-005a / 6-005b）
[ ok ] haptic：本次 rebind 无 `Failed to init aw86927 sram`
[ ok ] haptic：两个 input 设备（aw86927-haptics ×2）都在
[ ok ] haptic：6-005a 已绑 aw86927-haptics
[ ok ] haptic：6-005b 已绑 aw86927-haptics
```

rebind 后新增 dmesg 原文（行 5512 起；两路 probe 干净，无 `-EILSEQ`/`-84`/`-22`）：

```console
$ ssh elden-root 'n=$(dmesg|wc -l); for a in 6-005a 6-005b; do echo $a > …/aw86927-haptics/unbind; echo $a > …/bind; done; sleep 2; dmesg | tail -n +$((n+1)); dmesg | grep -icE "EILSEQ|aw86927.*(sram|-84|-22)"'
[41680.088480] input: aw86927-haptics as …/6-005a/input/input319
[41680.252697] input: aw86927-haptics as …/6-005b/input/input320
0
```

（`ueventd: Cannot chown /dev/input/eventN …` 为 droidloom 容器 udev 噪声，两轮基线都有，非 haptic 错误。）

## 4. 判据逐条结果（步骤 5）

| # | 判据 | 结果 | 证据 |
|---|---|---|---|
| ① | dmesg 无 `-EILSEQ`/波形表校验错 | ✅ | rebind 后新增段无 `Failed to init aw86927 sram`（aw86927.c:1123，-84/-22 都不出现）；全文 `grep -icE "EILSEQ\|failed to init aw86927\|short circuit\|over voltage"` = **0** |
| ② | 驱动日志显示用了 index=4 | ✅（以「无失败 + 卡表通过」形态成立） | **该驱动成功路径不打印任何日志**（aw86927.c 只有失败 `dev_err`/`dev_err_probe`；index 只在 :408 写进 `WAVCFG1` 寄存器，无打印）。正向证据 = ① 3 条：DT 读到 `awinic,ram-waveform-index=<4>`（:1027-1033，值合法 1–127）+ :790-792 卡表检查 `waveform_index(4) ≤ (first-base-1)/4 = (0x811-0x800-1)/4 = 4` 通过（否则 probe 已 -EINVAL、input 不出现）+ 两路 input 出现。**驱动原文里不存在「用了 index=4」那一行，请勿在别处引用为本条的字面证据** |
| ③ | 触发一次振动无内核错误 | ✅ | 设备无 `fftest`，用 python 经 `/dev/input/event2`（6-005a）与 `event3`（6-005b）`EVIOCSFF` 上传 FF_RUMBLE（strong=0xffff）并 `EV_FF` play/stop，两路都 `uploaded effect id 0 / played and stopped`；dmesg 无任何新增错误/中断告警 |
| ④ | 手感（人） | ⏸ **本轮无法判，待用户目视/手感** | 自动化不覆盖；幅度未标定（预期内弱/发麻不算失败）。用户复核命令见 §6 |

**结论：①②③ 全绿 ⇒ PASS，新件保留。**（无 ⑤ 红项，未触发回滚。）

## 5. 阴性对照（步骤 6，不写设备）

真实写设备被硬约束禁止，按任务口径做「dry-run 级」证明，两层证据：

1. **驱动判据算术**（与 aw86927.c:787-800 逐条同式，主机侧复算两份文件）：

   ```console
   haptic-gen-sine4.bin: size=429 base=0x800 first=0x811 max_index=4  waveform_index=4 -> OK
   haptic-gen-sine.bin : size=111 base=0x800 first=0x805 max_index=1  waveform_index=4 -> EINVAL (aw86927.c:792)
   ```

   `haptic-gen-sine.bin`（1 条波形）在 `waveform_index(4) > (first-base-1)/4 = 1` 处必 `-EINVAL`
   ⇒ probe 打 `Failed to init aw86927 sram: -22`、input 个数 0 ⇒ 判据 ①② 必红。
2. **dry-run 通道**（`FW_ITEM_TABLE` 指向 sine 行 + `--apply haptic --dry-run`，只打印步骤、零写入）：
   通道本身会照常走到「落位 + rebind 判据」那两步（输出见本轮日志），即阴性件若真写入，红的正是 §4 ①② 的同一组判据。未执行真写。

## 6. 用户一键回滚（全绿保留，但随时可回）

```console
scripts/fw-device-window.sh --rollback haptic        # 复位为厂家原件并复核 sha == 6413c0c0…cff3
# 生效（rebind 两路，无需重启）：
ssh elden-root 'for a in 6-005a 6-005b; do echo $a > /sys/bus/i2c/drivers/aw86927-haptics/unbind; echo $a > /sys/bus/i2c/drivers/aw86927-haptics/bind; done'
# 用户复核手感（两路各一次 FF_RUMBLE，1.0 峰值那条）：
#   在机上没有 fftest，可用本轮同款 python（EVIOCSFF 0x40304580 + EV_FF play）或装 input-utils 后 fftest /dev/input/event2|event3
```

备份在 `/root/fw-backup-20261203/awinic/y700-gen4-haptic.bin`（5881 B，sha 已双端复核）；ledger 同目录。

## 7. 边界与残留

- 本轮唯一设备写入 = `/lib/firmware/awinic/y700-gen4-haptic.bin`；另写了备份目录与 ledger（预案内动作）。
  临时文件 `/tmp/t83-ff.py` 用后已删；未碰 BDF/ACF/nvmem/分区/内核/DT；未 reboot；未 commit。
- 未验证面：真实手感（④）与长时间播放稳定性（短 circuit/OVP 中断只在触发瞬间看过，无长考机）。
- 设备在线（收尾）：`21:00:21 up 11:36 … load average: 0.04, 0.04, 0.00`（U1，无重启）。
