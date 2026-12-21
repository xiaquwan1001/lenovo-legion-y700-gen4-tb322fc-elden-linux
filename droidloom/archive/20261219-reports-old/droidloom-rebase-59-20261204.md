# droidloom 本地 rebase 到上游最新（59）— 2026-12-04（L2 lane，不上机/不外发）

- **性质**：主机侧（`~/src/droidloom` + 本仓）。**零外发**（gh 只读 API、无 push、无评论/发帖）、**零设备接触**（无 ssh/adb/scp/fastboot）。
- **结论一句话**：上游 latest release = **59**（资产 `droidloom-runtime-0.1.0-59-aarch64`，发布于 2026-12-04T01:30Z，晚于最后提交 `7015879` 01:51+01:00 的上传时间戳 → 59 由 `7015879` 构建）；新分支 **`elden-rebase-59`** = `7015879` + 3 个 `local:` 提交（**零冲突**逐条 cherry-pick）；交叉编出 3 件 aarch64，max GLIBC 2.39 ≤ 设备 2.41。

## §1 上游现状（现查读数）

```console
$ timeout -k 5 60 git -C ~/src/droidloom fetch
   250fe9d..7015879  main -> origin/main
$ git -C ~/src/droidloom log --oneline -1 origin/main
7015879 Droidloom starts with the session after its first start
$ git tag --sort=-creatordate    # 仍只有 packages（单一滚动 release，无版本 git tag）
packages
$ gh api repos/denialwm/droidloom/releases --jq '.[0].assets[]|select(.name|test("runtime-0.1.0-59-aarch64"))|{size,digest,updated_at}'
{"digest":"sha256:2f167b44a58dfd098b02f8731db3b1130c7765e5188bb389d7abfc79be7b003b","size":11887847,"updated_at":"2026-12-04T01:30:17Z"}
```

**59 = 58（`250fe9d`）+ 11 个提交**，无一触及我方 3 条在役补丁的文件（`text_input.rs` / `development_network.rs` / `dhcp_responder.rs` 58→59 零改动；`main.rs` 改了 71 行但 cherry-pick 仍干净）：

| 提交 | 内容 | 对 issue 的意义 |
|---|---|---|
| `0feec5c` | Composer: SurfaceFlinger waits for the first display at startup | **`#79` 相关**（旋转/首帧显示路径又动了一步） |
| `7015879` | Droidloom starts with the session after its first start | **`#58` 六项清单里「start on launch/install」上游已做** |
| `e7702cc` | Sound on PipeWire before 1.6; NVIDIA 驱动太旧则跳过转发 | 设备音效/宿主驱动相关，无 issue 对应 |
| `f343232` `6a63cd7` `19f4941` `ec639fd` `57afd66` `7d71077` `300c0a4` `5fe968b` | 打包/安装器/NixOS/文档/Soong 内存 | 无 issue 对应（分发面） |

**未出现比 59 更高的 release**（资产清单现查，最高 `0.1.0-59`）。

## §2 rebase：`elden-rebase-59`（逐提交判定）

```console
$ git checkout -b elden-rebase-59 7015879
$ git cherry-pick bb87c30 90f3877 493b8f5   # 三个全部干净应用，零冲突
$ git diff --stat 7015879..elden-rebase-59   # 与 58 期逐字同分布
 graphics/droidloom-wayland/src/main.rs                  | 14 +++-
 graphics/droidloom-wayland/src/text_input.rs            | 69 ++++++++++++++++
 runtime/droidloom-supervisor/src/development_network.rs | 89 ++++++++++++---
 runtime/droidloom-supervisor/src/dhcp_responder.rs      | 79 ++++++++++-----
 4 files changed, 212 insertions(+), 39 deletions(-)
```

| local: 提交 | 内容 | 判定 | 判据 |
|---|---|---|---|
| `bb87c30`→`0c844da` | lease the host's resolvers to the cell（DNS 换宿主 resolver + 公共兜底） | **保住**（两文件 58→59 零上游改动；author 在 `#58` 仍列为待办） | `strings droidloomd \| grep -c /run/systemd/resolve/resolv.conf` = 1（实测本轮=1）；单测 `host_resolvers_…`、`a_lease_lists_each_resolver…` 过 |
| `90f3877`→`0766221` | 宿主 text input 在 Android 重启 IME 期间 held（T38/T43b） | **保住**（`text_input.rs` 上游仍零改动） | `cargo test -p droidloom-wayland`：**117 passed + 8 集成**，含 `t38_withholds_disable_while_entered_and_holds_state` |
| `493b8f5`→`ea4e235` | 键路由 `key_target() = focused.or(text_input.entered)` | **保住**（`main.rs` 上游 58→59 有 71 行改动但 3 个回调调用点结构未变，3-way 干净落位；`key_target` 定义在 2816，三调用点 3689/3717/3745） | 同上测试套全绿 |

**退役 5 条（同 58 期，全部「上游已含」，本轮无新增退役）**：T73 旋转（`63d0443`，57）、runuser 双路径（`e22c6ff`，57）、WifiProvisioning 自愈（`55ceff2`，`Fixes #48`）、去 `--forward-signals`（`d6a695d`，58）、r1-mounts 实验阴性不承接。**改写 1 条**：升级判据 8 由 grep 改 sha 对齐（见 58 期报告 §2 #13）。
59 期**新退役 0 条**——58 期判据表逐条复核后无一被 59 的 11 个提交覆盖。

## §3 编件（build-slot take/drop，交叉编）

```console
$ build-slot take y700-elden:droidloom-59 --jobs 12
TAKE id=120451-181681-y700-elden_droidloom-59 -j12     # 收工已 drop
$ cargo build --release --locked --target aarch64-unknown-linux-gnu -j12 \
      -p droidloom-supervisor -p droidloom-wayland
   Finished `release` profile [optimized] target(s) in 19.20s
```

口径同 58 期：`aarch64-linux-gnu-gcc --sysroot=out/sysroot-trixie-arm64` + `PKG_CONFIG_*` 指向该 sysroot（`build/tools/aarch64-cc-sysroot.sh` 包装）。
**本轮踩坑一条**：多变量写进同一个 `export A=… \ B=$A/…` 时 `$A` 在 export 执行前展开为空 ⇒ `PKG_CONFIG_PATH`/`RUSTFLAGS` 全丢 sysroot 前缀 → `wayland-sys` 找不到 `wayland-server.pc`。分多条 `export` 后一次过。建议下轮把该口径固化进 `scripts/build-droidloom-userland-crates.sh` 支持外部 SRC（本轮未改脚本，属超工单范围）。

### 产物 `out/droidloom-59/runtime-bins/`

| 件 | 大小 | sha256 | max GLIBC |
|---|---|---|---|
| `droidloom-supervisor` | 3 161 976 B | `d1e00387a0c5ae081b136c12ff547e8691b89410bfa8d8948c99b48182f41273` | GLIBC_2.39 |
| `droidloomd` | 6 125 840 B | `1bb4d2a3ea74c339097834a8a1fd82a6df9edc2429c87ab8976e29e3edbacbe0` | GLIBC_2.39 |
| `droidloom-wayland` | 9 664 888 B | `e2913e4b005fd5a075dcee7f3709133322ebee8f94cc6656c30f6c390bb0de50` | GLIBC_2.39 |

`SHA256SUMS`（`sha256sum -c` 全 OK）+ `ARCH.txt` 同目录。**GLIBC 上限一行：三件 max GLIBC_2.39 ≤ 设备 Debian 13 glibc 2.41 ✅**。协议代次未查（input protocol 58 期 = 9；`graphics/droidloom-input-protocol` 58→59 零改动 ⇒ 仍 9，不触发 PITFALLS #776）。

### 测试（宿主 x86_64，`cargo test --release`）

| crate | 结果 |
|---|---|
| `droidloom-wayland` | **117 passed / 0 failed / 2 ignored** + 集成 8 passed |
| `droidloom-supervisor` | 149 passed / **2 failed**（`physical_input_hotplug_cannot_create_nodes`、`stop_namespace_owner_terminates_pid1_without_waiting_on_uncaught_sigterm`）——与 58 期纯净上游对照**完全同两条**，均为宿主禁 `unshare --user` 的既有失败，与本轮补丁无关 |

## §4 给 L0 的上机执行单（我不上机；物料准备与判据照 58 期报告 §5.1–5.4 全套，把 58 换 59）

- **物料**：58 期 §5.1 的下载命令把 `0.1.0-58` 换 `0.1.0-59`（runtime digest 现查 = `2f167b44a58dfd098b02f8731db3b1130c7765e5188bb389d7abfc79be7b003b`）；image-59 的 sha 需 L0 下载时按 GitHub API digest 现查（本轮未下 image）。
- **3 件补丁件**：`out/droidloom-59/runtime-bins/`（本报告 §3）。
- **判据集**：58 期 §5.2 八条不变，判据 5 期望 `"release": 59`；附加判据（resolv.conf strings=1、17 applications、grim）照抄。
- **#74/#79 复测协议**（WAYLAND_DEBUG tap/key 两段、#79 三样）照 58 期 §5.3/§5.4 原样，在 59 上做。

**上机执行单（一行）**：
```
cp -a /tmp/droidloom-59/runtime/usr/lib/droidloom/. /usr/lib/droidloom/ && cp -a /tmp/droidloom-59/runtime/usr/share/droidloom/package.json /usr/share/droidloom/package.json && install -m755 /tmp/droidloom-59/{droidloom-supervisor,droidloomd,droidloom-wayland} /usr/bin/ && systemctl restart droidloomd.service && systemctl --user restart droidloom.service   # 回滚：rm -rf /usr/lib/droidloom/runtime && cp -a /root/droidloom-backup-59-<ts>/{runtime,package.json} 到原位 && install -m755 $B/{droidloom-supervisor,droidloomd,droidloom-wayland} /usr/bin/ && 重启两 unit（备份/停起顺序照 58 期 §5.2 第 0/1 步）
```

## §5 三份 issue 回复要点的增量更新（59 带来的差异；本轮不发帖）

- **`#74`（OSK 键丢弃）**：增量 = 复测基线从 58 升到 **59**；59 对 `text_input.rs` 零改动 ⇒ 我方 T38/T43b 补丁与上游仍正交，58 期回复口径原样可用，把「retest on release 57」答成「tested on 59（57 的第三代超集）」。
- **`#79`（旋转拉伸）**：增量 = **`0feec5c`（SurfaceFlinger waits for the first display at startup）**是 59 里唯一一条 composer/display 路改动，回复里要引用它并说明我们已在其上复测；`63d0443` 仍在役（57 起上游已含）。三样证据需求不变。
- **`#58`（六项清单）**：增量 = **「start on launch/install」一项上游已由 `7015879` 实现**（"Droidloom starts with the session after its first start"），对账表里该项从「暂无数据」改为「确认 59 已含，我方验证读数随附」；host resolvers（我方补丁）与 stop 语义（58 的 `d6a695d`）两条口径不变。
- 三份均照项目外发三件套：AI 披露句 + 逐条引用 + 可复现读数；发帖仍等 L0 设备读数。

## §6 未做 / 越界

- 未上机（设备面 L0 独占）、未 push、未发帖/评论、未下 59 image 资产、未改 `patches/upstream/**`、未改 `TASKS/*` 状态行、未跑 `scripts/vk-identity.py`、未改 `scripts/build-droidloom-userland-crates.sh`。
- 时间盒：rebase+编件约 25 min，未超 40 min。
- 本轮新增/改动：`archive/20261219-reports-old/droidloom-rebase-59-20261204.md`、`out/droidloom-59/runtime-bins/*`、`~/src/droidloom` 分支 `elden-rebase-59`（工作区 clean，`main` 未动）。
