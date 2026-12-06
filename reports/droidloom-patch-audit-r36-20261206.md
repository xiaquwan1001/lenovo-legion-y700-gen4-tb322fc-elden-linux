# droidloom 下游补丁对账（vs 上游 release 61）— 2026-12-06 第三十六轮

**性质**：**只判只记账，零外发、不碰设备**（全部读数取自本机文件 / `git` / GitHub 只读 API）。
上游真值 = `git remote -v` 的 `origin https://github.com/denialwm/droidloom.git`（`fork` = `oodzchen/droidloom`，见 §3）；
本机源码树 `~/src/droidloom`（`git fetch --tags origin` 后 `origin/main` = `708779d`「Package release 63」）。
台账 = `TASKS/next/T110.md`。判词只有三种：`retire` / `keep` / `unknown`。

## §0 结论数字

**retire 15 / keep 7 / unknown 0**（22 行 = `patches-userland` 6 行 + `patches/local` 11 行 + 仓库/构建侧 5 行）。
retire 里**只有 6 件是「上游已含等价改动」**（`droidloom-58/0001` + `local-20261127/001–004` 中的 4 件 + `local-20261130/0001`）；
其余 9 件是**一次性实验已判阴性、设备已回滚**（不是上游收编，别把两种 retire 混记）。
keep 的 2 枚源码补丁（text-input `held` / 键路由 `key_target`）**在 63 上仍不存在**，且键路由已被上游明确拒收。

## §1 逐件判词（证据一律可复跑的命令）

上游已含判据统一用祖先判定：`git -C ~/src/droidloom merge-base --is-ancestor <sha> v0.1.0-61`（5 枚全 YES）。

| # | 下游件 | 判 | 证据（命令 → 读数） |
|---|---|---|---|
| 1 | `patches-userland/droidloom-appsealing-identity-20261205` | retire | 一次性实验（`ro.build.version.incremental=2026120500`），`.hkr` 仍 `Root_Detection=1`/`ErrCode=20059` ⇒ 阴性且**残留已被 R28 巡回滚**（`reports/limbus-singlekey-r28-20261206.md` §129-131） |
| 2 | `…-single-key-product-name-20261205` | retire | 阴性（`reports/limbus-single-key-20261205.md`）；已回滚，在役件 `0f175d5c…` |
| 3 | `…-single-key-fingerprint-brand-20261205` | retire | 阴性（`reports/limbus-keys3-20261205.md` §3） |
| 4 | `…-single-key-product-device-20261205` | retire | 阴性（同上 §5） |
| 5 | `…-single-key-build-flavor-20261205` | retire | 阴性（同上 §4） |
| 6 | `…-single-key-bootimage-20261206` | retire | 键真生效但 `.hkr` 仍 `Root_Detection=1`/`20059` ⇒ **NEGATIVE**（`reports/limbus-singlekey-bootimage-r30-20261206.md` §1–2） |
| 7 | `patches/local/droidloom-58/0001` lease host resolvers | **retire** | 上游 **`8fea479`**（在 61 内）：`graphics…` 无；实件 `runtime/droidloom-supervisor/src/dhcp_responder.rs:55 const RESOLV_CONF` = `["/run/systemd/resolve/resolv.conf","/etc/resolv.conf"]`（61 源码树现查）。61 升级脚本头亦已写「resolvers 一条已退役 = 上游 8fea479」 |
| 8 | `patches/local/droidloom-58/0002` text-input `held` | **keep** | `v0.1.0-61` 与 `v0.1.0-63` 的 `text_input.rs` 均仍是 `&& Some(editor.task) == focused_task`、无 `held`（`git grep -n held v0.1.0-63 -- …/text_input.rs` = 0）；在役件 `TextInput::update` 尺寸 **0x3c0**（上游 0x37c）⇒ 补丁在机 |
| 9 | `patches/local/droidloom-58/0003` `key_target` | **keep** | `git grep -n key_target v0.1.0-63 -- …/main.rs` = **0**；在役件 `press_key` **0x304**（58 期补丁后 0x300、上游 0x2ec），`repeat/release_key` 0x1f8/0x1f4 ⇒ 在机 |
| 10 | `local-20261127/001` wifi provisioning | retire | 上游 **`55ceff2`**（`Fixes #48`，在 61 内）；我方那版**从未上机**（需 AOSP/Soong） |
| 11 | `local-20261127/002` 去 `--forward-signals` | retire | 上游 **`d6a695d`**（在 61 内）；实件差异 = 上游 `development.rs:464 --kill-child=KILL` + `SIGKILL`，我方走 `sys.powerctl shutdown`（会 sync）。语义差只作 `#58` 回复的一条建议 |
| 12 | `local-20261127/003` host resolvers（`--fuzz=2` 那贴） | retire | 与 #7 同一件事，被** `8fea479`** 以另一文件形态收编 |
| 13 | `local-20261127/004` runuser `/usr/sbin` | retire | 上游 **`e22c6ff`**（在 61 内，`credited EvilBorsch`） |
| 14 | `local-20261128/{0001,0002,0002b}` text-input（51/52 期形态） | retire | 逻辑内容已被 **#8** 的 rebase 形态取代（同一 `held`/`is_none_or` 两处）；这两目录只是 51/52 期的行号上下文，**不是独立资产** |
| 15 | `local-20261128/0004` 键路由 | retire | 同上，被 **#9** 取代 |
| 16 | `local-20261130/0001` composer 跟随最新 configure | retire | 上游 **`63d0443`**（在 61 内）：`git grep -c set_android_display_extent v0.1.0-61 -- …/denial.rs` = **6** |
| 17 | `local-r1-mounts-20261130`（O1/O2/O3） | retire | 一次性实验阴性（`Kill Process` 仍 3、`20059`），设备已回滚（其 README §判据） |
| 18 | `scripts/droidloom-61-upgrade.sh`「我方件」段 | keep | `HOST_BINS="droidloomd droidloom-wayland droidloom-supervisor"`（:94）+ `out/droidloom-61/runtime-bins/SHA256SUMS` 三件 ⇒ 部署夹具，不进上游。**两处注释漂移**（:37-39 仍写「3 条 local 提交」，61 分支实为 2 条；:409 已写对） |
| 19 | `scripts/droidloom-supervisor-repro.sh` | keep（需清理） | `:130-134` 仍以 `git apply --check -R patches/local/droidloom-r1-mounts-20261130/…` 判定树态 ⇒ **对已 retire 的 #17 存在性硬依赖**，脚本永远走 `warn` 分支 |
| 20 | `scripts/build-droidloom-userland-crates.sh`、`sysroot-add-droidloom-deps.sh`、`droidloom-{54,55,57,58,59}-upgrade.sh`、`droidloom-58-vendor-only.sh` | keep | 本机交叉编译/历史代次部署夹具；55–59 保留作回滚路径（55 = 现回滚目标） |
| 21 | `packaging/debian/droidloom-{base,image,runtime}.*` + `packaging/elden-userland/files/etc/xdg/autostart/droidloom-cell.desktop` | **keep（上游候选）** | 上游 `ls packaging/` = `arch fedora nixos …`，**无 `debian/`**；上游 issue **#106「[Feature] ARM64 builds for Debian」open（2026-12-06）** 正要点这个 |
| 22 | `~/src/droidloom` 本地 `main` = `3908d66`（`AGENTS.md` 中文本机提示 + 授权三条） | keep | `git log --oneline origin/main..main` = **1 条未推送提交**，纯本机特例（`/mnt/puck` 不存在、`build-slot`），**明确不可上游**；风险 = 该仓 `main` 与上游分叉，误 push/误 merge 会带上去 |

## §2 上游查重读数（`gh api`，2026-12-06，state=all）

- **键路由（#9）**：命中 **`#74`（closed 2026-12-04T12:38:29Z）**，维护者原话 *"We're not taking the patch. It only acts when no window has keyboard focus… it would change nothing."* ⇒ **不是「未提」，是「已拒」**；重开条件 = 在 ≥57 上复现「键落到上一个焦点窗口」。
- **text-input（#8）**：`#65` 已于 2026-11-28 以 **`b30e8d8`（52）** 收口（`#65` 评论逐字："The fix is denialwm/droidloom@b30e8d8"），但**该提交不触及 `text_input.rs`**（`git show --stat b30e8d8 -- …/text_input.rs` 为空）⇒ `held`/`is_none_or` 这一形态**无任何 issue/PR 在跟踪**；标题含 `text input` = **0**，`key routing` = **0**，`keyboard` = 8 条（含 #74/#75/#69/#65，均 closed），`OSK` = 4 条（同上）。
- **Debian 打包（#21）**：标题/正文含 `debian` = 8 条，唯一 open = **`#106`**（2026-12-06）、并 `#18`/`#25`/`#71` 皆 closed（arch/fedora/alpine 通道）⇒ **已有 issue，动作是回帖附件，不是新开**。
- 查重手段说明：`gh` 可用（2.106.0），无 429；issue 列表 `state=all&per_page=100` 已全量落盘到 `/tmp`（未保留，读数在 §1/§2 行内）。

## §3 未对账面（如实）

`fork` remote `https://github.com/oodzchen/droidloom.git` 的 `fork/main` = `df72bc9`「Package release 42」（2026-11-17），**落后 21 个代次**；
`git diff --stat origin/main fork/main` = 262 文件（全是上游后续提交）。⇒ **fork 上没有任何我方待对账分支**（我方 local 提交只在本地 `elden-rebase-58/59/61/62`）。

## §4 keep 的上游候选（只判形态，本轮不投）

| 件 | 上游可接受形态？ | 最小 diff 路径 | 开 issue 还是 MR |
|---|---|---|---|
| #21 Debian 打包 | **是**（无产品特例；`packaging/elden-userland/files/etc/xdg/autostart/droidloom-cell.desktop` 属本机件要摘出去） | `packaging/debian/` + `debian/rules` 只留上游通用项 | **回帖到 `#106`**（已有 open issue，附件 + 构建命令） |
| #8 text-input `held` | 边界（`held` 是行为改动，需 61/63 上的复现录屏） | `graphics/droidloom-wayland/src/text_input.rs`（+67/−2） | 先 **issue**（`#65` 已 closed 且判「52 已修」，直接 MR 会被当成重开旧账） |
| #9 键路由 | **否**（#74 已拒） | — | 不开新单；只有在 ≥61 上拿到「键落到旧窗口」的 `WAYLAND_DEBUG` 才**回 `#74`** |
| #18/#19/#20/#22 | 否（部署夹具 / 本机特例） | — | 不投 |

## §5 纪律

零外发（未发帖、未 push、未发信）；未碰设备（无 `ssh`/`adb`）；未改 `cell.json`；未 commit；所有外部命令套 `timeout -k`（`git fetch --tags` 为只读）。
下一步若要动手：**先 `#106` 回帖（备件已在 `packaging/debian/`）**，text-input 那枚**先取证再开 issue**（`#65` 已 closed）。
