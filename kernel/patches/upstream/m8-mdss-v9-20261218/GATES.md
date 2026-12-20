# M8 mdss v9 —— 门读数摘要（2026-12-18）

**状态：备料，未外发，待发/待批（最早 2026-12-20T04:32Z）。未 request/approve/send。**

| 门 | 命令/入口 | 读数 |
|---|---|---|
| G1 apply（msm-next） | `git -C ~/elden-cache/src/msm-next-probe apply --check` 累积 ×3（base `b1aa862`） | 1/3、2/3、3/3 全 `[ok]` |
| G2 claim | `scripts/patch-claim-check.sh --patch <枚> --tree …/msm-next-probe` | cover/0001/0002/0003 全 `[ok] rc=0` |
| G3 checkpatch `--no-tree --strict` | msm-next `scripts/checkpatch.pl` stdin | 1/3、2/3、3/3 全 `[ok] 无 ERROR` |
| G5 msg-style | `scripts/msg-style-check.py patches/upstream/m8-mdss-v9-20261218/` | 4/4 OK → `VERDICT: GREEN`（正文：cover 17 行 / 1/3 14 / 2/3 11 / 3/3 20；最长 74 列） |
| dt meta | `dt-doc-validate -u <31 binding files>`（msm-next v9 工作树） | **rc=0，0 字节** |
| dt 数据层/负控 | 沿用 r108 全套 dt_binding_check 读数；新增 sm7250 仅同形态 `maxItems: 1` | 本轮未重跑全套（稀疏树只含 msm 路径）；sm7250 规则与已测 28 个平台同形态 |
| G6 订阅 | `scripts/mail-sub-check.py --preflight patches/upstream/m8-mdss-v9-20261218` | `[ok]` 全 confirmed/not-needed；**注：G6 只读 SEND.sh（现为 shim）对 SEND.conf 面无效**，列表订阅沿用 v8 实发前读数 |
| G8 频率 | preflight 直跑无 `--send-sh` ⇒ `[warn] rc=2` 未判定；发信日走 `send-gate.sh check` | **今天必红**：v8 同族 12-18T04:32Z 实发，间隔 ≥2 天；最早 12-20T04:32Z |
| G9 upstream-clean | 只 warn（必填叙述项缺项；与 v8 同基线，不判红） | warn 10 条（见 receipt 行 142；cover 3 + 1/3 3 + 2/3 3 + 3/3 1） |
| 预检总判 | `scripts/send/preflight.sh --tree ~/elden-cache/src/msm-next-probe --base b1aa862 --no-rcpt` | **`VERDICT: OK` / `PREFLIGHT_OK`**，receipt `reports/artifacts/send-preflight/m8-mdss-v9-20261218-20261218T055716Z.txt` |

未做：未 `request/approve/send`；未改已发 v8 冻结件/`SENT.md`；未回帖 sashiko 线程；未上机实测。
