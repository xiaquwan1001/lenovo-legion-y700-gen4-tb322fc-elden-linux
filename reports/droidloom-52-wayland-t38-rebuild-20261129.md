# droidloom 0.1.0-52 重编 `droidloom-wayland`（T38/T43 两条 text_input 补丁回填）+ 上机替换（2026-11-29）

> 起因：本轮核对升级副作用时发现 **0.1.0-52 把 4 个 runtime 件整体覆盖**，`/usr/bin/droidloom-wayland` 的 sha = **52 原件 `01e3d30c…`**（与 `droidloom-runtime-0.1.0-52-aarch64.pkg.tar.zst` 解包逐字相同）⇒ **T43 的两条 text_input 补丁在 52 升级中丢失**（`PITFALLS #768` 的同源风险，之前只记账了 `droidloomd`/`package-helper`）。

## 1. 事实（先钉死"确实丢了"）

| 项 | 值 | 命令 |
|---|---|---|
| 52 包内 4 件 sha | `wayland 01e3d30c…` / `audio a9f10f4e…` / `devices e820cc09…` / `gpu-server 93ae4f17…` | `tar --zstd -xf droidloom-runtime-0.1.0-52-aarch64.pkg.tar.zst -C /tmp/dl52rt && sha256sum /tmp/dl52rt/usr/bin/droidloom-*` |
| 替换前设备 sha | **与包内 4 件逐字相同** | `ssh elden-root sha256sum /usr/bin/droidloom-{wayland,audio,devices,gpu-server}` |
| 52 源码是否已含我方修法 | **没有**：`graphics/droidloom-wayland/src/text_input.rs:243` 仍是 `Some(editor.task) == focused_task` | `grep -n focused_task build/droidloom-52-src/graphics/droidloom-wayland/src/text_input.rs` |

## 2. 补丁对齐（52 是新上下文，旧 0002 不能直接用）

| 补丁 | 对 52 的可应用性 | 处置 |
|---|---|---|
| `0001-t38-text-input-keep-enabled.patch` | `patch -p1 --fuzz=0` **干净应用**（行号 240→245 自动偏移） | 直接复用 |
| `0002-enable-text-input-without-keyboard-focus.patch` | **Hunk FAILED at 242**（52 改过周边代码） | 重生成 = **`0002b-enable-without-keyboard-focus-for-52.patch`**（对「52 + 0001」树的 1 hunk，语义逐字同旧 0002：`focused_task.is_none_or(\|task\| task == editor.task)`） |

编译树 = `/tmp/dl52build`（`build/droidloom-52-src` 的副本 + 0001 + 0002b），**不动 pristine 52 源树**。

## 3. 构建与测试（实测）

```
$ build-slot take y700-elden:droidloom52-wayland --jobs 6
$ SRC=/tmp/dl52build bash scripts/build-droidloom-userland-crates.sh droidloom-wayland
   Compiling droidloom-wayland v0.1.0 (/tmp/dl52build/graphics/droidloom-wayland)
    Finished `release` profile [optimized] target(s) in 16.62s
  droidloom-wayland        7955824 B  max GLIBC_2.39        # 设备 2.41 ⇒ 兼容
$ build-slot drop …

$ CARGO_TARGET_DIR=/tmp/dl52tgt cargo test -p droidloom-wayland
running 102 tests
test text_input::tests::t38_withholds_disable_while_entered_and_holds_state ... ok
test result: ok. 101 passed; 0 failed; 1 ignored; 0 measured; 0 filtered out
running 8 tests … test result: ok. 8 passed
```

产物 sha256 = `19105ad10434117d48b3a439677afef11d0c4bc8008462ef2c6110bd17adf8ea`。

## 4. 上机替换与验收

```
$ ssh elden-root 'mkdir -p /root/droidloom-backup-20261129; cp -a /usr/bin/droidloom-wayland /root/droidloom-backup-20261129/; install -m755 <new> /usr/bin/droidloom-wayland'
设备 /usr/bin/droidloom-wayland = 19105ad1…  ；备份 = 01e3d30c…（52 原件）
$ ssh elden 'systemctl --user restart droidloom.service'
$ ssh elden 'droidloomctl status'      → cell u1001 … Android is ready
$ ssh elden 'adb devices'              → 10.177.0.2:5555  device
$ ssh elden 'systemctl --user is-active droidloom.service' → active
$ ssh elden 'ps -C droidloom-wayland'  → pid 17949（新件在跑）
$ journalctl --user -u droidloom.service --since '3 min ago' | grep -E 'error|panic'
  （空；正常起：graphics fallback / direct input wire ABI 8 / clipboard / notifications 全连上）
```

**回滚**（一条命令）：
```
ssh elden-root 'install -m755 /root/droidloom-backup-20261129/droidloom-wayland /usr/bin/droidloom-wayland'
ssh elden 'systemctl --user restart droidloom.service'
```

## 5. 未做 / 边界

- **未做真手指/输入实测**：`enable`-deadlock 的判据是「点输入框出宿主键盘」和「OSK 弹出时 focused_task=None 仍能 enable」，都要一次交互（`PITFALLS #761`：`adb input tap` 落在 cell 内、不给宿主键盘焦点 ⇒ 自动点不可信）。**留给用户或下一次有人值守窗**。
- 其余 3 件（audio/devices/gpu-server）**没换**：52 源树重编它们不会有行为差异（我方无补丁），换与不换都是 52 语义 ⇒ 不动，少一次回滚面。T44 的「4 件自编」目标因此改成「只换带补丁的件」，记录在 `TASKS/NEXT.md` T44。
- 上游通道仍是 issue（PR 404，`PITFALLS #757`）⇒ 本地补丁继续按 `patches/local/droidloom-local-20261128/` 维护，52 每次升级都要重打。
