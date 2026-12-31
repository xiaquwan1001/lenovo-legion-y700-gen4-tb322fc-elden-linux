# D01 0/3

**1 次临时启动，1 次回生产，0 轮满足整套判据。** 2026-12-31 00:20:10–00:26:27 UTC，首轮蓝牙补给单元提前退出，健康检查 rc=72，恢复 rc=0。按[验收约定](../../../../drafts/vk214-daily-acceptance.md#d01-预部署三轮独立-ram-启动与恢复)停止；没有 quick 或 UI JSON，第 2、3 轮未上机，不签收 D01，不进入 D02–D07。未刷写、未切槽，不等同于冷启动或 GRUB 候选启动。

## 身份和读回

- RUN `elden-20261230T152154Z`；仓库 `448e49852b` 加[本次实跑输入及摘要](fixture/inputs.sha256)；[内核](../B01/identity.tsv) `69c52fc0380212b626d5ee5d3fe4b1ee96a75790`，UTS `7.4.0-debug-vk216-suspend-rustbinder-g69c52fc03802`，boot SHA-256 `f36642267452c075533acd45d560791ac0551526113ba0634375154f1d06ab19`。[Q01](../Q01/result.md) 10/10 只作主机对照。
- 从[生产](round-1/pre.tsv)出发，`deploy-modules.sh --bundle … --uts … --target … --lock` rc=0；[远端逐件复算](deploy.tsv) 1522/1522 路径、SHA、vermagic 一致，modules.dep 覆盖 1522 项、1360 个引用均在集合内。[B02](../B02/audit.txt) 的 1033 是 .modinfo depends 直接引用数，口径不同。保留独立 UTS 模块目录，未覆盖生产模块。
- [事件及逐命令双摘要](round-1/events.tsv)：`device-ctl --yes boot-bootloader` → 槽闸 b → `device-ctl fb-boot` 均 rc=0；[逐轮](rounds.tsv) SSH 22/180 秒，候选 boot_id `d35119e2-04fa-4386-b24a-1180baecba97`。UTS/cmdline/实载 DT 门 rc=0，APSS watchdog disabled，8 核保留性能域、不带 CPU OPP/ICC。代价仍是无此硬件看门狗及无新增 CPU 带宽投票，不证明底层根因。
- [61 秒](round-1/sample-60.tsv)、[181 秒](round-1/sample-180.tsv)各有 /init、三桌面进程各 1、render/ALSA/FastRPC 节点，deferred 0；[故障词计数](dmesg.tsv)两次均 0。两次[服务](services.tsv)各 1 个 failed，都是临时蓝牙单元，不能以 181 秒功能正常覆盖。

## 蓝牙：命令成功不等于配置流程已结束

[单调时钟原句](timeline.txt)和[现场只读检查](round-1/candidate/health.txt)：23.956 秒首轮 QCA setup 完成，24.965 秒明确缺 public-address、无控制器。未向共享 DT 写地址；用[同机锁定快照](../../../../../wifi-bt/scripts/elden-bt-identity.py)的本地 0600 输入，核序列、控制器、DT 和 missing 后才下发一次。24.971 秒起第二轮 UART setup。44.059 秒服务 `status=68/NOHOST`，48.406 秒第二轮 setup 才完成，48.445 秒 bluetoothd 创建 Battery Provider Manager。这里 68 是[当时脚本](fixture/provision-tested.sh)的匹配超时，**不是 DNS 故障**：20 次查询只睡了 19 次，比第二轮完成早 4.35 秒；不是 systemd 的 130 秒超时。

候选源码 `net/bluetooth/mgmt.c:8652–8703` 的 Set Public Address 应答后异步排 power_on，`hci_sync.c:5951–5968,6035–6049,6457–6469` 区分 setup、配置、重新通知索引。181 秒读回 missing 为空、控制器已上电、地址匹配，policy0/6 = SCMI 0–5/6–7，runtime rc=0；这是**用户态补给**，未证实配对或重连。未见 215 的 OPP 错，负载下调频及性能未证实。传感器 ExecCondition 这次等 0 秒，节点 0660、单监听、拒绝和重启均 0，不能据一个无延迟样本认定竞态消失。

[下一版补给](../../../../../wifi-bt/scripts/elden-bt-provision.sh)在同一写入之后按 uptime 等待 45 秒，查询本身另有 5 秒上限，不重发地址、不改 180 秒健康线，**未上机、未部署**。上机前[隔离桩](fixture/tests.tsv)21/21，事后补三例：[原版](fixture/replay-old.tsv) 24 秒延迟复现 68，[新版](fixture/replay-new.tsv) 同输入 0，始终不可见或地址不符仍 68。脚本只处理唯一板载控制器，列表失败拒绝写入。服务原件存为 [service.txt](fixture/service.txt)，实跑时名为 service。UI 夹具只做过主机 AArch64 静态交叉编译，未做行激活。

## 恢复与另一处基线问题

- 普通重启，66 秒回 SSH，26 秒等 systemd 收敛；[post](round-1/post.tsv) 和 [recover 复核](round-1/recovery.cFq0PYT51n/identity.tsv) 均为新 boot_id `b2f47fad-118e-4235-9f1c-cca2d44eca93`、生产 g0c176e8fd5eb、b、boot_b/GRUB 同 [D00](../D00/window-baseline.tsv)。[撤销](round-1/baseline/unstage.txt)按本轮 seal 与文件比对，未重启监听；[临时件不存在、failed=0](round-1/recovery.cFq0PYT51n/cleanup.tsv)，[熄屏](round-1/recovery.cFq0PYT51n/screen.txt) Off/4。critical 非零后由同一设备 recover 再核，不强解锁；随后一次独占只读比较，退出后 dev-lease free=1。
- [前后对照](journal.tsv)：生产出发和候选两段日志分别有 122/35 次 hapticd 203/EXEC，均缺 /usr/local/bin/elden-hapticd；启动时长不同，不能直接比次数。[回生产](round-1/recovery.cFq0PYT51n/production-post.txt)亦为 auto-restart，NRestarts=30，文件不存在，故 failed=0 不等于服务齐备。主机按[配方](../../../../../../distro/packaging/elden-userland/build/elden-hapticd.sh)重建 SHA-256 `aca55cb143fd0506991e8031fe059b8213f8fc7f5a3e08fa0eef34d645a47bf3` 与 MANIFEST 相同，未部署。给[用户态核查](../../../../../../distro/packaging/elden-userland/tools/verify.sh)补启用自有服务的 ELF 缺失门，[稀疏本地根负/正例](fixture/verify-elf.tsv) rc=1/0，均未走 SSH。两核均有 BNEP 1、RFCOMM 2 条不支持；候选对应配置未开，不能推定所有蓝牙 profile 可用。
- 下一步须**新 RUN**：将新等待逻辑纳入审查，先处理两核共用的 hapticd 部署缺口，再按完整前置和 3 次独立启动复验。不借用本轮通过项，不改生产常驻。双口唤醒另查 UCSI 与 freezable DRD 工作队列时序，未证实。

## 离线复核（仓根）

[文件摘要](manifest.sha256)；[本机日志索引](local.tsv)相对 `device/out/daily-elden-20261230T152154Z/D01/`。每条事件的原始 stdout/stderr 在其 round-1/ 下同编号 .out/.err。recover 按候选 boot_id 查询 journal，仅读取服务文本；原始设备信息与本机地址不入库。

~~~bash
set -eo pipefail
E=kernel/build/reports/artifacts/daily-elden-20261230T152154Z/D01
(cd "$E" && sha256sum --quiet -c manifest.sha256)
sha256sum --quiet -c "$E/fixture/inputs.sha256"
bash "$E/fixture/offline.sh" | diff -u "$E/fixture/replay-old.tsv" -
bash "$E/fixture/offline.sh" "$E/fixture" "$PWD/kernel/wifi-bt/scripts/elden-bt-provision.sh" | diff -u "$E/fixture/replay-new.tsv" -
bash distro/packaging/elden-userland/build/elden-hapticd.sh
bash "$E/fixture/verify-elf.sh" | diff -u "$E/fixture/verify-elf.tsv" -
python3 -B "$E/recheck.py.txt"  # 需同机私有原件；62 对输出、模块、故障词、身份和退出码
~~~
