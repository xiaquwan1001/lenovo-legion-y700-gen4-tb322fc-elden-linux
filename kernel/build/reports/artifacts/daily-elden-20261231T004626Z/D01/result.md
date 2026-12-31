# D01 0/3

**1 次 RAM 启动、1 次恢复；2 条 vblank timeout，首轮 rc=65，恢复 rc=0。** 2026-12-31 01:01:14–01:07:34 UTC，RUN elden-20261231T004626Z，仓库准备基点 77a59b0753。按[验收约定](../../../../drafts/vk214-daily-acceptance.md#d01-预部署三轮独立-ram-启动与恢复)停止，不补跑，不签收；quick/UI 未进入，后两轮未上机。不是冷启动或 GRUB 候选启动，不建议常驻。

## 不是蓝牙超时

- [身份](../B01/identity.tsv) 69c52fc03802，UTS 7.4.0-debug-vk216-suspend-rustbinder-g69c52fc03802，boot SHA-256 f36642267452c075533acd45d560791ac0551526113ba0634375154f1d06ab19。[QEMU](../Q01/matrix.tsv) 新跑 10/10，仅 virt。[生产核](../D00/result.md) 重新测量。已存在的候选模块目录只读核验，[1522/1522](deploy.tsv) 路径、内容、vermagic 及 modules.dep 集合一致，1360 个引用均可解析，未覆盖或重装。
- [事件](round-1/events.tsv) 软进 BL → b 槽闸 → device-ctl fb-boot 各 rc=0，[SSH](rounds.tsv) 21/180 秒，boot_id 58f83111-d8c3-4c2f-ab6b-7841b37cf137。UTS、cmdline、实载 DT 符合；[61 秒](round-1/sample-60.tsv)、[181 秒](round-1/sample-180.tsv) 均有 /init、桌面三进程各 1、render/ALSA/FastRPC、deferred 和 failed 均 0。[故障词](dmesg.tsv) 两次各 2 条，**重复读取同两条**，非四次。未见 panic、OPP/调频、SMMU、模块或固件故障词。
- [单调时钟](timeline.txt) 13.182062、13.240321 秒分别报 `vblank timeout: 400000`，紧随 commit done -110。源码 dpu_encoder_phys_vid.c:536–553 等 flush 寄存器清零 50 ms，%x 打印 0x400000，**不是 400000 ms**。同机 D00 生产日志也有同签名 4 条，另有 PLL 锁失败 4 条；[上批](../../daily-elden-20261230T152154Z/D01/dmesg.tsv)候选计数 0。窗口不等长、样本少，既不能断言新增回退，也不能因生产出现就忽略。本批不改零故障门。下一步单独对照开机前 60 秒的 DPU CTL、接口刷新、VSYNC IRQ、commit 和 DPMS 时序，按硬件版本核 flush 位定义，不凭 BIT(22) 推断光标或面板根因。
- [健康检查](round-1/candidate/health.txt) rc=0。WCN7861 两次 setup 23.905/48.331 秒；24.924 秒确认缺地址，49.066 秒单元确认地址匹配且已上电，约 24.14 秒，超过旧 19 秒、在新 45 秒内。临时补给，非裸核，不证明配对、重连或多次稳定。SCMI 0–5/6–7；FastRPC 等 1 秒、0660、监听 1、权限拒绝及重启 0。[四项服务](services.tsv) 两次均 active。

## 临时补件与恢复

- [原始检查](pre-haptic.txt)：生产 hapticd 启用但缺程序，203/EXEC，单元、前置、配置摘要分别与仓内同名件一致。按[配方](../../../../../../distro/packaging/elden-userland/build/elden-hapticd.sh)主机重建，符合 MANIFEST。仅将受 seal 保护的临时 ELF 以新硬链接暴露给已启用服务；拒绝覆盖、替换件、额外链接和异名摘要。[出发](round-1/baseline/stage.txt)原服务自行重试后运行，候选核对 MainPID 的 exe 同 inode，0 重启；[回生产撤销前](round-1/baseline/unstage.txt) running、0 重启。未触发马达测试。**撤销后原缺件仍在**，[读回](round-1/recovery.HLQo4AVtUw/services.txt) auto-restart、203，常驻修补未部署。
- [前](round-1/pre.tsv) → [后](round-1/post.tsv) d6d4a515 → beff2be8，普通重启，原 UTS g0c176e8fd5eb、b 槽、boot_b/GRUB 摘要与 D00 相同，未刷写、未改槽。[recover 身份](round-1/recovery.HLQo4AVtUw/identity.tsv)、[临时件清除与 failed=0](round-1/recovery.HLQo4AVtUw/cleanup.tsv)、[熄屏](round-1/recovery.HLQo4AVtUw/screen.txt) Off/4，dev-lease free=1。首次调用 recover 漏轮号在主机参数检查退出，补轮号 1 后验证，未强解锁。
- 正式 round-1 之前曾因 D00 报告摘要少一位被 H09 拦截，0 设备命令、0 轮次；[独占恢复读回](../D00/precheck-recovery.txt) 与 D00 post 同一次启动。撤回 D00 签收、按实物改正文并重签，在[启动器](../H09/launch.sh.txt)前移四项 anchor 检查，H09 自身检查不变。隔离桩最初碰到只读挂载、目录模式和跨文件系统链接，按真实同一文件系统调整桩而非放宽设备检查，[27/27](fixture/tests.tsv) 含外来同内容异 inode 拒绝。

## 仓根复核

[精简文本](../manifest.sha256)；[原始日志摘要](private.sha256) 相对 device/out/daily-elden-20261231T004626Z/D01，另有[主机与前检索引](../private.sha256)。原始地址、设备序列与完整 journal 不入库。输入表前四件为与实跑脚本逐字节一致的归档路径。

~~~bash
A=kernel/build/reports/artifacts/daily-elden-20261231T004626Z
(cd "$A" && sha256sum --quiet -c manifest.sha256)
python3 -B "$A/Q01/check.py.txt" | diff -u "$A/Q01/matrix.tsv" -
bash distro/packaging/elden-userland/build/elden-hapticd.sh
sha256sum --quiet -c "$A/D01/fixture/inputs.sha256"
bash "$A/D01/fixture/offline.sh" | diff -u "$A/D01/fixture/tests.tsv" -
python3 -B "$A/D01/recheck.py.txt"  # 需同机原件；61 对输出、模块、服务、故障词、身份与恢复
~~~
