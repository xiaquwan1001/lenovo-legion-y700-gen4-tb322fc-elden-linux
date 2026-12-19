# Denial Vulkan 段错误：取证（core/backtrace）+ 单变量缓解（2026-12-18）

> Lane V（Vulkan 段错误取证与尝试修复）。设备：TB322FC / elden，SSH `root@192.168.7.1`，
> 内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（vk212），根 = Denial Mobile
> （Debian 13 trixie aarch64，`denial 0.7.4-1`，`denial-flutter-engine 0.7.4-1`，Mesa `26.1.6-1~bpo13+1`）。
> 前序：`archive/20261219-denial-line/denial-mobile-elden-20261218.md` §0/§4（2/2 复现、`vkcube` rc=0、`DENIAL_NO_VULKAN=1` 稳定）、
> 证据 `out/denial-rootfs/denial-vulkan-crash.log`、上游跟帖
> https://github.com/denialwm/denial/issues/392#issuecomment-7842806070 。
>
> 本文件按 §9.5「边做边落盘」增量写入：每完成一个可判定子项即追加。

## 0. 结论（先写，后随证据更新）

**状态：定位到上游 bug（Turnip 空指针解引用，触发条件已确定）**；缓解矩阵见 §5。

- 崩溃指令 = `libvulkan_freedreno.so`（Mesa 26.1.6 Turnip）+ **0x144148**：`ldr x3, [x1, #8]`，**`x1 = 0`**，
  `si_addr = 0x8`、`si_code = 1 (SEGV_MAPERR)` ⇒ **空指针 +0x8 解引用**（不是 GPU fault、不是 OOM）。
- 调用方 = `libflutter_engine.so` 的 **Impeller Vulkan**（日志 `Using the Impeller rendering backend (Vulkan).`），
  崩溃线程 = `flutter-raster`（LWP 50218）。
- 与上游 issue #392 正文（Adreno 740 / Fedora / Mesa 26.2.8 / 0.7.0，`tu_AllocateMemory` + 0xd893c，同为
  raster 线程、同为 Turnip 内、同为 `DENIAL_NO_VULKAN=1` 规避）**同签名**，只是不同 Mesa 版本的符号偏移不同。
- 设备最终状态：会话可用（`DENIAL_NO_VULKAN=1`，见 §6）。

## 1. 备份与远程恢复路径（① 先做）

| 项 | 读数 / 路径 |
|---|---|
| 备份（设备侧） | `/root/vulkan-fix-20261218/session.conf.bak-20261218-223458` |
| 备份（宿主机副本） | `out/denial-vulkan-20261218/session.conf.orig`（sha256 `6f3b2ff1…559af`，174 B） |
| 恢复手段 | `ssh root@192.168.7.1` 全程可用（改 conf + `systemctl restart greetd` 期间 SSH 不断）；恢复 = 写回 `session.conf`（含 `export DENIAL_NO_VULKAN=1`）+ `systemctl restart greetd` |
| 复现脚本自带回退 | 复现命令用 `trap restore EXIT`，SSH 中途失联也会把 `DENIAL_NO_VULKAN=1` 写回并重启 greetd |

## 2. 诊断包安装（② 前置）

- 设备缺 `gdb`/`coredumpctl`/`systemd-coredump`；`core_pattern` 原为 `core`、`Max core file size soft = 0`（存不出 core）。
- `apt-get install -y --no-install-recommends gdb systemd-coredump`（首跑被 `dpkg 被中断` 挡住 →
  `dpkg --configure -a` 处理 dbus/libc-bin 触发器 → 重跑成功）。
  日志：`out/denial-vulkan-20261218/04a-dpkg-recover.log`、`04b-install-gdb.log`。
- 装后：`/usr/bin/gdb`、`/usr/bin/coredumpctl`、`systemd-coredump.socket=active`，
  `core_pattern = |/usr/lib/systemd/systemd-coredump %P %u %g %s %t %c %h %d %F`。
- **回退**：`apt-get remove gdb systemd-coredump`，`sysctl -w kernel.core_pattern=core`。

## 3. 复现（单变量：去掉 `DENIAL_NO_VULKAN` 一行）

命令（锁内、`trap restore EXIT` 保回退）：`out/denial-vulkan-20261218/dssh.sh` 见 `07-repro-crash.log`。

- 改前：`greetd=active NRestarts=0`，`deniald` PID 27239 在跑。
- `sed -i '/DENIAL_NO_VULKAN/d' /etc/denial/session.conf` → `systemctl restart greetd` → 等 35 s。
- **结果：35 s 内 5 次 SIGSEGV（`NRestarts=5`、`coredumpctl list` 5 条 `deniald SIGSEGV present 3.3M`）**
  = 每次会话都在同一位置崩（确定性，非偶发；与 12-18 早前 2/2 一致 → 累计 **7/7**）。
- 崩溃时刻日志顺序：`Stagecraft initialized; … device=Adreno (TM) 830` → `registered native output pools with
  Stagecraft Vulkan (zero EGL contexts created) outputs=1 buffers=3` → `starting Flutter with retained prepared
  output targets generation=1` → `Using the Impeller rendering backend (Vulkan).` → `systemd-coredump: Process …
  (deniald) of user 1001 terminated abnormally with signal 11/SEGV` → `greetd.service: Deactivated`（respawn）。
- `dmesg` 无 `gpu/adreno/drm/fault` 行（与 PITFALLS/前序一致：不是内核 GPU 侧问题）。
- 复现后立即回退：`session.conf` 重写含 `DENIAL_NO_VULKAN=1`，`systemctl restart greetd`，deniald 重新在线。

## 4. core / backtrace（② 取证）

- core：`coredumpctl dump 50163 -o /root/vulkan-fix-20261218/deniald-50163.core`（261 132 288 B）；
  压缩原件 `/var/lib/systemd/coredump/core.deniald.1001.7f0507d0bf5b4e209f4ec64ff0d12b71.50163.….zst`（3 522 033 B）。
- 全量 gdb 输出：`out/denial-vulkan-20261218/bt-50163.txt`（46 KB，含 mappings）、`bt-50163-extra.txt`（siginfo/shared libs）。

### 4.1 崩溃点

```
Program terminated with signal SIGSEGV, Segmentation fault.
#0  0x0000ffcef51d4148 in ?? () from /lib/aarch64-linux-gnu/libvulkan_freedreno.so
[Current thread is 1 (Thread 0xffcef1f4dd20 (LWP 50218))]   # = flutter-raster 线程

pc = 0xffcef51d4148    lr = 0xffcef51d40b0    x1 = 0x0    x2 = 0x0    x3 = 0x1    x8 = 0xfff
=> 0xffcef51d4148:  ldr x3, [x1, #8]        ; x1 == NULL
$_siginfo._sifields._sigfault.si_addr = 0x8   si_code = 1 (SEGV_MAPERR)
```

- **库归属**：`/lib/aarch64-linux-gnu/libvulkan_freedreno.so`（= `mesa-vulkan-drivers 26.1.6-1~bpo13+1` 的 Turnip），
  映射基址 `0x0000ffcef5090000`（file offset 0）⇒ **库内偏移 0x144148**。
- **故障地址** `0x8`（NULL 解引用 +0x8），`si_code=SEGV_MAPERR`。

### 4.2 backtrace（前 30 行，gdb `bt 40`）

```
#0  0x0000ffcef51d4148 in ?? () from /lib/aarch64-linux-gnu/libvulkan_freedreno.so
#1  0x0000ffcef7f8d904 [PAC] in ?? () from /usr/lib/denial/flutter/lib/libflutter_engine.so
#2  0x0000ffcef7f8f534 in ?? () from /usr/lib/denial/flutter/lib/libflutter_engine.so
#3  0x0000ffcef7f90250 in ?? () from /usr/lib/denial/flutter/lib/libflutter_engine.so
#4  0x0000ffcef7f90d64 in ?? () from /usr/lib/denial/flutter/lib/libflutter_engine.so
#5  0x0000ffcef7f468b0 in ?? () from /usr/lib/denial/flutter/lib/libflutter_engine.so
#6  0x0000ffcef7f46300 in ?? () from /usr/lib/denial/flutter/lib/libflutter_engine.so
#7  0x0000ffcef7d6ae10 in ?? () from /usr/lib/denial/flutter/lib/libflutter_engine.so
#8  0x0000ffcef7f5fb68 in ?? () from /usr/lib/denial/flutter/lib/libflutter_engine.so
#9  0x0000ffcef7ea71e8 in ?? () from /usr/lib/denial/flutter/lib/libflutter_engine.so
#10 0x0000ffcef7e418dc in ?? () from /usr/lib/denial/flutter/lib/libflutter_engine.so
#11 0x0000ffcef7f9b2a4 in ?? () from /usr/lib/denial/flutter/lib/libflutter_engine.so
#12 0x0000ffcef792d878 in ?? () from /usr/lib/denial/flutter/lib/libflutter_engine.so
#13 0x0000ffcef7f99d5c in ?? () from /usr/lib/denial/flutter/lib/libflutter_engine.so
#14 0x0000ffcef7963010 in ?? () from /usr/lib/denial/flutter/lib/libflutter_engine.so
#15 0x0000ffcef79689d0 in ?? () from /usr/lib/denial/flutter/lib/libflutter_engine.so
#16 0x0000ffcef79674f8 in ?? () from /usr/lib/denial/flutter/lib/libflutter_engine.so
#17 0x0000ffcef796703c in ?? () from /usr/lib/denial/flutter/lib/libflutter_engine.so
#18 … (见 bt-50163.txt；再往下是 pthread start_thread)
```

（`deniald` 本体已被 strip（BuildID `f78d94ab…`），`libflutter_engine.so` 无符号 ⇒ 帧只有地址+库名。
`#19` 之后是 8 字节对齐噪声/`start_thread`，未采信。）

（后续小节随实测追加）
