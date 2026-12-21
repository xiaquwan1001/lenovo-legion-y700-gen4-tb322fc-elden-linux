# limbus 剩余三键单变量矩阵（2026-12-05，第二十轮 lane a，**三键全阴性**）

> 承接 `reports/limbus-single-key-20261205.md`（`ro.product.name` 单键阴性）。本轮把属性面上「看起来最像判据」的三条键逐条单变量测完。
> 设备侧执行 = `out/limbus-keys3-20261205/lane-a-run.sh`（子代理写的驱动脚本，整笔持 `device-lock`；日志 `90-run-log.txt`）。
> 子代理在**写完报告前**被网关断连掐死（`litellm.APIConnectionError`），设备侧矩阵已跑完且留全证据；本报告由父代理据证据件写成，所有读数均指回原始件。
> 设备锁窗 **16:26:25 – 16:32:37 CST**（`lock-window.txt`，收尾 `device-lock.sh --status` = free）。**零分区/零槽位写入**，无 `pm clear`、无重装。

## §0 结论先行

| 键 | 改后值 | 可见键变化 | `.hkr` `Root_Detection` | `Kill Process` 计数 | 存活 | 判定 |
|---|---|---|---|---|---|---|
| ① `ro.build.fingerprint` 第 1 段（brand） | `google/…`（第 2/3 段逐字符不动） | **1** | **1** | 2 | **0.52 s** | 阴性 |
| ② `ro.build.flavor` | `TB322FC-user` | **1** | **1** | 2 | **0.54 s** | 阴性 |
| ③ `ro.product.device` | `TB322FC` | **3**（device / `ro.build.product` / fingerprint 第 3 段派生） | **1** | 2 | **0.56 s** | 阴性（且非严格单变量，见 §3） |
| 阴性对照（回滚后） | — | 0 | **1** | 2 | **0.53 s** | 判据仍有牙 |

⇒ 三条品牌类键**都不是** AppSealing 的判据。属性面在这一层（`brand` / `flavor` / `device`）被否证；
下一档按上轮登记的顺序看 **`libbinder` 内容面**（`DROIDLOOM_CELL` / `u:r:droidloom_unconfined:s0` 串，内存内容扫描）。

## §1 前置门（每键改前/改后各验一次）

```
priority=0 preferredOrder=0 match=0x108000 specificIndex=-1 isDefault=false
com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity
```

六次 `resolve-activity` 全部返回该 activity（`00-pregate-resolve-activity.txt`、`k{1,2,3}-after-resolve-activity.txt`、`k{1,2,3}-rollback-resolve-activity.txt`）⇒ 上一轮六键同改触发过的 PM 层副作用本轮**未复现**，判据可比。

## §2 每键读数（原始件 → 数值）

### ① `ro.build.fingerprint` brand 段
- 稳定 diff（滤掉 `init.svc*`/`ro.boottime*`/`crashrecovery*` 等重启噪声）**只剩 1 行**（`k1-getprop-stable-diff.txt`）：
  `< [ro.build.fingerprint]: [Lenovo/aosp_cf_arm64_only_phone/droidloom:17/…]` → `> [google/aosp_cf_arm64_only_phone/droidloom:17/…]`
- `.hkr`（`k1-hkr.txt`）：`Root_Detection$%^1`、`ErrCode$%^20059`、`hackingDetectedTimeFromLaunch$%^80`
- 启动（`k1-launch.txt`）：`Launching…` → `first-kill-after-launch: 0.52 s` ⇒ **存活 0.52 s**，`Kill Process` 计数 **2**（两次均 `[20059]`），`t+70s pidof` 空
- 回滚：`k1-rollback-sha.txt` = `0f175d5c…`（与在役件逐字节同），稳定 diff 0 行

### ② `ro.build.flavor`
- 稳定 diff 1 行：`aosp_cf_arm64_only_phone-user` → `TB322FC-user`（`k2-getprop-stable-diff.txt`）
- `.hkr`（`k2-hkr.txt`）：`Root_Detection=1`、`20059`、`hackTime 49`
- 启动：`first-kill-after-launch: 0.54 s` ⇒ **存活 0.54 s**、计数 2、`t+70s` 空（`k2-launch.txt`）
- 回滚 sha `0f175d5c…`，diff 0 行

### ③ `ro.product.device`
- 稳定 diff **6 行 / 3 个可见键**（`k3-getprop-stable-diff.txt`）：`ro.product.device`、`ro.build.product`、`ro.build.fingerprint` 第 3 段（`droidloom` → `TB322FC`）
- `.hkr`（`k3-hkr.txt`）：`Root_Detection=1`、`20059`、`hackTime 79`
- 启动：`first-kill-after-launch: 0.56 s` ⇒ **存活 0.56 s**、计数 2、`t+70s` 空（`k3-launch.txt`）
- 回滚 sha `0f175d5c…`，diff 0 行

## §3 单变量纯度（如实登记）

- ① / ② 达到**严格单变量**（可见键变化 = 1 行）。
- ③ **不严格**：改 `ro.product.device` 会让 init 连带派生 `ro.build.product` 与 fingerprint 第 3 段 —— 这是同一行注入的必然派生，无法单独抑制（与上轮 `ro.product.name` 派生 fingerprint 第 2 段同型）。因此 ③ 的读数只能读作「device 及其派生面整体改了，仍不翻 0」。

## §4 阴性对照（回滚后同 cell 复跑）

`negative-control-launch.txt` + `negative-control-hkr.txt`（新件 `2026-12-05AM083157.hkr`）：
`Root_Detection=1`、`ErrCode=20059`、`first-kill-after-launch 0.53 s`、计数 2 ⇒ **判据没被改动吞掉**。

## §5 收尾状态（`80-final-state.txt`）

```
0f175d5c15cdaa06cc3798eac432ee5758e9946244c2dceda38cf5381bd3ff76  /usr/bin/droidloom-supervisor
2f44f1b0ab1ebf51a9f319bd829ad22d3e2c708828bd7866b0079539f6c56d8d  /usr/bin/droidloomd
Lenovo/aosp_cf_arm64_only_phone/droidloom:17/CP2A.260605.016/15885347:user/release-keys
aosp_cf_arm64_only_phone-user
droidloom
cell u1001 is running … Android is ready
```

## §6 回滚

三键都只动 `runtime/droidloom-supervisor/src/development.rs` 一处注入行：

```sh
cp -a patches/local/droidloom-r1-mounts-20261130/development.rs.orig \
      build/droidloom-54-src/runtime/droidloom-supervisor/src/development.rs
cargo build --release --locked --target aarch64-unknown-linux-gnu -p droidloom-supervisor -j6   # 在 build/droidloom-54-src
scp target/aarch64-unknown-linux-gnu/release/droidloom-supervisor elden:/usr/bin/droidloom-supervisor
droidloomctl stop-and-restart-cell  # 或等价入口；判据 = droidloomctl status 出 "Android is ready"
```

实测回滚三次都回到 `0f175d5c…`（`k{1,2,3}-rollback-sha.txt`），最终 getprop 回到基线（§5）。

## §7 证据索引（`out/limbus-keys3-20261205/`）

`lane-a-run.sh`（驱动脚本）· `lock-window.txt` · `00-pregate-resolve-activity.txt` · `10-getprop-baseline.txt` · `baseline-{launch,hkr}.txt` · `k{1,2,3}-{after-getprop,getprop-stable-diff,hkr,launch,rollback-sha,rollback-stable-diff,rollback-resolve-activity}.txt` · `negative-control-{launch,hkr}.txt` · `30-build-shas.txt` · `80-final-state.txt` · `90-run-log.txt`
