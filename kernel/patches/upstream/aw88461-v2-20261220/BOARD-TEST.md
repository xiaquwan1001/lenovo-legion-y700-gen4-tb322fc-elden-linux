# v2 上机播放回归 —— 操作单 + 实测（2026-12-12）

> 目的：补上 `README.md` §2 的 G11（唯一阻塞），把 cover 里 `TODO(board)` 换成真读数。
> 背景：设备上的 `aw88461` 是 **builtin**（`/sys/bus/i2c/devices/9-0034/driver → aw88461`，`lsmod` 无该模块），
> 所以不能走模块快环，必须换核 + `fastboot boot` 零写盘启动。

## 1 备料做法（可复现）

| 件 | 做法 | 读数 |
|---|---|---|
| 测试树 | `~/elden-cache/trees/active/aw88461-v2-lts74`（= 在机内核同源 `lts-74` @ `06781135f`，7.4.0-rc6；测试提交 = `6200ea2b7b49`）。**测完已删工作树（释放 3.2 GB）**，提交保留在 `~/elden-cache/wt/lts-74` 的 ref **`test/aw88461-v2-board-20261212`** | `git -C ~/elden-cache/wt/lts-74 log -1 test/aw88461-v2-board-20261212` |
| 代码替换 | 用 v2 的 `sound/soc/codecs/aw88461.c` **整文件替换**（在机树里该文件是 `elden 0008/13` 的变体，blob `73f37c25` ≠ 上游 v3 的 `13144a6b` ⇒ 不能 `git am`），binding 走 `git apply 0001`（rc=0） | `git apply --check` rc=0 |
| 编译 | 先 `W=1` 对象（rc=0，无告警），再 `KDIR=<测试树> bash -c '. scripts/env-build.sh && kbuild Image.gz dtbs'`（自动 build-slot） | rc=0 |
| UTS | **不设 `LOCALVERSION`**；因 `CONFIG_LOCALVERSION_AUTO=y`，UTS 尾部是测试提交 `-g6200ea2b7b49`（与在机核 UTS 不同 ⇒ `=m` 模块不加载；音频栈全是 builtin，不影响本项） | — |

产物身份（镜像已删，留 manifest 字段作记录）：

```
version=vk-aw88461v2
image_sha256=052a909417111fbd0e9f4d4c1c7f3bac1bbd13b68a0e03e78de1018f7e5e71ac
kernel_release=7.4.0-rc6-debug-vk189-suspend-g6200ea2b7b49
kernel_payload_sha256=9f92d6a752a89b1e2cff9ad0571c25125821dc89e06f87590e535b54798f246c
dtb_packed_sha256=bccb6541121a0dfb196b005789daaaa2d52356c78914a0d8e9193004c95770d1
ramdisk=out/ramdisk-vk181-working.cpio.gz
```

## 2 启动（零写盘）

```bash
cd ~/y700-elden
VERSION=vk-aw88461v2 KDIR=$HOME/elden-cache/trees/active/aw88461-v2-lts74 \
  RAMDISK=out/ramdisk-vk181-working.cpio.gz bash scripts/build-boot.sh
ssh root@192.168.7.1 'sync; systemctl reboot --reboot-argument=bootloader'   # 软路径进 fastboot（~20 s）
fastboot -s HA2EXB0E boot out/boot-elden-vk-aw88461v2.img                    # HA2EXB0E = 本机 elden_prc_wifi
```
回程 = 设备内 `sync; systemctl reboot`（`fastboot boot` 不写盘，原 boot 槽全程未动）。

## 3 实测读数（2026-12-12 09:08–09:15 CST，本机 TB322FC）

| # | 判据 | 读数 |
|---|---|---|
| 1 | `uname -v` | `#2 SMP PREEMPT Sat Dec 12 09:07:21 CST 2026`（本轮构建） |
| 2 | probe | `aw88461 9-0034: supply dvdd not found, using dummy regulator` + 同句 `9-0037`；**无**错误 |
| 3 | 绑定 | `/sys/bus/i2c/devices/9-0034/driver → …/drivers/aw88461` |
| 4 | 冷路径 `aplay -D hw:0,0`（-34 dBFS 测试音） | **rc=0**；播放中 `9-0034`：`SYSST(0x01)=0x0311`、`SYSCTRL(0x04)=0x7240`、`I2SCTRL1(0x06)=0x2408`（I2SSR 低半字节 `8` = 48 kHz） |
| 5 | 热路径（第二遍） | **rc=0**，寄存器同上 |
| 6 | 结束后 | `SYSST=0x0100`、`SYSCTRL=0xd343`（回 profile 空闲态） |
| 7 | dmesg | 无 `start failure` / `PLL lock failed` / `amplifier fault` / `underrun` |
| 8 | 声量 | 首次测试用了满幅正弦，用户要求后改用 **-34 dBFS**（`/tmp/tone-quiet.wav`，峰值 655） | 

`dvdd` 那句是本轮关键：`devm_regulator_get_enable()`（非 optional）在 DT 没写轨时拿 dummy regulator 继续 probe，
旧 `_optional` 写法此处会 `-ENODEV` 失败 —— 与 cover 里写的一致。

## 3.1 与提交件的差异（2026-12-12 12:1x 补）

本次上机用的 `aw88461.c` 是 v2 原件（`stop()` 静音等待 **5 ms**、PLL 等锁上限 **20 ms**）。
用户复核后 0007 改回“只命名”：提交件是 **10 ms / 100 ms**。差异只有一处更长的静音等待与一个更宽的轮询上限，
控制流不变；**未为此重跑上机**（上表读数属于 5 ms 构建，提交件并未声称是同一二进制）。

## 4 未做 / 观察

- **无 RSTN 的板本机没有** ⇒ cover 只写「跑过的」，未声称验证无 RSTN 硬件。
- **suspend → 唤醒后播放**没做：唤醒要人按电源键（物理动作），且该项不是本系列改动的判据。
- **观察（非本系列回归）**：`aw88461` 的 mixer 音量控制 `PCM Playback Volume` 在 `amixer -c 0` 里
  **在机原核与测试核上都不出现**（两侧同判）；两台功放的 DAPM widget 都在、播放能起。
  属独立问题（可能与该 machine driver 的 ASoC 组件/控制注册路径有关），已记 `README.md` §4，留作单独排查。
- **收口注意（踩过）**：`build-boot.sh` 会在 `out/` 落 `dtbo-dummy.img`（4 KB 无载荷桩）与 `boot-elden.img`
  （无版本号别名）。这两个文件会让 `scripts/vk-identity.py --check` 报「身份表过期」——`dtbo-dummy` 会让扫描
  出现两行相同的 `(no-payload)`，集合相同而 sorted 列表不等 ⇒ 假红。**收尾时删掉 `out/dtbo-dummy.img`**，
  无版本号别名可留（`(unversioned)` 行本就不参与比对）。
