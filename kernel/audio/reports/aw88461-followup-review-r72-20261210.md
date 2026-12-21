# aw88461 followup 系列 — 独立复核（r72，read-only）

VERDICT: **YELLOW** — 补丁 10/10 精确落地、全部门禁实测通过、多数论断对树核实成立；但 **0000 与 0006–0010 六枚缺 `Signed-off-by:`**（硬性上游要求，msg-style 门用 `0 行 trailer` 提示过却被记成 GREEN），另有两处回信头 References 接错线程 —— 现状不可投递，修这两类即可转 GREEN。

工作树：`git -C /tmp/aw88461-r72/tree worktree add --detach /tmp/rev-aw88461 f8943fa8851c`（未触碰 `/tmp/aw88461-r72/tree`，其 HEAD 仍是 `f1c7bdba38d3`）；构建目录 `/tmp/rev-aw88461-b`。

## 门禁表（每行 = 实跑命令 + 实测读数）

| # | 门 | 命令 | 观测值 |
|---|---|---|---|
| G1 | 顺序落地 | `git apply --check` + `git apply` 逐枚 0001→0010 | **10/10 `check=0 apply=0`** |
| G1b | diffstat vs 封面 | `git diff --shortstat` | `3 files changed, 194 insertions(+), 170 deletions(-)`；numstat: yaml `10/11`、Kconfig `0/1`、aw88461.c `184/158` —— **与 0000 封面 `194 insertions(+), 170 deletions(-)` / 3 文件完全一致** |
| G1c | series.diff 一致性 | `diff -u patches/.../series.diff <(git diff)` | 逐字节相同；`sha256sum -c SHA256SUMS` **12/12 OK**；`/tmp/aw88461-r72/tree diff f8943fa8851c f1c7bdba38d3 --stat` = 同 194/170 |
| G2 | checkpatch --strict | `tree/scripts/checkpatch.pl --strict --no-tree --no-signoff 000N-*.patch` | **11/11 = `0 errors, 0 warnings, 0 checks`**（0000 0 行；0001 33；0002 66；0003 43；0004 7；0005 103；0006 117；0007 92；0008 30；0009 63；0010 281 行） |
| G3 | 编译 W=1 | `scripts/config -e SND_SOC -e SND_SOC_AW88461 -e SND_SOC_AW88395_LIB` → `make O=/tmp/rev-aw88461-b ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- olddefconfig` → `timeout -k 60 1800 make … -j8 W=1 sound/soc/codecs/aw88461.o` | olddefconfig **rc=0**（最终 `=m/=m`）；build **rc=0**，仅 `CC [M] sound/soc/codecs/aw88461.o`，**W=1 零告警** |
| G4 | dt_binding_check | `PATH=~/.local/bin:$PATH make … DT_SCHEMA_FILES=…/awinic,aw88395.yaml dt_binding_check` | **rc=0**，无诊断（复现 README §2b G4） |
| G5 | binding 语义（独立复跑） | `dtc -I dts -O dtb` 三份 `out/aw88461-marco-r72/*.dts` → `dt-validate -s processed-schema.json` | 改后：`ok-aw88461-dvdd` **0 条**（仅 root-node `compatible`/`model` 噪声）；`bad-aw88395-dvdd` 2 条含 `False schema does not allow [[1]]`；`bad-aw88261-nodvdd` 2 条含 `'dvdd-supply' is a required property` |
| G5b | 改前对照 | 同上，schema 换回 `git checkout f8943fa8851c -- …/awinic,aw88395.yaml` 后重建 | `ok-aw88461-dvdd` **恰 4 条 aw88461 诊断**（`False schema does not allow True` / `reset-gpios` required / `firmware-name` required / `False schema … [[1]]`）—— 与 README「4 → 0」**吻合** |
| G6 | 提交信息 | `python3 scripts/msg-style-check.py patches/upstream/aw88461-followup-20261210/` | **VERDICT: GREEN**（11 件全 OK；提交正文最长 72–75 列） |
| G7 | 回信 | `python3 scripts/msg-style-check.py --reply <3 封>` | **3/3 GREEN**（各「自有正文 12 行 / 引用 0 行」） |
| G8 | trailer 审计 | `awk '/^---$/{exit}{print}' 0*.patch \| grep -c '^Signed-off-by:'` | 0001–0005 = **1**；**0000、0006、0007、0008、0009、0010 = 0** |
| G9 | 未投递 | `grep aw88461 versions/send-log.tsv` / `grep -rniE "已发\|sent\|send-approval" 目录/`，并且未跑 `git send-email` | send-log 最新 = `aw88461-20261201-v3`（2026-12-01T06:03:08Z），**无 `aw88461-followup` 行**；目录内只命中 `sentinel`/`SYSST` 字样，**零投递声明**；`TASKS/UPSTREAM.md:112`、`INDEX.md:23` 均写「零外发」 ✓ |
| G10 | 残留物 | `grep -rniE "TODO\|FIXME\|XXX\|printk\|/tmp/\|/home/\|WIP\|DO NOT" 0*.patch` | 仅「do not forbid」正文命中；**无测试/临时残留** |

## 差异清单（claim vs 实测）

1. **P1 — 6 枚缺 `Signed-off-by:`**。`0000-cover-letter.patch:1-`、`0006-*.patch:1-14`、`0007`、`0008`、`0009`、`0010` 的提交头在第一个 `---` 之前只有 `From/Date/Subject/正文`，无 S-o-b；0001–0005 有。msg-style 已把它读成「不含 **0 行** trailer」(G7/G6 输出)，README §2b G6 仍记 GREEN ⇒ **门禁有盲点**。最小修：给这 6 件各补一行 `Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`，并把 msg-style 的「trailer=0」当 FAIL 判据。
2. **P1 — 超时缩短未经上机验证**。`0006-*.patch:60-68` 把 PLL/ready 轮询 `100000 → 20000 µs`、静音后 `10000 → 5000 µs`。README §4 已自陈「真机播放未回归」；本驱动在设备上从未播过音（只做过 I2C probe）。属已披露风险，作为「发前必须先跑一次播放回归」的放行条件保留。
3. **P2 — `claims.tsv:6`（C4）说 v3 缺 `firmware-name` 时「returned -EIO」**。实测 `git show f8943fa8851c:sound/soc/codecs/aw88461.c | sed -n '337,339p'` = `ret = device_property_read_string(...); if (ret) return ret;` ⇒ 返回的是 `device_property_read_string()` 的 `-EINVAL`，不是 `-EIO`。改 `-EIO` → `-EINVAL`。
4. **P2 — 死宏 `AW88461_I2SMD_MASK`**。`0002-*.patch:36` 定义、`0010-*.patch:47` 改名，但全树只有定义处一次出现：`grep -n I2SMD sound/soc/codecs/aw88461.c` → 仅 `45:#define AW88461_I2SMD_MASK GENMASK(9, 8)`。与项目「不加实际没用的东西」硬线冲突；删掉即可（I2SMD 本来就不再被写）。
5. **P2 — 两封回信 `References` 接错线程**。`reply-marco-binding.txt:4-5` 的 `In-Reply-To` = 12053 的 MID（`…D97C08A4E455D5312E8FFC552@…`，`raw-12053.txt:44-45`）正确，但 `References` 写成 `<20261201060310.2982169-1-…> <…4C28CA28…FC552@…>`（= 封面 + 12052 的 MID），应为 `<…-2-…> <…D97C…552@…>`（12053 的 `In-Reply-To`/`References` 见 `raw-12053.txt:47-48`）。`reply-marco-driver.txt:4-5` 同病（应为 `<…-3-…> <…1A4D5E…FC552@…>`，`raw-12054.txt:47-48`）。只有 `reply-marco-cover.txt:4-5` 正确。
6. **P2 — 三封回信引用 0 行**。G7 读数「引用 0 行」；而旧草稿 `out/aw88461-marco-r72/gates/gates.log` G7 记的是「引用 24 行」。对逐条评审回信零引用，reviewer 侧难对位；msg-style `--reply` 只量自有正文，量不出这点。
7. **P2 — `gates-lane-0001-0005.log` 指向已删目录**。该日志全部命令/结果行写的是 `patches/upstream/aw88461-v4-20261210/…`，而该目录现只剩一行 redirect（`patches/upstream/aw88461-v4-20261210/README.md:1-3`）；且其 G3 用的是 `M=sound/soc/codecs` + 另一棵树 `mine@fc269bcf`。日志不是本目录的直接读数，README §2b 应注明「路径已迁，读数对应 0001–0005」。
8. **P2 — 0010 引入 2 行超 80 列**。`sound/soc/codecs/aw88461.c:46`（93 列，`AW88461_I2SCTRL1_MASK` 定义）与 `:239`（92 列，`regmap_update_bits(... HMUTE_MASK, HMUTE_MASK)`）；二者在 0009 时分别是 ~78/79 列，纯改名补丁把它们顶过了 80。checkpatch 上限 100 故不报。
9. **P2 — 0007 静默放宽 `0xff` 哨兵**。v3 校验循环里 `address == 0xff && !value` 才跳过、否则 `-EINVAL`；`0007-*.patch` 删掉整个循环后 `aw88461_apply_seq()`（`aw88461.c:118-119`）改成 `if (address == 0xff) continue;` —— 即 `0xff` 带任意 value 现在都被静默丢弃，提交信息未提。要么在信息里补一句，要么保留 `&& !value` 的严格判据。

## 逐条论断核对（claims.tsv / 回信）

| id | 结论 | 命令 / 证据 |
|---|---|---|
| C1 I2SEN=bit3 误用、bit3 属 I2SSR | **OK（代码部分）** | `git show f8943fa8851c:…/aw88461.c` → `36:#define AW88461_I2SEN BIT(3)`、`425: … \| AW88461_I2SEN`、`428: GENMASK(9, 0)`（行号全对）；`aw88261.h:329-331` I2SSR `START_BIT 0 / LEN 4`、`:358` `I2SSR_48KHZ (8)` ⇒ bit3 即 I2SSR 最高位、0b1000=48k ✓。「I2SEN 是 SYSCTRL bit 6」**树内无源**（见末节）。 |
| C2 GENMASK(9,0) 覆盖 I2SMD；字段位段 | **OK** | `aw88261.h:275` I2SMD `8/2bit`→[9:8]、`:292` I2SFS `6/2`→[7:6]、`:310` I2SBCK `4/2`→[5:4]、`:329` I2SSR `0/4`→[3:0]，与 C2 及 0002 宏逐位一致；v3 `:162`(recover) / `:428`(hw_params) 确为 `GENMASK(9, 0)` |
| C3 binding：reset-gpios 曾必填、驱动用 `devm_gpiod_get()` | **OK** | v3 yaml `then: required: - reset-gpios - firmware-name`；`git diff aebb72744764 f8943fa8851c -- …yaml` 的 hunk 头**正是 `@@ -60,6 +61,16 @@`**（与 claims 引文一字不差）；v3 `:607 devm_gpiod_get(...)`；`aw88395/aw88399` 从未在 required 里 ✓；「4 → 0」诊断已独立复跑（G5/G5b） |
| C4 firmware-name 可缺省 + 默认名 | **数值 OK、错字见差异 3** | `aw88261.c:1188-1190` `if (ret) fw_name = AW88261_ACF_FILE;` ✓（claims 写 1189-1190，区间落点正确）；`aw88261.h:532 #define AW88261_ACF_FILE "aw88261_acf.bin"` ✓ |
| C5 `awinic,sync-flag: false` 描述驱动非硬件 | **OK** | v3 yaml `:73 awinic,sync-flag: false` 在 aw88461 的 if/then 内 ✓；改后该 DTB 无 `False schema does not allow True` ✓ |
| C6 dvdd-supply 对 aw88461 放行 | **OK** | v3 yaml `:93-95 else: properties: dvdd-supply: false` ✓；`aw88261.c:1277 devm_regulator_get_enable(&i2c->dev, "dvdd")` ✓；改后 `bad-aw88395-dvdd` / `bad-aw88261-nodvdd` 两条负例仍报错 ✓ |
| C7 0–1023 无类型 + 反向 + 底部全 mute | **OK** | v3 `:521 SOC_SINGLE_EXT("Playback Volume", SND_SOC_NOPM, 0, 1023, 0, …)`、`:512 aw88461_set_volume(amp, amp->profile_volume + 1023 - volume)` ✓；`aw88261.c:1050` TLV、`:1053-1057` 名字形状 ✓。0005 的 `DECLARE_TLV_DB_MINMAX(-9623,0)` + `invert=0` 与「控制值 1023=0 dB、0=mute」自洽（`volume_get` 返 `amp->volume`，`put` 写 `MUTE_VOL - volume`），**方向没写反** |
| C8 work item 只到 BCK 时序量过为止 | **OK** | v3 `:50 work_struct`、`:444-464` trigger→`schedule_work`、`:533-534` DAPM 也 schedule、`READ_ONCE/WRITE_ONCE` 落在 `:453/:458/:533/:537`（4 个行号全对）；`grep -c "schedule_work\|work_struct" aw88261.c` = **0** ⇒「aw88261 无异步起机」✓ |
| C9 固件在 I2C probe 加载 | **OK** | v3 `:621 aw88461_load_profile(amp)` 在 `aw88461_probe()` ✓；`backup/stock-elden/vendor_dlkm/aw882xx_dlkm.ko` 存在（322256 B，无源码目录）✓ |
| C10 v1/v2/v3 在 15 小时内 | **OK（源在 v3 README，不在 send-log）** | `versions/send-log.tsv:26` v1 `2026-11-30T15:28:38Z`、`:27` v3 `2026-12-01T06:03:08Z`（相差 14.6 h）✓；**send-log 无 v2 行**，v2 的 `23:47:45Z` 出自 `patches/upstream/aw88461-20261201-v3/README.md:6`（cover MID `20261130234745.…`）—— 建议 C10 的 source_of_record 改指该 README |
| C11 v3 无 MODULE_AUTHOR | **OK** | `:656-657` 只有 `MODULE_DESCRIPTION`/`MODULE_LICENSE` ✓ |
| 0005 注释「1023 步 × 0.0940625 dB」 | **OK（评审方口径）** | 原话 `out/aw88461-marco-r72/raw-12054.txt:900`「linear, in 1023 steps of -0.0940625 dB」⇒ 补丁注释忠实转述 |
| 0006「10 次 × 2 ms」 | **OK（内部自洽 + 厂商值）** | `20000/2000 = 10` ✓；厂家量级 `aw88261.h:559-561`（500/1000/2000 µs）、`aw88395_device.c:511 AW88395_5000_US` 与 0006 的 5000/1000/2000 一致 |
| 交付物完整性 | **OK** | `reports/…` 之外只读；`SHA256SUMS` 12/12；`series.diff` = 复现 diff 逐字节相同 |

## 我核不了的面（及原因）

- **I2SEN = SYSCTRL bit 6**：树里没有寄存器位定义（`aw88261.h` 只给 `SYSCTRL_REG 0x04`，无逐位宏），也没有数据手册。唯一出处是评审方本人（`out/aw88461-marco-r72/raw-12052.txt:155`、`raw-12054.txt:271`：「bit 6 of SYSCTRL according to the datasheet」）。所以 0002 的所有权论证目前是**转述 reviewer**，不是本地可复现证据；若要按项目「每条论断附可复现证据」的硬线，应在回信里注明「据 Marco 引数据手册」。
- **AW88461 的 I2SSR/I2SBCK/I2SFS/I2SMD 位段**：核实到的是 **AW88261 头文件**（同型号族、Marco 也称「same register layout」），AW88461 自身的位段本地无独立来源。
- **「SYSST 故障位 sticky，无 RSTN 就清不掉」**（`0003` 提交信息 + `reply-marco-binding.txt:10-12`）：树内软复位路径存在（`regmap_write(ID_REG, 0x55aa)`），是否真清不了故障位需要手册或上机取证。
- **`-9623`/0.0940625 dB、0006 的 20 ms/5 ms 是否够 PLL 锁定**：只有上机 `dmesg` 能判（`PLL lock failed` / `amplifier ready failed`）；本轮按指令不碰设备。
- **C0 的 b4 applied 通知与 lore all 记录、`caea99ac809d`/`171b3663f33e` 等 commit 哈希**：只读任务不联网，未抓取 git.kernel.org/lore 原件。
- 交叉编译器与 dt 工具齐备（`aarch64-linux-gnu-gcc 15.2.0`、`dtschema 2026.9`），故 G3/G4/G5 均无「缺件跳过」。
