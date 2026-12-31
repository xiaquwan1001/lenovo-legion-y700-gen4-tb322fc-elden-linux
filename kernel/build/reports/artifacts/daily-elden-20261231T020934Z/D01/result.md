# D01 2/3

**3 次 RAM 启动、3 次恢复、4,642 次单触发，0 次 vblank timeout；第三轮 UI 预热失败。** elden-20261231T020934Z，仓库 55ffcb044b，2026-12-31 02:25:56–02:45:55 UTC。执行器 rc=1，恢复 rc=0。未签收、未常驻，不补跑。ABL 临时启动不是 GRUB 或断电冷启。

## 只改一处内核源码

- [身份](../B01/identity.tsv) vk217 304cfe78173c，boot SHA-256 361f0e7845b537a0d5ffeee8081620fbb23c5dd51654ad2d15f49fccda789725。[前 26 件](../B01/series.tsv) 重建 vk216；仅新增[共享 CTL 补丁](../../../../../display/patches/20261231-sm8750-dsi-shared-ctl.patch)。DTB、ramdisk、cmdline 相同，配置只变 LOCALVERSION。保持 50 ms 和原故障词。新 UTS 全量模块首次预部署，后两轮只读；[3 × 1522](deploy.tsv) 路径、SHA、vermagic、modules.dep 一致，1360 引用可解析。独立模块目录保留供复核，未覆盖生产。
- [QEMU](../Q01/matrix.tsv) 10/10 仅 virt。[生产基线](../D00/result.md) 独立测量。[轮次](rounds.tsv) b98e0dc0、48c1b1d1、152957c5 均 22/180 s 到 SSH；六次采样 61/181、61/180、61/181 s 有 /init、桌面进程各一、render/ALSA/FastRPC；failed、[故障词](dmesg.tsv) 均 0。三轮 [服务](services.tsv) 与 health 均 rc=0，SCMI 0–5、6–7，BT 逐机临时补给后地址匹配、已上电；FastRPC 监听 1、拒绝 0、重启 0；临时 hapticd 运行。不是裸核蓝牙、配对或振动验收。

## 触发次数与超时分开判

[三轮及六次生产对照](trace.tsv)：[离线统计](../../../../../display/scripts/dpu-boot-flush.py) 在同一任务的 msm_atomic_flush_commit 与随后 wait_flush_start 之间，检查 DSC 参数恰为 1→2、接口顺序、掩码。候选分别 1579、1565、1498 次，全部仅 intf_idx=2、ctl_idx=1，BIT(22) 均有、主口 pending 最高 1，无从口 trigger（不是读取从口计数为零）。9,284 次 DSC 设置，7,890 次 CRTC vblank 回调，物理等待提交前 9,278、提交后 9,284，合计 18,562 个返回均 0；无丢记录、未闭合提交、underrun 或 frame timeout。计数是软件事件，不等同于硬件呈现帧数或物理总线写次数。

[同一采集器](../../../../../display/scripts/dpu-flush-trace.sh) 由[临时单元](fixture/elden-dpu-trace.service) 启动。三段 mono 窗口分别 6.514–58.517、6.721–58.722、6.338–58.339 秒；phoc 设模日志分别 7.684、7.552、7.506 秒，1904×3040 @165 Hz。不是全程跟踪；60/180 秒另看 dmesg。[旧生产六次](../../../../../display/reports/artifacts/dpu-flush-20261231T011320Z/result.md) 同法复算 8,802/8,802 双触发、也无超时；[旧 vk216](../../daily-elden-20261231T004626Z/D01/result.md) 首轮 13.182、13.240 秒两条 400000/-110，无同窗 trace。生产核不是 vk216，本次多了被动跟踪，不是随机配对试验。**单触发生效；间歇超时与重复写的因果关系未证实。**

## 阻断在 GTK 预热，不是蓝牙控制器缺失

- quick 8/0/2、8/0/2、9/0/1。前两次无 toplevel，第三轮已开设置；ui-row 非 quick 项。[第三轮 health](round-3/candidate/health.txt) 有 ui_fixture=ready。[--ui 9/1/0](round-3/ui-failure.tsv)，[事件](round-3/events.tsv) 045-ui 于 02:43:48 rc=1，未进入 candidate-run。执行器非零时不产 ui.json，轮次表 UI 栏为短横，另从原始 JSON 提取失败明细。
- [探针](../../../../../../phosh/gtk/gtk-10837/scripts/gtk4-row-probe.sh#L363-L396) 锁已获取，device.log 有 pointer、row_index=2 和两件 put，仅此三行；device.err 仅六次锁日志。无 prime_index 或 run=1，无目标前后图。第 372 行把预热 stdout 丢弃，失败归并为 3，dev_rc 缺值又回填 lock_rc；不能推断没拿到锁、物理点按无效或目标页没切换。[原件索引](round-3/ui-private.sha256)。下轮先保留 prime 的文本输出与真实 rc，在相同设置页和屏态独立对照，再开新 RUN。未读图、未用替代路径冲抵失败。
- [执行器](../H09/mock.tsv) 52/52、[用户态桩](fixture/tests.tsv) 27/27。统计器初版测试误期望唯一触发跨线程时返回零，实际拒绝无有效编码器，改为断言拒绝；[四项测试](../../../../../display/scripts/tests/dpu-boot-flush.py) 4/4。原始证据仅在本机 device/out/daily-elden-20261231T020934Z，见[摘要](../private.sha256)。

## 恢复

三次普通重启回 25687077、60d0229b、b7f0c425，原 UTS、b、boot_b d7265948、GRUB 06c23a40 不变。无刷写或切槽。前两次 blank 先 On/4，后续独立读回均 Off/4；[适配器](../../../../../../device/fixtures/adapters/screen.sh#L48-L60) 将早期读数追加在后，不能直接取末两行。第三次均 Off/4。按 seal 撤销 trace、蓝牙、传感器、触觉和 UI 临时件；[recover](round-3/recovery.QpnGyF7ulp/identity.tsv) 复核临时件、探针无残留、[failed=0](round-3/recovery.QpnGyF7ulp/cleanup.tsv)、[熄屏](round-3/recovery.QpnGyF7ulp/screen.txt)，租约 free=1。生产 hapticd [原缺件 203](round-3/recovery.QpnGyF7ulp/services.txt) 仍在。

仓根复核（原件需同机，199 对命令输出和错误流）：

~~~bash
export A=kernel/build/reports/artifacts/daily-elden-20261231T020934Z
python3 -B "$A/D01/recheck.py.txt"
python3 -B kernel/display/scripts/tests/dpu-boot-flush.py
python3 -B kernel/display/scripts/dpu-boot-flush.py "$A" --control device/out/dpu-flush-20261231T011320Z | diff -u "$A/D01/trace.tsv" -
(cd device/out/daily-elden-20261231T020934Z && sha256sum --quiet -c "$OLDPWD/$A/private.sha256" -c "$OLDPWD/$A/D01/round-3/ui-private.sha256")
~~~
