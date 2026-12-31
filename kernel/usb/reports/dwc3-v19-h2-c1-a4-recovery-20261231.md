# H2-C1 A4.0：UFS 普通对照写前保护与失败恢复（2026-12-31）

**主机隔离 40/40，只有正常闭环 1 例返回 0；39 个负例均非零。真机 0 轮，真实块写 0 次，新增故障入口 0。** [控制脚本](../scripts/hs-mux-h2-ufs-late.sh)只保留普通重启路径；本次未上机、未部署，H2-C1 根因未证实。不能用这些数代替 [A4.1 审查或 A4.C 硬件对照](dwc3-v19-h2-c1-a3-dispatch-20261231.md)。

## 写入和停线边界

1. 任何已设置的 `H2_BLOCK_PART` 都在入口拒绝。按 [A2 普通对照](dwc3-v19-h2-c1-a2-routes-20261231.md) 锁 `pstoredump` 125829120 B，绝不按旧规格放宽到 128 MiB。先核生产 UTS、租约对应序列号、boot UUID、机型、`_b`、pstore 及单口门。目标必须是 `sda` 的真实分区，检查节点与 sysfs 设备号、父盘、分区号、标签、起始位置、分区和整盘容量、4096 B 逻辑扇区、holders、挂载及 swap。拒绝非预期布局，不跨容量套用表。
2. 部署变体前，私有输出目录保存 `gpt0-primary.bin`（头 6 LBA）、`gpt0-backup.bin`（尾 5 LBA）、`part.backup.img` 全量、`sector` 首 4096 B、`part.orig.sha256` 和 `rollback.txt`。验证两表头 CRC、互指、盘 GUID、分区数组 CRC 与内容相同，唯一目标项与内核几何一致且其他项不覆盖它。回滚单含原生产身份摘要、盘/分区 GUID、几何、同轮 challenge、文件哈希和恢复范围；写前同步到盘，进程另持回滚单哈希。设备独立复读 GPT 双表及全分区核对，ARM 前和恢复前重验本地文件；两次写均在同一条设备侧命令内重新核身份、几何、双表哈希和当前全分区哈希。**没有 GPT 写路径。**
3. RAM 分别要求 `USB_DWC3_H2_LAB`、`PROVE_LOCKING`、`LOCKDEP`、`DEBUG_ATOMIC_SLEEP` 精确 `=y`。加载命令失败也尝试在同机同分区读取 `arm.bin`；不在可能仍有写者的 RAM 环境回滚。ARM 合格才发一次普通重启，190 秒从请求前起算；失联或未见不同于两次旧启动的新生产 UUID，停止，绝不重发。
4. 回生产先保留 `line.bin`、`line.txt`、`result.txt`，以 [A3.2](dwc3-v19-h2-c1-a3-frame.md) `--arm-frame` 联验，**原行资格与恢复资格分开**。只有逐字节等于已验 ARM，或同轮 UUID/challenge、长度、填充、CRC 均正确的 v1 LINE/诊断帧，才可进入恢复检查。当前全量 SHA 必须等于“实读 512 B + 原备份自偏移 512 至末尾”；任何额外差异都拒写。仅把原始首个逻辑扇区写回偏移 0（其余字节已证未变），`fsync` 后读整个分区核对原 SHA，记录 `restore.txt`。严格联验失败即使恢复一致也返回非零；重启请求返回错误也不报成功。
5. 进入窗口后失败，`EXIT` 只做主机 `STOP.txt`、窗口输出收尾和退出码传递，不在 trap 做设备操作。保留整个输出目录，禁止重试或自动刷表；通知操作人按 `rollback.txt` 独立复核。若是失联、身份漂移、未知帧、备份变化、写回报错或读回不符，不能宣称恢复。没有脱离本轮的自动恢复入口。输出含私有身份和分区内容，不外发。

## 隔离结果

[测试](../scripts/hs-mux-h2-ufs-late-test.py) 取控制脚本实际门禁、POSIX 助手、备份、帧联验和恢复段执行，移除租约、传输、部署、引导及屏幕操作，使用受限 PATH、独立临时目录、合成双表与普通文件。正常例完整 120 MiB；负例把脚本副本及夹具容量同步缩至 1 MiB，保留 4096/512 B 边界。测试在临时目录销毁前断言事件顺序、退出码、是否出现最终 PASS、留存文件及恢复内容。计数是**每例**模拟 ARM / 晚期帧 / 恢复 `dd` 尝试次数；重启列只计普通请求，不是成功次数。`dd-error` 为一次尝试、零次成功。非零码按本次桩返回，真实传输错误码可不同。

| 场景 | 例数 | rc | ARM/晚期/恢复 | 重启 | 留存与判读 |
|---|---:|---:|---:|---:|---|
| normal | 1 | 0 | 1/1/1 | 1 | 双表、全备、配对帧及全量读回一致 |
| override | 1 | 2 | 0/0/0 | 0 | 入口拒绝，无窗口 |
| wrong-label、wrong-size、wrong-gpt-name、missing-gpt、split-gpt、gpt-crc | 6 | 1 | 0/0/0 | 0 | 留窗口及已读片段，不把残件当可用备份 |
| bad-backup、changed-backup、changed-plan、remove-gpt、stale-part | 5 | 1 | 0/0/0 | 0 | 截长、等长篡改、计划变化、缺表或当前块非原状；留现场，不加载 |
| 四个配置分别缺一个 | 4 | 1 | 0/0/0 | 0 | 留全备及 RAM 检查输出 |
| bad-arm、insmod-error | 2 | 1 | 1/0/0 | 0 | 留全备及可读 ARM，RAM 不恢复 |
| offline | 1 | 1 | 1/0/0 | 1 | 留全备、ARM 和请求，无新生产身份 |
| arm-only | 1 | 4 | 1/0/1 | 1 | 留两次同字节 ARM，恢复核对一致，无 LINE |
| bad-line、diagnostic、before-arm、wide | 4 | 4 | 1/1/1 | 1 | 留原帧和拒绝原因；可归属，恢复一致，证据不合格 |
| bad-crc、wrong-uuid、wrong-token | 3 | 1 | 1/1/0 | 1 | 留全备和原帧，归属不明 |
| drift-serial、drift-boot、drift-gpt、drift-size、drift-disk、drift-part、drift-tail、bad-staging、late-backup | 9 | 1 | 1/1/0 | 1 | 已存证；恢复前身份、双表、几何、尾部、临时扇区或全备不符 |
| dd-error | 1 | 8 | 1/1/1 | 1 | 写失败码未被清理命令掩盖，留全备及帧，停线 |
| readback | 1 | 1 | 1/1/1 | 1 | 等长尾部不一致，保留期望与实读哈希，不重写 |
| request-error | 1 | 5 | 1/1/1 | 1 | 请求报错但新生产身份与块状态明确，恢复一致，不计成功 |

从仓根复跑（仅主机文本及临时普通文件）：

```sh
cd kernel/usb
bash -n scripts/hs-mux-h2-ufs-late.sh
shellcheck -e SC1091 scripts/hs-mux-h2-ufs-late.sh
python3 -B scripts/hs-mux-h2-ufs-late-test.py
# PASS 40 isolated cases
```

初次隔离测试在 `backup` 阶段退出 1、零写：宿主多调用工具拒绝 `stat-real` 异名软链，改为桩按原名调用后 36/36，扩展后 40/40。初次 ShellCheck 提示未跟随外部库及原远端 awk 引号；仅排除外部库跟随提示，远端字面量已局部标注。`bash -n` 与上述 ShellCheck 均返回 0。

**限制**：模拟不验证实际 UFS 持久性、设备命令版本、真实 GPT 布局、链路计时、桥锁、模块或内核行为。读回是 `fsync` 后全量 SHA，并非断电再读；锁和身份复核不能消除外部并发写者的竞态。部分写入、未归属帧及人工救援后的恢复仍需现场独立确认。未执行新 QEMU、真机或生产操作，未修改历史证据，未提交。
