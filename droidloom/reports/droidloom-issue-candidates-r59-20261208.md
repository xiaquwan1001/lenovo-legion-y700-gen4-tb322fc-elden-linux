# droidloom issue 候选（第五十九轮 lane C，2026-12-08，只读、零外发）

> **性质**：只读调研。上游读数 = `gh issue list --state all -L 200` + `gh api search/issues` + `gh api releases`（全部 GET，`timeout -k` 包裹）；
> 本仓读数 = `reports/`、`PITFALLS/sessions/`、`build/droidloom-61-src`（61 源码快照）、已下载发布包。
> **本 lane 未投递任何 issue、未评论、未 push、未 commit。** 设备由 lane B 独占，本 lane 零设备访问（引用仓内已有设备读数）。
> 授权背景：用户 2026-12-08 允许对 droidloom 提 issue（无频率限制）；本 lane 只出候选与草稿，投递由 L0 决定。

## Summary

手上 droidloom 侧未上报/未闭合现象共 **16 条**（见 §3 表），逐条与上游 **108 条 issue（open 29 / closed 79，标题全量）** 比对后，**只有 2 条**同时满足「上游无对应条目」+「我们有可复跑判据」+「不属我方部署自伤」：
**①`droidloom.service` 一次 cell 启动失败就进 `start-limit-hit`、`droidloomctl start` 无法自愈**（草稿 `out/droidloom-issues-r59/issue-1-start-limit-hit.md`）；
**②aarch64 `droidloom-base` 停在 `0.1.0-49`，x86_64 已到 `0.1.0-62`**（草稿 `out/droidloom-issues-r59/issue-2-aarch64-base.md`）。
另有 4 条**已在既有 issue 里**（#67/#48/#91/#106，含我方已投条目）⇒ 不重投；其余 10 条判「不投」并逐条写了理由，其中 **3 条推翻了我方旧台账的口径**（`#852`/`#856` 的「上游不合并 cell.json」、`#854` 的「journal 无 `Android is ready`」、「升级回滚」），见 §5。

## 2. 可以投的两条（草稿已成文）

### 候选 1 — P4：一次 cell 启动失败把 `droidloom.service` 钉死在 `start-limit-hit`

- **现象**：cell 启动失败一次后，`droidloomctl start` 永远被 systemd 拒（`Start request repeated too quickly`），只能手 `systemctl --user reset-failed droidloom.service`；`droidloom.service` 是 user unit，`systemctl --failed` 看不见它，于是「有没有 Android」这道健康检查全绿。
- **判据 / 最小复现**：unit 无 `StartLimit*` 覆盖 + `Restart=on-failure`/`RestartSec=1`（`packaging/systemd/user/droidloom.service:21-23`）；复现 = 往 `cell.json` 的 `android_file_overrides` 加一条源件不存在的覆盖项 → `droidloomctl start` ×2 → `systemctl --user status` 读到 `start-limit-hit`。
- **证据**：`PITFALLS/sessions/858-…md` 的 journal 四行原文（含 `stat Android file override … os error 2`）；`droidloomctl.rs:756`、`development.rs:240`。
- **去重**：`StartLimit` 0 命中；`start-limit` 5 命中、`reset-failed` 3 命中，逐条读过均不同因 ⇒ 无已存在条目。
- **投 + 草稿**：`out/droidloom-issues-r59/issue-1-start-limit-hit.md`（标题 63 字符）。

### 候选 2 — P15：aarch64 `droidloom-base` 停在 `0.1.0-49`，x86_64 已 `0.1.0-62`

- **现象**：滚动 `packages` 发布里 aarch64 base 只有 `0.1.0-49`（`updated_at` 2026-11-20T14:34:27Z），x86_64 有 `0.1.0-49` 与 `0.1.0-62`（pkg/rpm/deb 三形态）；aarch64 image 仍 `depend = droidloom-base=0.1.0-49`，所以 pacman 不报错、用户也不知道自己在跑 13 个代次前的 base。
- **判据 / 最小复现**：§7 的两条 `gh api` + `tar --zstd -xOf <image> .PKGINFO | grep depend`。
- **证据**：本报告 §7 原始输出；`~/下载/droidloom-image-0.1.0-59-aarch64.pkg.tar.zst`；`archive/2026-12-21-old-reports/droidloom-61-device-20261205.md` §2（61 image 同依赖）。
- **去重**：`aarch64` 17 / `arm64` 16 / `base-49` 16 命中，标题逐条读过，无一条讲 arch base 发布；`#106` 是 Debian 打包路线（我方已评论给方案），面不同 ⇒ 不判重复，但草稿正文给出「并入 #106 即关本条」的出口。
- **投 + 草稿**：`out/droidloom-issues-r59/issue-2-aarch64-base.md`（标题 66 字符）。

## 3. 候选表（16 条，判据全部可机器复跑）

| # | 候选 | 现象一句话 | 我方判据（可复跑） | 证据落点 | 上游既有 issue 比对 | 判 |
|---|---|---|---|---|---|---|
| **P1** | 57–61 在 base-49 上 Android 不完备 | runtime+image `0.1.0-57/58/59/61` 装好后 `Android boot phase` 永不完结，55 同 base 正常 | `head3` 轮询原文 = `waiting for Android's property service to respond` | `out/droidloom-61-r22/device/ready-probe-61.log:4,6,16`；`archive/2026-12-21-old-reports/droidloom-61-device-20261205.md` §3/§4 | **已有 → #67**（open，我方 2026-12-04 已评论，维护者 12-04 回帖要 61 的 `droidloomctl logs`） | **不新开**；动作 = 回 #67 补 61 取证（见 §6） |
| **P4** | 失败一次就 `start-limit-hit` | cell 一次启动失败后 `droidloomctl start` 永远被 systemd 拒（"Start request repeated too quickly"），只能手 `reset-failed`；且 `systemctl --failed` 看不见 user unit | unit 无 `StartLimit*`、`Restart=on-failure`+`RestartSec=1`；journal 四行原文 | `PITFALLS/sessions/858-升级回滚不恢复cell-json-cell起不来.md`（journal 摘录）；`build/droidloom-61-src/packaging/systemd/user/droidloom.service:21-23`；`.../src/bin/droidloomctl.rs:756` | **无**（全量标题 + `start-limit`/`reset-failed`/`StartLimit` 检索均无同因条目；`#56`/`#81` 是别的起停问题） | **投 → 草稿 1** |
| **P15** | aarch64 base 代次停滞 | `packages` 发布里 aarch64 base 只有 `0.1.0-49`（2026-11-20），x86_64 有 `0.1.0-62`；image 61/59 的 `.PKGINFO` 仍 `depend = droidloom-base=0.1.0-49` | `gh api .../releases/tags/packages --jq '.assets[]|select(.name|test("base"))'`；`tar --zstd -xOf <image zst> .PKGINFO \| grep depend` | 本报告 §7 原始输出；`~/下载/droidloom-image-0.1.0-59-aarch64.pkg.tar.zst`；`archive/2026-12-21-old-reports/droidloom-61-device-20261205.md` §2（61 image `depend=droidloom-base=0.1.0-49`） | **无**（`aarch64`/`arm64`/`base-49` 命中 17/16/16 条全部读过标题，无一条讲 arch base 发布；`#106` 是 Debian 打包路线，我方已在那条里给方案） | **投 → 草稿 2**（正文声明「若你愿并入 #106 就关本条」） |
| **P2** | `cell.json` 覆盖项升级不合并 | 手抄升级后新版 recipe 的 `android_file_overrides`（`bin/installd`、`lib64/libgui.so`）没进 `cell.json` ⇒ cell 加载期 `CANNOT LINK … writeLaneGrant`、surfaceflinger 每 5 s 崩 | `scripts/droidloom-cell-override.sh --diff-recipe <recipe>` = 1；`cell.json` 条目数 51 vs recipe 53 | `PITFALLS/sessions/852-…md`；`archive/2026-12-21-old-reports/droidloom-b2a-recipe-override-r33-20261206.md` | 无同因 issue | **不投（推翻旧口径）**：上游 **有**合并机制 —— Arch hook `packaging/arch/60-droidloom-upgrade.hook:11` 调 `before-upgrade`、`90-droidloom-installed.hook:13` 调 `after-install`，而 `droidloom-package-support/src/main.rs:568-572` 的 `after_install()` 直接 `setup(..., true)` 按**当前包**的 `cell-template.json` 重建 `cell.json`（单测 `setup_uses_target_user_and_retains_personal_state_during_upgrade` 断言「旧 overrides 清空后升级回来非空」）。**缺陷在我方手抄升级路径，不在上游。** |
| **P3** | 回滚不恢复 `cell.json` | 回滚只换二进制 ⇒ cell `start-limit-hit`、整机没有 Android | `PITFALLS/sessions/858-…` 的 journal 三行 | 同上 | 无同因 issue | **不投**：根因是我方升级脚本语义，上游 `droidloomctl update`（`tools/droidloom-update/src/install.rs:344` 把 `cell.json` 当 ALIAS 单独 durable_write、失败走 `restore()`）与 pacman hook 都覆盖了这条 |
| **P5** | `droidloomctl status` 假绿 | 没有 Android 时 status 仍打 "Android is ready"；重启后 1 s 就绿而 `sys.boot_completed` 还要几十秒 | 需设备：`droidloomctl status` 与 `adb getprop sys.boot_completed` 同刻对照 | `PITFALLS/sessions/854-…md` §3；`PITFALLS/sessions/858-…md` 末段 | 无同因条目；`#58` 的 "Ready means ready"（= 61 的 `8fea479`）是「就绪口径」修法，**不覆盖「cell 根本没起来时说 ready」** | **暂不投（待复现）**：源码层面 `control.rs:878-893` 只在 `self.active=Some` 且 `android_boot_phase()==None` 时打 "Android is ready"，我们**没有**一条原始读数证明当时 `active` 从哪里来（可能是上一代 init 残留，见 #854 §2）。零复现就投 = 违反「不带推断当证据」。推翻条件 = 一次窗口里同时抓到 `systemctl --user is-active droidloom.service`≠active 与 `droidloomctl status` 含 "Android is ready" |
| **P6** | 用户单元 journal 无 `Android is ready` | 全量重启后 `journalctl --user -b -u droidloom.service \| grep -c 'Android is ready'` = 0，我方升级脚本等这行会白等 ≤300 s | 同上 grep | `PITFALLS/sessions/854-…md` §4 | — | **不投（我方判据错）**：该串是 `droidloomctl` 的输出（`droidloomctl.rs:776`），本就不写 unit journal；`docs/INSTALL.md:219` 说的是 `droidloomctl` 等就绪。要改的是我方脚本 |
| **P7** | `ps comm` 15 字符截断 | `android.hardware.graphics.composer3-service.droidloom` 在 `comm` 里成 `android.hardwar` | `ps -eo comm= \| grep -cx <全名>` 恒 0 | `PITFALLS/sessions/854-…md` §1 | — | **不投**：我方判据工具问题（改用 `/proc/<pid>/cmdline`） |
| **P8** | `vold`/`bootctrl`/`reboot_on_failure` 三行 | 每次 cell 启动都有，像整机重启 | 判主机重启只认 `boot_id`/`uptime` | `PITFALLS/sessions/853-…md` | `#98`（open，Cuttlefish RPMB mock / PersistentDataBlock 挡真机首启）= 同族 | **不投**：这是我方误读（已推翻 #851 缺口 3）；若要提只能并进 #98，而那条不是我们开的、也不是我们的失效面 |
| **P9** | bin/lib64 混代 5 个 undefined symbol | 55 的 composer3 bin + 61 的 lib64 ⇒ HAL 起不来、进程表里没有 | `bash scripts/droidloom-symbol-matrix.sh --tree A --tree B`（四格 0/5/13/0） | `archive/2026-12-21-old-reports/droidloom-b1-composer3-hal-symbol-break-20261206.md` §1.2/§2 | 无同因 issue | **不投**：上游 `packaging/arch/PKGBUILD.in:21` `depends=("droidloom-image=$pkgver-$pkgrel")` 精确 pin 同代；混代是我们只 `cp` 文件的产物 |
| **P10** | cell 无默认路由/出网不持久 | cell 只有 `10.177.0.0/30`、`ping` 100% 丢包；重启后自建 nft/unit 才恢复 | `ip -br addr \| grep dlh`；`nft list ruleset` | `archive/20261219-reports-old/droidloom-cell-net-persist-20261203.md`、`PITFALLS #603` | **已有 → #48**（closed，修 `8fea479`「lease 带宿主 resolver」，落 61）、**#91**（closed 12-05「连上虚拟 Wi-Fi 但无互联网」） | **不投**：同因已被上游收口；我方 workaround 在 61/63 上是否仍需 = 一次设备复测（当前设备已 release=61，见 `archive/2026-12-21-old-reports/droidloom-61-reboot-20261206.md`） |
| **P11** | `/` 组写导致启动前契约失败 | 祖先目录必须 `root:root` 且不可组写，`/`=0775 时直接拒绝 | `stat -c '%a %U:%G' / /var` | `PITFALLS #608`；`archive/20261219-reports-old/droidloom-55-upgrade-20261203.md:28` | 无 | **不投**：是文档化契约，且我方 `/`=0775 是自建镜像带进来的（改 `chmod 755 /` 即解） |
| **P12** | 图形 IME 不投影到宿主 / OSK 退格 / 键路由 / 旋转拉伸 | 四条老缺陷 | — | `archive/20261219-reports-old/droidloom-osk-backspace-20261129.md`、`reports/droidloom-rotation-*` | **已有 → #69 / #75 / #74 / #79**（全部 closed，57/61 修） | **不投**（已报且已修） |
| **P13** | `--forward-signals` 需 util-linux ≥2.42 | Debian 13（2.41.5）上 `unshare: unrecognized option` | `unshare --forward-signals true` | `archive/20261219-reports-old/droidloom-issue48-20261203.md`（#58 评论已投） | **已有 → #58**（closed，`d6a695d` 58 修） | **不投** |
| **P14** | 覆盖项源件缺失只有一行 `stat …` | cell 整死但只有调用方一行 stderr | `PITFALLS/sessions/858-…` 首行 | 同 P4 | 无独立条目 | **并入草稿 1**（作为触发路径与「信息面」诉求，不单开） |
| **P16** | 61 首跑 abrupt 复位 + 停 cell 后色带 | 无 panic、重跑自愈 | `boot_id`/`randor`/6 组判别 0 复位 | `PITFALLS/sessions/859-…md` | — | **不投**：硬件/内核面，非 droidloom 缺陷面（G1 侧） |

（P 编号为我方内部索引，非上游编号；跳号 = 已并入相邻条目。）

## 4. 去重证据（检索关键词 + 命中结果）

**4.1 全量基线**（权威口径，标题级逐条读）

```sh
timeout -k 10 90 gh issue list --repo denialwm/droidloom --state all -L 200 \
  --json number,title,state,createdAt,updatedAt,author
# ⇒ 108 条；open 29 / closed 79（编号最大 #110；**#3 与 #99 在本仓不是 issue**：`/issues/3` 重定向到旧仓 `denialwm/teto` 的 #1，`/issues/99` 同理；
#  且 `/issues?state=all&per_page=100` 两页合并后恰为 108 个编号：1–98 + 100–110）
```

其中**我方（`xiaquwan1001`）**：author 5 条 = `#65 #69 #74 #75 #79`（全 closed）；commenter 6 条 = `#48 #58 #67 #74 #79 #106`。
⇒ 判「已报」按这两组判定，不按「标题像」。

**4.2 关键词检索**（`gh api search/issues?q=repo:denialwm/droidloom+<kw>`，各 `total_count` + 前 10 命中已读）

| 关键词 | total | 命中里是否有同因条目 |
|---|---|---|
| `cell.json` | 12（正文全文命中） | 无。全是别的主题的正文顺带出现（#73/#100/#67/#12/#40/#26/#13/#98/#48/#19/#57/#1） |
| `cell-spec` | 4 | 无（#25/#77/#40/#57） |
| `android_file_overrides` | 5 | 无（#73/#102/#98/#13/#19） |
| `override` | 12 | 无（#67/#101/#12/#98/#59/#77/#57/#21/#13/#19/#70/#48） |
| `status` | 12 | 无（#102/#56/#67/#47/#107/#100/#12/#64/#83/#108/#76/#50） |
| `upgrade` | 3 | 无（#106/#48/#65） |
| `packaging` | 7 | 无（#106/#25/#58/#98/#15/#17/#13） |
| `rollback` | 1 | #67（正文提及，非条目主题） |
| `ready` | 12 | 无（#67/#97/#100/#58/#35/#98/#88/#81/#56/#25/#65/#7） |
| `aarch64` | 17 | 无一条讲「arch aarch64 base 发布」；`#106`=Debian 打包、`#12/#64/#105/#73`=应用兼容、`#54/#98/#25` 无关 |
| `arm64` | 16 | 同上 + `#58`（Ubuntu arm64 兼容报告，closed） |
| `base-49` / `0.1.0-49` | 16 / 24 | `#67` 是唯一「base-49 上起不来」的条目 ⇒ P1 归它 |
| `start-limit` | 5 | 无同因（#109/#56/#17/#10/#55） |
| `reset-failed` | 3 | 无同因（#98/#95/#17） |
| `StartLimit` | **0** | — |
| `systemctl --failed` | 5 | 无同因（#56/#108/#98/#67/#81） |

> 口径说明：GitHub 的 `search/issues` 是**正文全文 OR 语义**，`total_count` 高不代表同因；因此**标题级全量阅读**是判定依据，检索只用于「证明我查过、且没有漏在正文深处的同因条目」。`StartLimit` 0 命中是 P4 无重复的最强单点证据。

**4.3 我方已投条目与状态（现查，供不重投）**

| issue | 标题要点 | state | 与我方候选的关系 |
|---|---|---|---|
| #48 | 虚拟 Wi-Fi 永久禁用跨重启 | closed（`8fea479`，61） | P10 已覆盖 |
| #58 | Ubuntu arm64 兼容清单 | closed（`8fea479` 等，61） | P13 已覆盖；"Ready means ready" 只覆盖就绪口径，不覆盖 P5 |
| #65 | 占位 IME `showSoftInput` 失败 | closed（我方） | 已收 |
| #67 | barbet base-49 健康 HAL 挂起 | **open** | **P1 归它**；我方 12-04 评论后维护者要 61 日志，**我方尚未回** |
| #69 | 图形 IME 不投影宿主 | closed（我方） | 已收 |
| #74 / #75 | 键路由 / 原始 evdev 注入 | closed（我方） | 已收（57 修） |
| #79 | 旋转拉伸 | closed（我方，57/61 修） | 已收 |
| #91 | 连上虚拟 Wi-Fi 但无互联网 | closed 12-05 | P10 同族 |
| #106 | `[Feature] ARM64 builds for Debian` | open，1 评论（= 我方 12-06） | P15 相关但不同面（#106 = deb 打包路线；P15 = Arch `packages` 缺 aarch64 base） |

## 5. 矛盾与需要回写的旧口径（3 条，均已用源码证伪/校正）

1. **`PITFALLS #852` / `#856` 说「上游升级不合并 `cell.json` 覆盖项、`cell-spec` 不在发布包里」——上游侧不成立。**
   - `packaging/arch/60-droidloom-upgrade.hook:11` = `Exec = /usr/lib/droidloom/droidloom-package-helper before-upgrade`；`90-droidloom-installed.hook:13` = `after-install`。
   - `runtime/droidloom-package-support/src/main.rs:568-572`：`after_install()` → `setup(owner(&spec)?, None, None, None, true)`；单测 `setup_uses_target_user_and_retains_personal_state_during_upgrade`（同文件 :622-644）明确断言「把旧 `android_file_overrides` 清空后，升级回来非空」。
   - recipe 也确实随包发布：`droidloom-runtime-0.1.0-{57,58,59}` 的包里都有 `usr/share/droidloom/cell-template.json`，条目数 **57:52 / 58:53 / 59:53**（§7 命令）；54 的解包树 `build/droidloom-54-pkgs/runtime/usr/share/droidloom/cell-template.json` = **51**。#856 的 `tar -tf | grep -cE 'cell-spec|packaging'` = 0 只是**路径名不同**（真名 `cell-template.json`），不能作为「recipe 不在包里」的证据。
   - ⇒ 该缺口属**我方 `droidloom-*-upgrade.sh` 手抄路径**；上游 Arch 路径是自洽的。建议 L0 回写 `PITFALLS #852/#856` 的「上游」归属（保留本机规避记录）。
2. **`#854` §4「用户单元 journal 里没有 `Android is ready`，所以升级脚本主信号恒假」——判据错，不是上游缺陷。** 该串只由 `droidloomctl` 打印（`droidloomctl.rs:776`），unit journal 里本来就不会有；`docs/INSTALL.md:219` 的表述与此一致。
3. **`#851` 缺口 3（vold ⇒ 整机重启）已被 `#853` 推翻**，本报告按新口径处理（P8 不投）；无新证据，不重提。

## 6. 本轮最值得做的**非新开**动作（给 L0，不是本 lane 的活）

**回 `#67`（open）补 61 的取证**：维护者 2026-12-04 明确要 `droidloomctl logs -n 2000` / `crashes` / 三份 journal / `dmesg`，而我们在 2026-12-05 的 61 窗口里已经拿到「`droidloomctl logs` 可用但 Android 仍不完备」的独立读数：

- `out/droidloom-61-r22/device/ready-probe-61.log:4` = `Android boot phase: waiting for Android's property service to respond`
- 同文件 `:6` = `… waiting for Android to complete boot (Android runtime: restarting; boot animation: not reported)`
- 窗口脚本确实执行过 `droidloomctl logs -n 50`（`out/droidloom-61-r22/device-window.sh:64`、`device-window2.sh:62`）

⇒ 价值高于任何新 issue：这是「同一 base-49 上 55 行、61 不行」在**第二个 SoC（SM8750P）**上的复现，且能回答维护者「status 行不说明 Android 停在哪」的诉求。投放与否仍按外发口径由 L0 决定。

## 7. 草稿与原始读数

- 草稿 1（P4）：`out/droidloom-issues-r59/issue-1-start-limit-hit.md` —— 标题 63 字符。
- 草稿 2（P15）：`out/droidloom-issues-r59/issue-2-aarch64-base.md` —— 标题 66 字符。
- 两条草稿共同硬要求已满足：环境（TB322FC/SM8750P、Debian 13、mainline 7.3.6、droidloom 55→61）、复现命令、期望 vs 实际、日志原文、版本号、AI 披露（我方 2026-10-31 授权口径的三件）。

§7 复跑命令（只读，全部带 `timeout -k`）：

```sh
ts=$(mktemp -d)
timeout -k 10 90 gh api repos/denialwm/droidloom/releases --jq '.[] | .tag_name'
timeout -k 10 90 gh api repos/denialwm/droidloom/releases/tags/packages \
  --jq '.assets[] | select(.name|test("base")) | "\(.name)  \(.updated_at)"'
timeout -k 10 60 tar --zstd -xOf ~/下载/droidloom-image-0.1.0-59-aarch64.pkg.tar.zst .PKGINFO | grep -E '^(pkgver|depend)'
for v in 57 58 59; do                                                    # recipe 条目数随代次前进
  f=$(ls /tmp/scp57/droidloom-runtime-0.1.0-57-aarch64.pkg.tar.zst /tmp/dl5758/droidloom-runtime-0.1.0-58-aarch64.pkg.tar.zst \
        /tmp/droidloom-59/droidloom-runtime-0.1.0-59-aarch64.pkg.tar.zst | grep -- "-$v-")
  timeout -k 10 60 tar --zstd -xOf "$f" usr/share/droidloom/cell-template.json \
    | python3 -c 'import json,sys;print(len(json.load(sys.stdin)["android_file_overrides"]))'
done
sed -n '21,23p' build/droidloom-61-src/packaging/systemd/user/droidloom.service   # Restart/RestartSec/TimeoutStartSec
grep -n 'after-install\|before-upgrade' build/droidloom-61-src/packaging/arch/*.hook
```

## 8. 纪律自检

- **本 lane 未投递任何 issue**，未评论任何 issue/PR，未 `gh issue create`、未 push、未 `git commit`；全部 `gh` 调用为 GET（`issue list` / `api .../issues` / `search/issues` / `releases`）。
- 零设备访问（lane B 独占设备），所有设备读数均引自仓内既有文件并标了路径与行号。
- 未合成任何数字：asset 名/时间、`.PKGINFO` 依赖、recipe 条目数、unit 行号、journal 四行均在本报告给出去处。
- gate：`bash '.pi/plans/2026-12-08-第五十九轮/gate.sh' --lane c` ⇒ 见交付回复末行（rc=0）。

## 9. 残余不确定

1. P5（`droidloomctl status` 假绿）根因未定，需一次设备窗口（推翻条件已写）；现在投会带推断。
2. P15 与 #106 的边界靠维护者判定（草稿 2 已主动给「并入即关」的出口）。
3. 草稿 1 的「5 次/10 s 触发」是按 systemd 默认值 + 我方 journal 实况的**机制解释**（解释，非直接证据）；草稿正文已按「观测 + 机制一致」而非「已定量」措辞。
