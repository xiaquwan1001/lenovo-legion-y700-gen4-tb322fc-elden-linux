# hexagonrpc PR #31（7eeb885）overlay `..` 逃逸修复：上机实验 PASS（2026-12-21 13:09 CST）

> 状态：**已上机验证通过**（aarch64 单测 + 新静态件单次 attach + 回滚）；设备已恢复生产基线并重启回 sensorspd enabled。
> 前序备料：`kernel/sensors/reports/hexagonrpc-pr31-device-prep-20261221.md`；脚本 `kernel/sensors/reports/artifacts/hexagonrpc-pr31-20261221/{device-test.sh,device-device.sh}`；运行记录 `…/runs/20261221T130951/`。

## 0. 数字结论

| 判据 | 结果 |
|---|---|
| 前置（fresh boot）：`elden-sensorspd` disabled/inactive、journal 本 boot 0 条、`hexagonrpcd` masked、`remoteproc0=running`、`/dev/fastrpc-adsp` 在位、**`iio-sensor-proxy` inactive** | 全满足（boot_id `b6c94778…`） |
| prep：备份旧二进制（`55ac86a0…`）/ `-R` 491 文件 manifest / overlay 4 文件；移走 `-R` 的 `registry/DIR` 与 `sns_reg_version`；建空 overlay `fastrpc:fastrpc 0755` | `PREP_DONE`（`device-prep.log`） |
| prep-verify：新静态件 sha `64118d67…`（83968 B）、旧备份 sha 对上、`-h` 出 usage 无加载错 | `PREP_VERIFY_OK` |
| aarch64 静态 `test_overlay`（含 `..` 拒绝三条） | **rc=0**（`device-test-overlay.log`） |
| attach 单次 start：boot_id 不变、`ActiveState=active/SubState=running/NRestarts=0` | PASS |
| journal 反例计数：`sns_reg_version`/`parsed_file_list.csv`/`DIR for writing`、`sns_registry_4`、`crash detected`、`fatal error received`、`PDM:` | **0 × 7** |
| overlay 5 文件：`cam_registry_dump.txt=18628`、`fstempfile=15719`、`parsed_file_list.csv=15719`、`registry/DIR=3`、`sns_reg_version=9` | 全 ok |
| 传感器面：`elden-sensorproxy-sync` rc=0、`iio` active、三属性 `HasAccelerometer/HasAmbientLight/HasProximity` = **true×3**、`ssccli accelerometer` 5 行、`failed=0`、`remoteproc0=running` | `ATTACH_RESULT=PASS`（rc=0） |
| restore：旧二进制 sha `55ac86a0…` 对上、两个 `-R` 文件还原、overlay 4 文件还原、`sha256sum -c` **491/491 OK**、sensorspd disabled/inactive、hexagonrpcd masked、iio inactive、清临时备份 | `RESTORE_OK`（rc=0） |
| 生产基线恢复：enable sensorspd + reboot，`sensorspd` active NRestarts=0、`iio` active 三属性 true、old binary sha 对上、overlay 4 文件、failed=0 | 已复核（13:15 CST） |

## 1. 首跑一红及修法（非 PR 回归）

- 首次 attach（run `20261221T130214`）在 fresh boot 后 30 s 即执行：除 `HasProximity=b false` 外其余全绿（overlay 5 文件、journal 反例 0、accelerometer 5 行、NRestarts=0）。
- 根因：boot 后 `iio-sensor-proxy` 会先于 attach 自起（本次 13:00:39 起，本应在 4×30 s 后自行退出），attach 窗口内它仍在跑，抢在 `elden-sensorproxy-sync` 之前打开传感器，proximity 未就绪；journal 该实例在 attach 前 7 s 仍打印 `'registry' sensor unavailable after 30s`。
- 修法：`device-device.sh prep` 增前置条件 **要求 `iio-sensor-proxy` 已 inactive**（fail-closed）；第二次 fresh boot 等它退出（uptime ~136 s）后重跑 ⇒ 全绿 PASS。
- 首跑后 restore 已把设备回滚干净（manifest 491/491、old sha、overlay 4 文件），才做的第二跑。

## 2. 路径/工具修正（reorg 后）

- `device-test.sh`：`ROOT`（`../../../../..`）、`OUT=device/out/hexagonrpc-pr31-20261221`、`device/scripts/{device-lock.sh,device-ctl}` 改新路径。
- 设备侧脚本 sha 现 `36eea475…`（含 iio 前置条件）；宿主 dry-run + 两轮 run 记录全落 `…/runs/`。
- 设备窗共 3 次 reboot：①进入测试 boot（sensorspd 临时 disable）→ 首跑；②第二跑 boot；③恢复生产（sensorspd enable）。

## 3. 证据路径

- 通过轮：`kernel/sensors/reports/artifacts/hexagonrpc-pr31-20261221/runs/20261221T130951/`（prep/prep-verify/test-overlay/attach/restore/overlay-after.tar）。
- 首跑：`…/runs/20261221T130214/`（attach log 留 `HasProximity: b false` 原始读数）。
- 基线与设备侧日志：`device/out/b35-20261221/baseline-before.log`；设备现态见 B34 报告 §3。

## 4. 边界/未做

- 未改内核/DT/GPT/槽位；未 unmask `hexagonrpcd*`；未把 `elden-sensorspd` 留 disabled（已恢复 enabled+active）。
- PR 描述/回帖本轮未再改（2026-12-20 已把「两处复核修上机验证」写入；本次补的是 PR #31 head `7eeb885` 含 `..` 逃逸修复后的整包上机验证，可回填评论另行裁定）。
