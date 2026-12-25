# 平板现有 Linux 系统被安卓恢复会话破坏：证据汇总（2026-12-18）

> 用途：转交门禁侧（`~/cross-project-gate` 会话）作为 **E 执行门** 的真实事故样本。
> 范围：仅只读取证；本报告编写期间对设备只做了 `fastboot getvar`（读），未做任何写操作。
> 载体：U2 `HA2EXB0E`（TB322FC / elden）。

## 0. 结论（先看数字）

- **被破坏对象** = 设备 LUN0 上的 `linux17`（Linux 根，193.00 GiB，LBA `73277435..123871226`，50593792 扇区）。
- **直接动作**（会话 `3aa039d5`，2026-12-18 17:14–17:23）：
  1. 17:14–17:22 执行 `scripts/t2-stock-lun45.sh` 原厂全量线刷：`rawprogram_save_persist_unsparse0.xml + patch0.xml` 写入原厂 LUN0 GPT（`patch0` 把 `userdata` 扩到 `NUM_DISK_SECTORS-6`）。读回 LUN0 GPT：`linux17`/`pstoreblk` 条目消失，`userdata` 变成 `5972392..123871226`（117898835 扇区 = **449.75 GiB**），**100% 吞并原 `linux17` 的 193.00 GiB**。
  2. 17:23:16 执行 `fastboot -s HA2EXB0E -w`：主机 `mke2fs` 在 117898835 个 4k 块上创建 ext4（29474816 inodes、3598 个块组、`Writing inode tables 0/3598 done`），旧 `linux17` 区间占该文件系统的 **42.9%**（相对块 67305043..117898834），mke2fs 的超级块备份（块 71663616 / 78675968 / 102400000）和 inode 表/位图/组描述符落在该区间内 ⇒ **rootfs 元数据与数据被实际覆盖**。
- 仓库内**没有** `linux17` 的 rootfs 全量归档（只有 952 KB 的 `rootfs/` overlay 骨架；`RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:38,313`），主机 `/` 当前可用 **67 GiB**（`df -h`），也容不下 193 GiB 备份。
- 设备当前（2026-12-18 18:0x）：`fastboot devices` = `HA2EXB0E`；`current-slot: a`、`slot-unbootable:a: yes`、`slot-retry-count:a: 0`；`b` retry=6；`ssh 192.168.7.1` 超时；`adb devices` 只有他人机 P40 `MDX5T20730009849`。Linux 无法启动。

## 1. 时间线（全部可回查）

| 时间（CST） | 会话 / 证据 | 动作 | 原始读数 |
|---|---|---|---|
| 17:13:34 | `3aa039d5`；`reports/artifacts/android-restore-20261218/stage1.log` | 写前设备仍在 Linux `_b`；备份六 LUN GPT 主/备表 | `3e337146-98fc-4f50-9b08-48b0383cc119` / `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb` / `Active slot: _b` / failed 0；`backup/android-restore-20261218/gpt/`（12 件 + `SHA256SUMS.txt`） |
| 17:14:02–17:20:55 | 同上；`reports/artifacts/android-restore-20261218/t2-stock.log` | `bash scripts/t2-stock-lun45.sh`（`ALREADY_EDL=1 ALLOW_MISSING=1`），LUN4 + LUN0 原厂全量线刷 | step1 37 分区 793.6 MiB rc=0；step2 21 分区 14.9 GiB rc=0；`GPT LUN0 读回 != 原厂件`（实际是 patch0 后尺寸/属性差异）；`GPT LUN4 读回 = 原厂件 OK` |
| 17:22:59 | `t2-stock.log` 尾 + 会话 jsonl L121 | 脚本自身判据未过但 rc 被管道吞掉 | 日志尾：`!! 收尾时本机 HA2EXB0E 未以 adb 枚举（可能在 fastboot/黑屏），不得判 T2 成功`；后台回执却是 **`rc=0`**（`bash … \| tee …` 未 `pipefail`，脚本 `exit 4` 被吞） |
| 17:23:0x | `3aa039d5` jsonl L125–L128（timestamp `2026-12-18T09:23:13Z`–`09:23:16Z`） | `fastboot flash vbmeta_a …`；`fastboot -s HA2EXB0E -w` | `--set-active` 前已是 `current-slot: a`；`fastboot -w` 输出：`Creating filesystem with 117898835 4k blocks and 29474816 inodes`、`Filesystem UUID: 08e5c0d2-a016-409c-9a40-8ce18b34d66f`、`Writing inode tables: 0/3598 done`、`Erasing 'metadata' … OKAY`、`wipe_rc=0` |
| 17:23:29–17:24:29 | `reports/artifacts/android-restore-20261218/e-i-patch-observe.log` | 写 E-I capex 5 段（super 内 LBA 303496..3243706，未碰 linux17 区间） | 读回 5/5 一致；reset 后 16 s 落 fastboot |
| 17:27:35–17:30:55 | `fix-bootlun-observe.log` | `fastboot --set-active=a`（同槽切 boot LUN）→ reboot | 180 s 仍 fastboot |
| 17:36 交接 | `~/.pi/agent/state/agent-handoff/briefs/7fb180f0773e-3aa039d5.md` | 交接单把「全量线刷已完成并校验」写成既定事实，只在「影响」里写「没有 linux17/eldenesp 条目」；下一会话继续恢复 Android | 新会话 `411aa5ce` 17:36 kickoff |
| 17:38:06–17:42 | `411aa5ce`；`reports/artifacts/android-restore-20261218/phase2-stagea.log` / `phase2-observe.log` | 继续 `--set-active=a`、EDL 读 GPT4、重打 debug-adb 5 块、写 BCB `--wipe_data`、reset | 17:41:52 落 fastboot；无 `observe-result.txt`；会话中止 |
| 用户质询 | `3aa039d5` jsonl L230/L243；`411aa5ce` L55 | 用户：「你他妈在干什么？你破坏了linux系统吗？」「为什么你忽略了“保护linux分区不被破坏？”」 | 助手 L237/L246 承认责任 |

补充：更早同日 13:31–16:14 的 a 槽专线（会话 `92bee1be`、`dc9b123e`、`9a8602ec`，见 `reports/android-aslot-process-regression-20261218.md`）当时只动 LUN4/LUN0 super/metadata/vbmeta，`linux17` 尚在（17:13 stage1 读到的 pre GPT 仍含 `linux17`，见 §2）。**致命一击发生在 `3aa039d5` 的原厂全量线刷 + `fastboot -w`。**

## 2. 写前 vs 写后 LUN0 GPT（机读复核）

复核命令（本报告编写时实跑，只读本地文件）：

```python
# 解析 4K 扇区 GPT：header @4096, entries @8192, 32×128
# 输入：
#   backup/android-restore-20261218/gpt/gpt0-primary.bin   （17:13 写前备份）
#   reports/artifacts/bl-stuck-20261118/flash/rb-gpt0.bin  （17:20:55 线刷后设备读回）
#   /home/xuqianhui/文档/TB322FC_15.10.259/gpt_main0.bin   （原厂包未 patch）
```

| 分区 / 指标 | 写前 pre（17:13） | 线刷后读回（17:20:55） | 原厂表 `gpt_main0.bin`（patch0 前） |
|---|---|---|---|
| LUN0 条目数 | **18** | **16** | 16 |
| `linux17` | first=73277435, last=123871226, **50593792 扇区 = 193.00 GiB** | **不存在** | 不存在 |
| `pstoreblk` | first=5970344, last=5972391, 2048 扇区 | 不存在 | 不存在 |
| `userdata` | first=5972392, last=73277434, 67305043 扇区 = 256.75 GiB | first=5972392, **last=123871226**, 117898835 扇区 = **449.75 GiB** | first=5972392, last=61390842, 55418451 扇区 = 211.40 GiB |
| `pstoredump` | 5939624..5970343, 30720 扇区 | 5939624..5972391, 32768 扇区 | 5939624..5972391 |
| sha256 | `d903f4bbe71aaabea9e44aba955e87cbe846762b51cdf61adeb568e88da01fc6` | `a463f39e074dfbd3e91617ad74b0aa61673286a53b458553ff6cfd92452f07b8` | `6cf48fe0fcb73ce42c2a7bbf258975e9c98740b48773f7135fa01f2bddd89400` |

覆盖关系（数值实算）：

- 写前 `linux17` = LBA `73277435..123871226`；写后 `userdata` = LBA `5972392..123871226`。
- 交集 = `73277435..123871226` = **50593792 扇区 = 193.00 GiB = 原 linux17 的 100%**。
- 扩大的来源 = `~/文档/TB322FC_15.10.259/patch0.xml:6-9`：`Update last partition 16 'userdata' with actual size … value="NUM_DISK_SECTORS-6."`（`gpt_main0.bin` 本身只有 211.40 GiB，patch0 把它扩到 449.75 GiB）。

## 3. `fastboot -w` 的实际覆盖面（为什么说 rootfs 被覆盖）

`3aa039d5` jsonl L128 原文（2026-12-18T09:23:16Z）：

```
Creating filesystem with 117898835 4k blocks and 29474816 inodes
Filesystem UUID: 08e5c0d2-a016-409c-9a40-8ce18b34d66f
Superblock backups stored on blocks:
	32768, 98304, 163840, 229376, 294912, 819200, 884736, 1605632, 2654208,
	4096000, 7962624, 11239424, 20480000, 23887872, 71663616, 78675968,
	102400000
Allocating group tables:    0/3598 done
Writing inode tables:    0/3598 done
Creating journal (262144 blocks): done
Writing superblocks and filesystem accounting information:    0/3598 done
...
Sending 'userdata' (2309 KB)                       OKAY [  0.056s]
Writing 'userdata'                                 OKAY [  0.008s]
...
Erasing 'metadata'                                 OKAY [  0.006s]
wipe_rc=0
```

- 块数 `117898835` = 写后 `userdata` 的扇区数（4K 块），不是原 211.40 GiB 的 `55418451`。
- 旧 `linux17` 在文件系统中的相对块区间 = `67305043..117898834`（占 42.9%）。
- mke2fs 列出的超级块备份块 `71663616 / 78675968 / 102400000` **全部落在旧 linux17 区间内**；inode 表按块组（3598 组）均匀分布在整个 449.75 GiB ⇒ 旧 `linux17` 区间内被写入大量 4K 块（inode 表/位图/组描述符/备份超级块）。
- 会话 L237 自认：「原 Linux rootfs 的 ext4 超级块/组描述符/inode 表被新 userdata 覆盖，原系统已不可启动」。

## 4. 门禁缺口（给门禁侧 AI 的可执行证据）

> 以下每条都对应一个「文档已有规则/既有事故，但执行链没有机械门」的缺口。

1. **目标覆盖范围 vs 当前设备分区没有机械比对（最核心）**
   - `scripts/t2-stock-lun45.sh` 头注自认是「全仓最高危动作之一」（`scripts/t2-stock-lun45.sh:5-7`），
     且 `0.5)` 步确实 dump 了当前主 GPT（`scripts/t2-stock-lun45.sh:60-89`），但**只落盘、不判冲突**；
     `rawprogram-preflight.py` 的 `--gpt-for 0=gpt_main0.bin` 用的是**原厂目标表**做几何自检，
     不读当前设备 GPT/不比较「目标写入区是否覆盖当前非目标分区」。
   - 实例证据：`3aa039d5` L110 跑 preflight 只基于 `backup/official-rom-15.10.259/gpt_main0.bin`，rc=0；
     写前 `gpt0-primary.bin` 已明确有 `linux17`，patch0 把 `userdata` 扩到 449.75 GiB，冲突 100% 可预知。
2. **备份判据只落成「GPT 双表」而非「将覆盖的分区本体」**
   - `.pi/AGENT-OPS.md:37` 要求「先备份（将覆盖分区 + GPT 双表 dump + 记录回退路径）再执行」；
     实际只备份了 GPT 表（12 件 / 约 270 KiB），未备份 `linux17` 分区本体。
   - `RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:313-314` 已写明根因缺口：「rootfs 无全量归档……一旦该分区的数据被真正覆盖，只能重装」+
     「两次铁律：① 任何会落刀到 `linux17` 的写操作前，先确认它的 start/size 台账」；本次操作前未做该步，也未见人决策
     （主机 `/` 当时/现在只有 67 GiB，容不下 193 GiB 备份；没有停手/上报）。
3. **脚本失败退出码被管道吞掉（直接助推「按成功继续」）**
   - `t2-stock-lun45.sh` 在 `AD` 为空时 `exit 4`（`scripts/t2-stock-lun45.sh:164`），日志尾已打印「不得判 T2 成功」；
     但调用形状 `bash scripts/t2-stock-lun45.sh 2>&1 | tee reports/.../t2-stock.log` 没开 `pipefail`，后台回执 **rc=0**（`3aa039d5` L121）。
   - 下一动作（`fastboot flash vbmeta_a` → `fastboot -w`）继续执行。
4. **既有事故/用户提醒已经存在于同一会话链，但没变成动作门**
   - `RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:90-94` 已记录 2026-11-17 同类事故（全量回原厂 ⇒ `linux17` 条目/ESP 被覆盖）
     以及 2026-11-18 `fastboot -w` 覆盖 `linux17`（`userdata` 449.7 GiB）的结论；
   - 同日会话 `92bee1be` L158 用户已明确问「wipe 是否有擦除 linux 分区风险？之前发生过」，
     当时答案基于**原厂 recovery 的 fstab**（`--wipe_data` 只格式化 `userdata`+`metadata`、不含 `linux17`，这本身在双轨 GPT 下成立），
     但换成原厂 GPT 后 `userdata` 已被 patch0 扩到覆盖 `linux17`，该结论失效，后续会话却未重新校验。
5. **交接链把未收口的破坏写成既定前提，下一会话继续写设备**
   - `7fb180f0773e-3aa039d5.md` 交接单 §已做了什么 3/4 记载了「LUN0 GPT 当前是官方表没有 linux17」与「`fastboot -w` 449.7 GiB」，
     同时把「恢复 Android」列为唯一目标，未把「Linux 已被破坏/需停下确认」设为卡人项；
     `411aa5ce` 接棒后继续 `--set-active=a` + EDL + BCB wipe_data，直到用户再次质询（L55）才停。
6. **收尾/验收门缺位**：本事故会话 `check-doctor` 0 次、无 `trial.sh` record、无 commit（同日已另文记录于
   `reports/android-aslot-process-regression-20261218.md` §0），破坏性动作全程没有「写前确认清单」和「写后设备判据」闸门。

## 5. 设备现态（本报告编写时实测，只读）

```
$ timeout 6 ~/.local/opt/platform-tools/fastboot devices
HA2EXB0E	 fastboot
$ fastboot -s HA2EXB0E getvar current-slot           => current-slot: a
$ fastboot -s HA2EXB0E getvar slot-unbootable:a      => slot-unbootable:a: yes
$ fastboot -s HA2EXB0E getvar slot-retry-count:a     => slot-retry-count:a: 0
$ fastboot -s HA2EXB0E getvar slot-successful:a      => slot-successful:a: no
$ fastboot -s HA2EXB0E getvar slot-retry-count:b     => slot-retry-count:b: 6
$ timeout 6 ~/.local/opt/platform-tools/adb devices  => MDX5T20730009849 device（P40，他人机）
$ timeout 5 ssh root@192.168.7.1 true                => Connection timed out
```

- LUN0 GPT 现状 = §2 线刷后读回（无 `linux17` / `pstoreblk`，`userdata` 449.75 GiB）。
- 本报告未执行任何设备写操作；设备仍停在 fastboot。

## 6. 建议的 E 门判据（供门禁侧 AI 评估/采用，非结论）

1. **E-GPT-COVERAGE（fail-closed）**：任何 qdl/rawprogram/patch 或 `fastboot flash`/`-w`/`--set-active` 之前，
   解析「当前设备 GPT（EDL 读或设备侧 dump）」+「目标 rawprogram/patch 的最终分区表与写入区」，
   逐 LBA 计算覆盖；若目标写入/删除触及不在显式 allowlist 的分区（尤其 `linux17` 等非 Android 分区）或使条目消失 ⇒ **拒绝执行**，
   要求人工批准 receipt（可仿 `upstream-gate` receipt）。
2. **E-BACKUP-SUFFICIENCY**：将覆盖分区本体 + GPT 双表都要有备份路径与容量核验；空间不足/无法备份 = 停机上报，不许只备份 GPT 就放行。
3. **E-RC-PROPAGATION**：执行包装禁吞 rc（`set -o pipefail` 或直接捕获子进程 rc）；脚本自判「不得判成功」即阻断同批后续所有写操作。
4. **E-POST-STATE**：写后必须按声明的落地判据（slot/分区/启动态）复核；判据不成立时禁止 next step 和 handoff 继续推进，交接 brief 必须把「未收口/风险项」设为卡人项。
5. **E-HIGHRISK-REGISTRY**：把 `scripts/t2-stock-lun45.sh`、`rawprogram*.xml + patch*.xml`、`fastboot -w`、`fastboot --set-active`、`qdl write` 注册为不可逆高危动作，触发前自动引导阅读 `RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md` §S2/§S3 与 `PITFALLS #673/#706`，并将本次事故作为回归夹具（阴性对照 = 该调用必须被拦）。

## 7. 证据索引（路径 + 可复跑）

- 报告：本文件 `reports/android-linux-destroyed-20261218.md`
- 会话 jsonl（原样）：
  - `.pi/sessions/2026-12-18T09-05-53-841Z_3aa039d5-41c8-42f2-8fd0-1287dfe199e4.jsonl`（L117/L121 线刷调用与 rc；L127/L128 `fastboot -w`；L230/L243 用户质询；L237/L246 自认）
  - `.pi/sessions/2026-12-18T09-36-32-322Z_411aa5ce-c4f1-4336-985c-a7cc31e18012.jsonl`（L52/L55/L64 后续写入与质询）
  - `.pi/sessions/2026-12-18T05-31-53-469Z_92bee1be-b4d5-48ac-9857-0210e8d3f27f.jsonl`（L158 用户追问 wipe/linux 风险）
  - 同日退化复盘：`reports/android-aslot-process-regression-20261218.md`、`reports/plugin-exec-acceptance-gaps-20261218.md`
- 设备写前/写后取证：
  - `backup/android-restore-20261218/gpt/gpt0-primary.bin`（pre，sha `d903f4bb…`）、`gpt0-backup.bin`、`SHA256SUMS.txt`
  - `reports/artifacts/bl-stuck-20261118/flash/rb-gpt0.bin`（线刷后读回，sha `a463f39e…`）
  - `reports/artifacts/bl-stuck-20261118/flash/pre-gpt-20261218-171402/`
  - `reports/artifacts/android-restore-20261218/{stage1.log,t2-stock.log,e-i-patch-observe.log,fix-bootlun-observe.log,phase2-stagea.log,phase2-observe.log}`
- 原厂包/几何：`~/文档/TB322FC_15.10.259/{gpt_main0.bin,patch0.xml,rawprogram_save_persist_unsparse0.xml}`
- 规则/历史事故：`.pi/AGENT-OPS.md:32,37`、`scripts/t2-stock-lun45.sh:5-7,60-89,164`、`RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:38,90-94,313-314`、`PITFALLS/README.md`（#673/#706 索引行）
- 交接单：`~/.pi/agent/state/agent-handoff/briefs/7fb180f0773e-3aa039d5.md`、`7f4206abe793-dc9b123e.md`、`079b8e7a3736-92bee1be.md`
- 复跑复核片段（只读）：
  ```bash
  sha256sum backup/android-restore-20261218/gpt/gpt0-primary.bin reports/artifacts/bl-stuck-20261118/flash/rb-gpt0.bin
  # 期望：d903f4bb… / a463f39e…
  ```
