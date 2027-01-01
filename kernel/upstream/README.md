# 上游化补丁提交前门（checklist）

> 入口纪律 = `.pi/AGENT-OPS.md` §3「上游化三问门」；规则展开 = `archive/20261219-reports-old/upstream-policy-20261013.md`；
> 分片与验收口径 = `archive/20261219-reports-old/m3-series-plan-20261013.md` §0。本文件只放**每次发补丁前必跑的机械门**。
> 每个系列目录（`m2-*/`、`m3-*/` …）另带自己的 `README.md` 记录该系列的设计取舍与验收证据。

## 0. 三问（写任何一行代码前，人工判定）

| 问 | 动作 |
|---|---|
| Q1 主线上游有对应子系统吗？ | 有 ⇒ **必须**用它的框架（红线表见 policy §1）；没有才自己写 |
| Q2 上游有同类芯片驱动吗？ | 有 ⇒ 扩展/复用，**不新写**（查 `of_device_id`，不是 grep compatible） |
| Q3 这是硬件事实还是软件策略？ | 硬件事实 ⇒ 进 DT/数据表；软件策略 ⇒ 进 C |

## 1. 机械门（每系列全绿才可发送）

```sh
SER=patches/upstream/<series>
TREE=$(sed -n 's/^\(build\/[^ #]*\).*/\1/p' patches/current-tree | head -1)
CP="$PWD/$TREE/scripts/checkpatch.pl"        # 仓库根**没有** scripts/checkpatch.pl（旧写法本身就是坏的）
[ -f "$CP" ] || { echo "找不到 $CP"; return 1 2>/dev/null || exit 1; }
# 1) 风格：每补丁英文正文 + Signed-off-by，0E/0W
#    ⚠ 必须先把 patch 复制到**空目录**再跑（见下方坑），否则 checkpatch 会把 patch 当源码扫、
#      patch 级检查（Subject/签名区/正文折行/Fixes 格式）**全部被跳过**，得到假绿的 0E/0W。
TMPSER=$(mktemp -d); cp $SER/*.patch "$TMPSER"/
( cd "$TMPSER" && perl "$CP" --strict --no-tree *.patch ); echo "checkpatch rc=$?"
```

> **坑（2026-10-30 实测）**：在仓库根跑 `scripts/checkpatch.pl --strict --no-tree $SER/*.patch`，
> `checkpatch` 的 `git_is_single_file()`（`scripts/checkpatch.pl:1338`）会 `git ls-files` 命中**被跟踪的**
> `*.patch`，于是把它当**源码文件**扫：同一枚 patch 得 `3 errors / 35 lines checked`（真话是
> `0 errors / 1 warning / 8 lines`——那 1 W 还是 `Fixes:` 的 commit-id 告警）。
> ⇒ **历史上任何「仓库根 0E/0W/0C」都不足为凭**，一律用上面的临时目录写法复跑。

```sh
# 2) binding 自检（改动/新增的 yaml）
dt-doc-validate <每个改动的 yaml>
# 3) DTS 编译 + schema（自带 binding 口径）
make -j8 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- dtbs
export PATH=~/venv-dtschema/bin:$PATH
dt-validate -s Documentation/devicetree/bindings <board>.dtb      # 期望 0 诊断
# 4) 编译门（改驱动的系列）
make -j8 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- <改动子系统目录>/
# 5) 干净应用门
git -C <pristine-worktree> am --3way $SER/*.patch                 # rc=0
# 6) 收件人（必须在**树根**跑）
scripts/get_maintainer.pl --no-git-fallback --no-rolestats $SER/*.patch
# 7) 投递预演（唯一入口；不要手拼 git send-email）
bash scripts/send-gate.sh send --series $SER --dry-run
```

## 2. Q3 违例扫描（发送前 grep，命中即拦）

见 `archive/20261219-reports-old/upstream-policy-20261013.md` §9：`module_param`/调试插桩 → `of_device_is_compatible("qcom,...")` 散落判定 → 跨模块全局变量（`apm_src_port`）。当前违例清单：panel `force_hz`（已剥）、DSI `dev_info` 插桩、`btqca` IBS 全局禁用、`ath12k` MHI_TIMEOUT、aw86927 魔数、Q28 `dsi_cmd_delay_us` cmdline、vendor-only DT 属性。

## 3. 发送与归档纪律

> **补丁系列入口 = [send-gate.sh](scripts/send-gate.sh)**：`--series $SER`（规格 `$SER/SEND.conf`），序 = `check`
> （全门 + receipt < 24 h；基线开关 `--base <tag|sha>` / `--tree <pristine>` / `--allow-verbose=<理由>` / `--date YYYY-MM-DD`
> 由 gate 透传给 preflight，未知开关 = rc=2，基线缺省按 `$SER/BASELINE.tsv` 的 tree_ref 解析）
> → `request` → `approve`（用户批，指纹含 `SEND.conf`）→ `status` → `send`（**无 `--yes` = dry-run**，
> **`--yes` = 真发**；dry-run 不写台账）→ 真发 `send --yes`；
> 三道检查（receipt / 批准 / 当日频率）写死在 `send` 里，**无 force 开关**。旧入口 `scripts/send-preflight.sh` /
> `scripts/send-approval.sh` / `scripts/send-rate.py` / `SEND-TEMPLATE.sh` 已删除（由 `send-gate.sh` 取代）；系列目录 `SEND.sh` 已降为 shim。
> 实发须本人明确同意对应定稿；[补丁签署与回信分流](reports/mail-reply-gate-decision-20270101.md)按内容和上游要求判断。

### 原线程回信与限频

- [普通回信一次确认](reports/mail-reply-gate-decision-20270101.md#普通回信一次确认)：先机检、后展示全文和收件人。同版不另要审阅声明；机器回执过期只复验。须本人报送的发现不进队列，补丁不代签。见[操作步骤](../../upstream/etiquette/upstream-mail-ustc/SKILL.md#1-内核原线程回信)。
- [2027-01-01 投递核账](reports/mail-reply-gate-decision-20270101.md#实际投递)：代发两封回信，请求暂缓合入 [pstore v2](https://lore.kernel.org/linux-fsdevel/179879612053.2089272.13075932643942864559@mail.ustc.edu.cn/) 和 [USB HS mux v19](https://lore.kernel.org/linux-usb/179879612125.2089501.12681367444182852555@mail.ustc.edu.cn/)；[AW99706 v2 3/6](https://lore.kernel.org/dri-devel/20270101101134.2728054-1-xiaqinghuan@mail.ustc.edu.cn/) 由本人回复。共 3 封，列表归档 12/12。
- [生产限频](scripts/send/rate.py)不变。[一周影子对照](reports/mail-reply-gate-decision-20270101.md#限频对照)只记差异，不自动切换。

### 3.1 发信格式（2026-12-06 用户指示：参考 msm 系 cover 的写法）

参照 `https://lore.kernel.org/linux-arm-msm/20261102190010.720443-1-robin.clark@oss.qualcomm.com` 那一版 cover 的形态，固化为：

- **cover 末尾加 `base-commit: <sha>`**（新系列 = 它想落到的那个基线 tip；delta 系列 = 已 applied 的那枚）。审阅者据此判断能否应用，省一轮来回。
- **changelog 每版一行 `Link: https://lore.kernel.org/<list>/<mid>`**（canonical 线程链接；`-vN` 之间互链，不要求读者去挖 lore）。依赖关系写在 cover 首行 `depends on: <link>`。
- **`To:` / `Cc:` 一行一个地址**，不挤在一行里。cover 末尾保留 `git format-patch` 的 diffstat 块。
- **链接必须用 `t.mbox.gz` 验**：`curl -sSL -o /dev/null -w '%{http_code}' https://lore.kernel.org/all/<mid>/t.mbox.gz` ⇒ 200=在档、**404=不存在**；
  **不得**用页面状态码判存（本机默认 UA 下 lore 返回 Anubis 挑战页，**连不存在的 MID 也 200**，2026-12-06 实测阴性对照 200/7347 B —— 与 PITFALLS #444、#457 同类假绿）。

- 英文 commit/补丁正文；`Signed-off-by: Xu Qianhui <xiaqinghuan@mail.ustc.edu.cn>`。
- 投递后到 lore 复核归档（技能 `upstream-mail-ustc`）；未在 lore 见到即视为未送达。
- 系列 README.md 必须写：补丁清单、每枚的设计取舍、验收命令+原始输出、收件人、发送状态（就绪未发 / 已发 + Message-ID / 已进树 + 上游提交号）。

## 4. 现状索引

| 系列 | 目录 | 状态 |
|---|---|---|
| M2 首发小系列 | `m2-2026-10-13/` | A2 battmgr 在评审；A1 已撤稿；P3 gamma LUT OOB 已发 |
| M3-1 USB 双连接器 | `m3-2026-10-13/` | ✅ **已发送并归档**（cover+3 枚，`20261013102927.1141696-1..4`；linux-usb + linux-devicetree 各 4/4） |
| M3-3 音频（aw88461） | `m3-3-2026-10-13/` | 🔒 **备料封存**：2 枚（Q2 裁定「并入 aw88395 家族」） |
| M3-4 显示（panel） | `m3-4-2026-10-13/` | 🔒 **备料封存**：4 枚（H1 `to_primary_dsi` 阻断，见 `archive/20261219-reports-old/m3-4-display-slice-20261013.md` §5） |
