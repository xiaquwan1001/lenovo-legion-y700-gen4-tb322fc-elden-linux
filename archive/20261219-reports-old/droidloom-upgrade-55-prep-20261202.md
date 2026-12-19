# droidloom 54→55 升级件准备（修 004 判据 + 上游 55 物料核对 + 上机/回滚步骤）

- **性质**：主机侧（未 ssh 设备、未跑 adb、未上机；下载共 ~83 MB，全部 `timeout -k` 保护 + sha 核对）。
- **产物**：`scripts/droidloom-54-upgrade.sh`（修 004 判据，新增 `--check`）、`scripts/droidloom-55-upgrade.sh`（新建，自修好的 54 脚本派生，`--dry-run/--check/--apply/--rollback` 语义同 54）。
- **依据**：`TASKS/dim/D24.md`（2026-11-30 第三轮）、`archive/20261219-reports-old/droidloom-upstream-lane-20261130.md`（J1/J3、§2.3 checklist）、`archive/20261219-reports-old/droidloom-54-pkg-prep-20261129.md`。
- **边界遵守**：不 commit；不改 SSOT；上游 56 open #80 已核实（`droidloom-wayland exits when the idle composition-target release races an in-flight buffer`，state=open），故只备 55。

---

## §1 004 判据缺陷定位与修法

**缺陷 = 件清单判定写错（不是版本号判定）**。`scripts/droidloom-54-upgrade.sh` 原第 94–97 行（`install_new`）：

```sh
# package-helper：包内件（我们没有补丁版）      ← 该前提是错的
if [ -f "$PKG_DIR/runtime/usr/bin/droidloom-package-helper" ]; then
  install -m755 "$PKG_DIR/runtime/usr/bin/droidloom-package-helper" "$BIN/droidloom-package-helper"
fi
```

三处错误（全链证据 = `archive/20261219-reports-old/droidloom-upstream-lane-20261130.md` §1.1/§2.3）：

1. **前提错**：我们有带 `004-runuser-sbin-path.patch` 的编译件 `43d78a56…`（`build/droidloom-54-src/…/release/droidloom-package-helper`，`strings` 含 `/usr/sbin/runuser`）。
2. **路径错**：helper 的真实调用路径是 `/usr/lib/droidloom/droidloom-package-helper`（`droidloomctl.rs:533,552`），原脚本只装 `/usr/bin` 一份。
3. **判据缺**：原七条判据没有一条看 helper（`ctl ready`/`adb`/`journal`/`--failed`/`release`/wayland 进程/`grim`），所以 004 被抹后七条全绿（lane 报告 §4 实录）。

**修法（两个脚本同步）**：
- `install_new`：helper **必须**来自 `$PKG_DIR/host-bins/`（缺件 `die`；`--apply` 前置校验 strings 含 `/usr/sbin/runuser`，否则 `die`），装到 `/usr/bin` + `/usr/lib/droidloom` 双路径。
- `check_all` 新增**判据 8**：`check_helper_004 "$LIB/droidloom-package-helper"`（独立函数，`[ -f ] && strings | grep -q /usr/sbin/runuser`），可单测。
- `--dry-run` 物料检查增加 helper 004 件一项；新增 `--check`（只跑八判据，只读）。
- `PKG_DIR` 改为 env 可覆写（默认不变 `/tmp/droidloom-5N`），用户环境惰性计算——dry-run/判据单测在**宿主**即可跑，不依赖设备用户。

## §2 上游 release 55 物料清单与 sha（GitHub API 实查，2026-12-02）

发布载体 = 单一 rolling release `packages`（tag=packages，2026-09-11 建，54/55/56 件都挂在其 assets）。55 相关件（aarch64 = 设备侧）：

| 件 | size (B) | sha256（GitHub API `digest` 字段） | 本机实下核对 |
|---|---|---|---|
| `droidloom-image-0.1.0-55-aarch64.pkg.tar.zst` | 67 582 649 | `9ac47137508045a4b9d9cdc3cce710850d743e9e09ad0e1329c40fccdb0b7867` | ✅ 一致（`/tmp/dl-image-55.tar.zst`） |
| `droidloom-runtime-0.1.0-55-aarch64.pkg.tar.zst` | 11 259 348 | `18597d99d12b03233bddac33c4ced89d5784cd347ac9961848df0cd64d814655` | ✅ 一致（`/tmp/dl-rt-55.tar.zst`） |
| `droidloom-source-0.1.0-55.tar.gz` | 4 148 814 | `29a1fc0fbe06542bf924837f9952fbadd4140febdc60bad07f4820fe083dbf55` | ✅ 一致（`/tmp/dl-src-55.tar.gz`） |
| `droidloom-image-0.1.0-55-x86_64…` / `runtime-…-x86_64…` | 74 929 007 / 12 615 687 | `23fa0301…` / `f9919c15…` | 未下（非设备侧） |

解包实查（两个 .pkg.tar.zst 均为 makepkg 包）：
- **image-55**：Android 侧 = `usr/lib/droidloom/images/images/vendor.raw.img`（**仅此一件**，1 GiB，与 54 口径同——base 的 system/product/system_ext 不在 image 包，升级脚本对 `system.img` 缺失的 WARNING 属预期）+ `runtime/`（surfaceflinger、composer3-service、IME/Home apk 等）+ `storage/vold`。
- **runtime-55**：`usr/bin/` = 9 件宿主件（**不含** `droidloom-package-helper`）；helper 在 `usr/lib/droidloom/droidloom-package-helper`（上游真实布局）；`usr/share/droidloom/package.json` = `{"architecture":"aarch64","release":55,"version":"0.1.0"}`（判据 5 的 `"release": *55` 通配模式可命中）。
- **上游 55 helper 仍无 004**：`strings /tmp/rt55/usr/lib/droidloom/droidloom-package-helper | grep -c /usr/sbin/runuser` = **0** ⇒ 55 升级若不装我方件，004 会被再抹一次——本修复即为此而设。

**host-bins 物料**（8 件，父代理组装 `/tmp/droidloom-55/host-bins/`）：54→55 上游 diff 只动 `tools/`/`packaging/`/`docs/`（lane J3：`gh api compare bb527c6f...77244e8b` ahead 2），`runtime/`/`graphics/`/`android/` 零改动 ⇒ **可直接复用 54 编件**（`build/droidloom-54-src/target/aarch64-unknown-linux-gnu/release/` 下 8 件齐全，`droidloom-package-helper` = `43d78a56…` 含 004）。如想稳妥可从 55 源码树重编，补丁序 `002 → 003(fuzz=2) → 004`（droidloomd+helper）与 `0001 → 0002b → 0004`（wayland）不变。

## §3 004 判据正反例（命令 + 输出，宿主可复跑）

**函数级（真实文件，最硬证据）**：
```sh
cd /home/xuqianhui/y700-elden
eval "$(sed -n '/^check_helper_004()/,/^}/p' scripts/droidloom-55-upgrade.sh)"
check_helper_004 build/droidloom-54-src/target/aarch64-unknown-linux-gnu/release/droidloom-package-helper && echo PASS
# → PASS-正例: 我方 43d78a56 件 rc=0 (004 在位)
check_helper_004 /tmp/rt55/usr/lib/droidloom/droidloom-package-helper || echo FAIL-EXPECTED
# → PASS-反例: 上游 55 包内件 rc=1 (无 /usr/sbin/runuser)
```

**dry-run 级（fixture，父代理可直接复跑）**：
```sh
rm -rf /tmp/dl004test && mkdir -p /tmp/dl004test/host-bins /tmp/dl004test/runtime /tmp/dl004test/image
printf 'ELF-fake\x00/usr/sbin/runuser\x00other\n' > /tmp/dl004test/host-bins/droidloom-package-helper
PKG_DIR=/tmp/dl004test sh scripts/droidloom-55-upgrade.sh --dry-run | tail -2
# → [droidloom-55]   helper 004 件: OK（/usr/sbin/runuser 命中）    rc=0
rm /tmp/dl004test/host-bins/droidloom-package-helper               # 反例1：抽掉一件
PKG_DIR=/tmp/dl004test sh scripts/droidloom-55-upgrade.sh --dry-run | tail -1
# → helper 004 件: 缺 /tmp/dl004test/host-bins/droidloom-package-helper（--apply 会 die）
printf 'ELF-fake\x00/usr/bin/runuser\n' > /tmp/dl004test/host-bins/droidloom-package-helper  # 反例2：上游件特征
PKG_DIR=/tmp/dl004test sh scripts/droidloom-55-upgrade.sh --dry-run | tail -1
# → helper 004 件: FAIL（不含 /usr/sbin/runuser，禁止 --apply）
```
（54 脚本同 fixture 复跑结果一致；两脚本 `sh -n` 通过。）

## §4 上机步骤（父代理手跑；本报告作者未上机）

**A. 组物料（宿主）**
```sh
mkdir -p /tmp/droidloom-55/host-bins
# runtime/image 包（sha 见 §2，下载务必 timeout -k）：
timeout -k 15 600 aria2c -x4 -o /tmp/droidloom-image-55.tar.zst \
  https://github.com/denialwm/droidloom/releases/download/packages/droidloom-image-0.1.0-55-aarch64.pkg.tar.zst
timeout -k 15 300 aria2c -x4 -o /tmp/droidloom-runtime-55.tar.zst \
  https://github.com/denialwm/droidloom/releases/download/packages/droidloom-runtime-0.1.0-55-aarch64.pkg.tar.zst
sha256sum /tmp/droidloom-{image,runtime}-55.tar.zst   # 对照 §2 表
mkdir -p /tmp/droidloom-55/{runtime,image}
tar --zstd -xf /tmp/droidloom-runtime-55.tar.zst -C /tmp/droidloom-55/runtime
tar --zstd -xf /tmp/droidloom-image-55.tar.zst  -C /tmp/droidloom-55/image
# host-bins：复用 54 编件（含 004 helper；如重编则按 §2 补丁序）：
for f in droidloom-wayland droidloom-audio droidloom-devices droidloom-gpu-server \
         droidloomd droidloom-supervisor droidloomctl droidloom-package-helper; do
  cp -a build/droidloom-54-src/target/aarch64-unknown-linux-gnu/release/$f /tmp/droidloom-55/host-bins/
done
scp -r /tmp/droidloom-55 elden:/tmp/     # 物料进设备
scp scripts/droidloom-55-upgrade.sh elden:/tmp/
```

**B. 升级（设备，root）**
```sh
ssh elden
sh /tmp/droidloom-55-upgrade.sh --dry-run    # 核对八判据清单 + 物料检查全 OK（helper 004 件: OK）
sh /tmp/droidloom-55-upgrade.sh --apply      # 任一判据失败自动回滚
sh /tmp/droidloom-55-upgrade.sh --check      # 事后复核（应 8/8 PASS）
```
人工目检（判据之外）：`droidloomctl status` ready、桌面上开一个输入框试宿主 OSK（wayland 三贴在位）、`strings /usr/lib/droidloom/droidloom-package-helper | grep -c /usr/sbin/runuser` = 1。

## §5 回滚步骤（升级失败或事后异常）

```sh
ssh elden          # root
ls -d /root/droidloom-backup-55-*            # 本次 apply 自动建的备份（apply 前先于任何写入）
sh /tmp/droidloom-55-upgrade.sh --rollback   # 从最近一份 backup-55 恢复并重启 + 八判据自检
# 极端兜底（脚本不可用）：54 时代备份仍在
#   /root/droidloom-backup-54-20261129-145403/（2.5 G，带 SHA256SUMS，helper=bc83de75=004 承接件）
```
注意：`--rollback` 恢复的是**升级前**现态（54 runtime/images/package.json + 8 宿主件 + helper），含 004 helper。

## §6 残留风险

1. host-bins 复用 54 编件是「54→55 零 runtime/graphics/android 改动」的推论（lane J3 已核 compare 文件清单），但未经 55 源码树重编验证；若上机判据 3（journal ABI）红，回退方案 = 从 55 源码树重编 8 件。
2. image-55 解包见 vendor.raw.img 覆盖会清 app 安装物（54 实测口径），升级前如有测试 app 需记录。
3. 判据 2/7（adb、grim）需桌面会话在跑；`--check` 在无会话环境会 false-negative，属已知语义。
4. `/etc/droidloom/package-state.json` 陈旧一格（52 vs 54）的既有问题本轮未动，55 后可能 52 vs 55，不影响升级脚本判据。
