# wcn7861-bt-v4 门禁账（2026-12-06，备料态，未外发）

基线：mainline `v7.4-rc5` = `fe6ff8d5d675c`（`build/daily` 的 tag `t86-7.4-rc5`）。
一次性 worktree：`/tmp/wt-wcn4`（`git -C build/daily worktree add --detach /tmp/wt-wcn4 fe6ff8d5d675c`，1.9 G，用完删）。

| # | 门 | 命令 | 结果 |
|---|---|---|---|
| 1 | apply --check | `git -C /tmp/wt-wcn4 apply --check 0001-…patch` | **rc=0**，无 offset/fuzz |
| 2 | checkpatch | `perl scripts/checkpatch.pl --strict --no-signoff 0001-…patch` | **0 errors / 0 warnings / 0 checks**（48 行），"ready for submission" |
| 3 | msg-style | `python3 scripts/msg-style-check.py 0001-…patch` | **VERDICT: GREEN**（正文 7 行 / 最长 74 列 / 3 段） |
| 4 | dt_binding_check | `./gate.sh /tmp/wt-wcn4` | **GATE PASS**（rc=0，本 binding 零诊断，`DTEX` 例子真产出；反向 apply 后树干净） |
| 5 | 门自检（判别力） | `./gate.sh /tmp/wt-wcn4 --selftest` | **SELFTEST PASS**：例子去掉 `firmware-name` ⇒ 报 `'firmware-name' is a required property`（+ yamllint `empty-lines`）；**rc 仍是 0**，所以门判的是诊断文本不是 rc（#470/#471） |
| 6 | send-preflight | `scripts/send-preflight.sh --series patches/upstream/wcn7861-bt-v4-20261206 --base t86-7.4-rc5 --send-sh …/SEND.sh` | **G1–G8 全绿**；收据 `reports/artifacts/send-preflight/wcn7861-bt-v4-20261206-20261206T080007Z.txt`（PREFLIGHT_OK） |
| 7 | dry-run | `bash SEND.sh --dry-run` | 门 0 绿 / 门 1 未批准（预期，人工闸）/ 门 2 clear；**Subject 行数 1（期望 1）**；RCPT 13 个（To 3 + Cc 10） |
| 8 | 收件人 | `./scripts/get_maintainer.pl --no-git-fallback --no-rolestats <binding>` | Bartosz / Marcel / Luiz / Rob / Krzysztof / Conor / Balakrishna / Rocky + linux-arm-msm + linux-bluetooth + devicetree；LKML 按惯例补 |

## 反向证据（本轮实测，供后来者）

- `make dt_binding_check` 的 **rc 不为 schema 诊断负责**：`Documentation/devicetree/bindings/Makefile`
  里 `cmd_chk_bindings`/`cmd_yamllint`/`cmd_chk_style` 都是 `|| true`，`scripts/Makefile.dtbs` 的
  `cmd_dtb_check` 也是 `... || true`。只有 **YAML 语法错** 才让 make 非 0（实测 rc=2）。
  ⇒ 判据 = `rc==0 && 本文件零诊断 && DTEX 行存在`（`gate.sh` 已固化，`--selftest` 钉住）。
- 例子里的 `firmware-name` 用占位名 `qca/nvm.bin`/`qca/rampatch.bin`，不写产品固件名（风格硬线）。

## 仍需人工

- 门 1 `send-approval`（v4 不发送，等用户放行 + #847 同日不重投）。
- 回信正文（`reports/wcn7861-reply-draft-r34-20261206.md` §4.1）需用户润色后单独发，To/Cc 必须带
  `devicetree@` / `linux-arm-msm@` / `linux-kernel@`。

## 2026-12-06 22:5xZ（第三十八轮 L0 预跑，零发送）

- 频率门：`python3 scripts/send-rate.py --check --from-send-sh …/SEND.sh --date 2026-12-07` ⇒ **10 键全 clear**（12-07 名额可用）。
- preflight 当日跑必红：`G8` 判 `2026-12-06` 已被 `elden-dts-v10-delta-20261205`（14:04:40Z）用满
  `kernel.org`/`linux-arm-msm`/`linux-kernel`/`devicetree` 四键 ⇒ 收据 `…-20261206T145318Z.txt` = `PREFLIGHT_FAIL`（**不是内容红**）。
  真发日（12-07 UTC）重跑即应转绿。
- 纯净树已备（`build/daily` 有 18 路径脏，不能当 apply 树）：`/tmp/pf-v4` = `git -C build/daily worktree add --detach /tmp/pf-v4 t86-7.4-rc5`
  ⇒ HEAD `fe6ff8d5d675c`（Linux 7.4-rc5）、`git status` 干净。真发日命令：
  `bash scripts/send-preflight.sh --series patches/upstream/wcn7861-bt-v4-20261206 --tree /tmp/pf-v4 --base t86-7.4-rc5 --send-sh …/SEND.sh`
  （树不在就 `git -C build/daily worktree add --detach /tmp/pf-v4 t86-7.4-rc5` 重建，≈1 min）。

## 2026-12-07 UTC 名额复核（第四十一轮 lane c，零发送）

- **频率门（12-07 UTC 判定日）**：`python3 scripts/send-rate.py --check --from-send-sh …/SEND.sh --date 2026-12-07`
  ⇒ **10 键全 `clear`**（`devicetree@` / `family:wcn7861-bt` / `gmail.com` / `holtmann.org` / `kernel.org` /
  `linux-arm-msm@` / `linux-bluetooth@` / `linux-kernel@` / `mail.ustc.edu.cn` / `quicinc.com`），rc=0。
  （实测时刻 `2026-12-06T22:3xZ`；名额按 `--date` 判，12-07 UTC 日界从 `2026-12-07T00:00Z` 起算。）
- **仍缺人工**：门 1 `send-approval`（`TASKS/HUMAN.md` **H1**）+ 回信正文润色；本件**不含任何发送动作**。
- **preflight**：需在 12-07 UTC 当日重跑（G8 判「当日已用键」，跨日必红）⇒ 读数见本文件下一段。

### 12-07 UTC 日界后 preflight 复跑（2026-12-07T00:00:12Z，零发送）

命令：`bash scripts/send-preflight.sh --series patches/upstream/wcn7861-bt-v4-20261206 --tree /tmp/pf-v4 --base t86-7.4-rc5 --send-sh …/SEND.sh`

- **`VERDICT: OK`** ⇒ **`PREFLIGHT_OK`**（r40 记的「当日跑必红」已按预期解除：12-06 的键用满属昨日）。
- 收据：`reports/artifacts/send-preflight/wcn7861-bt-v4-20261206-20261207T000012Z.txt`（`script_sha256: 182fc7ab…`）。
- 逐门：G1 apply clean on `t86-7.4-rc5` / G2 claim rc=0 / G3 checkpatch 无 ERROR / G4 rcpt 无 REJECTED / G5 msg-style 绿 /
  G6 四个列表全 `confirmed`（linux-bluetooth@ since 2026-12-05、devicetree@ 11-17、linux-arm-msm@ 11-27、linux-kernel@ 11-27）/
  G8 频率键 10 个全 `clear`（判定日 2026-12-07）。
- 树现态：`/tmp/pf-v4` @ `fe6ff8d5d675c`（Linux 7.4-rc5），`git status` 干净。
- **仍未发**：门 1 `send-approval`（H1 人工放行）缺席 ⇒ 本文件只证明「内容/地址/频率/订阅全绿，随时可发」。
