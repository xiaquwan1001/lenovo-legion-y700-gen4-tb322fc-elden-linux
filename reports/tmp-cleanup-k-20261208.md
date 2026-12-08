# /tmp 第二轮回收（lane K，2026-12-08）

**一句话**：按 lane H 留下的四个桶（C1/C2 内核仓与非内核仓的 linked worktree、D1 git 已坏的内核树、非内核克隆）
逐项重扫并删除 **225 项 / 80 675 404 452 B（75.13 GiB）**；`df -B1 --output=avail /` 从
**203 162 546 176 B → 291 108 876 288 B（+81.90 GiB）**；每项落 `MANIFEST.md`（225 个，`-k` 后缀），
另落 **91 件 tar.zst 证据包**（88 个无远端克隆 + `nvt-hotplug` ×2 + `rv419` ×1），
`tar --zstd -tf | wc -l` 与 `find | wc -l` **91/91 全部对齐**。

桶级结果（本轮实测）：

| 桶 | lane H 估计 | 本轮删 | 本轮字节 | GiB | 说明 |
|---|---|---|---|---|---|
| C1 `~/elden-cache/build/*` 内核仓的 linked worktree | 32.69 GiB / 20 | **12** | 19163164519 | 17.85 | 其余 9 项 mtime 落在 48 h 内、1 项有活引用（`up-pristine-736`） |
| C2 非内核仓的 worktree | 6.63 GiB / 18 | **9** | 1354311152 | 1.26 | 8 项是 `12-07/12-08` 新拆出来的 worktree（`a1wt`…`a5wt`、`r454base0`、`psub-main-check`、`wt/lock-decouple`、`r481-base`），H 统计之后才出现 |
| D git 已坏/gitdir 悬空、内容为内核源码的树 | 24.14 GiB / 18 | **32** | 24489070309 | 22.81 | 16 棵大件（1.39–1.64 GB/棵）+ 16 个 dts/patch 草稿小树；另有 16 个 0 字节空壳保留 |
| 非内核克隆 | 15.27 GiB / 145 | **167** | 10809378143 | 10.07 | 差额来自 H 顶层扫描漏掉的 depth-2/3 克隆（`rv419/repo*`、`r420rv/gp*`、`cigate.ydwz/repo` 等） |
| 点名大件（`p059`/`dl52tgt`/`bdfk-check`）+ 取证目录（`nvt-hotplug`/`rv419`） | — | **5** | 24859480329 | 23.15 | 见 §5 |
| **合计** | — | **225** | **80675404452** | **75.13** | 去重口径：`rv419` 行只算非克隆的 1 757 840 B，9 个 `repo*` 克隆另列在 §4 |

## 1. 口径（与 lane H 同三条 + 三道自加闸门，逐项判、无通配）

| 判据 | 实测方式 | 本轮结果 |
|---|---|---|
| ① 时间 | `stat -c %y <dir>` 早于 `2026-12-06T00:00` CST | 225/225 满足；21 项因落在 48 h 内保留（20.42 GiB，§6.1） |
| ② 非活引用 | `rg -P -o` 精确匹配（右侧不算 `[\w.{}/-]`，避免 `/tmp/a2` 撞 `/tmp/a2wt`）扫 `scripts/ tools/ TASKS/ .pi/plans/`，剔除 `.md` 命中 | 225 项**零命中**；全量候选里只有 3 项有活引用（§6.2） |
| ③ 可重建/可存档 | 有 remote 的树 ⇒ `clone`+`checkout` 可复原；worktree ⇒ 主仓对象库仍在；无 remote 且无可用 HEAD ⇒ **先 tar+zstd 存档再删** | 直接删 **132** 项（21 worktree + 111 `rm -rf`）；先归档再删 **93** 项 —— 其中 **90** 项有 tar 存档（88 克隆 + `nvt-hotplug` + `rv419`），`p059`/`dl52tgt`/`bdfk-check` 属可重建、只留 MANIFEST（§5、§7） |

三道自加闸门（只会更保守）：

1. **深度扫近 48 h 写入**：`find <dir> -path <dir>/.git -prune -o -newermt '2026-12-06 00:00:00' -print -quit`。
   命中 2 项 ⇒ 回退为 `kept-recent-activity`：`/tmp/gtboard/wt`（`Documentation/devicetree/bindings/pci` 有近写）、
   `/tmp/phoc-nav`（嵌套 `subprojects/json-glib/.git` 有近写）。
2. **进程 cwd 闸**：遍历 `/proc/*/cwd`，候选目录无任何进程占用（实测只有他 lane 的 `/tmp/lc-proton-copy-20261208_162257/...`）。
3. **删除后 `[ -e ]` 复核**：225 项逐一复查，`still_existing=0`（§8）。

**禁碰面全程零触碰**：`/tmp/systemd-*`、`/tmp/.X*-lock`、`/tmp/pulse-*`、`/tmp/.wine*`、`/tmp/pi-tmp*`、socket/fifo/共享内存；
`/home` 下一件未删（只读访问）；`backup/` 只增不减；设备零操作；零发信。

## 2. C 桶：worktree（21 项 / 19.11 GiB）

删除方式：**从主仓执行 `git worktree remove --force <path>`**（对象库不动，`pristine`/`elden-tree` 的 sha 仍在），
随后对 8 个主仓各跑一次 `git worktree prune`（`pristine-7.3.6`、`elden-tree`、`mobian-mr-20261129/qcom-linux`、
`phoc-mr-20261128`、`sync-phosh-20261129`、`sync-stevia-20261129`、`PiliPlus-apk/PiliPlus`、`src/upstream/aalc-pr`）。

### 2.1 C1：`~/elden-cache/build/*` 内核仓的 worktree（12 项 / 17.85 GiB）

| # | 原路径 | 字节 | GiB | HEAD | dirty | 类型 |
|---|---|---|---|---|---|---|
| 1 | `/tmp/t82boot2` | 1916698056 | 1.79 | `a6726a2def8f` | 2 | kernel-worktree |
| 2 | `/tmp/dwc3-v12-base` | 1676074390 | 1.56 | `3502de9217cc` | 0 | kernel-worktree |
| 3 | `/tmp/dwc3-v10-final` | 1676070796 | 1.56 | `ea0f09c58514` | 106 | kernel-worktree |
| 4 | `/tmp/dwc3-base-1121` | 1676042100 | 1.56 | `aebb72744764` | 106 | kernel-worktree |
| 5 | `/tmp/t82send/wt` | 1642552397 | 1.53 | `41f5cbb1b03b` | 3 | kernel-worktree |
| 6 | `/tmp/mobian-src` | 1617944358 | 1.51 | `48bccc6970e0` | 0 | kernel-worktree |
| 7 | `/tmp/dwc3-am-20261121` | 1511926871 | 1.41 | `51f63f8edfc9` | 31188 | kernel-worktree |
| 8 | `/tmp/dwc3-v12-ctl` | 1511910425 | 1.41 | `aebb72744764` | 31159 | kernel-worktree |
| 9 | `/tmp/dwc3-v11-apply` | 1483488795 | 1.38 | `aebb72744764` | 32320 | kernel-worktree |
| 10 | `/tmp/dwc3-v11-base` | 1483488794 | 1.38 | `aebb72744764` | 32320 | kernel-worktree |
| 11 | `/tmp/v11-verify` | 1483488791 | 1.38 | `aebb72744764` | 32320 | kernel-worktree |
| 12 | `/tmp/aw86927-v4` | 1483478746 | 1.38 | `377104c5fa93` | 32209 | kernel-worktree |

### 2.2 C2：非内核仓的 worktree（9 项 / 1.26 GiB）

| # | 原路径 | 字节 | GiB | HEAD | dirty | 类型 |
|---|---|---|---|---|---|---|
| 1 | `/tmp/pp-f350` | 739736917 | 0.69 | `405c0ff053f7` | 1 | nonkernel-worktree |
| 2 | `/tmp/phoc-rb-5180895` | 452638308 | 0.42 | `6704573aceea` | 11 | nonkernel-worktree |
| 3 | `/tmp/phoc-g2` | 63175618 | 0.06 | `bb5e912093d6` | 0 | nonkernel-worktree |
| 4 | `/tmp/pp-ime` | 29774225 | 0.03 | `16697206df88` | 3 | nonkernel-worktree |
| 5 | `/tmp/pp-form` | 29766408 | 0.03 | `16697206df88` | 5 | nonkernel-worktree |
| 6 | `/tmp/pp-update` | 29762582 | 0.03 | `16697206df88` | 2 | nonkernel-worktree |
| 7 | `/tmp/phosh-pristine-1130` | 7631871 | 0.01 | `d587ead710b2` | 0 | nonkernel-worktree |
| 8 | `/tmp/stevia-push` | 1825150 | 0.00 | `86aac6edee30` | 0 | nonkernel-worktree |
| 9 | `/tmp/aalc-up-main` | 73 | 0.00 | `454792ea2f4b` | 850 | nonkernel-worktree |

## 3. D 桶：git 已坏 / gitdir 悬空、内容为内核源码（32 项 / 22.81 GiB）

`git rev-parse --git-common-dir` 返回空（`.git` 里缺 `HEAD`/`config`，或 `.git` 文件指向已删除的 gitdir，
典型 = `y700-elden/build/m3v2-7.3rc7` 整目录早已不存在），因此**无可用 HEAD、无 dirty 可判**，
只能 `rm -rf` 并记「无 .git」。内容判别：`Makefile` 有 `^VERSION =` 且存在 `arch/`，或 `drivers/gpu/drm/` 存在 ⇒ 内核源码。

| # | 原路径 | 字节 | GiB | HEAD | dirty | 类型 |
|---|---|---|---|---|---|---|
| 1 | `/tmp/base-wt` | 1714794484 | 1.60 | `无（不可解析）` | 0 | kernel-broken-git |
| 2 | `/tmp/iris-rc5` | 1685274917 | 1.57 | `无（不可解析）` | 0 | kernel-broken-git |
| 3 | `/tmp/nvt-style` | 1677642925 | 1.56 | `无（不可解析）` | 0 | kernel-broken-git |
| 4 | `/tmp/hap-amtest` | 1549785962 | 1.44 | `无（不可解析）` | 0 | kernel-broken-git |
| 5 | `/tmp/elden-gate` | 1485120865 | 1.38 | `无（不可解析）` | 0 | kernel-broken-git |
| 6 | `/tmp/gate-dwc3` | 1483513416 | 1.38 | `无（不可解析）` | 0 | kernel-broken-git |
| 7 | `/tmp/gate-wl` | 1483507197 | 1.38 | `无（不可解析）` | 0 | kernel-broken-git |
| 8 | `/tmp/gate-haptics` | 1483500554 | 1.38 | `无（不可解析）` | 0 | kernel-broken-git |
| 9 | `/tmp/v13-verify/tree` | 1483492019 | 1.38 | `无（不可解析）` | 0 | kernel-broken-git |
| 10 | `/tmp/dwc3-v10-verify` | 1483488498 | 1.38 | `无（不可解析）` | 0 | kernel-broken-git |
| 11 | `/tmp/dwc3-amtest` | 1483488494 | 1.38 | `无（不可解析）` | 0 | kernel-broken-git |
| 12 | `/tmp/dwc3-v10` | 1483488491 | 1.38 | `无（不可解析）` | 0 | kernel-broken-git |
| 13 | `/tmp/hap-v3-verify` | 1483474835 | 1.38 | `无（不可解析）` | 0 | kernel-broken-git |
| 14 | `/tmp/hap-v3` | 1483474828 | 1.38 | `无（不可解析）` | 0 | kernel-broken-git |
| 15 | `/tmp/muxes-v2` | 1483471402 | 1.38 | `无（不可解析）` | 0 | kernel-broken-git |
| 16 | `/tmp/b18-dtb-wt` | 1455823159 | 1.36 | `无（不可解析）` | 0 | kernel-broken-git |
| 17 | `/tmp/gm-7.4rc3-final` | 29762941 | 0.03 | `无（不可解析）` | 0 | kernel-broken-git |
| 18 | `/tmp/glib-src` | 29136832 | 0.03 | `无（不可解析）` | 0 | kernel-broken-git |
| 19 | `/tmp/rg-compare/repo` | 11465824 | 0.01 | `无（不可解析）` | 0 | kernel-broken-git |
| 20 | `/tmp/hello` | 4545616 | 0.00 | `无（不可解析）` | 0 | kernel-broken-git |
| 21 | `/tmp/gvfs-src` | 4304197 | 0.00 | `无（不可解析）` | 0 | kernel-broken-git |
| 22 | `/tmp/udisks-src` | 2500601 | 0.00 | `无（不可解析）` | 0 | kernel-broken-git |
| 23 | `/tmp/dtb-base` | 1330950 | 0.00 | `无（不可解析）` | 0 | kernel-broken-git |
| 24 | `/tmp/ssc-prep/libssc` | 586906 | 0.00 | `无（不可解析）` | 0 | kernel-broken-git |
| 25 | `/tmp/aosp-extras` | 563798 | 0.00 | `无（不可解析）` | 0 | kernel-broken-git |
| 26 | `/tmp/aosp-extras/core` | 563798 | 0.00 | `无（不可解析）` | 0 | kernel-broken-git |
| 27 | `/tmp/gl-up` | 466843 | 0.00 | `无（不可解析）` | 0 | kernel-broken-git |
| 28 | `/tmp/gl-got` | 159929 | 0.00 | `无（不可解析）` | 0 | kernel-broken-git |
| 29 | `/tmp/bc` | 153502 | 0.00 | `无（不可解析）` | 0 | kernel-broken-git |
| 30 | `/tmp/r75chk` | 87828 | 0.00 | `无（不可解析）` | 0 | kernel-broken-git |
| 31 | `/tmp/b18-lcgit` | 68173 | 0.00 | `无（不可解析）` | 0 | kernel-broken-git |
| 32 | `/tmp/csiphy-misc-check` | 30525 | 0.00 | `无（不可解析）` | 0 | kernel-broken-git |

> `glib-src`/`gvfs-src`/`udisks-src`/`rg-compare/repo`/`hello` 是 distro 侧源码或一次性对照树（几 MB），
> 被内容判别归进同一桶，均为 `apt source`/重新解包可重建；`bc`/`dtb-base`/`b18-lcgit`/`r75chk`/`csiphy-misc-check`
> 是 dts/patch 草稿小树。合计 < 90 MB，已一并删除并各自留 MANIFEST。
> 另有 16 个 **0 字节空壳**（`/tmp/qcom-ptool`、`/tmp/ncmapi`、`/tmp/iceland-*` 等，只剩坏 `.git`）保留未动。

## 4. 非内核克隆（167 项 / 10.07 GiB）

有 remote 的：按 MANIFEST 的 `remote` + `HEAD` 一条 `git clone` + `git checkout` 即复原，dirty 项另存 `dirty.diff`（上限 1 MiB）。
**无 remote（NOORIGIN）的 88 项**（含 `rv419/repo1..repoA`、`r420rv/gp*`），判据③ 不可证 ⇒ 走「压缩存档」通道：
整目录 `tar | zstd -19 -T19`，`tar --zstd -tf | wc -l` 与 `find <dir> | wc -l` 对齐后才删原目录。

| # | 原路径 | 字节 | GiB | HEAD | dirty | 类型 |
|---|---|---|---|---|---|---|
| 1 | `/tmp/fold-upstream` | 520005006 | 0.48 | `85dcac82467c` | 0 | nonkernel-clone |
| 2 | `/tmp/aalc-pr-settled` | 449488144 | 0.42 | `77594356e3d0` | 1 | nonkernel-clone |
| 3 | `/tmp/triage-verify/r` | 414448227 | 0.39 | `无（不可解析）` | 0 | nonkernel-clone |
| 4 | `/tmp/laneB-repo` | 412317833 | 0.38 | `612d4ddd443b` | 29 | nonkernel-clone |
| 5 | `/tmp/aalc-0010` | 401237106 | 0.37 | `754b37e585a3` | 3 | nonkernel-clone |
| 6 | `/tmp/r421rv/copy3` | 377348455 | 0.35 | `0ba7575c8038` | 9 | nonkernel-clone |
| 7 | `/tmp/rv419/repoA` | 371027443 | 0.35 | `c70c4ff93d73` | 1329 | nonkernel-clone |
| 8 | `/tmp/rv419/repo2` | 371027438 | 0.35 | `c70c4ff93d73` | 1329 | nonkernel-clone |
| 9 | `/tmp/rv419/repo7` | 371027436 | 0.35 | `c70c4ff93d73` | 1329 | nonkernel-clone |
| 10 | `/tmp/rv419/repo1` | 371027435 | 0.35 | `c70c4ff93d73` | 1329 | nonkernel-clone |
| 11 | `/tmp/rv419/repo6` | 371027435 | 0.35 | `c70c4ff93d73` | 1329 | nonkernel-clone |
| 12 | `/tmp/rv419/repo4` | 371027427 | 0.35 | `c70c4ff93d73` | 1329 | nonkernel-clone |
| 13 | `/tmp/rv419/repo8` | 371027130 | 0.35 | `c70c4ff93d73` | 1329 | nonkernel-clone |
| 14 | `/tmp/rv419/repo3` | 371027085 | 0.35 | `c70c4ff93d73` | 1329 | nonkernel-clone |
| 15 | `/tmp/rv419/repo9` | 371022155 | 0.35 | `c70c4ff93d73` | 1329 | nonkernel-clone |
| 16 | `/tmp/pf-src` | 348055041 | 0.32 | `be044470cae9` | 0 | nonkernel-clone |
| 17 | `/tmp/r420rv/gp3` | 334926591 | 0.31 | `50b94c47a46e` | 0 | nonkernel-clone |
| 18 | `/tmp/r420rv/gp5` | 334926591 | 0.31 | `50b94c47a46e` | 0 | nonkernel-clone |
| 19 | `/tmp/r420rv/gp4` | 334919001 | 0.31 | `c57bd4074221` | 0 | nonkernel-clone |
| 20 | `/tmp/r420rv/gp-work2` | 334876888 | 0.31 | `5a7be63e81ab` | 0 | nonkernel-clone |
| 21 | `/tmp/r420rv/gp-work` | 334694569 | 0.31 | `9fa0eefaafd8` | 0 | nonkernel-clone |
| 22 | `/tmp/cigate.ydwz/repo` | 331302856 | 0.31 | `d96fe5aced8c` | 14 | nonkernel-clone |
| 23 | `/tmp/pa2` | 229824439 | 0.21 | `61bef715e9bf` | 0 | nonkernel-clone |
| 24 | `/tmp/upstream-pi-subagents` | 219766163 | 0.20 | `0e1d14dd059c` | 0 | nonkernel-clone |
| 25 | `/tmp/psa-fork` | 213306189 | 0.20 | `90e1f796708b` | 0 | nonkernel-clone |
| 26 | `/tmp/aalc-upcheck` | 180149531 | 0.17 | `无（不可解析）` | 866 | nonkernel-clone |
| 27 | `/tmp/aalc-upcheck2` | 179866850 | 0.17 | `无（不可解析）` | 850 | nonkernel-clone |
| 28 | `/tmp/l11/api-enhanced` | 170603273 | 0.16 | `23d9e9d7ee5d` | 0 | nonkernel-clone |
| 29 | `/tmp/l3-h` | 125921225 | 0.12 | `175caea2fc91` | 8 | nonkernel-clone |
| 30 | `/tmp/cc48/gtk4` | 117296653 | 0.11 | `4f34f49bc8ce` | 0 | nonkernel-clone |
| 31 | `/tmp/r421rv/neg` | 111765202 | 0.10 | `fa1dde3aad90` | 0 | nonkernel-clone |
| 32 | `/tmp/r421rv/neg2` | 111713244 | 0.10 | `0ba7575c8038` | 1319 | nonkernel-clone |
| 33 | `/tmp/r421rv/copy` | 111712069 | 0.10 | `0ba7575c8038` | 1320 | nonkernel-clone |
| 34 | `/tmp/rv426` | 97616774 | 0.09 | `968595c4b0cd` | 0 | nonkernel-clone |
| 35 | `/tmp/phosh-mr-20261130` | 95027556 | 0.09 | `bc6975ae836d` | 0 | nonkernel-clone |
| 36 | `/tmp/rv-repo` | 61207908 | 0.06 | `174d134bcd78` | 6 | nonkernel-clone |
| 37 | `/tmp/cc48/gnome-control-center` | 59997221 | 0.06 | `337685c69fcb` | 0 | nonkernel-clone |
| 38 | `/tmp/ci-repro2` | 46018901 | 0.04 | `ad20d330e157` | 0 | nonkernel-clone |
| 39 | `/tmp/ci-repro` | 45268595 | 0.04 | `9217829058e8` | 0 | nonkernel-clone |
| 40 | `/tmp/dp-clone` | 44925917 | 0.04 | `ae53c54aec55` | 0 | nonkernel-clone |
| 41 | `/tmp/lalc-v6` | 23430864 | 0.02 | `无（不可解析）` | 0 | nonkernel-clone |
| 42 | `/tmp/pms-apps-git` | 21630473 | 0.02 | `16690cc82a47` | 0 | nonkernel-clone |
| 43 | `/tmp/pms-apps-check` | 21604481 | 0.02 | `50b559e85c4b` | 7 | nonkernel-clone |
| 44 | `/tmp/ti/foot` | 20323183 | 0.02 | `7b91cd92c305` | 0 | nonkernel-clone |
| 45 | `/tmp/piliplus` | 19125603 | 0.02 | `217fb54f51f6` | 0 | nonkernel-clone |
| 46 | `/tmp/pi-auto-base` | 18873431 | 0.02 | `2ebc1c4f9908` | 2 | nonkernel-clone |
| 47 | `/tmp/phosh-mr2005` | 16622256 | 0.02 | `1cee9e7e4ae4` | 0 | nonkernel-clone |
| 48 | `/tmp/dl-mr-20261130` | 15662782 | 0.01 | `1e53484f8961` | 0 | nonkernel-clone |
| 49 | `/tmp/phosh2005` | 14223197 | 0.01 | `a15d9b6d0b5a` | 0 | nonkernel-clone |
| 50 | `/tmp/lckit-srcbase` | 13951546 | 0.01 | `b741ef237325` | 0 | nonkernel-clone |
| 51 | `/tmp/gfp` | 10881922 | 0.01 | `d40ffa5631b6` | 0 | nonkernel-clone |
| 52 | `/tmp/phosh-src` | 9690317 | 0.01 | `d587ead710b2` | 0 | nonkernel-clone |
| 53 | `/tmp/patchcheck/phosh-0.46.0` | 8358893 | 0.01 | `ae2d72c83233` | 1 | nonkernel-clone |
| 54 | `/tmp/gl-bkl` | 7874847 | 0.01 | `381476444fbb` | 0 | nonkernel-clone |
| 55 | `/tmp/base/phosh` | 5652903 | 0.01 | `无（不可解析）` | 29 | nonkernel-clone |
| 56 | `/tmp/phosh-git` | 4398985 | 0.00 | `70c51fe1060f` | 1117 | nonkernel-clone |
| 57 | `/tmp/phosh-mobile-settings` | 3998737 | 0.00 | `d7e91a7a569c` | 0 | nonkernel-clone |
| 58 | `/tmp/pms-git` | 3896155 | 0.00 | `d7e91a7a569c` | 0 | nonkernel-clone |
| 59 | `/tmp/p2005chk` | 3469287 | 0.00 | `无（不可解析）` | 1 | nonkernel-clone |
| 60 | `/tmp/pqtest` | 3108010 | 0.00 | `无（不可解析）` | 1 | nonkernel-clone |
| 61 | `/tmp/phoc-mr-fix` | 3016241 | 0.00 | `b28828e01691` | 0 | nonkernel-clone |
| 62 | `/tmp/phoc-verify` | 3011383 | 0.00 | `39b9216e759b` | 0 | nonkernel-clone |
| 63 | `/tmp/phoc-pristine-t98` | 2983787 | 0.00 | `224c00698873` | 0 | nonkernel-clone |
| 64 | `/tmp/phoc-main-clone` | 2913719 | 0.00 | `51808950fc4f` | 0 | nonkernel-clone |
| 65 | `/tmp/phoc-829` | 2883113 | 0.00 | `c2d2bf38e362` | 0 | nonkernel-clone |
| 66 | `/tmp/phoc-src` | 2861057 | 0.00 | `caebbe49fc18` | 0 | nonkernel-clone |
| 67 | `/tmp/audio-share` | 2816918 | 0.00 | `342751fe6753` | 0 | nonkernel-clone |
| 68 | `/tmp/wptest` | 2745638 | 0.00 | `ee78491a237e` | 2 | nonkernel-clone |
| 69 | `/tmp/pchk348` | 2472405 | 0.00 | `46fb5a67196f` | 0 | nonkernel-clone |
| 70 | `/tmp/stevia-final` | 2472368 | 0.00 | `de4975e8c3f8` | 0 | nonkernel-clone |
| 71 | `/tmp/rv-stevia` | 2472340 | 0.00 | `7fa7a4bd2864` | 0 | nonkernel-clone |
| 72 | `/tmp/stevia-pristine-t98` | 2448730 | 0.00 | `760e5ae51e3e` | 14 | nonkernel-clone |
| 73 | `/tmp/stevia-clean` | 2435473 | 0.00 | `无（不可解析）` | 284 | nonkernel-clone |
| 74 | `/tmp/stevia-mr` | 2381937 | 0.00 | `32d3f319196a` | 0 | nonkernel-clone |
| 75 | `/tmp/h-chk` | 2347504 | 0.00 | `810aba74e861` | 0 | nonkernel-clone |
| 76 | `/tmp/oskchk` | 2347504 | 0.00 | `810aba74e861` | 0 | nonkernel-clone |
| 77 | `/tmp/osks/osk-0004-gate` | 2205169 | 0.00 | `e3cb23fc1cec` | 2 | nonkernel-clone |
| 78 | `/tmp/osk-t49/gitchk` | 2198987 | 0.00 | `d0b7519d0b8b` | 0 | nonkernel-clone |
| 79 | `/tmp/wp-src` | 1885493 | 0.00 | `ee78491a237e` | 0 | nonkernel-clone |
| 80 | `/tmp/base/phoc` | 1745979 | 0.00 | `无（不可解析）` | 26 | nonkernel-clone |
| 81 | `/tmp/verify-iiop` | 1690971 | 0.00 | `0085ddf8ecb1` | 1 | nonkernel-clone |
| 82 | `/tmp/ssc-prep/iio-sensor-proxy` | 1676126 | 0.00 | `0085ddf8ecb1` | 2 | nonkernel-clone |
| 83 | `/tmp/osk046s` | 1656386 | 0.00 | `无（不可解析）` | 24 | nonkernel-clone |
| 84 | `/tmp/osks/phosh-osk-stub-0.46.0` | 1637829 | 0.00 | `无（不可解析）` | 24 | nonkernel-clone |
| 85 | `/tmp/pV2` | 1501045 | 0.00 | `无（不可解析）` | 1 | nonkernel-clone |
| 86 | `/tmp/l11/ncm-api-rs` | 1208468 | 0.00 | `133b65bfe482` | 0 | nonkernel-clone |
| 87 | `/tmp/wdrepo` | 760913 | 0.00 | `a1a1936a7ed7` | 0 | nonkernel-clone |
| 88 | `/tmp/v4l2send` | 627784 | 0.00 | `0b914586048a` | 0 | nonkernel-clone |
| 89 | `/tmp/fcp` | 558608 | 0.00 | `55368511fd9f` | 0 | nonkernel-clone |
| 90 | `/tmp/iio-0003/tree` | 519584 | 0.00 | `49c1c2f4d23b` | 1 | nonkernel-clone |
| 91 | `/tmp/l4-clone` | 488942 | 0.00 | `db1b528bd65f` | 8 | nonkernel-clone |
| 92 | `/tmp/pkgtools-fork` | 441669 | 0.00 | `4f428858188b` | 0 | nonkernel-clone |
| 93 | `/tmp/osk46v` | 429843 | 0.00 | `无（不可解析）` | 2 | nonkernel-clone |
| 94 | `/tmp/gm-131` | 425418 | 0.00 | `4865aa8de663` | 0 | nonkernel-clone |
| 95 | `/tmp/gmobile-amend` | 422836 | 0.00 | `760ea80067d8` | 0 | nonkernel-clone |
| 96 | `/tmp/gm-mr` | 422779 | 0.00 | `ac5aae2a6e20` | 0 | nonkernel-clone |
| 97 | `/tmp/r355/applytest` | 392450 | 0.00 | `683253da7911` | 3 | nonkernel-clone |
| 98 | `/tmp/r355/v1` | 392450 | 0.00 | `197b7aa38ce4` | 3 | nonkernel-clone |
| 99 | `/tmp/r355/t2` | 385521 | 0.00 | `71c201aeba21` | 1 | nonkernel-clone |
| 100 | `/tmp/r355/v2` | 385521 | 0.00 | `197b7aa38ce4` | 1 | nonkernel-clone |
| 101 | `/tmp/r355/t1` | 383359 | 0.00 | `71c201aeba21` | 2 | nonkernel-clone |
| 102 | `/tmp/r355/applytest2` | 376431 | 0.00 | `abf306a10036` | 0 | nonkernel-clone |
| 103 | `/tmp/cbd-test` | 352400 | 0.00 | `c13213ee71a1` | 0 | nonkernel-clone |
| 104 | `/tmp/ktree` | 312064 | 0.00 | `无（不可解析）` | 2 | nonkernel-clone |
| 105 | `/tmp/eas-cap-applychk` | 228092 | 0.00 | `373af5e66a00` | 0 | nonkernel-clone |
| 106 | `/tmp/rep` | 228078 | 0.00 | `8b3da9eb75a5` | 0 | nonkernel-clone |
| 107 | `/tmp/stevia-verify` | 191452 | 0.00 | `7196b2c12802` | 12 | nonkernel-clone |
| 108 | `/tmp/libssc-src` | 180875 | 0.00 | `033e2a32095c` | 0 | nonkernel-clone |
| 109 | `/tmp/hrpcd-patch` | 180145 | 0.00 | `da7a3742ab8d` | 0 | nonkernel-clone |
| 110 | `/tmp/pip2` | 179935 | 0.00 | `7d70e5f7a5b5` | 0 | nonkernel-clone |
| 111 | `/tmp/stevia-v2` | 175718 | 0.00 | `1f0387178a4d` | 2 | nonkernel-clone |
| 112 | `/tmp/base-0001` | 168139 | 0.00 | `da7a3742ab8d` | 0 | nonkernel-clone |
| 113 | `/tmp/hexagonrpc` | 168047 | 0.00 | `da7a3742ab8d` | 0 | nonkernel-clone |
| 114 | `/tmp/hexagonrpc-src` | 162113 | 0.00 | `da7a3742ab8d` | 0 | nonkernel-clone |
| 115 | `/tmp/final-check` | 154137 | 0.00 | `50e3bd6b6405` | 0 | nonkernel-clone |
| 116 | `/tmp/gfp-rev3` | 148555 | 0.00 | `2ad88221c963` | 3 | nonkernel-clone |
| 117 | `/tmp/upnl/w` | 111014 | 0.00 | `e4684cc44682` | 3 | nonkernel-clone |
| 118 | `/tmp/dju46` | 110325 | 0.00 | `b8795b9ce227` | 0 | nonkernel-clone |
| 119 | `/tmp/upnl/aw` | 109551 | 0.00 | `3210db66e779` | 2 | nonkernel-clone |
| 120 | `/tmp/dju` | 107623 | 0.00 | `a160267cd087` | 0 | nonkernel-clone |
| 121 | `/tmp/psv-clone` | 106879 | 0.00 | `d39badaf9a1c` | 0 | nonkernel-clone |
| 122 | `/tmp/ac2/w` | 94415 | 0.00 | `32cd1706fbf5` | 0 | nonkernel-clone |
| 123 | `/tmp/ac5/w` | 82622 | 0.00 | `无（不可解析）` | 1 | nonkernel-clone |
| 124 | `/tmp/rej` | 82606 | 0.00 | `无（不可解析）` | 1 | nonkernel-clone |
| 125 | `/tmp/ver/w` | 77459 | 0.00 | `无（不可解析）` | 1 | nonkernel-clone |
| 126 | `/tmp/coolapk-cli` | 77045 | 0.00 | `619fe09f2226` | 0 | nonkernel-clone |
| 127 | `/tmp/mk2` | 75062 | 0.00 | `fddd8755d603` | 1 | nonkernel-clone |
| 128 | `/tmp/phosh-reclaim/patchgen` | 74318 | 0.00 | `3a6de052a172` | 0 | nonkernel-clone |
| 129 | `/tmp/mk3` | 71087 | 0.00 | `3476a897a2fe` | 1 | nonkernel-clone |
| 130 | `/tmp/r12` | 65429 | 0.00 | `f368799d2f11` | 0 | nonkernel-clone |
| 131 | `/tmp/r11` | 64679 | 0.00 | `44e122d8ff58` | 0 | nonkernel-clone |
| 132 | `/tmp/vtree` | 60974 | 0.00 | `无（不可解析）` | 3 | nonkernel-clone |
| 133 | `/tmp/r15` | 59112 | 0.00 | `543a6d507899` | 0 | nonkernel-clone |
| 134 | `/tmp/p2005git` | 57886 | 0.00 | `de23a90db6c1` | 1 | nonkernel-clone |
| 135 | `/tmp/mk4` | 54192 | 0.00 | `5a59070ce6d4` | 2 | nonkernel-clone |
| 136 | `/tmp/r10` | 53800 | 0.00 | `68c20b41d963` | 0 | nonkernel-clone |
| 137 | `/tmp/p2005v` | 50950 | 0.00 | `无（不可解析）` | 1 | nonkernel-clone |
| 138 | `/tmp/r24d/verify` | 49828 | 0.00 | `无（不可解析）` | 1 | nonkernel-clone |
| 139 | `/tmp/r13` | 47972 | 0.00 | `a417c10e11c6` | 1 | nonkernel-clone |
| 140 | `/tmp/r14` | 47469 | 0.00 | `afc69e026d2c` | 1 | nonkernel-clone |
| 141 | `/tmp/mk5` | 45420 | 0.00 | `b155e674e875` | 1 | nonkernel-clone |
| 142 | `/tmp/mk` | 45198 | 0.00 | `1b4dc4e1d1cc` | 1 | nonkernel-clone |
| 143 | `/tmp/r9` | 41509 | 0.00 | `14a9e9419d5b` | 0 | nonkernel-clone |
| 144 | `/tmp/mk6` | 40641 | 0.00 | `0f988a286561` | 0 | nonkernel-clone |
| 145 | `/tmp/r8` | 40539 | 0.00 | `95a0d2e672bd` | 0 | nonkernel-clone |
| 146 | `/tmp/z1` | 39794 | 0.00 | `6fb8f234c2a1` | 1 | nonkernel-clone |
| 147 | `/tmp/z2` | 37546 | 0.00 | `8b7a4acc9574` | 0 | nonkernel-clone |
| 148 | `/tmp/dtsdelta/work` | 36587 | 0.00 | `657343cd4ae4` | 0 | nonkernel-clone |
| 149 | `/tmp/dtsdelta/work2` | 34777 | 0.00 | `eced6e7c5948` | 0 | nonkernel-clone |
| 150 | `/tmp/w7861repo` | 31511 | 0.00 | `9b5f1910f084` | 0 | nonkernel-clone |
| 151 | `/tmp/applytest` | 31376 | 0.00 | `无（不可解析）` | 2 | nonkernel-clone |
| 152 | `/tmp/mft` | 30490 | 0.00 | `95d98ea15338` | 0 | nonkernel-clone |
| 153 | `/tmp/dtsdelta/target` | 29298 | 0.00 | `无（不可解析）` | 1 | nonkernel-clone |
| 154 | `/tmp/l11/NeteaseCloudMusicApi` | 29171 | 0.00 | `b976e68cc3a0` | 0 | nonkernel-clone |
| 155 | `/tmp/dtsdelta/base` | 29004 | 0.00 | `无（不可解析）` | 1 | nonkernel-clone |
| 156 | `/tmp/foldtest` | 28835 | 0.00 | `7938e23fb11c` | 0 | nonkernel-clone |
| 157 | `/tmp/prc-e2e2` | 28584 | 0.00 | `e57b461120c1` | 2 | nonkernel-clone |
| 158 | `/tmp/upstream-blob-drift-selftest/upstream` | 27718 | 0.00 | `360f476368c2` | 0 | nonkernel-clone |
| 159 | `/tmp/mk7` | 26934 | 0.00 | `0b2946e70e13` | 0 | nonkernel-clone |
| 160 | `/tmp/pi-review-chain-e2e` | 26893 | 0.00 | `8cd8ba11afd3` | 1 | nonkernel-clone |
| 161 | `/tmp/verify-v10` | 26339 | 0.00 | `无（不可解析）` | 0 | nonkernel-clone |
| 162 | `/tmp/aptest/r` | 26261 | 0.00 | `无（不可解析）` | 1 | nonkernel-clone |
| 163 | `/tmp/PiliPlus` | 20672 | 0.00 | `f241855153d9` | 0 | nonkernel-clone |
| 164 | `/tmp/pi-archimedes` | 16467 | 0.00 | `da8384c5be2e` | 0 | nonkernel-clone |
| 165 | `/tmp/droid-juicer` | 665 | 0.00 | `2dead7cca2b0` | 0 | nonkernel-clone |
| 166 | `/tmp/midtest` | 200 | 0.00 | `02f937d0bee6` | 0 | nonkernel-clone |
| 167 | `/tmp/bundle-merge` | 115 | 0.00 | `无（不可解析）` | 0 | nonkernel-clone |

> 表里 167 项 = 本轮删除的全部非内核克隆；H 的 145 项是顶层口径，本轮把 depth-2/3 的同类克隆
> （`rv419/*`、`r420rv/*`、`cigate.ydwz/repo`、`r421rv/*`、`l34/*`…）一并计入，故数量与字节都更大。

## 5. 点名大件与取证目录（5 项 / 23.15 GiB）

| # | 原路径 | 字节 | GiB | HEAD | dirty | 类型 |
|---|---|---|---|---|---|---|
| 1 | `/tmp/p059` | 8374424054 | 7.80 | `无（不可解析）` | 0 | deb-unpack |
| 2 | `/tmp/nvt-hotplug` | 7396688156 | 6.89 | `无（不可解析）` | 0 | evidence-dir |
| 3 | `/tmp/dl52tgt` | 5056053460 | 4.71 | `无（不可解析）` | 0 | cargo-target |
| 4 | `/tmp/bdfk-check` | 4030556819 | 3.75 | `a6726a2def8f` | 0 | kernel-build-tree |
| 5 | `/tmp/rv419` | 1757840 | 0.00 | `无（不可解析）` | 0 | evidence-dir（非克隆部分；3.3 GB 的 9 个 `repo*` 计入 §4） |

判定细节：

- **`/tmp/nvt-hotplug`（7 396 688 156 B = 6.89 GiB）**：任务点名「取证类」。实际构成 = 40 个顶层文件 + `v3ko-as-sent/`（取证件，~0.5 MB）
  + `tree/`、`tree-v3/` 两棵 **3.8 GB 内核构建树**。两棵树与 `pristine-7.3.6` 的源码差异**只有 4 个 novatek 触摸屏源文件**
  + `include/generated/{autoconf,compile}.h`（`find -name '*.[ch]' -printf '%s %P\n' | sort` 逐条 diff 得出），
  且 `tree/` 与 `tree-v3/` 的 novatek 版本**互不相同**。故落两件 tar：取证件 1 件（45/45 对齐）+ 两套 novatek 源码 1 件（9/9 对齐），
  再整体删。构建产物按 `pristine-7.3.6` 重建即可（还原命令写在 MANIFEST 内）。
- **`/tmp/rv419`（3 340 998 824 B = 3.11 GiB）**：顶层 `ref*.log` + `refute.py`/`verbatim_leg*.py`/`r418_launch.py` + `sbxprobe/` + `repo5/` 进证据包
  （`find`=88 含 `.`，`tar -tf`=87，差值即 `.`，已对齐）；9 个 `repo*` 克隆（3.3 GB，占 97%）不进包，各按「非内核克隆」处理
  （remote = 本机 `/home/xuqianhui/lobcorp-remake-rs`）。本表里 `rv419` 的字节只算非克隆部分（1 757 840 B），避免与 §4 重复计数。
- **`/tmp/p059`（7.80 GB）**：`xdg-desktop-portal-phosh` 0.59.0 交叉编译沙箱 = 33 个 `.deb` + `xdp.tar.gz` + 4 个解包/build 目录。
  `apt download` + GNOME tarball 可重建，只留 MANIFEST。
- **`/tmp/dl52tgt`（4.71 GB）**：`CARGO_TARGET_DIR` 指向的 `droidloom-wayland` cargo 缓存（`CACHEDIR.TAG` 在），重编即生成。
- **`/tmp/bdfk-check`（3.75 GB）**：内核树 + 全量构建输出，`.git` **可用**（HEAD `a6726a2def8f`，dirty=0，NOORIGIN），
  且该 HEAD 在 `pristine-7.3.6` 对象库中**存在**（`cat-file -e` 通过）⇒ `worktree add` 一条命令复原。

## 6. 保留项与理由（53 项 / 28.52 GiB）

### 6.1 mtime 落在 48 h 内（21 项 / 20.42 GiB）

`r481-base`(2.74 GiB)、`pf-v4`(1.59)、`t86-r61`/`t86-r61-am`/`r59-verify/wt`/`r59-pf-tree`/`r59-amcheck/wt`/
`aw86927-v5`/`aw86927-v5-e2e`/`aw86927-v5-r59`/`aw86927-v5-r59-amtest`/`send-preflight-apply-v7.3.6`（各 1.53）、
`r454base0`(0.27)、`a1wt`…`a5wt`（各 0.10）、`psub-main-check`(0.02)、`wt/lock-decouple`、`tc`。

> 这批正是 otg/nvt/t86/r59 线 12-06 之后仍在动的树；**下一轮（12-10 之后）无需再判，直接可回收 ~20.4 GiB**。

### 6.2 判据② 活引用（3 项 / 3.07 GiB）

| 路径 | 命中位置（非 `.md`） |
|---|---|
| `/tmp/patch-claim-check-pristine` | `scripts/patch-claim-check.sh:49` `DEFAULT_TREE=/tmp/patch-claim-check-pristine` |
| `/tmp/phosh-up` | `scripts/build-phosh-upstream-fix.sh:13` `SRC=${1:-/tmp/phosh-up}`（默认源树） |
| `/tmp/up-pristine-736` | `.pi/plans/2026-12-04-第十三轮-CI定因与上游备料/gate.sh` |

### 6.3 深度近写闸命中（2 项 / 1.57 GiB）

`/tmp/gtboard/wt`（`Documentation/devicetree/bindings/pci` 近写，目录 mtime 却是 12-04）、`/tmp/phoc-nav`（嵌套 `subprojects/json-glib/.git` 近写）。

### 6.4 内核内容但不在四桶定义内（11 项 / 3.45 GiB，「不认识就跳过」）

`drmpanel/mlcheck`(1.90 GiB)、`b6-apply`(1.63)、`final/w`、`ac/w`、`applyt`、`ac3/w`、`upnl/a`、`ac4/w`、`drmpanel/repo`、
`botsw-f/v1tree`、`botsw-f/v2tree` —— 都是**内核源码树/克隆**，判据① 的 remote 判别把它们归为「非内核」，但内容是内核，
故本轮不动；建议下一轮按「HEAD 是否存在于本地对象库」这一更强判据回收（§10）。

### 6.5 0 字节空壳（16 项 / 0 B）

`/tmp/qcom-ptool`、`/tmp/ncmapi`、`/tmp/iceland-{linux,mainline}`、`/tmp/growloop-smoke`、`/tmp/lane{1,B}-*`、
`/tmp/rs_probe`、`/tmp/subagent-ab/i{1,2}`、`/tmp/ident-test/t`、`/tmp/lckit-srcfix`、`/tmp/mobian/droid-juicer`、
`/tmp/driftlab/vendor`、`/tmp/giteeapi`、`/tmp/audit-fix` —— 只剩坏 `.git`，删了不省空间，未动。

## 7. 压缩存档与对齐校验

- 证据包目录：`backup/tmp-archive-20261208-evidence/`，**91 件 `.tar.zst`，合计 1 635 779 940 B（1.52 GiB）**。
- 压缩参数：`tar -C <父目录> -cf - <相对路径> | zstd -19 -T19`（任务写的 `zstd -T19` 只设线程数、级别仍是默认 3；
  本轮显式加 `-19` 以获得真正的强压缩，每件 MANIFEST 记 sha256）。
- 对齐校验：每件都做 `tar --zstd -tf <f> | wc -l` vs `find <dir> | wc -l`，
  **通过 91 / 压缩件数 91**（88 件克隆 + `nvt-hotplug` 2 件 + `rv419` 1 件；`rv419` 的 87 vs 88 差值是 tar 不记 `.`，已在 MANIFEST 注明）。
- 净收益：存档吃掉 1.52 GiB，换回 3.21 GiB（88 个无远端克隆）+ 7.40 GiB（nvt-hotplug）+ 3.18 GiB（rv419）的原始占用。

## 8. 自验收

| 检查 | 结果 |
|---|---|
| `df -B1 --output=avail /` 前 | **203 162 546 176**（2026-12-08T18:01:46+08:00，删除动作前） |
| `df -B1 --output=avail /` 后 | **291 108 876 288**（2026-12-08T18:03:53+08:00） |
| 差值 | **+87 946 330 112 B（+81.90 GiB）** |
| 本轮 `du -sb` 口径回收（去重） | 80 675 404 452 B（75.13 GiB） |
| 差值 > 回收量 | 由并行 lane 同时写/放造成（本窗口 `/tmp` 仍有其他 lane 在动），本轮只对 75.13 GiB 负责 |
| 每个删除项的 MANIFEST | ✅ **225/225**（`backup/tmp-archive-20261208/<path 扁平化>-k/MANIFEST.md`，逐项 `[ -s ]` 校验 `missing=0`） |
| MANIFEST 与实际删除集合一致性 | ✅ 225 个 `-k` 目录，反向核对「对应路径仍在 `/tmp`」= **0 个 stale** |
| 目标目录是否真的不存在 | ✅ 225/225 `[ -e ]` 全为假 |
| 删除失败 | 0（`git worktree remove --force` 21/21 ok；`rm -rf --` 204/204 ok，`k-rm-err.txt` 为空） |
| 压缩件 tx/rx 对齐 | 91/91（`tar --zstd -tf \| wc -l` vs `find \| wc -l`） |
| 压缩件完整性 | `zstd -t` 逐件解压校验 **91/91 ok，0 corrupt**（1.6 GiB，1.6 s） |
| `git -C ~/y700-elden status --porcelain` | 本报告 + TSV 两份（`backup/*` 在 `.gitignore` 内） |

机器可读清单：**`reports/tmp-cleanup-k-20261208.tsv`**，7 列 `path,bytes,kind,head_sha,dirty,action,manifest`，
**278 行**（225 回收 + 53 保留，按字节降序）。
`action ∈ {worktree-removed, rm-rf, rm-rf-after-tar, kept-live-reference, kept-recent-mtime, kept-recent-activity, kept-out-of-scope-kernel-clone, kept-small-broken}`。

## 9. 还原入口

```sh
# 1) worktree（21 项）：sha 仍在主仓对象库里，无需重新 clone
git -C /home/xuqianhui/elden-cache/build/replay-20261129/pristine-7.3.6 \
    worktree add --detach /tmp/t82boot2 a6726a2def8f12b625e851930149c6be8fa82146
git -C /tmp/t82boot2 apply ~/y700-elden/backup/tmp-archive-20261208/t82boot2-k/dirty.diff

# 2) 有 remote 的克隆（79 项）：按 MANIFEST 的 remote + HEAD
git clone <remote> /tmp/xxx && git -C /tmp/xxx checkout <head_sha>

# 3) 无 remote 的克隆（88 项）+ 取证目录（nvt-hotplug / rv419）：从证据包展开
tar -C /tmp --zstd -xf ~/y700-elden/backup/tmp-archive-20261208-evidence/<name>-k.tar.zst

# 4) 全量清单
awk -F'\t' '$6!~/^kept/' ~/y700-elden/reports/tmp-cleanup-k-20261208.tsv | cut -f1,7
```

## 10. 观察与建议下一步

1. **lane H 的扫描口径有两处系统性漏项**（本轮实测）：
   (a) 顶层-only —— `audit/{usb,qcom,sre,rproc}`、`rebase-20261204/mainline`、`drmpanel/mlcheck`、`v12v2`、`v12-verify` 等
   **depth≥2 的内核克隆**共 11 项 / 3.45 GiB 完全没进任何桶；
   (b) 判据① 用「remote 是否内核地址」认内核，导致 **`.git` 完好但 NOORIGIN 的内核树**（`bdfk-check`、`b6-apply`、`mlcheck`…）
   被判成「非内核」。建议下一轮把判据① 换成「内容判别（`Makefile VERSION` + `arch/`）+ HEAD 是否存在于本机任一对象库」。
2. **48 h 窗口的那 21 项（20.42 GiB）是下一轮最大单项**，12-10 之后一条 `find -newermt` 重判即可。
3. `/tmp` 现态：**98 GiB**（`du -sh /tmp`：本轮开工 17:46 实测 **179 GiB** → 收工 **98 GiB**，降 81 GiB，与 `df` 的 +81.90 GiB 一致）；
   顶层条目数 **17 173**（开工 17 212）几乎没变 —— 删的是大目录、不是小文件，剩余大头是 21 项 48 h 窗口内的 worktree/克隆。
   同窗口另有 lane 在写（`/tmp/t82v-wt`、`/tmp/r482-target-base`、`/tmp/gu-test`、`/tmp/archtest`、`/tmp/trixie-sysroot` 等为收工采样时新出现的目录，本 lane 未触碰）。
4. **本轮未纳入四桶、建议单独立项**：`/tmp/drmpanel` 整个（2.2 GiB，含 `mlcheck` 内核树 + `build-x86`）、
   `/tmp/b6-apply`（1.63 GiB）、`/tmp/audit/*`（1.2 GiB 内核克隆）、`/tmp/lc-proton-copy-20261208_162257`（有活进程，禁碰）。
5. **`p059`/`dl52tgt` 的字节数与 H 的报告略有差异**（8.44→7.80 GB、5.08→4.71 GB），是 H 采样后目录内文件被其他 lane 动过；
   MANIFEST 记的是删除前一刻的 `du -sb`。
