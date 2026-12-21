# T110 收尾（第二轮）：两处漂移 + retire 打标 + `#106` 回帖 — 2026-12-06 第三十六轮

**性质**：台账 `TASKS/next/T110.md` 的收尾 lane。三件 = ① 修两处仓库漂移（#18/#19）；② retire 件「只标记不删」落地；
③ 唯一上游动作 = 回帖 `denialwm/droidloom` issue **#106**。
**未做**：不 push、不开 PR、不碰设备（无 `ssh`/`adb`）、不 commit、未改任何 `patches/` 里的补丁内容（只加标记行）。
逐件判决依据 = `reports/droidloom-patch-audit-r36-20261206.md`。

## §1 两处漂移（已修）

### #18 `scripts/droidloom-61-upgrade.sh` 注释（:37-39）

漂移：头注释写「我们带 **3 条** local 提交的 3 件覆盖」，而 61 档实为 **2 条**（:409 已写对，头注释没跟上）。
改法：改成 2 条并点名是哪两条，同时把「少的第 3 条去哪了」写清（避免下次又按 3 条数）。

```console
$ sed -n '36,41p' scripts/droidloom-61-upgrade.sh
#   与 55 的差别：① 58 官方 runtime 的 /usr/bin 全量先装（上游 58 的 droidloom-applications /
#   droidloom-doctor 也在包内），再用我们带 2 条 local 提交的 3 件覆盖（droidloomd /
#   droidloom-wayland / droidloom-supervisor；两条 = text_input 的 held、key_target 键路由；
#   resolvers 那条已退役 = 上游 8fea479）；② helper 用 **58 官方件**（runuser-sbin-path
```

判据：`sh -n scripts/droidloom-61-upgrade.sh` = 0（纯注释改动，脚本行为不变）；点名与台账 **#8/#9** 一一对应，
「已退役 = `8fea479`」与 **#7** 一致。`57/58/59` 三个历史代次脚本仍写 3 条——**不动**，那是各自代次的真实计数。

### #19 `scripts/droidloom-supervisor-repro.sh`（:130-135）

漂移：`git apply --check -R patches/local/droidloom-r1-mounts-20261130/0001-…patch` 是**存在性硬依赖**，
而该补丁已判 retire（台账 #17）；一旦照台账删件，脚本会永远走 `warn` 分支（把「已退役」报成「树被改坏」）。
改法：先判补丁是否仍在——在则按原逻辑 reverse-check；不在则打一行 `skip:`（新加 `skip()` 助手，与 `ok/warn/bad` 同族）且 **rc 不变**。

```console
$ sed -n '130,137p' scripts/droidloom-supervisor-repro.sh
	local r1_patch=$REPO/patches/local/droidloom-r1-mounts-20261130/0001-r1-mounts-cleanup.patch
	if [ ! -f "$r1_patch" ]; then
		skip "r1-mounts retired (T110 #17)"
	elif git -C "$SRC" apply --check -R "$r1_patch" 2>/dev/null; then
		ok "R1 mounts 补丁已在树里（reverse-check 通过）"
	elif [ -d "$SRC/.git" ]; then
		warn "R1 mounts 补丁不在树里：先 git apply patches/local/droidloom-r1-mounts-20261130/0001-r1-mounts-cleanup.patch"
	fi
```

**selftest 前后读数**（`bash scripts/droidloom-supervisor-repro.sh --self-test`，离线、不编译）：

| | rc | ok | WARN | FAIL |
|---|---|---|---|---|
| 改前（基线，`/tmp/t110-selftest-before.txt`） | **0** | **13** | 0 | 0 |
| 改后（`/tmp/t110-selftest-after.txt`） | **0** | **13** | 0 | 0 |

「补丁不在」分支单独验（假 REPO 根，`mkdir -p $SRC/.git`、不放补丁文件）：

```console
$ bash /tmp/t110-branch-test.sh        # 同一段条件，REPO=/tmp/t110-fakeroot（无该 patch）
  skip: r1-mounts retired (T110 #17)
RC=0
```

⇒ 三种树态对应三种输出、rc 恒 0/1 语义不变（`skip` 不改 rc）。`bash -n` 亦 0。

> **一处与工单字面的偏差**：工单给的 skip 文案是 `skip: r1-mounts retired (T110 #12)`，但台账里 r1-mounts 是 **#17**
> （`#12` 是 `local-20261127/003` host resolvers，另一件事）。按台账写 **#17**，否则下次查台账会指错行。

## §2 retire「只标记不删」

15 行 retire 由 **11 个标记文件**覆盖（同一行提到多个补丁文件时合并成一条目录级标记），**零删除**：

| 标记文件 | 覆盖台账行 | 理由形态 | 上游替代 |
|---|---|---|---|
| `patches-userland/droidloom-appsealing-identity-20261205/RETIRED.md`（**新建**，原无 README） | #1 | 实验阴性 | 无 |
| `…/droidloom-single-key-product-name-20261205/README.md`（顶部） | #2 | 实验阴性 | 无 |
| `…/droidloom-single-key-fingerprint-brand-20261205/README.md` | #3 | 实验阴性 | 无 |
| `…/droidloom-single-key-product-device-20261205/README.md` | #4 | 实验阴性 | 无 |
| `…/droidloom-single-key-build-flavor-20261205/README.md` | #5 | 实验阴性 | 无 |
| `…/droidloom-single-key-bootimage-20261206/README.md` | #6 | 实验阴性（键生效、`.hkr` 不变） | 无 |
| `patches/local/droidloom-58/README.md`（顶部，**只标 0001**） | #7 | 上游已含 | **`8fea479`** |
| `patches/local/droidloom-local-20261127/RETIRED.md`（**新建**，原无 README，只有 BUILD.md） | #10–#13 | 上游已含 ×4 | **`55ceff2` / `d6a695d` / `8fea479` / `e22c6ff`** |
| `patches/local/droidloom-local-20261128/README.md`（顶部） | #14–#15 | 被 58/0002、58/0003 的 rebase 形态取代 | 无（上游仍无这两形态） |
| `patches/local/droidloom-local-20261130/README.md`（顶部） | #16 | 上游已含 | **`63d0443`** |
| `patches/local/droidloom-r1-mounts-20261130/README.md`（顶部） | #17 | 实验阴性 | 无 |

标记行格式（与工单给的模板一致，一行）：

```
> **RETIRED 2026-12-06（T110 #7）**：本目录只有 `0001`（host resolvers）退役，理由 = 上游已含 `8fea479`（在 61 内，
> 判据 = `runtime/droidloom-supervisor/src/dhcp_responder.rs:55 const RESOLV_CONF`）；`0002`（text_input `held`）/`0003`（`key_target`）**仍 keep**。
```

判据（全部现跑，`~/src/droidloom` 只读）：

```console
$ grep -rl "RETIRED 2026-12-06" patches-userland patches/local | wc -l
11
$ for sha in 8fea479 55ceff2 d6a695d e22c6ff 63d0443; do \
    git -C ~/src/droidloom merge-base --is-ancestor $sha v0.1.0-61 && echo "$sha YES"; done
8fea479 YES / 55ceff2 YES / d6a695d YES / e22c6ff YES / 63d0443 YES      （5/5）
$ git -C ~/src/droidloom grep -c set_android_display_extent v0.1.0-61 -- graphics/droidloom-composer-aidl/src/denial.rs
v0.1.0-61:graphics/droidloom-composer-aidl/src/denial.rs:6                 （标记里写的 6 属实）
$ git -C ~/src/droidloom grep -n "held" v0.1.0-63 -- graphics/droidloom-wayland/src/text_input.rs
（空）                                                                     （#8 keep 判据仍成立）
$ git -C ~/src/droidloom grep -n "key_target" v0.1.0-63 -- graphics/droidloom-wayland/src
（空）                                                                     （#9 keep 判据仍成立）
$ git status --porcelain patches-userland patches/local | grep -c '^ D'
0                                                                          （零删除）
```

`droidloom-58` 是**混合目录**（0001 retire、0002/0003 keep），所以标记只落在 README 顶部并逐条点名，
不做目录级 `RETIRED.md`——否则「整目录退役」会误导下一次代次升级（台账纪律：两种 retire 不许混记）。

## §3 `#106` 回帖（本轮唯一外发动作）

### 3.1 发前：逐字读了什么

| 项 | 读数 |
|---|---|
| `CONTRIBUTING*` | **不存在**（`ls CONTRIBUTING*` 无命中） |
| `.github/ISSUE_TEMPLATE/` | **不存在**；`.github/` 只有 `FUNDING.yml` + `workflows/` |
| 贡献口径实际所在 | `AGENTS.md`（135 行）。直接相关一句逐字：*“Keep packages, APKs, build outputs, caches and local test journals out of Git. Update existing guides instead of adding dated plans.”*；另有 *“Use Rust for new tooling; shell is reserved for required upstream interfaces and PKGBUILD functions.”* —— 我方 `packaging/debian/` 的 shell 仅限 Debian 必需的 `rules`/`postinst` 接口，`gen-stage.py`+`build.sh` 是打包工具，符合该边界 |
| `README.md` 贡献段 | 无独立贡献段；打包现状在「Install the preview」：*“Available as an early preview for Arch Linux, Ubuntu, Debian, Fedora and NixOS on x86_64, and Arch Linux ARM on aarch64”* |
| `packaging/README.md` | *“Packages for the other systems are converted from those”* |
| `docs/BUILDING.md` §“Ubuntu, Debian, Fedora and NixOS” | *“`droidloom-package -- ship distros` turns the finished x86_64 pacman packages into `.deb` and `.rpm` packages … **Nothing is compiled again.**”* ⇒ 现有 Debian 通道**结构上不可能**产出 aarch64 |
| `#106` 全文 | 标题 `[Feature] ARM64 builds for Debian`；正文全文 = *“…so it can be used with Mobian, PureOS and other Debian based distros on GNU/Linux phones. Thanks.”*；作者 `RasheedAZ`；`2026-12-06T04:22:36Z`；**0 条评论** |

### 3.2 查重读数

- `#106` 评论数 = **0** ⇒ 无人提过 Debian 打包方案，我方也没回过。
- `gh search issues debian --repo denialwm/droidloom` = 10 命中；含 `debian` 的 issue 里**唯一 open 就是 #106**。
- 补读三条会被判重的前身：**#18**（closed 2026-12-03，*“Closing as a duplicate of #25, which tracks Fedora and Ubuntu (and with them the Red Hat and Debian families)”*）、
  **#25**（closed 2026-12-04，5 条评论）、**#71**（closed，Alpine/musl）。
- **#25 维护者原话（2026-12-04T09:28:33Z，`synthia-si`）**：*“Droidloom now has packages for Ubuntu 24.04, Debian 13 and Fedora 44 or newer on x86_64, since release 59. … There are no aarch64 packages for these distributions yet.”*
  ⇒ 本条**正好补那一半**，不是重开旧账。
- `gh pr list --state all --search debian --limit 20` = **0**（含 closed）⇒ 无人以 PR 形式提过 `packaging/debian/`。
- 判定：**不是重复**。差异点 = ① 目标是 aarch64/Debian-on-phone（#25 明确说还没有）；② 我方是**原生 `packaging/debian/`**（`rules`+`dh`+`postinst` 钩子），不是 x86_64 pacman 包的转换。

### 3.3 回帖内容与发送

内容只讲 `packaging/debian/` 的形态（三包拆分、与 `packaging/arch/*.hook` 对应的 `postinst`/`prerm`、`Rules-Requires-Root: no` /
`debhelper-compat 13` / 3.0 quilt、`--payload` 与 host 构建两条入口）、**一条命令 + 期望输出**（`dpkg-deb -f … Architecture Depends`），
再加一句诚实边界（**机制已验 / 整表未验**）：runtime 包两架构都出过且 `Depends` 覆盖 `readelf -d` NEEDED；
`droidloom-image`/`droidloom-base` 只从 payload staging 过、**从未打成 `.deb`**，也没在任何 Debian 13 aarch64 宿主上装过。
零产品/平台特例（不提机型、SoC、`/mnt/puck` 之类本机件）；末行 AI 披露。

```console
$ timeout -k 10 180 gh issue comment 106 -R denialwm/droidloom -F /tmp/t110-issue106-comment.md
https://github.com/denialwm/droidloom/issues/106#issuecomment-7457230175
RC=0
```

- 评论 URL = **<https://github.com/denialwm/droidloom/issues/106#issuecomment-7457230175>**
- comment id = **7457230175**；`created_at` = **2026-12-06T12:15:50Z**；2 930 字符；作者 `xiaquwan1001`。
- 发后复核：`gh issue view 106 --json state,comments` ⇒ `state=OPEN`、`n=1`、`authors=["xiaquwan1001"]`（无并发插楼、无编辑）。

回帖正文用到的读数（现跑，可复现）：

```console
$ dpkg-deb -f packaging/debian/dist/droidloom-runtime_0.1.0-49_arm64.deb Architecture Depends
Architecture: arm64
Depends: libc6, libgcc-s1, libgbm1, libxkbcommon0, libwayland-client0, libwayland-server0, libdrm2, libegl1,
         libpipewire-0.3-0t64 | libpipewire-0.3-0, pipewire, libvulkan1, libgl1-mesa-dri, systemd,
         polkitd | policykit-1, util-linux, e2fsprogs, iproute2, nftables, iptables, adb, tar, zstd
$ dpkg-deb -x packaging/debian/dist/droidloom-runtime_0.1.0-49_arm64.deb /tmp/t110deb
$ for b in /tmp/t110deb/usr/bin/*; do LC_ALL=C readelf -d "$b" | awk '/NEEDED/{print $NF}'; done | sort -u
[libc.so.6] [libgbm.so.1] [libgcc_s.so.1] [libpipewire-0.3.so.0] [libwayland-server.so.0] [libxkbcommon.so.0]
  ⇒ 6 个 SONAME 全部落在上面 Depends 里（libc6 / libgbm1 / libgcc-s1 / libpipewire-0.3-0t64|libpipewire-0.3-0 /
     libwayland-server0 / libxkbcommon0）；9 个 host 程序逐个跑过，无遗漏
```

## §4 改动清单

| 文件 | 动作 |
|---|---|
| `scripts/droidloom-61-upgrade.sh` | 头注释 :37-39：3 条 → **2 条并点名**（`held` / `key_target`；resolvers = 上游 `8fea479`） |
| `scripts/droidloom-supervisor-repro.sh` | 新增 `skip()`；:130-135 改为「先判补丁在否」，不在则 `skip: r1-mounts retired (T110 #17)` |
| `patches-userland/droidloom-{product-name,fingerprint-brand,product-device,build-flavor}-20261205/README.md`（4 件） | 顶部加 `RETIRED` 标记行 |
| `patches-userland/droidloom-single-key-bootimage-20261206/README.md` | 同上（#6） |
| `patches-userland/droidloom-appsealing-identity-20261205/RETIRED.md` | **新建**（原无 README），标 #1 |
| `patches/local/droidloom-58/README.md` | 顶部加标记（**只 #7**；0002/0003 keep） |
| `patches/local/droidloom-local-20261127/RETIRED.md` | **新建**（原无 README），标 #10–#13 |
| `patches/local/droidloom-local-20261128/README.md`、`…-20261130/README.md`、`…-r1-mounts-20261130/README.md` | 顶部加标记（#14–#15 / #16 / #17） |
| `scripts/README.md` | `python3 scripts/gen-scripts-index.py` 重生成（索引新鲜度门 §24 要求；顺带补上既有陈旧行数） |
| `TASKS/next/T110.md` | #18/#19 行改「已修」；状态行加标记计数；新增「第二轮（收尾）」+「实发记录」节 |
| `reports/droidloom-t110-followup-r36-20261206.md` | 本报告 |

**未改**：`patches/` 下任何 `.patch` / `.orig` 的内容；`57/58/59` 三个历史升级脚本；设备侧。

## §5 验证

```console
$ bash scripts/droidloom-supervisor-repro.sh --self-test      # 改前 / 改后
rc=0 / 13 ok / 0 WARN / 0 FAIL                                # 两次一致
$ bash -n scripts/droidloom-supervisor-repro.sh; echo rc=$?; sh -n scripts/droidloom-61-upgrade.sh; echo rc=$?
rc=0
rc=0
$ grep -rl "RETIRED 2026-12-06" patches-userland patches/local | wc -l
11
$ bash scripts/check-doctor.sh --fast
== 汇总: FAIL=0  WARN=3
$ bash scripts/check-doctor.sh              # 全量档（含 §24 索引门 / reports 索引门）
== 汇总: FAIL=0  WARN=19
$ python3 scripts/reports-index.py          # 新报告入索引（1217 篇 / 329 组）
$ python3 scripts/gen-scripts-index.py      # 两个脚本行数变了（513 入口）
```

`--fast` 的 3 条 WARN（全量另有 16 条，全部同类存量：内核身份表源树不可核 / `out/` 云盘归档 109 件 / 版本号缺 / divert 与白名单登记件 /
`/init` 夹具漂移 / BTF 未开 / hci0 未上电 / 订阅台账 unknown / `42-send-preflight` 全量 selftest 被 SKIP —— **无一条与本轮三个文件面相关**）。
3 条归类 = **C 类存量，非本轮引入，本轮不修**（逐条列出，不做「只报数字」）：

1. `HISTORY/days 落后（未覆盖 HEAD 71bd4cfd77 或 HEAD~1 0ef53e712e）→ 跑一次 scripts/gen-history.sh`
   —— 当日历史账未覆盖最新两次提交；由当日收尾统一重生成，与本轮文件改动无关。
2. `该行待重审（主线线性前进，非漂移）：wt/t84-rotation-suggest 表=b75fd7952234 现查=71bd4cfd7722`
   —— 已登记的重审行（台账明示「非漂移」），需人工核对后消。
3. `订阅台账 1 个列表 unknown（无 per-list 判据可查 ⇒ 判据未核，不是绿）：coresight@lists.linaro.org`
   —— 订阅台账自身缺判据，属登记在案的 unknown。

§24 scripts/README.md 新鲜度门：本轮改了 `scripts/droidloom-61-upgrade.sh` 与 `scripts/droidloom-supervisor-repro.sh` 的行数，
已跑 `python3 scripts/gen-scripts-index.py`（513 入口）重生成；
顺带把两处**既有**陈旧行数（`scripts/device-ctl` 810→829、`scripts/check-doctor.sh` 494→495）一起校正——不是本轮引入的漂移。
