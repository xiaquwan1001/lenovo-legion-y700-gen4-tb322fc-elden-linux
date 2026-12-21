# phosh 0.59 上机依赖凑齐 — 2026-11-29

Lane 报告。目标：`out/phosh059-stage/` 补齐到 `dpkg --no-act` 级别「无缺失依赖」，**未上机**。
验证脚本：`scripts/phosh059-stage-check.sh`（Depends + NEEDED 双闭合，见文末 Verify）。

## 1. 缺失表 → 处置

| 原缺失/不达标项 | 处置 |
|---|---|
| `libqrcodegen1` | 拉回 trixie `1.8.0-1.2+b2` arm64 |
| `libgmobile2` | **sid/trixie 均无此包名**（实测 Packages 索引）。phosh deb 实测 NEEDED = `libgmobile.so.0`（`objdump -p`），trixie `libgmobile0` 0.3.1 的 SONAME 正是 `libgmobile.so.0` ⇒ phosh Depends 已改为 `libgmobile0`；设备已装 libgmobile0 0.3.1-1，运行时用自编 0.7.5 `.so.0`（`archive/20261219-reports-old/gmobile-075-elden-deploy-20261129.md`）接管同 soname 文件。**不需要打虚拟包** |
| `libevdocument3-4t64` / `libevview3-3t64` | 拉回 trixie evince `48.1-3+deb13u1`，连带传递依赖 libgxps2t64 / libkpathsea6 / libsynctex2 / libspectre1（→libgs10 + libgs10-common）+ libgspell-1-3（→libgspell-1-common + libenchant-2-2）全部拉齐 |
| `libgnome-bluetooth-3-0-13t64` | **trixie 无 t64 后缀包名**（那是 sysroot/Ubuntu 命名）；trixie 实名 `libgnome-bluetooth-3.0-13`（设备已装 47.1-1，soname `libgnome-bluetooth-3.0.so.13` 匹配 NEEDED）⇒ phosh Depends 已改名 |
| `gnome-shell-common` 48.7 < 49 | 拉回 **sid** `51.0-4` arch:all（纯数据包，Depends 只有 dconf-gsettings-backend，不拽核心栈） |
| `phoc` 0.46.0-1 < 0.52 | 走方案 ②：phosh deb Depends 改为 `phoc (>= 0.46)`（本地 divert 真装 0.59 二进制，不伪造 dpkg 版本；见 §4） |
| `phosh-common` 0.46 ≠ 0.59.0-elden1 | 原 phosh deb 已内含全部 schemas/翻译/桌面文件（实测），按 Debian 布局**拆分**：arch-indep 数据（/usr/share、/usr/lib/systemd/user）打成 `phosh-common_0.59.0-elden1_all.deb`（含 glib-compile-schemas postinst），phosh 保留 binary/plugins/include；phosh Depends 保持 `phosh-common (= 0.59.0-elden1)` |

**裁决记录（父代理）**：
- `xdg-desktop-portal-phrosh_0.59.0-0elden1_arm64.deb` **撤出正式 stage**，移入 `out/phosh059-stage/deferred/`。原因：sid 交叉编产物硬性要求 glib≥2.88 / gtk4≥4.20 / pango≥1.58 / adwaita≥1.5，满足它需整套 sid GTK4/GLib 核心栈替换 trixie 核心（glib 2.84→2.90），违背「不动 trixie 核心库」。缺口登记：phrosh portal 需单独立项（走 sid 栈或降编）。
- `gnome-settings-daemon_49.1-0elden1_arm64.deb` Depends `libgweather-4-4t64` 系 sysroot 命名误差：实测 gsd 全部 ELF 仅 `gsd-datetime` NEEDED `libgweather-4.so.0`，trixie `libgweather-4-0t64` 4.4.4（设备已装）提供 ⇒ gsd deb Depends 已改名为 `libgweather-4-0t64`（gsd 保留在 stage，它是 phosh Recommends 但 49 与 phosh 49 特性配套）。

## 2. stage 逐件清单（版本 + 来源 + sha256）

来源：`T` = trixie (deb.debian.org/debian/pool, main)、`S` = sid (deb.debian.org/debian, main)、`E` = elden 自编/改包（主机 amd64 上 repack）。

| deb | 版本 | 来源 | sha256 |
|---|---|---|---|
| phosh_0.59.0_arm64.deb | 0.59.0-elden1 | E（并行 lane 编；本轮 repack：Depends 3 处改名/降门 + 数据拆出） | 76de2b55902a33b7eb76715962516edb47b9d66acc19051eeebc7779955d5b8b |
| phosh-common_0.59.0-elden1_all.deb | 0.59.0-elden1 | E（本轮新打，自 phosh deb 拆出） | 33edda0fd89b2b58df71a294ae82b7c5d1082f7d266bd7be901e41f4ecc1acb4 |
| gnome-shell-common_51.0-4_all.deb | 51.0-4 | S pool/main/g/gnome-shell/ | b0a3d8053230b4872ff5fa3c2b7f53ea018696818ab5bbe01dae7a5f66ac4c46 |
| gsettings-desktop-schemas_51.0-2_all.deb | 51.0-2 | S pool/main/g/gsettings-desktop-schemas/ | 98347ec0e280db3de64603b3d5a2c9d96b7cbfbb8f99d1e7d1408127b6f64164 |
| gnome-settings-daemon_49.1-0elden1_arm64.deb | 49.1-0elden1 | E（本轮 repack：libgweather-4-4t64→libgweather-4-0t64） | 70c46e640c6cf018fd0869e00e80f83223b36296fcc198c32fd57ba8296630f5 |
| libqrcodegen1_1.8.0-1.2+b2_arm64.deb | 1.8.0-1.2+b2 | T pool/main/q/qr-code-generator/ | c5eef5f80fac421a1867608ea3941bacfb798999de69b921d5ee1ec15d2db719 |
| libevdocument3-4t64_48.1-3+deb13u1_arm64.deb | 48.1-3+deb13u1 | T pool/main/e/evince/ | 2b8aa848084964039bbc9c5b11467425a8442038fbf3f47381cefe825770b127 |
| libevview3-3t64_48.1-3+deb13u1_arm64.deb | 48.1-3+deb13u1 | T pool/main/e/evince/ | 002824f51c327d6c84a12c1717e05397eb800faa50e002d0249f0ec810b581f1 |
| libgxps2t64_0.3.2-4+b2_arm64.deb | 0.3.2-4+b2 | T pool/main/libg/libgxps/ | 636ee1f7b8af67d029a56e56b4749ab905dacf81dac0602c16b79123bfbb8c7e |
| libkpathsea6_2024.20240313.70630+ds-6_arm64.deb | 2024.20240313.70630+ds-6 | T pool/main/t/texlive-bin/ | e6eed295925f509ef2537a59532d048a37beee3e23dbbc7566ef7f22c7de8dd6 |
| libsynctex2_2024.20240313.70630+ds-6_arm64.deb | 2024.20240313.70630+ds-6 | T pool/main/t/texlive-bin/ | 08c71dafaef80ac440495a929aed00e80dd2d89f8582e88f0eff65ee3b6119de |
| libspectre1_0.2.12-1+b2_arm64.deb | 0.2.12-1+b2 | T pool/main/libs/libspectre/ | 5305132fc56ee0044187c6e92e821b67a61b7e325f3e8183ead21f8ff43c58b3 |
| libgs10_10.05.1~dfsg-1+deb13u3_arm64.deb | 10.05.1~dfsg-1+deb13u3 | T pool/main/g/ghostscript/ | 8361ebee8f50378e00e3ba668979a683b872126c03db9d5e1862a6cce2ccd91e |
| libgs10-common_10.05.1~dfsg-1+deb13u3_all.deb | 10.05.1~dfsg-1+deb13u3 | T pool/main/g/ghostscript/ | d068356a8e7285cf8e74d2c66b3c198822570120704becf7211beed2f05c094f |
| libgspell-1-3_1.14.0-2+b1_arm64.deb | 1.14.0-2+b1 | T pool/main/g/gspell/ | c07434bfa275959a418b1211dc2f1a9080c8d72cf5b36030d26b1d1cee376c4a |
| libgspell-1-common_1.14.0-2_all.deb | 1.14.0-2 | T pool/main/g/gspell/ | d0a10ca850f6f2532541719eed90797742d1891a272490c219c7729996a3b4db |
| libenchant-2-2_2.8.2+dfsg1-3_arm64.deb | 2.8.2+dfsg1-3 | T pool/main/e/enchant-2/ | b23a57774d85542468fe295b46af21d4e1c0f93c3a1221a84a09c93007947b2d |
| user-session-migration_0.4.3+nmu1_arm64.deb | 0.4.3+nmu1 | T pool/main/u/user-session-migration/（sid gsettings-desktop-schemas 51 的 Depends） | c0d9aca5ab88482bbe7659348641674914e3e455deaec9beb11e702aed37e157 |
| xdg-desktop-portal-phosh_0.59.0-0elden1_arm64.deb | 0.59.0-0elden1 | E（并行 lane，未改） | 93830eef2d00e50cb57f3aeeeebe86eeadacd34f5db12bf485ef0e981f68ef8f |

`deferred/xdg-desktop-portal-phrosh_0.59.0-0elden1_arm64.deb` 不计入正式 stage。

## 3. 版本策略两处

1. **phosh-common**：真实拆分（非空壳元包）。arch-indep 数据归 phosh-common，与 Debian 官方 phosh 拆包布局一致；`phosh-common 0.59.0-elden1` Breaks/Replaces `phosh (<< 0.59.0-elden1)`，覆盖旧 phosh 0.46 所拥有的 share/systemd 文件，升级无文件冲突。
2. **phoc**：选方案 ②（推荐项，已执行）。phosh Depends = `phoc (>= 0.46)`：设备 dpkg 记 phoc 0.46.0-1，实际二进制是 divert 到位的 phoc 0.59 —— 不在 dpkg 层伪造 0.59 版本号。方案 ①（打 phoc_0.59.0-elden1 空包 Provides/Replaces）判据：只有当未来有**其它包**以 `phoc (>= 0.5x)` 为 Depends 需要被 apt 解析时才需要；目前仅 phosh 一个消费者，② 足够且诚实。

## 4. 安装命令（设备，按序；本轮未执行）

```sh
# 主机：同步 stage 到设备
scp out/phosh059-stage/*.deb root@192.168.7.1:/tmp/phosh059-stage/
# 设备（root）：
dpkg -i /tmp/phosh059-stage/*.deb        # 一把装齐（闭合已在主机验证过）
apt-get -f install                        # 兜底（预期无动作）
glib-compile-schemas /usr/share/glib-2.0/schemas/ || true
systemctl --user daemon-reload
```

回滚：
```sh
# phosh 系回到 trixie 版
apt-get install --reinstall phosh=0.46.0-3+deb13u1 phosh-common=0.46.0-3+deb13u1 xdg-desktop-portal-phosh=0.46.0-2
apt-get install --reinstall gnome-shell-common=48.7-0+deb13u2 gsettings-desktop-schemas=48.0-1 gnome-settings-daemon=<trixie版>
apt-get purge libevdocument3-4t64 libevview3-3t64 libqrcodegen1 libgxps2t64 libkpathsea6 libsynctex2 libspectre1 libgs10 libgspell-1-3 libenchant-2-2 user-session-migration
glib-compile-schemas /usr/share/glib-2.0/schemas/ || true
```

## 5. 残余风险

- phosh 二进制按 gmobile 0.7.5 编译，运行时靠 divert 的自编 `libgmobile.so.0`（dpkg 记 libgmobile0 0.3.1）；若 gmobile divert 被发行版升级冲掉会回落 0.3.1，可能缺符号 —— 上机首验 `ldd /usr/libexec/phosh` + 启动日志。
- gnome-shell-common 51.0-4 为 sid arch:all，与设备上 48 系 gnome-shell 相关数据（若 GNOME 会话共存）不一致；本机只用 phosh 会话，风险低。
- libgs10（ghostscript）仅因 libspectre1 而引入，体积较大；如嫌重可在 evince 不看 PS 时另议裁剪。
- phrosh portal 缺位：screenshot/appchooser 等 GTK4 portal 走不到 phrosh，需立项。

## Verify（实跑）

```
$ sh scripts/phosh059-stage-check.sh
…（全 [OK]）
== summary ==
depends + NEEDED checked: 283, satisfied: 283, missing: 0
no missing dependencies - stage is complete
exit=0
```

结论（3–5 行）：
- `/home/xuqianhui/y700-elden/out/phosh059-stage/` 19 件 deb，Depends + NEEDED 双闭合 283/283 全满足（对设备 trixie 已装版本 + stage 内 deb 求值），`dpkg --no-act` 级别无缺失。
- `/home/xuqianhui/y700-elden/scripts/phosh059-stage-check.sh`：POSIX sh，双快照（device-dpkg-query.txt / device-ldcache.txt，均本轮只读 ssh 取回）。
- phosh deb Depends 三处修正（phoc>=0.46 / libgmobile0 / libgnome-bluetooth-3.0-13）+ phosh-common 真拆分 + gsd gweather 改名，均有 NEEDED 实测证据。
- phrosh 已按裁决撤入 `/home/xuqianhui/y700-elden/out/phosh059-stage/deferred/`。
- 本轮未上机、未改共享 sysroot、未发信。
