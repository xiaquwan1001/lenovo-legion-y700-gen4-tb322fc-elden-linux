# T83 · A 类「零成本 3 件」真上机（第六十轮 lane F，2026-12-08）

> **结论一句话**：3 件里 **2 件换上游件后被 TZ 拒绝（`-22` EINVAL，GPU 与 iris 双双失效，phosh 会话整轮起不来）⇒ 已回滚并复核复原**；
> 第 3 件（`skl_hda_dsp_generic-tplg.bin`）被脚本 dpkg 守卫 **SKIP**。**本轮达成 0/3**，但拿到的是一条硬结论：
> **上游 test-key 签的 `gen80000_zap.mbn` / `vpu35_p4_s7.mbn` 本机 TZ 不接受** —— 先前报告 §3.2/§7-1 的 `[未证]` 现在变成 `[实测]` **否定**。
>
> **边界（本轮实际遵守）**：不外发、不 `git commit`、不写分区/槽位、不 `pm clear`/重装、不改设备配置（唯一设备写 = 3 个 `/lib/firmware` 件的换装+回滚 + 脚本自建的备份目录）；
> 设备侧每条命令都经 `scripts/device-ctl`（内部 `timeout -k` + device-lock）。adb 侧 `MDX5T…`（P40pro，他人机）零操作。
>
> **证据等级**：`[实测]` = 本轮命令输出（贴在下文）；`[文件]` = 引本仓文件:行；`[推断]` = 推理；`[未证]` = 明确缺证据。

---

## 1. 三件是哪些（路径 / 上游来源 / sha 表位置）

件表真源 = `scripts/firmware-swap-a-class.sh:56-62` 的 `a_class_table()`；候选件与 sha 清单 = `reports/artifacts/t83/`。

| # | 设备路径（`/lib/firmware/`） | size | 设备 sha256（改前） | 上游来源 | 上游 size / sha256 |
|---|---|---|---|---|---|
| 1 | `qcom/vpu/vpu35_p4.mbn` | 2392776 | `9f6352d526f39bc3f25b6d670ba9f4a18ebd9dea57e043683b70a301e22ee6c7` | `linux-firmware:qcom/vpu/vpu35_p4_s7.mbn`（`WHENCE` 的 `Link: qcom/vpu/vpu35_p4.mbn -> vpu35_p4_s7.mbn`） | 2409160 / `26c92bd0e62a131e487431cf63a1b50fee83d8f7094f04df4dfbc523881ce0fc` |
| 2 | `qcom/sm8750/gen80000_zap.mbn` | 12088 | `8cf4191428da972095df365f1d3b171f45bbed806d6c0f3310cfc4dee00e04ae` | `linux-firmware:qcom/sm8750/gen80000_zap.mbn`（同路径） | 12088 / `0e3ae03f7dd3170621e7b231802639535410bbc2a1c3ba0829c15ab4cf3996cf` |
| 3 | `skl_hda_dsp_generic-tplg.bin` | 67152 | `9db7ccea4edb16bebff53ea4c99d953ec862db951fb6f2ec90c3e81ee6083bab` | **无上游件**（`plain/` = 404）；来源 = Debian `alsa-topology-conf 1.2.5.1-3` 包文件 ⇒ 动作只有「移除/quarantine」 | — |

sha 表位置三处一致（脚本件表 / `reports/artifacts/t83/SHA256SUMS.txt` / `reports/artifacts/t83/README.md`），本轮 `sha256sum -c` 复核：

```
$ cd reports/artifacts/t83 && sha256sum -c SHA256SUMS.txt
vpu35_p4_s7.mbn: OK
gen80000_zap.mbn: OK
```

**候选件在盘状态的一次说明（本轮操作）**：仓内 `vpu35_p4_s7.mbn` 只有 `.zst` 压缩件（`reports/artifacts/t83/vpu35_p4_s7.mbn.zst`），`--check` 需要未压缩件，故本轮从 `.zst` 还原：

```
$ zstd -dc reports/artifacts/t83/vpu35_p4_s7.mbn.zst > reports/artifacts/t83/vpu35_p4_s7.mbn
$ sha256sum reports/artifacts/t83/vpu35_p4_s7.mbn
26c92bd0e62a131e487431cf63a1b50fee83d8f7094f04df4dfbc523881ce0fc   （= 件表登记值，且 size 2409160 相符）
```

该 `.mbn` 落在 `.gitignore:186` 的 `reports/artifacts/**` 排除面内（`git check-ignore` 已复核），**不入库**、`git status` 无该文件。

---

## 2. 开跑前：设备现态与冲突检查

```
$ timeout -k 10 60 scripts/device-ctl who
本机平板（TB322FC/elden）
  ssh 目标 : root@192.168.7.1（USB-NCM；不通先 sudo scripts/ncm-host-up.sh）
  状态     : 在线（Linux）  内核=7.3.6-debug-vk189-suspend-ga6726a2def8f  host=elden
adb 侧（⚠ 这些都不是本机平板，禁止任何写操作）
  MDX5T20730009849  device  = P40pro（他人机）
  emulator-5554 / emulator-5556 = 模拟器
```

冲突检查（任务给的 `scripts/device-ctl ps 'python3|droidloom|stress'` 口径 + 逐名复核）：

```
$ scripts/device-ctl ps 'python3|droidloom|stress'
device-ctl: 无进程精确匹配 'python3|droidloom|stress'（rc=1）      ← ps 用 grep -x（字面精确名），带 | 的模式必然不命中
$ for p in python3 droidloom stress glmark2 kmscube apt dpkg; do scripts/device-ctl ps "$p"; done
python3 rc=0（2 个） / droidloom rc=1 / stress rc=1 / glmark2 rc=1 / kmscube rc=1 / apt rc=1 / dpkg rc=1
$ scripts/device-ctl ssh 'ps -eo pid=,comm=,args= | grep -E "python3|droidloom|stress" | grep -v grep'
    2695 elden-unblank   /usr/bin/python3 /usr/local/bin/elden-unblank
    2713 conf2-session.p /usr/bin/python3 /usr/share/kysdk/kysdk-base/conf2-session.py
   2173 unshare ... /usr/bin/droidloom-supervisor development-enter --spec /etc/droidloom/cell.json
   …（droidloomctl / droidloom-* / android.hardware.*-service.droidloom 等，共 15 行）
$ scripts/device-ctl ssh 'who; ps -eo pid=,comm=,args= | grep -E "sshd|scp|kbuild|make|gst-launch|v4l2-ctl|firmware-swap|firmware-audit" | grep -v grep'
root     sshd  2026-12-08 09:09 (192.168.7.9)            ← 只有本 lane 自己的会话
 1284 sshd / 370274 sshd-session: root [postauth] / 370295 sshd-session: root@notty
```

判定：**无并发 lane**。`python3` 命中是常驻的 `elden-unblank` / `conf2-session.py`；`droidloom` 是本设备**常驻 Android 兼容运行时**（不是 lane）。无编译/压测/其它固件脚本在跑。

---

## 3. 基线取证（改前，`[实测]`）

### 3.1 原件留存（回滚第二保险，脚本备份之外）

```
$ for p in ...; do scripts/device-ctl get "/lib/firmware/$dev" "/tmp/fw-before/$name"; done
get: /tmp/fw-before/vpu35_p4.mbn                  sha=9f6352d526f39bc3f25b6d670ba9f4a18ebd9dea57e043683b70a301e22ee6c7 size=2392776
get: /tmp/fw-before/gen80000_zap.mbn              sha=8cf4191428da972095df365f1d3b171f45bbed806d6c0f3310cfc4dee00e04ae size=12088
get: /tmp/fw-before/skl_hda_dsp_generic-tplg.bin  sha=9db7ccea4edb16bebff53ea4c99d953ec862db951fb6f2ec90c3e81ee6083bab size=67152
```

（`device-ctl get` 自身做两侧 sha256 校验；宿主 `sha256sum /tmp/fw-before/*` 与上表逐字相同。）

### 3.2 功能面绿基线（改前，boot_id `838755cd-7121-46fb-a456-985dca4c7332`，uptime 10:01）

```
== boot_id: 838755cd-7121-46fb-a456-985dca4c7332
== gpu: /sys/class/drm/card0  /sys/class/drm/renderD128  （gpu_busy_percent 不存在，本核没这节点）
== drm nodes: by-path card0 renderD128
== iris/v4l2:
Iris Decoder (platform:aa00000.video-codec:de):  /dev/video17
Iris Encoder (platform:aa00000.video-codec:en):  /dev/video18
== zap/adreno dmesg:
[   10.024340] msm_dpu ... [drm:adreno_request_fw] loaded qcom/gen80000_sqe.fw from new location
[   10.024935] msm_dpu ... [drm:adreno_request_fw] loaded qcom/gen80000_gmu.bin from new location
[   10.025104] msm_dpu ... [drm:adreno_request_fw] loaded qcom/gen80000_aqe.fw from new location
[   10.027485] [drm] Loaded GMU firmware v5.1.25
== asound: 0 [LenovoY700Gen4 ]: sm8750 - Lenovo-Y700-Gen4     cardlines=2
== wifi: wlan0 UP 02:00:82:b2:f8:3a <...UP,LOWER_UP>   fw_version 0x100effff ... WLAN.GNG.1.0-03869-QCAGNGSWPL_V1.0_V2.0_SILICONZ-1.108007.3.112099.4
== bt: hci0 BD Address 22:22:62:9C:97:58  UP RUNNING   "QCA setup on UART is completed"×1
== touch: novatek-nvt36xxx-spi spi0.0: firmware boot-ready asserted / firmware version 1a.01
== input: /dev/input/event0..8（9 个）
== dmesg err/crit/alert/emerg 行数: 129（主要是 ueventd chown 噪声）
== gpu 可复跑判据 eglinfo:
$ su -s /bin/sh xuqianhui1001 -c "XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 eglinfo -B"
GBM platform: ... OpenGL core profile renderer: Adreno (TM) 830v1 ... OpenGL ES 3.2
（Adreno 命中 3 行，存 out/t83-r60/eglinfo-before.txt）
== compositor: phoc=1 phosh=1
```

---

## 4. 脚本改前读数（照抄，`[实测]`）

### 4.1 `--check`

```
$ bash scripts/firmware-swap-a-class.sh --check
PATH(/lib/firmware)                VERDICT          dev_size  cand_size dev_sha / cand_sha
---------------------------------  ---------------  --------  --------  ----------------
qcom/vpu/vpu35_p4.mbn              replace          2392776   2409160   9f6352d526f39bc3f25b6d670ba9f4a18ebd9dea57e043683b70a301e22ee6c7 / 26c92bd0e62a131e487431cf63a1b50fee83d8f7094f04df4dfbc523881ce0fc
qcom/sm8750/gen80000_zap.mbn       replace          12088     12088     8cf4191428da972095df365f1d3b171f45bbed806d6c0f3310cfc4dee00e04ae / 0e3ae03f7dd3170621e7b231802639535410bbc2a1c3ba0829c15ab4cf3996cf
skl_hda_dsp_generic-tplg.bin       remove-candidate 67152     -         9db7ccea4edb16bebff53ea4c99d953ec862db951fb6f2ec90c3e81ee6083bab  [dpkg: alsa-topology-conf: /usr/lib/firmware/skl_hda_dsp_generic-tplg.bin]
RC=0
```

### 4.2 `--selftest`

```
$ bash scripts/firmware-swap-a-class.sh --selftest
--- 正例 1：--check 三类 verdict          → same / replace / remove-candidate 全中，rc=0
--- 正例 2：--apply --yes                → 落位 sha == 候选、备份在、same 件未动、ledger 有记录、quarantine 到位
--- 正例 3：幂等                         → 二次 check 全 same、plan 为空
--- 正例 4：--rollback --yes              → 回滚后 == 原件、quarantine 件搬回
--- 负例 1：候选件 sha 与登记值不符       → 报 ERROR-candidate，check rc=1，apply 拒绝 rc=1
--- 负例 2：候选件缺失                   → rc=1
[ ok ] SELFTEST PASS
RC=0
```

---

## 5. 真 `--apply`（`[实测]`）

先 dry-run 复核计划，再 `--yes`：

```
$ bash scripts/firmware-swap-a-class.sh --apply            # dry-run
  qcom/vpu/vpu35_p4.mbn              replace     before=9f6352d5…e6c7 after=26c92bd0…e0fc
  qcom/sm8750/gen80000_zap.mbn       replace     before=8cf41914…e04ae after=0e3ae03f…96cf
  skl_hda_dsp_generic-tplg.bin       quarantine  before=9db7ccea…3bab after=-
[info] dry-run：未动设备。真执行加 --yes
RC=0

$ bash scripts/firmware-swap-a-class.sh --apply --yes
[info] == qcom/vpu/vpu35_p4.mbn（replace）
[ ok ] qcom/vpu/vpu35_p4.mbn：备份 OK → /root/fw-backup-20261201/qcom/vpu/vpu35_p4.mbn（9f6352d5…e6c7）
[ ok ] qcom/vpu/vpu35_p4.mbn：replace 完成（before=9f6352d5…e6c7 after=26c92bd0…e0fc）
[info] == qcom/sm8750/gen80000_zap.mbn（replace）
[ ok ] qcom/sm8750/gen80000_zap.mbn：备份 OK → /root/fw-backup-20261201/qcom/sm8750/gen80000_zap.mbn（8cf41914…e04ae）
[ ok ] qcom/sm8750/gen80000_zap.mbn：replace 完成（before=8cf41914…e04ae after=0e3ae03f…96cf）
[info] == skl_hda_dsp_generic-tplg.bin（quarantine）
[ ok ] skl_hda_dsp_generic-tplg.bin：备份 OK → /root/fw-backup-20261201/skl_hda_dsp_generic-tplg.bin（9db7ccea…3bab）
[warn] skl_hda_dsp_generic-tplg.bin：SKIP（dpkg 拥有：alsa-topology-conf: /usr/lib/firmware/skl_hda_dsp_generic-tplg.bin）——搬走会破坏包完整性，建议只从「不可分发 blob」账里剔除；真要移除加 FW_ALLOW_DPKG_REMOVE=1 并配 dpkg-divert
[ ok ] apply 完成：按报告 §4 四步判据验收；不满意立即 --rollback --yes
RC=0
```

### 5.1 sha 对照表（唯一判据 = 设备侧 sha，不是「命令没报错」）

设备侧读数（独立于脚本，直接用 `device-ctl ssh sha256sum` 再取一次）：

```
$ scripts/device-ctl ssh 'sha256sum /lib/firmware/qcom/vpu/vpu35_p4.mbn /lib/firmware/qcom/sm8750/gen80000_zap.mbn /lib/firmware/skl_hda_dsp_generic-tplg.bin; stat -c "%s %a %U:%G %n" ...'
26c92bd0e62a131e487431cf63a1b50fee83d8f7094f04df4dfbc523881ce0fc  /lib/firmware/qcom/vpu/vpu35_p4.mbn
0e3ae03f7dd3170621e7b231802639535410bbc2a1c3ba0829c15ab4cf3996cf  /lib/firmware/qcom/sm8750/gen80000_zap.mbn
9db7ccea4edb16bebff53ea4c99d953ec862db951fb6f2ec90c3e81ee6083bab  /lib/firmware/skl_hda_dsp_generic-tplg.bin
2409160 644 root:root /lib/firmware/qcom/vpu/vpu35_p4.mbn
12088 644 root:root /lib/firmware/qcom/sm8750/gen80000_zap.mbn
$ scripts/device-ctl ssh 'cat /root/fw-backup-20261201/ledger.tsv' | tail -2
qcom/vpu/vpu35_p4.mbn    9f6352d5…e6c7  26c92bd0…e0fc  20261208T011052Z  replace
qcom/sm8750/gen80000_zap.mbn  8cf41914…e04ae  0e3ae03f…96cf  20261208T011052Z  replace
```

| # | 设备路径 | 改前（设备） | 上游候选（件表） | apply 后（设备） | 结论 |
|---|---|---|---|---|---|
| 1 | `qcom/vpu/vpu35_p4.mbn` | `9f6352d5…e6c7`（2392776） | `26c92bd0…e0fc`（2409160） | **`26c92bd0…e0fc`（2409160）** | 字节换装成功，sha/size 与上游候选逐字一致 |
| 2 | `qcom/sm8750/gen80000_zap.mbn` | `8cf41914…e04ae`（12088） | `0e3ae03f…96cf`（12088） | **`0e3ae03f…96cf`（12088）** | 同上 |
| 3 | `skl_hda_dsp_generic-tplg.bin` | `9db7ccea…3bab`（67152） | 无 | `9db7ccea…3bab`（67152，**未动**） | **SKIP**（dpkg 守卫；脚本仍把文件 `cp -a` 进备份目录，但没搬走原件、ledger 无该件记录） |

---

## 6. 功能面判据（每件一条可复跑命令 + 原始输出行）

生效方式：三件都在 probe 时一次性 `request_firmware`，**必须重启才生效** ⇒ 本轮执行**计划内重启 #1**：

```
$ scripts/device-ctl ssh 'reboot'
$ scripts/device-ctl wait-ssh 240
ssh up（98s，root@192.168.7.1）
新 boot_id = 6b2a79d2-a7bf-46dc-9e33-9bbc6d910de4（旧 = 838755cd-7121-46fb-a456-985dca4c7332）
```

### 6.1 件 2 `gen80000_zap.mbn`（GPU/zap 是它唯一的判定面）→ **FAIL**

```
$ scripts/device-ctl ssh 'dmesg | grep -iE "zap|adreno|gmu" | tail -12'
[   20.411328] adreno 3d00000.gpu: error -22 initializing firmware qcom/sm8750/gen80000_zap.mbn
[   20.411375] msm_dpu ae01000.display-controller: [drm:adreno_load_gpu] *ERROR* gpu hw init failed: -22
[   20.421459] platform 3d37000.gmu: [drm:a6xx_gmu_set_oob] *ERROR* Timeout waiting for GMU OOB set GPU_SET: 0x0
[   20.429492] adreno 3d00000.gpu: error -22 initializing firmware qcom/sm8750/gen80000_zap.mbn
…（同一 -22 重试 4 轮，见 out/t83-r60/post-apply-boot.txt）

$ scripts/device-ctl ssh 'su -s /bin/sh xuqianhui1001 -c "XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 eglinfo -B"'
MESA: error: get_param:235: get-param failed! -6 (No such device or address)
MESA: error: fd_pipe_new2:34: allocation failed        ← 改前同一命令输出 Adreno (TM) 830v1 ×3
```

计数对照（同一口径，`journalctl -b <N> -k | grep -c`）：

| boot | `error -22 initializing firmware` | `gpu hw init failed` | `Loaded GMU firmware` |
|---|---|---|---|
| -2 = 改前基线 `838755cd…` | **0** | **0** | 1 |
| -1 = 换装后 `6b2a79d2…` | **177** | **136** | 1（GMU 二进制本身能读，`zap` 段被 TZ 拒） |
| 0 = 回滚后 `b459a9c4…` | **0** | **0** | 1 |

→ **判据 FAIL**：zap 件换了上游 test-key 版本后，TZ 在 `zap` shader 认证阶段返回 `-22`，GPU hw init 失败、Adreno 不可用。

### 6.2 件 1 `vpu35_p4.mbn`（iris 是它唯一的判定面）→ **FAIL**

```
$ scripts/device-ctl ssh 'dmesg | grep -iE "iris|video-codec|vpu" | tail -20'
[   20.038112] qcom-iris aa00000.video-codec: error -22 initializing firmware qcom/vpu/vpu35_p4.mbn
[   20.038155] qcom-iris aa00000.video-codec: firmware download failed
[   20.038806] qcom-iris aa00000.video-codec: core init failed
…（多次重试同型）

$ scripts/device-ctl ssh 'v4l2-ctl -d /dev/video17 --list-formats-out'
Failed to open /dev/video17: Cannot allocate memory      ← 改前同一命令输出 H264/HEVC/VP90/AV01 四种格式
$ scripts/device-ctl ssh 'dmesg | grep -iE "video-codec" | grep -icE "bound|probe"'
0
```

→ **判据 FAIL**：iris 固件认证失败（同 `-22`），编解码面不可用。

### 6.3 件 3 `skl_hda_dsp_generic-tplg.bin` → **SKIP（不适用判定）**

脚本按设计不搬走 dpkg 拥有件（见 §5 `[warn]` 行），设备文件 sha 改前改后同为 `9db7ccea…3bab`。
「功能面」这条在本机**无判据可跑**（本核 `CONFIG_SND_HDA_INTEL is not set`、无 Intel ASoC ⇒ 无请求方；见
`archive/20261219-reports-old/t83-a-class-firmware-swap-20261201.md` §2.4）。故该项记 **SKIP，不算 PASS**；它的落地形态只能是「账务剔除」，不是「文件移除」。

### 6.4 回归护栏（与这 3 件无关、但换装后必须仍绿）→ 换装 boot 里 **phosh 会话整轮起不来**

```
$ scripts/device-ctl ssh 'ps -eo comm | grep -cx phoc'  → 0     （改前 = 1）
$ scripts/device-ctl ssh 'ps -eo comm | grep -cx phosh' → 0     （改前 = 1）
$ scripts/device-ctl ssh 'journalctl -b -1 | grep -c "Started wayvnc.service"' → 25
$ scripts/device-ctl ssh 'journalctl -b -2 | grep -c "Started wayvnc.service"' → 1
$ scripts/device-ctl ssh 'journalctl -b 0  | grep -c "Started wayvnc.service"' → 1
```

附带面在本 boot 里仍绿（说明失败是**静默降级**而非整机崩）：WiFi `wlan0 UP` + `fw_version …WLAN.GNG.1.0-03869…`；BT `hci0 UP RUNNING` + `QCA setup on UART is completed`；
声卡 `cardlines=2`；触屏 `novatek … boot-ready asserted / firmware version 1a.01`；`dmesg --level=err` 行数 129 → 595（增量与上述 -22 重试同源）。

→ 按「任一红即回滚」的硬规则（本任务步骤 6 + 2026-12-01 报告 §5 步 4），**立即回滚**。

---

## 7. 回滚（`[实测]`）

### 7.1 先看脚本 `--rollback` 的计划（dry-run），发现 ledger 里有一条**非本轮**的旧记录

```
$ bash scripts/firmware-swap-a-class.sh --rollback
[info] ledger（/root/fw-backup-20261201/ledger.tsv）：
  haptic  awinic/y700-gen4-haptic.bin  6413c0c0…cff3  7f81d4b1…4440  20261201T125843Z  apply
  qcom/vpu/vpu35_p4.mbn        9f6352d5…e6c7  26c92bd0…e0fc  20261208T011052Z  replace
  qcom/sm8750/gen80000_zap.mbn 8cf41914…e04ae  0e3ae03f…96cf  20261208T011052Z  replace
RC=0
```

设备现态核对：`sha256sum /lib/firmware/awinic/y700-gen4-haptic.bin` = `7f81d4b1…4440`（= 2026-12-01 haptic 窗口**apply 后**的值）。
⇒ 直接 `--rollback --yes` 会把这件也**倒回 2026-12-01 的厂商原件**（`6413c0c0…cff3`），属**越出本 lane 范围的设备配置改动**。
故本轮**只对本 lane 的两行做定向回滚**（任务允许「或手工 put 回原件」），haptic 一行**不动**，并在结论里留下这条工具的既有缺陷（§10 风险 1）。

### 7.2 定向回滚命令原文（原子落位：同目录 `.new` → `install -m 644` → `chown` → `mv -f`）

```
$ scripts/device-ctl ssh 'set -e
for rel in qcom/vpu/vpu35_p4.mbn qcom/sm8750/gen80000_zap.mbn; do
  install -m 644 "/root/fw-backup-20261201/$rel" "/lib/firmware/$rel.new"
  chown root:root "/lib/firmware/$rel.new"
  mv -f "/lib/firmware/$rel.new" "/lib/firmware/$rel"
  echo "restored $rel -> $(sha256sum "/lib/firmware/$rel" | cut -d" " -f1)"
done'
restored qcom/vpu/vpu35_p4.mbn -> 9f6352d526f39bc3f25b6d670ba9f4a18ebd9dea57e043683b70a301e22ee6c7
restored qcom/sm8750/gen80000_zap.mbn -> 8cf4191428da972095df365f1d3b171f45bbed806d6c0f3310cfc4dee00e04ae
```

回滚后独立复核（第二次读数 + 脚本 `--check` + 宿主留档原件三方对照）：

```
$ scripts/device-ctl ssh 'sha256sum /lib/firmware/qcom/vpu/vpu35_p4.mbn /lib/firmware/qcom/sm8750/gen80000_zap.mbn /lib/firmware/skl_hda_dsp_generic-tplg.bin /lib/firmware/awinic/y700-gen4-haptic.bin; stat -c "%s %a %U:%G %n" ...'
9f6352d526f39bc3f25b6d670ba9f4a18ebd9dea57e043683b70a301e22ee6c7  /lib/firmware/qcom/vpu/vpu35_p4.mbn
8cf4191428da972095df365f1d3b171f45bbed806d6c0f3310cfc4dee00e04ae  /lib/firmware/qcom/sm8750/gen80000_zap.mbn
9db7ccea4edb16bebff53ea4c99d953ec862db951fb6f2ec90c3e81ee6083bab  /lib/firmware/skl_hda_dsp_generic-tplg.bin
7f81d4b16e5b5a0c473b8c6abbd6fef6fb463f614b5b311796f81211a3f74440  /lib/firmware/awinic/y700-gen4-haptic.bin   ← 未动
2392776 644 root:root /lib/firmware/qcom/vpu/vpu35_p4.mbn
12088 644 root:root /lib/firmware/qcom/sm8750/gen80000_zap.mbn

$ sha256sum /tmp/fw-before/*        （宿主留档原件，改前取出）
9f6352d5…e6c7  vpu35_p4.mbn      8cf41914…e04ae  gen80000_zap.mbn     9db7ccea…3bab  skl_hda_dsp_generic-tplg.bin

$ bash scripts/firmware-swap-a-class.sh --check
qcom/vpu/vpu35_p4.mbn              replace          2392776   2409160   9f6352d5…e6c7 / 26c92bd0…e0fc
qcom/sm8750/gen80000_zap.mbn       replace          12088     12088     8cf41914…e04ae / 0e3ae03f…96cf
skl_hda_dsp_generic-tplg.bin       remove-candidate 67152     -         9db7ccea…3bab  [dpkg: …]
RC=0
```

⇒ 三件（含未动的第 3 件）**设备 sha 全部 == 改前基线**；`--check` 回到「两 replace + 一 remove-candidate」，与开跑前逐字相同。

### 7.3 回滚后复核功能面（计划内重启 #2，`[实测]`）

```
$ scripts/device-ctl ssh 'reboot'; scripts/device-ctl wait-ssh 240
ssh up（8s 一次为 probe 命中旧连接，随后按 boot_id 复核；最终 0s，root@192.168.7.1）
新 boot_id = b459a9c4-a39a-4ab8-b210-c2ec66d54994，uptime 2 min（= 真重启过）
```

| 面 | 回滚后读数 | 结论 |
|---|---|---|
| GPU | `Loaded GMU firmware v5.1.25`；`error -22 initializing firmware` 计数 **0**；`gpu hw init failed` 计数 **0**；`eglinfo -B` → `Adreno (TM) 830v1` / `OpenGL ES 3.2` | 复原 |
| iris/VPU | `Iris Decoder /dev/video17`、`Iris Encoder /dev/video18`；`v4l2-ctl -d /dev/video17 --list-formats-out` → `H264 / HEVC / VP90 / AV01` | 复原 |
| 桌面 | `phoc=1 phosh=1`；`Started wayvnc.service` 计数 = 1 | 复原 |
| 声卡 | `cardlines=2`（`LenovoY700Gen4`） | 复原 |
| WiFi | `wlan0 UP`；`fw_version 0x100effff … WLAN.GNG.1.0-03869…` | 复原 |
| BT | `hci0 BD Address 22:22:62:9C:97:58  UP RUNNING`；`QCA setup on UART is completed`×1 | 复原 |
| 触屏 | `novatek-nvt36xxx-spi … boot-ready asserted` / `firmware version 1a.01` | 复原 |
| 输入 | `/dev/input/event*` 9 个 | 复原 |
| 系统 | `systemctl --failed` 空；`dmesg --level=err,crit,alert,emerg` 行数 64（同 uptime 口径下不高于基线） | 复原 |
| 容器 | `ps -eo comm | grep -cE "^droidloom"` = 8（droidloomctl / .droidloom.home 等在） | 复原 |

---

## 8. 结论（逐件，不许含糊）

| # | 件 | 换装后 sha 是否等于上游候选 | 功能面判据 | 最终判定 | 设备终态 |
|---|---|---|---|---|---|
| 1 | `qcom/vpu/vpu35_p4.mbn` | 是（`26c92bd0…e0fc`） | iris `error -22 initializing firmware` + `firmware download failed`，`/dev/video17` 打不开 | **FAIL**（TZ 拒 test-key 件） | 已回滚到 `9f6352d5…e6c7` |
| 2 | `qcom/sm8750/gen80000_zap.mbn` | 是（`0e3ae03f…96cf`） | `adreno … error -22 initializing firmware`、`gpu hw init failed: -22`、eglinfo 无设备 | **FAIL**（同） | 已回滚到 `8cf41914…e04ae` |
| 3 | `skl_hda_dsp_generic-tplg.bin` | 不适用（无候选） | 无请求方、无判据可跑 | **SKIP**（脚本 dpkg 守卫，未动文件） | 未动（`9db7ccea…3bab`） |

**净收益**：T83 台账里这两件的 `replaceability` 语义**已被实测定死** —— 「可分发（上游有件）成立，**可直接换不成立**」：
本机 TZ（熔丝受信根 = Lenovo/Elden attestation 链）不接受 QC SecTools test-key 签的 zap/VPU 件。
纸面预测（2026-12-01 报告 §3.2 `[推断]`）**被上机证实**。今后这两件**不应再列入「零成本可替换」**，只能留「可分发」这一条收益。

---

## 9. 边界声明

- **本轮不外发**：没有邮件/MR/PR/issue，没有 `git push`，没有 `git commit`。
- **本轮不写分区/槽位**：没碰 GPT/ABL/boot/debugfs，没 `fastboot`/`dd`/`flash`，没 `pm clear`/重装，没写 `versions/firmware-manifest.tsv`（本轮两件判 FAIL，台账不应改）。
- **设备侧唯一写**：`/lib/firmware/{qcom/vpu/vpu35_p4.mbn, qcom/sm8750/gen80000_zap.mbn}` 的换装与回滚（+ 脚本自建 `/root/fw-backup-20261201/`：两件原件、`ledger.tsv` 两行、以及第 3 件的一份冗余 `cp -a` 副本——**第 3 件原件未搬走**）。
- **adb 侧**：`MDX5T…`（P40pro 他人机）全程零操作。
- 两次重启都是计划内（换装生效 1 次 + 回滚复原验证 1 次），最终设备处于回滚后的绿基线。

---

## 10. 残留风险 / 未证 / 工具缺陷

1. **`scripts/firmware-swap-a-class.sh --rollback --yes` 目前会连旧记录一起回滚**：`/root/fw-backup-20261201/ledger.tsv` 里 2026-12-01 的 haptic 行与本轮的 qcom 行同文件，脚本 `do_rollback()` 只按 ledger 全表倒序复原、没有「按时间窗/按批次」筛选 ⇒ 直接跑会把 haptic 从 `7f81d4b1…4440` 倒回 `6413c0c0…cff3`。本轮据此改为定向手工回滚（§7.2）。
   修法（**本轮未改脚本**，属下一轮）：ledger 加 `batch` 列或 `--since <UTC>` 过滤。
2. **apply boot 的 `dmesg` 已随重启丢失**（`/tmp` 是 tmpfs，`/tmp/r60-dmesg-post-apply.txt` 在重启 #2 后不存在）。补偿 = 从持久化 journal 取 `journalctl -b -1 -k`（1600 行，存 `out/t83-r60/journal-boot-apply-kernel.log`）；计数对照见 §6.1。教训：**取证要在重启前 `get` 回宿主**。
3. **`[未证]` 本机 TZ 拒绝的确切原因**：只能观测到 `PAS`/`qcom_scm` 返回 `-22`（`-EINVAL`），宿主侧看不到 TZ 内部判据（熔丝/证书链/镜像元数据三者皆可能）。若要坐实，需 TZ 侧日志或高通工具，本轮无此能力。
4. **`vpu35_p4.mbn` 的版本落差未单独验证**：上游是 `vfw-3.5:rel0040`、设备是 `rel0030`；本轮是「签链」这一条先失败，故「rel0040 内容本身是否可用」仍 `[未证]`（要用 Lenovo 签的 rel0040 才能判，本机没有）。
5. **`skl_hda_dsp_generic-tplg.bin` 建议维持不动**：其「可替换」只成立在账务层（发行版包、非厂商 blob、本机零请求）；文件层移除需要 `dpkg-divert` + `apt-mark hold`，收益（67 KB）为负。
6. **候选件在盘形态**：`reports/artifacts/t83/vpu35_p4_s7.mbn` 本轮由 `.zst` 还原后留在盘上（gitignored、2.4 MB）。若要求仓内只留 `.zst`，删除即可，`--check` 会退化为 `ERROR-candidate`（诚实报错，不会误换）。

## 11. 本轮改动清单

| 文件/对象 | 性质 |
|---|---|
| `reports/t83-a-class-device-r60-20261208.md`（新） | 本报告 |
| `reports/artifacts/t83/vpu35_p4_s7.mbn`（新，gitignored，2409160 B） | 由仓内 `.zst` 还原的上游候选件（sha 复核 = 件表登记值） |
| `out/t83-r60/{baseline-before,sha-after-apply,post-apply-boot,post-apply-functional,rollback-dryrun,rollback-manual,sha-after-rollback,post-rollback-boot}.txt`、`eglinfo-before.txt`、`journal-boot-apply-kernel.log`（新，gitignored 原始日志） | 本轮原始读数 |
| `/tmp/fw-before/{vpu35_p4.mbn,gen80000_zap.mbn,skl_hda_dsp_generic-tplg.bin}`（宿主临时） | 改前原件留档（回滚第二保险） |
| 设备 `/lib/firmware/qcom/vpu/vpu35_p4.mbn`、`/lib/firmware/qcom/sm8750/gen80000_zap.mbn` | **换装后已回滚**，终态 sha == 改前 |
| 设备 `/root/fw-backup-20261201/` | 脚本自建：两件原件 + ledger 两行 + 第 3 件冗余副本 |
| `scripts/firmware-swap-a-class.sh` | **未改**（缺陷记 §10-1，留下一轮） |
| `versions/firmware-manifest.tsv` | **未改** |
