# lane b — limbus 单键实验：只加 `ro.bootimage.build.fingerprint` 的存在性

## 为什么是这条（T57 末节已在案）

- r28 已把 bionic 属性面 7 个入口全打 uprobe：`foreach/find_nth/read` = 0 ⇒ 「全表枚举」否证；判定线程每代必读 4 个身份键：
  `ro.build.fingerprint`×2、`ro.build.product`×2、`ro.build.version.incremental`×1、**`ro.bootimage.build.fingerprint`×2**。
  前三个已被历史单键全阴性否证；**只剩这一条「读过但值为空」**（本机空，零售机应 = `ro.build.fingerprint`）。
- 二进制前置已解除（r29）：在役 `/usr/bin/droidloom-supervisor` = `0f175d5c…` / 3 164 608 B，用
  `scripts/droidloom-supervisor-repro.sh` 可**逐字节复现**（ROOTCAUSE = rust-lld 而非 GNU ld）。

## 环境速查（已核实，直接用）

- `ssh elden`（普通用户，= 设备上桌面会话用户）→ `droidloomctl`、`systemctl --user`、host 侧 tools
- `ssh elden-root`（root）→ 读 `/root`、读 `.hkr`、`install` 到 `/usr/bin`
- adb：`ssh elden "adb -s 10.177.0.2:5555 …"`（**只认这个 serial**；`MDX5T…` 是他人机，禁碰）
- cell 状态判据：`ssh elden 'droidloomctl status' | tail -1` = `…; Android is ready`
- `.hkr` 目录：`/var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany/.sealing_reports/com_ProjectMoon_LimbusCompany`
  （root 读；`ls -t … | grep -v '\.so\.hkr$' | head -1` 取最新整件）
- 包名：`com.ProjectMoon.LimbusCompany`；前置门 = `cmd package resolve-activity --brief <pkg>` 输出含 `LimbusCompanyActivity`
- 源码树：`build/droidloom-54-src`（真实路径 `/home/xuqianhui/elden-cache/build/droidloom-54-src`）；
  目标函数 `runtime/droidloom-supervisor/src/development.rs` 的 `bind_product_properties()`（约 2367 行起），
  `properties` 在 `crate::app_properties::product_properties(&properties)` 之后是 `let properties` 的 `String`。
  在役源码状态 = `development.rs` sha `536c128710ca0c0d131604592794fe2cbbe16ed455ccac46cc05f32656554827`。
- 在役件副本（比对参照）：`out/limbus-howto-20261205/droidloom-supervisor-baseline`（`0f175d5c…`，3 164 608 B）。

## 硬要求（违反即 lane 失败）

1. **整笔持设备锁**：`scripts/device-lock.sh -w 900 bash <your-driver.sh>`；driver 里再 `trap` 兜底。
2. **driver 必须自带兜底回滚**：`trap 'rollback' EXIT INT TERM`，`rollback` 幂等（把 `/usr/bin/droidloom-supervisor`
   从设备备份目录 `install -m755` 回、`systemctl --user stop/start droidloom.service`、必要时 `droidloomctl status` 轮询 ready）。
   已回滚 = `sha256sum /usr/bin/droidloom-supervisor` = `0f175d5c…`。
3. **单键**：只加 `ro.bootimage.build.fingerprint`，值从 `properties` 里的 `ro.build.fingerprint=` 行取（不要写死、不要碰其他键）。
   源码改完先 `git diff` 只允许这一个 hunk。
4. **必须证「键真生效」**：部署后 `getprop ro.bootimage.build.fingerprint` **非空且 == `ro.build.fingerprint`**；
   若仍空（init 的 property_info 不认这个键）⇒ 实验 **INVALID**，立刻回滚并在报告写清「机制不可用」，**不要**按阴性记账。
5. 只写 `/usr/bin/droidloom-supervisor` 一个设备文件；不碰 `droidloomd`、vendor、images、`pm clear`、分区、tracefs 常驻探针。
6. 源码树改后**必须还原**：`cp` 回原文件，`sha256sum` = `536c1287…`，`git status --porcelain` 与开工时**逐行相同**（开工先存一份）。
7. **不要** git commit / 不要改 `TASKS/*`、`INDEX.md`、`PITFALLS/*`（父代理收口）。

## 执行顺序（每步落文件到 `out/limbus-bootimage-r30-20261206/`）

```
D=out/limbus-bootimage-r30-20261206
00-pregate-resolve-activity.txt       # 改前前置门
01-binaries-before.txt                # root: sha256sum /usr/bin/droidloom-supervisor /usr/bin/droidloomd
02-getprop-baseline.txt               # adb: getprop | sort；单独记 ro.bootimage.build.fingerprint（应空）
03-hkr-listing-before.txt             # 最新 5 个 .hkr
04-src-state-before.txt               # sha256sum development.rs；git -C build/droidloom-54-src status --porcelain
05-baseline-launch.txt / 06-hkr-baseline.txt    # 一次基线 launch（判据链有效性）
10-edit.diff                          # 改动 hunk（只 1 个）
11-build.log / 12-build-sha.txt       # OUT=$PWD/$D bash scripts/droidloom-supervisor-repro.sh --build
                                      #   ！该脚本 --build 末尾会跑 check()，sha 不等于期望 ⇒ rc=1，这是**预期**，
                                      #   以 $D/build/droidloom-supervisor 存在 + 11-build.log 末尾 Finished 为准
13-abidiff.tsv                        # 实验件 vs baseline：文件大小、.text/.rodata、nm --defined-only 计数、
                                      #   strings 新串（grep -c 'ro.bootimage.build.fingerprint' 应为 1，
                                      #   其余新串逐条解释）
14-device-backup.txt                  # root: mkdir /root/droidloom-bootimage-backup-20261206; cp/install 备份 + sha
15-deploy.txt                         # scp 到 /tmp → install -m755 → systemctl --user stop/start → 轮询 ready（≤300 s）
16-getprop-after.txt / 17-getprop-diff.txt      # 键真生效判据（非空且 == ro.build.fingerprint）
18-pregate-resolve-activity-after.txt
20-judge-launch.txt / 21-hkr-after.txt          # 判据 launch：task 号、kill 行时间戳、每秒 pidof 至 t+70、新 .hkr 三判据
30-rollback-deploy.txt / 31-getprop-rollback.txt / 32-rollback-verify.txt
33-negative-control-launch.txt / 34-hkr-negative-control.txt
40-src-restore.txt / 41-final-state.txt         # 源码 sha 回 536c1287…；git status 同开工；设备 --failed=0；
                                                #   droidloomctl status ready；droidloomd 未动 = 2f44f1b0…
```

launch/judge 骨架（与 r28 同法，直接复用）：

```sh
adb_(){ timeout -k 5 120 ssh elden "adb -s 10.177.0.2:5555 $*"; }
root_(){ timeout -k 5 180 ssh elden-root "$@"; }
user_(){ timeout -k 5 180 ssh elden "$@"; }
T0=$(date -u '+%s.%N'); user_ "droidloomctl launch $PKG"
for i in $(seq 1 70); do p=$(adb_ shell pidof $PKG 2>/dev/null | tr -d '\r'); [ -z "$p" ] && break; sleep 1; done
adb_ shell logcat -d -s AppSealing | tr -d '\r' | grep 'Kill Process'
HK=$(root_ "ls -t $HKR_DIR/*.hkr | grep -v '\.so\.hkr$' | head -1" | tr -d '\r')
root_ "cat '$HK'" | tr '|' '\n' | grep -E 'createdTime|Root_Detection|ErrCode|hackingDetectedTimeFromLaunch|Emulator_Detection'
```

## 判据（报告 § 结论表逐格填数）

| 项 | 阳性（= 找到判据） | 阴性（= 该键不是判据） |
|---|---|---|
| `.hkr Root_Detection` | 0 | 1 |
| `.hkr ErrCode` | ≠ 20059（或无） | 20059 |
| `E AppSealing: Kill Process` 计数 | 0 | >0 且 `[20059]` |
| 存活 | >60 s（t+70 pidof 非空；`grim` 出画面更好） | <5 s 被杀 |
| `getprop ro.bootimage.build.fingerprint` | 非空 = `ro.build.fingerprint`（**必须**，否则 INVALID） | — |

另必做：**阴性对照**（回滚后再 launch 一次仍 20059）⇒ 证明不是环境坏掉造成的假阴性。

## 交付

- `reports/limbus-singlekey-bootimage-r30-20261206.md`：结论先行（阳性/阴性/INVALID 三选一）、
  判定链读数表、改前/改后/回滚 getprop 差异（列「可见键变化数」）、ABI 差分摘要（证明只差一个键）、
  回滚逐字节证明、时间线（锁窗）、边界与残余混淆、`T57 下一动作` 一行建议。
- `patches-userland/droidloom-single-key-bootimage-20261206/0001-ro-bootimage-build-fingerprint.patch` + `README.md`（含回滚命令）。
- `out/limbus-bootimage-r30-20261206/drive.sh`（整笔可复跑，含 trap）。
- `out/limbus-bootimage-r30-20261206/lock-window.txt`（锁窗起止）。

## 验收（`gate.sh --lane b`）

- `05/06` 基线与 `20/21` 判据件齐全，`21-hkr-after.txt` 含 `Root_Detection`/`ErrCode`；
- `17-getprop-diff.txt` 明确显示该键由空变非空（且只该键 [+其派生] 变化）或明确 INVALID；
- `32-rollback-verify.txt` 含 `0f175d5c…`；`41-final-state.txt` 含 `Android is ready` 与 `--failed` 0；
- `40-src-restore.txt` 含 `536c1287…`；
- 报告存在且含 `判据`/`结论` 段；`patches-userland/…/0001-*.patch` 存在。
