# #933 atouch（uinput 虚拟触屏）在 droidloom cell 内**不可用**：cell 既无 `/dev/uinput` 也无 `/dev/input`

**背景（2026-12-14，T134 ⑤ 触控手势单变量）**：技能 `atouch-touch-testing` 的落点是「`adb shell` 可用 + shell 在
`uhid` 组 ⇒ 在**设备侧**注册一台 uinput 虚拟触摸屏」。想把它用到 droidloom 的 Android cell 上时**整条前提不成立**。

**读数**

| 检验 | 命令（经 `ssh root@192.168.7.1` 再 `adb -s 10.177.0.2:5555`） | 读数 |
|---|---|---|
| cell 有没有 input 设备节点 | `adb shell 'ls /dev/input'` | **空/不存在**（`/dev` 里没有 `input` 目录） |
| cell 有没有 uinput/uhid 节点 | `adb shell 'ls -l /dev/uinput /dev/uhid'` | **两个都 No such file** |
| 能否自己造节点 | `adb shell 'mknod /data/local/tmp/x c 10 223'` | **`Operation not permitted`**（shell 是 uid 2000，无 CAP_MKNOD） |
| shell 组里有 uhid 算不算过 | `adb shell id` | `…3001(uhid)…` **有，但没用**：uhid 组只对 `/dev/uhid` 组权限有意义，而该节点在 cell 里根本不存在 |
| 宿主侧有没有这些节点 | `ssh … ls -l /dev/uinput /dev/uhid` | `uinput crw-rw----+ root input`、`uhid crw------- root root`（**都在宿主**，不在 cell） |

**为什么（设计，不是 bug）**：droidloom 的 cell `/dev` 是 private tmpfs，`/dev/input` 是**空的只读 tmpfs**
（`docs/contracts/runtime-layout-v1.md`「`/dev/input` | empty private tmpfs; host owns physical input」），
输入走「synthetic Host Keyboard + targeted input protocol」，**不用 evdev 节点**；`/dev/uinput` 也没投影进去。

**判据/纪律**

- **不要在 cell 里试 atouch / 任何 uinput 方案**（`atouch up` 会在推二进制/开 `/dev/uinput` 那一步失败；
  `atouchd.c:154` 是 `open("/dev/uinput", O_RDWR)`）。写脚本前先跑上面三行读数，别按「Android 10+ 普遍有 uhid」推断。
- cell 内**唯一可用的触摸注入 = `adb shell input tap/swipe/hold`**（InputFlinger 注入）。它到应用是真 MotionEvent，
  但**不经过**内核触摸驱动 ⇒ 汇报时必须写清是「输入派发」这一层，不能说成「真手指/内核触摸路径」。
- 宿主侧的 atouch 变体（本轮 `scripts/host-touch-play.py`）能造虚拟触屏，但那台设备**到不了 Android**（见 `#932`）。
- 相关：`#932`（宿主虚拟触屏到不了 Android）、`#760`（虚拟触屏能点不触手势）、`#927`/`#929`（同类「先核前提再建判据」）。

**指针**：`scripts/t134-reset-repro.sh`（`touch` 模式）· `reports/t134-reset-repro-20261214.md` §7 ·
`~/android-testkit/device/atouchd.c:154` · droidloom `docs/contracts/runtime-layout-v1.md`（`/dev/input` 空 tmpfs 行）
