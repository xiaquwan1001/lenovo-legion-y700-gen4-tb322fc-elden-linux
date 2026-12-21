# aw88461 v2（G-E1 第二轮）—— 针对 sashiko-bot 自动评审的整改件

> **状态（2026-12-01 07:47:45+0800）：✅ 已发出，3 封全 `Result: 250`。** cover MID `<20261130234745.1063224-1-xiaqinghuan@mail.ustc.edu.cn>`，
> 日志 `logs/sent-20261201-074745.txt`（含 `2>&1`，`grep -c 'Result: 250'` = 3）。06:12 那次失败是 login keyring 锁（`PITFALLS #803`），
> 用户登录后同一条命令即通。**patchwork 已收录**：`15039558`（[v2,1/2]）/ `15039559`（[v2,2/2]），均 `state=new`，v1 两枚转 `superseded`，两枚 v2 的 comments 现为 0（sashiko 可能再来一轮）。全账 = `out/mail-20261201/SENT.md` §7。

- **v1 已实发**：`../aw88461-20261201/`，2026-11-30T23:28:37+0800，3 封全 `Result: 250`；
  cover MID `<20261130152838.979263-1-xiaqinghuan@mail.ustc.edu.cn>`；patchwork `15038341`（1/2）/`15038342`（2/2）= `new`；
  lore `linux-sound/all/?q=aw88461` = 4 条命中（含 sashiko-bot 回帖）。
- **评审来源**：patchwork comment **27420223**（`sashiko-bot`，2026-11-30T15:52:44Z，挂在 2/2 上），5 条。
  逐条核对与判据 = `../../../20261219-reports-old/aw88461-sashiko-review-20261201.md`。
- **本目录**：v2 三封（cover + binding + driver/Kconfig/Makefile），相对 v1 只动 driver 一枚与 Kconfig 一行 `imply`；binding **逐字节未变**。

## 0. v2 改了什么（对应 5 条评审）

| # | 评审意见（严重度） | 我们的事实核查 | v2 动作 |
|---|---|---|---|
| 1 | `aw88461_fault()` 在 `start()` 里 latch 永久错误 → 设备到重启前不可用（High） | **成立**。原实现失败即断言 reset（连带抹掉 probe 时装载的 ACF 配置）+ `faulted=true` 永不清除 ⇒ 后续 `start/hw_params/volume_put` 全 `-EIO`，且配置已丢、重试也不可能成功 | 删 `faulted` 与 `aw88461_fault()`；失败改为 `aw88461_down()`（静音 + `AMPPD|PWDN` 断电，**不动**已装载的配置），下一次播放可重试。硬件 fault 位（`AW88461_FAULTS`）仍按原厂语义处理，独立走 `aw88461_recover()` = 循环 reset + **重放 ACF 寄存器序列**（`aw88461_apply_seq()`，序列在 probe 时 `devm_kmemdup` 留存） |
| 2 | V1 ACF 固件的 `profile->id == AW88395_PROFILE_MUSIC` 失效（Medium） | **成立**。`aw88395_lib.c:718` 的 `aw_dev_create_prof_name_list_v1()` 把 `prof_desc[i].id = i` 顺序重编号，而 `AW88395_PROFILE_MUSIC == 0`（`aw88395_data_type.h:56`）⇒ 只会命中索引 0。V2 路径（`aw_dev_cfg_get_reg_valid_prof()`）的 `id` 确实是 profile 类型，所以**本板固件（`hdr_version=1`）不受影响**，但 V1 ACF 用户会 | 新增 `aw88461_music_profile()`：先按 `id` 匹配；V1 走名字回退 `strcasecmp(prof_name_list[i], "Music")`（`aw88395_lib.c:19` 静态表首项即 `"Music"`）；单 profile 镜像无名则取 0 |
| 3 | `amp->volume` 未初始化 ⇒ 衰减被钳到 1023（最大）⇒ 输出静音（Medium） | **成立**，且语义方向确认：`AW88461_VOLUME = GENMASK(9,0)`、`aw88461_set_volume()` 里 `min(attenuation, 1023)`，衰减**越大越安静**（`stop()` 的收尾 fade 目标就是 1023）。`devm_kzalloc()` 后 `volume=0` ⇒ 目标衰减 `profile_volume + 1023 - 0` 被钳到 1023 = 静音 | probe 里 `amp->volume = 1023`（= 相对 profile 档零额外衰减），`start()` 的淡入从 1023 → `profile_volume` |
| 4 | `amp->running` 上的 TOCTOU：poll 的 `!aw88461_active(amp)` 逃逸 + 再次读 active，可能在没有 PLL lock 的情况下开输出（Medium） | **成立**（逃逸条件与后续读取之间存在窗口） | 两个 poll 之后都显式复核状态位：PLL 段 `(status & AW88461_PLL_LOCK) == AW88461_PLL_LOCK`，ready 段 `(status & ready) == ready`；不满足就以 `aw88461_stop()` 收尾，不再依赖第二次读 `active` |
| 5 | `SND_SOC_ALL_CODECS` 缺 `imply SND_SOC_AW88461`（Low） | **成立**（`Kconfig:56-62` 有 AW8738/AW88395/AW88081/AW88166/AW88261/AW88399，独缺 88461） | 补一行 `imply`（唯一 Kconfig 变动） |

评审附带的一条**不改**：`cfg` 用 `devm_kzalloc()` 会保留一份固件副本到设备生命周期 —— 库把 `prof_info.prof_desc[].sec_desc[].data` 指针指进这块内存，提前 `kfree` 会留悬挂指针；v2 另存的是**只用得着的小序列**（`seq`/`seq_len`，来自 `regs->data` 的 `devm_kmemdup`），`cfg` 仍按 devm 生命周期保留，理由写进回帖。

## 0b. 独立复核后追加的两处（v2 内部再迭代，同版本发出）

父代理在发出前把我们自己的补丁交给独立 reviewer 复核，追加两条真缺陷（都已改，且改后重跑全门禁）：

| # | 位置 | 问题 | 改法 |
|---|---|---|---|
| M1 | `aw88461_recover()` | 复位后只重放 ACF 段，**没有重写 `hw_params()` 算出的 `I2SCTRL1`**（0x06 被打回芯片默认，且 ACF 里的值也不一定对）⇒ 故障恢复后字长/帧格式错到下一次 `hw_params` | `hw_params` 把算好的值存进 `amp->i2sctrl1`，`recover()` 在 `apply_seq()` 之后回写 |
| M2 | 两个 poll 的故障判据 | `AW88461_FAULTS` 里含 `NOCLKS(BIT5)` ⇒ 时钟未到的粘滞故障永远先超时 `goto down`，`recover()` 不可达 = 「永久失败」原形仍在 | 故障位收窄成 `BSTOCS(BIT11)｜OCDS(BIT3)｜OTHS(BIT1)` 三个真致命位，并把它们**放进 poll 谓词**，命中即 `recover()` |
| L2 | `aw88461_music_profile()` | 非 V1 路径的 `prof_name_list` 是静态 `profile_name[]`（按 profile **id** 索引），而 `prof_desc[]` 是压实数组 ⇒ 名字回退会取错下标 | 改成**按 `hdr_version` 分流**：V1 只按名字（id 已被库重编号），非 V1 只按 id |
| L3 | 同上 | `strcasecmp()` 作用于固件来的 32 B 名字字段，无 NUL 保证 | 改 `strncasecmp(..., PROFILE_STR_MAX)` |

## 1. 门禁（本轮实跑，原始日志在 `logs/`）

| 门 | 命令 | 结果 |
|---|---|---|
| G1 落树 | `git apply --check -v` + `git apply --index`（worktree @ `v7.4-rc3`） | **2/2 rc=0**，`4 files changed, 672 insertions(+)` |
| G1b 上游当前主线的 blob 一致性 | GitHub API `contents/<file>?ref=master` vs `v7.4-rc3:<file>` | 三处被改文件（`sound/soc/codecs/Kconfig` `ba59dab…`、`Makefile` `3826f9e…`、`awinic,aw88395.yaml` `b9abb10…`）**master 与 rc3 同 blob** ⇒ 补丁对当前主线同样干净 |
| G2 checkpatch | `./scripts/checkpatch.pl --strict --no-tree --no-signoff` | 0001 **0E/0W**；0002 **0E/1W**（唯一 W = `MAINTAINERS` 提示，与 v1 同因） |
| G3 单文件编译 | `make -j8 W=1 M=sound/soc/codecs aw88461.o`（arm64 + `aarch64-linux-gnu-`） | **rc=0 / 0 warning**（`logs/obj.log`） |
| G3b 整模块 | `make -j8 W=1 KBUILD_MODPOST_WARN=1 M=sound/soc/codecs modules` | **rc=0 / 0 warning**，出 `snd-soc-aw88461.ko`，`modinfo` 有 `alias=of:N*T*Cawinic,aw88461`；符号含 `aw88461_apply_seq/_down/_recover/_music_profile`（`logs/mod.log`） |
| G4 binding | v1 的 `dt_binding_check` 仍有效：本目录 0001 的 diff 段与 v1 **逐字节相同**（`SEND.sh` 第 2 项即为该断言） | rc=0（沿用 2026-12-01 的 `../aw88461-20261201/logs/G4-dt-binding-check.log`） |
| G6 邮件可解析 | `git mailinfo` ×3 + 纯 ASCII + dry-run | 3/3 OK；dry-run 收件人 12 个含 `linux-sound` |

- 编译槽位：`build-slot take y700-elden:aw88461-v2 --jobs 8`（id `060609-48813-y700-elden_aw88461-v2`）。
- 基线 tree = `elden-cache/build/elden-tree` 的 `v7.4-rc3`（`aebb72744764`），临时 worktree `/tmp/aw88461-v2/tree`、`O=/tmp/aw88461-v2/b`（收工已清）。

## 2. 投递

```sh
cd patches/upstream/aw88461-20261201-v2
bash SEND.sh          # dry-run（8 项静态检查 + send-email --dry-run）
bash SEND.sh --yes    # 真发
```

发后必做（与 v1 同口径）：`out/mail-20261201/SENT.md` 记 cover MID + 每封 `Result` → patchwork/lore 复核 → 回填 `TASKS/UPSTREAM.md` G-E1 与 `archive/20261219-reports-old/aw88461-upstream-prep-20261201.md`。

## 3. 文件

| 文件 | 内容 |
|---|---|
| `0000-cover-letter.patch` | cover（含 `Changes in v2` 5 条 + AI 披露段） |
| `0001-*.patch` | binding（与 v1 同内容） |
| `0002-*.patch` | driver **645 行** + Kconfig（14 行，含 `imply`）+ Makefile（2 行） |
| `SEND.sh` | 投递脚本（默认 dry-run；v1 对照断言在脚本内） |
| `logs/` | apply / checkpatch / 编译 / dry-run 原始输出 |

## 4. 设备侧同步（**本轮未做，下一轮 kernel 构建前必做**）

| 树 | `sound/soc/codecs/aw88461.c` | 说明 |
|---|---|---|
| `elden-cache/build/daily` | **v2 内容**（sha256 `249084c6…`，645 行） | 驱动开发树，已更新 |
| `elden-cache/build/replay-20261129/pristine-7.3.6` | **v1 内容**（sha256 `ba583b08…`，547 行） | **设备在跑的 7.3.6 基线树**，仍是带 `faulted` 永久锁死 bug 的版本 |

- 有意**没有**直接改 `pristine-7.3.6`：那棵树被 `versions/kernel-src-archive.tsv` 与 doctor 的树身份门按 sha 记账，改了会让身份核验失真。
- 下一轮要出内核件时：把 v2 的 `aw88461.c` 落到该树的新分支（如 `baseline-736+aw88461-v2`），按正常 `scripts/build-kernel.sh` 出 vk，并在 `versions/vk-registry.tsv` 记一行；**判据** = `modinfo` 里 `aw88461` 模块存在、设备两颗 `9-0034`/`9-0037` probe 成功、播放不哑（用户态设一次 `Playback Volume` 前后对比）。
- 触发时机 = aw88461 v2 上游有回应（或下一次有人摸内核件时顺带），**不是**本轮阻塞项。
