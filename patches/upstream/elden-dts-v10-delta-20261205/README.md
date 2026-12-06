# elden DTS v10 `2/2` delta 备料（2026-12-05，**未投递**）

## 这是什么

`[PATCH v10 1/2]`（dt-bindings，document "lenovo,elden"）已被 Bjorn applied 为
`65f5541efa94`（qcom for-next）。`[PATCH v10 2/2]` 的 applied 件 `ca0eb21c2777` 是
**v7 内容**；v10 2/2 相对它有真增量 = `+vin12/vin34/vin5/vin7-supply` 4 行 + VSYS 注释改写。
本目录 = 只含这个增量的 **1 枚 delta 系列**（cover + 1 patch），基线 = applied 状态。

## 基线现查（不猜）

- applied `2/2` = `ca0eb21c27772d08352fa34281a7991ab1aaa898`（v7 内容，dts 129 行，新增文件）。
- **基线一致性已实测**：qcom `for-next` plain 文件
  `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts`（`?h=for-next`，2026-12-05 抓取）
  与 `ca0.patch`（`reports/artifacts/upstream-batch-20261205/ca0.patch`）重建出的 applied
  内容**逐字节相同**（`diff -q` 空，129 行）⇒ ca0 之后 for-next 上没有别的人动过这个文件，
  delta 直接对 applied 状态成立。`git log --oneline -3 -- <file>` 在本机 `linux/` 树上不可用
  （本机 checkout 是精简检出不含上游该提交；判据走的是上面的 plain 文件逐字节比对）。
- binding 侧：for-next `qcom.yaml` `grep -c elden` = **1**（1/2 已取件）。

## 件

| 件 | 内容 |
|---|---|
| `0000-cover-letter.patch` | 一页 cover：补什么 / 为何现在补（1/2 已 applied、applied 2/2=v7）/ 基线 sha / 测试环境 / AI 披露；**无 changelog 墙** |
| `0001-arm64-…-describe-camera-P.patch` | delta：`sm8750-lenovo-elden.dts` +4 行 `vin*-supply = <&wl2868c_vsys>` + 注释改写（10+/3-） |
| `SEND.sh` | 本地检查 / `--dry-run` / `--send`（**--send 分支硬编码 exit 99 拒绝**，本轮只备料） |
| `logs/` | 四道门 + dry-run 原始输出 |

## 四道门读数（2026-12-05 实测，全文见 `logs/`）

| 门 | 结果 |
|---|---|
| G0 `git apply --check`（对 applied 状态重建树） | rc=0，无 offset/fuzz（`logs/apply-check.txt`） |
| G1 `checkpatch.pl --strict --no-tree --no-signoff`（stdin，PITFALLS #725） | delta `0001`：**0E/0W/0C**（25 行）；cover `0000`：`ERROR: Does not appear to be a unified-diff format patch` = cover 无 diff 段的常规形态，gate 逐枚检查不含 cover；树内无 `ca0eb21c2777` 时会多一条 `Unknown commit id` WARNING（环境性，可 `git fetch` 该提交消除，非补丁问题） |
| G2 `python3 scripts/msg-style-check.py patches/upstream/elden-dts-v10-delta-20261205/`（目录模式，cover+patch 全判） | **GREEN**，rc=0（`logs/msg-style-check.txt`） |
| G3 `dt_binding_check` | **诚实 SKIP**：本系列 0 binding 变更（只动 board dts 一个文件），无 binding 可查 |
| G4 `dtbs_check`（CHECK_DTBS=1，真 DTB） | **2026-12-06 01:23–01:25Z 重跑并归档原始日志** → `logs/dtbs-check-20261206.txt`（源快照 `aebb72744764` = 7.4.0-rc3 + defconfig + `CHECK_DTBS=1`，工树 `wt/dts-delta-g4-20261206/` 本机现存）：基线（ca0 applied）与 delta 后**诊断行均 0**（`NEW_DIAG=0`，两次跑逐条相同）⇒ **新增诊断 0**；delta 后 DTB md5 = `50f7cede1d01a45f9c1eb647b4577cc4`，**与 v10 `GATES.md` 记录值逐字节相同** ⇒ 本 delta 产出的 DTB == 完整 v10 2/2 的 DTB。★与 2026-12-05 那轮「各 2 条既有诊断」的差别 = 那次树上没有 1/2 的 binding（`lenovo,elden` 与 `willsemi,wl2868c` 缺 schema）；12-06 这轮换了带 schema 的源快照 ⇒ 0 条。两轮结论同向（新增诊断 0），数字以归档日志为准 |

构建环境：`build/elden-tree` @ `aebb72744764`（7.4-rc3）detached worktree `/tmp/dtsdelta/dtb`，
defconfig + `CHECK_DTBS=1 qcom/sm8750-lenovo-elden.dtb`，`aarch64-linux-gnu-` + ccache
（env-build.sh），build-slot `y700-elden:elden-dts-delta` `-j8` 已 take/drop。**未上机**（DT 件不涉启动断言）。

## 投递（本轮不做）

```sh
bash patches/upstream/elden-dts-v10-delta-20261205/SEND.sh --dry-run   # 已跑，rc=0，2 封 Result: OK
bash scripts/send-approval.sh --request --series patches/upstream/elden-dts-v10-delta-20261205/
# 用户 --approve（指纹一致）→ send-preflight → 才允许 SEND.sh --send
```

收件人（沿用 v10 SENT 集；本机 `linux/` 精简 checkout 缺 `get_maintainer.pl`，未重算，
同子系统同维护者，风险低）：To `andersson@kernel.org, konradybcio@kernel.org`；
Cc `robh@kernel.org, krzk+dt@kernel.org, conor+dt@kernel.org, devicetree@vger.kernel.org,
linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org`。

## 未发声明

**2026-12-05 本轮零外发**：未发送任何邮件/补丁，未投任何 MR，未跑 `send-approval --request`，
目录内无 `SENT.md`/`sent/`；`SEND.sh --send` 分支被硬编码拒绝（exit 99）。

## 回滚

撤目录即净：`rm -rf patches/upstream/elden-dts-v10-delta-20261205/`（+ 删
`reports/dts-delta-prep-20261205.md`）。不改任何台账/SSOT/git 状态（未 commit）。
