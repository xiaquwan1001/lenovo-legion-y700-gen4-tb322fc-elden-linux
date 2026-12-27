# aw88461 v4 delta —— 在已合入 v3 之上的单枚增量（**只备料，未发送**）

> 状态（2026-12-24）：**已发送**（2026-12-24T04:41:29Z，`Result: 250`，MID `<20261224044129.2437022-1-xiaqinghuan@mail.ustc.edu.cn>`；lore t.mbox.gz HTTP 200；详见 `SENT.md`）。
> **已合入（2026-12-24T15:06:16Z）**：Mark Brown `Applied to ... for-7.5`，上游 commit **`daa6b7e7c20dd0db467e25a150a6d910ac89d8d3`**；patchwork `15123653` state=`accepted`（2026-12-27 现查）；v3 11/11 + 本增量 1/1 全部收口。
> 背景：aw88461 v3（cover+11）已于 2026-12-24T00:27:38Z 被 Mark Brown 合入
> `broonie/sound.git` for-7.5（11/11 commits `9227a99cd9ba..b0a1c8a5ad04`，证据见
> `../aw88461-v3-20261221/SENT.md`）。原 v4 整包 11 枚（`../aw88461-v4-20261223/`）已按用户 2026-12-24 指示删除；本目录为在已合入 v3 状态上只做的 1 枚增量。

## 1. 本目录内容（只 1 枚）

| 项 | 值 |
|---|---|
| 件数 | **1**（无 cover） |
| 文件 | `series/0001-ASoC-codecs-aw88461-power-down-when-recovery-replay-fails.patch` |
| Subject | `[PATCH] ASoC: codecs: aw88461: power down when recovery replay fails` |
| 改动 | `sound/soc/codecs/aw88461.c`，`1 insertion(+), 1 deletion(-)` |
| `Fixes:` | `c3638c80c06f ("ASoC: codecs: aw88461: support boards without an RSTN line")`（v3 03/11 在 for-7.5 的 commit） |
| 来源评审 | sashiko `sashiko-outbox-284294@kernel.org`（2026-12-22T12:44:26Z，Re v3 03/11，Medium） |

代码改动（唯一一处）：

```diff
@@ -204,7 +204,7 @@ static int aw88461_recover(struct aw88461 *amp, unsigned int status)
 	aw88461_hw_reset(amp);
 	amp->powered = false;
 	if (aw88461_apply_seq(amp))
-		return -EIO;
+		return aw88461_down(amp, -EIO);
 	if (amp->i2sctrl1)
```

为什么：`aw88461_recover()` 在 `aw88461_apply_seq()` 失败时已先清 `amp->powered`，原路径直接
`return -EIO`，功放可能留在未静音/未下电状态，且后续 `aw88461_stop()` 见 `!amp->powered`
直接早退不再下电。改为 `return aw88461_down(amp, -EIO);` 走统一停机路径（静音、禁 TX、
音量复位、下电）后返回 `-EIO`。

## 2. 明确记录「不做」的一项

- sashiko `sashiko-outbox-284290@kernel.org`（2026-12-22T12:43:36Z，Re v3 08/11，Low）：
  仅 08/11 提交信息表述问题（非零 0xff sentinel 此前校验阶段 `-EINVAL`、去掉校验后 apply 阶段
  `-EIO`）。该提交已作为 for-7.5 `030a6c2827ee` 合入，**已合入提交信息不可改，记录不做**；
  补偿说明不另出补丁。原 v4 0008 已含该提交信息改写，随整包作废不得发送。

## 3. 基线（pre-image）

- 上游：`broonie/sound.git` for-7.5，v3 已合入；2026-12-24 只读 cgit 读得 tip
  `7a0582e0c1e80eb678743e3559af3a1bd5808bbc`，其中 `sound/soc/codecs/aw88461.c`
  blob = `c695ac221e2576e49bea9efef8c06e0d0f97c301`；cgit log 确认
  `c3638c80c06fd97b76a7e87e4fb29a54ee4e3379`（03/11）在 for-7.5 历史中。
- 本地等价基线：`kernel/cache/trees/active/aw88461-v3-20261221`
  HEAD `bce179b6acdce7026a2fef5dec527b6325da8777`
  （tree `1113c0a3494781281811f84b506680264011cd32`，= v3 series 11 枚应用后的树），
  其 `HEAD:sound/soc/codecs/aw88461.c` blob 同为 `c695ac221e2576e49bea9efef8c06e0d0f97c301`。
- 详见 `BASELINE.tsv` 与 `logs/upstream-baseline-check-20261224.log`。

## 4. 本地门（2026-12-24 现跑，原始读数）

完整原始输出：`logs/local-gates-20261224.txt`、`logs/git-am-3way-20261224.log`、
`logs/w1-build-aw88461-20261224.log`。

| 门 | 命令 | rc | 读数 |
|---|---|---|---|
| G1 checkpatch | 空目录副本中 `perl kernel/cache/trees/active/aw88461-v3-20261221/scripts/checkpatch.pl --strict --no-tree --ignore=UNKNOWN_COMMIT_ID p.patch` | **0** | `total: 0 errors, 0 warnings, 0 checks, 8 lines checked`；`ready for submission` |
| G1b 裸跑（对照） | 同上去掉 `--ignore` | 1 | `0 errors, 1 warnings, 0 checks`（仅 `WARNING: Unknown commit id 'c3638c80c06f'`：本地浅代理树无已合入 commit 对象；该 commit 已由只读上游 cgit 确认存在于 for-7.5，见 §3） |
| G2 msg-style | `python3 kernel/upstream/scripts/msg-style-check.py <patch>` | **0** | **VERDICT: GREEN**；正文 7 行（不含 3 行 trailer）/ 最长行 82 列（`Fixes:` 行）/ 2 段 |
| G3 SoB | 首个 `---` 前 `grep -c '^Signed-off-by:'` | — | **1**（=1） |
| G4 ASCII | `LC_ALL=C grep -P '[^\x00-\x7F]' <patch> \| wc -l` | — | **0** 非 ASCII 行 |
| G5 mailinfo | `git mailinfo msg patch < <patch>` | **0** | 取到 Author `Qianhui Xu` / Email `xiaqinghuan@mail.ustc.edu.cn` / Subject 原样 / Date `Thu, 24 Dec 2026 09:10:00 +0800` |
| G6 git am --3way | 干净 worktree @ `bce179b6acdc`（v3 applied 状态），`git am --3way <patch>` | **0** | 1 commit 落地；before tree `1113c0a3494781281811f84b506680264011cd32` → after tree **`b592f67f9c3934aed14de8f85d8f0d3a1be9953b`**，与原 v4 分支 HEAD tree 逐字节相同；`aw88461.c` blob = `4aef2cb455c12f52847d19d81d09d7735607b341`；commit 正文无 tearline 下说明/披露残留（`git show` 已核） |
| G7 W=1 编译（复用现有配置） | `make O=/tmp/aw88461-v4-build ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- W=1 sound/soc/codecs/aw88461.o`（在 am 后 worktree 上） | **0** | `CC [M] sound/soc/codecs/aw88461.o`；日志 `warning:`/`error:` 命中 **0**；`.config` 含 `CONFIG_SND_SOC_AW88461=m` |

说明：本件只改 `sound/soc/codecs/aw88461.c` 1 行，binding/Kconfig 不动，未重跑 dt_binding_check；
编译只在本地 host 交叉编译（未上设备、未在平板上编译）。

## 5. 发送记录 / 未做

- **已发送**（用户 2026-12-24 会话批准）：SERIES_NAME `aw88461-followup-v4-20261224`；`send-gate` check/request/approve/send 全过，`Result: 250` 1/1；收件面 To `broonie@kernel.org` + Cc 10（同 v3）；
  - send-gate receipt：`device/reports/artifacts/send-gate/aw88461-v4-delta-20261224-20261224T044121Z.txt`；
  - 发送日志：`device/reports/artifacts/send-gate/logs/aw88461-v4-delta-20261224-sent-20261224T044129Z.txt`；
  - 频率门：同族/`linux-sound` 节奏窗口未到（v2 12-20、v3 12-22），按用户明确指令以 `--override-reason` 放行并写入 `kernel/upstream/versions/send-log-overrides.tsv` 审计；
  - lore 回读：`https://lore.kernel.org/all/20261224044129.2437022-1-xiaqinghuan@mail.ustc.edu.cn/`（t.mbox.gz HTTP 200）。
- 08/11 Low 提交信息项**不做**（已合入提交不可改，见 §2）。
- 未在真实上游 for-7.5 完整树跑 `git am`（本地无该对象包；已用上游只读 blob 哈希核对 pre-image
  与本地 v3 applied 树逐字相同，并在本地等价基线跑通 `git am --3way` rc=0）。
- 无 RSTN 板的 aw88461 路线：按用户 2026-12-24 裁定**整条删除、不计为待办**（无硬件；不再作为未上机项跟踪）。

## 6. 指针

- v3 实发/合入记录：`kernel/aw88461/audio/drafts/aw88461-v3-20261221/SENT.md`
- 原 v4 整包（2026-12-24 按用户指示删除，已作废）：~~`kernel/audio/drafts/aw88461-v4-20261223/`~~
- 本增量发送记录：`kernel/aw88461/audio/drafts/aw88461-v4-delta-20261224/SENT.md`
- 台账：`upstream/versions/upstream-watch.tsv` 的 `kernel-aw88461-v3` 行
