# aw86927 v5 出件门（2026-12-07，全在本机复跑）

基线 = `build/replay-20261129/pristine-7.3.6` 的 `v7.3.6-base`（`41f5cbb1b`）。工作树 = `/tmp/aw86927-v5`（出件）与 `/tmp/aw86927-v5-e2e`（端到端复核）。

| 门 | 判据 | 读数 |
|---|---|---|
| G1 落树 | 6 枚按序 `git am` rc=0 | `am rc=0`；6/6 提交，HEAD tree `bd2e5ea5ddd9…` |
| G2 端到端一致 | 出件树与端到端重放树 **tree sha 相同** | `bd2e5ea5ddd97fba025546e04f634d87109e1f8e` = `bd2e5ea5ddd97fba025546e04f634d87109e1f8e` |
| G3 checkpatch | `--strict` 0 ERROR | **0 errors**。逐枚：4/6、5/6、6/6 = `0 errors, 0 warnings`；1/6、2/6 各 1 条 `Unknown commit id 'df53055c540f'`（本机 replay 树历史被压成单提交 ⇒ 无法解析，已用 GitHub API 证实该 sha = `Input: aw86927 - add support for Awinic AW86938` @ 2026-03-04，Fixes 标签**正确**）；3/6 无警告 |
| G4 编译 | `make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- W=1 KCFLAGS=-Werror drivers/input/misc/aw86927.o` | **rc=0、零 warning**（build-slot 取/放记录：`182053-401671-aw86927-v5e2e_module`） |
| G5 绑定校验 | `dt_binding_check` | **未重跑**：3/6 与 v4 逐字相同（v4 已 rc=0），本轮 diff 不触碰 binding |
| G6 mailinfo | 7 封 `git mailinfo` | 7/7 OK（`SEND.sh` 第 2 步实测） |

## 与 v4 的差异（只 5/6）

- `AW8693X_PLAYCFG3_AUTO_BST_MASK` → `AW8693X_PLAYCFG3_BRK_BST_MD_MASK`（BIT(2)），AUTO_BST 统一用 `AW86927_PLAYCFG3_AUTO_BST_MASK`（BIT(4)）；
- `aw86927_play_mode(RAM)` 对 AW8693x 额外清 `BRK_BST_MD`；
- `VBATCTRL` 三型统一写 `AW86927_VBATCTRL_VBAT_MODE_SW`（0，software tracked）；
- 5/6 提交信息重写为正确寄存器语义（v4 正文写的是「auto boost 在 bit 2」——即被推翻的假设）；
- 补 `Tested-by: Joonhoe Kim`（TB323FU，带寄存器读数）。

## 复现

```bash
T=/tmp/aw86927-v5; git -C /home/xuqianhui/y700-elden/build/replay-20261129/pristine-7.3.6 \
  worktree add --detach $T v7.3.6-base
cd $T && git am -q /…/aw86927-v5-prep-20261207/v5-000[1-6]-*.patch
cp /…/pristine-7.3.6/.config . && make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- olddefconfig
make -j6 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- W=1 KCFLAGS=-Werror drivers/input/misc/aw86927.o
cat /…/v5-000[1-6]-*.patch | ./scripts/checkpatch.pl --strict --no-tree -
```
