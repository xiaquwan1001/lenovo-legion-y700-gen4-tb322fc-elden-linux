# H03 4/4

RUN `elden-20261230T044140Z`；项目 `6e2c1cc1557ea14f1fcebf202532fc2f27b30ef5`；内核 `38d060ca77529cafec597c5858bb937b4a774b27`（父 `8e6c3adc3a617e5bc13163945af4cbece30ee0f3`，已含 v3）。2026-12-30 04:46–05:12 UTC，限主机四处差异，不含真机。对象树 UTS `7.4.0-debug-vk189-suspend-rustbinder-g38d060ca7752-dirty` 是种子配置遗留名，不作发布身份；未生成候选 boot，故候选 boot SHA 和 boot_id 无，未上机。只读对照 vk214 boot SHA `76168b18d39b34eae3a8bfcbf255c971ecbe0059c0665b43fba410d1a6e4cf70`。

## 四处判据

依据 H00 `source.tsv`、`owners.tsv`、`additional.tsv` 和 0007（SHA `ff3ec3e6131a30ac5cf016de96f4580da9edcd3415deef5db604b56de34dad4c`）。[decisions.tsv](decisions.tsv) 逐项列 0007 的 11/11 和同一 AW 绑定两次追加；下表的 `audit` 为从仓根 `export RUN=elden-20261230T044140Z TASK=H03; E=kernel/build/reports/artifacts/daily-$RUN/$TASK; python3 -B "$E/host-audit.py.txt"`，退出 0。[checks.txt](checks.txt) 含输入及输出摘要，证据完整 SHA-256 在文末。

| 输入 → 命令和退出码 | 实测 / 判据 | 证据 |
|---|---|---|
| `audioreach.c/.h` → audit、`python3 -B "$E/route-check.py.txt"` 各 0 | 原生 PCM 长度已为 `struct_size`；只注释分配器默认 1，静态服务发送时改源端口。13 个 SET_CFG 调用及 q6apm.c 的 5 个静态调用汇入同一发送函数；图动态端口和目的域未改。默认和 elden 的源码/DT 路由模型 6/6 符合预期，含 2 个错配。**模拟，不是 DSP 回包实测**。 | [模型](route-check.txt)、[对象反汇编](port-code.txt)、checks.txt:16–22 |
| `q6apm.c` → build objects、audit、`aarch64-linux-gnu-objdump -dr --disassemble=q6apm_send_cmd_sync` 各 0 | 单 GPR 注册；本配置反汇编从 gdev +868 取值写包 +8（src_port），域字节另写 +4。无全局端口变量或新导出；有效实例的 ID 即回包查找键。GRAPH_OPEN 失败撤 IDR 后释放；静态状态查询负值不再视为 ready。 | port-code.txt、checks.txt:12–20、[系列](series.tsv) 第 2 枚 |
| `q6apm-dai.c/.h` → build base / objects、audit 各 0 | 保留 prepare 内 stream lock、queue_ptr 与 in_flight 复位和 ring/boundary 限制；两处无时间戳写 flags=0，末包逻辑不变；PCM 的 PAUSE/RESUME 空分支不再宣称能力。两个对象 `q6apm.o`/`q6apm-dai.o` 摘要相对 BASE 皆变，只有注释变动的 `audioreach.o` 不变。 | [objects.tsv](objects.tsv)、[build.log](build.log):34–233、[原件](raw.tsv) 的 base-objects.sha256 |
| `aw88461.c`、Kconfig、Makefile、绑定 → 0007 单文件还原后 `git diff --no-index --numstat` 1（预期差异），audit、dt_binding_check、定向 dt-validate 各 0 | 旧 547 行到 BASE 657 行 +181/-71；不覆盖上游复位、ACF 校验、故障收尾、shutdown。当前文件 SHA `7a079c26b22d39d7f5888e50af00823650a9d611b6c284a26589193177aeb8a1` 与 BASE 一致。1 个 OF 匹配、1 个 I2C driver、Kconfig 和 Makefile 各 1 个挂钩，供 2 个 client。0019 放松 reset/firmware 和 dvdd 不合当前实现，0019.1 的 sync-flag 禁令已在。 | checks.txt:14–15,23–39、[路由](audio.tsv)、[板级需求](dt-needs.tsv) |

## 注册、回包与注销

- `drivers/soc/qcom/apr.c:527–571,596,614`：父 `qcom,domain` 决定目的域。无 PD 在 apr_probe 注册，有 PD 等对应 audio_pd 上线。按子节点 reg 取 svc_id；`apr_add_device:424–489` 写 `svc.id/priv`，在该 router 的 svcs_idr 精确占号后 `device_add`；失败撤号并 flush。`apr_device_probe:354–375` 先挂 callback 再进驱动，失败清 callback、flush。循环遍历所有子节点，**仅 disabled 保留旧服务不足**；H08 应使 elden 最终仅一对 3/7，其他板保留默认 1/2，避免与同 router 的 AMDB 3 冲突。
- `q6apm.c:893–942` 初始化锁、IDR、等待队列并 release 发布 driver_data，才发 GET_SPF_STATE；首次查询仍非致命。组件注册、子设备 populate 成功后才在锁下发布原 readiness 指针；populate 失败 depopulate 并撤组件。`q6prm.c:235–238` 复查 `state>0`，否则 defer。原有 readiness 仍是单实例接口，不据此声称支持多 DSP；端口本身每次按实例取。
- `audioreach.c:244–307` 初填 APPS 域 3、远端 APM IID 1；`q6apm.c:35–46` 在静态发送前把 src_port 设为 `gdev->svc.id`，目的域沿 `audioreach_gpr_dest_domain()`，缺省 ADSP 2。elden 请求 3→1、默认 1→1；PRM 已有三处 7→2 或 2→2。`audioreach.c:578–622` → `apr.c:133–153` 发送，按 opcode 等 5 HZ 秒量级（代码 `5 * HZ`，即 5 秒）。回包 `apr.c:311–323` 依 hdr.dest_port 查表，`q6apm.c:963–987` acquire 取 driver_data，0x02001007 更新状态唤醒。原 vk214 三份日志注册 3/7 各一次，Port(1) 未注册分别 1/2/3 次，0x01001021 超时 1/2/2 次，三份 candidate-state 均 no soundcards；日志短，不能证明每个包的来源或唯一因果。
- `q6apm.c:48–102,134–149` 用专用 graph_lock 串行查找/打开/撤号；上一实例终释时拒绝复活，避免旧补丁在他人已取引用后直接释放。`q6apm.c:737–809` 图另从 0x10000000 起分配端口；最后引用送 CLOSE，`gpr_free_port` 撤动态 ID、flush 后释放。PD 下线 `apr.c:576–600,377–388` 先走 `apm_remove`，在锁下撤自己的 readiness 指针、depopulate、注销组件（`q6apm_audio_remove` 先 unmap 再撤拓扑），之后总线撤静态 ID、flush RX。以上为源码审查，未做运行时并发/故障注入。

## 编译、绑定、固件与复核

- 仓根按任务 `tree-lease.sh take`，HEAD、父、树及配置摘要匹配；复制 `config-pstore-blk-20261214` 已含所需符号。`export PATH="$HOME/agent-utility/local-scripts/host-budget:$PATH" ELDEN_SLOT_STRICT=1 JOBS=5; command -v build-slot` 成功。四次均用 `KDIR="$T" BUILD_SLOT_OWNER="elden:$RUN-$TASK" flock -w 900 "$O/compile-1.lock" kernel/build/scripts/build-kernel.sh <目标>`，`T=kernel/cache/trees/active/daily-$RUN-$TASK`、`O=device/out/daily-$RUN` 取仓根绝对路径。目标和退出码在 build.log:3–33、36–192、195–233、234–262，分别 olddefconfig 0、BASE 3 对象 0、改后 22 对象 0、定向 dt_binding_check 0。30/30 配置实际为 y，另核 ARCH_QCOM、ARM64_BTI_KERNEL=y。22/22 各有 CC、非空 AArch64 REL、逐件 SHA，含 APR、QDSP6、SC8280XP、AW88461/ACF、WCD939x 和宏；C 编译无错误告警。
- 三个声学示例 DTB 均产出。首次手工精简 schema 缺 `component-common.yaml` 和 `sound-dai.yaml`，出现类型/前缀误报（原日志 `mk-audio-schema.log`、`dt-positive.log`）。改用入口生成的完整 processed-schema 定向核验，旧生产 DTB 153467 B 诊断 0；合成副本去掉 reset、firmware，加 sync-flag、第五条 SID 和空 widgets，5 类负例全部命中（dt-validate 仍 rc=0，以诊断判定）。完整 schema 生成另报 `soc/qcom/qcom,eud.yaml:148` 重复 allOf；该文件单验 rc=1，BASE/本树 SHA 同为 `28fc6d8cd49edc28fe32098103ccd098b62ba53d35409b8a79ff0017662ee0d6`，非本卡改动，未解。
- `alsatplg -d` 两份均 0。H00 生产 RD 与 vk214 内嵌 ramdisk 摘要一致；实际 RD 拓扑 **15380 B / 53cc16fc…**，不是仓内 18236 B / c6fffdbc…（后者多 RX_CODEC_DMA_RX_0）。均见 PCM 0/1/2、Secondary MI2S SD1 与 TX_CODEC_DMA_TX_3；不据 rootfs 同名文件断言实载。两功放共用 1792 B ACF；ADSP 与 DTB 非 hash、带数据的可装载分片长度 53/53、1/1 匹配，不代表 DSP 认证或出声。实际路径、UCM、ALSA/PipeWire 名和负例见 audio.tsv。
- 变更仅本卡树 `Documentation/devicetree/bindings/sound/{qcom,q6apm-dai.yaml、qcom,sm8250.yaml}` 与 `sound/soc/qcom/qdsp6/{audioreach.c,q6apm.c,q6apm.h,q6apm-dai.c}`，+54/-34。`git diff --binary --full-index` 分两枚导出至 `kernel/audio/patches/daily-elden-20261230T044140Z/H03/`，见 series.tsv；无 v3、代签或项目提交。`git diff --check`、两枚 `checkpatch.pl --strict --no-signoff`、本树反向检查和 `git archive BASE` 六路径至 `$W/replay` 后独立 `git apply --check` 及实际 apply、`cmp` 均 0，6/6 一致。未修改板 DTS、发行配置或公共台账。构建槽读回无本卡占用，两个仓无暂存；保留树和 `$W` 给父会话。未操作设备，无需恢复设备状态。
- **未证实/未上机/未部署**：候选 DTB 与完整内核未构建，交 H08/B01；`sc8280xp.c:431–475,941–946` 的 sm8750 未显式置 mi2s_bclk_enable，`audioreach.c:1019–1027` 设内部 WS，不能凭 DT bclk 证明引脚出波。D03 晚采样和实体左右低音量、非 monitor 录音、静音负例均未做，不能把 quick SKIP 计通过，也不能断言无卡仅此一因。未做 QEMU、实播、录音、重启或部署。

## 证据 SHA-256（相对本目录）

原始日志的相对仓根路径、UTC 文件时间、大小和 SHA 见 raw.tsv（历史文件 mtime 非设备启动时间）；`.log`、`.fragment` 被忽略，附同内容 `.txt`。

```
d1aa088eafee98538c392d602aa85dc1b4ba06bd11d4b2124551895de71df5dd  decisions.tsv
3065c88a999f9098a5e7a8848bdc6f87dd7707084a0a3a3a8523f86210783060  dt-needs.tsv
071cfba6576a4dc66ab1a9deafe37327230774e180d91fe2aecf76761b1ad70f  audio.tsv
3eecc7d76a591722ce669958288335857cdd883066834b08bcfadf38f50249ab  config.fragment
d347e91e1627cb504c4f1e21ee5be41dee3e9bc48228df095b695e0ec824da22  series.tsv
d7c945bd035a1e4e5d5a3217ae34f253c71cc9e358cd08498059e8b8ecda0a5f  build.log
96c21b15628af3f403dc50d54ca54200cb436a5dc2de98e8571885e49eb1b910  objects.tsv
0e89658191d2fb0b396b23684511a32e792d8ad453b93f78614020d14b3591de  port-code.txt
9c94ffdd945a6bb06e70ea2aab49df4b28e44777eb0894d0f787bd2a86e12020  host-audit.py.txt
ee0f8962ce31c108a645f63e2fc5affdc3c401d60e860ec3208b167b87742da0  checks.txt
71c03c5257f99a7d4a4ba3048d7c2e67064acfe59881f5df5f7de562b03e4556  route-check.py.txt
c3c0f618111af4ee376c911253466c349eae152821294db90612bbf77ffde227  route-check.txt
c48422e1a658321017e2dfc1340fcd4ba132460aff3040cbab7101b61a208137  replay.txt
1c40667712fdaa463161aea65b1018db426604e136b785fb7b5e2e8e3f0e8f9b  raw.tsv
```
