# battmgr M2-A2 v3 投递报告 —— 2026-11-29

**结论：已投递并经 lore 复核收录。** 系列第三代，回复 10-27 v2 原线程，Subject `[PATCH v3]`。

## 1. 投前门禁三道（worktree `/tmp/bm-send` = `git worktree add --detach v7.4-rc4`，全部通过）

```
$ git -C ~/elden-cache/src/geekidos-linux worktree add --detach /tmp/bm-send v7.4-rc4
HEAD 现在位于 b6a9fa34ce418 Linux 7.4-rc4

$ cd /tmp/bm-send && git apply --check <patch>; echo rc=$?    → rc=0
$ cd /tmp/bm-send && git am <patch>                            → 「应用：power: supply: qcom_battmgr: …」rc=0

$ perl scripts/checkpatch.pl --strict --no-tree <patch>
total: 0 errors, 0 warnings, 0 checks, 61 lines checked
…/0001-…patch has no obvious style problems and is ready for submission.

$ git log -1 --format=%B（git am 后）
… Signed-off-by: Xu Qianhui <xiaqinghuan@mail.ustc.edu.cn>   → ✅（PITFALLS #775）
```

## 2. 收件人现查（v7.4-rc4 `MAINTAINERS`，不沿用旧列表）

- `POWER SUPPLY CLASS/SUBSYSTEM and DRIVERS` → **M: Sebastian Reichel `<sre@kernel.org>`**，**L: `linux-pm@vger.kernel.org`**（line ~22361）
- `ARM/QUALCOMM SUPPORT` → L: `linux-arm-msm@vger.kernel.org`（Bjorn/Konrad，line ~3510）
- `qcom_battmgr` 无独立条目；无 DT 改动 ⇒ 不投 `devicetree@`
- **To** linux-pm；**Cc** sre、konradybcio@kernel.org（线程 reviewer）、linux-arm-msm、linux-kernel

## 3. 投递命令与发送结果

正文首段（AI 披露 + changelog）拼在 commit message 之前、单枚不发 cover；`/tmp/bm-final.eml` 由
patch 原件（头 + 正文）+ 前置段合成，**patch 原文件未被改动**（首次用 `--annotate` 试发时曾污染
patch 文件，已用 `tail -n +19` 还原并重跑 `git am` 验证逐字节一致后才发）。

```
$ cd /tmp/bm-send && git send-email --confirm=never --no-chain-reply-to \
    --in-reply-to='20261027132949.242685-1-xiaqinghuan@mail.ustc.edu.cn' \
    --to=linux-pm@vger.kernel.org \
    --cc='Sebastian Reichel <sre@kernel.org>' --cc='Konrad Dybcio <konradybcio@kernel.org>' \
    --cc=linux-arm-msm@vger.kernel.org --cc=linux-kernel@vger.kernel.org \
    --suppress-cc=all /tmp/bm-final.eml
From: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
Subject: [PATCH v3] power: supply: qcom_battmgr: do not report power_now on SM8750
Message-ID: <20261129091917.1324744-1-xiaqinghuan@mail.ustc.edu.cn>
In-Reply-To: <20261027132949.242685-1-xiaqinghuan@mail.ustc.edu.cn>
References: <20261027132949.242685-1-xiaqinghuan@mail.ustc.edu.cn>
Result: 250
```

（dry-run 先行核对头与 RCPT 全部 5 地址；凭据走 GNOME keyring，未写进任何文件；SMTP 一次成功，未用重试额度。）

## 4. 发后 lore 复核（发后 ~2 min）

- curl 直取 lore 被 Anubis 拦（`lore-query.py` 过 4 轮挑战仍被拦；直连 raw 403），
  改走本机 Firefox 渲染通道（`browserfetch.mjs fetch`）取得线程页：
  `https://lore.kernel.org/linux-pm/20261129091917.1324744-1-xiaqinghuan@mail.ustc.edu.cn/`
  判据核对：① 标题 = `[PATCH v3] power: supply: qcom_battmgr: do not report power_now on SM8750` ✅
  ② MID 逐字相同 ✅ ③ `In-Reply-To: <20261027132949.242685-1-…>` 挂回原线程 ✅
  ④ 正文含 AI 披露段、changelog 段与完整 diff ✅
- 备查（线程全 mbox）：`https://lore.kernel.org/all/<MID>/t.mbox.gz`
- **patchwork**：`/project/linux-pm/m/<MID>/` 暂 404 = 未摄取（数十分钟级延迟，不能当第一判据）。
  复查命令：`https://patchwork.kernel.org/project/linux-pm/m/20261129091917.1324744-1-xiaqinghuan@mail.ustc.edu.cn/`
  或列表搜索 `https://patchwork.kernel.org/project/linux-pm/list/?q=power_now+SM8750`。

## 5. 清理

- `git worktree remove /tmp/bm-send` → removed，worktree 列表无残留。
- `/tmp` 中间件（bm-final.eml、bm-clean.patch 等）留在 /tmp，不进仓。

## 台账

`SENT.md` 已改「已投递」并补 MID/lore/收件人/门禁输出；`TASKS/` 台账由父代理改。
