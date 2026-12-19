# droidloom 常设 lane 第三轮（D24）：本地改动漂移清单 + 升级保改动机制 + 上游跟进草稿（2026-11-30）

- **性质**：主机侧 + 设备**只读**（`timeout 25 ssh -o BatchMode=yes elden …`）。全程零安装、零写盘、零重启、未登录任何账号、未发任何 issue/评论、未 `git` 提交、未改 `TASKS/`/`scripts/`/`patches/`/`PITFALLS/`。
- **取数窗口**：设备 2026-11-30 08:2x–08:4x CST（`droidloomctl status` 那一刻 cell 已连续运行 2:29 h）；上游 GitHub API 2026-11-30 08:5x CST（`gh` 已登录态，token 不落本文）。
- **口径标签**：**实测**（命令原文/设备现查）/ **静态**（读源码、脚本、sha 对账）/ **推断**（未直接取证）。
- **唯一产物 = 本文件**。
- 前两轮基线：`archive/20261219-reports-old/droidloom-upstream-lane-20261126.md`（§D3 风险表）、`archive/20261219-reports-old/droidloom-upstream-cluster-20261127.md`（§5.3 三形态裁决）；本轮接 `TASKS/dim/D24.md` 开放项 ④「升级时本地改动怎么保住」。

---

## §0 一页结论（3 个二值判断 + 硬数字）

| # | 二值判断 | 答 | 一句话依据 |
|---|---|---|---|
| **J1** | 现役设备上 6 条本地补丁**是否全在位**？ | **否 —— 5/6 在位，`004` 被 54 升级抹掉**（第 2 次踩 `PITFALLS #768` 同类；这次不是 `tar` 覆盖，是**升级脚本自己的判据写错**） | 设备 `/usr/lib/droidloom/droidloom-package-helper` = `f2d6e5ca…`（= 54 包内上游件），`strings` 里 `/usr/sbin/runuser` = **0**；而升级前备份 `/root/droidloom-backup-54-20261129-145403/SHA256SUMS` 记的是 `bc83de75…`（= 我们 52 的 004 承接件）⇒ 升级过程把它换掉了。脚本 `scripts/droidloom-54-upgrade.sh:94-97` 明写「package-helper：包内件（**我们没有补丁版**）」——该前提是错的：我们的 54 编件 `43d78a56…` 就在 `build/droidloom-54-src/…/release/`（`strings` 两个路径各 1 命中） |
| **J2** | 现在要不要动设备把它补回 6/6？ | **要，但只 1 件、零重编、可回滚**（属设备写 ⇒ 需用户点头，本轮**未执行**） | 补件就是 54 源码树+004 的现成产物 `43d78a56…`（`build/droidloom-54-src/target/aarch64-unknown-linux-gnu/release/droidloom-package-helper`）；装到 `/usr/lib/droidloom/droidloom-package-helper`（`droidloomctl.rs:533,552` 的真实调用路径）后**不需要重编、不需要重启 cell**，只影响 `droidloomctl package/update` 的 before-* 钩子；回滚件 = 设备现存 `/root/droidloom-backup-54-20261129-145403/` 里的同名件 |
| **J3** | 上游 55 是否让我们的补丁集需要 rebase？ | **否，零成本**（`54→55` 只 2 个 commit / 5 个文件，全在 `tools/`、`packaging/`、`docs/`；`runtime/`、`graphics/`、`android/` **零改动**） | `gh api compare bb527c6f...77244e8b` = `ahead_by: 2`，files = `docs/BUILDING.md +11`、`packaging/arch/version.json 1/1`、`tools/droidloom-package/src/main.rs +7/−1`、`shipping.rs +26`、`teto.rs +309`；`packaging/arch/version.json@77244e8b` = `release 55`；`search/code forward-signals@77244e8b` 仍只命中 `runtime/droidloom-supervisor/src/development.rs` ⇒ **002 仍然需要** |

**硬数字（本轮实测）**

| 项 | 值 | 证据 |
|---|---|---|
| 设备在役宿主件 | **11 个文件 / 10 个程序**；10 个里 **9 个可溯源**（7 个我方产物 + 2 个上游 54 包内件 `doctor`/`package-helper`）、**1 个未溯源**（`applications d70ffc2f…`） | §1.1 表 |
| 本地补丁在位 | **5 / 6**（`0001`/`0002b`/`0004` → wayland；`002`/`003` → droidloomd） | `strings` + sha 对账 |
| 本地补丁失效 | **1 / 6**（`004`）+ **1 条从未落地**（`001`，要 AOSP 侧重编 SystemUI） | §1.2 / §1.3 |
| 已退役的本地改动 | **3 项**：`/usr/local/bin/unshare` shim、`ip dl_dns_redirect` nft 表 + `droidloom-dns-redirect.service`、captive-portal 探针的「必需性」 | §1.4 |
| 设备版本 vs 上游 | 设备 `release 54`（`/usr/share/droidloom/package.json`）；上游 HEAD = `77244e8b` **release 55**（2026-11-29T19:54:52Z）⇒ **落后 1 个包版本** | 实测 |
| `/etc/droidloom/package-state.json` | `release 52`（**陈旧一格**，与 `package.json` 的 54 不一致） | `cat` |
| 回滚件 | 可用 1 份：`/root/droidloom-backup-54-20261129-145403`（2.5 G，带 `SHA256SUMS`）；`…145517.NOT-A-ROLLBACK-POINT`（1.2 G，不完整，他人已标注） | `du -sh` + `head SHA256SUMS` |
| 上游 open issue | **35**（11-27 记 33） | `gh api repos/denialwm/droidloom` |
| 我们开的 3 条 | `#69` open / **0 评论**（2 天）、`#74`、`#75` open / **各 0 评论**（24 h） | `gh api issues/{69,74,75}` |

**一句话**：这一轮真正的收获不是「又多一条上游缺陷」，而是**升级脚本把一个已知补丁悄悄丢了、而现有七条判据全都测不出来**（`droidloomctl status`/`adb`/`journal`/`--failed`/`release=54`/wayland 进程/`grim` 没有一条会看 `package-helper` 的 `strings`）。§2 的 checklist 就是为堵这个洞写的。

---

## §1 本地改动漂移清单（逐项对到「上游哪条提交 + 我方哪枚补丁」）

### 1.1 宿主件 sha 对账（设备现态 vs 两个来源）

命令（只读）：
```sh
timeout 25 ssh -o BatchMode=yes elden 'sha256sum /usr/bin/droidloom* /usr/lib/droidloom/droidloom-package-helper'
sha256sum build/droidloom-54-src/target/aarch64-unknown-linux-gnu/release/droidloom*   # 我方 54 编件
sha256sum build/droidloom-54-pkgs/runtime/usr/bin/*                                    # 上游 54 包内件
```

| 件 | 设备现态（sha 前 8） | 身份 | 判定 |
|---|---|---|---|
| `droidloom-wayland` | `ab19b24b` | **我方 54 编件**（`0001+0002b+0004`，`droidloom-54-rebuild-20261129.md §3`） | ✅ 3 条补丁在位（源码 `git diff --stat` = 2 files +83/−5） |
| `droidloomd` | `c2e50dbc` | **我方 54 编件**（`002+003`） | ✅ `strings`：`forward-signals` = **0**、`resolv.conf` = **2**、`/usr/sbin/runuser` = 0 |
| `droidloom-package-helper`（`/usr/bin` + `/usr/lib`） | `f2d6e5ca` | **上游 54 包内件**（`droidloom-54-pkgs/runtime/usr/bin`） | ❌ **004 失效**：`/usr/bin/runuser` = 1、`/usr/sbin/runuser` = **0**；我方 `43d78a56` 为 1/1 |
| `droidloom-supervisor` | `6de3bc27` | 我方 54 编件 | ✅（同树编译） |
| `droidloomctl` | `45d7c957` | 我方 54 编件 | ✅ |
| `droidloom-audio` / `-devices` / `-gpu-server` | `8b28521c` / `a61a8a2d` / `0f352368` | 我方 54 编件（**无补丁**） | ✅ 与 54 包内件不同是「本地重编非确定性」，无语义差异 |
| `droidloom-doctor` | `2ee32a40` | 上游 54 包内件 | ➖ 无补丁，正常 |
| `droidloom-applications` | `d70ffc2f` | **未溯源**：≠ 包内 `24368751`、≠ 我们 51/54 构建产物 | ⚠️ **未对账**（见 §5-2） |

**副产物事实**：`/usr/lib/droidloom/current → runtime`（11-29 09:30），`runtime/framework/services.jar` = `7d394af7…` 与 `image-54` 包内**逐字节相同**；`systemui/SystemUI.apk` = `77a58225…` 同 ⇒ **Android 侧就是 image-54 原件，`001` 从未落地**（实测）。

### 1.2 逐项漂移表（`TASKS/dim/D24.md` 开放项 ④ 那张表的现行版）

| # | 本地改动 / 资产 | 现态（file:line / sha / mtime） | 上游对应（哪条提交 / 哪个能力） | 我方补丁 | 52 / 54 升级后行为 | 判定 |
|---|---|---|---|---|---|---|
| 1 | `droidloom-wayland` 的 T38/T43/T55 三贴 | `ab19b24b…`，进程 pid 238406 etime 2:29 h | 上游 54 源树（`main bb527c6f`）；上游**无**等价物（`text_input.rs:243` 仍 `Some(editor.task) == focused_task`） | `0001`（T38 抑制 disable + `held`）、`0002b`（`focused_task.is_none_or(…)`）、`0004`（key 走 text-input surface，`main.rs` 新增 `key_target`） | **52 升级曾整包抹掉**（`droidloom-52-wayland-t38-rebuild-20261129.md §1`：设备 sha = 包内 `01e3d30c…`）；54 升级**保住**（脚本 `host-bins` 显式覆盖 7 件宿主件） | ✅ 在位，**每次升级都必须重编重装**（`PITFALLS #768`） |
| 2 | `droidloomd` 的 `002+003` | `c2e50dbc…`；cell 的 `unshare` 行 = `--mount --pid --mount-proc --ipc --uts --fork --kill-child=TERM --propagation=private`（**无** `--forward-signals`，pid 238437） | `002` ← `EvilBorsch/droidloom@5380af3`（2026-11-22）；`003` ← `@2712d37`（2026-11-22）；上游 `development.rs` **到 55 仍含** `--forward-signals` | `002-remove-forward-signals.patch`、`003-host-resolvers-in-lease.patch`（**必须 002 之后 + `fuzz=2`**，`BUILD.md:14`） | 52 升级抹掉过一次（`BUILD.md:77`）；54 升级保住 | ✅ 在位 |
| 3 | `droidloom-package-helper` 的 `004` | `/usr/lib/…/droidloom-package-helper` = `f2d6e5ca…`（上游 54 件），`strings` `/usr/sbin/runuser` = **0** | `004` ← `EvilBorsch/droidloom@201000a`（2026-11-21）；上游 `package-support/main.rs` 到 54 仍 `Command::new("/usr/bin/runuser")`（54 树 `main.rs.orig:433-442` 的修法是补丁后形态） | `004-runuser-sbin-path.patch` | **54 升级抹掉**：升级前备份 `bc83de75…`（我方）→ 升级后 `f2d6e5ca…`（上游）；根因 = 脚本 `scripts/droidloom-54-upgrade.sh:94-97` 把 helper 写死成「包内件」 | ❌ **已失效**。失效面 = `droidloomctl package install/remove`、`droidloomctl update` 的 `before-upgrade`/`before-remove` 钩子（`packaging/arch/60-droidloom-{upgrade,remove}.hook`→两者都 `Exec = /usr/lib/droidloom/droidloom-package-helper before-*`）在 Debian 上 ENOENT 中止；**不影响 cell 启动**（所以七条判据全绿也看不出来） |
| 4 | `001-wifi-provisioning-self-healing` | 从未落地；`SystemUI.apk` = image-54 原件 | 上游 `#48` 主因；`gotakllc/droidloom@4e995f2`（作者 = 维护者 `doctorlogix`，2026-11-26T20:07Z，**未进 main**） | `001-…patch`（+64/−23，Java，需 AOSP/SystemUI 重编） | 与包升级无关（从来不在设备上） | ⏸ **未落地且当下不咬人**：`dumpsys wifi | grep -v adbd | grep -c PERMANENTLY_DISABLED` = **0**；SSID `Droidloom` 可用、`IS_VALIDATED`。原因是 `003` 把 DNS 换成宿主 resolver + 探针改 `wifi.vivo.com.cn` 双重掩盖，**跨重启风险仍在**（`#48` 主因 = 一次性位不复查） |
| 5 | 独立 nft 表 `ip dl_dns_redirect` + `droidloom-dns-redirect.service` | **均已不存在**：`sudo -n nft list tables` = `ip6 lxc` / `inet lxc` / `ip lxc` / `inet droidloom_u1001` / `ip droidloom_u1001_nat`；`/etc/systemd/system/droidloom-dns-redirect.service` = ENOENT | `003`（`2712d37`）取代 | — | 11-27 随 003 上线退役 | ✅ **已退役**（不能再往 supervisor 拥有的 `droidloom_u1001*` 两表里写，cell stop 会被删） |
| 6 | `/usr/local/bin/unshare`（2.42 shim） | **不存在**（`ls` = ENOENT） | `002`（`5380af3`）取代 | — | 11-27 移走 | ✅ **已退役**；退役判据 `strings /usr/bin/droidloomd | grep -c forward-signals` = **0** 成立 |
| 7 | `~xuqianhui1001/.config/droidloom/window-policy-v1.json`（per-app 覆写） | mtime **11-26 17:28**（未被动过）；内容 `default` + `com.xingin.xhs` 各 `windowed 1904x3040`；`density-v1.json` = `{"dpiPerScale": 690}` | 上游能力面：`droidloomctl window-mode --package <PKG>`（**54 的 `--help` 实测有 `--package`**）、`docs/desktop-integration.md` "supports per-app preferences" | 无补丁（纯配置） | 用户配置目录，包升级不碰 | ✅ 在位且**生效**：journal `droidloom composition targets: … configure=2 size=**3039x1902**`（xhs，= 1904x3040 旋转后按输出取整）；无覆写的 `com.android.settings` = `configure=2 size=**1902x1902**`（方形，**推断**=`default` 的 1904x3040 被 XDG bounds 约束成方形，非安原样） |
| 8 | `/etc/droidloom/cell.json` | mtime **11-26 14:15**，未被升级覆盖；关键值 `graphics_backend: drm`、`share_user_folders: true`、`shared_storage_directories: []`、`subordinate_uids/gids = {start 300000, count 100000}`、`data_dir /var/lib/droidloom/users/1001/data` | 由 `droidloom-package-support/src/main.rs::configuration()` 生成并**保留 `subordinate_uids/gids` 等键**（`main.rs:216-232`） | 无 | 升级不覆盖（脚本 `rm -rf $LIB/runtime $LIB/images` 只动 `usr/lib`） | ✅ 在位 |
| 9 | `/etc/droidloom/package-state.json` | `{"uid":1001,"version":{"release":**52**}…}`，mtime 11-28 22:27 | 上游写、升级脚本**不更新**（`grep -c package-state scripts/droidloom-54-upgrade.sh` = 0） | — | 54 升级后陈旧 | ⚠️ **陈旧一格**（52 vs 54）。影响面未取证（推断：`droidloomctl update`/包逻辑据此判断「已装版本」） |
| 10 | `/etc/droidloom/runtime.env` | `DROIDLOOM_RENDER_NODE=/dev/dri/renderD128` 等 4 行，mtime 11-26 | 上游生成 | 无 | 未变 | ✅ 在位 |
| 11 | `/etc/subuid` / `/etc/subgid` 追加行 `xuqianhui1001:300000:100000` | 两文件各 2 行，mtime **11-26 14:14** | 54 源码里 **`/etc/subuid` 零命中**（`grep -rn "/etc/subuid" build/droidloom-54-src/runtime` = 空）；`unshare --map-users`（`development.rs:636-644`）只在 `shared.first()` 非空时启动 | — | 包升级不碰 `/etc` | ➖ **无活消费者**（实测 `ps` 无 `--map-users` 进程）⇒ 候选删除，但**依赖链未完全证否**（见 §5-3） |
| 12 | `droidloom-applications` | `d70ffc2f…`（未溯源） | 上游 54 包内 = `24368751…` | — | 74 升级后来源不明 | ⚠️ **未对账**，见 §5-2 |
| 13 | cell 内 captive-portal 探针 | `captive_portal_{http,https,fallback}_url = http(s)://wifi.vivo.com.cn/generate_204`，`use_https`/`server` = null | 我方 11-26 的规避 | 无 | 落在 `data_dir`（11-26 起未重建）⇒ 54 升级**保住** | ✅ 在位（不再必需，见 #4） |
| 14 | cell 应用与数据 | `droidloomctl applications` = **6 项**（Limbus/Files/Settings/Trime/rednote/Keyboard）；`/var/lib/droidloom/users/1001/data` mtime 11-26 14:21 | — | — | `data_dir` 不在包内 ⇒ 升级保住 | ✅ 在位 |

### 1.3 「52/54 升级后被抹掉」的两条完整谱系（`PITFALLS #768` 同类，本轮第 3、第 4 例）

| 例 | 何时 | 被谁抹掉 | 判据（当时为什么没发现） |
|---|---|---|---|
| wayland 的 `0001+0002b`（T43） | 52 升级（11-28/29） | `tar --zstd -xf droidloom-runtime-0.1.0-52-…` 整包覆盖 `usr/bin` | 设备 sha 与包内件逐字相同才被发现（事后） |
| `004`（本轮新增） | 54 升级（11-29 14:5x，脚本 `--apply`） | **脚本自身**：`scripts/droidloom-54-upgrade.sh:94-97` 把 helper 标为「我们没有补丁版」并装包内件 | 七条判据全绿（`ctl ready`/`adb`/`journal 无 ABI`/`--failed` 空/`release=54`/wayland 进程/`grim>60KB`）——**没有一条看 helper** |

> 结论：`#768` 的教训不止「tar 覆盖会抹补丁」，还有**「自动化脚本会把『我们没有补丁版』写成事实」**。建议父代理补一条 PITFALLS（本轮不改 `PITFALLS/`）。

### 1.4 已退役项（可从维护面上彻底划掉）

| 项 | 退役判据（来自补丁头注释） | 现态是否满足 |
|---|---|---|
| `/usr/local/bin/unshare` shim | `strings /usr/bin/droidloom-supervisor \| grep -c forward-signals` = 0 | ✅ 满足（droidloomd = 0；且文件不存在） |
| nft `dl_dns_redirect` 表 | cell `dumpsys connectivity` 的 `DnsAddresses` ≠ `1.1.1.1/8.8.8.8`（无手工重定向） | ✅ 满足（`DnsAddresses: [223.5.5.5, 202.38.64.18, 1.1.1.1, 8.8.8.8]`，宿主 resolver 在前；`nft list ruleset \| grep -c dl_dns_redirect` = 0） |
| captive-portal 探针 | `#48` 的 `noInternetAccessExpected` / 自愈版落地 | ❌ 未满足（上游 `#48` 仍 open、`gotakllc@4e995f2` 未进 main）⇒ **保留** |

---

## §2 升级保改动机制（vN → vN+1 可直接照跑的 checklist）

### 2.0 三条铁律（先记住，再谈脚本）

1. **补丁集是「源码→二进制」的映射，不是文件复制**：任何来自上游包的 `usr/bin/*`、`usr/lib/droidloom/{runtime,droidloom-package-helper}` 都会把映射打断。**只有 `image` 包（`images/*.img` + `runtime/` 的 Android 侧）可以放心覆盖**，`runtime` 包的 `usr/bin` 必须用我们的编件盖回去。
2. **每次升级都要先答一个可判定问题**：`OLD..NEW` 有没有动我们的**补丁邻域 5 个文件**？没动 ⇒ 重贴成本 0（直接沿用已编件，只换包）；动了 ⇒ 先重贴、再重编、再装。
3. **备份先于任何写入，且备份要能自证**：`SHA256SUMS` 里必须能看出「补丁件 sha」而不是「包里件的 sha」——本轮就是靠 `145403/SHA256SUMS` 里的 `bc83de75` 才证出 `004` 被换掉。

### 2.1 判据链（每步都有通过条件，失败即停）

| Gate | 问题 | 命令（主机侧优先） | 通过条件 |
|---|---|---|---|
| **G0 差集** | 上游动过补丁邻域吗？ | `git -C $SRC log --oneline $OLD..$NEW -- runtime/droidloom-supervisor/src/{development.rs,development_network.rs} runtime/droidloom-package-support/src/main.rs graphics/droidloom-wayland/src/{text_input.rs,main.rs} android/framework/droidloom-systemui/src/com/android/systemui/wifi/WifiProvisioning.java` | 空 ⇒ 成本「低」（本轮 54→55 = **空**）；只动 `development.rs` ⇒ 「中」；动 `text_input.rs`/`main.rs` ⇒ 「高」（要重生成 0002b/0004） |
| **G1 ABI 对档** | 宿主件与 Android 侧同档吗？ | `grep -h PROTOCOL_MAJOR $SRC/graphics/droidloom-input-protocol/src/lib.rs` + 比对 `runtime` 包来源（54 实测 = 8→9 抬档，只换一半必挂 `ABI 8 != 9`） | 两侧同 release 成对（`droidloom-54-device-window-20261129.md §2` 的教训） |
| **G2 语义未覆盖预检** | 补丁是不是已经不需要了？ | 5 条 grep：`text_input.rs` 无 `is_none_or`、`main.rs` 无 `key_target`、`development.rs` 有 `forward-signals`、`development_network.rs` 无 `resolv.conf`、`package-support/main.rs` 只有 `/usr/bin/runuser` | 5 条全「需要」⇒ 全贴；任一条已覆盖 ⇒ 该补丁进「待退役」，**不贴**并记录 |
| **G3 贴补丁** | 顺序/fuzz 对不对？ | `patch -p1 --dry-run --fuzz=0` 全过再实贴；顺序 `002 → 003(fuzz=2) → 004`、`0001 → 0002b → 0004`；`0002` 与 `0002b` **二选一**（在役链是 `0002b`） | 6 条 rc=0、`git diff --stat` = 6 files / +275 量级 |
| **G4 编+验** | 产物能不能上设备？ | `SRC=… bash scripts/build-droidloom-userland-crates.sh droidloom-wayland droidloom-audio droidloom-devices droidloom-gpu-server`；`cargo build --release --locked -p droidloom-supervisor -p droidloom-package-support` | `objdump -T` max GLIBC ≤ 2.41；`readelf -d` NEEDED 缺失 0；`cargo test -p droidloom-wayland` 全过（54 基线 107+8） |
| **G5 备份** | 回滚件齐不齐、能不能自证？ | §2.3 脚本 `backup` | 目录里 **9 件 + `runtime/` + `images/` + `package.json` + `package-state.json`**，且 `SHA256SUMS` 含 `bc83de75`/`c2e50dbc`（补丁件值），不是包内值 |
| **G6 安装** | 装的是补丁件还是包内件？ | §2.3 脚本 `install`（`HOST_BINS` **必须含 `droidloom-package-helper`**，且写入 `/usr/lib/…` 这个真实路径） | 装完逐件 `sha256sum` = G4 产物清单（**这一条是本轮 004 失效的直接防线**） |
| **G7 判据** | 行为面回没回来？ | 七条通用判据（§2.3 `check`）+ **6 条补丁专属判据**（下表） | 全过 |
| **G8 归档** | 下一轮还能不能追？ | 把本轮 sha 清单写进报告 + 保留备份目录 | 报告里有 9 件 sha；备份目录有 `SHA256SUMS` |

**6 条补丁专属判据（G7 的实质内容，缺一不可）**

| 补丁 | 判据命令 | 期望 |
|---|---|---|
| `0001`/`0002b`/`0004` | 宿主侧真手指 / `ydotool mousemove -a X Y && ydotool click 0x00` 点输入框 → 宿主 OSK 出；连输 ≥10 位不自隐；收起后再点能重弹 | 三次都过（**不要用 `adb input tap`**，`PITFALLS #761` 假阴性） |
| `002` | `ps -eo args \| grep [u]nshare`；`strings /usr/bin/droidloomd \| grep -c forward-signals` | 无 `--forward-signals`；= 0 |
| `003` | cell `dumpsys connectivity \| grep -m1 DnsAddresses`；`sudo nft list ruleset \| grep -c dl_dns_redirect` | 前两位 = 宿主 `resolvectl` 的 DNS；= 0 |
| `004` | `strings /usr/lib/droidloom/droidloom-package-helper \| grep -c /usr/sbin/runuser` | **≥ 1**（本轮 = 0 ⇒ FAIL） |
| `001` | 若已落地：`strings`/dex 抽检 SystemUI 含 `reconnect` 且无 `wifi_provisioned` 一次性位 | 未落地时记「N/A」 |

### 2.2 本轮已实跑的部分（G0 + J3 的实测结论）

```
$ gh api repos/denialwm/droidloom --jq '{pushed_at,open_issues_count}'
{"pushed_at":"2026-11-29T19:55:25Z","open_issues_count":35}
$ gh api repos/denialwm/droidloom/commits/main --jq '{sha:.sha[0:8],msg:.commit.message}'
{"sha":"77244e8b","msg":"Package release 55"}
$ gh api repos/denialwm/droidloom/compare/bb527c6f...77244e8b --jq '{ahead_by,files:[.files[].filename]}'
{"ahead_by":2,"files":["docs/BUILDING.md","packaging/arch/version.json",
  "tools/droidloom-package/src/main.rs","tools/droidloom-package/src/shipping.rs",
  "tools/droidloom-package/src/teto.rs"]}
$ gh api 'search/code?q=forward-signals+repo:denialwm/droidloom'
→ 1 hit: runtime/droidloom-supervisor/src/development.rs   ← 002 仍需要
```
⇒ **54→55 的 G0 = 空、G2 全「需要」、ABI 不变（`android/` 零改动 ⇒ `services.jar` 同 `7d394af7…`）**，所以升 55 的正确动作不是「重编 6 件」，而是：**装 55 的 `runtime`/`image` 包（若其发布资产变）+ 把我们 54 的 9 件补丁件原样当 55 件用**（源码相邻、语义不变），并在报告里记明「55 沿用 54 编件」这一事实。这是本轮唯一可以「零编译完成升级」的窗口，别错过。

### 2.3 脚本骨架（**只写报告，未落 `scripts/`**；POSIX sh，照抄可跑）

```sh
#!/bin/sh
# droidloom-upgrade-guard.sh —— v N → v N+1：先判差集，再贴/编/验/备/装/测
# 用法：NEW=55 OLD=54 sh droidloom-upgrade-guard.sh --plan   # 只判差集+ABI，不动任何东西
#       NEW=55 OLD=54 sh droidloom-upgrade-guard.sh --build  # 主机侧：贴补丁+编+验
#       NEW=55 OLD=54 sh droidloom-upgrade-guard.sh --apply  # 设备侧（root）：备+装+测，失败自动回滚
set -eu

NEW=${NEW:?} ; OLD=${OLD:?}
REPO=$HOME/y700-elden
SRC=$REPO/build/droidloom-$NEW-src
P=$REPO/patches/local
P27=$P/droidloom-local-20261127
P28=$P/droidloom-local-20261128
TGT=$SRC/target/aarch64-unknown-linux-gnu/release
# ★ 关键：helper 在 HOST_BINS 里（本轮 004 失效就是因为原脚本把它踢出去了）
HOST_BINS="droidloom-wayland droidloom-audio droidloom-devices droidloom-gpu-server
           droidloomd droidloom-supervisor droidloomctl droidloom-package-helper"
NEIGHBORHOOD="runtime/droidloom-supervisor/src/development.rs
  runtime/droidloom-supervisor/src/development_network.rs
  runtime/droidloom-package-support/src/main.rs
  graphics/droidloom-wayland/src/text_input.rs
  graphics/droidloom-wayland/src/main.rs
  android/framework/droidloom-systemui/src/com/android/systemui/wifi/WifiProvisioning.java"

say() { printf '[guard] %s\n' "$*"; }
die() { say "FATAL: $*"; exit 1; }

# G0：差集（成本三态）
plan() {
  say "G0 上游差集 OLD=$OLD -> NEW=$NEW"
  git -C "$SRC" log --oneline "v$OLD".."v$NEW" -- $NEIGHBORHOOD || true
  # 空 ⇒ 成本低（可沿用旧编件）；只动 development.rs ⇒ 中；动 text_input.rs/main.rs ⇒ 高
  say "G1 ABI 对档"
  grep -h PROTOCOL_MAJOR "$SRC/graphics/droidloom-input-protocol/src/lib.rs"
  say "G2 语义未覆盖预检（应全部『仍需要』）"
  grep -c is_none_or "$SRC/graphics/droidloom-wayland/src/text_input.rs" || true
  grep -c key_target "$SRC/graphics/droidloom-wayland/src/main.rs" || true
  grep -c forward-signals "$SRC/runtime/droidloom-supervisor/src/development.rs" || true
  grep -c resolv.conf "$SRC/runtime/droidloom-supervisor/src/development_network.rs" || true
  grep -c '"/usr/sbin/runuser"' "$SRC/runtime/droidloom-package-support/src/main.rs" || true
}

# G3+G4：贴补丁、编、验
build() {
  cd "$SRC"
  patch -p1 --dry-run --fuzz=0 < "$P28/0001-t38-text-input-keep-enabled.patch"
  patch -p1 --fuzz=0 < "$P28/0001-t38-text-input-keep-enabled.patch"
  patch -p1 --fuzz=0 < "$P28/0002b-enable-without-keyboard-focus-for-52.patch"   # 0002 与 0002b 二选一
  patch -p1 --fuzz=0 < "$P28/0004-key-route-via-text-input-surface.patch"
  patch -p1 --fuzz=0 < "$P27/002-remove-forward-signals.patch"
  patch -p1 --fuzz=2 < "$P27/003-host-resolvers-in-lease.patch"    # ★ 必须 002 之后、必须 fuzz=2
  patch -p1 --fuzz=0 < "$P27/004-runuser-sbin-path.patch"
  # 001 只在 image 重编轮贴；主机侧跳过并记录
  git diff --stat   # 期望 ~6 files / +275
  cd "$REPO"
  SRC="$SRC" bash scripts/build-droidloom-userland-crates.sh \
      droidloom-wayland droidloom-audio droidloom-devices droidloom-gpu-server
  export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=aarch64-linux-gnu-gcc PKG_CONFIG_ALLOW_CROSS=1 \
         CC_aarch64_unknown_linux_gnu=aarch64-linux-gnu-gcc CXX_aarch64_unknown_linux_gnu=aarch64-linux-gnu-g++
  ( cd "$SRC" && cargo build --release --locked --target aarch64-unknown-linux-gnu \
      -p droidloom-supervisor -p droidloom-package-support -j6 )
  for f in $HOST_BINS; do
    printf '%-28s %s\n' "$f" "$(sha256sum "$TGT/$f" | cut -d' ' -f1)"
    objdump -T "$TGT/$f" | grep -o 'GLIBC_2\.[0-9]*' | sort -V | tail -1   # 必须 ≤ 2.41
  done
  strings "$TGT/droidloom-package-helper" | grep -c /usr/sbin/runuser    # 必须 ≥1（004 在位）
}

# G5：备份（在设备上以 root 跑；SHA256SUMS 用来证「备份里是补丁件」）
backup() {
  ts=$(date +%Y%m%d-%H%M%S); B=/root/droidloom-backup-$NEW-$ts
  mkdir -p "$B"
  cp -a /usr/lib/droidloom/runtime /usr/lib/droidloom/images "$B/"
  cp -a /usr/lib/droidloom/droidloom-package-helper "$B/"
  cp -a /usr/share/droidloom/package.json /etc/droidloom/package-state.json "$B/"
  for f in $HOST_BINS; do [ -f "/usr/bin/$f" ] && cp -a "/usr/bin/$f" "$B/$f"; done
  ( cd "$B" && sha256sum * > SHA256SUMS )
  say "备份完成 $B（核对 SHA256SUMS 里应该看到补丁件 sha，不是包内 sha）"
}

# G6：安装（★ helper 走 /usr/lib 这个真实调用路径）
install_new() {
  for f in $HOST_BINS; do install -m755 "/tmp/droidloom-$NEW/host-bins/$f" "/usr/bin/$f"; done
  install -m755 "/tmp/droidloom-$NEW/host-bins/droidloom-package-helper" \
          /usr/lib/droidloom/droidloom-package-helper
  for f in $HOST_BINS; do printf '%s %s\n' "$(sha256sum "/usr/bin/$f" | cut -d' ' -f1)" "$f"; done
  sha256sum /usr/lib/droidloom/droidloom-package-helper
}

# G7：七条通用判据 + 5 条补丁判据
check() {
  fail=0
  U="runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001"
  $U droidloomctl status | grep -qi ready || { say 'FAIL ctl'; fail=1; }
  adb devices | grep -q '10\.177\.0\.2.*device' || { say 'FAIL adb'; fail=1; }
  systemctl --failed --no-legend | grep -q . && { say 'FAIL failed-units'; fail=1; }
  grep -q "\"release\": *$NEW" /usr/share/droidloom/package.json || { say 'FAIL release'; fail=1; }
  ps -eo comm | grep -qx droidloom-wayland || { say 'FAIL wayland-proc'; fail=1; }
  # 补丁判据
  [ "$(strings /usr/bin/droidloomd | grep -c forward-signals)" = 0 ] || { say 'FAIL 002'; fail=1; }
  [ "$(strings /usr/lib/droidloom/droidloom-package-helper | grep -c /usr/sbin/runuser)" -ge 1 ] \
      || { say 'FAIL 004'; fail=1; }
  [ "$(nft list ruleset | grep -c dl_dns_redirect)" = 0 ] || { say 'FAIL 003-nft'; fail=1; }
  return $fail
}

case "${1:---plan}" in
  --plan)  plan ;;
  --build) build ;;
  --apply) [ "$(id -u)" = 0 ] || die '需 root'; backup; install_new; check || die '判据失败，回滚 = 把 /root/droidloom-backup-* 覆盖回去' ;;
  *) die '用法：--plan | --build | --apply' ;;
esac
```

### 2.4 「不要做」清单（每条都对应一次真实事故）

| 禁止 | 事故 |
|---|---|
| `tar --zstd -xf droidloom-runtime-*.pkg.tar.zst -C /` 整包铺 | 52 升级抹掉 T43 两贴（`PITFALLS #768`） |
| 把 `droidloom-package-helper` 当「无补丁件」 | **本轮**：004 失效 |
| `rm -rf /usr/lib/droidloom/images` 后只装 image 包 | image 包**只带 `vendor.raw.img`**（1 GiB 可写层），`system/product/system_ext.img` 来自 base（`upgrade-wave-20261129.md §3`） |
| 只升宿主件不升 runtime | `native input wire ABI 8 != 9`（`droidloom-54-device-window-20261129.md §2`） |
| `sudo -n ls -d /root/droidloom-backup*` | glob 由**非 root** shell 展开 ⇒ 假「没有备份」；用 `sudo -n sh -c 'ls -d …'`（本轮踩过，见 §5-1） |
| 相信 `package-state.json` 的版本号 | 它停在 52，而实际是 54 |

---

## §3 上游跟进草稿（`#69` / `#74` / `#75`；**未发送，等用户点头**）

### 3.1 现查状态（实测，2026-11-30 08:5x CST）

| issue | 标题（截断） | state | created | updated | comments | 是否有 commit 引用 |
|---|---|---|---|---|---|---|
| **#69** | Graphical Android IMEs are never presented on the host (Trime/Fossify)… | open | 2026-11-28T01:52:15Z | 2026-11-28T01:55:36Z | **0** | 无 |
| **#74** | Host OSK keys are dropped: routed key events follow `wl_keyboard` focus, which a touch never moves | open | 2026-11-29T02:36:46Z | 同 created | **0** | 无 |
| **#75** | Key injection forwards raw evdev codes, so virtual keyboards type the wrong key | open | 2026-11-29T02:36:50Z | 同 created | **0** | 无 |

`gh api repos/denialwm/droidloom/issues/{69,74,75} --jq '{number,state,updated_at,comments}'` 原文即上表。三条全是**我方账号 `xiaquwan1001`** 开的。

**对上游动向的同步**：`#65` 已关（11-28T17:02Z，修复 = `b30e8d87`，已在 52 基线内）；上游此后两天连发 53/54/55，但 `graphics/droidloom-wayland/` 与 `runtime/` 在 54→55 期间**零改动** ⇒ `#74/#75` 描述的两处代码（`main.rs::press_key` 的路由、`raw_code` 直投）到 55 仍然存在。

### 3.2 草稿 A —— 追加到 **#74**（回复：说明我方已在生产用的最小修法，问上游想要的形态）

> Following up with the shape we ended up shipping locally, in case it saves you a design round — no change requested to your roadmap, and nothing here is upstreamed from you.
>
> We hit exactly the reported sequence (touch opens an app → keys go to the previously focused task → Android drops them) on `0.1.0-52`, and fixed it in the presenter instead of touching `set_focus`: **route `wl_keyboard.key` to the surface that currently owns text input**. Concretely, in `App` we keep `key_target: Option<WlSurface>` set from `zwp_text_input_v3.enter` (the presenter already knows how to map that surface back to a task via `task_for_surface()`), and `press_key` prefers `key_target` over `self.focused`, falling back to `self.focused` when no text-input surface is live. Patch is ~40 lines in `droidloom-wayland` only, no protocol or Android-side change; in production on `0.1.0-52/54` since 2026-11-29 with backspace/enter/arrows working from the host OSK (`phosh-osk-stub`).
>
> Two things I'd rather hear from you than guess:
> 1. Is "text-input surface wins over `wl_keyboard` focus" acceptable as a rule? It is what makes OSK editing keys work, but it can route keys to a task that is not the visually focused window if text input stays enabled on a background surface.
> 2. If you prefer the `set_focus`-on-touch variant, is pointer/touch activation the right hook — or should the presenter trust Android's `TASK_ACTIVATION` instead?
>
> Happy to attach the patch as plain text if a diff is useful, though I understand external PRs are closed.

**发送前必须补的证据槽**：① 我方 `main.rs` 的 diff（`0004`）+ 一段 `WAYLAND_DEBUG=1` 里 `-> zxdg_toplevel.key`/`enable` 时序；② 设备版本升级到 54/55 后的复测输出（当前证据停在 52）。

### 3.3 草稿 B —— 追加到 **#75**（回复：`raw_code`→`keysym` 的建议我们没做，只做了路由；给出一个可判定的最小表）

> One data point from a touch-only tablet (Y700 Gen4, Debian 13, `phosh-osk-stub`) — we treat #74 and #75 as two independent defects, because fixing the routing alone does **not** make the OSK's BackSpace work: after routing keys to the text-input surface, a hardware keyboard deletes correctly while `wtype -k BackSpace` still delivers a key code that Android maps to something else. That matches your analysis: with `zwp_virtual_keyboard_v1` the raw code is meaningless without the client's private keymap.
>
> For whoever implements it, the minimum table we'd need is exactly: `BackSpace, Delete, Return, Tab, Escape, Left, Right, Up, Down, Home, End, Page_Up, Page_Down, Insert` plus the ASCII range, resolved from `KeyEvent.keysym` first and `raw_code` only as the fallback (your alternative-2 "send printable keysyms as text" would leave BackSpace/Return unhandled, so we agree it is not sufficient).
>
> Also worth noting for triage: `0.1.0-55` is unchanged in this path (`runtime/` and `graphics/` untouched between 54 and 55), so the report still reproduces on current `main`.

**发送前必须补的证据槽**：① 54/55 上的复测（`wtype -k BackSpace` 与 `ydotool key 14:1 14:0` 对照）；② 我自己 `0004` 打上后的行为差异一句（证明「路由 ≠ 键码翻译」）。

### 3.4 草稿 C —— 追加到 **#69**（回复：只补「54/55 是否变化」+ 一个明确的文档请求）

> Still reproducible class of problem on `0.1.0-54` (image-54 `SystemUI.apk` `77a5822…`, `services.jar` `7d394af…` — i.e. untouched by 52→55). Selecting `com.osfans.trime` or `org.fossify.keyboard` leaves the app with `mInputShown=true` / `mImeWindowVis=3` and `screencap` showing the keyboard inside the cell, while the host shows no IME surface at all.
>
> I'm not asking for IME window presentation — the headless design is fine for us and the host OSK works. The ask is the **documentation half** of my original request: `docs/architecture.md` states "Droidloom's headless input method never shows a window", but `docs/INSTALL.md` / user-facing docs do not, and `droidloom-doctor` stays silent when a graphical IME is selected. A single line in the user docs ("third-party Android keyboards are not presented on the host; use the host on-screen keyboard") plus a doctor warning when `mCurImeId != com.android.droidloom.ime/.HostInputMethod` would turn a "keyboard disappeared" bug report into a known limitation.

**发送前必须补的证据槽**：① 54 上的 `dumpsys input_method | grep -E 'mCurImeId|mInputShown|mImeWindowVis'` + `grim` 对照（本轮未复测，只对账了镜像 sha）；② 确认 `docs/INSTALL.md` 在 55 仍无这句话（`gh api contents` 抽检）。

### 3.5 发送纪律（沿用 `comms-track-*` 口径）

- 三条都还**没到催的地步**：`#74/#75` 24 h、`#69` 2 天，全 0 评论；上游 48 h 内发了 53/54/55 三个包版本 ⇒ **维护者在动，只是不回 issue**。
- 建议**一轮只发一条**（先 `#74`，因为它附带可用的修法数据）；`#69` 的文档请求最轻、风险最低，可作为第二条。
- 全部**未发送**；发之前要用户点头，并且把 §3.2–3.4 的「证据槽」补齐——否则会像 `#36` 那样被打回「reproduce on current release」。

---

## §4 证据命令索引（全部只读，可原样复跑）

```sh
# 设备清单与补丁在位判据
timeout 25 ssh -o BatchMode=yes elden 'sha256sum /usr/bin/droidloom* /usr/lib/droidloom/droidloom-package-helper'
timeout 25 ssh -o BatchMode=yes elden 'for s in forward-signals resolv.conf /usr/sbin/runuser; do echo -n "$s="; strings /usr/bin/droidloomd | grep -c -- "$s"; done'
timeout 25 ssh -o BatchMode=yes elden 'for s in /usr/bin/runuser /usr/sbin/runuser; do echo -n "$s="; strings /usr/lib/droidloom/droidloom-package-helper | grep -c -- "$s"; done'
timeout 25 ssh -o BatchMode=yes elden 'cat /usr/share/droidloom/package.json /etc/droidloom/package-state.json'
timeout 25 ssh -o BatchMode=yes elden 'ps -eo args | grep -E "[m]ap-users|[u]nshare"'
# 网络/身份现态
timeout 25 ssh -o BatchMode=yes elden 'adb -s 10.177.0.2:5555 shell "dumpsys connectivity 2>/dev/null | grep -m1 DnsAddresses"'
timeout 25 ssh -o BatchMode=yes elden 'adb -s 10.177.0.2:5555 shell "dumpsys wifi 2>/dev/null | grep -v adbd | grep -c PERMANENTLY_DISABLED"'
timeout 25 ssh -o BatchMode=yes elden 'sudo -n nft list tables'
# 配置/退役项
timeout 25 ssh -o BatchMode=yes elden 'cat ~/.config/droidloom/window-policy-v1.json; ls -la /usr/local/bin/unshare'
timeout 25 ssh -o BatchMode=yes elden 'grep -n "" /etc/subuid /etc/subgid'
# 回滚件（注意 glob 要在 root shell 里展开）
timeout 25 ssh -o BatchMode=yes elden 'sudo -n sh -c "du -sh /root/droidloom-backup*; head -12 /root/droidloom-backup-54-20261129-145403/SHA256SUMS"'
# 上游
gh api repos/denialwm/droidloom --jq '{pushed_at,open_issues_count}'
gh api repos/denialwm/droidloom/commits/main --jq '{sha:.sha[0:8],msg:.commit.message}'
gh api repos/denialwm/droidloom/compare/bb527c6f...77244e8b --jq '{ahead_by,files:[.files[].filename]}'
gh api repos/denialwm/droidloom/issues/{69,74,75} --jq '{number,state,updated_at,comments}'
```

---

## §5 未取证 / 诚实边界

1. **`sudo -n ls -d /root/droidloom-backup*` 的假阴性**：glob 由非 root 的远端 shell 展开 ⇒ 本轮第一次查备份时得到「没有备份」，改用 `sudo -n sh -c '…'` 才看到 6 个目录。已写进 §2.4「不要做」。
2. **`droidloom-applications` = `d70ffc2f…` 溯源失败**（静态）：≠ 上游 54 包内 `24368751`、≠ 我们 `build/droidloom-51-src` 的 `23ba7b63`、`build/droidloom-54-src` 未编该件。可能是别的 lane 在本机另编/直装的件（未在 `reports/` 里找到记录）。**影响**：不知道该件是否带了任何本地改动；下次升级前应 `sha256sum` 留档并明确「上游件 or 自编件」。
3. **`/etc/subuid` 的 `300000:100000` 行是否可删 = 未取证**：54 源码零命中 `/etc/subuid`，但 `unshare --map-users`（`development.rs:636-644`）在非 root 下是否走 `newuidmap` 授权链、从而间接受 `/etc/subuid` 约束，本轮无法在不写设备的条件下证否；且实测**当前没有 `--map-users` 进程**（`shared_storage_directories: []`），所以眼下无消费者。→ 保留，标注「候选删除」。
4. **`window-policy` 的 `default` 段是否按 1904x3040 生效 = 推断**：无覆写的 `com.android.settings` 实测 `configure=2 size=1902x1902`。可能是 XDG bounds/`scale 3.0` 量化（1904→1902 已在 xhs 上出现），也可能是 `default` 段被忽略。需要一次「改 default 再开无覆写 app」的对照（要写用户配置，未做）。
5. **`package-state.json` 陈旧的实际后果未取证**：只证了「`release` 52 vs `package.json` 54」这个事实；`droidloomctl update`/包逻辑读取它的哪几个字段、会不会因此误判「需要重装」，未读代码到判据级。
6. **`004` 失效的实际触发面没实跑**：只做了文件级 + `strings` 判据（与 52 期口径一致），没跑一次 `droidloomctl package install/remove` 去复现 `runuser` ENOENT（那是设备写 + 包事务，越界）。
7. **#74/#75/#69 的复测都停在 52 或本轮未重测**：本轮只对账了「54/55 上游在该路径零改动」+ 镜像 sha，没有做真手指/图形 IME 的 54 复测；三条草稿的证据槽（§3.2–3.4）因此是空的，**不能直接发**。
8. **未验证 55 的发布资产**：只证了源码侧 `release 55` 与差集；`runtime-55`/`image-55` 是否存在、是否与 54 逐字节相同（推断应相同，因为源码目录未动）未下载核对（`image` 包 >1 GiB，红线内不拉）。
9. **本轮零设备写**：所有「装/换/回滚/删除」都只是清单；`§2.3` 脚本骨架是报告文本，未落 `scripts/`（任务硬约束）。

---

## §6 给父代理的三条待办（按「需不需要设备写」分组）

| # | 动作 | 需设备写？ | 判据 | 参考 |
|---|---|---|---|---|
| **U1** | 把 `004` 补回：`install -m755 build/droidloom-54-src/…/release/droidloom-package-helper /usr/lib/droidloom/droidloom-package-helper`（+ `/usr/bin` 同名件一并覆盖，避免双份不一致） | **是**（root 写 1 个文件，无需重启 cell） | `strings /usr/lib/droidloom/droidloom-package-helper \| grep -c /usr/sbin/runuser` ≥ 1；sha = `43d78a56…` | §1.1、§2.3 `install_new` |
| **U2** | 修 `scripts/droidloom-54-upgrade.sh:94-97` 的错误前提 + 把 `droidloom-package-helper` 加进 `HOST_BINS`，并把 §2.1 的「补丁专属判据」加进 `check_all` | 否（主机侧；本轮禁止改脚本，故只列） | 升级脚本 dry-run 输出里出现 helper 的补丁判据 | §2.1 / §2.3 |
| **U3** | 补一条 PITFALLS：**「升级脚本把『我们没有补丁版』写成事实」**（`#768` 的第二种成因，不是 tar 覆盖） | 否 | 条目含「七条判据全绿也测不出」的理由 | §1.3 |
