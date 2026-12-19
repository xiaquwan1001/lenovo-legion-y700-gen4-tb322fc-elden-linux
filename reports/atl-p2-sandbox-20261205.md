# ATL P2：bwrap 沙箱 + `.desktop` 桌面集成（2026-12-05，第十六轮 lane c）

> 性质：**主机侧**，零设备写、零外发（未 ssh/adb/fastboot，未发邮件/issue/MR/评论，未 `git push`）。
> 物料沿用 P0/P1：前缀 `~/.local/atl-20261204`（**只读绑定，未改**）、art 产物 `out/atl-20261204/src/art_standalone/out/host/linux-x86`、
> APK `out/atl-20261204/src/atl_test_apks/`。夹具 `scripts/atl-run.sh` **只读复用**（未改一字，`git status` 里它不是本 lane 的改动）。
> 新工具：`scripts/atl-sandbox.sh`（467 行 / 22455 B）、`scripts/atl-desktop.sh`（240 行 / 10651 B）。产物 `out/atl-p2-20261205/`。
> 上游依据 = `TASKS/next/T105.md` §2 决策⑦（沙箱 = bwrap 自建，不用 Flatpak）与⑧（独立前缀分发）。

## 0. 一句话

`demo_app.apk` 在 **bwrap 沙箱里**、`vscreen exec lob-remake` 的无头 sway 上**真出窗**：
`stage=5-window attribution=ran_ok window_hit=1`（`out/atl-p2-20261205/demo_app/stages.tsv`），窗口标题 `demo_application`，
截图为实渲染的 "hello PoC world! / second one (static)"；`.desktop` 安装→卸载后 `--residue` 回到 **rc=0**；
残留判据在伪造残留目录上返回 **rc=1**（阴性对照会红）。

## 1. 两脚本接口表

### 1.1 `scripts/atl-sandbox.sh`（bwrap 包装器）

| 子命令 | 作用 | 退出码 |
|---|---|---|
| `--help` | 用法 + 沙箱形状 + 显示隔离约束 | 0 |
| `--list` | 列 APK 物料（字节/原生库数/ABI，`unzip -Z1`） | 0 |
| `--dry-run <apk> [--net]` | 只自检 + 打印将执行的 bwrap argv 与外层命令；**不起 vscreen、不跑 APK、不写目录** | 0 / 2 |
| `--run <apk> [-t 秒] [--net] [-p profile]` | 真跑：`vscreen exec <profile>` 里 bwrap 跑 ATL + 并行出窗采样 | 0 ran_ok / 1 归因 / 2 环境不可用 |
| `--self-test` | 离线自检（7 条断言，0.2 s） | 0 / 1 |
| `--__inner <apk>` | 内部：vscreen exec 里那层，做显示断言后 exec bwrap | ATL 退出码 / 2 REFUSE |

沙箱形状（`out/atl-p2-20261205/demo_app/bwrap-argv.txt`，61 行，即内层真正 `exec` 的那一串）：

- 根只来自 `/usr`、`/etc`（`/lib /lib64 /bin /sbin` 是 `--symlink` 到 `usr/*`）⇒ **宿主 `/` 不进沙箱**；
- `--ro-bind <前缀>` ×2（ATL 前缀、art 产物）+ `--ro-bind <apk>` ⇒ 沙箱内写前缀必然 EROFS；
- `--dev-bind /dev /dev`、`--proc /proc`、`--unshare-pid`、`--die-with-parent`；
- 可写区只有 per-apk 四个：`appdata`(=`ANDROID_APP_DATA_DIR`)、`art-cache`(=`ANDROID_DATA`)、`home`(=`HOME`)、`tmp`(挂到 `/tmp`)；
- 宿主 socket 共享：`/tmp/.X11-unix`、`$XDG_RUNTIME_DIR`（wayland socket + dbus/portal）、`/tmp/vscreen/<profile>/run`；
- **网络默认不隔离**（与 P1 基线可比），`--net` 才加 `--unshare-net`（断网档）—— 见 §7 已知缺口第 1 条的口径说明。

### 1.2 `scripts/atl-desktop.sh`（per-apk 桌面入口）

| 子命令 | 作用 | 退出码 |
|---|---|---|
| `--help` | 用法 + 安装落点 + 残留判据契约 | 0 |
| `--emit <apk> --out <dir>` | 只生成 `<dir>/atl-<stem>.desktop` | 0 / 2 |
| `--install <apk> --prefix <dir>` | 落位 `<prefix>/share/applications/atl-<stem>.desktop` + `<prefix>/bin/atl-<stem>`（幂等覆盖） | 0 / 2 |
| `--uninstall <apk> --prefix <dir>` | 删两件 + 回收空目录，打印 `removed_count` | 0 / 2 |
| `--residue <prefix>` | **契约：rc0 = 残留 0；rc1 = 有残留并逐条列出；rc2 = 前缀不存在/无法判定** | 0 / 1 / 2 |
| `--self-test` | 离线自检（8 条断言，0.19 s） | 0 / 1 |

`.desktop` 的 `Exec` **只指向 `scripts/atl-sandbox.sh --run <apk>`，绝不指向裸 `android-translation-layer`** ——
这是把 P1 的显示隔离事故（`archive/20261219-reports-old/t105-atl-p1-20261204.md` §3）在**入口层面**堵死；`D3 NEG` 断言就是查这条。

## 2. self-test：断言数与 NEG 原文

命令与读数（两份都是离线、非 GUI）：

```
$ bash scripts/atl-sandbox.sh --self-test      # PASS=7 FAIL=0，real 0m0.207s
$ bash scripts/atl-desktop.sh --self-test      # PASS=8 FAIL=0，real 0m0.185s
```

`atl-sandbox.sh` 的 7 条（3 条 NEG）：

```
  ok:   S1 --help 列出 --run/--dry-run/--self-test
  ok:   S2 --list 命中 demo_app.apk
  ok:   S3 --dry-run argv：前缀 ro-bind、无 rw 前缀、dev-bind /dev、proc、per-apk appdata、默认不断网
  ok:   S4 NEG: 沙箱内写只读前缀被拒（touch: cannot touch '/home/xuqianhui/.local/atl-20261204/__atl_sandbox_probe': Read-only file system rc=1）
  ok:   S5 沙箱内 per-apk 可写区可写
  ok:   S6 NEG: WAYLAND_DISPLAY 非空 ⇒ REFUSE rc=2（REFUSE: 继承了 WAYLAND_DISPLAY=wayland-0（GTK 会打到用户真实桌面））
  ok:   S7 NEG: DISPLAY=:0（宿主桌面）⇒ REFUSE rc=2（REFUSE: DISPLAY=:0 是宿主桌面，拒绝建可见窗口）
```

`atl-desktop.sh` 的 8 条（4 条 NEG）：

```
  ok:   D1 --help 列出 --emit/--install/--uninstall/--residue
  ok:   D2 --emit 生成 atl-demo_app.desktop（Type/Exec→atl-sandbox/X-ATL-APK）
  ok:   D3 NEG: Exec 不含裸 android-translation-layer
  ok:   D4 --install 落位：share/applications/atl-demo_app.desktop + bin/atl-demo_app(可执行)
  ok:   D5 --residue 在装好的前缀上 rc=1 且列出两件（residue=2 prefix=…/prefix）
  ok:   D6 NEG: 伪造残留 ⇒ rc=1 且逐条列出（residue=2 prefix=…/fake）
  ok:   D7 NEG: 前缀不存在 ⇒ rc=2（不当成干净）
  ok:   D8 安装→卸载→residue rc=0（removed_count=2）
```

S4/S5 是**真 bwrap 执行**（不是字符串比对）：同一个最小根里，`--ro-bind` 的前缀写入必须失败、`--bind` 的可写区写入必须成功 ——
一条防「判据只会红」，一条防「什么都没跑」的假绿。S6/S7 直接打内层，触发 `REFUSE` 与 rc=2。

## 3. 真跑读数（验收核心，不是自测）

```
$ bash scripts/atl-sandbox.sh --run out/atl-20261204/src/atl_test_apks/demo_app.apk -t 30
[atl-sandbox.sh] 跑 demo_app.apk（sandbox=bwrap profile=lob-remake timeout=30s 宿主 DISPLAY=:0 已剥离）→ …/out/atl-p2-20261205/demo_app
[atl-sandbox.sh] 内层 rc=124（REFUSE ⇒ 2）
apk=demo_app.apk
stage=5-window
attribution=ran_ok
counters=java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0
atl_rc=124 inner_rc=124 window_hit=1
window_hits=|demo_application|3465972
profile=lob-remake host_display_stripped=yes (WAYLAND_DISPLAY 断言为空, DISPLAY!=:0) GDK_BACKEND=x11
exit 0
```

- `window_hit=1` 的来源 = `out/atl-p2-20261205/demo_app/raw/sway-watch.jsonl`（91 行采样 = 90 帧 + 末行 `WATCH_DONE`，其中 88 帧抓到窗；首帧原文
  `{"win": [["floating_con", null, "demo_application", 3465972]]}`），采样器 = `scripts/atl-run.sh --__swaywatch`（只读复用）；
- `atl_rc=124` = 30 s 时间盒到点由 `timeout` 收尸（APK 还活着 = 正常，与 P1 口径一致）；`inner.log` 原文
  `inner: DISPLAY=:3 WAYLAND_DISPLAY=unset profile=lob-remake host_display=:0` ⇒ 显示隔离两条断言都过；
- 截图（`grim` 抓 lob-remake 的 wayland 输出，2560×1440）：`out/atl-p2-20261205/demo_app/window-12.png`、`window-18.png`，
  两张 21495 B 同尺寸、内容为标题 `demo_application` + "hello PoC world! / second one (static)" 的实渲染窗；
  抓帧命令（与 `--run` 并行，`DISPLAY` 未参与，只连 vscreen 的 sway）：
  `env -u DISPLAY XDG_RUNTIME_DIR=/tmp/vscreen/lob-remake/run WAYLAND_DISPLAY=wayland-1 /tmp/atl-dev/grim-root/usr/bin/grim out/atl-p2-20261205/demo_app/window-12.png`（rc=0）。
- **未碰 `:0`**：`--run` 外层自己 `env -u WAYLAND_DISPLAY -u DISPLAY`，`DISPLAY=:3` 来自 `/tmp/vscreen/lob-remake/display`。

per-apk 隔离的副产物（读数，不是推断）：沙箱内 `HOME` 指到 `out/atl-p2-20261205/demo_app/home`，
`du -sh` 显示 `home/.cache/art` = **80 M**（dex2oat 的 art 缓存）—— 即宿主 `~/.cache/art`（143 M，`stat` 显示最后改动 2026-12-04 11:37，
本 lane 未动它）这次**没有被写**。这正是把 `HOME` 一起关进沙箱的价值。

## 4. `.desktop` 安装 / 卸载前后目录差异

```
$ P=out/atl-p2-20261205/desktop-prefix; APK=out/atl-20261204/src/atl_test_apks/demo_app.apk
$ find $P | sort                       # before（只有前缀本身，1 行）
out/atl-p2-20261205/desktop-prefix
$ bash scripts/atl-desktop.sh --install $APK --prefix $P      # rc=0
$ find $P | sort                       # after（6 行）
out/atl-p2-20261205/desktop-prefix
out/atl-p2-20261205/desktop-prefix/bin
out/atl-p2-20261205/desktop-prefix/bin/atl-demo_app
out/atl-p2-20261205/desktop-prefix/share
out/atl-p2-20261205/desktop-prefix/share/applications
out/atl-p2-20261205/desktop-prefix/share/applications/atl-demo_app.desktop
$ bash scripts/atl-desktop.sh --uninstall $APK --prefix $P    # rc=0，removed_count=2（空目录一并回收）
$ find $P | sort                       # after uninstall（回到 1 行）
out/atl-p2-20261205/desktop-prefix
$ bash scripts/atl-desktop.sh --residue $P                    # residue=0 prefix=…；rc=0
```

## 5. 残留判据的阴性对照（判据必须会红）

| 场景 | 命令 | 读数 / rc |
|---|---|---|
| 刚装好（两件都在） | `atl-desktop.sh --residue $P` | `residue=2`，逐条列出 `bin/atl-demo_app`、`share/applications/atl-demo_app.desktop`，**rc=1** |
| 卸载后 | 同上 | `residue=0`，**rc=0** |
| 伪造残留（gate 同形） | 见下 | `residue=2`，**rc=1** |
| 前缀不存在 | `--residue /tmp/nope` | **rc=2**（「无法判定」不许冒充「干净」） |

```
$ mkdir -p /tmp/atl-fake-residue/{applications,data} && : > /tmp/atl-fake-residue/applications/fake.desktop && : > /tmp/atl-fake-residue/data/leftover
$ bash scripts/atl-desktop.sh --residue /tmp/atl-fake-residue
residue=2 prefix=/tmp/atl-fake-residue
  leftover: /tmp/atl-fake-residue/applications/fake.desktop
  leftover: /tmp/atl-fake-residue/data/leftover
rc=1
```

判为残留的四类（`find` 一次走完）：`*.desktop`、`*/bin/atl-*`、`data/|appdata/|art-cache/` 下任何东西。

## 6. 本 lane 的门（自带阴性对照）

```
$ bash .pi/plans/2026-12-05-ATL-P2沙箱与D12裁定/gate.sh --lane c
  ok:   A1 bash -n scripts/atl-sandbox.sh / --help
  ok:   A1 bash -n scripts/atl-desktop.sh / --help
  ok:   A2 报告契约（bwrap/残留/window_hit/.desktop/回滚）
  ok:   S1 两脚本 --self-test rc=0 且含 NEG 断言
  ok:   S2 --residue 在伪造残留上 rc≠0（会红）
  ok:   X 阴性对照：桩报告判红
== gate rc=0 ==
```

## 7. 回滚方式

本 lane 只新增文件，**不改**系统件、不改 `~/.local/atl-20261204`、不改 SSOT：

1. 单枚 APK 的沙箱现场：`rm -rf out/atl-p2-20261205/<apk>/`（appdata/art-cache/home/tmp 全在里面，`home/.cache/art` 也在里面）；
2. 桌面入口：`scripts/atl-desktop.sh --uninstall <apk> --prefix <P>`，随后 `--residue <P>` 必须 rc=0；
3. 整个 P2 的落盘：`rm -rf out/atl-p2-20261205/`；工具本身 `git clean -f scripts/atl-sandbox.sh scripts/atl-desktop.sh`；
4. 前缀与 P0/P1 产物不动 ⇒ 回滚后 ATL 链仍是 P1 状态（`scripts/atl-run.sh --run` 照旧可跑）。

## 8. 已知缺口（如实记，不粉饰）

1. **`--net` 的语义是我按「加隔离」实现的**：默认不 `--unshare-net`（与 P1 基线可比、避免把「跑不起来」误归因成沙箱），
   加 `--net` 才断网。若期望相反（`--net` = 放行网络），这是接口口径要改的一行，需父代理确认。
2. **不是机密性沙箱**：`/usr`、`/etc` 整树 ro 可见，`$XDG_RUNTIME_DIR` 整目录 rw 共享（dbus/portal 要它）⇒ 沙箱内仍能连会话总线。
   真正的「最小可见面」需要替 portal 单独开 dbus-proxy，属 P3 范围。
3. **`--ro-bind /usr` 依赖宿主 usr 合并布局**（本机 `/bin /lib /lib64 /sbin` 都是 `usr/*` 软链）；
   非合并布局的机器上要改成直接 `--ro-bind` 那四个目录。
4. **`.desktop` 只做文件层**：没注册 `xdg-desktop-portal` dynamic launcher、没写 `mimeinfo.cache`/`update-desktop-database`，
   也没做图标（`Icon=application-x-android` 是主题名兜底）。真要进菜单，需宿主把 `<prefix>/share` 加进 `XDG_DATA_DIRS`。
5. **只测了 `demo_app`**（纯 Java）。带原生库/GLES 的 APK 在沙箱里是否与 P1 同档（`gl`/`native_symbol`）未测 —— 沙箱多挂的东西只有 ro 前缀、
   art、X11/dbus socket，理论上不改归因，但**本轮没有读数支持这句话，故不写结论**。
6. 截图用的是 `/tmp/atl-dev/grim-root/usr/bin/grim`（x86-64 解出的 grim；系统里没装 grim），属临时物料，未入仓。

## 9. 收尾核实

- `vscreen residue`：`孤儿游戏/Proton 进程: 无`；在用会话 `lob-render`(pid 3295580, :4，lane d)、`limbus`(:1)；
  本 lane 只用了 `lob-remake`（开工时它是死的，`vscreen start lob-remake` 起、收工 `vscreen stop lob-remake` 已收，pid 3142999），从未连 `:0`。
- `ps -eo pid,comm | grep -c '[a]ndroid'` = **0**（无 ATL 进程残留）。
- 前缀干净：`ls ~/.local/atl-20261204/__atl_sandbox_probe` → No such file（S4 的探针没有真的写进宿主前缀）。
- 磁盘：`/` 937 G，用 687 G，可用 203 G（`df -h /`）；本 lane 净增 `out/atl-p2-20261205/` = 86 M（其中 `home/.cache/art` 80 M 是 dex2oat 缓存）。
- `git status --porcelain` 里本 lane 只有 `?? scripts/atl-sandbox.sh`、`?? scripts/atl-desktop.sh`（`out/` 不入仓）；
  其余 `??` 是同轮别的 lane 与父代理的件，**我未触碰**（未写 `INDEX.md`、`TASKS/**`、`versions/*`、`.pi/pending/ledger.jsonl`；未碰 droidloom/phoc/phosh/OSK）。
- 零外发：未 `git send-email`/`git push`/`glab`/`gh` 写/`curl -X POST`；零设备：未 `ssh`/`adb`/`scp`/`fastboot`。
