# phosh 0.59.0 重编到 forky ABI21（r71）— 一页结果（2026-12-09）

> 性质：**构建 lane，只主机侧**。未 ssh 设备、未 `dpkg -i` 到宿主、未改仓库源码（源树里只有 11-29 已落的
> 补丁改动，`git diff` 已存档 `out/phosh-abi21-r71/applied.diff`）、未 `git commit/push`、未动
> `out/phosh059-stage/` 旧件、sysroot 未补包（本轮**无需**任何 forky 头文件/库补包）。
> 上游定因：`reports/phosh-reclaim-reinstall-r71-20261209.md` P2 失败（ABI20 件 + forky 只有 `.so.21`）。

## 一句话

`out/sysroot-sid-arm64`（gnome-desktop 51.0 / `.so.21`）上新开 build 目录重编 0.59.0（3 件补丁在树），
**718/718 目标、0 error**；两主产物 `NEEDED` 均为 **`libgnome-desktop-3.so.21`**、无 `.so.20`，max GLIBC **2.39**，
导出符号 **before/after = 159/159、零增零删**；出 `phosh_0.59.0-1+b1+elden1_arm64.deb` +
`phosh-common_0.59.0-1+b1+elden1_all.deb`（成对，见 §4）。

## 1. 谁改了什么

| 件 | 改动 | 依据 |
|---|---|---|
| 源树 `build/sync-phosh-20261129` | **未改**（`git status` 仍只有 2 个既有 M） | `out/phosh-abi21-r71/applied.diff`（302 行，`src/monitor-manager.c` + `src/rotation-manager.c`）= reclaim 0001/0002 + report-supported-scale |
| `out/phosh-abi21-r71/build`（**新目录**） | `meson setup` 全新配置（不复用 11-29 的 build，旧 meson cache 会锁旧 `.pc`） | meson-log `gnome-desktop-3.0` 的 `--cflags` 全落 sysroot，`--modversion` = 51.0 |
| sysroot `out/sysroot-sid-arm64` | **零写入**（无补包、无 `.pc` 改写） | 编期无缺头/缺库报错 |
| `phosh` control | `Version:` `0.59.0-elden1` → **`0.59.0-1+b1+elden1`**；`phosh-common (= …)` 同步；`libgnome-desktop-3-20t64` → **`libgnome-desktop-3-21`** | §3 / §4 |
| `phosh-common` control | 只改 `Version:` + 随版本走的 `Breaks/Replaces` 两行（payload 字节不变） | §4 |

## 2. NEEDED 前后对比（同一路径、同一符号）

| 产物 | 11-29 ABI20 件 | 本轮 ABI21 件 |
|---|---|---|
| `usr/libexec/phosh` | `libgnome-desktop-3.so.20` | **`libgnome-desktop-3.so.21`** |
| `usr/lib/aarch64-linux-gnu/libphosh-0.45.so.0` | `libgnome-desktop-3.so.20` | **`libgnome-desktop-3.so.21`** |
| `usr/libexec/phosh-calendar-server` | 不链 gnome-desktop | 不链 gnome-desktop（不变） |
| 其余 44 个 ELF 件（插件/*.so） | 无 `.so.20` | 无 `.so.20`（全库扫 0 命中） |

新 `usr/libexec/phosh` 的 39 条 NEEDED 全集（libphosh-0.45.so.0 逐条相同）：
`libappstream.so.5 libgio-2.0.so.0 libgobject-2.0.so.0 libglib-2.0.so.0 libdconf.so.1 libsoup-3.0.so.0
libgmodule-2.0.so.0 libfribidi.so.0 libjson-glib-1.0.so.0 libgcr-ui-3.so.1 libgcr-base-3.so.1 libgtk-3.so.0
libgdk-3.so.0 libgdk_pixbuf-2.0.so.0 libatk-1.0.so.0 libpango-1.0.so.0 libcairo.so.2 libgmobile.so.0
libgnome-bluetooth-3.0.so.13 libgnome-desktop-3.so.21 libcallaudio-0.1.so.0 libhandy-1.so.0 libm.so.6
libgudev-1.0.so.0 libfeedback-0.0.so.0 libpulse.so.0 libpulse-mainloop-glib.so.0 libnm.so.0
libpolkit-agent-1.so.0 libpolkit-gobject-1.so.0 libsystemd.so.0 libmm-glib.so.0 libsecret-1.so.0
libpipewire-0.3.so.0 libupower-glib.so.3 libwayland-client.so.0 libpam.so.0 libc.so.6 ld-linux-aarch64.so.1`
→ 对 `out/sysroot-sid-arm64` 缺失 **0**（phosh 39/39、libphosh 39/39）。

其它读数：`objdump -T` max GLIBC = `GLIBC_2.39`（phosh / libphosh-0.45.so.0）、`GLIBC_2.34`（calendar-server），均 ≤ 设备 2.41/2.43。

## 3. 符号对比（`nm -D --defined-only libphosh-0.45.so.0`）

| | 11-29 件（ABI20 deb 内解出） | 本轮件 | `comm` 结论 |
|---|---|---|---|
| 定义符号数 | **159** | **159** | removed **0** / added **0** |

即 patch 集在两轮里一致、无符号消失、也无「新增符号」遗留差异（reclaim 新函数在 11-29 件里就已存在）。

## 4. 版本号与成对安装（本轮决策点，总管 2026-12-09 裁决 A）

`dpkg --compare-versions` 实测：

1. `0.59.0-1+b1+elden1` **>** `0.59.0-1+b1` —— 设备现装件，升级语义成立（`apt` 不会判降级）。
2. `0.59.0-1+b1+elden1` **<** `0.59.0-elden1` —— 我方 ABI20 旧件（revision 首字符 `1` < `e`）。
   ⇒ **两个 deb 必须同一 `apt-get install` 调用成对装，且不要与 `out/phosh059-stage/` 旧件混用**：
   新 `phosh` 精确锁 `phosh-common (= 0.59.0-1+b1+elden1)`，旧 `phosh-common 0.59.0-elden1` 不满足，反之亦然。
3. 将来 forky 出 `0.59.0-2`：`0.59.0-2` **>** `0.59.0-1+b1+elden1` —— 上游件仍可正常覆盖我方件（「上游优先」成立）。
   （这也是不选 `0.59.0-elden2` 的原因：`0.59.0-2 < 0.59.0-elden2`，会把上游件当成降级。）

**control 依赖 token 变更（单列一行，按总管要求）**：
`Depends: … libgnome-desktop-3-20t64 …` → `… libgnome-desktop-3-21 …`，其余 Depends/Recommends/Breaks/Description 逐字不动。
依据（设备侧既有取证，未重跑）：`reports/phosh-reclaim-reinstall-r71-20261209.md` P2 的 `apply-p2-install.log`
（`phosh : 依赖: libgnome-desktop-3-20t64 但是它将不会被安装`）+ 同报告 P0 `dpkg -l` 读数（forky 只有
`libgnome-desktop-3-21 51.0-1`）+ 12-02 刷新 apt history（`Remove: … libgnome-desktop-3-20t64:arm64 (44.3-3)`），
原始日志目录 `out/sensor-r71/`。

**phosh-common 的 `Breaks/Replaces` 同步**：`phosh (<< 0.59.0-elden1)` → `phosh (<< 0.59.0-1+b1+elden1)`。
理由同上第 2 条：新 phosh 版本 `< 0.59.0-elden1`，若 `Breaks` 留在旧值，`phosh-common` 会 Break 掉自己的搭档 ⇒
两包无法同时可配置。这两行是「随版本走的机械跟随」，payload 未动（`diff -r` 与旧件除 `DEBIAN/control` 外**完全一致**）。

## 5. 产物

| 件 | size | sha256 |
|---|---|---|
| `out/phosh-abi21-r71/phosh_0.59.0-1+b1+elden1_arm64.deb` | 6,536,318 B | `a230eb1cd1a359418975aa075817bc9c2c35f61f9cc43351e3445437f302214c` |
| `out/phosh-abi21-r71/phosh-common_0.59.0-1+b1+elden1_all.deb` | 184,120 B | `7898be10823ca518989dc8bc3681fcd5ddfdb9478488c726feee1a7bcacd17ec` |
| （旧 ABI20 对，未动）`out/phosh059-stage/phosh_0.59.0_arm64.deb` | 6,522,378 B | `76de2b55902a33b7eb76715962516edb47b9d66acc19051eeebc7779955d5b8b` |

`dpkg-deb -c` 路径集合与旧包 **逐条相同**（56 项），`usr/libexec/phosh`、`usr/libexec/phosh-calendar-server`、
插件/`plugins/prefs`/`pkgconfig`/`include/phosh` 全在；locale/schemas/session/dbus/systemd 仍归 `phosh-common`。
`sha256sum -c` 用 `out/phosh-abi21-r71/SHA256SUMS`。体积 +14 KB = 二进制约 +13 KB（abi21 链接结果），未 strip（与 11-29 件同口径）。

## 6. 回退方式（设备侧，供 physical-exec lane）

```sh
apt-mark unhold phosh phosh-common
apt-get install -y --allow-downgrades phosh=0.59.0-1+b1 phosh-common=0.59.0-1
# 或：dpkg -i /root/pre-r71/phosh_0.59.0-1+b1_arm64.deb /root/pre-r71/phosh-common_0.59.0-1_all.deb
```
（`/root/pre-r71/` 备份 = 12-09 P0 已做，`eae32c48…` / `82f122d5…`。）

## 7. P2 命令（一行，physical-exec lane）

```sh
scp out/phosh-abi21-r71/phosh_0.59.0-1+b1+elden1_arm64.deb out/phosh-abi21-r71/phosh-common_0.59.0-1+b1+elden1_all.deb root@192.168.7.1:/tmp/ && ssh root@192.168.7.1 'apt-get install -y /tmp/phosh_0.59.0-1+b1+elden1_arm64.deb /tmp/phosh-common_0.59.0-1+b1+elden1_all.deb && apt-mark hold phosh phosh-common'
```

## 8. 诚实边界 / 残留

- 只做静态判定（readelf/objdump/nm/dpkg-deb）；本 lane **未上机**，P2/P3 由 physical-exec lane 执行。
- `Depends` 未跑 `dpkg-shlibdeps` 全量复核，也未跑 `apt install -s` 试装（与 11-29 同边界）；本轮只把
  「必然失败的 `-20t64`」换成 forky 实有的 `-21`，其余名义依赖仍按 0.59 debian/control 沿用。
- 未 strip（deb 内含 debug_info），若部署后要省空间另出 strip 版。
- 资源槽：build-slot `204232-2429527-…`（-j10，申请 16 只给 10）、mem-slot `204232-2429605-…`，**收工已 drop**。
