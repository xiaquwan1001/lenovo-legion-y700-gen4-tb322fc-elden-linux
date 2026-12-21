> **RETIRED 2026-12-06（T110 #7）**：本目录只有 `0001`（host resolvers）退役，理由 = 上游已含 `8fea479`（在 61 内，判据 = `runtime/droidloom-supervisor/src/dhcp_responder.rs:55 const RESOLV_CONF`）；`0002`（text_input `held`）/`0003`（`key_target`）**仍 keep**。

# droidloom 0.1.0-58 本机补丁集（2026-12-04 rebase）

基线 = 上游 `denialwm/droidloom` `origin/main` HEAD **`250fe9d`「Package release 58」**（2026-12-03T21:23Z
发布 `droidloom-runtime-0.1.0-58-aarch64`）。
本地分支 `~/y700-elden/droidloom/external/src/droidloom` 的 **`elden-rebase-58`** = `250fe9d` + 3 个 `local:` 提交。

```console
$ git -C ~/y700-elden/droidloom/external/src/droidloom log --oneline elden-rebase-58 -4
493b8f5 local: route keys to the task whose surface holds the text input
90f3877 local: keep the host text input enabled while Android restarts its IME
bb87c30 local: lease the host's resolvers to the cell
250fe9d Package release 58
```

## 1 三条在役补丁

| 文件 | 改动 | 承接二进制 | 退役判据（满足其一即撤） |
|---|---|---|---|
| `0001-local-lease-the-host-s-resolvers-to-the-cell.patch` | DHCP lease 的 DNS 从硬编码 `1.1.1.1/8.8.8.8` 改为「宿主 resolver（`/run/systemd/resolve/resolv.conf` → `/etc/resolv.conf`，跳过 loopback stub）在前 + 公共对在后」，`Lease.dns` = `Resolvers`（1..=4） | `droidloom-supervisor`、`droidloomd` | 上游 main 出现 `development_network.rs` 的 `host_resolvers(`（`git grep -c host_resolvers origin/main -- runtime/droidloom-supervisor/src/development_network.rs` > 0），或 `strings /usr/bin/droidloomd \| grep -c /run/systemd/resolve/resolv.conf` 由 1 变 0 而上游 release 说明里写了「host resolvers in the lease」（issue #58 第 3 项） |
| `0002-local-keep-the-host-text-input-enabled-while-Android.patch` | `text_input.rs`：①宿主表面仍 `entered` 时**不发** `zwp_text_input_v3.disable()`（置 `held`）；②`held` 期间 `show_request` 前进就强制 `enable()`；③`desired` 不再要求 `Some(editor.task) == focused_task`，改 `focused_task.is_none_or(\|task\| task == editor.task)` | `droidloom-wayland` | 上游 main 的 `text_input.rs` 出现 `held`（`git grep -n 'held: bool' origin/main -- graphics/droidloom-wayland/src/text_input.rs`）或 `focused_task.is_none_or`，并且 `cargo test -p droidloom-wayland` 里出现对应的上游用例（上游 #65 收口） |
| `0003-local-route-keys-to-the-task-whose-surface-holds-the.patch` | `main.rs`：新增 `App::key_target() = self.focused.or(self.text_input.entered)`，`press_key/repeat_key/release_key` 三处路由改用它 | `droidloom-wayland` | 上游 main 出现 `fn key_target`（`git grep -n 'fn key_target' origin/main -- graphics/droidloom-wayland/src/main.rs`），或上游 issue #74 有明确修法合入 |

三条对 58 **零冲突**（因为 `text_input.rs` / `development_network.rs` / `dhcp_responder.rs` 自 54 起零上游改动；
`main.rs` 的 3 处 hunk 手工重放，见下）。

### 1.1 `main.rs` 一处的 hunk 裁决（唯一需要手放的地方）

`main.rs` 上游 55→58 有 17 个提交、`495+/47-`（帧 lane、present 时间戳、图标名等），三个键盘回调的行号/上下文全变，
但**三处 `if let Some(object) = self.focused` 的结构没变**（`press_key:3652`、`repeat_key:3680`、`release_key:3708`）。
处置 = 不做机械 `git apply`，按语义重放：加 `fn key_target()`（放在 `set_focus` 前），三处调用点逐个替换；
`press_key` 里 `self.activation.input(serial, data.seat(), surface)` 那半段**保持用 `self.focused`**（与 54 期口径一致，
它决定给哪个表面激活令牌，不决定键路由）。判据 = 见 §3 的符号尺寸差。

## 2 已退役（上游已含，不在本条分支里）

| 原补丁 | 上游已含 | 退役理由 |
|---|---|---|
| `droidloom-local-20261130/0001-composer-follow-latest-configure`（T73 旋转拉伸） | **`63d0443`**（release 57，credited 我方 `#79`） | 同一处 `pin_android_display_extent` → 上游改名 `set_android_display_extent` 且 `*extent = Some(...)`；我方 54 期还改了一个单测名字，冲突无收益 |
| `droidloom-local-20261127/004-runuser-sbin-path`（D24 004） | **`e22c6ff`**（release 57，credited `EvilBorsch`） | 与我方补丁**逐字同义**（`runuser()` 双路径 + 两处调用点） |
| `droidloom-local-20261127/002-remove-forward-signals`（含 `sys.powerctl shutdown` 停止序列） | **`d6a695d`**（release 58） | 上游用另一条路修同一个缺陷：`--kill-child=KILL` + `PR_SET_PDEATHSIG(SIGKILL)` + 向 namespace 的 PID 1 发 SIGKILL 并带单测，不再等 10 s。语义差 = 我方让 Android 自己 `sys.powerctl shutdown`（会 sync），上游直接 SIGKILL（不同步）。我方这条**不再随分支携带**，差异只作 `#58` 回复里的一条建议（见报告 §6） |
| `droidloom-local-20261127/001-wifi-provisioning-self-healing`（Java，镜像侧） | **`55ceff2`**（release 57，`Fixes #48`） | 上游在同一个类里每次启动 rejoin 被禁用的 `Droidloom` 网络并 `noInternetAccessExpected`；我方那条是 `NETWORK_STATE_CHANGED` 自愈。且我方版本**从未上机**（需 AOSP/Soong 重编 `droidloom-systemui`，本机无 AOSP 树） |
| `droidloom-r1-mounts-20261130`（O1/O2/O3 mounts 文本清洗） | 无 | 一次性实验，判据阴性（AppSealing 照杀），设备已回滚；不承接 |

## 3 判据：补丁真的进了二进制

对照件 = 同一台机、同一 sysroot、`origin/main` 纯净树 `cargo build --release --locked --target aarch64-unknown-linux-gnu`
（`git worktree` 于 `250fe9d`，独立 `CARGO_TARGET_DIR`）。

```console
# wayland：只有预期函数变了大小，enter/leave/update_keymap 不变
$ nm -S --defined-only -C <base>/droidloom-wayland | grep KeyboardHandler
…<…>::enter          0000000000000290      # 两种树同
…<…>::leave          00000000000002a0      # 同
…<…>::press_key      00000000000002ec → 0000000000000300
…<…>::repeat_key     00000000000001e4 → 00000000000001f8
…<…>::release_key    00000000000001e0 → 00000000000001f4
…<…>::update_keymap  0000000000000140      # 同
$ nm -S --defined-only -C <base>/droidloom-wayland | grep 'TextInput::update'
…TextInput::update   000000000000037c → 00000000000003c0      # held/强制 enable

# supervisor：补丁带进来的新符号 + 变大的调用者
$ nm -S --defined-only -C <our>/droidloom-supervisor | grep Resolvers::new
0000000000104ed8 00000000000003a8 t droidloom_supervisor::dhcp_responder::Resolvers::new   # 只在我方树
dhcp_responder::serve                        0x0e40 → 0x0edc
development_network::DevelopmentNetwork::create 0x0ea8 → 0x11a0

# 与上游 release 58 官方件的硬证据（out/droidloom-58-upstream/usr/bin，从 release 包解出）
$ strings <upstream>/droidloomd                  | grep -c '/run/systemd/resolve/resolv.conf'   # 0
$ strings out/droidloom-58/runtime-bins/droidloomd | grep -c '/run/systemd/resolve/resolv.conf' # 1
```

单元测试（`cargo test --release`，宿主基因）：
- `-p droidloom-wayland`：**117 passed / 0 failed / 2 ignored** + 集成 8 passed，含补丁自带
  `text_input::tests::t38_withholds_disable_while_entered_and_holds_state`。
- `-p droidloom-supervisor`：**148 passed / 2 failed / 1 ignored**，含补丁自带
  `development_network::tests::host_resolvers_are_the_ipv4_servers_the_cell_can_reach`、
  `…::a_lease_lists_each_resolver_once_and_at_most_four`。
  两个失败（`development::tests::physical_input_hotplug_cannot_create_nodes`、
  `development::tests::stop_namespace_owner_terminates_pid1_without_waiting_on_uncaught_sigterm`）
  在**纯净 `250fe9d` 树上同样失败**（146 passed / 2 failed）⇒ 宿主禁 `unshare --user` 的环境限制，不是补丁回归。

## 4 应用与回退

```sh
git -C ~/y700-elden/droidloom/external/src/droidloom checkout -b elden-rebase-58 origin/main   # origin/main 须已 fetch 到 250fe9d
git -C ~/y700-elden/droidloom/external/src/droidloom am /path/to/patches/local/droidloom-58/000*.patch
# 回退
git -C ~/y700-elden/droidloom/external/src/droidloom checkout origin/main && git -C ~/y700-elden/droidloom/external/src/droidloom branch -D elden-rebase-58
```

补丁按 0001→0002→0003 顺序 `git am`（三者互不依赖，但 `0003` 的上下文在 `0002` 之后的行号更省 fuzz）。
