# lane a — 通信收尾（零外发，2026-12-06）

**判据**：`bash .pi/plans/<本轮>/gate.sh --lane a` rc=0（已跑：10 项 ok，`== gate rc=0 ==`）。
报告 = `reports/mail-comm-close-r29-20261206.md`；原始读数 = `out/mail-close-r29/`。

## 命令 → 原始读数

| 命令 | 读数 |
|---|---|
| `python3 scripts/mail-draft-check.py --self-test` | `PASS=11 FAIL=0`（`out/mail-close-r29/draft-check-selftest.txt`） |
| `python3 scripts/mail-draft-check.py out/mail-20261209/ping-0*.txt` | rc=0；4 封都 `kind=header-block`，RFC 5/10/7/9 收件人（改前是 `RFC 0` + SKIP） |
| `python3 scripts/mail-draft-check.py --quiet out/mail-*/*.txt patches/upstream/*/mail-body.txt` | 107 份：旧版 FAIL 14 → 新版 **FAIL 2**（两份真阳性 em dash）（`draft-check-history-diff.txt`） |
| `bash scripts/send-preflight.sh --series patches/upstream/aw88461-20261201-v3 --no-rcpt` | **rc=0**，`baseline_source: BASELINE.tsv tree_ref=torvalds@v7.4-rc4`，`VERDICT: OK`（`preflight-probe.txt`） |
| 同上，`--series patches/upstream/elden-dts-v10-delta-20261205` | rc=2，消息变成「tree_ref=qcom@for-next 别名 qcom 无本地克隆映射」（**故意**，真树无克隆） |
| 同上，`--series patches/upstream/sm8250-widgets-20261202`（对照） | rc=2「无 BASELINE.tsv」= 旧行为复现 |
| `git -C ~/elden-cache/src/geekidos-linux rev-parse <tag>:<path>` ×17 | 17/17 与补丁 `index <pre>..` 前缀相同（`out/mail-close-r29/baseline.tsv`） |
| `git diff --stat patches/upstream` | 3 件 `SEND.sh`，`5 insertions(+), 5 deletions(-)`，**全是 `TO=`/`CC=` 行**；另 7 个 `?? BASELINE.tsv` |

## 改了什么

1. `elden-dts…/SEND.sh:24` Cc 补 `abelvesa@kernel.org`；`m8-mdss…/SEND.sh:42` To 补 `freedreno`、`:44-45` 三个 `@oss` 地址改
   canonical + 补 Rob Clark；`aw88461…/SEND.sh:25` 删 `alsa-devel`。
2. 4 封 ping 里两处非规范地址：`ping-01:13` konrad→`konradybcio@kernel.org`；`ping-02` 删同人双投的 `dmitry.baryshkov@oss`（保留 `lumag@`）。
3. 7 份 `BASELINE.tsv`（battmgr / dpu-gamma / m4-camss / dwc3-v17 / aw88461 / m8-mdss / elden-dts）。
4. `scripts/mail-draft-check.py`：首部块回退 + 缺 To/Subject 判 FAIL + 发送器真模型 + `--self-test`（11 断言）。
5. 台账 `versions/send-log.tsv` **未动**；10 组 archive 事件按 28 轮裁定**暂不补记**（理由见报告 §5）。

## 回滚

`git checkout -- patches/upstream/{aw88461-20261201-v3,elden-dts-v10-delta-20261205,m8-mdss-v6-20261202}/SEND.sh scripts/mail-draft-check.py`；
`rm` 7 份 `patches/upstream/*/BASELINE.tsv`；两份草稿在 `.gitignore`（`/out/*`）里，按报告 §8 的文本改回。

## 未做 / 交父代理

`send-preflight.sh:72` 的 `BASE_TAGS` 默认仍是 v7.3.6（`tree_ref` 的 tag 不参与解析）；`m8-mdss SEND.sh:11-14` 注释已过时；
`aw88461 README` 写 rc3 而实测 rc4；`mail-rcpt-dedup.py` 对多行 `CC=` 只看第一行。
另：探针产生 1 份 receipt `reports/artifacts/send-preflight/aw88461-20261201-v3-20261206T034230Z.txt`（`--no-rcpt`，0 个 `RCPT TO`）。
