# aw88461 sashiko-bot 自动评审（2026-12-01）—— 5 条意见的逐条核查与整改

> 触发：v1 系列（2026-11-30T23:28+0800 实发）在 patchwork 上收到 sashiko-bot 回帖。
> 本报告只记「评审原文 → 我们的代码事实核查 → 动作」，整改件见 `patches/upstream/aw88461-20261201-v2/`。

## 0. 事实面（现查）

| 项 | 读数 | 命令/来源 |
|---|---|---|
| 评审 | patchwork **comment 27420223**，`sashiko-bot`，`2026-11-30T15:52:44Z`，挂在 2/2（patch **15038342**） | `curl -sS "https://patchwork.kernel.org/api/1.2/patches/15038342/comments/"` |
| 系列状态 | patchwork `15038341`(1/2) / `15038342`(2/2) 均 `state=new`、`delegate=None`、`checks=pending` | `curl -sS "https://patchwork.kernel.org/api/1.2/patches/?q=aw88461&project=alsa-devel"` |
| lore 归档 | `linux-sound` 索引 4 条命中 = 我方 3 封 + 1 条 bot 回帖（`@2026-11-30 15:52 UTC`） | `https://lore.kernel.org/all/?q=aw88461`（经 AnySearch 渲染取回；直连 curl 被 Anubis 反爬挡下） |
| 人类评审 | **0 条**（截至 2026-12-01T06:1x+0800） | 同上 |

## 1. 五条意见逐条核查

严重度照 bot 原标；「成立/不成立」以代码为准，不以 bot 描述为准。

### 1.1 [High] `aw88461_fault()` 在 `start()` 里把设备永久锁死 —— **成立**

- bot 断言：失败 → `aw88461_reset()`（断言 reset 线）+ `faulted=true` 永不清除 ⇒ 之后 `start/hw_params/volume_put` 全 `-EIO`；且 reset 已抹掉 probe 装载的 ACF 配置 ⇒ 即使清 flag 也起不来。
- 我们的复查：v1 `aw88461.c` 的 `aw88461_fault()` 就是这两件事（`amp->powered=false; amp->faulted=true; aw88461_reset(amp);`），`faulted` 在全文件只在 `fault()` 里写、在 3 处读，**没有任何清除路径**（`grep -n faulted` → 6 处，无写 0）。
- 第二条触发路径也成立：`start()` 第二个 `regmap_read_poll_timeout()` 的谓词是 `(status & ready) == ready || !active`，只要 ready 位齐就退出，**不等 fault 位清零**；紧接着 `if (status & AW88461_FAULTS)` 就进 `stop:` ⇒ 一次瞬时 fault 位即可致命。
- 动作：删 `faulted` 与 `aw88461_fault()`；失败路径改 `aw88461_down()`（`HMUTE|ULS_HMUTE` 静音 + `AMPPD|PWDN` 断电，**不动** chip 内已装载的配置）；`AW88461_FAULTS` 单独走 `aw88461_recover()`（reset 线循环 + `aw88461_apply_seq()` 重放 ACF 寄存器序列，序列在 probe 时 `devm_kmemdup` 留存）。

### 1.2 [Medium] V1 ACF 固件的 Music profile 匹配失效 —— **成立（但本板固件不受影响）**

- bot 断言：`aw_dev_create_prof_name_list_v1()` 把 `prof_desc[i].id = i` 顺序重编号，而 `AW88395_PROFILE_MUSIC == 0` ⇒ 恒取索引 0。
- 代码事实：`sound/soc/codecs/aw88395/aw88395_lib.c:718` 确实是 `prof_desc[i].id = i;`；`aw88395_data_type.h:56` `AW88395_PROFILE_MUSIC = 0`。V2 路径（`aw_dev_cfg_get_reg_valid_prof()`，`aw88395_lib.c:562` 起）写的是 `prof_info->prof_desc[num].id = i;`，**i 是 `AW88395_PROFILE_MAX` 内的类型索引** ⇒ V2 语义正确。
- 本板固件实测：`/opt/…/firmware/awinic/y700-gen4-speakers.bin` 头部 `hdr_version` @0x40 = `0x00000001` = `AW88395_CFG_HDR_VER`（V2 路径）⇒ 我们自己的板子没踩到；但**其它用户拿 V1 ACF 会踩**。
- 动作：新增 `aw88461_music_profile()`：先 `id` 匹配 → 再按名字 `strcasecmp(prof_name_list[i], "Music")` 回退（`aw88395_lib.c:19` 的静态表首项即 `"Music"`）→ 单 profile 无名取 0。

### 1.3 [Medium] `amp->volume` 未初始化导致默认静音 —— **成立**

- 代码事实：`AW88461_VOLUME = GENMASK(9, 0)`、`aw88461_set_volume()` = `min(attenuation, 1023)`；衰减**越大越安静**（`stop()` 的收尾 fade 目标 = 1023 = 静音）。`devm_kzalloc()` 后 `volume = 0` ⇒ 目标衰减 `profile_volume + 1023 - 0` 被钳到 1023 ⇒ `start()` 的淡入 1023→1023 = 一直是静音。
- 动作：probe 里 `amp->volume = 1023`（= 相对 profile 档零额外衰减），`start()` 淡入 1023 → `profile_volume`。

### 1.4 [Medium] `amp->running` 上的 TOCTOU —— **成立**（窗口窄但真实）

- 代码事实：`aw88461_trigger()` 用 `WRITE_ONCE(amp->running, ...)` 无锁写；`start()` 在持 `amp->lock` 的 poll 里用 `!aw88461_active(amp)` 做逃逸，退出后又**再读一次** `aw88461_active(amp)` 决定是否 `stop`。两次读之间若 stop→start，则 `active` 又为真 ⇒ 带着「没等到 PLL lock」的状态继续开 `TXEN`。且此时 `amp->powered` 已为 true，排队中的 `start_work` 会立即返回 0，不会补救。
- 动作：两个 poll 之后都显式复核状态位（PLL 段 `(status & AW88461_PLL_LOCK) == AW88461_PLL_LOCK`；ready 段 `(status & ready) == ready`），不满足即 `aw88461_stop()` 收尾，不再依赖第二次 `active` 读取。

### 1.5 [Low] `SND_SOC_ALL_CODECS` 缺 `imply SND_SOC_AW88461` —— **成立**

- 代码事实：`sound/soc/codecs/Kconfig:56-62` 有 `AW8738/AW88395/AW88081/AW88166/AW88261/AW88399` 六条 `imply`，独缺 88461。
- 动作：补一行。

### 1.6 附带意见（不改，附理由）

- 「`cfg` 用 `devm_kzalloc()` 把固件副本留到设备生命周期」：库把 `prof_info.prof_desc[].sec_desc[].data` 指针**指进** `cfg->data`（`aw88395_dev_cfg_load()` 之后 `prof_info` 仍被库函数使用），提前 `kfree` 会留悬挂指针；v2 另存的是**只用得着的小序列**（`seq`/`seq_len`，`devm_kmemdup` 自 `regs->data`），`cfg` 维持 devm 生命周期。

## 2. 整改件与门禁

`patches/upstream/aw88461-20261201-v2/`（cover + binding 未变的 0001 + driver 0002）。

| 门 | 结果 |
|---|---|
| apply（worktree @ `v7.4-rc3`） | 2/2 rc=0，4 files / +646 |
| 上游当前主线一致性 | `Kconfig`/`Makefile`/`awinic,aw88395.yaml` 三者在 torvalds/master 与 `v7.4-rc3` **同 blob**（GitHub contents API 现查）⇒ 补丁对当前主线同样可落 |
| checkpatch `--strict` | 0001 0E/0W；0002 0E/1W（MAINTAINERS 提示） |
| 编译（arm64, W=1） | 单文件 rc=0 / 0 warning；整模块 rc=0 / 0 warning，出 `snd-soc-aw88461.ko` |
| binding | 0001 diff 段与 v1 **逐字节相同** ⇒ v1 的 `dt_binding_check` rc=0 仍有效 |

## 3. 口径结论（写给自己人看的）

- 自动评审（AI bot）**不是维护者意见**：不需要逐条回帖致谢，但**每条都必须自己核到代码行**，真缺陷当场修、假阳性说明理由。本轮 5 条全部成立（其中 1.2 只影响 V1 ACF 用户），无假阳性。
- **不要**因为 bot 报 High 就慌着改语义：1.1 的正确修法不是「失败就断电重来」而是「断电但不 latch + 保留配置」，否则 reset 抹配置会让重试永远失败（bot 自己也点到了这层，但它给的建议只说「cleanly power down」，没说配置会丢）。
- 投递节奏：v1 → bot 回帖（15:52Z）→ v2（本轮），**不 ping 人类维护者**；人类 0 回复期间按 12-09/12-10 时间闸走 `TASKS/UPSTREAM.md §7`。
