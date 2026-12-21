# droidloom 58 升级脚本判据缺陷修（主机侧备料）— 2026-12-04（lane C / C1）

- **性质**：主机侧（cwd = 仓根）。**零设备写**（未 ssh / adb / scp / fastboot 平板；`192.168.7.1`、`10.177.0.2:5555` 全程未触碰）、**零外发**。
- **改动面**：`scripts/droidloom-58-upgrade.sh`（改）+ `scripts/fake-pkg-droidloom-58/`（新夹具）+ 本报告。**未动** `scripts/droidloom-55-upgrade.sh`（冻结）、`patches/upstream/**`、`TASKS/*` 状态行。
- **依据**：`archive/20261219-reports-old/droidloom-58-device-20261204.md` §2.4/§3（判据工具缺陷 + 五步计划）；`archive/20261219-reports-old/droidloom-rebase-58-20261204.md` §2 #13（判据 8 对象改写）、§5。

## 1 三处判据缺陷与修法

### ① `droidloomctl status` 阻塞 250 s

- **现象**：cell 未 ready 时 `droidloomctl status` 每次调用自身阻塞到 250 s（`Waiting for Droidloom to respond…`），任何「轮询 status」的等待逻辑被单次调用吃掉（58 首轮 apply 轮询卡死 ~20 min，L0 手工 kill）。
- **旧写法**：`start_all` 裸调 `runuser … droidloomctl status | grep -qi ready`（无 timeout）；判据 1 在 `check_all` 里**另写一遍**同样的裸调用。
- **新写法**：收敛成唯一入口 `ctl_status()`（统一套 `timeout ${CTL_TIMEOUT_S:-20}`）+ 唯一判定 helper `ctl_ready()`；`start_all` 的等待（`wait_cell_ready`）与判据 1（`judge1`）都走 `ctl_ready()`，两处不再各写一遍。轮询语义 = **连续 6 次非 ready 判失败**（连续计数，ready 一次即清零并成功），另有 `READY_TIMEOUT_S` 总窗口兜底。
- **判据命令**：`timeout 20 runuser -u xuqianhui1001 -- env <userenv> droidloomctl status`（脚本内 = `ctl_ready`）。

### ② 判据 7 弃 `grim > 60KB`

- **现象**：本机 `grim` 恒报 `no supported format found`（同一会话 phoc/wayland 正常、droidloom 在跑），对**任何版本**都 FAIL，无区分力（§2.4）。
- **旧写法**：`grim /tmp/dl55-check.ppm && wc -c`，`sz > 60000` 才 PASS，否则 FAIL。
- **新写法**：与 droidloom 无关的读数，两级退化：优先 `wlr-randr --json`（解析到至少一个 output 且 mode 宽高均非零）；取不到退 `wayland-info` 的 `wl_output`（width 非零）；**两条都不可用 → 记 SKIP（rc=2，不是 FAIL）**。只此两级，不发明第三条。
- **判据命令**：`timeout 20 runuser -u … -- env <userenv> wlr-randr --json`（退化：`… wayland-info`，取 `wl_output` 段）。

### ③ 固定 25 s 等待

- **现象**：55 脚本 `sleep 25` 固定等待，58 首起实测 >25 s（ctl 未 ready / adb 未连而 supervisor 稍后自报 ADB connected）⇒ 等待不足造成假红。
- **旧写法**：`while [ $i -lt 36 ]; do …; sleep 5; done`（180 s 硬编码在循环次数里，且单次调用无 timeout）。
- **新写法**：`READY_TIMEOUT_S`（默认 180）/ `READY_POLL_S`（默认 5）从 env 读，默认值写在脚本头注释；`wait_cell_ready()` 按 `READY_POLL_S` 轮询到 `READY_TIMEOUT_S`，无固定 `sleep 25`。
- **判据命令**：`READY_TIMEOUT_S=180 READY_POLL_S=5 sh droidloom-58-upgrade.sh --apply`（等待段日志会打出实际参数）。

## 2 三态退出码

映射表（`tri_state()`，`--check` / `--apply` / `--rollback` 三条路径同一语义）：

| 有 FAIL | 有 SKIP | rc |
|---|---|---|
| 1 | 任意 | **1** |
| 0 | 1 | **3** |
| 0 | 0 | **0** |

各 mode 行为表：

| mode | rc=0 | rc=3 | rc=1 |
|---|---|---|---|
| `--check` | 原样退出 0 | 退出 3 + 日志「有 SKIP，人工确认；无 FAIL」 | 退出 1 |
| `--apply` | **升级成功**，备份保留 | **算装成功** + 日志「升级完成但判据有 SKIP，人工确认」 | **唯一触发自动回滚**的码；回滚后 `die`（rc=1） |
| `--rollback` | 回滚完成 | 回滚完成 + 日志「判据有 SKIP，人工确认」 | 日志 WARNING「人工介入」，不重试 |

当前只有判据 7 可能产生 SKIP（判据 1 无 SKIP 态：未 ready 输出 FAIL，selftest 有断言）。

## 3 等待逻辑参数

| 参数 | 默认 | 依据 |
|---|---|---|
| `READY_TIMEOUT_S` | 180 | 58 首起 ctl 未 ready 而 supervisor 稍后自报 ADB connected ⇒ 55 的 25 s 偏短；180 s 延续 55 脚本已改口径（`archive/20261219-reports-old/droidloom-58-device-20261204.md` §1/§2.5） |
| `READY_POLL_S` | 5 | 沿用 55 脚本轮询间隔；≤0 时按 1 s 防 0 间隔忙转 |
| `CTL_TIMEOUT_S` | 20 | `archive/20261219-reports-old/droidloom-58-device-20261204.md` §3.2 原方案「外套 timeout 20」 |

三者均 env 可覆写（供 selftest / L0 调参），默认值写在脚本头注释。另设**仅 selftest 用** env：`DROIDLOOMCTL_BIN` / `SELFTEST_NO_RUNUSER` / `USERENV` / `SHOWTOPO_CMD` / `DROIDLOOM_WAYLAND_INFO`（头注释逐条注明）；默认路径仍 = `runuser -u $TARGET_USER -- env <userenv> …`，与现网等价（「以用户身份执行」收敛进 `as_user()`）。

## 4 改前 / 改后断言清单

**事实**：改前 selftest **0 条**（脚本无 `--selftest` 模式）；改后 **6 条**，实测输出 `== selftest 6/6 PASS ==`（§5）。

| # | 断言 | 改前能否覆盖 | 改后能否覆盖 | 命令 |
|---|---|---|---|---|
| 1 | cell 未 ready 必须红（判据 1 输出 FAIL 而非 SKIP） | ✗（无 selftest；且真机会被 250 s 阻塞吃掉） | ✓（反例 1，never-ready 夹具） | `sh scripts/droidloom-58-upgrade.sh --selftest`（case never_ready） |
| 2 | 未 ready 时等待不被 250 s 阻塞（总耗时 < 15 s） | ✗ | ✓（反例 1 内置计时断言，实测 ~8 s 全套） | 同上 |
| 3 | helper 无 runuser 修 ⇒ 判据 8 红；有 ⇒ 绿 | ✗ | ✓（反例 2，正/阴夹具各一） | 同上（case helper_runuser） |
| 4 | 判据 7 工具不可用 ⇒ SKIP（rc=3 而非 1） | ✗（旧判据恒 FAIL） | ✓（正例 1） | 同上（case display_skip） |
| 5 | 判据 7 夹具拓扑（非零宽高）⇒ PASS | ✗ | ✓（正例 2） | 同上（case display_pass） |
| 6 | 三态退出码映射（FAIL/SKIP 组合 → 1/3/0） | ✗（旧脚本只有 0/1 两态） | ✓（正例 3） | 同上（case tristate） |
| 7 | ready 假 ctl ⇒ ctl_ready 即刻绿 | ✗ | ✓（正例 4） | 同上（case ready_ctl） |
| 8 | POSIX sh 合规（无 bashism） | 部分（`sh -n` 有跑） | ✓ | `sh -n scripts/droidloom-58-upgrade.sh` |
| 9 | dry-run 宿主可跑通（不连设备） | ✓（旧脚本即有） | ✓ | `sh scripts/droidloom-58-upgrade.sh --dry-run` |

## 5 实测读数（宿主机，2026-12-04）

### `sh -n`

```
$ sh -n scripts/droidloom-58-upgrade.sh ; echo rc=$?
rc=0
```

### `--selftest` 完整输出

```
$ sh scripts/droidloom-58-upgrade.sh --selftest ; echo rc=$?
[droidloom-58] selftest [never_ready]: PASS
[droidloom-58] selftest [helper_runuser]: PASS
[droidloom-58] selftest [display_skip]: PASS
[droidloom-58] selftest [display_pass]: PASS
[droidloom-58] selftest [tristate]: PASS
[droidloom-58] selftest [ready_ctl]: PASS
[droidloom-58] == selftest 6/6 PASS ==
rc=0
```

全套实测耗时 ~8.0 s（其中反例 1 的 never-ready 等待用 `CTL_TIMEOUT_S=1`/`READY_POLL_S=0`/`READY_TIMEOUT_S=3` 压进数秒，< 15 s 断言通过 ⇒ 未被夹具模拟的 250 s 阻塞吃掉）。

### `--dry-run` 输出（宿主跑通，rc=0；物料目录故意缺 = 预期路径）

```
$ sh scripts/droidloom-58-upgrade.sh --dry-run ; echo rc=$?
[droidloom-58] DRY-RUN：将执行以下步骤（未改动系统）：
[droidloom-58]  1. systemctl --user stop droidloom.service
[droidloom-58]  2. systemctl stop droidloomd.service
[droidloom-58]  3. 备份 /usr/lib/droidloom/{runtime,images,droidloom-package-helper} /usr/share/droidloom/package.json + 8 宿主件 -> /root/droidloom-backup-58-<ts>/
[droidloom-58]  4. cp -a /tmp/droidloom-58/runtime/usr/lib/droidloom/. + /tmp/droidloom-58/image/usr/lib/droidloom/. + package.json 到位
[droidloom-58]  5. install 58 官方 /usr/bin 全量 + 3 个带 local 提交的宿主件（/tmp/droidloom-58/host-bins/）+ helper 双路径
[droidloom-58]  6. start droidloomd.service + droidloom.service，轮询 ctl_ready（单次调用套 timeout 20s；连续 6 次非 ready 判失败；窗口 READY_TIMEOUT_S=180s / 间隔 READY_POLL_S=5s）
[droidloom-58]  7. 八判据（ctl ready / adb 10.177.0.2 / journal 无 ABI+error / --failed 空 / release=58 / wayland 进程 / 显示拓扑 wlr-randr--json 或 wayland-info（不可用=SKIP；旧 grim 判据已弃） / helper runuser 在位）；三态 rc：0=PASS 3=SKIP 1=FAIL；rc=1 才自动回滚
[droidloom-58] 物料检查：
[droidloom-58]   /tmp/droidloom-58/runtime: 缺（dry-run 不阻塞）
[droidloom-58]   /tmp/droidloom-58/image: 缺（dry-run 不阻塞）
[droidloom-58]   /tmp/droidloom-58/host-bins: 缺（dry-run 不阻塞）
[droidloom-58]   helper（58 官方）: 缺 /tmp/droidloom-58/runtime/usr/lib/droidloom/droidloom-package-helper（--apply 会 die）
rc=0
```

## 6 零上机声明

**未上机**：本 lane 全程零设备写（未 ssh / adb / scp / fastboot 平板），判据改动只在宿主机用 `scripts/fake-pkg-droidloom-58/` 纯夹具离线验证（`--selftest` + `--dry-run` + `sh -n`）；脚本对真实设备的行为（timeout 对 busybox/coreutils `timeout` 的依赖、wlr-randr 在设备会话里的实际 JSON 形状）需 L0 上机复核。

## 7 待 L0 执行

1. `scp` 物料照旧到 `/tmp/droidloom-58/` 后：`sh /tmp/droidloom-58/droidloom-58-upgrade.sh --dry-run`（核对第 6/7 步新文案与 rc=0）。
2. `sh /tmp/droidloom-58/droidloom-58-upgrade.sh --check ; echo rc=$?`（55 现态应无 FAIL；grim 已不再参与，预期能到 rc=0 或 3）。
3. `sh /tmp/droidloom-58/droidloom-58-upgrade.sh --apply ; echo rc=$?`（观察「连续 6 次非 ready」是否在 ~2 min 内干净判红并自动回滚，而不是卡 250 s×N）。
4. 回滚后：`droidloomctl status` + `adb devices` 确认 55 健康（现态判据 = `scripts/device-ctl who`）。

## 8 base 代次现查（C2，2026-12-04）

- **一行结论**：`base 代次 = 仅 0.1.0-49（现查 2026-12-04T02:43Z，\`gh api repos/denialwm/droidloom/releases/tags/packages\` 输出 201 个资产，base 命中 4 条、全部 0.1.0-49、唯一代次）`。
- **判据命令**（可直接复跑）：
  ```
  timeout -k 10 120 gh api repos/denialwm/droidloom/releases/tags/packages --jq '.assets[].name' | grep -c '^droidloom-base'
  ```
  （复跑时 grep 旁路看代次：`… --jq '.assets[].name' | grep '^droidloom-base'`；本次 4 条 = aarch64/x86_64 pkg.tar.zst + rpm + deb，**全部 49**；image/runtime 已出到 59，base 未跟。
  注意 pattern 用 `^droidloom-base` 而非 `^droidloom-base-`：deb 资产名是 `droidloom-base_0.1.0-49_amd64.deb`（下划线），带 `-` 的 pattern 只得 3 —— L1 复核时按前者复跑得 4。）
- **对 vendor-only 实验的意义**：base 未重发 ⇒ 58 与 55 **共用同一 base-49**，设备上现役的 `system/product/system_ext.img` 就是 base-49 的产物。官方-only 58 若起不来，变量只剩 **runtime 与 image（vendor.raw.img）两个代次**，vendor-only 脚本用 `TAKE_VENDOR=keep` 档把这两个变量拆开单测。

## 9 vendor-only 变体（C2，2026-12-04）

**脚本**：`scripts/droidloom-58-vendor-only.sh`（自 C1 的 `droidloom-58-upgrade.sh` 派生；等待/判据口径与 C1 完全同源）。

与 official-only 58 / 全量 58 的差别：

| 维度 | 全量 58（C1 脚本） | vendor-only（本脚本） |
|---|---|---|
| `$LIB/runtime` | 整目录换 58 | 同左 |
| `/usr/bin` | 58 官方全量 + 3 件我方覆盖 | 同左 |
| `$SHARE/package.json` | 换 58 | 同左 |
| `images/images/vendor.raw.img` | 随 image 包整树 cp（58 的 vendor） | `TAKE_VENDOR=58` 装 58 的 vendor；`TAKE_VENDOR=keep` **不碰**现役 vendor |
| `system/product/system_ext.img` | 保留 base-49（不删） | 保留 base-49，**且加判据 9 用 sha256 对照备份强制证明未动** |
| 备份目录 | `droidloom-backup-58-<ts>` | `droidloom-vendor-only-backup-58-<ts>` |

`TAKE_VENDOR` 两档语义（L0 用它做单变量对照：58 = 连 vendor 一起换代次；keep = 只换 runtime/宿主件/package.json，vendor 留 55 代）：

| 值 | 语义 | 前置物料 |
|---|---|---|
| `58`（默认） | 装 58 image 包的 `vendor.raw.img`（1 GiB，`install -m644`） | `PKG_DIR/image/usr/lib/droidloom/images/images/vendor.raw.img` 存在，否则 die |
| `keep` | 不碰设备现役 vendor | 不需要 image 包 |

判据表（9 条 = C1 同 8 条 + 本变体专属 1 条）：

| # | 判据 | PASS / SKIP |
|---|---|---|
| 1 | `droidloomctl status` 含 ready（单次调用套 `timeout $CTL_TIMEOUT_S`，与等待共用 `ctl_ready()`） | 未 ready = FAIL |
| 2 | `adb devices` 含 `10.177.0.2 … device` | FAIL |
| 3 | journal（sys+user 各 40 行）无 `ABI … !=` / `panicked` | FAIL |
| 4 | `systemctl --failed` 空 | FAIL |
| 5 | `package.json` release = 58 | FAIL |
| 6 | wayland 进程在（`ps -eo comm` 前缀 `droidloom-wayla`，comm 截断勿全名匹配） | FAIL |
| 7 | 显示拓扑：`wlr-randr --json` output 宽高非零 → 退化 `wayland-info` wl_output width 非零 | 两级都取不到 = **SKIP** |
| 8 | helper 含 `/usr/sbin/runuser`（58 官方件） | FAIL |
| 9 | **本变体专属**：`$LIB/images/images/{system,product,system_ext}.img` 与备份逐件一致（`cmp -s`，等价 sha256 对照）= 只换了 vendor | 无本变体备份（纯 `--check`）= **SKIP**；不一致 = FAIL |

三态退出码（与 C1 同表）：**0** PASS / **3** SKIP（无 FAIL 有 SKIP）/ **1** FAIL；`--apply` 仅 rc=1 自动回滚（回滚 restore runtime / images（含 vendor）/ package.json / 宿主件 → 再 `check_all` → 仍 rc=1 则 WARNING「人工介入」退出 1）。

备份目录前缀为何不同：两脚本 `latest_backup()` 都按前缀 `ls -d … | sort | tail -1` 捡目录；若本脚本也用 `droidloom-backup-58-*`，C1 的 `--rollback` 会捡到 vendor-only 的备份（反之亦然），恢复出混代次状态。故刻意用 `droidloom-vendor-only-backup-58-*` 隔离。

## 10 给 L0 的一行执行单（C2）

前置：物料已由父代理 scp 到设备 `/tmp/droidloom-58/`（结构同 C1：`runtime/`+`image/`+`host-bins/`；`TAKE_VENDOR=keep` 档可无 `image/`）。恰好一行：

```
scp scripts/droidloom-58-vendor-only.sh root@192.168.7.1:/tmp/droidloom-58/ && ssh root@192.168.7.1 'TAKE_VENDOR=58 sh /tmp/droidloom-58/droidloom-58-vendor-only.sh --apply'
```

（单变量对照的 keep 档：同一行把 `TAKE_VENDOR=58` 改 `TAKE_VENDOR=keep`。）

## 11 回滚命令（C2）

```
ssh root@192.168.7.1 'sh /tmp/droidloom-58/droidloom-58-vendor-only.sh --rollback'
```

回滚后自检三读数：

```
ssh root@192.168.7.1 'timeout -k 10 120 runuser -u xuqianhui1001 -- droidloomctl status'
ssh root@192.168.7.1 'adb devices'
ssh root@192.168.7.1 'grep -o '"'"'"release"[^,}]*'"'"' /usr/share/droidloom/package.json'
```

（脚本自身 `--rollback` 末尾也会跑全套 `check_all` 并打印三态结论；以上三行是脚本外的人工复核。）

## 12 vendor-only 自测读数（C2，宿主机 2026-12-04）

```
$ sh -n scripts/droidloom-58-vendor-only.sh ; echo rc=$?
rc=0
```

```
$ sh scripts/droidloom-58-vendor-only.sh --selftest ; echo rc=$?
[droidloom-58-vo] selftest [never_ready]: PASS
[droidloom-58-vo] selftest [helper_runuser]: PASS
[droidloom-58-vo] selftest [display_skip]: PASS
[droidloom-58-vo] selftest [display_pass]: PASS
[droidloom-58-vo] selftest [tristate]: PASS
[droidloom-58-vo] selftest [ready_ctl]: PASS
[droidloom-58-vo] 判据9 PASS: system/product/system_ext.img 与备份一致（只换了 vendor）
[droidloom-58-vo] selftest [base_imgs]: PASS
[droidloom-58-vo] == selftest 7/7 PASS ==
rc=0
```

（case `base_imgs` = 本变体专属：一致⇒PASS / 篡改 product.img⇒FAIL / 无备份⇒SKIP(rc2→tri 3)。）

```
$ sh scripts/droidloom-58-vendor-only.sh --dry-run ; echo rc=$?
[droidloom-58-vo] DRY-RUN（vendor-only 变体）：将执行以下步骤（未改动系统）；TAKE_VENDOR=58
[droidloom-58-vo]  1. systemctl --user stop droidloom.service
[droidloom-58-vo]  2. systemctl stop droidloomd.service
[droidloom-58-vo]  3. 备份 /usr/lib/droidloom/{runtime,images,droidloom-package-helper} /usr/share/droidloom/package.json + 8 宿主件 -> /root/droidloom-vendor-only-backup-58-<ts>/（前缀与整包脚本 droidloom-backup-58-* 不重叠）
[droidloom-58-vo]  4. rm -rf /usr/lib/droidloom/runtime 并 cp -a /tmp/droidloom-58/runtime/usr/lib/droidloom/. 到位 + package.json
[droidloom-58-vo]  5. TAKE_VENDOR=58：install 58 的 /usr/lib/droidloom/images/images/vendor.raw.img（仅此一件 image；system/product/system_ext.img 保留 base-49 现役件不动）
[droidloom-58-vo]  6. install 58 官方 /usr/bin 全量 + 3 个带 local 提交的宿主件（/tmp/droidloom-58/host-bins/）+ helper 双路径
[droidloom-58-vo]  7. start droidloomd.service + droidloom.service，轮询 ctl_ready（单次调用套 timeout 20s；连续 6 次非 ready 判失败；窗口 READY_TIMEOUT_S=180s / 间隔 READY_POLL_S=5s）
[droidloom-58-vo]  8. 九判据（ctl ready / adb 10.177.0.2 / journal 无 ABI+error / --failed 空 / release=58 / wayland 进程 / 显示拓扑 wlr-randr--json 或 wayland-info（不可用=SKIP）/ helper runuser 在位 / 本变体专属：system-product-system_ext.img sha256 与备份一致=只换了 vendor）；三态 rc：0=PASS 3=SKIP 1=FAIL；rc=1 才自动回滚
[droidloom-58-vo] 物料检查：
[droidloom-58-vo]   /tmp/droidloom-58/runtime: 缺（dry-run 不阻塞；--apply 会 die）
[droidloom-58-vo]   /tmp/droidloom-58/host-bins: 缺（dry-run 不阻塞；--apply 会 die）
[droidloom-58-vo]   /tmp/droidloom-58/image/usr/lib/droidloom/images/images/vendor.raw.img: 缺（TAKE_VENDOR=58 时 --apply 会 die；TAKE_VENDOR=keep 可不备 image 包）
[droidloom-58-vo]   helper（58 官方）: 缺（--apply 会 die）
rc=0
```

`TAKE_VENDOR=keep` 档 dry-run 差异行（rc=0）：第 1 行尾 `TAKE_VENDOR=keep`；第 5 步变为「`TAKE_VENDOR=keep：不碰 /usr/lib/droidloom/images/images/vendor.raw.img（只换 runtime 对照）`」；物料检查不再列 image 包。

验收核对（本节之前 9964 B，纯追加未改 C1 内容；`## 8 L1 复核` 标题按任务指示腾号后移至 `## 13 L1 复核`，标题原文与「（L1 填写）」保留）：`git status --porcelain | grep -E 'droidloom|fake-pkg'` = `M scripts/droidloom-58-upgrade.sh`（C1 的）、`?? archive/20261219-reports-old/droidloom-58-prep-20261204.md`、`?? archive/20261219-reports-old/droidloom-issues-reply-prep-20261204.md`、`?? scripts/droidloom-58-vendor-only.sh`、`?? scripts/fake-pkg-droidloom-58/`。

## 13 L1 复核

> 复核者 = lane C 的 L1（非产出方）；复核方式 = 同 gate 独立重跑 + 抽样复跑 + 越界 `git status`。时间 = 2026-12-04 ~10:5x CST / 02:5xZ。

### 13.1 门与脚本（L1 亲手重跑）

| 检查 | 命令 | 读数 |
|---|---|---|
| lane C gate | `bash .pi/plans/2026-12-04-第八轮-派发/gate.sh --lane c` | **rc=0**（7 个 `ok:`，0 个 `MISS:`） |
| C1 语法 | `sh -n scripts/droidloom-58-upgrade.sh` | rc=0 |
| C2 语法 | `sh -n scripts/droidloom-58-vendor-only.sh` | rc=0 |
| C1 selftest | `sh scripts/droidloom-58-upgrade.sh --selftest` | rc=0，`== selftest 6/6 PASS ==` |
| C2 selftest | `sh scripts/droidloom-58-vendor-only.sh --selftest` | rc=0，`== selftest 7/7 PASS ==` |
| C1 dry-run（宿主） | `sh scripts/droidloom-58-upgrade.sh --dry-run` | rc=0（物料缺 = 预期告警，不阻塞） |
| C2 dry-run（宿主） | `sh scripts/droidloom-58-vendor-only.sh --dry-run` | rc=0 |
| 断言数 改前→改后 | 见 §4 | **0 → 6**（C1）+ **0 → 7**（C2，含 `base_imgs`） |

### 13.2 抽样复跑（不信自报，独立跑一条）

- base 代次：`timeout -k 10 120 gh api repos/denialwm/droidloom/releases/tags/packages --jq '.assets[].name' | grep '^droidloom-base'` ⇒ **4 条，全部 `0.1.0-49`**（aarch64 / x86_64 pkg.tar.zst + rpm + deb），与 §8 结论一致。资产总数复跑 = **201**，与 §8 一致。
- 顺带核对（超出 C2 自报，L1 加的）：同一资产表里 **`droidloom-image-0.1.0-59-aarch64` 与 `droidloom-runtime-0.1.0-59-aarch64` 已存在**，`git -C ~/src/droidloom ls-remote origin refs/heads/main` = `7015879e…`（≠ lane H 抓的 `250fe9d`「Package release 58」）。⇒ 上游在我们 rebase 之后又发了 **59**。**本 lane 仍按 L0 裁定的 58 出件，未改范围**；58/59 取哪个 = L0 决定（见 §13.4 R1）。
- 越界：`git status --porcelain` 里 lane C 名下的条目 = `M scripts/droidloom-58-upgrade.sh`、`?? scripts/droidloom-58-vendor-only.sh`、`?? scripts/fake-pkg-droidloom-58/`、`?? archive/20261219-reports-old/droidloom-58-prep-20261204.md`、`?? archive/20261219-reports-old/droidloom-issues-reply-prep-20261204.md`；**无** `TASKS/*`、**无** `patches/upstream/**`、**无** `scripts/droidloom-55-upgrade.sh`。其余 M/?? 条目属其他 lane（`TASKS/NEXT.md`、`TASKS/dim/D10.md`、`reports/README.md`、`scripts/send-preflight.sh`、`scripts/atl-p0-build.sh`、`reports/d10-*`、`reports/upstream-*`、`reports/t101-*`、`send-preflight` 产物），与本 lane 无关。

### 13.3 复核结论

- 三处判据缺陷**都改到位且可离线验**：`ctl_status()`/`ctl_ready()` 唯一入口 + `timeout ${CTL_TIMEOUT_S:-20}`（脚本 238–250 行附近）、判据 7 两级退化 + SKIP、`READY_TIMEOUT_S`/`READY_POLL_S` 参数化（无 `sleep 25`）。三态 rc 0/3/1 三条路径一致（`tri_state()` 281 行）。
- 语义说明（消歧，不是缺陷）：判据 7 内部返回 **2 = per-judge SKIP 标记**，全局 `tri_state()` 映射成 **3**（脚本 254/281 行）；§1② 的「rc=2」与 §2 的「rc=3」指两个层级，同源。
- vendor-only 与整包脚本的备份前缀刻意不重叠（`droidloom-vendor-only-backup-58-*` vs `droidloom-backup-58-*`），避免 `latest_backup()` 互捡 ⇒ 复核通过。
- C2 只追加未改 C1 内容（C1 段 7→9964 B，追加后 18487 B；`## 1`–`## 7` 标题与正文逐字保留，预留给 L1 的节腾号为 `## 13`）。

### 13.4 遗留风险（交 L0）

- **R1**：上游已发 **59**（aarch64 image/runtime 均在，`main` = `7015879e`）。58 是 L0 裁定的本轮基线；若 L0 决定跟 59，需重跑 lane H 的 rebase + 重新出件 + 本报告基线段全部换代号（本 lane 不擅自扩范围）。
- **R2**：脚本依赖设备上的 `timeout`（coreutils 或 busybox applet 均可）与 `wlr-randr`/`wayland-info`；L0 上机第一次跑 `--check` 时若两者都不在，判据 7 恒 SKIP（rc=3），需记录实际二进制名。
- **R3**：`TAKE_VENDOR=58`（默认）会覆盖 1 GiB 可写 vendor 层 ⇒ 设备上已装 app 与 app 数据清零（54 期口径，`archive/20261219-reports-old/droidloom-54-pkg-prep-20261129.md` §50）。L0 上机前确认「无用户数据」前提仍成立；要保住 app 数据就用 `TAKE_VENDOR=keep`。
- **R4**：C2 的 §8 计数 pattern 已按 L1 复跑修正（`^droidloom-base` = 4；带 `-` 的 pattern 只得 3，因 deb 用下划线命名）。

## 14. L0 设备实测暴露的 bug 与修法（2026-12-04，L2）

### 14.1 bug 原文（设备侧 `sh -x` 读数，勿推测）

```
[droidloom-58] 判据1 FAIL: droidloomctl status
+ ctl_status
+ [ -n  ]
+ timeout 20 as_user droidloomctl status      ← 关键
+ grep -qi ready
```

对照事实：手动 `runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus WAYLAND_DISPLAY=wayland-0 timeout 20 droidloomctl status` = 即时 `… Android is ready`（rc=0）。设备/ctl 无问题，纯脚本 bug。

### 14.2 根因（一句）

`timeout` 只能 exec 外部命令，而 `as_user` 是 shell 函数 ⇒ `timeout: failed to run command 'as_user'` ⇒ `ctl_ready` 恒假 ⇒ 判据 1 恒 FAIL、`wait_cell_ready` 恒失败、任何 `--apply` 都会误判红并回滚。

### 14.3 修复行号清单（每处行号为修复前行号）

`timeout … as_user` 形态全仓扫描共 **6 处**，全部同修（timeout 移到外部命令那一侧：`as_user timeout -k 5 "$CTL_TIMEOUT_S" <外部命令>`）：

- `scripts/droidloom-58-upgrade.sh`
  - L105：`ctl_status()` else 分支（本 bug 主犯）
  - L260：判据 7 `wlr-randr --json`（同病：还会让判据 7 退化成 SKIP）
  - L269：判据 7 `wayland-info`
- `scripts/droidloom-58-vendor-only.sh`（复用同口径，全部同病）
  - L99：`ctl_status()` else 分支
  - L246：判据 7 `wlr-randr --json`
  - L255：判据 7 `wayland-info`

`timeout .*usys` 扫描 = 0 处（`usys` 内部已是 `as_user systemctl`，timeout 不在函数前）。`DROIDLOOMCTL_BIN` 覆盖路径分支不变；`set -eu`/POSIX sh 语义不变；其它判据语义未动。

### 14.4 新增 selftest 反例

- 用例名：`timeout_external`（两脚本各一条）。
- 形态：**真跑 else 分支**，不是恒 PASS 字符串断言 —— `DROIDLOOMCTL_BIN=''` + PATH 注入假 `droidloomctl`（输出 `Android is ready`）+ `SELFTEST_NO_RUNUSER=1`，断言 `ctl_ready` 即刻为真。
- **阴性对照（故意改回旧写法必须红）**：`/tmp` 副本把 `ctl_status` else 行还原成 `timeout "$CTL_TIMEOUT_S" as_user droidloomctl status`（夹具目录软链到 `/tmp`，副本已删、仓内无旧写法残留）：
  - `sh rev.sh --selftest` ⇒ `selftest [timeout_external]: FAIL`，`== selftest 6/7 PASS ==`，rc=**1**
  - vendor 副本同法 ⇒ `selftest [timeout_external]: FAIL`，`== selftest 7/8 PASS ==`，rc=**1**

### 14.5 `--selftest` 断言数（改前→改后）

- `droidloom-58-upgrade.sh`：**6/6 → 7/7**（+ `timeout_external`），实测 `== selftest 7/7 PASS ==`，rc=0
- `droidloom-58-vendor-only.sh`：**7/7 → 8/8**（+ `timeout_external`），实测 `== selftest 8/8 PASS ==`，rc=0

### 14.6 验证汇总

- `sh -n` 两脚本均 rc=0；两脚本 `--selftest` 均 rc=0（见 14.5）。
- 给 L0 的设备复核（一行）：`sh /tmp/droidloom-58-upgrade.sh --check` ⇒ 预期 `判据1 PASS: droidloomctl status`（不再恒 FAIL）；健康态下判据 7 应能取到拓扑，若仍 SKIP 请如实记录 `wlr-randr`/`wayland-info` 在位情况（对应 §13.4 R2）。
