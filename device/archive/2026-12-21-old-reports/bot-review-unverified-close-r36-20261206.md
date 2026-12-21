# 机器人评审「未核」收口（第三十六轮，2026-12-06）：33 → 20，另把 10 条「未投递」从「未核」里摘出来

## 0. 结论行

| 指标 | 改前 | 改后 |
|---|---|---|
| **真·未核**（判据没成立） | **33** | **20** |
| 其中「自述没投过」被误记成未核 | 19（混在 33 里） | **0**（单独成桶：**未投递 10**，其余 9 条另有 MID/自述变化） |
| 类别 A：真发记录在目录里但读不到 | 6 | **0**（`40-sent.txt` / `-sent.patch` / 全角冒号 MID 三种形态都修了） |
| 未处理机器人结论 | 0 | **0**（本轮新增的 2 条 Medium/Low 已判 true-fixed，见 §3） |
| `--self-test` | 77/77 | **81/81**（+4 条，含变异对照） |

复现：`timeout -k 20 900 python3 scripts/bot-review-check.py --series-dir patches/upstream --cache-ttl 1800`
现态一行：`70 个目标，未核 20，未投递 10（自述没投过，不计入未核），机器人结论 123 条（未处理 0：High 0 / Medium 0 / Low 0）`，
`exit=2` = 那 20 条未核（**不再被 10 条「未投递」污染**）。

## 1. 三处判据修复（都在 `scripts/bot-review-check.py`）

1. **来源 1 的文件名形态放宽**（类 A 根因）：旧代码只认 `logs/sent-*.txt`。实测还有
   `40-sent.txt`（流水号前缀，在系列根目录）、`0001-v2-sent.patch`（发送日志被存成 .patch 名）、`logs/40-sent.txt`。
   现按形态正则收集（`^sent-` / `[0-9-]sent.` / `[-_]sent.`，大小写不敏感），并对同一份记录再跑一遍
   `SENT_MID_RE`（兼容裸 MID，不要求 `Message-ID:` 前缀）。
2. **来源 2 的手记 MID 形态放宽**（类 A 另一半）：旧正则只认 `<2026…-1-…@mail.ustc.edu.cn>`。
   实测 `m1-pas-dtbfw-20261027/SENT.md` 写的是 `- Message-ID：\`20261027132944.242550-1-…\``（**全角冒号 + 裸串**）⇒ 读不到。
   改用 `SENT_MID_RE`（两种形态都吃）。
3. **新增「未投递」桶**（类 B 语义修正）：读系列目录顶层 `README.md`/`SEND.md`/`SENT.md`/`SEND.sh`/`GATES.md`，
   命中 `未投递` / `未外发` / `未发出` / `DRAFT ONLY` / `不可单独投` / `冻结` / `只备料` / `SEND.sh exit 99` 即判**未投递**，
   打印成独立一行、**不进 `unverified`**（因此不把退出码抬成 2），并在小结里单列计数。
   **不读 `logs/`**（日志里「未投递」多是历史对比句，会误判）；**只有「一条 MID 都取不到」时才启用**这条判定
   （有真发记录的系列永远走 MID 路径，不会被自述洗掉）。

## 2. 判据自证（新增 4 条 + 变异对照）

```
变异9 自述「未投递」⇒ 记未投递、不算未核（不进 rc=2 判据）        PASS
变异9 未投递时 rc 不为 2（语义 = 既定事实，不是判据缺证据）        PASS
变异9 类A 文件名形态（40-sent.txt）能读出 MID                     PASS
变异9 反例：既无 MID 也无自述 ⇒ 仍记未核（口径没放宽）             PASS
```
**变异对照（命令行实测）**：把 `if _decl:` 改成 `if False and _decl:` ⇒ `79/81`，
恰好红在「未投递不算未核」与「rc 不为 2」两条 ⇒ 这条判据不是摆设。

## 3. 顺带清掉的 2 条新增未处理（`m8-mdss-v5-20261114`）

覆盖面一补上，mdss v5 的两条老结论浮出来（之前从没扫到这个系列的这批 mid）：

| key | 评级 | 判 | 依据 |
|---|---|---|---|
| `1fe4c83996fc6601` | Low | **true-fixed** | v6 把 binding 描述改成 `MDSS core INT2 interrupt controller reset`（`patches/upstream/m8-mdss-v6-20261202/`） |
| `48e4339d69c39917` | Medium | **true-fixed** | v6 在 `sm8750.dtsi` 里把第二个 reset 换成 `DISP_CC_MDSS_CORE_INT2_BCR` 并补说明（同上） |

两条都已 `--record` 登记 ⇒ 未处理回到 **0**。

## 4. 残余 20 条「未核」= 下一轮的唯一入口（类别 C）

这 20 条共同点：**系列目录里既没有可读 MID，也没有「没投过」的自述**。分两种，需要逐条现查（lore `?q=` 或 `out/` 精确匹配）：

- **(a) 有候选但归属被 judge-c 拒**（疑似投过、但 lore 取不到线程 / 负缓存未过期）：
  `camss-icc-20261031`、`elden-dts-v10-delta-20261205`、`m6-b5-v2-20261102`、`wcn7861-bt-v3-20261205`
- **(b) 一条候选都没有**：
  `ath12k-bdf-20261201`、`camss-drop-contiguous-20261113`、`charger-icl-20261125`、`dispcc-reset-v2-20261113`、
  `iris-rc5-20261130`、`m-gic-its-claim-20261024`、`m3-1-v5-dt-resend-20261102`、`m3-4-2026-10-13`、
  `phoc-im-keyboard-grab-2026-10-18`、`v4l2-compliance-iris-20261127`、`wayland-navigation-intent-20261129`、
  `wcn7861-bt-binding-20261204`、`wcn7861-bt-driver-20261205`、`wl2868c-driver-20261028`、
  `wcn7861-bt-v3`/`v4`（v4 已判未投递）

下一轮做法：对这 20 条**逐条**用 lore `?q="<Subject 片段>"` 现查（每轮 ≤10 次请求，串行），
查到 ⇒ 补 `logs/sent-*.txt`（一行 `Message-ID:`）或写进 `versions/bot-review-sent-mids.tsv`；
查不到 ⇒ 在该系列 `README.md` 里补一句「未投递（<日期> 核查）」，让工具下次自动归类。

## 5. 未做 / 边界

- 没有对 20 条做外部查询（本轮只修工具口径 + 已落盘证据复算），所以**没有一条被我凭猜测标成「投过」**。
- 30 时间盒内没跑「逐系列精确匹配 out/」（一次全库 grep 超时 ⇒ 该做法不可用，下轮按 Subject 精确串查）。
