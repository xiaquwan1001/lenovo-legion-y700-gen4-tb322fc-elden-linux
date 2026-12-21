# #934 `files/` 与 `extra/` 同 dst 各存一份：单源靠人记 ⇒ 改一处另一处不动（静默漂移）

**背景（2026-12-14，T135 余项 ③）**：`packaging/elden-userland/` 有两条真源口径 —— `files/` = 设备逐字快照
（同时是 `MANIFEST.tsv` 的 `repo_src` / 装机源），`extra/` = 设备上没有的、或从内联 initd 剥离出来的件
（部署入口显式引用）。两条口径同时写进注释，但**没有人机检「同一 dst 只能有一个源」**。

**读数（本轮现查）**

| 检验 | 命令 | 读数 |
|---|---|---|
| 真双源件数 | `find extra -type f \| sed 's\|^extra\|\|' \| sort` ∩ `MANIFEST` 第 1 列 | **5 件**：`/usr/local/sbin/{elden-bootlog,elden-bt-alias,elden-powerlog-mark,gunyah-modprobe,pstore-catch}.sh` |
| 当时是否已经分叉 | `diff -q extra/$p files/$p`（5 件逐件） | **逐字相同**（5/5）⇒ 这次只是巧合，没有任何机制保证下次仍然相同 |
| 谁在看这两处 | `grep -n 'extra/' tools/verify.sh scripts/deploy-desktop-shell.sh` | verify 的 C 段 `has_asset` = **MANIFEST 或 extra 命中即真**（两处任一有就算过）；部署脚本对 5 件**一处都没引用** ⇒ 改 `extra/` 副本完全不生效，改 `files/` 才生效 |

**为什么会这样**：`files/` 是 `sync-from-device.sh` 写的；`extra/` 是当初「从 initd 剥出来」时手写的。
设备换到 Debian/systemd 根后那几件落位了 ⇒ sync 把它们采进 `files/`，但 `extra/` 的旧副本没人删
（sync 只写 `files/`，从不清 `extra/`）。

**判据/纪律**

- 加静态断言（`verify.sh` **A2 段**）：`extra/` 下每个文件的 dst 不得出现在 `MANIFEST`；`MANIFEST` 的
  `repo_src` 也不得指向 `extra/`。两处任一命中即 **FAIL**（不是 WARN —— 这类漂移不会自己冒症状）。
- 去重方向：**留下 `files/` 侧**（MANIFEST/部署/在线比对都指向它），删 `extra/` 副本；反过来删 `files/`
  会让 MANIFEST 少行、`verify.sh` F 段的期望表与部署路径同时失配。
- 阴性对照（必须做）：往 `extra/` 塞回一个与 MANIFEST 同 dst 的副本 ⇒ A2 必须报
  `FAIL 双源：/usr/local/sbin/elden-bootlog.sh`；只跑正例（当前 0 双源）证明不了判据在链路上生效。
- 相关：#927/#930（判据自伤）、#933（先核前提再建判据）。

**指针**：`packaging/elden-userland/tools/verify.sh`（A2 段）· `packaging/elden-userland/extra/README.md`
（单源硬线）· `TASKS/next/T135.md` §「还没做的」③ · `archive/20261219-reports-old/userland-mirror-adjudication-20261127.md`（13 组历史裁定）
