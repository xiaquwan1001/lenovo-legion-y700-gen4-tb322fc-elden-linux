# pstore/ram: 跳过与 initrd 重叠的 zone —— v1 在 2026-12-24 master 上的 rebase 备料

**STATUS: DRAFT / 备料（未发信、未改原目录；2026-12-24 QEMU full-chain smoke 与 ramoops/initrd A/B 已重跑通过，真机未上机）**。
原目录 `kernel/general/drafts/pstore-ram-initrd-overlap-20261116/` 原样保留。

## 1. 基线

- 真源 = torvalds/linux `master` = **`8e6c3adc3a617e5bc13163945af4cbece30ee0f3`**
  （2026-12-23 16:26:05 -0800，`Merge tag 'asm-generic-7.5' ...`），
  只读浅克隆于 `/tmp/linux-master`；`git apply --check` / `git am --3way` / W=1 均在该树做。
- 2026-12-24 只读现查：`initrd_phys_range` 在 torvalds master 与 linux-next master 都为 0；
  `fs/pstore/ram.c` 的 `initrd` 命中两边都为 0；主线没有同类修复。
  （`init/initramfs.c` 19297 B，`fs/pstore/ram.c` 26504 B，HTTP 200；见 `logs/12-facts-upstream.txt`。）

## 2. 本目录件

| 文件 | 说明 | sha256 |
|---|---|---|
| `0000-cover-letter.patch` | v1 cover，`base-commit` 更新到 `8e6c3adc3a61`，加 AI 披露 / SoB | `11a1acc2d2ed3a31036c021ebbe2d075c373096e890d0f8f3c03dc7345ae1c01` |
| `0001-init-initrd-add-initrd_phys_range.patch` | rebase 后 1/2 | `64092772014b54dec5ba1b6f9a710f1cb44e2282a3b14d03ad5e66a98df3caa6` |
| `0002-pstore-ram-skip-zones-overlapping-the-initrd.patch` | rebase 后 2/2 | `5eb29fd55f7070b601a786f43b989df0615f919124bee94910031ef88d1ad7c2` |

diffstat（两枚合计）：`3 files changed, 125 insertions(+), 24 deletions(-)`。

## 3. 相对 v1 改了什么

- **代码改动零变化**：`0002` 的 diff body 与 v1 逐字节相同（除 `index` 行缩写）；`0001` 只改
  `include/linux/initrd.h` hunk 的上下文与行号 —— 上游在 `#ifdef CONFIG_BLK_DEV_INITRD`
  内新增了 `extern unsigned long initrd_mem_end;`（`initrd.h:21`），v1 的 3 行上下文不再连续
  ⇒ `git apply --check` rc=1；新 hunk 以 `extern unsigned long initrd_mem_end;` 起头，
  把 `initrd_phys_range()` 声明放在 `wait_for_initramfs()` 之后（同一 `#ifdef` 分支），
  新增代码行一字未改。`0001` 的 `init/initramfs.c` hunk 仅行号从 768 移到 778。
- commit message 正文沿用 v1（未改写），只在 `---` 后加 `*** AI-assistance disclosure ***`
  段落（与 aw88461 v3 同形）并保留 `Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`。
- `0000-cover-letter.patch` 保留 v1 正文，`base-commit` 改为 `8e6c3adc3a61`，顶部加 AI 披露，
  diffstat 后加 SoB。

## 4. 门读数（2026-12-24，原始输出在 `logs/`）

| 门 | 命令 | 读数 |
|---|---|---|
| checkpatch（裸跑） | 空目录 `perl /tmp/linux-master/scripts/checkpatch.pl --strict --no-tree 0001 0002` | **0 errors**；`0001` 1 CHECK（头文件 `extern`）；`0002` 1 WARNING（`LINUX_VERSION_CODE` 既有行）+ 1 CHECK（新增 pmsg 分支缩进后的对齐，`fs/pstore/ram.c:851`）；rc=1 → `logs/00-checkpatch-raw.log` |
| checkpatch（ignore） | 同上 `--ignore=UNKNOWN_COMMIT_ID` | 计数相同（两次都没有 UNKNOWN_COMMIT_ID 报告）；rc=1 → `logs/01-checkpatch-ignore-unknown.log` |
| msg-style-check | `python3 kernel/upstream/scripts/msg-style-check.py <本目录>` | **VERDICT: RED**（`0000` 9 段 >3、`0002` 4 段 >3；`0001`/`0002` 另有 R1 块注释 17 行 WARN）。对照：原 v1 目录同一脚本也是 RED（8 段 / 4 段）⇒ 红项是 v1 已投文本沿用，本次未改写正文 → `logs/02-msg-style-check.log` |
| SoB | 两枚各 `grep -c '^Signed-off-by: Qianhui Xu ...$'` | 2/2 = 1（共 2 处） |
| ASCII | `LC_ALL=C grep -c '[^[:print:][:space:]]'` | 2/2 = 0 行非 ASCII |
| git mailinfo | 两枚逐枚 `git mailinfo` | 2/2 rc=0（Author/Email/Subject/Date 均可解析）→ `logs/03-mailinfo-sob-ascii.log` |
| apply-check | 干净 master worktree（`8e6c3adc3a61`）逐枚 `git apply --check` | **2/2 rc=0**（v1 0001 同树 rc=1，0002 rc=0）→ `logs/10-apply-check-am.log` |
| git am --3way | 同 master 干净 worktree 两枚顺序 `git am --3way` | **rc=0**，两 commit 落地，diffstat 与 v1 相同 → `logs/10-apply-check-am.log` |
| W=1 编译（可选） | `ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/build-w1 W=1 fs/pstore/ram.o init/initramfs.o`（defconfig + PSTORE/PSTORE_RAM/BLK_DEV_INITRD=y） | **rc=0**，0 warning → `logs/11-build-w1.log` |
| QEMU full-chain smoke | `timeout -k 5 300 device/scripts/qemu-full-chain-smoke.sh` | **PASS 4/4**（J1 Linux version / J2 EFI-stub 交接 / J3 initramfs 到 /init / J4 simpledrm，用时 15 s）→ `device/reports/artifacts/qemu-smoke-20261224/qemu-full-chain-smoke-20261224.log` |
| QEMU ramoops/initrd A/B（12-24 rebase 树重编内核） | 守卫版 = `/tmp/linux-master`（`957d208a4`+`e70e95073`），未守卫版 = `/tmp/linux-master-check`（`8e6c3adc3`）；均 arm64 defconfig + `PSTORE{,_RAM,_CONSOLE,_PMSG}`/`BLK_DEV_INITRD`，`-M virt,acpi=off` + 注入 ramoops 节点覆盖 initrd，脚本 `qemu-ramoops-initrd-ab.sh`（取自 `1c4149de0c`） | 守卫版 **PASS**：`ignoring console zone=2`、`Run /init=2`、`unpack failed=0`、`panic/oops=0`；未守卫版 **PASS(expect-fail)**：`Initramfs unpacking failed: invalid magic`（0.288954 s）→ `device/reports/artifacts/qemu-pstore-ab-20261224/` |

## 5. 仍存风险 / 未做

- **msg-style-check RED**：见上；若真要发 v2，需先决定是否压缩 `0000`/`0002` commit message
  段落并在 diff 外处理 R1 长注释（会改动已分析过的文本/注释，本 rebase 未动）。
- **真机 UEFI/GRUB 未重跑**：QEMU ramoops/initrd A/B 已于 2026-12-24 在 rebase 树重编内核重跑通过（见 §4 末两行）；
  真机 UEFI/GRUB 验证（v1 见 `kernel/general/drafts/pstore-ram-initrd-overlap-20261116/README.md`）
  按用户要求「上机留最后/睡觉期间零设备访问」未做，标 **未上机**。
- **未改收件面 / 未发信**：`0000` 仍按 v1 的 To/Cc 语义；ping 收件面以 `out/mail-20261209/`
  那边为准。
