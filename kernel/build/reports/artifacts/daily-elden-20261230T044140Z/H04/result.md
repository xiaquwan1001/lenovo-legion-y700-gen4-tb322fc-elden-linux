# H04 7/7

7/7 指 H00 标 review 的 6 个 ath12k + 1 个 hci_qca 源码决策与编译，不是 7 次真机通过。RUN elden-20261230T044140Z；项目 6e2c1cc1557ea14f1fcebf202532fc2f27b30ef5，内核 38d060ca77529cafec597c5858bb937b4a774b27（父 8e6c3adc3a61，已含 v3）。04:46–05:08 UTC，2026-12-30。对象树 UTS 7.4.0-debug-vk189-suspend-rustbinder-g38d060ca7752-dirty 仅为原片段衍生，不是候选；未制镜像无 boot SHA，禁接设备无 boot_id。

- H00 source/owners/additional 与 replay、0001/8/9/11/19、CONFIG 摘要核对和 tree-lease take rc=0。仅按 --include 指定路径取件；初次 awk 选路转义错误，导致 0019 单独试贴 rc=1，git diff --exit-code=0 后按明确路径先 0009 再 0019 成功。原始日志、时间与 SHA 见 raw.txt。23/23 路径决策见 decisions.tsv（行号相对本卡完成树）；0019 同一 BT 绑定合并，不重复路径。review：core.h 尾增 rev、hw.h 保留 unified、qmi.h 独立 TME 区、qmi.c 复用分配清理及 ext 下载、wifi7/hw.c 新 HTC/内存字段、wifi7/pci.c 专用 32 MSI 表、hci_qca.c 新 sequencer 与外围下载。各对应 .o 见 objects.tsv。
- PMU pwrseq_qcom_wcn_of_match → pwrseq_wcn7861_of_data；aarch64-linux-gnu-nm 与 readelf -sW rc=0，PMU 表 2200 B、专用数据 72 B、QMI 调用 U 对应 PMU T 导出；wifi7 ID 表 200 B，readelf -x .rodata 见 cb170000 0e110000、32 向量 4 用户 (3@0,10@3,1@13,18@14)。BT OF 表 2800 B，7861/7850 数据分别是 0xf80/0xfa0，均 32 B；0019 先专用后 7850，后者只共用 UART/供电接口，不能代替外围固件。旧 qcom,msi-iova 未找到读者，不要求 H08 加。dt-doc-validate 四个改动 YAML rc=0、无诊断；见 build.log。供电、固件文件及 D04/D08 判据、有限超时、用户态依赖见 dt-needs.tsv、radio.tsv。初始化错误不能由 Wi-Fi 8 -22 或 USB SSH 推断。
- 按任务共约取 T、O；PATH 前置 $HOME/agent-utility/local-scripts/host-budget，ELDEN_SLOT_STRICT=1 JOBS=5，command -v build-slot 成功。每次从仓根 KDIR="$T" BUILD_SLOT_OWNER="elden:$RUN-$TASK" flock -w 900 "$O/compile-0.lock" kernel/build/scripts/build-kernel.sh 后接 olddefconfig 或 build.log 的 targets 行。olddefconfig rc=0，awk 精确比对 29/29，BTI_KERNEL=y；配置 SHA 829f51e4c260284f7eb5a29b066d137c436156d2ac74b95a910144f9dc751773。6 个独立目标及 ath12k/ 第一次编译 rc=0；复核 serdev 只 clear SENDING 无 wake_up_bit 后改有限 TX 轮询并保护 QMI 下载失败不被 READY 覆盖，再编 rc=0，均无编译告警错误。两轮 CC 去重并 test -s、sha256sum rc=0，55 个实际 .o；统计时首条 awk 路径转义出错，改用 index 取前缀。无裸 make。
- 唯一正式增量 kernel/wifi-bt/patches/daily-elden-20261230T044140Z/H04/0001-wcn7861-peach.patch SHA 279d52307c0e34086ddb8c2a2c0a2fc7977ad17978f61967a4af252fc463dbeb；git diff --binary HEAD + 新头 --no-index。git -C "$T" diff --check、apply --check -R、apply --check --cached（干净基线索引，无写入）、diff --cached --exit-code 均 rc=0；apply --numstat 23 路径。树留给父会话，无项目暂存、提交、代签、共享 DT/配置/台账更改。无设备变更可恢复。build.log 与 config.fragment 在忽略规则内，实际文件在本目录，需保留。

未解/未证实：固定 MSI 地址无实现；固件存在性、供电时序实效、关联配对、控制器 deep sleep 位清零的待机耗电和系统恢复、rescue 安装未证实。未上机、未部署；无模拟输入，无实体观察。H08 核 DT，B01 全链链接，D04、D08 真机。日志为主机对象构建，未执行设备测试。

证据（本目录，SHA-256）：

    434781aae88705d7123d89d9427dad336deaf1e2cc72e0458022ceef1ab9492d  decisions.tsv
    b151ac21051e5a4c5d6b7844c7b0f73e43e2ba1a38865ca645b37d2b69762aad  radio.tsv
    d4e372a06d65ef9411cf1f6fae1898d652f4838298637a568bc2ca88002ba9c2  dt-needs.tsv
    5940d43cdab3c25ec7d3347e39d5927401a694a48ea70af6581bdd00cdf83b11  config.fragment
    af8c8fa367069368defc9c7214e96b34df60331268559e629de12590e35fd577  series.tsv
    ea34eb2ba7aee05f235c3a7e7c1388c8880f874057ed2f44b335a18917441eaf  objects.tsv
    f266dce8d35387f452bb44961ac879b194b43f14923412f6290b2959b1ff03d8  build.log
    84aab43c66b0ac03107f453ab13ef8752b5c6015d74d09830bd5ce4fcfa5df8b  raw.txt
