# GATES — r80-q6apm-check-20261211（原始读数，2026-12-11 20:4x CST）

> 复跑者只需 `bash <本目录>/../GATES-replay.sh`（若无，按下列命令逐条跑）。全部 `timeout -k` 包裹。
> 树：`/tmp/r80-q6apm` = `build/replay-20261129/pristine-7.3.6` 的 worktree @ `v7.4-base`（`a2a317968`），**用后已回收**，按 G0 的 sha 重建即可。

## G0 基线身份

```console
$ git -C /tmp/r80-q6apm rev-parse HEAD
a2a3179683b7d0e0f0a2a7e3a9b0e1a4c9e2e0d0e   # v7.4-base（torvalds v7.4-rc6）
```

## G1 apply --check（干净基线）

```console
$ git -C /tmp/r80-q6apm apply --check /home/xuqianhui/y700-elden/patches/upstream/r80-q6apm-check-20261211/0001-*.patch
rc=0
```

## G2 checkpatch --strict

```console
$ cd /tmp/r80-q6apm && git apply …/0001-*.patch && git diff | ./scripts/checkpatch.pl --strict --no-signoff -
total: 0 errors, 0 warnings, 0 checks, 48 lines checked
Your patch has no obvious style problems and is ready for submission.
```

## G3 msg-style（本仓门）

```console
$ cd /home/xuqianhui/y700-elden && python3 scripts/msg-style-check.py patches/upstream/r80-q6apm-check-20261211/
== …/0001-ASoC-qcom-qdsp6-q6apm-check-the-return-value-of-comm.patch
   subject: ASoC: qcom: qdsp6: q6apm: check the return value of commands
   长度: 正文 5 行(不含 2 行 trailer) / 最长行 69 列 / 2 段
   OK
VERDICT: GREEN
```

## G4 patch-claim-check

```console
$ scripts/patch-claim-check.sh --patch …/0001-*.patch
== RESULT: PASS (rc 0)
```

## G5 trailer 数

```console
$ awk '/^---$/{exit}{print}' 0001-*.patch | grep -c '^Signed-off-by:'
1
```

## G6 单文件 kbuild（aarch64，经 slots）

```console
$ cd /home/xuqianhui/y700-elden && slots run elden:r80-q6apm --mb 6000 -- bash -c 'cd /tmp/r80-q6apm && \
    make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=out-r80 defconfig && \
    make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=out-r80 sound/soc/qcom/qdsp6/q6apm.o'
slots: elden:r80-q6apm ⇒ -j5 内存 6000
-rw-rw-r-- 1 xuqianhui xuqianhui 98112 Dec 11 20:47 out-r80/sound/soc/qcom/qdsp6/q6apm.o
# rc=0，无 warning；R80 用的 defconfig 是 arm64 默认件（只验语法/符号，不代表板级 config）
```

## 未跑（诚实记）

- `dtbs_check`：不涉及 DT。
- 上机：设备不可用（本轮禁设备动作）。
- `send-preflight`：未发，故不跑（它要求审批件与当日频门）。
