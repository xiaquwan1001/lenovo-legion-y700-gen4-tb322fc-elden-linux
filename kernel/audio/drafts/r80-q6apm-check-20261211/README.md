# r80-q6apm-check-20261211 — `ASoC: qcom: qdsp6: q6apm: check the return value of commands`

> 2026-12-11 第八十轮 lane A 的备料件（子代理两次断线，**本 directory 由 L0 亲自补做**；判定与查重沿用 lane A 的
> `out/kernel-converge-r80/upstream-candidates.tsv` 与 `reports/kernel-priv-converge-r80-20261211.md` §2.1）。
> **未外发**：无 SENT.md；实发前必须过唯一入口 `scripts/send-gate.sh`（`--series patches/upstream/r80-q6apm-check-20261211`：`check` → `request` → `approve` → `send --dry-run` → `send`，含 G1–G8 与频门/风格门）。

## 0 一件一句话

`q6apm_send_cmd_sync()` 有返回值，但 `q6apm_get_audioreach_graph()` 与 `q6apm_get_apm_state()` 都丢弃它：
前者在发送失败时把**半初始化的 graph 留在 IDR** 里并照样返回句柄，后者让 `q6apm_is_adsp_ready()`
把负错误隐式转成 `true`（"ready"）。本件把错误传上去，失败时回滚 graph 分配，并只把 `state > 0` 视为 ready。

## 1 文件

| # | 文件 | 改动 | 行数 |
|---|---|---|---|
| 0001 | `sound/soc/qcom/qdsp6/q6apm.c` | 三处：graph 打开失败回滚（`idr_remove` + `kfree` + `ERR_PTR`）、`get_apm_state` 传错误、`is_adsp_ready` 判 `> 0` | 15+/4− |

## 2 基线

- `BASELINE` = **`v7.4-base`** = `a2a317968`（= torvalds `v7.4-rc6` `292ac9b69` 的 pristine 导入），
  取数树 = `build/replay-20261129/pristine-7.3.6` 的 worktree（detached，**用后已回收**）；重建：
  `git -C build/replay-20261129/pristine-7.3.6 worktree add /tmp/r80-q6apm v7.4-base --detach`。
- 本件**不是**本地树的逐字导出：本地 `~/elden-cache/wt/lts-74` 的同文件（`be88d7cf7` elden 0008/13）里
  还含板级 `audioreach_set_apm_src_port()`（SM8750 固件只答 downstream client port，属永久本地）与排版改动，
  两者都**已剔除**，只留三处通用错误处理。

## 3 门读数（原始）

```console
$ git -C /tmp/r80-q6apm apply --check …/0001-*.patch          # 基线 v7.4-base 干净
apply_check_rc=0

$ git apply …/0001-*.patch && git diff | ./scripts/checkpatch.pl --strict --no-signoff -
total: 0 errors, 0 warnings, 0 checks, 48 lines checked
Your patch has no obvious style problems and is ready for submission.

$ python3 scripts/msg-style-check.py patches/upstream/r80-q6apm-check-20261211/
   subject: ASoC: qcom: qdsp6: q6apm: check the return value of commands
   长度: 正文 5 行(不含 2 行 trailer) / 最长行 69 列 / 2 段
   OK
VERDICT: GREEN

$ scripts/patch-claim-check.sh --patch …/0001-*.patch
== RESULT: PASS (rc 0)

$ slots run elden:r80-q6apm --mb 6000 -- make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- \
    O=out-r80 sound/soc/qcom/qdsp6/q6apm.o
-rw-rw-r-- 1 xuqianhui xuqianhui 98112 Dec 11 20:47 out-r80/sound/soc/qcom/qdsp6/q6apm.o   # rc=0
```

trailer 检查（`awk '/^---$/{exit}{print}' 0001-*.patch | grep -c '^Signed-off-by:'`）= **1**。

## 4 查重（2026-12-11 现查）

- **torvalds master 仍未修**：`q6apm.c:92` / `:152` 仍是裸 `q6apm_send_cmd_sync(...)`（`git.kernel.org/plain/...` 现取，
  HTTP 200），`:157` `q6apm_is_adsp_ready()` 仍直接 `return q6apm_get_apm_state(g_apm);`。
- **patchwork**：lane A 已扫 `q6apm` 关键词（`out/kernel-converge-r80/` 的证据列与 `pw3-*q6apm.json` 8 条），
  命中的是 q6apm-dai 关闭图/格式/IOMMU 等其他题目，**无同修法**；`handled-elsewhere` 3 条也不是本函数。
- **本地台账**：`versions/kernel-local-ledger.tsv` §2 该行（`send_cmd_sync 返回值检查`）本轮 note 已按
  `reports/kernel-priv-converge-r80-20261211.md` §2.1 收紧：真差在**调用点**，不是 `audioreach_send_cmd_sync()` 函数体
  （函数体的 `if (rc < 0) goto err;` 上游 7.3.6 起就有）。

## 5 未做（必须写清）

1. **未上机**：设备本轮不可用（禁 ssh/adb/fastboot）。行为面影响 = 失败路径多一次回滚 + `is_adsp_ready` 更严；
   `lts-74` 上的等价代码已在 vk205 冷启验证（音频卡注册 + `pw-play` rc=0，`reports/s2-74-device-20261211.md`），
   但**不是这一枚补丁**的独立上机证据。
2. **未发**：无 SENT.md；投递要过唯一入口 `scripts/send-gate.sh`（`--series patches/upstream/r80-q6apm-check-20261211`：`check` → `request` → `approve` → `status` → `send --dry-run` → `send`；G1–G8，含频门与风格门）且当日独占。旧入口 `send-preflight.sh` / `send-approval.sh` 已由 `send-gate.sh` 取代。
3. **未拆系列**：单枚独立成件；若维护者要求与 `q6apm-dai` 面合并再议（不预设）。

## 6 退役条件

上游收下同形改动并抬到该基线后，从 `versions/kernel-local-ledger.tsv` §2 删行（本地树随之回到 pristine 语义）。
