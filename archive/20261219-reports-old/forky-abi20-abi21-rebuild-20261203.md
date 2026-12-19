# forky ABI 对齐：sysroot gnome-desktop 44.3(.so.20) → 51.0-1(.so.21)，phoc / stevia 重编（2026-12-03）

> 性质：**只编译 + 只改 sysroot/产物区**。未 ssh 设备、未碰设备、未 `dpkg -i`/`install` 到宿主、
> 未改仓库源码（只在 `~/elden-cache/wt/*` 既有 worktree 编，产物落 `out/`）、未 `git commit`/`push`。
> 前置复现（父代理 2026-12-03 两次上机）：`out/phoc-059-rebase-20261203/phoc`（`d5a77443…`）与
> `out/stevia-059-rebase-20261202/phosh-osk-stevia`（`0f310307…`）在设备上报
> `error while loading shared libraries: libgnome-desktop-3.so.20`（stevia 侧连带 `mobi.phosh.OSK.service` status=127），
> 两件已回滚，设备为 Debian 原件。

## 0. 三行数字

- **sysroot**：`gnome-desktop-3.0` 44.3 → **51.0**（`libgnome-desktop-3.so.20.0.0` → `libgnome-desktop-3.so.21.0.0`，`libgnome-desktop-3.so` 符号链接改指 `.so.21`）；旧件整体备份在 `.bak-gnome-desktop-44/`，未删。
- **两件都编过**：phoc `742/742` 步、stevia `128/128` 步，**0 error**；两件 `NEEDED` 现为 **`libgnome-desktop-3.so.21`**。
- **新 sha256**：phoc `9e422d7bae1e11c1d56c5f2bdaba4bf251c215365c185cbdf476443351cbb5ee`（839520 B）、
  stevia `e473ceefefaf77137cc2c48adee24707b73b833b3f963f2daf893a236d547c6b`（2276032 B）；
  旧件留档为 `phoc.glibc234-abi20`（`d5a77443…`）/ `phosh-osk-stevia.glibc234-abi20`（`0f310307…`）。

## 1. 取证：改之前 sysroot 是什么（命令 + 原始输出）

```
$ ls -l out/sysroot-sid-arm64/usr/lib/aarch64-linux-gnu/libgnome-desktop-3.so*
lrwxrwxrwx ... libgnome-desktop-3.so -> libgnome-desktop-3.so.20
lrwxrwxrwx ... libgnome-desktop-3.so.20 -> libgnome-desktop-3.so.20.0.0
-rw-r--r-- ... 265544 Jun 13  2025 libgnome-desktop-3.so.20.0.0        # sha256 6b27e1aebb50ef61…551d96

$ ls -d out/sysroot-sid-arm64/usr/include/gnome-desktop-3.0            # 存在
$ ls out/sysroot-sid-arm64/usr/include/gnome-desktop-3.0/libgnome-desktop | head -3
gnome-bg-crossfade.h  gnome-bg-slide-show.h  gnome-bg.h …（含 44.3 的 gnome-rr.h / gnome-rr-config.h）

$ cat out/sysroot-sid-arm64/usr/lib/aarch64-linux-gnu/pkgconfig/gnome-desktop-3.0.pc
prefix=/home/xuqianhui/y700-elden/out/sysroot-sid-arm64/usr
Version: 44.3
```

`SYSROOT-PROVENANCE.md`（= `out/sysroot-sid-arm64/SYSROOT-PROVENANCE.md`，sysroot 唯一来源记录）的锁定清单口径：

- 基座 = `out/sysroot-trixie-arm64/debs/` 662 个 trixie arm64 deb 全量解包；其上叠「sid 层」（`debs-sid/`）+ trixie 补充 + 手工件（xwayland/hwdata）。
- 版本锁定 = `out/sysroot-sid-arm64/sysroot-sid.lock`（改前 700 条），条目格式 `<pkg>=<version>` ↔ `debs/<pkg>_<version>_<arm64|all>.deb`。
- **改前 lock 里与 gnome-desktop 相关的只有**：`gnome-desktop3-data=44.3-3`、`libgnome-desktop-4-2t64=44.3-3`、`libgnome-desktop-4-dev=44.3-3`
  —— `libgnome-desktop-3-20` 从来没进过 lock/debs（`.so.20` 是基座全量解包带进来的），所以「设备 ABI 漂移」在本 sysroot 的锁里**看不见**，这正是本轮漂移漏检的机制原因。

## 2. 取 forky 件（未安装到宿主）

```
$ curl -sSfLO https://mirrors.ustc.edu.cn/debian/pool/main/g/gnome-desktop/libgnome-desktop-3-21_51.0-1_arm64.deb
$ curl -sSfLO https://mirrors.ustc.edu.cn/debian/pool/main/g/gnome-desktop/libgnome-desktop-3-dev_51.0-1_arm64.deb
$ ls -l /tmp/abenew
66408 ... libgnome-desktop-3-21_51.0-1_arm64.deb
24432 ... libgnome-desktop-3-dev_51.0-1_arm64.deb
$ sha256sum /tmp/abenew/*.deb
996371bf23b0a122cb6070f6dbb0c215e0274c565cffc11f8120a546bafe21ee  libgnome-desktop-3-21_51.0-1_arm64.deb
ec2d3887e157956f3b4b8dff3615c219e6fb0303eb4686d05f8644c0f1a3035d  libgnome-desktop-3-dev_51.0-1_arm64.deb

$ dpkg-deb -c libgnome-desktop-3-21_51.0-1_arm64.deb | grep -E '\.so'
-rw-r--r-- 265600 ... ./usr/lib/aarch64-linux-gnu/libgnome-desktop-3.so.21.0.0
lrwxrwxrwx ... ./usr/lib/aarch64-linux-gnu/libgnome-desktop-3.so.21 -> libgnome-desktop-3.so.21.0.0
$ dpkg-deb -c libgnome-desktop-3-dev_51.0-1_arm64.deb | grep -E '\.so|\.pc|\.h$' | head
./usr/include/gnome-desktop-3.0/libgnome-desktop/{gnome-bg*.h,gnome-desktop-*.h,gnome-idle-monitor.h,gnome-languages.h,gnome-pnp-ids.h,gnome-systemd.h,gnome-wall-clock.h,gnome-xkb-info.h}
./usr/lib/aarch64-linux-gnu/pkgconfig/gnome-desktop-3.0.pc
./usr/lib/aarch64-linux-gnu/libgnome-desktop-3.so -> libgnome-desktop-3.so.21
```

备份（先备份、不删）：

```
$ ls -l out/sysroot-sid-arm64/.bak-gnome-desktop-44/usr/lib/aarch64-linux-gnu/
libgnome-desktop-3.so -> libgnome-desktop-3.so.20
libgnome-desktop-3.so.20 -> libgnome-desktop-3.so.20.0.0
libgnome-desktop-3.so.20.0.0      # 265544 B, sha256 6b27e1aebb50ef614f3c323d5416ec6301893eadf8980c8f493a2b1318551d96
pkgconfig/gnome-desktop-3.0.pc    # 44.3 版原件
# 同目录还有 usr/include/gnome-desktop-3.0/ 的 44.3 头文件快照
```

摊平（`dpkg-deb -x`，照既有 lane 口径；**未 `dpkg -i`**）：

```
$ S=out/sysroot-sid-arm64
$ dpkg-deb -x libgnome-desktop-3-21_51.0-1_arm64.deb $S
$ dpkg-deb -x libgnome-desktop-3-dev_51.0-1_arm64.deb $S
$ ls -l $S/usr/lib/aarch64-linux-gnu/libgnome-desktop-3.so*
lrwxrwxrwx ... libgnome-desktop-3.so -> libgnome-desktop-3.so.21          # dev 包覆盖
lrwxrwxrwx ... libgnome-desktop-3.so.20 -> libgnome-desktop-3.so.20.0.0   # 旧 soname 保留（无引用者）
-rw-r--r-- ... 265544 libgnome-desktop-3.so.20.0.0                        # 旧件原位未动
lrwxrwxrwx ... libgnome-desktop-3.so.21 -> libgnome-desktop-3.so.21.0.0
-rw-r--r-- ... 265600 libgnome-desktop-3.so.21.0.0
$ sha256sum $S/usr/lib/aarch64-linux-gnu/libgnome-desktop-3.so.21.0.0
a12db956672a6f1b8d1f5b4169569def5587a3cf817b0be491079b8b0ab9acf8
```

`.pc` 按 sysroot 既有口径把 `prefix=/usr` 改写为 sysroot 绝对路径（否则 meson 会把 `-I/usr` 落到宿主 x86 头文件）：

```
$ sed -i 's|^prefix=/usr$|prefix=/home/xuqianhui/y700-elden/out/sysroot-sid-arm64/usr|' \
    $S/usr/lib/aarch64-linux-gnu/pkgconfig/gnome-desktop-3.0.pc
$ head -4 …/gnome-desktop-3.0.pc
prefix=/home/xuqianhui/y700-elden/out/sysroot-sid-arm64/usr
includedir=${prefix}/include
libdir=${prefix}/lib/aarch64-linux-gnu
```

## 3. 新 sysroot 读数

```
$ PKG_CONFIG_LIBDIR=$S/usr/lib/aarch64-linux-gnu/pkgconfig:$S/usr/share/pkgconfig PKG_CONFIG_ALLOW_CROSS=1 \
    pkg-config --modversion gnome-desktop-3.0
51.0                                                   # rc=0（.pc 未缺失，未需补路径）
$ PKG_CONFIG_LIBDIR=… pkg-config --cflags --libs gnome-desktop-3.0 | tr ' ' '\n' | grep -E 'gnome-desktop|-lgnome'
-I/home/xuqianhui/y700-elden/out/sysroot-sid-arm64/usr/include/gnome-desktop-3.0
-lgnome-desktop-3

$ aarch64-linux-gnu-readelf -d $S/usr/lib/aarch64-linux-gnu/libgnome-desktop-3.so.21.0.0 | grep NEEDED
libgdk_pixbuf-2.0.so.0 libgobject-2.0.so.0 libglib-2.0.so.0 libgtk-3.so.0 libgdk-3.so.0 libcairo.so.2
libgio-2.0.so.0 libsystemd.so.0 libxkbregistry.so.0 libudev.so.1 libseccomp.so.2 libm.so.6 libc.so.6 ld-linux-aarch64.so.1
$ aarch64-linux-gnu-readelf -V …/libgnome-desktop-3.so.21.0.0 | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1
GLIBC_2.38                                            # ≤ 设备 2.43 ✓
```

lock 刷新（走脚本生成，不手改；`--check` 复核）：

```
$ cp -a $S/sysroot-sid.lock $S/sysroot-sid.lock.pre-gnome51-20261203    # 前值快照，700 条
$ cp /tmp/abenew/*.deb $S/debs/                                        # 与 xwayland 同一先例：deb 入 debs/ 供 lock 追溯
$ SYSROOT=$PWD/$S SUITE=forky LOCK=$PWD/$S/sysroot-sid.lock bash scripts/sysroot-add.sh --lock-only
== lock 已写：…/sysroot-sid.lock（702 条）
$ diff sysroot-sid.lock.pre-gnome51-20261203 sysroot-sid.lock
278a279,280
> libgnome-desktop-3-21=51.0-1
> libgnome-desktop-3-dev=51.0-1
$ SYSROOT=$PWD/$S SUITE=forky LOCK=$PWD/$S/sysroot-sid.lock bash scripts/sysroot-add.sh --check | sed -n '/lock 一致性/,+2p'
== lock 一致性
  [ok]   lock ↔ debs 一致
  未解入的清单项：0（0 才算干净；…）
```

`SYSROOT-PROVENANCE.md` 已追加「2026-12-03 forky gnome-desktop ABI20→ABI21」一节（deb sha256 / 备份位置 / lock 前后条数 / 未动项）。

## 4. 重编（槽位 062304-322827-y700-elden_forky-gnome-desktop-abi21，jobs 16，收工已 drop）

### 4.1 phoc

```
$ ~/.local/bin/build-slot take y700-elden:forky-gnome-desktop-abi21 --jobs 16
TAKE id=062304-322827-y700-elden_forky-gnome-desktop-abi21 -j16 owner=…（预算 26，剩余 10）
$ export ELDEN_AARCH64_SYSROOT=/home/xuqianhui/y700-elden/out/sysroot-sid-arm64 PKG_CONFIG_ALLOW_CROSS=1 \
         PATH="$PATH:$ELDEN_AARCH64_SYSROOT/usr/bin"
$ cd ~/elden-cache/wt/phoc-059-rebase-20261202 && rm -rf /tmp/phoc059-abi21-build
$ meson setup /tmp/phoc059-abi21-build . --cross-file /tmp/cross-phoc-sid.ini --buildtype=release \
    -Dembed-wlroots=enabled -Dxwayland=enabled -Dtests=false -Dgtk_doc=false -Ddtrace=disabled
Run-time dependency gnome-desktop-3.0 found: YES 51.0          # 12-02 同一行 = 44.3
    wlroots version      : 0.20.2
    wlroots as subproject: YES
    Xwayland             : YES
$ ninja -j16     # rc=0
[740/742] Linking target src/libphoc.so
[741/742] Linking target src/phoc
[742/742] Linking target tools/phoc-outputs-states
warnings=3（全部是 src/input-popup.h:45 `-Wredundant-decls`，补丁固有，12-02 报告已记）；error=0
```

> 交叉文件：`/tmp/cross-phoc-sid.ini` 是 `rootfs/cross-aarch64-phoc.ini` 的 sid-sysroot 变体（唯一差异 = `pkg_config_libdir` 两条路径指向 `out/sysroot-sid-arm64` 的 `usr/lib/…/pkgconfig` 与 `usr/share/pkgconfig`），与 12-02 出件用的是同一个文件（未新造）。

产物落位 + RUNPATH（`$ORIGIN:/opt/elden-phoc-059` 必须保留 —— `scripts/phoc-059-rebase-install.sh` 依赖它）：

```
$ D=out/phoc-059-rebase-20261203
$ cp -a $D/phoc $D/phoc.glibc234-abi20        # 旧件 d5a77443… 留档
$ cp /tmp/phoc059-abi21-build/src/phoc $D/phoc
$ patchelf --set-rpath '$ORIGIN:/opt/elden-phoc-059' $D/phoc
$ sha256sum $D/phoc
9e422d7bae1e11c1d56c5f2bdaba4bf251c215365c185cbdf476443351cbb5ee
$ aarch64-linux-gnu-readelf -d $D/phoc | grep -E 'gnome-desktop|RUNPATH'
 0x… (NEEDED)  共享库：[libgnome-desktop-3.so.21]
 0x000000000000001d (RUNPATH)  Library runpath: [$ORIGIN:/opt/elden-phoc-059]
```

`libwlroots-0.20.so` 本轮重建结果与 12-02 **逐字节相同**（`49eaa821…`），未覆盖（`cmp` 无需）。

### 4.2 stevia

```
$ cd ~/elden-cache/wt/stevia-rebase-20261202
$ rm -rf _b-059-rebase        # 关键：meson 会把依赖版本缓存进 build dir，--reconfigure 仍报 "44.3 (cached)"（实测见 §6.1）⇒ 必须重建目录
$ ELDEN_AARCH64_SYSROOT=/home/xuqianhui/y700-elden/out/sysroot-sid-arm64 PKG_CONFIG_ALLOW_CROSS=1 \
  meson setup _b-059-rebase --cross-file /home/xuqianhui/y700-elden/build/sync-stevia-20261129/cross-aarch64-stevia.ini \
    -Dprefix=/usr --buildtype=debugoptimized -Dtests=false -Dgtk_doc=false -Dman=false
Run-time dependency gnome-desktop-3.0 found: YES 51.0
Run-time dependency libsoup-3.0 found: YES 3.6.5
  Completers … Default: hunspell
$ ninja -C _b-059-rebase -j16     # rc=0
[126/128] Linking target tools/pos-speech-test
[127/128] Linking target src/phosh-osk-stevia
[128/128] Linking target src/phosh-osk-stevia
warnings=0；error=0
$ DESTDIR=$PWD/_b-059-rebase/_destdir ninja -C _b-059-rebase install      # rc=0（31 件进 _destdir/usr，gschema 编译脚本因 DESTDIR 跳过）
```

产物落位（沿用 12-02 口径：取 build 树里的二进制，带同一枚 build-RUNPATH 指向本机 shim 路径 —— 设备上该路径不存在，等价于无 RUNPATH）：

```
$ D=out/stevia-059-rebase-20261202
$ cp -a $D/phosh-osk-stevia $D/phosh-osk-stevia.glibc234-abi20          # 旧件 0f310307… 留档
$ cp ~/elden-cache/wt/stevia-rebase-20261202/_b-059-rebase/src/phosh-osk-stevia $D/phosh-osk-stevia
$ sha256sum $D/phosh-osk-stevia
e473ceefefaf77137cc2c48adee24707b73b833b3f963f2daf893a236d547c6b
$ aarch64-linux-gnu-readelf -d $D/phosh-osk-stevia | grep -E 'gnome-desktop|RUNPATH'
 0x… (NEEDED)  共享库：[libgnome-desktop-3.so.21]
 0x000000000000001d (RUNPATH)  Library runpath: [/home/xuqianhui/y700-elden/build/sync-stevia-20261129/hunspell-shim/lib]
```

> 说明：`_destdir/usr/bin/phosh-osk-stevia`（安装形态，RUNPATH 为空、sha256 `a17e8232…`）也已生成并与 build 树件差 1 字节段（= meson 安装时剥掉 build rpath）。
> 为与 12-02 已上机件保持同一形态（同一 `RUNPATH` 语义、同一 prefix 字面量），本轮产物目录收的是 build 树件；若上机轮想用「无 RUNPATH」形态，直接取 `_destdir` 件即可。

## 5. 判据（逐条命令 + 读数）

### 5.1 NEEDED / 形态 / max GLIBC

```
$ for f in out/phoc-059-rebase-20261203/phoc out/stevia-059-rebase-20261202/phosh-osk-stevia; do
    readelf -d $f | grep NEEDED | grep gnome-desktop; file $f | cut -c1-90; done
 0x… (NEEDED)  共享库：[libgnome-desktop-3.so.21]          ← phoc
out/phoc-059-rebase-20261203/phoc: ELF 64-bit LSB pie executable, ARM aarch64, …
 0x… (NEEDED)  共享库：[libgnome-desktop-3.so.21]          ← stevia
out/stevia-059-rebase-20261202/phosh-osk-stevia: ELF 64-bit LSB pie executable, ARM aarch64, …

$ aarch64-linux-gnu-readelf -V <件> | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1
phoc                → GLIBC_2.38
stevia              → GLIBC_2.34
$ aarch64-linux-gnu-objdump -T <件>   | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1
phoc                → GLIBC_2.38          （两法一致 ≤ 2.43 ✓）
stevia              → GLIBC_2.34          （两法一致 ≤ 2.43 ✓）
随件 libwlroots-0.20.so：readelf -V 与 objdump -T 均 GLIBC_2.38 ✓
```

### 5.2 phoc 四枚补丁标记（`grep -c -a`，与 12-02 同口径）

| 标记 | 新件 `9e422d7b` | 旧件 `phoc.glibc234-abi20` |
|---|---|---|
| `phoc-gesture-edge-swipe` | 1 | 1 |
| `linux_drm_syncobj` | 2 | 2 |
| `input_popup` | 3 | 3 |
| `edge_swipe` | 2 | 2 |

（四枚全在，命中数与旧件完全相同 ⇒ 补丁面未因重编丢失。）

### 5.3 stevia 10 枚补丁标记（照 `archive/20261219-reports-old/stevia-059-rebase-build-20261203.md` §4.2 清单逐条复跑）

| # | 补丁 | 复跑命令 | 读数 |
|---|---|---|---|
| 01 | 0002-terminal-arrows | `strings B \| grep -c KEY_HOME`；`strings -e S B \| grep -cF '⇱'` | `3` / `2` ✓ |
| 02 | 0005-completer-always-active | `strings B \| grep -cx completer_composes_by_itself` | `1` ✓ |
| 03 | 0006-pipe-completes-by-itself | `objdump -dS --disassemble=pos_input_surface_is_completer_active B \| grep -c 'g_strcmp0 (name, "pipe")'` | `3` ✓ |
| 04 | 0003-keypad-menu-return | `strings B \| grep -cx pos_input_surface_purpose_wants_keypad` | `1` ✓ |
| 05 | 0004-keypad-menu-key | `nm B \| grep -c on_keypad_layout_menu_requested`；`strings B \| grep -c btn_layout_menu` | `1` / `1` ✓ |
| 06 | 0006-backspace-via-input-method | `objdump -dS --disassemble=on_keypad_symbol_pressed B \| grep -c pos_input_surface_submit_symbol` | `2` ✓ |
| 07 | 0005-zh-CN-translation | `strings -e S _destdir/usr/share/locale/zh_CN/LC_MESSAGES/phosh-osk-stevia.mo \| grep -c 小键盘`；`msgunfmt <mo> >/dev/null` | `1` / `rc=0` ✓ |
| 08 | 0007-backspace-via-real-key | `strings B \| grep -cx POS_BACKSPACE_VIA_IM`；`strings B \| grep -c backspace_via_im` | `1` / `1` ✓ |
| 09 | 0007-pipe-empty-stdout | `objdump -dS --disassemble=on_communicate_finish B \| grep -c "stdout_buf == NULL \|\| \*stdout_buf =="` | `1` ✓ |
| 10 | 0000-build-env-libsoup-floor | `grep -n 'libsoup-3.0' meson.build`；configure rc | `133:… '>= 3.6.5'` / `rc=0` ✓ |

**10/10 命中**，读数与 12-03 首次编的表格逐项相同。

### 5.4 依赖闭包对 sysroot 缺失

```
$ sh /tmp/closure-check.sh out/phoc-059-rebase-20261203/phoc out/stevia-059-rebase-20261202/phosh-osk-stevia \
                            out/phoc-059-rebase-20261203/libwlroots-0.20.so
== out/phoc-059-rebase-20261203/phoc
  NEEDED=18 missing=0
== out/stevia-059-rebase-20261202/phosh-osk-stevia
  NEEDED=22 missing=0
== out/phoc-059-rebase-20261203/libwlroots-0.20.so
  NEEDED=31 missing=0
```

（解析规则：`sysroot/usr/lib/aarch64-linux-gnu`、`sysroot/lib/aarch64-linux-gnu`、同目录 `$ORIGIN`、`/opt/elden-phoc-059`。）

### 5.5 运行面符号闭包（本机能做的最强证据，替代「跑起来」）

```
$ aarch64-linux-gnu-objdump -T <件> | grep '\*UND\*' | grep -oE 'gnome_[a-z_0-9]+' | sort -u
phoc   → gnome_xkb_info_get_layout_info, gnome_xkb_info_new
stevia → gnome_xkb_info_get_layout_info, gnome_xkb_info_new
$ aarch64-linux-gnu-objdump -T $S/usr/lib/aarch64-linux-gnu/libgnome-desktop-3.so.21.0.0 | grep -E 'gnome_xkb_info_(new|get_layout_info)'
0000000000021480 g DF .text 0000000000000210 Base gnome_xkb_info_get_layout_info
0000000000021020 g DF .text 0000000000000020 Base gnome_xkb_info_new
```

两件实际消费的 gnome-desktop 符号只有 xkb-info 两枚，`.so.21` 均导出 ⇒ 51.0 的 API 变更（44.3→51.0 删掉 `gnome-rr*`）不影响这两件。

## 6. 卡点 / 试错（如实记录）

### 6.1 meson 缓存依赖版本，`--reconfigure` 不刷新

```
$ meson setup --reconfigure _b-059-rebase --cross-file … 同参数
Dependency gnome-desktop-3.0 found: YES 44.3 (cached)      ← 假的「没漂移」
```

⇒ build dir 里的依赖版本是 configure 期结论，`--reconfigure` 复用缓存。**正确做法 = 清空 build dir 重 setup**（本轮 phoc 用的新目录 `/tmp/phoc059-abi21-build`，stevia 清空 `_b-059-rebase` 后重建；`_destdir` 随之重新 install）。
这条也解释了为什么「sysroot 换了库、只 `ninja`」会静默产出旧 SONAME 的件 —— 与 `PITFALLS` 里「构建缓存优于源状态」一类同源。

### 6.2 其它

- 无（无编译错误；无缺包；`.pc` 已在 sysroot 里，未需补路径）。
- 未使用任何 `/tmp/abi20` 私有库或 soname-20 假件绕过；`.so.20` 虽仍在 sysroot 原位（无人引用），判据 5.1 显示的 NEEDED 只有 `.so.21`。

## 7. 边界与残余风险

1. **未上机**：本轮只有静态判据（NEEDED / GLIBC / 补丁标记 / 符号闭包）。真跑（phoc 起 compositor、stevia 进 `mobi.phosh.OSK.service`）仍是设备侧下一步，父代理上机时用 `scripts/phoc-059-rebase-install.sh --check` 先核 RUNPATH 再实装。
2. **`gnome-desktop3-data` 仍 44.3-3**（sysroot 侧未换）：纯运行时数据（`.desktop` 索引/locale），链接不消费，且设备上有自己的 51.0-1；若将来要在 sysroot 里**跑**arm64 程序才需要跟进。
3. **`gnome-desktop-4` 仍 44.3**（未换）：本轮两件都不链 -4；谁将来 `pkg-config gnome-desktop-4` 就会拿到 44.3 的 .so（且 soname 在 51 里也未变，风险低）。
4. **sysroot 里 44.3 的 `gnome-rr.h` / `gnome-rr-config.h` 残留**（51.0 已删这两枚头文件）：`dpkg-deb -x` 是覆盖不是 purge，残留头文件无人 include（两件都编过）；若要严格模拟包升级语义，可从 `.bak-gnome-desktop-44/` 对照删掉这两枚。
5. **stevia 产物带 build-RUNPATH 指向本机 shim 路径**（与 12-02 件同形态，设备上等价于无 RUNPATH）；若要「干净形态」取 `_destdir/usr/bin/phosh-osk-stevia`（`a17e8232…`）。
6. **`libwlroots-0.20.so` 未重取**：重建结果与 12-02 逐字节相同（`49eaa821…`），`out/phoc-059-rebase-20261203/libwlroots-0.20.so` 未动。

## 8. 将来 sysroot 再漂移怎么发现（可执行判据）

一句话：**「产物里每个 `lib*.so.N` 都必须在 sysroot 里同名存在」** —— 反向也成立：sysroot 的 SONAME 一旦与设备发行版不同，重编必然复现本轮故障。落成命令：

```sh
# 判据：全部产物的 NEEDED soname 在 sysroot 内可解析（缺失 = 漂移/未解包）
for f in out/phoc-059-rebase-20261203/phoc out/stevia-059-rebase-20261202/phosh-osk-stevia; do
  readelf -d "$f" | sed -n 's/.*NEEDED.*\[\(.*\)\]/\1/p' | while read -r s; do
    test -e "out/sysroot-sid-arm64/usr/lib/aarch64-linux-gnu/$s" || test -e "$(dirname "$f")/$s" || echo "DRIFT $f: $s"
  done
done
```

更省事的一条（直接盯本轮这枚库，并顺带打印 sysroot 版本）：

```sh
ls out/sysroot-sid-arm64/usr/lib/aarch64-linux-gnu/libgnome-desktop-3.so.[0-9]* ; \
  PKG_CONFIG_LIBDIR=out/sysroot-sid-arm64/usr/lib/aarch64-linux-gnu/pkgconfig pkg-config --modversion gnome-desktop-3.0
```

上游对齐口径（sysroot 版本 vs 设备 forky 版本，不需要设备在场）：

```sh
curl -s https://mirrors.ustc.edu.cn/debian/dists/forky/main/binary-arm64/Packages.gz \
  | zgrep -A2 '^Package: libgnome-desktop-3-21$' | grep ^Version
```

三者一致（产物 NEEDED = sysroot SONAME = forky 包版本）才算对齐。补充机制建议：`libgnome-desktop-3-20/21` 从来不在 `sysroot-sid.lock` 里（见 §1），所以 lock 一致性检查抓不到这类「基座残留旧 ABI」—— sysroot 若继续叠 Debian 包，应把「设备侧实际安装的 ABI 关键库」也写进 lock 或清单，否则同类漂移还会再来一次（本轮候选：gnome-desktop-3-21、gtk-3-0t64、glib2.0、pixman、libdrm）。

## 9. 收工

```
$ ~/.local/bin/build-slot drop 062304-322827-y700-elden_forky-gnome-desktop-abi21
（见本轮会话尾；drop 失败会在回报里写明）
```

产物目录现况：

```
out/phoc-059-rebase-20261203/     phoc, phoc.glibc234-abi20, libwlroots-0.20.so, SHA256SUMS, meta.txt
out/stevia-059-rebase-20261202/   phosh-osk-stevia, phosh-osk-stevia.glibc234-abi20, SHA256SUMS, meta.txt
out/sysroot-sid-arm64/            .bak-gnome-desktop-44/, debs/libgnome-desktop-3-{21,dev}_51.0-1_arm64.deb,
                                  sysroot-sid.lock(702), sysroot-sid.lock.pre-gnome51-20261203(700), SYSROOT-PROVENANCE.md(+1 节)
```
