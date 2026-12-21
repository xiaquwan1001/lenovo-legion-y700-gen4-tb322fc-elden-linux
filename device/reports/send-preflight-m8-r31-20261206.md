# m8-mdss v6 系列投递预检复跑（第三十一轮 lane B）

- 轮次：2026-12-06 第三十一轮 lane B（纯主机；**零外发**，未开 SMTP，未跑 SEND.sh）
- 触发：第三十轮交接「通信余项 = m8-mdss 真树克隆后重跑 `send-preflight.sh --series`」
- 目标系列：`patches/upstream/m8-mdss-v6-20261202/`（cover + 1/3~3/3；BASELINE.tsv 写 `torvalds@v7.3-rc7`）
- 基线树：`PRISTINE_SRC=/home/xuqianhui/elden-cache/src/geekidos-linux`（blobless，`mainline` = torvalds/linux）

## 0. 结论行

1. **裸跑 = FAIL，唯一红门是 G5（msg-style）**：`PREFLIGHT_FAIL m8-mdss-v6-20261202 20261206T052931Z`，判红项 `RED: 段落 4 > 3`（只在 0003 上）。
2. **带既有豁免跑 = 全绿**：`--allow-verbose="3/3 与 v5 逐字相同、三条 Reviewed-by 保留；四段 message 为逐条回应 reviewer 的既有文本（2026-12-02 v6 投递时同一豁免）"` ⇒ `VERDICT: OK`，`PREFLIGHT_OK m8-mdss-v6-20261202 20261206T052942Z`。
3. G1/G2/G3/G6 全部绿：三枚 `git apply --check` 累积 0 冲突、`patch-claim-check` rc=0、checkpatch `0 errors`、列表订阅全 `confirmed/not-needed`。
4. 基线 tag 与 BASELINE.tsv 写的 `v7.3-rc7` 不同（脚本按 `BASE_TAGS="v7.3.6-base v7.3.6"` 解析到 **v7.3.6**），**但四个 pre-image blob 在两个 tag 上逐字相同**（下表），因此 G1/G2 的结论不受影响。
5. G8（send-rate）两次都 rc=2 未判定：[warn] 不计入 verdict（`--from-send-sh` 时脚本报「没有收件人可判」），与既有行为一致，未深挖。

## 1. receipt

```
reports/artifacts/send-preflight/m8-mdss-v6-20261202-20261206T052931Z.txt   (FAIL, G5)
reports/artifacts/send-preflight/m8-mdss-v6-20261202-20261206T052942Z.txt   (OK, 带豁免)
```

复跑命令：
```sh
bash scripts/send-preflight.sh --series patches/upstream/m8-mdss-v6-20261202 --no-rcpt
bash scripts/send-preflight.sh --series patches/upstream/m8-mdss-v6-20261202 --no-rcpt \
  --allow-verbose="3/3 与 v5 逐字相同、三条 Reviewed-by 保留；四段 message 为逐条回应 reviewer 的既有文本（2026-12-02 v6 投递时同一豁免）"
```

## 2. 基线等价性（为什么「真树」用 v7.3.6 也不改变结论）

```
$ git -C ~/elden-cache/src/geekidos-linux rev-parse v7.3-rc7:<file>  v7.3.6:<file>
c6305a6e033467b9a089d16aad27128f49427e78  mdss-common.yaml          （两 tag 相同）
46dc0d28da29a84c40b809d693e7f988edb41495  qcom,sm8750-mdss.yaml     （两 tag 相同）
9087c4b290dba55822dbbce3b14d868e9f5790a7  msm_mdss.c                （两 tag 相同）
dd738d13df8e04b0302c4b4d7ab21e318a9560a0  sm8750.dtsi               （两 tag 相同）
```
与 `patches/upstream/m8-mdss-v6-20261202/BASELINE.tsv` 的四行 pre-image sha 逐个相同。

## 3. G5 红项的处置

`0003-arm64-dts-qcom-sm8750-describe-the-second-MDSS-block-reset.patch` 的正文 4 段 > 3 段落阈值。该文本 = v5 已投的同一文本（diff 逐字未变、三条 Reviewed-by 在），2026-12-02 v6 投递时就用同一 `--allow-verbose` 豁免。本轮**不改文本**：改 message 会破坏与已投 v5/v6 的逐字一致（reviewer 手里的版本），属重投面决策，需用户/父代理裁定。

## 4. 边界

- 未跑 `SEND.sh`、未连 SMTP、未用 `--approve`；`--no-rcpt` 跳过逐收件人 RCPT 预检。
- 未改 `patches/upstream/m8-mdss-v6-20261202/**` 任何文件、未改 `versions/send-log.tsv`（G8 backfill 为 dry-run）。
