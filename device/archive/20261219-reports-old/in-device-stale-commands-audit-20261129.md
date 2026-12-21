# 在机（trixie）「过时/有害命令」审计 + 安全修正（lane C，2026-11-29 晚）

- **判据现态**：设备 root@192.168.7.1 = Debian GNU/Linux 13 (trixie)，内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`，systemd PID1。apk / OpenRC（`rc-service`/`rc-update`/`rc-status`）/ busybox applet 链接 / `eldroid-bootctl` / `reboot2` / 设备侧 `python3` **均不存在**。历史上设备跑过 Alpine musl 1.2.6（~2026-10 前）与 forky/sid（10 月底）。
- **方法**：以 `reports/stale-alpine-audit-{docs,scripts}-20261119.md`、`archive/20261219-reports-old/stale-cleanup-b-docs-20261119.md`、`archive/20261219-reports-old/script-cleanup-audit-20261112.md`（11-19/11-12 两轮）为已有结论底本，逐条核对**当前树**哪些已修 / 仍残留；再按派工单判据 2（打爆类）与判据 4（口径类）补扫 `scripts/**`、`RUNBOOK-BRINGUP/`、`DEVICE/`、`RESOURCES/`、`reports/`（近 30 天）、`.pi/memory/`、`PITFALLS/`。全主机侧静态审计，未碰设备。
- **边界遵守**：未改 `TASKS/`、`INDEX.md`、`AGENTS.md`、`DEVICE/README.md`、`RESOURCES/README.md`、`PITFALLS/`、任何共享 README 正文（`scripts/README.md`/`reports/README.md` 为门禁生成器产物，按门禁提示重生成）。未 commit。

## 汇总数字

| 档 | 条数 | 说明 |
|---|---|---|
| 有害（会打爆/破坏） | **6** | 行为级，本轮**只登记/加注不改行为** |
| 过时（会误判） | **9** | 其中 **8 处已就地加注/改注释**（纯注释，无行为变更） |
| 已废弃路径（不在盘） | **4** | 加注 2 处，其余沿用 11-19 轮已落地的作废标记 |
| 已就地修改的文件 | **10 个脚本 + 2 个生成器索引** | 见 §三 diff 摘要 |

复现命令：
```bash
grep -rnE 'apk (add|del|list)|rc-service|rc-update|/etc/apk' scripts/ --include='*.sh' | grep -v RETIRED
grep -rnE 'pkill -f|pgrep -f' scripts/ --include='*.sh'          # 对照 .pi 技能 pkill-self-match
grep -rn 'glibc-rootfs' scripts/ RESOURCES/README.md
bash scripts/check-doc-assets.sh && bash scripts/check-doctor.sh
```

## 一、有害（会打爆设备/会话）——只登记 + 加注，行为变更只出补丁建议

| # | 文件:行 | 现文本（摘） | 为何有害 | 当前正确写法 | 处置 |
|---|---|---|---|---|---|
| H1 | `scripts/deploy-zh-ime.sh:103`（原 :95） | `as "$E pkill -f elden-ime-focusd"` | 裸字面量自匹配（技能 pkill-self-match）：经 ssh/`su -c` 远端执行时模式会命中承载它的命令行 | `pkill -x elden-ime-focusd`（comm 精确匹配） | ✅ 已加头注 ⚠；行为补丁建议：改 `-x`（143 行 `pgrep -f` 判活同理） |
| H2 | `scripts/wd-net-baseline.dev.sh:11` | `rc-service waydroid-container start` | trixie 无 rc-service ⇒ 前置恒失败，**后续网络基线测量在错误前提下跑**（静默误导） | `systemctl start waydroid-container` | ✅ 已加 ⛔ RETIRED 头（与 11-27 同族 dev 件口径一致） |
| H3 | `scripts/waydroid-haptics-setup.sh:49`（原 :41） | `rc-update show … \|\| rc-update add elden-hapticd default` | 无 rc-update ⇒ 该行恒失败，hapticd 永不被启用（静默） | `systemctl enable --now elden-hapticd`（现役 unit 见 rootfs/debian/stage.sh:412） | ✅ 已加头注 ⚠ |
| H4 | `scripts/fix-ab-mark-successful.sh:269-272` | `rc-update add qbootctl default` / `rc-service qbootctl …` | Alpine/OpenRC 专用；Debian 根上 :19 `[ -e /etc/init.d/qbootctl ]` 先 exit 1（自守卫，不致破坏，但槽标记流程会误判「已修」） | distro `qbootctl.service`（`qbootctl -m b`，PITFALLS #126） | ✅ 已加 ⛔ RETIRED 头 |
| H5 | `scripts/waydroid-proxy-setup.sh:79`（原 :73） | `command -v adb … \|\| apk add --no-cache android-tools` | 兕底 apk 在 trixie 恒失败（且设备侧装 adb 本就多余） | `apt-get install -y android-tools`，或删兜底 | ✅ 已加头注 ⚠（主路径 ip rule 注入不依赖 apk，仍可用） |
| H6 | `scripts/android-ksu-flash.sh:154,156` | `adb shell 'getprop …'` | 未带 `-s $SER`：多设备/误连时命令打到**别的设备**（刷机类脚本风险放大）；同文件 fastboot 侧已带 `_a` 后缀纪律但 adb 未带 serial | `adb -s "$SER" shell …`（先 `adb devices` 取唯一 serial） | 只登记（上机脚本，改行为需实测）；建议随下次该脚本开门时一并改 |

核过、**不算有害**的同类命中（避免夸大）：`scripts/serial-probe.sh:19-22`、`serial-capture.sh:12`、`lib-fastboot.sh:92`、`linux-state-audit.sh:161`、`waydroid-haptics-bake-vendor.sh:51` 等 `pgrep -f` 均已用 `[x]` 括号技巧或 comm 匹配，符合 pkill-self-match 技能；`net-up-manual.sh:56` 的 `pkill -f "wpa_supplicant -B -i $IF"` 模式不在本进程 cmdline，风险低（保留现状）；`gui-stress.sh:64` `pkill -f -U $U 'foot|btop|chromium'` 经 `as_user` 包裹，模式含 `|` 不会命中自身完整 cmdline，风险低。`wlr-randr --off`：`scripts/g1-22-dpms-test.sh:28` 注释已实测记录「空操作 + 真熄屏走 org.gnome.ScreenSaver」；`scripts/bisect/README.md:50` 仍把 `wlr-randr --off` 列为 bisiect 工况——在本机它只是**空操作**（非 phoc 杀手，2026-10-07 实测），只会浪费一轮判据，登记为「过时口径」而非有害，建议补半句「空操作，熄屏判据改 SetActive」。

## 二、过时（会误判）——8 处已就地加注/改注释

| # | 文件:行 | 现文本（摘） | 为何过时 | 当前正确写法 | 处置 |
|---|---|---|---|---|---|
| S1 | `scripts/bench-install.sh:11-19` | `apk update; apk add …`（apk 自守卫） | trixie 上直接 exit 1，基准工具装不上 | `apt install -y sysbench stress-ng fio p7zip-full iperf3` | ✅ 已加头注（含 Debian 等效命令）；apt 化=行为变更只登记 |
| S2 | `scripts/bench-run.sh:5-11` | `可选增强工具用 apk 装` / `用法（… Alpine busybox sh）` | 把读者引向 apk；shell 口径过时 | 同 S1 的 apt 行；`sh`（dash/bash 均可） | ✅ 注释已改 Debian 口径 |
| S3 | `scripts/deploy-zh-ime.sh:39`（原 :33） | `apk list -I \| grep -q "^$p-"` | trixie 无 apk ⇒ 依赖检查恒 MISS，提示的 `apk add` 照抄必失败 | `dpkg -s "$p"` + `apt install` | ✅ 已加头注 ⚠；行为补丁建议不改 |
| S4 | `scripts/setup-session-greetd.sh:2-11` | `apk add + config + mode=greetd` | Alpine 期 postmarketOS 模型；trixie 由 systemd greetd 管会话 | 不再使用（历史件） | ✅ 已加 ⛔ STALE 头 |
| S5 | `scripts/openrc-enable.sh` | 「切换到 native Alpine OpenRC」 | 目的本身就是启 OpenRC，trixie 勿跑 | — | ✅ 已加 ⛔ RETIRED 头 |
| S6 | `scripts/win-x86-run.sh:6`、`win-x86-rootfs.sh:6` | `WINE_ROOTFS 默认 /root/glibc-rootfs` | **10-28 实测路径已不存在**，照跑 deploy/运行必失败 | 先重建设备侧目录或显式 `WINE_ROOTFS=` | ✅ 两件均已加 ⛔ STALE 头 |
| S7 | `scripts/bt-up.sh:19` + `greetd-initial-session.sh:80` | `apk add bluez` / `apk add greetd` | apk 提示在 trixie 无效 | `apt install bluez`；greetd 已由 apt 装 | ⚠ 已写注但**被迫回滚**（见 §四），落报告建议栏 |
| S8 | `.pi/memory/notes-display.md:12`、`notes-camera-waydroid.md:26,40,68`、`failures-device.md:5,15,23,105,143,151,157` | `rc-service waydroid-container start`、「Waydroid 走 OpenRC 非 systemd」、apk 坑账 | 记忆文件多为 Alpine 期实测账（自带日期锚定，作历史坑有效）；但**无世代标注的现行口径句**（如 notes-display.md:12 的「Waydroid 走 OpenRC」）会被当作今天的事实 | Waydroid 现由 systemd `waydroid-container.service` 管 | 只登记（记忆文件属 L0 SSOT 边缘，建议父代理统一补「（Alpine 期）」限定）；failures-device.md:151/157 的状态机坑**机理仍在**，仅命令名换 systemctl |
| S9 | `PITFALLS/README.md` #525（`:232`） | `eldroid-bootctl slot info` 纪律 | 工具已不存在（设备无 eldroid-bootctl/python3） | `qbootctl`（只读）+ 主机 `slot-attr.py` | 禁改 PITFALLS ⇒ 建议栏（11-19 轮已列，仍未落） |

## 三、已废弃路径（不在盘）

| # | 位置 | 路径 | 状态 | 处置 |
|---|---|---|---|---|
| P1 | `scripts/win-x86-rootfs.sh:12,21,72`、`win-x86-run.sh:12,19`、`RESOURCES/README.md:497` | `/root/glibc-rootfs` | 设备侧 10-28 实测不存在 | ✅ 两个脚本已加注；RESOURCES/README.md 禁改 ⇒ 建议栏 |
| P2 | `scripts/assert-kernel-sane.sh:11,20` | `build/m1-73` 示例路径 | 树已退役（check-abi-config.sh:62 自注「不再写死已退役的 build/m1-73」） | 主机侧 KDIR 示例，不影响设备；只登记 |
| P3 | `RUNBOOK-BRINGUP/README.md:44-58`、`LINUX-STATE-REPRO.md:207,242`、`f2fs-migration.md` | vk40 件 / `modules-7.2.0*` / `env-pass/backup-20261002/*` / `linux18`、`/dev/sda18` | 11-19 轮 C 类已全部落地（作废块 + 现役替代件，本轮复核仍在位）；f2fs-migration.md:3 ⛔⛔ 全文作废头在位（`/dev/sda18`=ESP 破坏性提示明确） | 已修（前轮），本轮复核确认 |
| P4 | `scripts/deploy-sensord-routec-debian.sh:6-7,67-73` | musl 件改名留档（`.musl.bak`） | **不算过时**：这是现行设计（glibc 根上隔离旧 musl 件），勿误删 | 核过，保留 |

## 四、本轮就地修改（diff 摘要）与门禁

**改了 10 个脚本（全部是注释/头注，零行为变更）**：`fix-ab-mark-successful.sh`、`setup-session-greetd.sh`、`openrc-enable.sh`、`wd-net-baseline.dev.sh`、`bench-install.sh`、`bench-run.sh`、`deploy-zh-ime.sh`、`waydroid-haptics-setup.sh`、`waydroid-proxy-setup.sh`、`win-x86-rootfs.sh`、`win-x86-run.sh`（其中 bench-run 为措辞改写，其余为插入 STALE/RETIRED 头注）。
**连带（门禁生成器）**：`python3 scripts/gen-scripts-index.py` 重生成 `scripts/README.md`（387 入口）。
**回滚 4 处（我自己改动引发 FAIL，按约束回滚，建议保留在本报告 S7）**：`bt-up.sh`、`greetd-initial-session.sh`、`setup-session-greetd.sh`、`start-desktop.sh` 的头注——因这 4 件在 `packaging/elden-userland/files/**` 有逐字快照 + MANIFEST sha 锁（镜像一致性门 §32 FAIL；把 files/ 同步刷新又触发 manifest sha 失配）。**正确解法**（留父代理裁定）：或按 2026-11-27 A 方向先例刷 files/ 并重签 MANIFEST.tsv 对应行，或直接把 4 件标退休后从部署面摘除。

**门禁数字**：
- `bash scripts/check-doc-assets.sh` → `checked=842 missing=0 skipped=7 files=56`，**PASS**（改前改后一致）。
- `bash scripts/check-doctor.sh` → 改前基线 `FAIL=0 WARN=5`；改后（含回滚后）`FAIL=1 WARN=5`。唯一 FAIL = `archive/20261219-reports-old/g3-claim-audit-20261129.md` 孤儿报告——**非本 lane 产物**（并行 lane 新落盘文件，审计期间其孤儿计数从 2 → 1 在实时变化）；本 lane 未新增任何报告之外的文件。若父代理要求零 FAIL 基线，回滚验证：`git checkout -- scripts/` 后复跑即回 FAIL=0（孤儿条与 scripts 无关，不受影响）。

## 五、给父代理的建议栏（禁改文件，未动）

1. `RESOURCES/README.md:497`：`win-x86-run.sh` 行补「（设备侧 `/root/glibc-rootfs` 2026-10-28 已不存在，复跑先重建）」。
2. `PITFALLS/README.md` #525：命令名换 `qbootctl`（设备侧只读）+ 主机 `python3 scripts/slot-attr.py`（11-19 轮遗留）。
3. `scripts/bisect/README.md:50`：`off` 工况补半句「wlr-randr --off 在本机为空操作（2026-10-07 实测），熄屏判据走 org.gnome.ScreenSaver.SetActive」。
4. `.pi/memory/notes-display.md:12` 等现行口径句补「（Alpine 期）」限定。
5. `AGENTS.md:44` busybox `pgrep -x` 前提句（11-19 轮 B 类遗留，未落）：补「现根为 procps-ng pgrep」。
6. 镜像面裁定：`bt-up.sh` / `greetd-initial-session.sh` / `setup-session-greetd.sh` / `start-desktop.sh` 四件 Alpine 期退休件的 files/ 副本与 MANIFEST sha 去留（§四）。

■ 结束（lane C：文档/脚本在机命令审计 + 安全修正，2026-11-29）
