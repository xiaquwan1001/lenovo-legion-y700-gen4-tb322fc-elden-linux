# T82 三枚 binding 补丁投递报告（2026-12-02）

> 投递包与台账 = `out/mail-20261202/`（SENT.md = 逐封 MID/收件人/门禁/归档读数；本文件 = 门禁原始证据 + 裁决留痕）。

## 0. 授权链

- 对象 = `patches/upstream/board-dts-conformance-20261201/000{1,2,3}-*.patch`；该目录**零改动**（硬约束），投出件 = `out/mail-20261202/patches/`（原件留 `orig/`）。
- 冲突上报：三枚无 AI 披露 vs 外发三前提 ⇒ Supervisor 裁决 **A 案**：tearline 下追加披露、diff 本体逐字节不动、原件留证、改后三门复跑。落点细节与一处措辞微调（cover letter → send report，因本系列无 cover letter）见 `out/mail-20261202/SENT.md` §0。

## 1. 门禁原始输出（改后件；改前件同三门也全绿）

Worktree = `/tmp/t82send/wt`（`git worktree add` @ `41f5cbb1b` pristine linux-7.3.6，干净）。

```
① git apply --check：000{1,2,3} → 3/3 rc=0
② perl scripts/checkpatch.pl --no-tree --strict --no-signoff - < patch   # stdin，PITFALLS #725
   3/3 → "has no obvious style problems and is ready for submission."
③ make O=/tmp/t82send/obj dt_binding_check DT_SCHEMA_FILES=<yaml>（三份各自单跑）
   pci/qcom,pcie-sm8550 rc=0；leds/qcom,spmi-flash-led rc=0；sound/qcom,sm8250 rc=0
   （每份都走到 DTEX + DTC [C] example.dtb = example 编译通过）
```

## 2. 发送（USTC smtp；`bash out/mail-20261202/SEND.sh --yes`）

- 凭据预检：smtpserver=smtp.ustc.edu.cn、smtpuser=xiaqinghuan@mail.ustc.edu.cn、keyring 取密码 ✓（PITFALLS #803 判据）。
- dry-run：3/3 rc=0，RCPT/Subject/MID 与实发一致（`out/mail-20261202/logs/dry-run-*.txt`）。
- 实发：**3/3 `Result: 250`，rc=0**；逐封 MID 与 Result 见 `out/mail-20261202/SENT.md` §2（`logs/sent-*.txt` 原始输出）。

## 3. 归档复核

- 0001：lore 全文取回，spf/dkim/dmarc 全 pass，含披露块 ✓。
- 0002/0003：lore 被 Anubis 挡（curl 403；headless Firefox 多次重试不过 PoW）；patchwork API 四项目窗 15 min 内未索引。如实记「未复核」，补核路径写在 SENT.md §3。

## 4. 系列判定

三枚 = **独立单件，无 cover letter**（pci / leds / sound 维护者集零重叠，见 SENT.md §0 理由）。Subject 保留草案的 `[PATCH N/3]`（改标题 = 改内容，超出 A 案授权）。

## 5. 收尾

- 写入面 = `out/mail-20261202/**`（orig/ patches/ logs/ SEND.sh SENT.md）+ 本报告；`TASKS/`、`INDEX.md`、上游补丁目录零改动。
- `/tmp/t82send/`（wt/obj/日志）用完即删；worktree `git worktree remove`。
- 残留风险与后续补核项：SENT.md §4。
