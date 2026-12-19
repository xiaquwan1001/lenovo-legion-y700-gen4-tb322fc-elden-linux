# 交叉编 sysroot `out/sysroot-sid-arm64` 整包刷新为自洽 forky（2026-12-03）

> 性质：只动 sysroot 与产物区 + 只在既有 worktree 重链；**未 ssh 设备、未 `dpkg -i`/`install` 到宿主、未改仓库源码、未 `git commit`/`push`**。
> 槽位：`083510-1581217-y700-elden_sysroot-refresh`（申请 -j16，余量不足实际拿到 **-j2**；收工已 drop）。
> 起因：`archive/20261219-reports-old/osk-user-feedback-20261203.md` §5 待办 1 —— 重编 phoc/stevia 要 `-Dc_link_args=-Wl,--allow-shlib-undefined` 才过链。

## 0. 三行结论

- **sysroot 已整包去重为自洽 forky**：`sysroot-sid.lock` 702 → **525** 条、**0 重复**；`debs/` 707 → 526 个 deb（删 181 个旧版）；重解 5 个盘上仍是旧库的包。`--check` = `lock ↔ debs 一致`、`清单未解入 0`，rc=0。
- **phoc 与 stevia 都已「不加 `--allow-shlib-undefined`」成功重链**：清空 meson coredata 的 `c_link_args` 后 build.ninja 里该 flag 出现 **0** 次，`ninja` 全绿（phoc 14/14 link 目标、stevia 3/3），rc=0。
- **产物**：phoc `9e422d7b…`（与旧件**逐字节相同** ⇒ 该 workaround 对 phoc 产物无影响；旧件存 `phoc.prev-allow-undef`）；stevia `7b5ff612…`（11 补丁；旧件 `phosh-osk-stevia.prev-allow-undef` = `e473ceef…`）。两件 `preinstall-soname-check` 全绿（设备侧 `ldconfig` 缓存，未碰设备）。

## 1. 根因（为什么当初要 `--allow-shlib-undefined`，以及本轮的真正错在哪）

1. **meson 的 workaround 落在 coredata，不在源码**：`meson introspect --buildoptions /tmp/phoc059-abi21-build` = `c_link_args = ['-Wl,--allow-shlib-undefined']`；`~/elden-cache/wt/stevia-rebase-20261202/_b-059-rebase` 同。
   meson 1.10.1 默认给 exe/共享库只加 `-Wl,--no-undefined`，**不会**加 `--allow-shlib-undefined`（`/tmp` 最小工程实测 0 命中）；干净 `meson setup` 出的 build.ninja 0 命中。⇒ 是历史手动注入的过链手段。
2. **该 flag 对本轮 sysroot 已非必要**：清空 `c_link_args` 后直接 `ninja` 即过链（详见 §3）。
3. **真漂移在 lock/debs**：lock 里 170 个包各留了 2–3 行（trixie + forky 版本并存），debs 里新旧 deb 并存，5 个包的**盘上库仍是旧版**（见 §2.4）。这是在多轮 `--add` 升级中累积的，不是「库本身不自洽」——盘上 glib 2.90 / pcre2 10.49 / gdk-pixbuf 2.44.8 / glycin 2.2.3 其实一直是对的（symlink 也指着 forky 件），只是账（lock/debs）没同步，且少数传递库（libselinux1/libssl3t64/libssh2）仍停在旧版。

## 2. 取证 → 快照 → 刷新（命令 + 原始输出）

### 2.1 改前读数

```
$ ls -l out/sysroot-sid-arm64/usr/lib/aarch64-linux-gnu/lib{glib-2.0,pcre2-8,gdk_pixbuf-2.0,glycin-2}.so*
libglib-2.0.so.0 -> libglib-2.0.so.0.9000.1              # forky（另有孤儿 libglib-2.0.so.0.8400.4）
libpcre2-8.so.0  -> libpcre2-8.so.0.16.1                 # forky（另有孤儿 .so.0.14.0）
libgdk_pixbuf-2.0.so.0 -> libgdk_pixbuf-2.0.so.0.4400.8  # forky（另有孤儿 .so.0.4200.12）
libglycin-2.so   -> libglycin-2.so.0                     # 2.2.3

$ grep -cE '^[a-z0-9]' out/sysroot-sid-arm64/sysroot-sid.lock   →  702
$ ... | cut -d= -f1 | sort | uniq -d | wc -l                    →  170   # 170 个包有重复版本行
$ ls out/sysroot-sid-arm64/debs/*.deb | wc -l                   →  707
```

> 注：`scripts/sysroot-add.sh --check` **不检测 lock 重复**（`check_lock` 只按名字建表、后写覆盖），所以改前它也是「[ok]」——这正是重复行能长期潜伏的原因。

### 2.2 快照（硬链接，占空间小）

```
$ time cp -al out/sysroot-sid-arm64 out/sysroot-sid-arm64.bak-20261203
real    0m0.242s
$ du -sh --apparent-size out/sysroot-sid-arm64.bak-20261203   →  2.5G   # 硬链接，实际新增≈0
```

### 2.3 逐包判定「盘上是否 = 最新 deb」（md5sums 校验，忽略 .pc/doc）

用 deb 自带的 `DEBIAN/md5sums` 逐文件比对盘上现状；170 个重复包里 **165 个盘上 = 最新版**（其中 ~20 个仅 `.pc` 因「prefix 重写为 sysroot 绝对路径」而不同，属预期），**5 个盘上仍是旧库**：

```
NEEDEXTRACT libselinux1        newest=3.11-2.1+b1   realbad=['usr/lib/aarch64-linux-gnu/libselinux.so.1']
NEEDEXTRACT libssh2-1t64       newest=1.11.1-6      realbad=['usr/lib/aarch64-linux-gnu/libssh2.so.1.0.1']
NEEDEXTRACT libssl3t64         newest=3.6.5-1       realbad=['libcrypto.so.3','libssl.so.3','engines-3/*.so']
NEEDEXTRACT openssl-provider-legacy newest=3.6.5-1  realbad=['ossl-modules/legacy.so']
NEEDEXTRACT zlib1g-dev         newest=1.3.dfsg+really1.3.2-4 realbad=['usr/include/zconf.h','zlib.h','libz.a']
need extract count: 5
```

### 2.4 重解 5 件为最新版（`dpkg-deb -x`，不 dpkg -i）+ 唯一 .pc 改前缀

```
$ for d in libselinux1_3.11-2.1+b1 libssh2-1t64_1.11.1-6 libssl3t64_3.6.5-1 \
           openssl-provider-legacy_3.6.5-1 'zlib1g-dev_1%3a1.3.dfsg+really1.3.2-4'; do
    dpkg-deb -x debs/$d.deb . ; done
$ sed -i "s|^prefix=/usr$|prefix=$PWD/usr|" usr/lib/aarch64-linux-gnu/pkgconfig/zlib.pc   # 其余 4 件无 .pc
```

### 2.5 删旧版 deb（181 个）+ 重写 lock（525 条，0 重复）

```
$ # deletelist = 每个重复包除最新版外的全部 deb；逐条 rm
$ # 删前将 sysroot-sid.lock 快照为 sysroot-sid.lock.pre-fullforky-20261203（702 条）
$ SYSROOT=$PWD/out/sysroot-sid-arm64 SUITE=forky MIRROR=https://mirrors.ustc.edu.cn/debian \
  LOCK=$PWD/out/sysroot-sid-arm64/sysroot-sid.lock bash scripts/sysroot-add.sh --lock-only
== lock 已写：…/sysroot-sid.lock（525 条）
$ ... uniq -d | wc -l                        →  0
$ ls debs/*.deb | wc -l                       →  526        # 525 lock 行 + xwayland.deb（无 arch 后缀，脚本按既有规则跳过）
```

关键 4 件与设备 forky 一致：

```
libglib2.0-0t64=2.90.1-2
libpcre2-8-0=10.49-1
libgdk-pixbuf-2.0-0=2.44.8+dfsg-1
libglycin-2-0=2.2.3+ds-1+b1
```

## 3. 验收（四条约收，逐条原始读数）

### (a) `--check`：无缺件 + lock 无重复

```
$ SYSROOT=$PWD/out/sysroot-sid-arm64 SUITE=forky MIRROR=https://mirrors.ustc.edu.cn/debian \
  LOCK=$PWD/out/sysroot-sid-arm64/sysroot-sid.lock bash scripts/sysroot-add.sh --check
== 关键 .pc（-dev 包是否真的解进来了）
  [ok]   glib-2.0         2.90.1
  [ok]   gio-2.0          2.90.1
  [ok]   json-glib-1.0    1.10.8
  [ok]   wayland-client   1.26.0
  [ok]   wlroots-0.18     0.18.2
  [ok]   libinput         1.31.3
  [ok]   xkbcommon        1.13.1
  [ok]   gbm              26.2.8-1
  [ok]   gtk+-3.0         3.24.49
  [ok]   libhandy-1       1.8.3
  [ok]   gmobile          0.7.5
  [ok]   libpipewire-0.3  1.4.2
  [ok]   dconf            51.0
  [ok]   qrcodegen        1.8.0
== lock 一致性
  [ok]   lock ↔ debs 一致
== 清单覆盖
  未解入的清单项：0（0 才算干净；-dev 的被依赖包可能只以 lib* 名出现）
rc=0
$ grep -E '^[a-z0-9]' sysroot-sid.lock | cut -d= -f1 | sort | uniq -d | wc -l   →  0
```

### (b) 不加 `--allow-shlib-undefined` 重链 phoc 与 stevia

清掉 coredata 注入项（不改源码、不改 meson.build）：

```
$ meson configure /tmp/phoc059-abi21-build       -Dc_link_args= -Dcpp_link_args=
$ meson configure ~/elden-cache/wt/stevia-rebase-20261202/_b-059-rebase -Dc_link_args= -Dcpp_link_args=
$ grep -c allow-shlib-undefined /tmp/phoc059-abi21-build/build.ninja                                  → 0
$ grep -c allow-shlib-undefined ~/elden-cache/wt/…/_b-059-rebase/build.ninja                          → 0
```

`ninja`（构建环境必须导出 `ELDEN_AARCH64_SYSROOT`，否则 wrapper 默认落 trixie sysroot）：

```
$ export ELDEN_AARCH64_SYSROOT=$PWD/out/sysroot-sid-arm64 PKG_CONFIG_ALLOW_CROSS=1 PATH="$PATH:$ELDEN_AARCH64_SYSROOT/usr/bin"
$ ninja -C /tmp/phoc059-abi21-build            # rc=0
[8/14] Linking target subprojects/wlroots-0.20.x/libwlroots-0.20.so
[11/14] Linking target src/libphoc.so
[12/14] Linking target src/phoc
[13/14] Linking target tools/phoc-outputs-states
$ ninja -C ~/elden-cache/wt/stevia-rebase-20261202/_b-059-rebase   # rc=0
[1/3] Linking target tools/pos-speech-test
[2/3] Linking target src/phosh-osk-stevia
```

### (c) 两件 NEEDED 在设备侧可解析

`scripts/preinstall-soname-check.sh` 读设备 `ldconfig -p`；设备侧库名缓存 `/tmp/preinstall-soname-check.have`（1663 条，2026-12-03 06:24 快照）已存在，**复用缓存、未 ssh 设备**：

```
$ SYSROOT=$PWD/out/sysroot-sid-arm64 bash scripts/preinstall-soname-check.sh \
    out/phoc-059-rebase-20261203/phoc out/stevia-059-rebase-20261202/phosh-osk-stevia
  [ok]   out/phoc-059-rebase-20261203/phoc：NEEDED 17 项全部可在设备解析
  [ok]   out/stevia-059-rebase-20261202/phosh-osk-stevia：NEEDED 21 项全部可在设备解析
== 结论：全部可上机
rc=0
```

两件 NEEDED 均含 `libgnome-desktop-3.so.21`（forky 设备 ABI），无 `.so.20`。

### (d) max GLIBC ≤ 2.43 + 补丁标记仍在

```
max GLIBC(readelf -V)  phoc → GLIBC_2.38   stevia → GLIBC_2.34      # 均 ≤ 设备 2.43
```

phoc 4 枚（`grep -c -a`，与 12-02 同口径，新件 == 旧件 9e422d7b）：

| 标记 | 新件 | 旧件 |
|---|---|---|
| `phoc-gesture-edge-swipe` | 1 | 1 |
| `linux_drm_syncobj` | 2 | 2 |
| `input_popup` | 3 | 3 |
| `edge_swipe` | 2 | 2 |

stevia **11 枚**（当前 worktree 已 apply 第 11 枚 `11-0009-keypad-entry-always`；对象在 08:20 后编成，`ninja -n` = no work to do ⇒ 重链沿用 11 补丁对象）：

| # | 补丁 | 命令 | 读数 |
|---|---|---|---|
| 01 | 0002-terminal-arrows | `strings -a B\|grep -c KEY_HOME`；`strings -a -e S B\|grep -cF '⇱'` | `3`/`2` ✓ |
| 02 | 0005-completer-always-active | `strings -a B\|grep -cx completer_composes_by_itself` | `1` ✓ |
| 03 | 0006-pipe-completes-by-itself | `objdump -dS --disassemble=pos_input_surface_is_completer_active B\|grep -c 'g_strcmp0 (name, "pipe")'` | `3` ✓ |
| 04 | 0003-keypad-menu-return | `strings -a B\|grep -cx Keypad`（`menu_add_keypad` 的 label 字面量） | `1` ✓ |
| 05 | 0004-keypad-menu-key | `nm B\|grep -c on_keypad_layout_menu_requested`；`strings -a B\|grep -c btn_layout_menu` | `1`/`1` ✓ |
| 06 | 0006-backspace-via-input-method | `objdump -dS --disassemble=on_keypad_symbol_pressed B\|grep -c pos_input_surface_submit_symbol` | `2` ✓ |
| 07 | 0005-zh-CN-translation | `strings -a -e S <mo>\|grep -c 小键盘`；`msgunfmt <mo> >/dev/null` | `1`/rc0 ✓ |
| 08 | 0007-backspace-via-real-key | `strings -a B\|grep -cx POS_BACKSPACE_VIA_IM`；`…\|grep -c backspace_via_im` | `1`/`1` ✓ |
| 09 | 0007-pipe-empty-stdout | `objdump -dS --disassemble=on_communicate_finish B\|grep -c 'stdout_buf == NULL || \*stdout_buf =='` | `1` ✓ |
| 10 | 0000-build-env-libsoup-floor | `grep -n 'libsoup-3.0' meson.build` | `133:… '>= 3.6.5'` ✓ |
| 11 | 0009-keypad-entry-always | `strings -a B\|grep -c purpose_wants_keypad`（补丁删掉唯一两处门控 ⇒ 函数被 DCE，旧 10 补丁件为 `1`、本件为 `0`）＋ `objdump -dS --disassemble=menu_activated B\|grep -c 'menu_add_keypad (self);'`=`1` | `0` / `1` ✓ |

> 04 标记换成 `Keypad` label 的原因：第 11 枚补丁把 `pos_input_surface_purpose_wants_keypad()` 的两个调用点全删了，函数成了死代码、被 `-O2` 连名带体消除，原 04 的「函数名 1 命中」判据在新件上天然变 0；改用补丁 04 仍保留的 `menu_add_keypad` label 字面量作标记（旧件/新件均 1）。

## 4. 产物落位 + 旧/新 sha

| 路径 | 说明 | sha256 | 字节 |
|---|---|---|---|
| `out/phoc-059-rebase-20261203/phoc` | **新**（无 flag 重链；RUNPATH `$ORIGIN:/opt/elden-phoc-059`） | `9e422d7bae1e11c1d56c5f2bdaba4bf251c215365c185cbdf476443351cbb5ee` | 839520 |
| `out/phoc-059-rebase-20261203/phoc.prev-allow-undef` | 旧（含 flag 前的过链版本；**与本件逐字节相同**） | `9e422d7b…` | 839520 |
| `out/phoc-059-rebase-20261203/phoc.glibc234-abi20` | 更早 abi20 件（未动） | `d5a77443…` | 839520 |
| `out/phoc-059-rebase-20261203/libwlroots-0.20.so` | 重链后逐字节不变 | `49eaa821…` | 1737056 |
| `out/stevia-059-rebase-20261202/phosh-osk-stevia` | **新**（11 补丁，无 flag 重链） | `7b5ff612573cdf88ac0d18adbf431c19d509ab570551e8cff0df9875345d5e01` | 2275632 |
| `out/stevia-059-rebase-20261202/phosh-osk-stevia.prev-allow-undef` | 旧（10 补丁 + flag，原 `e473ceef…`） | `e473ceef…` | 2276032 |
| `out/stevia-059-rebase-20261202/phosh-osk-stevia.keypad-entry` | 08:20 的 11 补丁 + flag 件（保留备查，`7d3291b3…`） | `7d3291b3…` | 2275632 |

> phoc 结论：该 workaround **对本件字节无影响**——去掉 flag 重链、再 `patchelf` 回同一 RUNPATH 后与新件 sha 完全相等。stevia 则因 11 补丁（相对旧 `e473ceef…` 的 10 补丁）而不同；与 08:20 含 flag 的 `7d3291b3…` 相比属同源（NEEDED、大小一致），差异在 flag/链接顺序对动态表的影响。

`SHA256SUMS` 与 `meta.txt` 已随产物更新；`out/sysroot-sid-arm64/SYSROOT-PROVENANCE.md` 追加了本节刷新记录。

## 5. 以后怎么发现 sysroot 漂移（一条可执行判据）

**静态判据（每次改 sysroot 后必跑，rc 必须 0）**：

```sh
S=$PWD/out/sysroot-sid-arm64
# ① lock 无重复名 + ② --check lock↔debs 一致 + ③ 盘上文件 == 该包最新 deb 的 md5
[ -z "$(grep -E '^[a-z0-9]' $S/sysroot-sid.lock | cut -d= -f1 | sort | uniq -d)" ] || { echo DRIFT:dup-lock; exit 1; }
SYSROOT=$S SUITE=forky LOCK=$S/sysroot-sid.lock bash scripts/sysroot-add.sh --check >/dev/null || { echo DRIFT:lock-vs-debs; exit 1; }
```

**动态判据（一条命令，最强）**：导出 `ELDEN_AARCH64_SYSROOT=$S` 后，**不加** `c_link_args=-Wl,--allow-shlib-undefined` 直接 `ninja -C /tmp/phoc059-abi21-build src/phoc`；若它过链，则 sysroot 自洽（`--allow-shlib-undefined` 不是「必要」，而是遮羞布——一旦重编要它，就是 sysroot 又漂了）。

> 之所以同时要静态判据：`check_lock` 不查重复行；而「盘上文件 == deb md5」能抓到 §2.3 那种「deb 是新的、盘上库是旧的」的隐性漂移（正是本轮 `--add` 累积出的病）。

## 6. 卡点 / 试错（如实）

1. **`--check` 不检测 lock 重复**：改前跑也 [ok]，故重复行此前无人发现。本轮改为先 `uniq -d` 判重再 `--check`。
2. **构建槽位余量不足**：申请 -j16 实拿 -j2（`phoc-diag2` -j16 与 `lobcorp:r392` 占用中）。因本轮只需**重链**（对象已在），-j2 足够；未抢他人槽位。
3. **`ELDEN_AARCH64_SYSROOT` 必须导出**：`cc-aarch64-trixie.sh` 的默认 sysroot 是 trixie；不导出时 `--sysroot` 落 trixie，`-l*`/crt 从 trixie 取，配合绝对路径的 forky `.so` 就会报 `pcre2_*@PCRE2_10.47` / `gly_loader_*` 未定义（这正是历史上误判「库不自洽」的来源之一）。本报告所有 `ninja` 均在导出该变量下跑。
4. **stevia 第 11 补丁使 04 标记失效**：函数被 DCE，已按 §3(d) 换判据。

## 7. 残留

- 旧版 `.so` 实文件仍留在 `usr/lib/aarch64-linux-gnu`（如 `libglib-2.0.so.0.8400.4`、`libpcre2-8.so.0.14.0`、`libgdk_pixbuf-2.0.so.0.4200.12`，及 glib 家族 `libgio-2.0.so.0.8400.4`/`libgobject-2.0.so.0.8400.4` 等）：已**非任何符号链接目标、不在 lock、不在 debs**，不影响链接；未删（快照里完整保留）。如需彻底清可后续按「非 lock 包所有」prune。
- `xwayland.deb` 无 arch 后缀，`write_lock` 按既有规则跳过，故 lock=525、debs=526。
