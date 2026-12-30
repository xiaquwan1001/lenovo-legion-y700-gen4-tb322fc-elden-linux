# Stevia !353 · 单屏上机前的证据与操作单（2026-12-29 UTC）

**主机单屏 A 11/44 次超时、C 0/44；新增双屏 14 组，晚恢复 4/4 超时，先置前再撤屏 4/4 仍未重建。A/C 产物与 QEMU 启动 4/4 核对通过。2026-12-30 已按本单完成可见单屏真机 A/C 对照，结果见[设备报告](stevia-353-device-20261230.md)；双屏/撤屏未上机，未部署。**

**建议只申请一个单屏窗口。** 要回答的是“可见键盘收到同尺寸回报，GTK3 能否代为补交且不提前交旧图”，不是保证多屏或所有离屏情形。先确认接受此边界、peer 交还设备，再考虑启动 `t-20261229-5bda9c`；主机任务 `80b163` 结单不等于设备放行。若需要跨屏保证，先留在主机做下文两项独立验证。B 直接 commit 不上机。GTK4 `7ca443` 仍按[原触发条件](stevia-353-history-20261229.md#62-gtk4只在有变化时验证)，不阻塞 GTK3。

## 1. 先在仓根复核，零设备访问

~~~bash
set -euo pipefail
s=phosh/stevia/scripts/stevia-353
w=$PWD/kernel/cache/build/stevia-353-20261229
out=$w/control-$(date -u +%Y%m%dT%H%M%SZ)   # 必须不存在
# 可选：使用本机缓存；GRUB 构建入口仍校验 deb 哈希。
deb=$PWD/kernel/cache/build/grub-arm64/grub-efi-arm64-bin_2.14-2ubuntu1_arm64.deb
if test -f "$deb"; then export URL="file://$deb"; fi
"$s/preflight.sh" "$w" "$out" device/out/boot-elden-vk213.manifest device/out/initramfs-slim.cpio.gz
# 仅对原 43 组归档使用；新一轮时间戳、serial、PID 当然不能逐字节相同。
python3 -B "$s/check-replay.py" "$w/matrix"
~~~

- [同源构建与 43 组对照](stevia-353-host-20261229.md) · [一行补丁](../patches/stevia-353-queue-draw-20261229/queue-draw.patch) · [完整 SHA256](artifacts/stevia-353-preflight-20261229/inputs.sha256)。A 是 main `cd4d168b`，取 `build-A/src/phosh-osk-stevia`（`9c260d41…`）；C 取 `build-C/src/phosh-osk-stevia`（`cdacaa47…`）。同一个 `build-A/data/gschemas.compiled`（`3b782f27…`，与 C 相同）。都报 0.59.0，**版本号不能识别臂**。在役旧件和 12-28 实验件均不是 A 或 C。
- [预检脚本](../scripts/stevia-353/preflight.sh)核对 5 项哈希、A/C 全树 diff、schema、AArch64、版本及 [22 个直接依赖](artifacts/stevia-353-preflight-20261229/needed.txt)；[用 B 冒充 C 被拒绝](artifacts/stevia-353-preflight-20261229/replay.txt)。缓存缺失、重建哈希变化、版本漂移时不要改单行白名单：在新目录按[构建与回归步骤](stevia-353-host-20261229.md#同源与复跑)重做同源对照，另存证据再评估。不要拿旧二进制替代。
- [本次预检](artifacts/stevia-353-preflight-20261229/preflight.txt) · [串口判据](artifacts/stevia-353-preflight-20261229/serial-assert.txt)。默认 `vk188-bootfiles/Image` 不存在，`boot-elden-vk212.img` 为断链；使用有[清单](../../../device/out/boot-elden-vk213.manifest)的 **vk213 独立启动对照**，核对镜像、压缩核和解压核三项哈希，重新解包到新目录。调用[全链脚本](../../../device/scripts/qemu-full-chain-smoke.sh) `--menu-qmp --arm positive`，不清 peer 的 `/tmp/qfc`。只证 EFI、内核、`/init` 和 fbcon；**不表示设备运行 vk213，不部署这个内核，也不在该 VM 内运行 Stevia**。若验证要求同核，先取得匹配载荷另做对照。实际输出、帧时序、会话恢复均需上机。每个设备窗口前重跑，不凭旧日志过门。

## 2. 设备窗口清单（未上机，非一键部署）

1. **互斥与退出路径先就绪。** 确认 peer 窗口结束，查 [device-lock.sh](../../../device/scripts/device-lock.sh) `--status`，由它 `-w 0` 包住**整个**宿主编排（含失败恢复），不是每个命令单独取锁。首个设备动作是 [device-ctl](../../../device/scripts/device-ctl) `who`；非目标 Linux、`lock-state` 非 `state=no`、密码/交互缺口、无法恢复时停止。设备侧 POSIX sh 整文件 `device-ctl put` 到本轮私有 `/tmp` 后 `sh`，不向 `device-ctl ssh` 管道灌脚本。无刷写、无重启系统、无更换 Phoc。原始证据和备份用 `device/out/stevia-353-<UTC>/`，权限 0700。
2. **记录原状并设恢复 trap。** 记录启动 ID、内核、活动图形 UID、Wayland socket、Phoc/Phosh PID 和 exe 哈希、GTK/Wayland 包版本、用户 `mobi.phosh.OSK.service` 的 `FragmentPath/DropInPaths/ExecStart/MainPID/NRestarts`、已有配置校验和、OSK 路径及 `/proc/$pid/exe` 哈希、divert/hold、失败单元、输入源、旋转锁、原有窗口、屏态。禁止复制整个进程环境或输入内容。确认 live Phoc 0.59.0-1 `0f2b6bd8…`、GTK 3.24.52-3；差异另开基线。若需唤屏，先准备熄屏收尾；亮屏后记录实际 transform 和 scale，不把熄屏时 `Enabled: no` 当作无输出。仅一个 DSI-1，1904×3040、scale 3.199219；朝向不得被自动旋转抢改。
3. **只切 OSK 进程。** 建议用用户 `$XDG_RUNTIME_DIR` 内本轮独有的可执行目录和 `systemd/user/mobi.phosh.OSK.service.d/` 下唯一临时 drop-in；先检查挂载、目录权限、无重名，核对 `systemctl --user cat/show` 实际命令及选项。清空再指定 `ExecStart=`，只换路径，保留实测选项；两臂同一私有 `GSETTINGS_SCHEMA_DIR`，先以图形用户核实 `gsettings get mobi.phosh.osk schema-migration` 大于 0，避免[启动迁移写入 dconf](https://gitlab.gnome.org/World/Phosh/stevia/-/blob/cd4d168b00187bdbc9cb702b6e3ee04ff9c53765/src/phosh-osk-stevia.c#L39-80)。目标机 `ldd` 无缺库，读回文件哈希。只 `daemon-reload` 和重启 OSK 用户单元；核验有效 drop-in、环境白名单、`active`、MainPID、`/proc/$pid/exe` 哈希、`ps -eo comm | grep -cx phosh-osk-stevi` 为 1。若运行时覆盖不生效就停；不复制构建生成的 `/usr/local` 单元，不覆盖 `/usr/bin`、不改系统 schema 或包管理状态。旧[上机记录](stevia-osk-ack-commit-device-20261228.md)仅供对照，不能照搬当时的硬编码脚本。
4. **先基线再加追踪。** 新开只运行 `sleep` 的独立 foot，校验焦点、可见键盘和 Terminal 布局，记录 `us` 输入源及实际高度；不要用固定高度判断 echo。每轮先 `normal`，等稳定 ≥4 s，单独截取步首、步尾的 journal cursor 和时间；每步执行 `wlr-randr --output DSI-1 --transform "$t"`，记录返回码、实际 transform、scale、单调时刻及 OSK PID。超时后的断言可能落在下一步，不能用最近一次旋转简单配对。末步再等 ≥3.5 s 处理迟到事件。

| 顺序 | A/C 各做什么 | 用途 |
|---|---|---|
| 1 | 无协议追踪，正向 3.5 s，两轮按 A→C、C→A 交错 | 每臂 22 转，检查无追踪的超时、断言、断连增量。若 A 两轮不重复，先核对基线、输出、焦点和统计窗口，不下结论。 |
| 2 | 同一正向 3.5 s、反向 3.5 s、反向 1.5 s 各一轮，每轮新日志 | 每臂 33 转。正反同间隔分离方向，反向两种间隔分离合并效应。短间隔无 timeout **不等于** 每次都交了。 |
| 3 | 独立测隐藏→旋转→重映射→转回；可见固定键 `e` 8 次，至少两轮 | 核对建面代次、动画兜底、OSK attach/full、有效输入数；同臂同动作配对。完全离屏持续存活另记，不能把销毁当离屏。 |

正向 `90 270 normal 90 normal 180 normal 270 90 180 normal`；反向 `180 90 270 normal 180 normal 90 normal 270 90 normal`。正向重点看从 0 编号的 #0、#3、#7，但逐步保留全部读数。输入只在无 shell 的测试窗口进行，坐标按实际布局确认；不录真实输入。用前后 `CPUUsageNSec` 或进程 CPU 时间差、有效输入数、全面 damage 次数、动作→新画面时延并列比较，报告样本数和范围，不把请求数当 GPU 耗时。逐帧呈现/遮罩需另取有时间基准的显示证据；截图、`ack`、`frame.done`、Phoc 事务结束均不能单独证明实际呈现。

## 3. 采样与判读

**客户端**：[分析器](../scripts/stevia-353/analyse.py)新增 `--client-only`。每轮只在 OSK 用户单元开 `WAYLAND_DEBUG=client`，stderr 到新私有 `osk.log`，**从进程启动开始保留**，不要先裁掉建面和 SHM 分配。`steps.tsv` 每行两列：唯一动作名和该动作开始前 `wc -c < osk.log` 的字节数；第一行 `start 0`，后续如 `0-90`、`1-270`，最后在排空后、主动退出前加 `stop` 和字节数。确认边界均在换行后，单 PID 未重启；操作 journal 与日志字节数都在设备端取。不要用宿主时钟硬对齐。原日志仅留私有目录，归档只保留脱敏表。

~~~bash
# raw 内是同一 OSK 进程的 osk.log、steps.tsv；summary 必须不存在。
python3 -B phosh/stevia/scripts/stevia-353/analyse.py --client-only "$raw" "$summary"
~~~

- `serials.tsv` 按 namespace、surface、role、serial 追 ack→首 commit；`echo=1` 是相对**已经提交的 buffer / scale**，不等于“第二个 configure”。`superseded` 表示下一 ack 抢先，`no-commit` 表示截至观察结束没有提交；`commit_step` 可晚于 ack 所在动作。`commits.tsv` 另列每个 OSK commit 的 attach、有效 buffer/scale 和 full。`runs.tsv` 的 attach/full 不计启动；full 只数精确覆盖全表面的单个 `damage`，不是全部重绘面积。仅适用这里的 GTK3 SHM 格式。
- 退出 1 要看表：缺 ack、未单独提交、间隔 ≥3 s、整除或协议异常均需核查；合并本身不一定违规。退出 2 表示参数、输入、格式或目录有问题；退出 0 **也不能**证明服务端按期结束。`phoc/end` 为 `-`，不写假的超时/断言零值。[离线回归](../scripts/stevia-353/check-replay.py)对照 [43 组 301 行](artifacts/stevia-353-preflight-20261229/replay.txt)，原双端输出逐字节一致；新增模式复核覆盖、跨步晚交、销毁重建及非法边界。
- [旧 E3 serial](artifacts/stevia-353-preflight-20261229/legacy-E3-serials.tsv) · [旧 E3 commit](artifacts/stevia-353-preflight-20261229/legacy-E3-commits.tsv)：回放 12-28 旧件的完整客户端日志，保留较早的 E2 前缀建立状态，只取 `10:43:26.111111` 起的 E3 动作。12 次 ack 后均先无 attach 提交，6 次二次配置中只有 3 次同尺寸。8345 交旧 `2380×976@4`，27.408 ms 后才交 `3800×1072@4`。用于验证解析口径，不是本轮 A/C 真机结果。

**服务端**：[离线分析、真机开关与证据边界](stevia-353-server-20261229.md)。先采同 boot、同 Phoc PID、同窗口 journal 中 `Timeout (3000ms)`、`phoc_layout_transaction_notify_layer_configured` 断言、协议错误和异常退出。若无服务端协议和 debug 日志，只能给窗口增量，不能按客户端 ack 宣称服务端已收到、current 已推进或事务耗时为零。不得为补证据在同一轮重启现役 Phoc；单独取证和原性能样本分开。

## 4. 停止、恢复、决策

- **立即停并恢复**：任一臂断连、core、进程意外重启、错误 scale/buffer、其他输出接入、屏锁/焦点漂移或读回不一致；C 新增超时、断言、输入丢失或明显闪动时保留首个失败窗口，不用连续重试冲淡。A 预期超时及相应断言照记，不能吞掉。
- **正常与异常共用恢复**：关本轮 foot，删除且仅删除本轮临时 drop-in，用户 `daemon-reload`、重启 OSK，确认原有效配置、exe 哈希、进程数、D-Bus 和输入可用；清理私有运行件，恢复原输入源、旋转锁和 transform，核对系统文件/包状态、启动 ID、Phoc/Phosh PID、既有窗口及失败单元增量。保存证据后调用 [fixture-screen-teardown.sh](../../../device/scripts/fixture-screen-teardown.sh) `--out "$run_dir"`，要求 `screen_teardown=PASS`、`drm_dpms=Off`、`bl_power=4`，最后释放锁。恢复异常单列，不判实验通过。
- **只在** A 可重复复现、C 在相同可见单屏工况按期补交正确 buffer、无新增断连/错帧/明显成本回归且恢复完整时，准备现有 Draft 的本人审阅材料；统计窗口、未覆盖场景和不可归属项一并列明。无证据就不推断。未授权外发、签署或改远端。

## 5. 两条独立的主机后续

新增 14 组 / 36 个 configure，不混入原 43 组或 44 转分母。[逐组](artifacts/stevia-353-preflight-20261229/multi-runs.tsv) · [逐 serial](artifacts/stevia-353-preflight-20261229/multi-serials.tsv) · [两端时序与销毁日志](artifacts/stevia-353-preflight-20261229/multi-samples.txt)。使用相同 A/C、stock Phoc、私有双层 Wayland；两组显示窗口不是两块物理屏。

1. **缺帧**：观察到第二个 OSK ack 后等 0.5 s 或 3.5 s 再把 WL-1 置前，每臂每种两次。早恢复 0/4 超时，ack→commit 624–687 ms；晚恢复 4/4 超时、4/4 断言，3.626–3.651 s 才交。8/8 从观察到 ack 至发起置前，客户端日志字节数不变；置前后先收到之前请求的 `frame.done`，再提交。两臂都受影响，不能归因于 C。下一步分别测外层窗口被遮挡和内层 layer 完全离屏，核对两层 frame-done；不要在 Stevia 加抢交定时器，也不据此宣称 [Phoc !831](https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/831) 覆盖此例。
2. **撤屏**：先把 WL-1 置前再建键盘，A/C 各两组，撤屏前 0/4 超时；撤屏后仍 4/4 没重建、主动 SIGTERM 后 `rc=-6`。同开生命周期日志、未预置前的另两组也如此，但先各有一次超时。6/6 仅一次 `Creating new input surface`，随后 `closed`、销毁、`Input surface gone, recreating`，没有第二次创建。[弱通知与入口](https://gitlab.gnome.org/World/Phosh/stevia/-/blob/cd4d168b00187bdbc9cb702b6e3ee04ff9c53765/src/pos-app.c#L338-389)里回调未清 `self->input_surface` 就进入非空即返回的判断；[退出路径](https://gitlab.gnome.org/World/Phosh/stevia/-/blob/cd4d168b00187bdbc9cb702b6e3ee04ff9c53765/src/pos-app.c#L463-478)又据此调用 dispose。下一步单独记录销毁对象与字段是否相同、何时清空，检查失去总线名、退出、零输出时不得重建；需见剩余输出重新建面、输入有效和干净退出。与 !353 的一行改动分开。

复跑单组，使用 §1 的 `s`、`w`，新目录。A/C 互换；`early` 和 `late` 第二轮增加 `--trace-lifecycle`，`frontcross` 两轮均开。`cross` 和 `frontcross` 预期因收尾断言返回 1，勿用 `set -e` 中断其它独立样本；核对 `exit.txt` 和 `steps.tsv` 的 stop，不能把其他报错当作复现。

~~~bash
d=$(mktemp -d "$w/multi.XXXXXX")
python3 "$s/run.py" "$w" "$d/C-early" C resume --uncover-delay 0.5
python3 "$s/run.py" "$w" "$d/C-late" C resume --uncover-delay 3.5
python3 "$s/run.py" "$w" "$d/C-frontcross" C frontcross --trace-lifecycle || echo "inspect C-frontcross exit.txt"
python3 "$s/run.py" "$w" "$d/C-cross2" C cross --trace-lifecycle || echo "inspect C-cross2 exit.txt"
python3 "$s/analyse.py" "$d" "$d-summary"  # 含负例时返回 1
~~~
