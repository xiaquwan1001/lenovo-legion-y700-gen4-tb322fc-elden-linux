# phosh `main` 交叉编/回归环境跑通 + T53 补丁零回归（2026-11-29 无人值守轮）

## 结论

2026-11-28 记的「上游 `main` 构建/回归在本机不可复现」**已解决**。用 sid arm64 sysroot 交叉编，
`main@726bf75` 全量 `ninja` 975/975 通过、`meson test` **45 OK / 2 env-FAIL / 0 SKIP**；
把 T53 的 `upstream-main/0001-rotation-manager-reclaim…-main.diff` 打进同一树后重编+复测，**同值 45/2 ⇒ 补丁零回归**。
⇒ T53「MR 前仍需回归测试」环境门 **UNBLOCKED**，残余只剩真机跑 main 件 + 开 issue/MR（需真机/投递窗口）。

## 关键发现（第一版草稿漏了 ⇒ 会假绿）

cross file 写了 `needs_exe_wrapper = true` 却**没定义 `exe_wrapper`** 时，meson 把**所有目标机测试判
`SKIP`（exit status 77）**：第一轮看到「37 SKIP / 9 OK」看似全过，其实一条 mv 测试都没跑。
补 `exe_wrapper = rootfs/tools/qemu-aarch64-sid.sh`（`QEMU_LD_PREFIX=$ELDEN_SID_SYSROOT exec qemu-aarch64`）
后才真跑，OK 数 9→45。

## 实测数据（`/tmp/phosh-src/phosh` @ `726bf75 Merge branch 'audio-manager'`）

| 步骤 | 结果 |
|---|---|
| `meson setup _b_main … -Dtests=false`（sid cross file + native file） | rc=0，324 targets |
| `ninja -j8` | 718/718；`src/phosh` = ELF ARM aarch64 |
| `meson setup _b_test … -Dtests=true` | rc=0 |
| `ninja -j8` | 975/975（含 47 测试二进制） |
| `meson test -j1`（xvfb） | **45 OK / 2 FAIL / 0 SKIP** |
| 打 `upstream-main/0001` 后 `ninja` + `meson test -j1` | **45 OK / 2 FAIL / 0 SKIP**（零回归） |

2 个 FAIL 都是环境缺失、非补丁问题、诚实计数：
1. `tools - phosh:check-deprecated-ui-props` exit 127 —— 宿主无 `xmlstarlet`（装它要 root）；
2. `unit - phosh:camera-manager` SIGABRT —— `Failed to create PipeWire context`（本机无 PipeWire runtime）。

> 并行 `-j4` 实测撞到一次 `cannot open display :99`（共享 Xvfb 竞态，`notification-content` 单跑 3/3 通过）⇒ 要权威数字用 `-j1`。

## 入仓件（2026-11-29）

- `rootfs/cross-aarch64-phosh-main.ini`（补 `exe_wrapper` 行）
- `rootfs/tools/qemu-aarch64-sid.sh`（新增，目标机测试 wrapper）
- `rootfs/native-phosh-main-sid.ini`、`rootfs/tools/{sid-arm64-tool,cc-aarch64-sid}.sh`（前一轮已入仓）
- 复现命令与判据：`patches-userland/phosh-reclaim-20261128/BUILD.md` §8

## 判据（门）

`ninja` 全绿 + `meson test` SKIP 数 = 0 且 FAIL 仅限上述 2 个环境缺失项。反例：漏 `exe_wrapper` 时 SKIP=37。
