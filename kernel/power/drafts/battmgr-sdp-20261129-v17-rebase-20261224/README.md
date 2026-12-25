# battmgr-sdp-20261129-v17 rebase 到当前 for-next/linux-next（2026-12-24）

任务：解 ping-01（battmgr）指出的上游冲突。**ping-01 已于 2026-12-25 发送**（MID `<179817569943.2904152.7736250069150290642@mail.ustc.edu.cn>`，末封 ping；v4 补丁仍为备料未单独投出）；2026-12-24 已做真机 A/B 重测（`fastboot boot` 零写盘，见 §4/§8）。
v3 原件保留在 `../battmgr-sdp-20261129-v17/`，本目录是 v4 备料与验证读数。

## 0. 一句话结论

v3 在 for-next / linux-next 的唯一失败点是 hunk #1 的 enum 上下文：上游把
`QCOM_BATTMGR_TAOYAO` 插在 `QCOM_BATTMGR_SM8550` 与 `QCOM_BATTMGR_X1E80100` 之间，
`of_variants` 末尾另增 `xiaomi,taoyao-pmic-glink`。在 for-next 上重基后，补丁仅有
**上下文/行号/header 差异**（+27 / -2 行与 v3 逐行一致，语义零变化）：主补丁对
for-next 与 linux-next `git apply --check` / `git am --3way` 均 rc=0；torvalds master
因不含 TAOYAO 两行上下文，另备一枚分树补丁（其 diff 正文与 v3 逐字节相同），对
master rc=0。checkpatch（裸跑与 `--ignore=UNKNOWN_COMMIT_ID` 两口径）0E/0W/0C；
arm64 `W=1` 编译 rc=0；`msg-style-check.py` 2026-12-25 按用户指示把 commit message 由 6 段压到 3 段（Subject 折行并入一行，事实未变）后由 RED 降为 **WARN**（剩产品名/R1 注释块 WARN，rc=2，preflight 只记 warn）。

## 1. 三树基线（2026-12-24 现查，详见 `BASELINE.tsv`）

| 树 | HEAD commit | 日期 | 文件字节 | 文件 blob |
|---|---|---|---|---|
| sre/linux-power-supply for-next | `0573359ca7a313cfe272982d817e128af914aac5` | 2026-12-07 | 56502 | `e8761aec932ffd3da799d525c49443d3a7988229` |
| linux-next master | `742bc5bf1c12d4ca86de3d45fc3347781332dd54` | 2026-12-21 | 56486 | `9015e735941de74702c219aa0bddfc384946ad02` |
| torvalds master | `8e6c3adc3a617e5bc13163945af4cbece30ee0f3` | 2026-12-23 | 51204 | `58e238e6fb2a157c7c8b94ab10bcef90332df075` |

- for-next 与 linux-next 的 `qcom_battmgr.c` 只差 1 行（linux-next 是
  `devm_kzalloc_obj(dev, *battmgr)`，for-next 是 `devm_kzalloc(dev, sizeof(*battmgr), GFP_KERNEL)`），
  在 hunk 4/5 之间、不在任何 hunk 上下文内 ⇒ 同一枚主补丁同时适配两树。
- torvalds master 的 blob 与 v3 pre-image（v7.4-rc4）相同 `58e238e6fb2a1`，
  但比 for-next/linux-next 少 TAOYAO 及 x1e80100 属性表重构等 452 行差异 ⇒
  **同一枚补丁不能同时适配三树**（见 §3 反例读数）。

- 2026-12-24 复核对现尖端 `e70e950732e5`（`qcom_battmgr.c` blob 仍 `58e238e6fb2a1`）：master 变体 `git apply --check` 仍 rc=0；主补丁 `index` 前像 blob 只在 for-next 对象库存在，但当前对 linux-next 直接 apply/am 成功（两树该文件仅差 1 行且不在 hunk 上下文）。

## 2. 交付物

```
0001-power-supply-qcom_battmgr-do-not-report-power_now-on.patch          # 主补丁：[PATCH v4]，for-next / linux-next
torvalds-master/
  0001-power-supply-qcom_battmgr-do-not-report-power_now-on.patch        # 分树变体：[PATCH v4]，torvalds master（diff 正文 == v3）
BASELINE.tsv
README.md
logs/
  apply-check.log          # 三树 git apply --check（v3 对照、主补丁、master 变体、交叉反例）
  am-3way.log              # 三树 git am --3way（for-next/linux-next 整树副本 + master 最小仓库 + 反例）
  checkpatch.log           # 空目录副本 patch 模式，--strict --no-tree 裸跑 & --ignore=UNKNOWN_COMMIT_ID
  msg-style-check.log      # 2026-12-25 压缩后 主补丁/master 变体读数（均 WARN）
  mailinfo-ascii-sob.log   # git mailinfo、From==SoB、纯 ASCII、file(1)
  compile-w1.log           # arm64 defconfig + W=1 qcom_battmgr.o（for-next + 主补丁）
  verify-diff.log          # v3 -> 两枚 v4 的 unified diff 与 +/- 行等价核对
```

主补丁 / master 变体 **不要同时发**：按目标树二选一（本系列目标树 = sre for-next，
发主补丁；若主维护者要求对 torvalds master 重发，再取 `torvalds-master/` 那枚）。

## 3. rebase 裁决（逐 hunk）与 TAOYAO 处理

| # | v4 落点（主补丁，for-next 行号） | 处理 |
|---|---|---|
| 1 | `@@ -23,6 +23,7 @@ enum qcom_battmgr_variant` | `QCOM_BATTMGR_SM8750` 插在 `SM8550` 之后、`TAOYAO` 之前（维持该 enum 现有字母序：SC8280XP, SM8350, SM8550, SM8750, TAOYAO, X1E80100）；上下文变为含 TAOYAO 行 |
| 2 | `@@ -998,9 +999,13 @@ sm8550_bat_props` | 语义原样：`POWER_NOW` 移到表尾并加 4 行注释 |
| 3 | `@@ -1013,6 +1018,23 @@ sm8550_bat_psy_desc` | 语义原样：新增 `sm8750_bat_psy_desc`（复用 `sm8550_bat_props`，`ARRAY_SIZE - 1`） |
| 4 | `@@ -1785,6 +1807,7 @@ qcom_battmgr_of_variants` | `qcom,sm8750-pmic-glink` 插在 `qcom,sm8550-pmic-glink` 之后、`qcom,x1e80100-pmic-glink` 之前；`xiaomi,taoyao-pmic-glink` 保持在数组末尾，仅作为新增上下文出现 |
| 5 | `@@ -1860,7 +1883,9 @@ qcom_battmgr_probe` | 语义原样：else 分支新增 `variant == QCOM_BATTMGR_SM8750` → `sm8750_bat_psy_desc`，`SM8550` 分支保留 |

TAOYAO / 其它新增上下文的交互核查（不改行为）：

- `QCOM_BATTMGR_TAOYAO` 只在 `qcom_battmgr_bat_sm8350_update()` 的
  `battmgr->variant == QCOM_BATTMGR_TAOYAO` 分支使用 `taoyao_bat_prop_map`；SM8750 不进该分支，
  与 SM8550 一样走 `sm8350_bat_prop_map`。
- 新增的 `x1e80100_bat_psy_desc` / `if (variant == SC8280XP || variant == X1E80100)` 分支未动；
  SM8750 落入其 `else` 分支，与 SM8550 同路径。
- `sm8550_bat_props` 仍被 SM8550 全量使用；SM8750 仅因 `num_properties - 1` 去掉表尾
  `POWER_NOW`（原语义）。电压/电流/电量计/充控阈值全部保留。
- 枚举值与兼容名排序不构成 ABI；`of_variants` 中 `xiaomi,taoyao-pmic-glink` 未移动。

## 4. 门禁实测（原始读数在 `logs/`）

| 门 | 对象 | 结果 | 日志 |
|---|---|---|---|
| `git apply --check` | 主补丁 @ for-next `/tmp/sre-ps` | **rc=0** | `logs/apply-check.log` |
| `git apply --check` | 主补丁 @ linux-next `/tmp/ln-recheck` | **rc=0** | 同上 |
| `git apply --check` | 主补丁 @ torvalds master `/tmp/linux-master-check` | rc=1（缺 TAOYAO 上下文） | 同上 |
| `git apply --check` | master 变体 @ torvalds master | **rc=0** | 同上 |
| `git apply --check` | master 变体 @ for-next / linux-next | rc=1（多出 TAOYAO 上下文） | 同上 |
| `git apply --check` | v3 原件 @ for-next / linux-next / master | rc=1 / rc=1 / rc=0 | 同上（复现背景） |
| `git am --3way` | 主补丁 @ for-next 整树副本（0573359ca7a3） | **rc=0**，commit 151ab0d4，27+/2- | `logs/am-3way.log` |
| `git am --3way` | 主补丁 @ linux-next 整树副本（742bc5bf1c12） | **rc=0**，commit 8b675103，27+/2- | 同上 |
| `git am --3way` | master 变体 @ torvalds master 整树副本（reset 8e6c3adc3a61） | **rc=0**，commit 6167568a，27+/2- | 同上 |
| `git am --3way` | master 变体 @ torvalds master 最小仓库（精确 blob `58e238e6fb2a1`，对照） | **rc=0**，commit 807114d5，27+/2- | 同上 |
| `git am --3way` 反例 | 主补丁 @ torvalds master 最小仓库 | rc=128（`sha1 信息缺失或无效 ... could not build fake ancestor`） | 同上 |
| checkpatch `--strict --no-tree` 裸跑 | 主补丁 + master 变体（空目录副本 patch 模式） | **0 errors, 0 warnings, 0 checks, 61 lines**，rc=0 | `logs/checkpatch.log` |
| checkpatch `--strict --no-tree --ignore=UNKNOWN_COMMIT_ID` | 同上 | **0 errors, 0 warnings, 0 checks, 61 lines**，rc=0 | 同上 |
| `msg-style-check.py` | 主补丁 / master 变体（2026-12-25 压缩后） | **WARN rc=2**：正文 17 行 / 3 段；WARN 实测行含 Lenovo/Y700/TB322FC；WARN R1 注释块 7 行 ≥ 5（原 RED「段落 6 > 3」已消） | `logs/msg-style-check.log` |
| mailinfo / SoB / ASCII | 主补丁 + master 变体 | `git mailinfo` rc=0；`From == Signed-off-by: Xu Qianhui <xiaqinghuan@mail.ustc.edu.cn>`；纯 ASCII；`file` = Mailbox text | `logs/mailinfo-ascii-sob.log` |
| arm64 `W=1` 编译 | for-next + 主补丁（commit 151ab0d4 树，blob `a51b78d9bc8b4...`） | `defconfig` rc=0（`CONFIG_BATTERY_QCOM_BATTMGR=m`），`make W=1 drivers/power/supply/qcom_battmgr.o` **rc=0**，0 warning，ELF aarch64 relocatable | `logs/compile-w1.log` |
| QEMU full-chain smoke（离线） | `timeout -k 5 300 device/scripts/qemu-full-chain-smoke.sh` | **PASS 4/4**（J1/J2 EFI-stub/J3 /init/J4 simpledrm，用时 **12 s**，2026-12-24 重跑） | `device/reports/artifacts/pstore-battmgr-rebase-20261224/qemu-full-chain-smoke-20261224.log` |
| 真机 A/B（baseline，无补丁） | `lts-74` @ `0c176e8fd5eb` + `qcom_battmgr.c` = 上游 7.4 blob `4b7bf471…`；boot.img sha `a1de863f…` | `uname` `…g0c176e8fd5eb-dirty #1`（16:14:40）；`power_now` **存在**，`value=111077708`（≈111 W，当时 `current_now=451000 µA` / `voltage_now=4184000 µV` ≈ 1.9 W）；uevent 含 `POWER_SUPPLY_POWER_NOW=111077708` | `device/reports/artifacts/pstore-battmgr-rebase-20261224/arm-battmgr-base.remote.txt` |
| 真机 A/B（v4 master 变体） | 同树 + 本目录 `torvalds-master/0001-…patch`（base→v4 = **+27/-2**）；boot.img sha `a6bf24e2…` | `uname` `…g0c176e8fd5eb-dirty #2`（16:15:28）；`/sys/class/power_supply/qcom-battmgr-bat/power_now` **不存在**，uevent 无 `POWER_SUPPLY_POWER_NOW`；保留 `status=Charging`/`capacity=79`/`current_now=494000`/`voltage_now=4178000`/`charge_control_{start,end}_threshold=70/80`/`charge_counter=5405970`；`OF_COMPATIBLE_0=qcom,sm8750-pmic-glink`；driver = `qcom_battmgr.pmic_glink_power_supply`；dmesg 无 battmgr 异常（仅既有 pmic-glink device-link 日志） | `device/reports/artifacts/pstore-battmgr-rebase-20261224/arm-battmgr-v4.remote.txt` |
| 真机回程 | `sync; systemctl reboot` 回生产 `_b` 槽 | UNAME = `7.4.0-rc6-…g0c176e8fd5eb`（无 `-dirty`），`qbootctl -a` = `_b`；全程 `device/scripts/device-lock.sh -w 7200` 串行；软路径进 fastboot 186 s，`fastboot boot` `OKAY` 12.06 s，新核 SSH ~108 s | `device-run-20261224T081916Z.log`、`device-run-20261224T082716Z.log` |

> 注：生产树 `lts-74` 的 `drivers/power/supply/qcom_battmgr.c` 已含 v3 语义（`sm8750_bat_psy_desc` 使用 `ARRAY_SIZE(sm8550_bat_props) - 1`），因此生产的 `_b` 核本身没有 `power_now`；baseline 臂是为了对照而把该文件换回上游 7.4 blob `4b7bf471…`，这才复现出 `power_now=111077708`。

说明：`git am --3way` 的 for-next / linux-next 在整树副本执行（`/tmp/sre-ps`、
`/tmp/ln-recheck` 均为 parent 建的 sparse 临时树，副本 `sparse-checkout disable` 后
`reset --hard` 到各自 HEAD）；torvalds master 在 `/tmp/linux-master` 的全树副本
（`/tmp/bm-am-master-full`，`reset --hard 8e6c3adc3a61` 后 blob 与真实 master 同
`58e238e6fb2a1`）执行，另附同 blob 最小仓库对照。

## 5. 相对 v3 的差异（是否仅上下文）

- 主补丁：`logs/verify-diff.log`。
  - header：首行 From commit hash 变；`Subject` 由 `[PATCH v3]` 变 `[PATCH v4]`。
  - 正文：index 行 `58e238e6fb2a1..21d33c06dbe42` → `e8761aec932ff..a51b78d9bc8b4`；
    hunk 行号 24/917/932/1644/1717 → 23/998/1013/1785/1860；
    hunk #1 后置上下文由 `X1E80100, };, 空行` 变 `TAOYAO, X1E80100, };`；
    hunk #4 后置上下文多出 `xiaomi,taoyao-pmic-glink` 行、去掉 `{}` 行。
  - 增删行：**+27 / -2 与 v3 逐行相同**（脚本 `added lines identical=True (27), removed lines identical=True (2)`）。
  - commit message 逐字未改；author date 保持 `Sun, 29 Nov 2026 16:09:12 +0800`。
- `torvalds-master/` 变体：diff 正文与 v3 **逐字节相同**；整文件仅两行差异
  （首行 From hash、`[PATCH v3]`→`[PATCH v4]`）。

## 6. Subject 版本建议 & ping-01 引用建议

- **建议用 `[PATCH v4]`**（本目录两枚补丁已带 `[PATCH v4]`）：v3 已于
  2026-11-29 经 lore 收录（MID `20261129091917.1324744-1-…`），当前 for-next/linux-next
  无法应用 v3，重发应升 v4 并回复原线程（In-Reply-To/References 用 v3 或原线程 MID，由父会话定）。
- 建议父会话在 ping-01 草稿/回信中：引用本目录主补丁（目标树 for-next，兼 linux-next），
  changelog 写明「rebase onto current power-supply for-next; adapt to new
  `QCOM_BATTMGR_TAOYAO` enum and `xiaomi,taoyao-pmic-glink` context; no functional
  change; diffstat unchanged 27+/2-」。本次备料未在 `---` 后写 changelog，以便与 v3 逐行 diff。
- `msg-style-check.py`：2026-12-25 用户指示压 commit message 后已由 RED（6 段 > 3）降为 WARN；
  压缩把原第 1/2 段与第 3/4 段分别合并为 1 段并把 Subject 折行并入一行，事实未变；
  WARN（Lenovo/Y700/TB322FC 实测行、7 行注释块）属已有证据陈述/代码注释，保留未动。

## 7. 复跑命令（要点）

```sh
cd /home/xuqianhui/y700-elden
D=kernel/power/drafts/battmgr-sdp-20261129-v17-rebase-20261224
P=$D/0001-power-supply-qcom_battmgr-do-not-report-power_now-on.patch
PM=$D/torvalds-master/0001-power-supply-qcom_battmgr-do-not-report-power_now-on.patch

# apply --check（真实三树，只读）
git -C /tmp/sre-ps apply --check $P && echo fornext-OK
git -C /tmp/ln-recheck apply --check $P && echo next-OK
git -C /tmp/linux-master-check apply --check $PM && echo master-OK

# checkpatch（空目录副本；checkpatch.pl 来自 for-next 树）
T=$(mktemp -d); cp $P $T/; (cd $T && perl /tmp/bm-am-full/fornext/scripts/checkpatch.pl --strict --no-tree 0001-*.patch)
python3 kernel/upstream/scripts/msg-style-check.py $P; echo rc=$?
```

## 8. 未证实项 / 残项

- 未向任何邮件列表/维护者发送。
- 2026-12-24 真机重测 **已重新跑读数**（不沿用 v3）：设备在机 `_b` 核 `7.4.0-rc6-…g0c176e8fd5eb`，
  构建测试内核（`lts-74` @ `0c176e8fd` + qcom_battmgr.c 切换为上游 7.4 blob + v4 master 变体），
  `fastboot boot` 零写盘 A/B：无补丁 `power_now=111077708`（存在）；v4 补丁后 `power_now` 消失且其余属性/充控阈值
  不变（详见 §4 两行与 `device/reports/artifacts/pstore-battmgr-rebase-20261224/arm-battmgr-*.remote.txt`）。
  设备树为 torvalds 7.4-rc6（无 TAOYAO 上下文）⇒ 设备上实跑的是 `torvalds-master/` 变体；
  主补丁（for-next/linux-next）与它的 **+27/-2 增删行逐行一致**（`logs/verify-diff.log`），主补丁本身仍只做
  静态/编译门（for-next 树无法带 elden payload 上机）。
- 真机 A/B 仅验证 battmgr 节点属性面；未做完整桌面/UPower 会话回归（测试核为 `-dirty` UTS、无对应
  `/lib/modules/<UTS>`，`systemctl is-system-running=starting` 时采样；驱动 builtin `=y`）。
- torvalds master 的 `git am --3way` 在 `/tmp/linux-master` 全树副本上执行 rc=0；
  真实 master worktree（`/tmp/linux-master-check`）`git apply --check rc=0`；diff 正文==v3。
- for-next / linux-next 的 `git am` 副本/编译树均来自 parent 的 sparse 临时树（`/tmp/sre-ps`、
  `/tmp/ln-recheck`），其 HEAD/blob 已核对与上表一致；未重新 fetch 上游。
- `msg-style-check.py` 已于 2026-12-25 压缩到 3 段（WARN，不再 RED）；ping-01 已于同日发送（见顶部）。
- 未改 `../battmgr-sdp-20261129-v17/` 原件。本目录仅 README 在 2026-12-24 回填真机读数。
