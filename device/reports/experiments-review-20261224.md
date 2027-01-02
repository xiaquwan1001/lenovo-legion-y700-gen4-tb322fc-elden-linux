# 跨主题进度与上机待测（2027-01-02）

## 早班派单与收验（09:04–09:55，UTC+8）

**收回 5 张执行卡（派出 4、自领 1），其中 3 次真机窗口、2 项离线审阅；回填 10 张原卡，未用前置或反例签收整卡。** 真机先后使用同一台 elden，核过同批 [B01](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/B01/identity.tsv) IMAGE/SLIM，[QEMU 全链](../scripts/qemu-full-chain-smoke.sh) J1–4 4/4 只作安全对照。3 窗均核同窗前后 boot 不变、Off/4 和租约释放；无 RAM、刷写、在役件替换或 A4 实验。

| 执行卡 | 结果 | 原卡与下一步 |
|---|---|---|
| `t-20270102-99a2e9` 生产只读 | [B18](../../forensic/reports/h2-c1-early-cache-device-20270102.md)缓存 2/2 一致，只有 LU EUI，合格 NAA 0；B17 拒收。 | `t-20270101-906553` **停止按 B17 推进**。先有独立的 LU 与分区预期再另审，不能靠扩测 QEMU 补齐。见[踩坑 #980](../../forensic/pitfalls/sessions/980-b17-device-first.md)。 |
| `t-20270102-9dc4eb` 生产只读 | [输入与传感器](../../ime/reports/input-preflight-device-20270102.md)：Stevia 在役件是本地 overlay，非 !350；语音桥在，监听归属未证实。Droidloom 74 的 IME、传感器投影声明分别 1、0。 | `t-20261226-36ef1d`、`t-20261226-742db7`、`t-20261226-435c54`、`t-20261226-8bd3a3` 只核前置；不据此认定手指、语音、中文上屏或 HAL 注册与样本。 |
| `t-20270102-2b2574` 自领、私有无头环境 | [ATL !383](../../atl/reports/atl-dialog-dismiss-device-20270102.md)：OK、Cancel 各一次应用内点击，同实例各 1 次 onClick、2 次 onDismiss。 | `t-20261226-c48902` 重复通知未解，恰一次 0/2；仅有新观测点或候选再测，非手指测试。 |
| `t-20270102-552319` 离线 | [H09 重建](../../kernel/build/reports/daily-h09-review-20270102.md)历史摘要 12/12，普通、优化各 8/8，新批启动及独立恢复入口 0/4。 | `t-20270102-d8eecf`、`t-20270102-bb9849`、`t-20270101-acffe4`：先补新启动和恢复，D02 另缺非桩探针及操作者。 |
| `t-20270102-38d778` 离线 | [Stevia S3](../../phosh/stevia/reports/stevia-s3-trace-20270102.md)补丁正反套一致，合成 12、拒绝 58，插桩实跑 0。 | `t-20270102-f125bd`：缺同包插桩复现和实体撤插，不认定超时归属。 |

**待测仍为 40 张，非 40 个可直接开跑的实验。** [裸探针可能命中别机](../pitfalls/sessions/979-taskboard-device.md)，已把 40/40 的目标约束改为 `device:y700`，20 张无锁旧草稿仅登记。09:55 回读 37 `new`、2 `blocked`、1 `todo`，可领取 0、在途 0。派发前另跑[队列检查](../scripts/check-hw-queue.py)，首版只查调度条件，有锁的 B7.HW 被误判为可选；加停派判据后，显式指定该卡返回 `do-not-dispatch`；检查通过也不等于获准上机。

## 夜间整合快照（08:53，UTC+8）

**主线 48 个提交，5 次生产机只读核查，候选 D02 仍为 0/20，H2-C1 连续健康配对 0 对。** 统计窗口为 1 月 1 日 18:00 至 1 月 2 日 08:30（UTC+8，`48ce3b774b..65ce901a0d`，261 个文件）。本次整合未操作设备、未部署、未改签收。

**任务板 40 张 `[需后续上机]`：复用 25 张，新建 15 张。** 含随本批复核的 Linux 旧单、父项和条件项，不是 40 场实验。回读为 37 张 `new`、2 张 `blocked`（D02、A4.C）、1 张 `todo`（A4.F 双依赖），可领取 0、在途 0。全部有设备约束和验收；20 张有 `device:1` 互斥，另 20 张旧草稿只有约束，**不可直接派发**。任务板锁不能代替[设备租约、桥锁和恢复条件](unattended-device-decision-20261231.md)。

```sh
taskboard list --cwd "$PWD" | awk 'index($0, "[需后续上机]")'
taskboard show t-20270101-acffe4  # 同时查 spec、验收、依赖和历史停线原因
python3 -IB device/scripts/check-hw-queue.py  # 盘点；转执行前另传拟派卡号
```

## 日用核：先审新执行器，再测同一批（10 张）

[原批签收 15/22](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/accepted.tsv)到 [D00 4/4](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/D00/result.md)、[D01 3/3](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/D01/result.md)。vk218 依赖临时用户态条件，不与[早一批 2/3](../../kernel/build/reports/artifacts/daily-elden-20261231T050528Z/D01/result.md)拼样。[旧 H09](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/H09/launch.sh.txt#L11)只接 D00/D01；[新原型](../../kernel/build/scripts/launch-daily-d02.py)只检查和隔离演练。旧批助手列出 D02–07 是依赖满足，不是实机入口。先审新 H09、实际跨机传输与失败恢复，另开 RUN，复核 B01 同包制品及完整模块、B02、Q01；按[真机共约](../../kernel/build/drafts/vk214-daily-acceptance.md#真机共约)给定窗口，同机串行。下表是**新批**缺项，不撤销旧记录。

| 卡与任务板编号 | 待测范围与前置 |
|---|---|
| D00 `t-20270102-d8eecf` → D01 `t-20270102-bb9849` | 新基线 0/4，三次独立 RAM 启动、健康与回生产 0/3。旧 D01 不证明断电冷启或日用资格。 |
| D02 `t-20270101-acffe4` | 保留 3 项旧前置，追加新 D01。渲染 0/2、亮度 0/3、五点 0/10、双指和滑动各 0/1、灭亮 0/20；键盘与面板观感未证实。另核跨权限 SSH、120 秒采集、5 秒关窗和退出清理。 |
| D03 `t-20270102-84f310` | 同批 D01 后；声学 0/3、马达 0/2，需现场同意测试音与录音，分辨左右和实体振感。 |
| D04 `t-20270102-c7faa1` | 同批 D01 后；Wi-Fi 0/3、蓝牙 0/2、并发 0/1。需 AP、对端及实物，不走 USB 替代。 |
| D05 `t-20270102-745368` | 同批 D01 后；充放电各 0/12、温控、双口双向实传、支持口 DP 0/2，需独立控制与接线。 |
| D06 `t-20270102-e78597` | 同批 D01 后；双摄独立开流 0/6，Iris 两种码流各 0/24 帧，核实出帧与硬解。 |
| D07 `t-20270102-ea6617` | 同批 D01 后；旋转 0/8、光感 0/3、Binder 0/2、UFS/卡及取证服务，只核恢复通道，不触发崩溃。 |
| D08 `t-20270102-c2c569` | D02–07 同批全过后真挂起 0/5，需唤醒和救援手段。其后 R00 是独立审阅，不另算设备卡。 |
| D09 `t-20270102-81f62d` | D02、D05 后可选；两核每项各至少 3 个有效样本，未做不阻断 R00，实测回退不得隐去。 |

**D02 昨晚做到了哪一步。** 生产机 3 次：[节点与工具清点](../../kernel/daily-next/display-input/reports/d02-production-20270101.md)（4/4 工具、1 render、1 DSI、1 背光、1 SPI 触摸）、[会话探针](../../kernel/daily-next/display-input/reports/d02-dpms-20270101.md#真机只读会话探针)（未发 SetActive）、[GI 与桌面归属](../../kernel/daily-next/display-input/reports/d02-production-20270101.md#桌面会话与-python-gi)（2 个套接字、3 项服务）。各窗前后均 Off/4，不能沿用为候选 On/0 起点。

[H09 隔离 238/238](../../kernel/build/reports/daily-d02-window-20270101.md)含四段失联 28 例，4 例释放、24 例继续隔离；DPMS 采集从旧 90 秒改为单独 360 秒，非实测保证。[控制器退出与目录清理](../../kernel/daily-next/display-input/reports/d02-touch-20270101.md#控制器退出与控制目录清理)另验私有 GTK 24/24、双 UID 初轮 29/30 后两轮各 30/30；[原始字节回执](../../kernel/daily-next/display-input/reports/d02-touch-20270101.md#操作者回执原始字节)17/17，82 次跨 UID 读回拒绝。专项不相加；身份、退出或清理未证实不重启。

## USB 与取证：早期、晚期和健康配对分开（12 张）

- **HW-03 父项** `t-20261229-02f2ae` 不直接派。**A4.C** `t-20270101-393d8e` 的首次写前停止是旧尝试；[新入口真机记录](../../kernel/usb/reports/dwc3-v19-h2-c1-a4-c-device-20270101.md#真机记录) C0 恢复读回 4/4、严格 LINE 2/4、全项 1/4。C1 探针前回退，另一次诊断到 SSH 不算。按 [C2](../../kernel/usb/reports/dwc3-v19-h2-c1-a3-dispatch-20261231.md#2027-01-01-第二批取证与-c2-复核)不重开、不复用 STOP。独立救援及全备恢复等重新核准后，仍须新 C0 全过，C1 从其末次生产 UUID 接续。
- **早期 B7.HW** `t-20270101-906553` 仅立项。[B4 生产只读一次](../../kernel/usb/reports/dwc3-v19-h2-c1-a4-snapshots-20270101.md)：仅诊断轮有快照，不能把 412 条锚点补给回退轮。[B11–17](../../forensic/reports/h2-c1-early-file-20270101.md#b7hw-后续上机)普通、优化各 53/53，三启动同根真机 0 组。[切根与父 LUN](../../forensic/reports/h2-c1-early-root-20270101.md)须核唯一挂载 ID、分区、父盘及独立 LU 预期；[B18 实测](../../forensic/reports/h2-c1-early-cache-device-20270102.md)缓存 2/2 仅 EUI，合格 NAA 0；[停止按 B17 推进](../../forensic/pitfalls/sessions/980-b17-device-first.md)，不扩大模拟矩阵，不主动读 UFS 串。缺标识就停，空槽不重发；无观察器、只采、采写分别核准。
- **晚期 K.HW** `t-20270102-5e941e` 条件项。[K3](../../forensic/reports/h2-c1-tail-qemu-20270101.md)两组 QEMU 各 9/9；新模块未入实机包，另审同包及恢复，不移植负控、不用诊断代 LINE，不推断旧帧写者。
- **A4.F** `t-20261231-11a02e` 保留 A4.C 和 `t-20270101-ad4e83` 双依赖。后者只记[专项许可与救援条件](../../kernel/usb/reports/h2-c1-constraint-drift-20270101.md)，不标为测试。**A4.N** `t-20261231-e1afb3` 只作原核 nosplash 备选，追加 0/1。均不自动执行。
- [H2 其余六张旧草稿](../../kernel/reliability-next/usb-recovery/reports/dwc3-v19-h2-dd-model-20261230.md#需再次上机的待办)：HW-01 `t-20261230-3c2850`、02 `t-20261230-835364`、04 `t-20261230-0d708a` 等 03；05 `t-20261230-c65589` 等 01、04；06 `t-20261230-432193` 先核隔离台架；07 `t-20261230-25616d` 等 02、05、06。保持禁止注入、双伙伴和换路的边界。

## 其他实物与现场条件（9 张）

| 任务板编号 | 证据与尚缺的实测 |
|---|---|
| `t-20270102-f125bd` | [Stevia 撤屏](../../phosh/stevia/reports/stevia-replug-20270101.md)候选 7/7 正常退出但 3/7 超时。[S2](../../phosh/stevia/reports/stevia-pending-20270101.md)复算同批 3/10，余 1 归属未证实；先隔离跟踪 Phoc 每层计数，再测真实拔插、焦点与输入恢复。 |
| `t-20270102-28df52` | [WCN7861](../../kernel/mainline-next/wireless/reports/wcn7861-reentry-20270101.md)重进 16/16；1,023 个子集只有 16 个与全量消息相同。另核主线组合冷启、供电实际读回与双无线恢复，不能靠 D04 推断留票，不搬宿主注错。 |
| `t-20270102-9bc5a9` | [AW99706](../../kernel/mainline-next/display-input/reports/aw99706-probe-decision-20261231.md)主机 24/24；[断电首读与亮屏接管](../../kernel/display/drafts/aw99706-probe-b1-20261231/README.md#最小判别对照需上机)需独立台架和同板可逆方案，三臂各至少 3 次，不用 D02 暖启动代替。 |
| `t-20270102-69e410` | [N5 外接键盘](../../ime/reports/stevia-120-decision-20270101.md) 0/5，仅条件登记。先决定立项并有可关闭的实现及隔离回归；不重派设计，不授权投稿或部署。 |
| `t-20270102-cc32bc` | [耳机夹具](../../kernel/audio/reports/audio-headset-fixture-20261231.md)机检 9/9，HPH 环回和假麦 0/2，另缺物理插拔；需 line-in、保护负载、线材和信号源。 |
| `t-20261226-311adf` | [校时隔离 14/14](../../hostnet/reports/time-baseline-offline-20270101.md)，302 和 step 日志不证明设时成功。[现场](../../hostnet/reports/time-baseline-captive-portal-investigation-20261219.md#74-残余未做)仅 DNS 通、NTP 不通 1 次，仍缺强制门户与完全离线两种冷启。 |
| `t-20261226-824bd9` · `t-20261226-742db7` | [Phosh !2018](../../phosh/shell/phosh-2018/reports/phosh-2018-fixture-f5-f6-device-20261227.md)夹具不替代真旋转与手指；[Stevia !350 T4](../../phosh/stevia/stevia-350/reports/stevia-350-t4-a2-keydrag-20261228.md) 79/79 是注入，另核在役件、真手指与长按。 |
| `t-20261226-c48902` | [ATL !383 旧证据边界](../../atl/reports/atl-dialog-click-closure-gap-20261229.md)已由[同件独立读数](../../atl/reports/atl-dialog-dismiss-device-20270102.md)补充，重复关闭通知 2/2，不能把首次应答当成一次回调。 |

## 同步标记的 Linux 存量（9 张，非昨晚新增实验）

- [内核与平台](todo-cleanup-kernel-phosh-platform-20261226.md)：T124 压力复现 `t-20261226-8c761c`、[新拓扑开机加载](../../kernel/audio/reports/audioreach-topology-99-device-20261226.md) `t-20261226-4875f4`、D23 全链 `t-20261226-f4e11b`。分别不能用 D02 短跑、声卡重绑、[原 run9 转储](../../forensic/reports/kexec-warm-boot-panic-test-20261222.md#L83-L108)代签。不得据此写 boot 或触发崩溃。
- [应用与输入法](todo-cleanup-atl-ime-gaming-droidloom-20261226.md)：ATL !373–376 `t-20261226-5ec399` 仅按需；[正式补全延迟](../../ime/stevia-formal-ime/reports/stevia-formal-ime-57-comment-20261222.md#L106) `t-20261226-0903c8` 待实现；[当前根触摸三项](../../ime/TRAJECTORY.md#L29) `t-20261226-36ef1d` 已辨在役件，尚缺交互及录音许可；[Steam/Proton](../../gaming/TRAJECTORY.md#L29) `t-20261226-850072` 需本人登录窗口。
- [Droidloom 74](../../droidloom/reports/droidloom-74-upgrade-20261228.md)：[传感器](../../droidloom/sensors/reports/hal-delta-20261229.md) `t-20261226-8bd3a3` 未见约定投影或 socket，当前 -19 与注册未证实，启用仍需人在场；中文输入 `t-20261226-435c54` 已核宿主件，仍缺 cell 选中项和实输，不能沿用 67 清单。

## 夜间收单与复核边界（截至 08:53）

- [P10 生产只读一次](../../phosh/shell/reports/phosh-packages-device-20270101.md)：41 项中 29 在机、另 9 有候选、3 无本地 policy。Stevia 单进程但文件校验与包清单不符，无 divert/hold，升级覆盖风险未解。`t-20261226-b5321d` 是取舍记录，不照旧清单补装。与 D02 三次及 B4 一次合计 5 次只读窗口，不是 5 次启动。
- 原批 7 项交付（以下均为 `t-20270101-` 后缀）：[D02 探针](../../kernel/daily-next/display-input/reports/dpms-probe-20270101.md) `680b57`、[B12 单次账](../../forensic/reports/h2-c1-early-ledger-20270101.md) `ca310e`、[B13 切根](../../forensic/reports/h2-c1-early-handoff-20270101.md) `5bc091`、S1 `db3644`、W1 `5e6421`、T1 `cb4b2c`、N5 `558dc5`。与上面的设备卡分开。
- 本次确认 6 条交付回执，11 个附件路径均在主线：D02 清点 `65377f`、[窗口预检](../../kernel/daily-next/display-input/reports/d02-window-20270101.md) `95cf0a`、[DPMS 采集与验收](../../kernel/daily-next/display-input/reports/d02-dpms-20270101.md) `61978a`、B14 `06359b`、S2 `1d537b`、C2 `e3188e`。整合时复跑 D02 预检 31/31、渲染 28/28、触控 44/44、DPMS 两套；B11–17 普通/优化各 53/53；S2 拒收反例 50/50；W1、T1 与归档逐字相同。整窗和 QEMU 数字引自各报告，未重算为新轮次。
- 首次[报告索引检查](../scripts/test-report-links.py)报取证入口重复：B7 同文 2 链，B14–17 同文 4 链。合并为每篇一条直链。D02 旧验收累积至 4091 字节，首次追加超出 4096 字节被拒，改为保留标准、停线要求与最新证据摘要，历史分轮记录留在对应报告。
- [主线基线](../../kernel/mainline-next/baseline/reports/repin-decision-20270101.md) 1 撤、2 替换、23 原样，不据此切日用。隔离邮件树同期另有 2 个提交；[三封实发账](../../kernel/upstream/reports/mail-reply-gate-decision-20270101.md#实际投递)已含代发 2 封、本人 1 封，列表回读 12/12。未合并私人草稿及旧投递规则，不重发。
- [Mu p71](../../uefi/reports/pstore-mu-uefi-initrd-overlap-repro-20261231.md)、[iio #442](../../sensors-userspace/reports/outbound-20261227.md)、[PMS !418 后继复测](../../phosh/pms/pms-418/reports/pms-418-rework-device-20261226.md)不按旧单重派。[ZUXOS 向导](../../Android/archive/reports/zuxos-boot-scope-decision-20261231.md)只留误派记录，不纳入 Linux 待测。

---

## 2026-12-24 历史快照

> 下列 §0–§2 保留当时的读数和任务编号，不作当前派单依据。分主题快照：[Phosh](../../phosh/reports/experiments-review-20261224.md) · [传感器](../../kernel/sensors/reports/experiments-review-20261224.md) · [音频](../../kernel/audio/reports/experiments-review-20261224.md)。

## 0. 一页结论（按状态）

| 路线 | 状态 | 关键数字/读数 | 下一步（谁做） |
|---|---|---|---|
| kexec 暖启新核 panic（iris/PAS） | **已上机定位**（残留源已证实；底层保护层级未证实） | 触发 uevent=`aa00000.video-codec` add；`modprobe qcom_iris` 单因复现；panic 栈 `__pi_memset_generic ← iris_fw_load ← iris_core_init ← iris_open ← v4l2_open`；对照 a/b 后暖启存活 5 s 无 abort | 退出链 quiesce 方案调研（researcher，t-20261224-756996）；未证实项：`rmmod` 只走 `qcom_pas_shutdown` 为何足够、TZ/XPU vs PAS/IOMMU 层级、一次 `rmmod` 卡 D 态原因 |
| DTS/binding 审计（elden 0019） | **已上机（fastboot boot 零写盘）** | schema 诊断 1→0；5 个 binding 5/5 rc=0；iris 板级 `firmware-name` 生效（h264/hevc 各 24 帧 framemd5 MATCH）；wl2868c 5/5 supplies；BT `hci0 UP RUNNING`；触觉两路 FF_RUMBLE rc=0；运行 >379 s，failed=0 | 未刷 boot_b；`kexec-boot.sh` 假绿判据/`serial-fanout` 旧路径等债另修 |
| pstore ping-08 rebase（initrd 重叠 zone） | **真机守卫行为 PASS；原 UEFI/GRUB 路径未复现** | QEMU 4/4 + ramoops A/B PASS；真机守卫三段重叠 zone 被 ignore 并继续启动；生产恢复 `_b` 核；msg-style **RED**（继承 v1） | 原 Mu UEFI/GRUB 路径未证实；发前处理 msg-style |
| battmgr ping-01 v4 rebase（SDP power_now on） | **真机 A/B PASS** | base `power_now=111077708`；v4 `power_now` 不存在且其余属性/充控不变；+27/-2；checkpatch 0E/0W/0C；msg-style **RED**（继承 v3） | 发前处理 msg-style |
| ATL 真机/上游线（!379 / !383） | 已投 MR（!383 Draft，CI success）；设备运行时证据在 `atl/reports/` | !379 +124/−1 CI success；!383 +6/−0 CI success | 持有等评审 |
| phosh / sensors / audio | 见本节开头三份主题快照 | 各主题分列 | 子代理调研/真机重测/上游 review 跟进 |

## 1. 待下一轮测试 / 子代理调研 / 外发（跨主题汇总）

1. **真机重测已完成**：pstore/battmgr rebase（t-20261224-b84322 done）；pstore 原 UEFI/GRUB 路径未复现/未证实。
2. **调研已完成（待上游/后续实施）**：kexec 退出链 quiesce 方案（t-20261224-756996）；iio 25 s 超时归因已定位（t-20261224-b570a3）；libssc Message 130 解码与上游化建议（t-20261224-5b1709）。
3. **默认锁屏策略**：留给 guido；本仓只列[设想方案](../../phosh/shell/phosh-2018/drafts/phosh-2018-intent-20261224/lockscreen-policy-options.md)，t-20261224-a5be76。
4. **当日外发（2026-12-24）**：phosh !2018 描述、hexagonrpc PR #31 comment、iio #378 固件补充已发并回读落账；aw88461 v4 增量此前已发。
5. **未上机 / 未证实**：hexagonrpc B variant（判定不上机）、kexec `rmmod` D 态、pstore 原 UEFI/GRUB 路径；listener 畸形 RPC（23/23 PASS）与 App 网格单枚隔离已完成（见 topic 报告），未证实的仅人眼/录屏与最终因果。

## 2. 证据指针

- [kexec 暖启 §6–§8.5](../../forensic/reports/kexec-warm-boot-panic-test-20261222.md) · [DTS §4 上机读数](../../kernel/dts/reports/dts-hardware-audit-20261222.md)。
- [pstore rebase](../../kernel/general/drafts/pstore-ram-initrd-overlap-rebase-20261224/README.md) · [battmgr rebase](../../kernel/power/drafts/battmgr-sdp-20261129-v17-rebase-20261224/README.md)。
- [上游清单](../../upstream/versions/upstream-watch.tsv) · [12 月 23 日跟进](upstream-followup-20261223.md)。
