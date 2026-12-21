# hexagonrpc PR #31 overlay `..` 逃逸修复：上机实验待办 + 主机侧备料（2026-12-21）

- 待办：`.pi/pending/ledger.jsonl` **B35**（kind=device / owner=agent / state=open，触发条件 = 下一设备窗口且同一 boot 尚未 attach）。
- 结论：**本轮只做主机备料，未上机、未动设备**。新静态件已备好（sha `64118d67…`），设备侧/宿主侧测试脚本与判据已备好，dry-run 与语法检查通过。
- 前序修复：`reports/hexagonrpc-pr31-dotdot-fix-20261221.md`（PR head `7eeb885ebd5c30413efa5a6d9d158eb420e1df41`）。

## 1. 主机侧产物（全部在 `out/hexagonrpc-pr31-20261221/`）

| 产物 | 大小 | sha256 | 说明 |
|---|---:|---|---|
| `hexagonrpcd-patched.static` | 83968 B | `64118d670fcf0fc678cc0d13a94a3870e69a6ec78573fc95e31e2490ca5ee8b9` | `git archive 7eeb885`（PR head），仅 `libhexagonrpc/meson.build` 临时 `shared_library`→`library` 做静态链入（该改动不入提交，同 12-20 做法）；`aarch64-linux-gnu` release/static 构建 rc=0；`readelf -d` NEEDED 仅 `libc.so.6`/`ld-linux-aarch64.so.1` |
| `test_overlay.aarch64.static` | 716576 B | `abb37f15589c4ecf12cb516a94f69d8eeb82b5d3ff6303cd3bb3eea3d719694c` | aarch64 静态编译的 `tests/test_overlay.c`（含 `test_dotdot_rejected`）；**qemu-aarch64 实跑 rc=0** |
| `sha256.txt` / `build-info.txt` / `meson-setup.log` / `ninja-build.log` | — | — | 构建与校验记录；交叉构建 45 目标 rc=0，改动文件（`hexagonfs.c`/`test_overlay.c`）0 warning（目标树既有 14 条 warning 在 `test_hexagonfs.c`/`rpcd.c`/`hexagonrpc.c`） |

- 构建源：`out/hexagonrpc-pr31-20261221/src-static/`（`HEAD=7eeb885…`）。
- 说明：`qemu-aarch64` 跑 `hexagonrpcd-patched.static -h` 会 segfault（139），**12-20 旧件 `42ebf2a5…` 同命令同样 139** ⇒ qemu-user/glibc 限制，不是本改动回归；`test_overlay` 静态件与 x86 `meson test`（5/5）已覆盖代码路径，真正加载判据留给设备 `prep-verify`（`-h` 不出现 `invalid ELF header`/缺库）。

## 2. 上机脚本（已备好，未执行）

- 宿主 wrapper：`reports/artifacts/hexagonrpc-pr31-20261221/device-test.sh`（sha `582ff961…`，`bash -n` + `--dry-run all` rc=0）
  - 默认 dry-run（不碰设备）；`--apply` 才执行，自动套 `scripts/device-lock.sh` 整笔持锁，并把每步输出落 `reports/artifacts/hexagonrpc-pr31-20261221/runs/<ts>/`。
  - 显式 `S_TIMEOUT=300`（`device-ctl ssh` 默认仅 10 s，attach 含 12 s + sync 最长 180 s）。
- 设备侧 POSIX sh：`reports/artifacts/hexagonrpc-pr31-20261221/device-device.sh`（sha `91d196c3…`，`sh -n` 通过；经 `device-ctl put` 下发 `/tmp/hrpcd-pr31-device-test.sh`）。
- 执行命令（下一设备窗口）：

```sh
bash reports/artifacts/hexagonrpc-pr31-20261221/device-test.sh --dry-run all   # 先审计划
scripts/device-lock.sh bash reports/artifacts/hexagonrpc-pr31-20261221/device-test.sh --apply all
# 失败/中断后手动回滚：同样在 device-lock 下 --apply restore
```

## 3. 上机判据（写死在 device-device.sh，非空夹具）

- **先决条件**（不满足即停，不写设备）：`elden-sensorspd` disabled/inactive、`hexagonrpcd.service` masked、`remoteproc0=running`、`/dev/fastrpc-adsp` 在位、备份目录不存在、**本 boot `journalctl -b -u elden-sensorspd` 为空**（同 boot 只准 attach 一次，PITFALLS #741）。
- **prep**：备份旧二进制（sha 记录）、`-R` 全树 sha 清单（345 左右）、overlay 目录（移到备份）、移走 `-R` 的 `sensors/registry/DIR` 与 `sensors/registry/sns_reg_version`；建空 overlay（fastrpc:fastrpc 0755）；`device-ctl put` 部署新静态件（两侧 sha 校验）；`prep-verify` 校验新 sha、旧备份 sha、`-h` 可加载。
- **设备侧单测**：运行 aarch64 静态 `test_overlay`，期望 rc=0（含 `..` 在写打开/remove/rename 均 `-EINVAL`、正常 copy-up/回读路径不回归）。
- **attach**：`systemctl start elden-sensorspd` 一次（保持 disabled），12 s 后核：boot_id 不变（无复位/崩溃）、`ActiveState=active`、`NRestarts=0`、journal 无 `PDM:`/`crash detected`/`fatal error received`/`sns_registry_4` 且三条预期 open 错误计数 = **0**（`sns_reg_version`、`parsed_file_list.csv`、`DIR for writing`）；overlay 5 个文件：`registry/DIR=3 B`、`registry/sns_reg_version=9 B`、`cam_registry_dump.txt`/`parsed_file_list.csv`/`fstempfile` 各 **>0**。
- **传感器面**：`elden-sensorproxy-sync` 成功、`iio-sensor-proxy` active、`HasAccelerometer/HasAmbientLight/HasProximity` 全 `b true`、`ssccli --sensor accelerometer` ≥1 条 measurement、`systemctl --failed` 计数 = 0、`remoteproc0=running`。
- **restore（无论 attach 成败都跑）**：停服务→还原旧二进制（旧 sha 对上）、还原两个 `-R` 文件与 overlay、`sha256sum -c` 验 `-R` manifest 全 OK、验 `elden-sensorspd` disabled/inactive、`hexagonrpcd` masked、`iio-sensor-proxy` inactive；最后清备份与 `/tmp` 临时件并输出 `RESTORE_OK`。失败则保留备份目录现场并退出非 0（不自动重试）。

## 4. 边界

- 本轮**未执行任何设备命令**（仅之前只读 `device-ctl who` 核过在线；未写设备/未改槽位/未重启）。
- 设备实验覆盖两层：① aarch64 `test_overlay` 直接验证修复的 `..` 拒绝逻辑；② PR #31 新静态件单次 attach 非回归（写 overlay + 传感器出数 + 回滚）。
- 若下一窗口发现本 boot 已 attach 过（journal 非空），脚本会在 prep 前 fail-closed；按 `#741` 需先重启设备再择窗，不在脚本内自动 reboot。
