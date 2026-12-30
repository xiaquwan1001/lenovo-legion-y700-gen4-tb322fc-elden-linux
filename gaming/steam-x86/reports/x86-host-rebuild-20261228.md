# 主机 gaming x86 兼容层按 r91 选型重建（box64 主线）— 2026-12-28

> 类型：**host-only 工程执行**（零设备动作、零外发；不 push/MR/comment/邮件）
> 上位：`gaming/TRAJECTORY.md` §4 x86 层行；选型/判据 = `gaming/external/projects/armlinux-gaming/reports/g3-x86-rebuild-r91-20261213.md`（r91）
> 证据目录：`gaming/steam-x86/reports/artifacts/x86-host-rebuild-20261228/`

---

## 0. 结论（数字先行）

| 项 | 结果 |
|---|---|
| 判据「box64 运行一个 x86_64 探针 APP」 | **通过（宿主侧）**：`probe_rc=0`、`--fail` 透传 `rc=7`，stderr 0 字节 |
| box64 版本 | **0.4.5**（`Box64 arm64 v0.4.5 4a7c358a7 with Dynarec built on Dec 15 2026 00:22:11`） |
| prefix 落盘 | `out/glibc-rootfs`（**106 MB** 空 rootfs 解包；装入 box64 后 `du -sh` **150 MB**）— `.gitignore` `/out/` 排除 |
| 下载物料 | `pkgs-x86/`（`.gitignore` `/pkgs-x86/` 排除）：rootfs tar **29 936 675 B**（sha256 校验 OK）+ box64 deb **8 790 832 B**（sha256 校验 OK） |
| 新增/修正脚本 | 3 个：`fetch-x86-assets.sh`（修写死路径 + 修 box64 取包 bug）、`win-x86-rootfs.sh`（参数化）、新增 `host-x86-prefix-rebuild.sh` + `x86-probe.c` |
| 设备侧 | **未上机**（硬边界：零设备动作） |
| Wine / Hangover 层 | **未部署**（r91 S3；本轮判据不含 Wine） |
| FEX | **未部署**（r91 裁决：仅对照、不排期） |

**执行路径**：宿主是 x86_64，box64 产物是 aarch64 ⇒ 宿主侧用 `qemu-aarch64` 用户态（`QEMU_LD_PREFIX=<prefix>`）执行 box64，再由 box64 转译 x86_64 探针（**双层模拟，仅证明功能可达，不代表性能**）。

---

## 1. 可复现命令

```sh
cd <repo>
EVIDENCE_DIR=gaming/steam-x86/reports/artifacts/x86-host-rebuild-20261228 \
  timeout 300 bash gaming/steam-x86/scripts/host-x86-prefix-rebuild.sh
```

脚本内部复用仓内既有入口并参数化（无个人家目录写死）：

1. `ROOTFS=$PREFIX bash gaming/steam-x86/scripts/win-x86-rootfs.sh build ubuntu2404`
   → 校验 ubuntu-base 24.04.5 arm64 的固定 sha256 并解包到 `out/glibc-rootfs`。
2. `bash gaming/steam-x86/scripts/fetch-x86-assets.sh box64`
   → 解析 Pi-Apps-Coders `Packages` 中 `box64-generic-arm` 最高版本 stanza，按 `SHA256` 校验下载 deb。
3. `dpkg-deb -x <box64.deb> $PREFIX` → 解出 `$PREFIX/usr/local/bin/box64`（无需 root/sudo）。
4. `gcc -O2 -static -s gaming/steam-x86/scripts/x86-probe.c -o out/x86-probe-x86_64`，拷入 `$PREFIX/root/probe-x86_64`。
5. `QEMU_LD_PREFIX=$PREFIX $PREFIX/usr/local/bin/box64 $PREFIX/root/probe-x86_64`（正向 + `--fail` 负向）。

单独验证命令（与脚本等价）：

```sh
R=$PWD/out/glibc-rootfs
QEMU_LD_PREFIX="$R" "$R/usr/local/bin/box64" --version    # 注意：box64 --version 写 stderr
QEMU_LD_PREFIX="$R" BOX64_NOBANNER=1 "$R/usr/local/bin/box64" "$R/root/probe-x86_64"; echo rc=$?
QEMU_LD_PREFIX="$R" BOX64_NOBANNER=1 "$R/usr/local/bin/box64" "$R/root/probe-x86_64" --fail; echo rc=$?
```

---

## 2. 版本号与 sha256

| 对象 | 值 |
|---|---|
| 宿主 | `Linux 7.0.0-56-generic x86_64`；Ubuntu 26.04.1 LTS |
| qemu-aarch64 | `qemu-aarch64 version 10.2.1 (Debian 1:10.2.1+ds-1ubuntu3.4)`（系统 binfmt_misc 已注册 `qemu-aarch64`，flags `POF`） |
| box64 | `Box64 arm64 v0.4.5 4a7c358a7 with Dynarec built on Dec 15 2026 00:22:11` |
| box64 deb | `box64-generic-arm_0.4.5+20261215T002520.4a7c358-1_arm64.deb` |
| box64 deb sha256 | `23b48c6e24890c102b23940f8afcc0dd17f4666809ed995cc3902b534c2308dd` |
| box64 二进制 sha256 | `58e26dabbff224b34abcdd55418386fe54584c11d5e85d8a65d3827c0176e059` |
| ubuntu-base tar sha256 | `a91d5a93010193712d346d761372b7c9db6dfcf093893161c64ca107f05914f2`（29 936 675 B） |
| 探针 ELF sha256 | `6e0854badc79827d5df1f26c5365daac4f2019700aa28b49d293a5535ce8422c`（x86-64 static ELF，BuildID `c9ba449c…`） |
| 探针源码 sha256 | `dd2164e9c6045c180c23ca3aa9278c693ed723bc48d02c9524b87ff9645f0bbf` |

---

## 3. 探针输出与退出码（artifacts 原样）

`probe.stdout`（`probe.rc=0`）：

```
probe=x86_64-box64
argv0=/home/xuqianhui/y700-elden/out/glibc-rootfs/root/probe-x86_64
argc=1
uname.sysname=Linux
uname.machine=x86_64
pointer_bits=64
endian=little
checksum=2e762cc25e116f20
probe_rc=0
```

`probe-fail.stdout`（`probe-fail.rc=7`）：同输出但 `argc=2`、`probe_rc=7`，退出码 **7** 透传成功。
`probe.stderr` / `probe-fail.stderr` 均为 **0 字节**。
`box64-log-stderr.txt`（`BOX64_LOG=1`，抓 14 行）含 `[BOX64] Dynarec for ARM64, with extension: ASIMD AES CRC32 PMULL ATOMICS …` ⇒ box64 确实走 **Dynarec** 而非纯解释器。
（注：box64 日志另有一行 `Warning, box64 is not really compatible with statically linked binaries. Expect crash!`——本轮静态探针未崩溃；见 §5 残留风险。）

---

## 4. 脚本改动（参数化 / 修 bug，不写死个人家目录）

| 文件 | 改动 |
|---|---|
| `gaming/steam-x86/scripts/fetch-x86-assets.sh` | ① 去掉 `DIR="$HOME/y700-elden/pkgs-x86"`，改 `X86_ASSETS_DIR`（默认 `<repo>/pkgs-x86`）；② 代理改 `X86_PROXY/HTTP_PROXY/HTTPS_PROXY`，不设只直连；③ **修 box64 取包 bug**：原 `grep -A1 '^Package: box64-generic-arm$'` 取不到隔多行的 `Filename`（实际会 0 下载）；改为 awk 按 stanza 取最高版本并校验 `SHA256`；④ 已存在且 sha256 匹配则复用，校验失败返回非零 |
| `gaming/steam-x86/scripts/win-x86-rootfs.sh` | ① `X86_OUT_DIR` / `X86_ASSETS_DIR` / `X86_PROXY` 可参数化；② rootfs 下载补固定 `sha256` 校验；③ 代理回退仅在显式配置时启用 |
| `gaming/steam-x86/scripts/host-x86-prefix-rebuild.sh`（新） | 宿主重建 + 验收一键脚本（复用上面两个脚本；`EVIDENCE_DIR` 落证据；退出码断言 `probe_rc=0`、`--fail rc=7`、版本含 `with Dynarec`） |
| `gaming/steam-x86/scripts/x86-probe.c`（新） | x86_64 探针源码（确定性输出 + `--fail` 退出码 7） |
| `gaming/steam-x86/scripts/win-x86-run.sh` | **未改**（设备侧专用：chroot/bind-mount/cgroup pids/DPMS 收尾；宿主无 chroot 权限，本轮不走它；用法见其头注释 `WINE_ROOTFS` 可覆盖默认设备路径） |

落盘边界：`out/glibc-rootfs`、`out/x86-probe-x86_64`、`pkgs-x86/*` 均被 `.gitignore` 排除（`git check-ignore -v` 已核）；入库只有脚本、探针源码、小体积文本证据与本报告。

---

## 5. 未证实 / 残留风险

1. **设备侧未上机**：真机 aarch64（SM8750）上 `chroot /root/glibc-rootfs box64 …` 未做；宿主用 qemu-aarch64 双层模拟只证明功能链路，**不代表设备性能/兼容性**。
2. **静态探针 vs box64 兼容性**：box64 对静态链接 x86_64 二进制会打「not really compatible」警告；本轮未跑动态链接 x86_64 探针，也未装 x86_64 libc/Wine → **未证实**动态 ELF/PE 路径。
3. **Wine / Hangover 层未部署**：r91 S3（Hangover 11.16 tar 或 `wine64:amd64`）本轮未做；Wine prefix 初始化的 fork 风暴防护（`win-x86-run.sh`）在宿主无 cgroup 权限场景**未验证**（`unshare -Ur` 在本机被拒，`sudo -n` 不可用）。
4. **box64 --version 写 stderr**（本轮实测）— 调用方若只捕获 stdout 会误判为空；已写进脚本注释。
5. **r91 §1.1 的主机旧读数已变**：宿主 `/` 可用 89 G（91%），box64/wine/FEX 原先 MISSING 现 box64 已以 prefix 内二进制落地（未装系统路径）；`scripts/fetch-x86-assets.sh` 旧写死路径与 box64 分支 bug 已修。
6. **FEX**：按 r91 仅对照，**未部署、零实测**（状态词：未证实）。
7. **`gaming/TRAJECTORY.md` §4 x86 层行**仍写「未重建」；本任务未改该共享文件，建议主控复核后更新指针到本报告。

---

## 6. 证据清单

`gaming/steam-x86/reports/artifacts/x86-host-rebuild-20261228/`：

- `versions.txt`（宿主/qemu/box64 版本、文件类型、探针源码 sha256）
- `sha256.txt`（box64 deb、box64 二进制、探针 ELF ×2）
- `probe.stdout` / `probe.stderr` / `probe.rc`（0）
- `probe-fail.stdout` / `probe-fail.stderr` / `probe-fail.rc`（7）
- `box64-log-stderr.txt`（`BOX64_LOG=1`：Dynarec for ARM64 行）
