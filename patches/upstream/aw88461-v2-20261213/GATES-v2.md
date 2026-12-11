# aw88461-v2-20261213 门禁账（r78 lane C，2026-12-11 现跑，**零外发**）

两枚互斥可选（README §1）：0001 = 03/10 替换件（pre-image = `f8943fa8851c`+01+02），
0002 = 叠在完整 01..10 之后的增量件（pre-image = `f8943fa8851c`+0001..0010）。
树源 = `~/elden-cache/src/sound-for-7.5`（HEAD = `f8943fa8851c`，v3 已应用，本地代理件）。
临时树：`/tmp/r78c-repl`（+01+02）与 `/tmp/r78c-inc`（+0001..0010，series tip `9a5681531b0a`）。

## G1 落地（`git apply --check`，另加 `git am` 复核）

```
$ git -C /tmp/r78c-repl apply --check .../aw88461-v2-20261213/0001-*.patch   # base+01+02
G1a-apply-check-0001 rc=0        # git am 亦 rc=0（am0001 rc=0）
$ git -C /tmp/r78c-inc  apply --check .../aw88461-v2-20261213/0002-*.patch   # base+0001..0010
G1b-apply-check-0002 rc=0        # git am 亦 rc=0 → commit 1d242420404f，1 file, +20/−9
```

判据行（验收口径「01..10 之后干净应用」）：
- **0002（增量）在 base+01..10 上 `git apply --check` rc=0** ✓
- **0001（替换）在 base+01+02 上 `git apply --check` rc=0** ✓
- 交叉验证：增量路径应用后 `aw88461.c` blob = `989f43b26e56…`（pre-image）→ `5e55c947dbf2…`
  （应用后 sha256），与 r77 备料报告 §4 的等价性读数一致。

## G2 checkpatch（`scripts/checkpatch.pl --strict --no-tree`，树 = sound-for-7.5）

```
0001-…support-boards-without-RSTN-and-.patch
total: 0 errors, 0 warnings, 0 checks, 90 lines checked     rc=0
0002-…fix-the-DVDD-lookup-and-the-RSTN.patch
total: 0 errors, 0 warnings, 0 checks, 62 lines checked     rc=0
```

## G3 提交信息（`scripts/msg-style-check.py`）

```
python3 scripts/msg-style-check.py 0001-*.patch → VERDICT: GREEN  rc=0
python3 scripts/msg-style-check.py 0002-*.patch → VERDICT: GREEN  rc=0
```

## G4 内容断言

```
应用后树尖 grep devm_regulator_get_enable  → 1 处（sound/soc/codecs/aw88461.c）
应用后树尖 grep get_enable_optional        → 0 处（唯一的 _optional 是 devm_gpiod_get_optional）
两枚补丁各自 grep 'devm_regulator_get_enable()' → 各 1 处 ✓
```

## G5/G6 trailer 与 AI 披露（SEND.sh dry-run 内置断言，两形态均过）

```
bash SEND.sh                    → rc=0（increment：[PATCH]，follow-up 说明段在 tearline 下）
bash SEND.sh --form=replacement → rc=0（replacement：[PATCH v2]，v2 替换说明段在 tearline 下）
两形态均：SoB=1 ✓、披露在 tearline 下 ✓（0001: tearline 22 / 披露 33）、无线程头 ✓、纯 ASCII ✓、
11 个 RCPT TO（含 linux-sound）✓
```

## G7 `Fixes:`（**缺省，判定 = 不加**）

- 事实（2026-12-11 现查）：`broonie/sound for-7.5` 动过 `aw88461.c` 的 commit 仅
  `e316e097ee6009a61b012eead2cc8388f572baf6`（v3 驱动合入）。已投 03/10 未被取件。
- 三个缺陷全由未合入的 03/10 自身引入 ⇒ 无上游 commit 可指；硬指 e316e097ee60 是造假
  （L0 2026-12-11 裁定 A）。若 broonie 先收某版再修，需对那枚 commit 重出 `Fixes:`。

## G8 频门（`send-rate --check`）

```
$ python3 scripts/send-rate.py --check --date 2026-12-13 --to broonie@kernel.org \
    --cc "lgirdwood@…,…,linux-sound@…,devicetree@…,linux-kernel@…" \
    --series aw88461-followup-v2-20261213
send-rate rc=1
  family:aw88461-followup  PACE-BLOCKED   （12-11T03:58:26Z 已发同族 ⇒ 两版间隔 ≥2 天）
  其余 7 键 clear / linux-sound 窗口 1/2
```

判读：**rc=1 是预期读数**——节奏层用真实时钟（现 2026-12-11T09:58Z，距上批不足 2 天），
最早 **2026-12-13T03:58Z** 之后当天重跑才 rc=0；发信日必须以当日重跑 rc 为准。
族名陷阱：`--series` 必须写 `aw88461-followup-v2-20261213`（写目录名会得到族 `aw88461`，
族间隔层静默放过，r77 实测 rc=0）。

## G9 只备料（零外发）

- `SEND.sh --yes` / `git send-email`（非 dry-run）/ `send-approval --request` / `git push`：**均未跑**。
- `versions/send-log.tsv` 无改动；无新增 `SENT.md`。
- `out/mail-r78/aw88461-v2/` 只落本轮预检记录，不含任何已发凭证。
