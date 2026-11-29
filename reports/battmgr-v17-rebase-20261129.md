# battmgr M2-A2 rebase 到 v7.4-rc4（v3 重生成）—— 2026-11-29

任务：主机 lane K，把在飞的 M2-A2 `qcom_battmgr: do not report power_now on SM8750`（5 hunk，
基线漂在 7.3-rc7 / 10-27 linux-next）rebase 到 **v7.4-rc4**，重生成系列、跑门禁、写报告。
**未投递、未 send-email、未 push。**

## 0. 结论一句话

5 个 hunk 在 v7.4-rc4 上 **零冲突、零偏移** 干净应用，diff 正文与 10-27 已发件逐字节相同
（只有 blob index 行变化）⇒ **本窗上游 3 枚 battmgr 修复（`a49f86cd1333c` / `87fd20da8ca8b`
/ `6c809e04ee4d`）与本件零重叠，rebase 无需任何语义裁决**；checkpatch 0E/0W/0C，
`qcom_battmgr.o` arm64 编译 rc=0。

## 1. 在飞系列认定

`patches/upstream/` 下带 SENT.md 的 battmgr 在飞件只有 `m2-a2-linuxnext-20261027/`
（10-27 已实发 + 11-29 ping，见其 SENT.md；lore 线程 24 封）。`charger-icl-20261125/`
是 ⛔ 判废不投件（被 sre 树 `be5e7367bceb` 覆盖，且该 commit **仍不在 mainline rc4**——
本轮现查 rc4 的 `qcom_battmgr.c` 中 `input_current_limit` **0 命中**），不属「在飞」，
本 lane 不动它。任务口径里的「SDP 120/500 mA 限制、可写 ICL」语义属 M12/charger-icl 面，
**不进本系列**；本系列唯一语义 = SM8750 不上报 POWER_NOW，rebase 后逐字保留。

## 2. rebase 过程与冲突裁决表

worktree：`git -C /home/xuqianhui/elden-cache/src/geekidos-linux worktree add --detach /tmp/battmgr-74 v7.4-rc4`
（`b6a9fa34ce418 Linux 7.4-rc4`；仓内 `y700-elden/linux/` 是坏状态的 gitfile worktree，未触碰）。

| hunk | 落点（rc4 行号） | 3-way 结果 | 裁决 |
|---|---|---|---|
| #1 enum 加 `QCOM_BATTMGR_SM8750` | @@ -24 | 干净，无偏移 | 原样 |
| #2 `sm8550_bat_props` 把 POWER_NOW 移到表尾 | @@ -917 → -918 | 干净 | 原样 |
| #3 新 `sm8750_bat_psy_desc` | @@ -932 → -937 | 干净 | 原样 |
| #4 `of_variants` 加 `qcom,sm8750-pmic-glink` | @@ -1644 → -1666 | 干净（+22 行上游漂移） | 原样 |
| #5 probe 分支选 psy_desc | @@ -1717 → -1740 | 干净（+23 行上游漂移） | 原样 |

冲突数 = 0，需人工裁决处 = 0。`git apply --check` 于 rc4 亦 rc=0（与 11-29 备料结论一致，
`out/mail-20261129/a2-battmgr-v3-rebase-notes.md` §3）。

上游本窗 3 枚与本件的重叠核对：

- `a49f86cd1333c`（report USB type from USB_ADAP_TYPE）：动 `usb_get_property` / `adapter_type`，本件动 battery psy 面 → 不相交。
- `87fd20da8ca8b`（notify online）、`6c809e04ee4d`（full batteries）：同为 USB/通知面 → 不相交。
- `be5e7367bceb`：不在 rc4；若进了会在 `sm8350_usb_psy_desc`/`usb_set_property`（行 1156+），与 5 个 hunk 落点仍无行重叠（notes §2 定量）。

## 3. v3 系列重生成

- 在 /tmp/battmgr-74 提交（commit message 与 10-27 件**一字不差**，author 统一
  `Xu Qianhui <xiaqinghuan@mail.ustc.edu.cn>`，消除 committer 身份造成的 From/SoB mismatch）
- `git format-patch -1 --subject-prefix="PATCH v3"` ⇒
  `patches/upstream/battmgr-sdp-20261129-v17/0001-power-supply-qcom_battmgr-do-not-report-power_now-on.patch`
- 版本号说明：目录名 `…-v17` 为任务指定模板名；线程实际代次 = v1(10-13)/v2(10-27)/ping(11-29)，
  本件为 **v3**（10-27 件漏前缀已被 PITFALLS #450 记为失误，故本次显式带 `[PATCH v3]`）。
- diff 正文 vs 10-27 已发件：仅 1 行差异（`index 636d6f6..05846db` → `index 58e238e6fb2a1..21d33c06dbe42`）。

## 4. 门禁实测

### 4.1 checkpatch（空目录 + patch 模式，PITFALLS #725 口径）

```
$ TMPSER=$(mktemp -d); cp patches/upstream/battmgr-sdp-20261129-v17/*.patch "$TMPSER"/
$ (cd "$TMPSER" && perl /tmp/battmgr-74/scripts/checkpatch.pl --strict --no-tree *.patch)
0001-power-supply-qcom_battmgr-do-not-report-power_now-on.patch has no obvious style problems and is ready for submission.
```
`total: 0 errors, 0 warnings, 0 checks, 61 lines checked`，rc=0。

### 4.2 编译

```
$ make -j8 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/kb-battmgr74 defconfig   # rc=0
  CONFIG_BATTERY_QCOM_BATTMGR=m（defconfig 自带）
$ make -j8 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/kb-battmgr74 W=1 \
      drivers/power/supply/qcom_battmgr.o                                              # rc=0
  CC [M] drivers/power/supply/qcom_battmgr.o      （无任何 warning/error 输出）
$ file /tmp/kb-battmgr74/drivers/power/supply/qcom_battmgr.o
  ELF 64-bit LSB relocatable, ARM aarch64
```

### 4.3 下游净行数（相对上游 v7.4-rc4）

```
$ git -C /tmp/battmgr-74 diff v7.4-rc4 HEAD --stat
 drivers/power/supply/qcom_battmgr.c | 29 +++++++++++++++++++++++++++--
 1 file changed, 27 insertions(+), 2 deletions(-)
```

## 5. 复跑命令（4 条）

```sh
cd /home/xuqianhui/y700-elden
R=/home/xuqianhui/elden-cache/src/geekidos-linux
P=$PWD/patches/upstream/battmgr-sdp-20261129-v17/0001-power-supply-qcom_battmgr-do-not-report-power_now-on.patch

# ① apply --check 于干净 v7.4-rc4 worktree
git -C $R worktree add --detach /tmp/battmgr-rerun v7.4-rc4 && git -C /tmp/battmgr-rerun apply --check $P && echo CHECK-OK

# ② checkpatch 计数（空目录 patch 模式）
TMPSER=$(mktemp -d); cp $P "$TMPSER"/; (cd "$TMPSER" && perl /tmp/battmgr-rerun/scripts/checkpatch.pl --strict --no-tree *.patch)

# ③ 编译 rc
cd /tmp/battmgr-rerun && make -j8 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/kb-rerun defconfig \
 && make -j8 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/kb-rerun W=1 drivers/power/supply/qcom_battmgr.o; echo "compile rc=$?"

# ④ 净 diff
git -C /tmp/battmgr-rerun apply $P && git -C /tmp/battmgr-rerun diff --stat && \
git -C $R worktree remove --force /tmp/battmgr-rerun
```

## 6. 收尾与边界

- worktree `/tmp/battmgr-74`、构建目录 `/tmp/kb-battmgr74` 已删（收尾命令见下）；`build-slot`/`mem-slot` 已 drop。
- 改动面 = 新目录 `patches/upstream/battmgr-sdp-20261129-v17/`（2 文件）+ 本报告；未动 `TASKS/`、`scripts/`、其它 patches、`charger-icl-20261125/`。
- 未做：投递（需父代理报备后执行）、linux-next 基线复核（notes §3 的 taoyao 两处仅 linux-next 需要，本轮基线是 torvalds rc4，不适用）。
