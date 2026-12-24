# hexagonrpc PR #31 重构（HEAD 72e90cb）上机备料脚本（2026-12-24）

- 状态：**已上机完成**（attach PASS、restore OK、生产基线 env-restore 已验证、SNAP 已清理）。结果见 `kernel/sensors/reports/hexagonrpc-pr31-refactor-20261224.md` §4。
- 设备实跑 run：`runs/20261224T113421`（prep/attach/restore）、`runs/20261224T113517`（env-restore arm + 重启 + `baseline-restore-verify` 重跑 + final status）。
- 来源：复制自 `kernel/sensors/reports/artifacts/hexagonrpc-pr31-20261221/{device-test.sh,device-device.sh}`。
- 产物：`device/out/hexagonrpc-pr31-refactor-20261224/`（`hexagonrpcd-patched.static`、`test_overlay.aarch64.static`、`test_apps_std.aarch64.static`、`aarch64.txt`、`build-info.txt`、`sha256.txt`、构建日志）。

## 跨 reboot 脚本下发（2026-12-24 修复）

设备 `/tmp` 在重启后清空。`device-test.sh` 原先只在运行开头 `put` 一次设备侧脚本
（`/tmp/hrpcd-pr31-device-test.sh`），而 `env-enter` / `env-restore` 在 `reboot_and_wait_new_boot` 之后
直接 `dctl ssh ... baseline-verify` / `baseline-restore-verify`，导致重启后报
`cannot open /tmp/hrpcd-pr31-device-test.sh: No such file`（`runs/20261224T113517/baseline-restore-verify.log`）。

修复：`do_env_enter()` 与 `do_env_restore()` 在 `reboot_and_wait_new_boot` 成功后、调用验证阶段前，
重新 `dctl put $DEVSCR /tmp/hrpcd-pr31-device-test.sh --mode 755`（日志项名 `put-device-script-after-reboot`）。
其它 phase（status/snapshot/env-verify/prep/attach/restore/all）不跨 reboot；`all` 的失败回滚
`cleanup_on_exit` 也在同一 boot 内，脚本仍在设备上。

## 与旧脚本的差异

1. `device-test.sh`：`OUT` 从 `device/out/hexagonrpc-pr31-20261221` 改为 `device/out/hexagonrpc-pr31-refactor-20261224`；标题/用法注释的提交号从 `7eeb885` 改为 `72e90cb`、目录名改为本目录。phase 扩展为 `snapshot / env-enter / env-verify / prep / attach / restore / all / env-restore / status`（默认 dry-run，`--apply` 才在 device-lock 下执行）。
2. `device-device.sh`：overlay 判据基准由 `$OVL/mnt/vendor/persist/sensors/...` 改为 `$OVL/persist/sensors/...`（overlay 镜像基准随重构变为 `<ovl>/persist/sensors/...`）；声明项 4 条 + “未声明 registry 文件数 >= 1”：
   - `persist/sensors/cam_registry_dump.txt:>0`
   - `persist/sensors/registry/parsed_file_list.csv:>0`
   - `persist/sensors/registry/DIR:3`
   - `persist/sensors/registry/sns_reg_version:9`
   - `undeclared_registry_files >= 1`（本轮实测 7）
3. journal 反例串中的 DSP 可见路径 `/mnt/vendor/persist/sensors/...`（`Could not open ...` 三串）**保持不改**：那是固件侧看到的路径，不是 overlay 宿主机路径。
4. 设备侧临时文件（`/tmp/hrpcd-pr31-device-test.sh` 等）和目录名改为本轮专属：`BK=/var/lib/hrpcd-pr31-refactor-20261224`、`SNAP=/var/lib/hrpcd-pr31-refactor-20261224-snapshot`（避免与 20261221 旧备份冲突）；`prep` 在 `$BK` 已存在时会 fail-closed，不会覆盖旧备份。
5. `device-test.sh` 的 `prep` 阶段会下发并运行两个静态测试二进制（`test_overlay.aarch64.static`、`test_apps_std.aarch64.static`，各自 rc=0）并删除。

## 执行方式（在 device-lock 下由父会话/设备锁窗口执行）

```sh
bash kernel/sensors/reports/artifacts/hexagonrpc-pr31-refactor-20261224/device-test.sh --dry-run all
device/scripts/device-lock.sh bash kernel/sensors/reports/artifacts/hexagonrpc-pr31-refactor-20261224/device-test.sh --apply all
# 失败/中断后回滚：同样在 device-lock 下 --apply restore
```
