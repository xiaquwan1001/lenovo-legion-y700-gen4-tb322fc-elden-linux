# T47 收尾：sysroot lock 一致门接入 check-doctor（§35）+ arch:all 漏锁真 bug 修复

**日期**：2026-11-29 · **执行**：lane C（工具/门禁债）· **分支**：`lane/l3-doctor-20261129`（独立 worktree）· **全程无 sudo、无联网、未碰设备、真 lock 文件零改动**

## 0. 一页结论

| # | 交付 | 结果 |
|---|---|---|
| 1 | 新子门 §35 | ✅ `scripts/doctor/35-sysroot-lock.sh`（pkgs ↔ lock ↔ sysroot/debs 三方对账 + 内置反作弊三连自检），注册进 `check-doctor.sh` ALL+FAST+`--only 35`，实测 **0.14–0.18 s** ⇒ fast 档安全 |
| 2 | 硬判据 ①②③④ | ✅ 全部自测通过（证据见 §2/§3）；真文件 md5 前后一致 |
| 3 | **真 bug（门的首战果）** | ⚠️ 门上线即抓到 T47 潜伏缺陷：`sysroot-add.sh` 的 `write_lock`/`check_lock` 只 glob `*_arm64.deb`，**arch:all 包（linux-libc-dev、wayland-protocols 等闭包里约 62 个）整体漏出 lock** —— 72 项清单里有 2 项（正是这两个）在 600 条 lock 里无行。脚本已修；**lock 本体需一次联网 `--lock-only` 重生成**（本 lane 禁联网，见 §4 残留） |
| 4 | 追加（属主非破坏检测） | ✅ sysroot 目录属主 ≠ 当前 uid ⇒ `[warn]` + 一句 chown 提示，**不代改**（实测对 root 属主目录 `/var/lib/sudo` 触发；主仓 sysroot 现为用户属主，正常路径打 `[ok]`） |

## 1. 判定语义（b 项 WARN/FAIL 的裁量与理由）

- **a) pkgs → lock 覆盖**：缺失 = **FAIL**。纯文本即可定案，无误报空间。
- **b) lock 每行可解释**：依赖闭包离线不可算（`apt -s` 要联网取索引），唯一离线闭包证据 = `<sysroot>/debs/*.deb` 文件名（`write_lock` 与之 1:1 生成）。因此：
  - 有 debs：lock 行不在清单**且**不在 debs = **FAIL**（死条目/手改残留）；debs 有而 lock 无 = **FAIL**（lock 半途失效）；
  - 无 debs：不在清单的行只 **WARN**。理由：600 条里 528 条本是依赖闭包成员、本来就不在 72 项清单里，按「不在清单」判 FAIL 会**恒红误报**；判 ok 则可能放走死条目（**假绿**）。WARN 进收尾轮逐条核对，两头都不占。
- **c) 格式/排序/去重**：`^[a-z0-9][a-z0-9+.-]*=[^[:space:]=]+$`；重复条目 FAIL；排序按 **glibc UTF-8 collation**（`write_lock` 由 bash glob 生成 ⇒ 序 = 生成时 locale；实测真 lock 在 zh_CN/en_US.UTF-8 下干净、C 下不干净，故按「任一 UTF-8 collation 干净」判，候选 = 当前 locale → en_US → zh_CN）。乱序 FAIL 并打出首个乱序对。
- **d) sysroot 抽检**：11 组关键 `.pc`（glib-2.0/gio-2.0/json-glib/wayland-client/wlroots/libinput/xkbcommon/gtk+-3.0/libhandy/libpipewire/gbm）Version 字段 ↔ lock 版本前缀匹配（deb 版本 = 上游基版 + 可选 `+ds/+dfsg` + 修订号）+ 4 个关键 `.so` 在位；**sysroot 不存在 = WARN SKIP 不判 FAIL**（worktree/干净 clone 没有 `out/sysroot-trixie-arm64`，判 FAIL 会让全量 doctor 在这类机器上恒红），措辞明确「未核，不当 PASS」。
- **自检口径**（与 §28/§29/§34 一致）：每次运行先跑内置 `--selftest` 级自检（mktemp 夹具：3 清单项 + 1 依赖成员 + 假 debs/.pc/.so）；一致 ⇒ 绿；**改版本 / 删行 / 加不存在包三种作弊 ⇒ 各自 FAIL 并点名**；支持单独 `bash scripts/doctor/35-sysroot-lock.sh --selftest`。自检若被删/短路，门本体直接 FAIL（门自己绿了也不算数）。

## 2. 硬判据证据（全部本机实测，命令→输出可复跑）

**① 一致时 rc=0 且有数字输出**（合成一致世界：真 lock 600 条全落成假 deb 件 + 真 .pc/.so 版本；再补上重生成后应有的 arch:all 两条 = 602 条）：

```
LOCK=/tmp/l35-consistent/lock.ok SYSROOT=/tmp/l35-consistent/sys bash scripts/check-doctor.sh --only 35
  [ok]   自检通过：一致夹具绿 + 反作弊三连（改版本/删行/加不存在包）各自 FAIL 并点名
  [ok]   lock 排序：602 条按 glibc UTF-8 语序干净（判定 collation = en_US.UTF-8）、重复 0、坏格式 0
  [ok]   清单↔lock 覆盖：72/72 项全覆盖，缺失 0
  [ok]   lock ↔ debs：lock 602 条 ↔ debs 602 件，死条目 0
  [ok]   .pc 抽检 ↔ lock：11 条版本一致，跳过 0（lock 无该包），不符 0
  [ok]   关键库抽检：4/4 在位
== 汇总: FAIL=0  WARN=0 ... ==
rc=0
```

**② 反作弊三连（全部用临时锁副本，真 lock md5 前后一致）**：

| 作弊 | 门点名 | rc |
|---|---|---|
| 改版本号 `libglib2.0-dev 2.84.4-3~deb13u5 → 9.9.9-1` | `[FAIL] sysroot/debs 与 lock 版本不一致：libglib2.0-dev debs=2.84.4-3~deb13u5 lock=9.9.9-1` + `[FAIL] .pc ↔ lock 版本对不上：glib-2.0.pc=2.84.4 但 lock libglib2.0-dev=9.9.9-1` | 1 |
| 删一行 `libinput-dev` | `[FAIL] 清单项缺 lock 行：libinput-dev` + `[FAIL] sysroot/debs 有而 lock 无：libinput-dev=1.28.1-1+deb13u1` | 1 |
| 加一行 `zzz-nosuchpkg=1.0` | `[FAIL] lock 死条目（不在清单、debs 里也没件）：zzz-nosuchpkg=1.0` | 1 |

收尾：`md5sum -c` ⇒ `rootfs/sysroot-trixie.lock: OK`（真文件零改动）。

**③ 不 sudo / 不联网**：门内 grep 无 `sudo/apt-get/curl/wget/http` 调用（b 项闭包核验走 debs 文件名证据而非 apt，避免任何联网依赖）；夹具全部 mktemp。若未来有人改成 apt 干跑，也必须「失败 SKIP 为 warn 不当 PASS」（现实现不依赖 apt，无此分支）。

**④ 语义一致**：输出契约 = `_lib.sh` 的 `  [ok]/[FAIL]/[warn]` + `== 35. … ==` 段头，退出码不参与判定（调度器只看行）；`--selftest` 独立可跑；注册见 `check-doctor.sh` 头注释 + ALL/FAST 两个清单；`--only 35`、`--only 35-s`、`--list` 均命中。FAST 全档 rc=0（0.14 s，预算内）。

**⑤ 追加·属主检测**：`SYSROOT=/var/lib/sudo`（root 属主）⇒ `[warn] sysroot 属主 uid=0 ≠ 当前 uid=1000（历史 chroot 产物，写不进去）→ 需用户执行一次 sudo chown -R xuqianhui '…' 或 rm -rf 后重建（本门不代改）`；一致属主 ⇒ `[ok] sysroot 属主 = 当前用户（uid=1000）`。无 chown 动作。

## 3. 真 bug：arch:all 漏锁（门的首战果，已修脚本、lock 待一次重生成）

- **定因**：`scripts/sysroot-add.sh` `write_lock`/`check_lock` 只 glob `*_arm64.deb` ⇒ 闭包 662 包中所有 **arch:all** 件（`linux-libc-dev`、`wayland-protocols` 等约 62 个）不进 lock；72 项清单恰含其中 2 项 ⇒ 门上线即 FAIL=2（**真阳性**，非误报）。当时验证用的是 `/tmp/sysroot-t47`（易失，已不在），`--check` 的清单覆盖走 `/usr/share/doc` 存在性粗判，兜不住这个洞。
- **已修**（本 lane）：`write_lock`/`check_lock` 改为 `*.deb` + `case *_arm64.deb|*_all.deb` 过滤 + 三段式 `name_ver_arch` 解析；lock 头注同步改为 `<pkg>_<version>_<arm64|all>.deb`。实测：夹具 debs（含 `_all.deb`）⇒ `--lock-only` 写出含 `libzz-test=1.0-1`（all 件）的 lock，条数正确。
- **对照实验**：修复后 `SYSROOT=<夹具> LOCK=/tmp/… bash scripts/sysroot-add.sh --lock-only` 正常把 `_all.deb` 纳入（603 条夹具 lock 含 all 件）。

## 4. 残留与诚实边界

1. **真 lock 仍缺 arch:all 条目（门现红 FAIL=2，属真阳性）**：重生成需联网（`apt` 取 trixie arm64 索引）或一次有网机器上跑 `bash scripts/sysroot-add.sh --lock-only`（SYSROOT 指向有 662 件 deb 缓存的 sysroot；本机现无任何 deb 缓存，`/tmp/sysroot-t47` 已清理）。本 lane 禁联网，留给有网轮次一条命令闭环；闭环后 §35 应全绿。若走「主仓 `out/sysroot-trixie-arm64` 重建」路径（2m11s），顺带把 §25 的 `out/sysroot-trixie-arm64 目录已不在盘`（worktree 无 out 大件，pre-existing）一并消掉。
2. worktree 全量 doctor 的其余 FAIL（§13/§14/§25/§26，共 10 条）已用 `git stash` 对照证实为 **pre-existing 环境性失败**（worktree 无 bootslot-b/out 大件/build 树），与本 lane 改动无关；主仓跑不受影响。
3. 门对 `.pc` 版本取「前缀匹配」语义（deb 修订号/重打包标记不计），若 Debian 出现上游基版变但前缀仍匹配的极端情况需人工看 `[warn] .pc 抽检缺件` 提示——现状 11/11 全中。
4. 属主检测只对 `SYSROOT`（默认 `$ROOT/out/sysroot-trixie-arm64`）本体做 `stat`，不递归；子目录属主混乱不在此门射程。

## 5. 复核入口（父代理）

```sh
git -C /home/xuqianhui/y700-elden diff main lane/l3-doctor-20261129 -- scripts/
# 预期：+ scripts/doctor/35-sysroot-lock.sh（新门）；check-doctor.sh 头注 + ALL/FAST 各 +1；
#       sysroot-add.sh write_lock/check_lock 纳入 *_all.deb；scripts/README.md 生成器刷新（379 入口/门禁 91）
cd <worktree> && bash scripts/check-doctor.sh --only 35        # rc=1，FAIL=2 = linux-libc-dev/wayland-protocols（真阳性）
bash scripts/doctor/35-sysroot-lock.sh --selftest              # rc=0
```

## 6. 父代理复核与补丁（2026-11-29 11:1x CST）

lane C 交付后在主仓独立复跑，发现并修了两件事（属「worker 自报成功不可信」的落实，不是 lane 的错）：

1. **lock 已补齐 arch:all 62 条**（600→662）：lane 只修了 `sysroot-add.sh` 的 `write_lock`/`check_lock`，lock 本体留待有网轮次。
   父代理用脚本内**同一套** `apt-get -o Dir=<sysroot>/.apt` 私有根跑 `install -s --no-install-recommends`（72 项清单 ⇒ 662 条 `Inst`），
   取版本后只追加缺的 62 条（epoch 按 deb 文件名口径写 `%3a`），排序沿用 `LC_ALL=en_US.UTF-8 sort`。
   **diff = +62 行 / −0 行**，门 `--only 35` 从 `FAIL=2` 转 `FAIL=0`。不跑 `--lock-only` 的理由：`debs/` 只剩 25 件，`--lock-only`
   会把它写成 87 条（比现状更糟）。
2. **新增 debs 完整度闸（门的第二个真缺陷）**：lane 只在无 sysroot 的 worktree 自测，没覆盖「主仓有 sysroot 但 debs 缓存被清理」的现场——
   原判据 b 会把 637 条闭包成员判 `FAIL`（恒红误报）。改为：`debs 件数 < lock 条数×90%` ⇒ 死条目核验降级为 WARN 并明说「无法区分缓存被清理与死条目」；
   `debs 有而 lock 无/版本不一致` 仍判 FAIL（那才是 lock 真的半途失效）。
   反作弊复验：`LOCK=/tmp/bad.lock`（改 `libglib2.0-dev=9.9.9-1`）⇒ 2×FAIL；`SYSROOT=/tmp/fakesys`（debs 里放 `zzz-nosuch_1.0-1_arm64.deb`）⇒ `FAIL: debs 有而 lock 无`。

**复跑判据（父代理）**：`check-doctor.sh --only 35` = `FAIL=0 WARN=3`（debs 不完整 / `libhandy-1.pc` 缺件 / sysroot 根属主）；
全量 `check-doctor.sh` = `FAIL=0 WARN=8`；`35-sysroot-lock.sh --selftest` rc=0。
**2026-11-29 11:3x 已做（用户裁决「做推荐项」）**：① `sudo chown -R xuqianhui:xuqianhui out/sysroot-trixie-arm64` ⇒ `find -user root` = 0；② `apt-get -o Dir=<sysroot>/.apt download libhandy-1-{0,dev}` + `dpkg-deb -x` 解包 ⇒ `usr/lib/aarch64-linux-gnu/pkgconfig/libhandy-1.pc`（Version 1.8.3，与 lock `1.8.3-2` 前缀一致）。复跑 `--only 35` = **FAIL=0 WARN=1**（只剩 debs 缓存不完整 25/662 的诚实 WARN）。
