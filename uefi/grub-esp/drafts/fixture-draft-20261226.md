# UEFI/GRUB 双系统菜单夹具草案（QEMU 预演轨 + 真机 HIL 轨，2026-12-26）

> 性质：**host-only 草案**。本轮未碰设备（无 ssh/adb/fastboot/device-ctl）、未改既有脚本/报告、未 git add/commit/push；
> 仅新建本草案文件。状态口径沿用仓内四词：**已上机 / 未上机 / 未证实 / 未解**；所有 HIL 用例显式标 **HIL 未执行**。
> 上游依据：`device/reports/fixture-test-platform-plan-20261226.md`（下称 PLAN-F）、
> `device/reports/human-device-batches-20261226.md` 批次 4（下称 BATCH4）、
> `uefi/reports/uefi-dual-boot-survey-20261225.md`（下称 SURVEY）、
> `device/scripts/qemu-full-chain-smoke.sh`（下称 SMOKE）、`uefi/README.md`、`uefi/grub-esp/scripts/`。

---

## 0. 结论（数字先行）

- **两条轨，不要混成一条判据**：
  1. **QEMU 预演轨（L2，纯主机、可全自动）**：把 SMOKE 扩成 QMP 自动化——`send-key up/down/ret` 驱动 GRUB 菜单、
     `screendump` 存 PNG 判「菜单出现/高亮移动」、串口日志判「选 Linux 项后 `Linux version`/`efi: EFI v`/`Run /init` + cmdline 唯一令牌」。
     **能证明**：GRUB 菜单 cfg 语法、菜单项选择逻辑、GRUB→EFI-stub→Image→initrd/init→cmdline 唯一令牌全链。
     **不能证明**：Mu UEFI/ABL/BDS、LUN4 `vendor_boot_b` ESP 枚举、UFS/显示/物理按键、dtbo overlay。
  2. **真机 HIL 轨（L3，需设备窗口 + HIL 件，当前全部 HIL 未执行）**：Mu UEFI p69 台阶/信标 → GRUB 菜单 → 物理按键选 Linux 项，
     USB HID 键盘或继电器/舵机按键 + USB 摄像头/HDMI 采集 + OCR；同时读回分区/BCB sha、cmdline、`uname`、无 `broken padding`。
- **本轮主机侧只读复核（未上机）**：本机 `qemu-system-aarch64` = **10.2.1**、AAVMF 固件 `/usr/share/qemu-efi-aarch64/QEMU_EFI.fd` 在、
  `socat`/`python3`/`jq`/PIL 13.0.0/ImageMagick `compare`/`tesseract` 均在。实测 QMP schema：
  - `send-key` 参数 = `{"keys":[{"type":"qcode","data":"down"}],"hold-time":50}`（`ret`/`up`/`down`/`esc` 为 QKeyCode）；
  - `screendump` 参数 = `{"filename":"…png","format":"png"}`（支持 `ppm|png`）；
  - 在 `-display none -device ramfb` 下 `screendump` 返回 `{}` 且落 PNG（实测 1569 B 非空），`send-key` 返回 `{}`。
- **任务拆分落点**：P0 主机脚本落 `uefi/grub-esp/scripts/`（QMP 客户端/菜单夹具/HIL 编排）+ 扩展 `device/scripts/qemu-full-chain-smoke.sh`；
  P1 设备窗口 HIL 用例复用 `device/scripts/{device-lock.sh,device-ctl,slot-switch.sh,lib-fastboot.sh}`；P2 接 PLAN-F 待建共享 runner。

---

## 1. 现有基线与被测面（只读事实）

### 1.1 SMOKE（`device/scripts/qemu-full-chain-smoke.sh`）现状

- 配方：`-M virt,acpi=off -cpu cortex-a72 -m 2048 -smp 4 -bios $BIOS -drive file=$W/esp.img,format=raw,if=virtio -display none -device ramfb -serial file:$W/serial.log -monitor unix:$W/mon.sock,server,nowait`；
  工作区 `/tmp/qfc`（`--keep` 保留）；`BOOT_WAIT` 默认 150 s；单轮 ≈30–40 s（TCG）。
- 菜单：当前 `menu.cfg` 只有 **1 个** `menuentry "qemu-smoke"`，`set timeout=2`，无 QMP 交互、无 screendump、无「高亮移动」断言。
- 判据（4 条）：J1 `Linux version`；J2 `efi: EFI v`；J3 `Run /init as init process`；J4 `Console: switching to colour`。
- 关键约束（脚本头注，均要继承）：ESP 必须真 `mkfs.vfat` + pyfatfs 灌镜像（禁 `-drive fat:rw:` vvfat）；`-M virt` 必须 `acpi=off`；
  内核阶段必须 `-device ramfb`；GRUB cfg 必须 `search --no-floppy --file --set=root /boot/Image`；
  GRUB 造件走 `uefi/grub-esp/scripts/grub-arm64-standalone.sh`（`MODULES` 含 gfxterm/font/all_video/efi_gop，`GRUB_FONT_SIZE=40`）。

### 1.2 真机侧关键事实（SURVEY / BATCH4，全部**未上机**或历史证据）

- 设备写盘路线（SURVEY §4，未执行）：`boot_b` 全程不动；`recovery_b` ← p69（`38202e12…`，67 MB header v2）；
  `vendor_boot_b` ← 含 `EFI/BOOT/BOOTAA64.EFI` 的 4K 扇区 FAT32 ESP；`misc` 头 4 KiB 写 BCB `boot-recovery`（sha `8698abf4…`）触发；
  清 BCB（4K 全 0，sha `ad7facb2…`）普通重启回 ABL 直启 `boot_b`。
- Mu UEFI p69 有 PrePi **3×25 s 台阶停留（~75 s 正常）**；Linux 关机慢（#954，~91 s，软重启/回 fastboot 预算 ≥180–240 s）。
- 真机按键：进 fastboot = 音量下+电源；GRUB 菜单 = **音量上/下移动、电源键确认**（SURVEY §0/§4.7）。
- cmdline 令牌（SURVEY P0-3 建议）：`elden_bootmenu=grub`、`elden_grub_token=20261225`；ABL 直启 cmdline 无此令牌、含 `androidboot.slot_suffix=_b`。
- 基线 sha（SURVEY §5.2）：`boot_b` `d7265948…e46b41`；`misc` 头 4K 清态 `ad7facb2…`；`dtbo_b` `dee38066…`（首 4B`!=d7b7ab1e`）；
  `dtbo_a` `45f51790…`；`recovery_b` `dfaf3dde…`（TWRP 备份）；`vendor_boot_b` `9202b2f4…`（空 ESP）；`vbmeta_b` `906e6922…`。
- **不得横移**：11-16 成功是 `boot_a` flashed/RAM 形态 + LUN0 ESP；本方案是 `recovery_b` 形态 + LUN4 `vendor_boot_b` ESP，
  Mu UEFI 是否进 BDS/枚举 LUN4 FAT32、失败是否扣 retry/回 a 全部 **未证实**（SURVEY §3.2 E / §6-8）。

---

## 2. QEMU 预演轨（L2，纯主机，可全自动）

### 2.1 设计决策（本草案选定，待评审）

1. **不改默认行为**：SMOKE 默认路径（无 `--menu-qmp`）保持 4 条判据原样；新增 `--menu-qmp` 模式 + `--artifacts DIR` + `--menu-cfg FILE`
   + `--timeout N`，避免破坏历史复现。
2. **菜单夹具 3 项**（`uefi/grub-esp/scripts/grub-menu-qemu.cfg`，与设备形状同构但 console 用 `ttyAMA0`）：
   - 项 0 `Elden Linux (GRUB menu arm, default)`：`elden_bootmenu=grub elden_grub_token=20261225`（**唯一令牌**）；
   - 项 1 `NEG: wrong menu entry`：同 cmdline 但 `elden_grub_token=WRONG_ENTRY_20261226`（**阴性对照：错项**）；
   - 项 2 `reboot`：**阴性对照：错项/不进 Linux**（选中后串口不得出现 `Linux version`）。
   - `set timeout=30`（交互臂留足 QMP 操作时间）；「不按键超时」阴性臂用 `--timeout 5` 覆盖（`sed` 改 `set timeout=`），
     另用 `set default=0` 证明超时选默认项。
3. **「菜单出现」判据 = screendump 非空白**：GRUB gfxterm 输出在图形控制台（ramfb），**串口不保证有 GRUB banner**（SMOKE 现状只查内核串口），
   所以菜单就绪只能靠截屏判：轮询 `screendump`（每 1 s，上限 45 s），当 PNG 非黑像素占比 > 0.5% 且连续两帧字节数稳定 ⇒ 菜单就绪。
4. **「高亮移动」判据 = 两帧 PNG 像素差**：`AE(menu-00, menu-01) ≥ 200`（down 后高亮条移动产生成片像素变化），
   且 `AE(menu-00, menu-02) ≤ max(50, AE(menu-00,menu-01)/4)`（再按 up 回原位）。用 ImageMagick `compare -metric AE`（本机已有）或 PIL 纯算；
   光标闪烁容忍阈值写在断言输出里，避免假红。
5. **串口断言**：选 Linux 项后 4 条 J1–J4 全绿 + `Kernel command line:` 行含 `elden_grub_token=20261225` **恰好 1 次** 且含 `elden_bootmenu=grub`；
   阴性臂断言 `WRONG_ENTRY_20261226` 出现且 `elden_grub_token=20261225` 不出现。
6. **QMP 通道**：新增 `-qmp unix:$W/qmp.sock,server=on,wait=off`（与现有 `-monitor` 并存或替掉；QMP 为 JSON 一行一条）；
   客户端 `uefi/grub-esp/scripts/qmp-send.py`（最小 python3 unix-socket 客户端，无三方依赖），全量命令/回复落 `qmp-transcript.jsonl`。

### 2.2 可执行 QMP 交互（命令与产物路径）

**产物目录**（每次运行新建，UTC 时间戳）：
`uefi/reports/artifacts/uefi-grub-qemu-20261226-<UTC>/`：
`menu.cfg`、`serial.log`、`qmp-transcript.jsonl`、`qemu-stdout.log`、
`menu-00.png`（初始菜单）、`menu-01.png`（down 后）、`menu-02.png`（up 后）、`menu-03.png`（down+ret 前/选后可选）、
`diff-00-01.txt`、`diff-00-02.txt`、`negative-wrong-entry/serial.log`、`negative-timeout/serial.log`、
`serial-assert.txt`、`summary.txt`（PASS/FAIL/BLOCKED + 类型 L2）。

**QMP 客户端（`uefi/grub-esp/scripts/qmp-send.py` 拟新增，P0 落盘）**：

```python
#!/usr/bin/env python3
# qmp-send.py — 最小 QMP 客户端（unix socket；一行一 JSON；写 transcript）
# usage: qmp-send.py --sock PATH --transcript FILE --wait-ready
#        qmp-send.py --sock PATH --cmd '{"execute":"send-key","arguments":{...}}'
import argparse, json, socket, sys, time

def connect(path, tries=100):
    for _ in range(tries):
        try:
            s = socket.socket(socket.AF_UNIX); s.connect(path)
            f = s.makefile("rw")
            greeting = json.loads(f.readline())   # 先读 QMP greeting
            return s, f, greeting
        except OSError:
            time.sleep(0.1)
    raise SystemExit(f"qmp: 连不上 {path}")

def call(f, obj, tr):
    f.write(json.dumps(obj) + "\n"); f.flush()
    line = f.readline()
    if not line:
        raise SystemExit("qmp: 对端关闭")
    tr.write(line); tr.flush()
    return json.loads(line)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sock", required=True)
    ap.add_argument("--transcript", default="/dev/null")
    ap.add_argument("--cmd")          # 单条命令 JSON；缺省则只做 capabilities 握手
    a = ap.parse_args()
    s, f, greeting = connect(a.sock)
    tr = open(a.transcript, "w")
    tr.write(json.dumps(greeting) + "\n")
    r = call(f, {"execute": "qmp_capabilities"}, tr)
    if r.get("error"):
        sys.exit(f"qmp capabilities error: {r}")
    if a.cmd:
        r = call(f, json.loads(a.cmd), tr)
        if r.get("error"):
            sys.exit(f"qmp error: {r}")
    tr.close(); s.close()

if __name__ == "__main__":
    main()
```

**启动（扩 SMOKE 后等价命令；`W=/tmp/qfc-grubmenu-<ts>`）**：

```sh
qemu-system-aarch64 -M virt,acpi=off -cpu cortex-a72 -m 2048 -smp 4 \
  -bios /usr/share/qemu-efi-aarch64/QEMU_EFI.fd \
  -drive file=$W/esp.img,format=raw,if=virtio \
  -display none -device ramfb -serial file:$W/serial.log \
  -qmp unix:$W/qmp.sock,server=on,wait=off \
  >"$W/qemu-stdout.log" 2>&1 &
QPID=$!
```

**菜单就绪检测 + screendump + 按键（可执行序列）**：

```sh
# 1) 等 qmp.sock，握手由 qmp-send.py 内含
# 2) 轮询 screendump 判「菜单出现」（非黑像素占比；就绪后落 menu-00.png）
python3 - "$W" "$ART" <<'PY'
import json, socket, sys, time, os
from PIL import Image
W, ART = sys.argv[1], sys.argv[2]
def conn():
    for _ in range(150):
        try:
            s = socket.socket(socket.AF_UNIX); s.connect(os.path.join(W, "qmp.sock"))
            f = s.makefile("rw"); json.loads(f.readline()); return s, f
        except OSError: time.sleep(0.1)
    raise SystemExit("qmp connect timeout")
s, f = conn()
tr = open(os.path.join(ART, "qmp-transcript.jsonl"), "w")
def qmp(obj):
    f.write(json.dumps(obj) + "\n"); f.flush()
    line = f.readline(); tr.write(line); tr.flush()
    r = json.loads(line)
    if r.get("error"): raise SystemExit(f"qmp error {r}")
    return r
qmp({"execute": "qmp_capabilities"})
def shot(name):
    p = os.path.join(ART, name)
    qmp({"execute": "screendump", "arguments": {"filename": p, "format": "png"}})
    return p
def nonblack_ratio(p):
    im = Image.open(p).convert("RGB")
    px = list(im.getdata()); nb = sum(1 for r,g,b in px if r+g+b > 30)
    return nb / len(px), os.path.getsize(p)
# 菜单就绪：非黑占比 > 0.5% 且连续两帧稳定
prev = None; ready = False
for i in range(45):
    p = shot("poll.png")
    ratio, size = nonblack_ratio(p)
    if ratio > 0.005 and prev == (ratio, size): ready = True; break
    prev = (ratio, size); time.sleep(1)
if not ready: raise SystemExit("menu not detected within 45s (screendump blank/unstable)")
os.replace(os.path.join(ART, "poll.png"), os.path.join(ART, "menu-00.png"))
# down → 截 menu-01
qmp({"execute": "send-key", "arguments": {"keys": [{"type": "qcode", "data": "down"}], "hold-time": 50}})
time.sleep(0.4); shot("menu-01.png")
# up → 截 menu-02（回原位）
qmp({"execute": "send-key", "arguments": {"keys": [{"type": "qcode", "data": "up"}], "hold-time": 50}})
time.sleep(0.4); shot("menu-02.png")
# 正臂：ret 选默认项 0（Linux）；错项臂另起一次运行用 down+ret（项 1）
qmp({"execute": "send-key", "arguments": {"keys": [{"type": "qcode", "data": "ret"}], "hold-time": 50}})
tr.close()
PY

# 3) 高亮移动断言（ImageMagick AE；本机实测可用）
compare -metric AE "$ART/menu-00.png" "$ART/menu-01.png" null: 2>"$ART/diff-00-01.txt" || true
compare -metric AE "$ART/menu-00.png" "$ART/menu-02.png" null: 2>"$ART/diff-00-02.txt" || true
# 断言：diff-00-01 ≥ 200 且 diff-00-02 ≤ max(50, AE01/4)

# 4) 选 Linux 项后串口断言（默认臂：直接 ret；正臂与阴性臂分开跑）
grep -aq "Linux version"                "$ART/serial.log" && echo PASS J1
grep -aq "efi: EFI v"                   "$ART/serial.log" && echo PASS J2
grep -aq "Run /init as init process"    "$ART/serial.log" && echo PASS J3
grep -aq "Console: switching to colour" "$ART/serial.log" && echo PASS J4
grep -a "Kernel command line:" "$ART/serial.log" | tee "$ART/serial-assert.txt"
```

> 注：上面第 2) 段是**正臂**（`down`→`up`→`ret` 选默认项 0），「阴性臂」拆成独立 QEMU 运行
> （`--arm positive` / `--arm wrong-entry` / `--arm timeout-no-key` / `--arm reboot-no-linux`），每次独立产物子目录，互不污染串口日志。
> 正臂：`down+up+ret`；阴性臂 A：`down+ret`（项 1 错令牌）；
> 阴性臂 B：不按键 + `set timeout=5`（自动选默认项）；阴性臂 C：`down+down+ret`（项 2 reboot，串口不得有 `Linux version`）。

**退出清理**：杀掉 QEMU（`kill $QPID; wait $QPID`）；`--keep` 时保留 `$W`；断言无遗留 qemu 进程（宿主侧 `ps -eo comm | grep -cx qemu-system-aar`=0，不用 pgrep）。

### 2.3 QEMU 轨用例表（阳性判据 / 阴性对照 / 恢复）

| id | 臂 | 输入 | 阳性判据 | 阴性对照 | 恢复/落盘 | 状态 |
|---|---|---|---|---|---|---|
| Q-1 | 菜单出现 | 启动，等 screendump 就绪（≤45 s） | `menu-00.png` 非黑占比 >0.5%，稳定两帧 | 空/黑屏或超时：判 FAIL（不得当 PASS）；记录 poll 序列 | PNG + qmp transcript 落 `ART` | 未执行（草案） |
| Q-2 | 高亮移动 | `send-key down` → 截 `menu-01`；`send-key up` → 截 `menu-02` | `AE(00,01) ≥ 200` 且 `AE(00,02) ≤ max(50, AE01/4)` | 不按键静置 1 s 两次截屏（`AE < 50`）作阈值基线 | 三张 PNG + diff 文本 | 未执行（草案） |
| Q-3 | 选 Linux 项 | `send-key ret`（默认项 0）或 `down+up+ret` | 串口 J1 `Linux version`、J2 `efi: EFI v`、J3 `Run /init as init process`、J4 `Console: switching to colour` 全绿；`Kernel command line:` 含 `elden_bootmenu=grub` 且 `elden_grub_token=20261225` **恰好 1 次** | 错项臂 Q-4、reboot 臂 Q-6 必须不满足本判据 | `serial.log` + `serial-assert.txt` | 未执行（草案） |
| Q-4 | 阴性：错项 | `send-key down+ret`（项 1） | 串口出现 `elden_grub_token=WRONG_ENTRY_20261226` 且 **不含** `elden_grub_token=20261225`；J1–J3 仍可出现但令牌判据必须是错项 | 与 Q-3 令牌互斥（判据判别力证据） | `negative-wrong-entry/serial.log` | 未执行（草案） |
| Q-5 | 阴性：不按键超时 | 不按键，`set timeout=5`，`set default=0` | 自动启默认项 → 令牌 `20261225`（证明超时/默认项）+ `boot_id` 类比物（QEMU 无可比，仅串口） | 若 timeout 不生效（无 Linux 行）判 FAIL 并记录 | `negative-timeout/serial.log` | 未执行（草案） |
| Q-6 | 阴性：reboot 项/超时无 Linux | `down+down+ret`（项 2 reboot）或 60 s 内无 `Linux version` | 串口 **不得**出现 `Linux version`；判「阴性对照成立」（不是 FAIL 的红，是「该路径确实不启 Linux」） | 与 Q-3 对照：正臂必须有 `Linux version` | `negative-reboot/serial.log` | 未执行（草案） |
| Q-7 | 串口日志完整/可复现 | 同 Q-3 连跑 2 次 | 两次均 PASS 且令牌出现次数=1；`serial.log` 含启动耗时 | 单次样本不作稳定性结论 | 两轮 `ART-<i>/` | 未执行（草案） |

**QEMU 轨不做**：不写设备、不触发 device-lock（纯主机）、不 call `device-ctl`/`fastboot`/`adb`/`ssh`；只写 `/tmp` 工作区 + `uefi/reports/artifacts/…/<UTC>/`。
**QEMU 绿 ≠ 设备绿**：报告必须写「L2 通过，HIL 未执行」，不得写「UEFI 双系统已验证」。

---

## 3. 真机 HIL 轨（L3，需设备窗口 + HIL 件；**HIL 未执行 / 未上机**）

> **状态标签：全部 H 用例 = 未上机、HIL 未执行。** 本节只定义夹具与判据；无设备写、无按键、无拍照在本轮发生。

### 3.1 不可仿真面（QEMU/L2 结构上证明不了）

1. Mu UEFI p69 PrePi 3×25 s 台阶停留/显示信标与面板点亮（1904×3040 DSI）；
2. ABL 读 `misc` 头 4 KiB BCB → 选 `recovery_<active_slot>`；`active=a` 时打 `recovery_a` 而非 `recovery_b`；
3. Mu UEFI BDS 枚举 LUN4 `vendor_boot_b` 的 4K 扇区 FAT32 ESP 并读 `EFI/BOOT/BOOTAA64.EFI`（SURVEY 明标「未证实」）；
4. UFS 槽属性/retry/自动回落；`dtbo_b` overlay 是否被跳过；EFI-stub 交接后 `/sys/firmware/efi` 是否有 runtime；
5. 物理按键（音量上/下、电源）与真屏显示时序（Linux 关机 ~91 s、GRUB 菜单可读性）。

### 3.2 HIL 最小硬件件与主备选（选型）

| 面 | 主选 | 备选/实验 | 风险/未知 |
|---|---|---|---|
| 按键（音量上/下、电源） | **继电器/舵机（或电磁铁压头）** 按平板物理键；主机 GPIO/串口驱动 | USB HID 键盘 / Pico HID 直插 | Mu UEFI 是否枚举 USB HID **未证实**；GRUB standalone 默认 `MODULES` 未含 USB 键盘模块 ⇒ **主选物理按键**，HID 仅作对照实验 |
| 屏幕观察 | USB 摄像头对准屏幕 + 图像预处理（ImageMagick）+ `tesseract` OCR | HDMI/USB‑C DP 采集卡（设备 DP 输出未证实）；人工拍照兜底 | 反光/失焦/刷新；OCR 置信度阈值 + 人工复核（L4）兜底 |
| 按键时序 | 脚本持 device-lock + HIL 状态机（按下/释放/等待） | 人工按键（记 L4） | HIL 夹具也要纳入 lock，不与人抢设备 |

本机工具（只读核验）：`tesseract`、`convert`/`magick`、`compare` 均在；USB 摄像头/继电器/舵机硬件**未到货/未验证**。

### 3.3 HIL 用例表（阳性判据 / 阴性对照 / 恢复读回 / 标注）

| id | 步骤（概览） | 阳性判据 | 阴性对照 | 恢复读回 | 需设备窗口 | 状态 |
|---|---|---|---|---|---|---|
| H-1 | 写 BCB 后 `sync; reboot`，盯屏 | ≤240 s 内屏上出现 Mu UEFI 输出/信标（p69 台阶约 75 s 属设计），随后出现 GRUB 菜单（gfxterm，可读） | 黑屏/直接回 Android/直接进 fastboot/无菜单 >240 s ⇒ 停（不连发重试）；OCR 无文字 ⇒ FAIL 记录 | 清 BCB 读回 `misc` 头 4K `ad7facb2…`；`qbootctl -a`/`current-slot` 读回 | 是 | **HIL 未执行 / 未上机** |
| H-2 | 菜单高亮移动 + 确认 | 物理按音量下/上：OCR/像素差证明高亮行变化（同 Q-2 思路）；按电源确认选中 Linux 项；菜单屏可读（照片/OCR） | 不按键 → `timeout` 自动选默认项（Q-5 真机版）；按错项（如 `reboot`）→ 不进 Linux | 菜单/照片落 `screen-photos/`；BCB 仍 `8698abf4…` 至清 | 是 | **HIL 未执行 / 未上机** |
| H-3 | 选 Linux 项后启动验证 | 串口/SSH 起来：`/proc/cmdline` 含 `elden_bootmenu=grub` + `elden_grub_token=20261225`（唯一令牌，**恰好 1 次**）；`uname -r` = vk212；`/` 挂载 `LABEL=linux`；`boot_id` 与写 BCB 前不同；dmesg 无 `broken padding` / `no cpio magic`；SSH 通 | 无令牌 = 没走 GRUB；`broken padding`/`no cpio magic` = GRUB→initrd 交接失败 (#659)；黑屏 = `earlycon=efifb/fbcon` 或 Mu 显示问题；均停 + 保现场 | 见 H-5/H-6 恢复读回 | 是 | **HIL 未执行 / 未上机** |
| H-4 | 清 BCB → 日常路径回归 | 清 `misc` 4K 全 0 → 普通重启 → ABL 直启 `boot_b`：`/proc/cmdline` **无** GRUB 令牌、含 `androidboot.slot_suffix=_b`；`uname -r` vk212；`qbootctl -a`=`_b`；`boot_id` 变化；`boot_b` sha `d7265948…` | 若仍有 GRUB 令牌 ⇒ misc 未清/打错分区；若起不来 ⇒ 停，读槽属性/清 BCB | `misc` 头 4K `ad7facb2…`；`boot_b` `d726…`；`dtbo_b`/`dtbo_a`；GPT 双表 sha | 是 | **HIL 未执行 / 未上机** |
| H-5 | 阴性：错项/超时/无按键 | 错项臂（项 `reboot` 或实验项）→ 不得出现 Linux 令牌；不按键臂 → 超时选默认 Linux 项（令牌 `20261225`）；超时无菜单臂 → 记停手负证据 | 与 H-2/H-3 正臂互斥；阴性臂不得写成 PASS/Linux 已启 | 每次阴性臂后清 BCB 读回 + 重启回 b 槽 Linux | 是 | **HIL 未执行 / 未上机** |
| H-6 | 恢复/回滚读回 | 全部回基线：`misc` 头 4K `ad7facb2…`；`recovery_b`=`dfaf3dde…`（或回滚件 sha）；`vendor_boot_b`=`9202b2f4…`（或新件读回 sha）；`linux17:/boot` 回写前（空）；active 槽 = 用户要求侧（默认 b）；`dtbo_a`=`45f51790…`、`dtbo_b`=`dee38066…`（首 4B != `d7b7ab1e`）；`boot_b`=`d7265948…`；LUN0/LUN4 GPT 主/备表 sha = 本轮 pre dump；`/sys/firmware/efi` 不存在 | 任一 sha 不符 ⇒ 停，不继续写下一面；按 SURVEY §4.6 回滚 | `summary.txt` + `restore-verification.log` 全字段 | 是 | **HIL 未执行 / 未上机** |

**HIL 按键/看屏判据接口**（供后续脚本）：`press <key> <ms>`（继电器/舵机/HID），`capture <name>`（USB 摄像头抓帧），
`ocr <png> <regex>`（`tesseract` 输出 + 置信度阈值，例如 OCR 文本必须命中 `Elden|GRUB|Linux`；低于阈值 → 标「OCR 未定，需人工看照片」不冒充通过）。

---

## 4. 边界纪律（硬规则；两轨都适用）

1. **设备串行 lock**：任何碰设备动作前 `device/scripts/device-lock.sh --status` 必须 `free`；整轮 `device/scripts/device-lock.sh -w 7200 …`
   或经 `device/scripts/device-ctl`（内部持锁）；同一时刻只开一个批次；HIL 夹具（继电器/摄像头）状态机也纳入同一 lock/restore。
   `adb` 非空 ≠ 本机平板在 Android（`device-ctl who` 现态为准；不得用 12-25 旧读数）；fastboot/adb 显式 `-s HA2EXB0E`。
2. **写盘/写 BCB 前备份 + 写后读回**：
   - 写前补 dump：LUN4/LUN0 GPT 双表、`boot_b`、`vbmeta_b`、`dtbo_b`、`dtbo_a`、`recovery_b`、`vendor_boot_b`、`misc` 头 4K、`/boot` 现状；
     落 `device/backup/HA2EXB0E-16+512/uefi-deploy-<date>/` + `SHA256SUMS`（12-25 10:02 LUN4 dump 非最终态，必须重新 dump）。
   - 写后回 Linux 侧逐字节读回 sha（fastboot 不能读内容）：`vendor_boot_b` 整分区 / `recovery_b` `dd bs=4096 count=16405` / `misc` 头 4K。
   - 任一读回不符 → **立即停**，不继续下一面。
3. **fastboot 禁令**：禁 `fastboot fetch`（本机 ABL 不支持）；禁 `fastboot getvar all | head`（截断打死 USB 栈）；
   `--set-active` **单发 + 读回**，禁连续调用/中断（历史两次砖）；每条 fastboot 带 `timeout -k`；只认 `HA2EXB0E`。
4. **`fastboot boot` 不得绕过槽闸**：统一入口 `device/scripts/fb-boot.sh` / `device-ctl fb-boot`（`lib-fastboot.sh` `fb_boot_safe`/`fb_boot_guard`）；
   `active=a`（stock Android，`dtbo_a` 原厂 overlay）时**拒绝** `fastboot boot`；`FB_ALLOW_ACTIVE_A=1` 仅当已确认 `dtbo_a` 全 0
   （代价 = Android a 槽不再可起；本双系统路线**不采用**，且 `uefi-a-slot-prepare.sh` 勿盲跑）。
5. **`active=a` 槽闸（BCB 同源约束）**：ABL 的 BCB `boot-recovery` 指向**当前 active 槽**的 `recovery_<slot>`；写 BCB 前必须
   单发 `--set-active=b` + 读回 `current-slot: b`/`slot-unbootable:b: no`（当前 active=a 时写 BCB 会打 `recovery_a` 原厂 recovery，非 `recovery_b`）。
6. **分区/GPT/BCB 写面纪律**：`boot_b` 全程不动；不写 `vbmeta_a/b`、`dtbo_a`（`dtbo_a` 归 Android）；
   写前读 `dtbo_b` 首 4 字节 `!= d7b7ab1e`（合法 Android DTBO 会被 ABL overlay 进 UEFI payload DTB ⇒ 卡 logo/掉电）；
   BCB 只写 `misc` 头 4 KiB（`boot-recovery`，sha `8698abf4…`），清 BCB = 4  KiB 全 0（sha `ad7facb2…`），不写 `--wipe_data` 偏移 64 字符串。
7. **设备侧脚本纪律**：只写 POSIX sh、`device-ctl put` 整文件到 `/tmp` 再 `sh`；进程判 `ps -eo comm | grep -cx <comm>`（禁 `pgrep -x`/`pkill -x`）；
   外部命令一律 `timeout -k`；脚本路径用 `$(dirname "$0")`/仓根派生与环境变量，不硬编码个人家目录/序列号。
8. **证据与诚实**：每轮新建 `reports/artifacts/<fixture>-<UTC>/`，禁复用旧产物/旧报告命令；`summary.txt` 含 PASS/FAIL/BLOCKED/HIL 未执行 + 层级 L2/L3/L4；
   L2 证据不得写成「硬件通路已验」；写盘/BCB/切槽每步需用户批准（SURVEY §4.7）。
9. **失败停手阈值**：正常重启 240 s 内无 Mu 画面/无 GRUB 菜单 → 停、清 BCB、回 Linux、不连发重试；GRUB 项失败（黑屏/`broken padding`/无令牌/回落 Android/fastboot）
   → 停、清 BCB、拍照、回滚；`--set-active` 报错/中断/读回不符 → 停、不重复、物理断电 + 按 SURVEY §4.6 回滚；
   USB 消失（`qdl reset` 报错）→ 停手请用户物理断电。
10. **QEMU 轨隔离**：纯主机，不赋设备锁、不触碰设备命令；只写 `/tmp` 与 `uefi/reports/artifacts/…/`；结束清 qemu 进程。

---

## 5. 任务拆分（P0/P1/P2）与脚本落点 / 验收命令

### 5.1 脚本落点（与共享 runner 复用）

| 用途 | 落点（拟） | 复用关系 |
|---|---|---|
| QMP 客户端 | `uefi/grub-esp/scripts/qmp-send.py` | 独立、无三方依赖；QEMU 轨/HIL 编排都可调 |
| QEMU 菜单夹具 | `uefi/grub-esp/scripts/grub-menu-qemu.cfg` | 与设备 `grub.cfg` 同构（console 用 ttyAMA0）；三项：Linux/错项/reboot |
| QEMU 全链扩展 | `device/scripts/qemu-full-chain-smoke.sh`（加 `--menu-qmp`/`--artifacts DIR`/`--menu-cfg F`/`--arm positive\|wrong-entry\|timeout\|reboot-no-linux`/`--menu-timeout N`） | 复用现有 ESP 灌镜像（pyfatfs）、GRUB 造件（`uefi/grub-esp/scripts/grub-arm64-standalone.sh`）、4 条 J 判据；默认路径不动 |
| 断言辅助（可选） | `uefi/grub-esp/scripts/qemu-grub-menu-assert.sh`（或并入 SMOKE） | 复用 `compare -metric AE`、grep；输出 `serial-assert.txt` / `summary.txt` |
| HIL 编排（主机侧） | `uefi/grub-esp/scripts/hil-grub-menu.sh`（`--dry-run` 默认、`--device-window --yes` 才真跑） | 复用 `device/scripts/device-lock.sh`、`device-ctl`、`slot-switch.sh`、`lib-fastboot.sh` 槽闸、`uefi/grub-esp/scripts/grub-bootfiles.sh`（注意其默认 `linux17` label 过期，见 SURVEY §3.1） |
| 设备侧只读/读回片段 | `uefi/grub-esp/scripts/hil-device-readback.sh`（POSIX sh，`put /tmp` 后 `sh`） | 读 `misc` 头 4K sha、`dtbo_a/b` sha+首 4B、`boot_b`、GPT 双表、`/boot`、`/proc/cmdline`、`uname -r`、`dmesg` |
| 共享 runner | PLAN-F §3.1-3 建议的 `device/fixtures/` 或 `device/scripts/fixture/`（**当前仓内不存在**，2026-12-26 只读核验） | P0 不阻塞：统一按 `setup → baseline → action → settle/capture → assert → negative-control → restore` 顺序、`summary.txt` 字段、`artifacts/<fixture>-<UTC>/` 命名；待 runner 落地后作为子命令接入，不另造并行框架 |

### 5.2 P0 —— 主机侧（零设备、零 HIL；本草案立即可做）

| id | 任务 | 脚本落点 | 验收命令（期望） | 需设备窗口 | 需 HIL | 状态 |
|---|---|---|---|---|---|---|
| P0-1 | QMP 客户端 + 自测 | `uefi/grub-esp/scripts/qmp-send.py` | `python3 uefi/grub-esp/scripts/qmp-send.py --sock <qmp.sock> --transcript /tmp/tr.jsonl` 对 `qemu-system-aarch64 -machine none -display none -qmp unix:…,server=on,wait=off -S` 握手 rc=0（本机工具已实测 QMP capabilities/`query-commands`） | 否 | 否 | 待做 |
| P0-2 | 菜单夹具 cfg（Linux/错项/reboot，唯一令牌） | `uefi/grub-esp/scripts/grub-menu-qemu.cfg` | `grep -c menuentry`=3；`grep -o "elden_grub_token=20261225"` 恰 1 处；`grub-arm64-standalone.sh --cfg …` 造件自校验 PASS | 否 | 否 | 待做 |
| P0-3 | 扩展 SMOKE 为 QMP 自动化（菜单出现/高亮移动/选 Linux/令牌/阴性臂） | `device/scripts/qemu-full-chain-smoke.sh`（+可选 assert 辅助） | `bash device/scripts/qemu-full-chain-smoke.sh --menu-qmp --artifacts uefi/reports/artifacts/uefi-grub-qemu-$(date -u +%Y%m%dT%H%M%SZ)` → `== GRUB-MENU QMP PASS`（正臂 Q-3 + 阴性臂 Q-4/Q-5/Q-6 全部符合） | 否 | 否 | 待做 |
| P0-4 | HIL 编排 dry-run + OCR 管线自测（无设备） | `uefi/grub-esp/scripts/hil-grub-menu.sh --dry-run`；OCR 合成图自测 | `bash uefi/grub-esp/scripts/hil-grub-menu.sh --dry-run` 不产生任何 ssh/adb/fastboot/device-ctl 调用（dry-run rc=0，输出计划命令）；`tesseract <合成菜单图> stdout` 命中预期词 | 否 | 否 | 待做 |
| P0-5 | 更新 SURVEY 的 label/脚本过期项（仅记入待办，不改既有脚本） | — | 本草案 §6/§5.1 指针；后续独立任务 | 否 | 否 | 待评审 |

### 5.3 P1 —— 设备窗口（写盘 + HIL；**每写面逐步用户批准**）

| id | 任务 | 脚本落点 | 验收命令/判据 | 需设备窗口 | 需 HIL | 状态 |
|---|---|---|---|---|---|---|
| P1-1 | 开工基线复读 + 本轮新 dump/备份（只读，不写） | `hil-device-readback.sh` + `device-ctl` | `device-lock.sh --status`=free；`device-ctl who` 现查；`sha256sum` 对上 SURVEY §5.2；LUN4/LUN0 GPT 双表 + 各分区/`misc`/`/boot` 备份落 `uefi-deploy-<date>/` + SHA256SUMS | 是 | 否 | **未上机** |
| P1-2 | 单发切 active=b + 读回 + 回 Linux（SURVEY P1-2/P1-3） | 复用 `device/scripts/slot-switch.sh` 或单发 `fastboot -s HA2EXB0E --set-active=b` | `current-slot: b`、`slot-unbootable:b: no`、`slot-successful:b: yes`；SSH 回、`uname -r` vk212、`qbootctl -a=_b`、`boot_id` 变化、`boot_b`=`d726…`、`misc`=`ad7facb2…` | 是 | 否 | **未上机（需用户批）** |
| P1-3 | 写 `vendor_boot_b`(ESP)/`recovery_b`(p69) + 读回（SURVEY P2-2/3） | `fastboot` 单条 + Linux 侧读回脚本 | 写后 Linux 侧读回 sha 与写入件一致；`blkid`/文件清单核对；失败即停+回滚 pre 备份 | 是 | 否 | **未上机（需用户批）** |
| P1-4 | 写 `linux17:/boot` 三件 + `grub.cfg`（SURVEY P2-5；label=`linux`，非 `linux17`） | 主机备料 + 设备只写 `/boot`（先记录/备份） | `sha256sum` 四件；`Image` `MZ`+`ARMd`；`grub.cfg` 含 `--label linux`/`root=LABEL=linux`/`elden_root=LABEL=linux`/唯一令牌/`devicetree`/`initrd`；ESP 内过期 `grub/grub.cfg` 同步或重打包 | 是 | 否 | **未上机（需用户批）** |
| P1-5 | 写 BCB + 重启 + HIL 看屏/按键（SURVEY P3-1..P3-3；H-1..H-3） | `hil-grub-menu.sh` + HIL 件 | H-1/H-2/H-3 阳性判据；照片/OCR/串口/`/proc/cmdline` 令牌/`uname`/无 `broken padding` 全落盘；失败按阈值停 | 是 | **是** | **HIL 未执行 / 未上机** |
| P1-6 | 清 BCB 日常回归 + 全量恢复读回（SURVEY P3-4/P3-5、H-4/H-5/H-6） | `hil-grub-menu.sh` + 读回脚本 | H-4/H-6 恢复读回字段全部回基线（active 槽、`dtbo_a/b`、BCB、GPT 双表、`boot_b`）；阴性臂 H-5 记录 | 是 | **是** | **HIL 未执行 / 未上机** |

### 5.4 P2 —— 按需 / 后续

| id | 任务 | 落点 | 说明 | 需设备窗口 | 需 HIL | 状态 |
|---|---|---|---|---|---|---|
| P2-1 | HIL 自动化闭环（Pico HID/继电器时序 + 相机 OCR 阈值标定 + 接入共享 runner） | `uefi/grub-esp/scripts/hil-grub-menu.sh` + `device/fixtures/`（PLAN-F） | 需 HIL 硬件到货；OCR 置信度标定 + 失败回退人工看照片（L4） | 是 | 是 | **未上机 / HIL 未执行** |
| P2-2 | GRUB 菜单 Android a 臂（SURVEY P4 路线 2，U1–U5 未闭合） | 另立草案/实验 | **首轮不纳入默认菜单**；需用户单独裁定与失败窗口 | 是 | 是 | **未上机 / 需用户裁定** |
| P2-3 | QEMU 混入真机形状细节（ext4 `LABEL=linux`、`devicetree`、大 initrd 64 MB 交接、ramoops disabled DTB）作第二组预演 | SMOKE 夹具扩展 / `uefi/grub-esp/scripts/` | 提高 L2 对真机形状的覆盖（仍不能替 BDS/ESP） | 否 | 否 | 待评审 |

### 5.5 验收命令汇总（P0 可执行，待脚本落盘后）

```sh
# P0-1 QMP 客户端自测（纯主机）
timeout 25 qemu-system-aarch64 -machine none -display none \
  -qmp unix:/tmp/qmp-selftest.sock,server=on,wait=off -S >/dev/null 2>&1 &
sleep 1.5
python3 uefi/grub-esp/scripts/qmp-send.py --sock /tmp/qmp-selftest.sock --transcript /tmp/qmp-selftest.jsonl
kill %1 2>/dev/null; wait 2>/dev/null; rm -f /tmp/qmp-selftest.sock /tmp/qmp-selftest.jsonl

# P0-3 QEMU 菜单 QMP 全自动（含阴性臂；产物落 uefi/reports/artifacts/）
ART=uefi/reports/artifacts/uefi-grub-qemu-$(date -u +%Y%m%dT%H%M%SZ)
bash device/scripts/qemu-full-chain-smoke.sh --menu-qmp --artifacts "$ART"
# 期望：stdout 末行 `== GRUB-MENU QMP PASS`；$ART/summary.txt 有 Q-1..Q-6 逐条 PASS
#      $ART/menu-00..02.png、diff-00-01.txt、serial.log、serial-assert.txt、qmp-transcript.jsonl 齐全

# P0-4 HIL dry-run（必须不碰设备）
bash uefi/grub-esp/scripts/hil-grub-menu.sh --dry-run
```

---

## 6. 未解 / 需裁定 / 风险

1. **HIL 硬件未到货/未验证**：继电器/舵机（音量上/下、电源）与 USB 摄像头+OCR 尚无实物；Mu UEFI 是否枚举 USB HID、GRUB standalone 是否带 USB 键盘模块均**未证实** ⇒ 主选物理按键、HID 仅作对照。
2. **GRUB 菜单「就绪」检测方式**：QEMU 下 gfxterm 不保证写串口，本草案用 screendump 非黑占比 + 帧稳定轮询（≤45 s）；阈值（0.5%）需在 P0 首次实跑标定。
   若 `set timeout=30` 在 TCG 下菜单前固件耗时接近 30 s，可能未截到菜单即超时——P0 实跑时按实测把 `timeout` 调到 ≥45 s 或固定 `timeout=-1`（交互臂）+ 单独负臂用 `timeout=5`。
3. **真机 `/boot` 与 ESP 的 label 过期**：SURVEY 指出旧脚本 `grub-bootfiles.sh`/`grub-arm64-standalone.sh` 默认 `linux17` label、`esp4k.img` 内含过期 `grub/grub.cfg`；
   本草案仅引用不改；P1-4 需同步改 `grub.cfg`（`--label linux`）与 ESP 内 cfg（或重打内嵌菜单），方案未裁定（SURVEY §6-3 仍开放）。
4. **QEMU 夹具当前 `IMAGE` 默认仍是 vk188**；SURVEY P0-4 要求用 vk212 形状（`boot_b` 解出 Image/initrd/elden.dtb + 当前 DTB ramoops disabled + 大 initrd 64 MB）。
   本草案 Q-3 的 `Linux version` 以实际喂入的 IMAGE 为准（P0 参数化 `--image/--initrd`），建议 P0-3 同时跑 vk188 快臂与 vk212 形状臂。
5. **HIL 未执行**：所有 H-1..H-6、P1-5/P1-6、P2-1/P2-2 均未上机；本草案不构成「UEFI/GRUB 双系统菜单已验证」。
6. **设备现态可能已变**：SURVEY 12-25 末 active `_a`、12-26 报告 Linux b 槽；开工时必须现查 `device-ctl who`/`qbootctl -a`/`current-slot`，不得沿用旧读数。
7. **共享 runner 未落地**：PLAN-F 建议的 `device/fixtures/` 或 `device/scripts/fixture/` 当前仓内不存在；P0 采用同一证据布局/字段约定，待 runner 落地后接入，避免双轨分叉。
8. **需用户裁定**：是否推进真机写盘窗口（SURVEY §4 的 P1–P3，均需逐步批准）；是否接受失去 b 槽 TWRP；Android a 菜单臂是否另立项。

---

## 7. 关联件

- 方案/批次：`device/reports/fixture-test-platform-plan-20261226.md`、`device/reports/human-device-batches-20261226.md` §4（task `t-20261226-0556e6`）
- 调研：`uefi/reports/uefi-dual-boot-survey-20261225.md`（§1 基线、§4 分步、§5 备份/读回判据、§4.6 回滚）
- QEMU 全链：`device/scripts/qemu-full-chain-smoke.sh`；GRUB 造件：`uefi/grub-esp/scripts/grub-arm64-standalone.sh`、
  `uefi/grub-esp/scripts/grub-bootfiles.sh`、`uefi/grub-esp/scripts/uefi-grubcfg-arming.sh`
- 槽闸/锁：`device/scripts/lib-fastboot.sh`（`fb_boot_guard`/`fb_boot_safe`）、`device/scripts/fb-boot.sh`、`device/scripts/device-lock.sh`、
  `device/scripts/device-ctl`、`device/scripts/slot-switch.sh`
- 踩坑：`uefi/pitfalls/sessions/{186,191,195,276,295,304,939}*`、`uefi/pitfalls/sessions/577*`、`device/pitfalls/sessions/954*`

---

## 附：收尾屏态终态口径（2026-12-27 增补；device/fixtures 统一入口）

- 根因：2026-12-26 夜夹具收尾后显示器留在亮屏（`idle-delay=0` 永不自动熄屏）⇒ 整夜 −0.75A、37 次低电 boot-loop。
- 真机 HIL 轨（`hil-grub-menu.sh`）：`final-readback` 之后（回到 Linux b 槽）统一调
  `device/scripts/fixture-screen-teardown.sh --out <artifacts>`（会话总线 `org.gnome.ScreenSaver.SetActive(true)`
  → 读回 `drm_dpms=Off`/`bl_power=4`）；未达 Off ⇒ `fail_stop`（不得写 PASS）。`hil-device-readback.sh`
  读回增 `drm_dpms` / `bl_power` / `actual_brightness`（无值写 na）。
- QEMU 轨（`qemu-grub-menu-assert.sh`，L2 无 Linux 面板）：detail/证据显式写 `screen_teardown=N/A` + 原因。
- 状态：**host 语法/selftest 绿；HIL 真机未上机**（依赖 HIL 件与设备窗口）。
