# H06 10/10

RUN `elden-20261230T044140Z`；项目 HEAD 6e2c1cc1557ea14f1fcebf202532fc2f27b30ef5；内核 BASE 38d060ca77529cafec597c5858bb937b4a774b27（含 v3，父 8e6c3adc3a61）。本卡仅主机对象 UTS `7.4.0-debug-vk189-suspend-rustbinder-g38d060ca7752-dirty`，非候选身份；未打包，boot SHA 无；未上机，boot_id 无。分母为 8 CAMSS + 2 WL2868C review，另核编译。时间 UTC。路径相对本报告，补丁相对项目仓根。

- H00 source/owners/additional 摘要与报告一致；按 source.tsv 所列 REPO/BASE 在仓根 tree-lease.sh take，核 HEAD、复制 CONFIG，rc=0；输入 11 份 SHA 全匹配，见 [lease.log](lease.log)。所辖 38 路径（26 forward/2 reverse/10 review）及 5 补充共 43/43 与两表 (series,path) 集合一致，Python csv 断言 rc=0，逐行查命中行号，见 [decisions.tsv](decisions.tsv)。用 git -C "$T" apply --check 及 apply 加 [replay.log](replay.log) 内 --include 路径逐组执行 0003、0004、0012、0015、0016，均 rc=0，review 手工移植或用上游。无整桶覆盖。
- CAMSS 8/8 见 decisions 中 review 1–8。CSID 电源回滚和非 ISPIF 同索引配对用上游；980 使用原生 reg_update/addr_update、csid_index、SOF 计数和 CSID 事件，不叠旧 VFE event；5 个显式 ID、6 PHY、3×3+2×4 RDI。Gen4 要求两首缓冲、256 字节对齐，保留 dma_contig。两传感器各 set_fmt/get_selection 含 const client_info，init_state 各以 NULL 调用 set_fmt。电源开启/时钟失败逆序关已成功的资源并返回原错；旧 sensor power_off 逐路 disable 返回值未单独传播，不能证明断电无异常。
- WL2868C 2/2 见 review 9–10，git diff --exit-code HEAD -- drivers/regulator Documentation/devicetree/bindings/regulator/willsemi,wl2868c.yaml 与 0019 该 binding 反查均 rc=0；控制电源非 -ENODEV 错误不能用缺供电 fallback 掩盖。供电五输入、CCI、MCLK、Iris 需求见 [dt-needs.tsv](dt-needs.tsv)，基于 0001、0019 和 dts-hardware-audit-20261222.md:63–77 历史文本，非本批读回。
- Iris：S_FMT 两支重算 min_count 后才同步控件和队列（修正旧贴顺序），保留 UBWC 选择和可见 crop；初始默认 Rec.709，HFI 源变更可重写色彩。两队列独立清序号，正常完成递增；Gen2 区分首个布局不变且缓冲足够的早启、VP9 seek、真实变更；非通知空 PSC_LAST 重排队而非出帧，真实 LAST 共享 EOS 去重。nm 核对两合成对象含 csid_ops_980/vfe_ops_gen4/csid_sof_event 和 iris_vdec_src_change_complete/iris_vdec_update_min_capture_bufs/iris_vb2_signal_eos，rc=0。板级 firmware-name 覆盖通用默认。
- [config.fragment](config.fragment) 22 项均已在 H00 CONFIG，先验 grep -xcFf、olddefconfig 后 sort/diff 22/22 rc=0，BTI_KERNEL=y。仓根 export PATH="$HOME/agent-utility/local-scripts/host-budget:$PATH" ELDEN_SLOT_STRICT=1 JOBS=5；command -v build-slot 成功；[build.log](build.log) L2/L35 原入口（T=kernel/cache/trees/active/daily-$RUN-H06，O=device/out/daily-$RUN，均按仓根展开），两次 flock compile-0 + build-kernel.sh 均 rc=0，0 error/warning。两目录 qcom-camss.o、qcom-iris.o 和 5 个独立 .o（gc08a8/s5kjns/gt9764/wl2868c-regulator/mc-entity）7/7，日志 CC/LD [M] 路径逐个 Python read_bytes 查 ELF magic 与 e_machine 183 共 70/70 rc=0，字节及 SHA 在 [objects.tsv](objects.tsv)。
- 增量：临时 GIT_INDEX_FILE=$W/export.index read-tree BASE + add -N 新文件，git diff --check、git diff --binary --full-index BASE 按目录导出四枚 [series.tsv](series.tsv)，sha256sum -c 与独立树 git apply -R --check 均 rc=0；33 个改动/新增内核路径、HEAD 与无暂存读回见 [checks.log](checks.log)。项目仅新增本目录证据及 series 列出补丁；未改板 DTS/dtsi、发行配置、台账，未签未提交；保留租树待父会话净基线正向重放与释放。无设备/部署变更，无需恢复。
- 未解/未证实：旧传感器断电错误传播、SOF 与完成并发、用户态是否订阅 CSID 而非旧 VFE、动态格式和运行时供电须实测。未做：整核、模块安装、DTB、schema、QEMU 和真机。SKIP 无，模拟输入无，物理观察无。未上机、未部署。[media.tsv](media.tsv) 是按 camera-frame-gate.sh 的预期，不锁节点编号；H08 合板、B01/B02/Q01 后由 D06 核实 media 图和总线号、前后各 3 次出帧、H264/HEVC 各 24 帧同序同格式哈希全合，0 fallback/PAS/IOMMU 异常。加载不等于出帧。

## 证据 SHA-256

原始日志 W=device/out/daily-elden-20261230T044140Z/H06：04:46:30–38 lease.log 06af48685ee5a532030c39e3f4537296be8e0ad047ec59b2ce962741b531aeac；04:54:29–32 olddefconfig.log 3a0d68d9b08b3f4cbfa37a13939eea233a046bc07431ae87396aea970bbef6c0；04:55:47–04:56:09 objects.log 2505425a26a50b89cf6992f979366e4939b559b197b3a54f764bd79203fe5194。下列本目录日志内含 UTC 时间；build.log 去仓根前缀。

```text
d4e85b67b9a6e6e02fd12247d3ab7de96b29fb3d6f64d43057ae23fbc1310d7b  build.log
b4828b3b905d3928393c9f28ba36a9a24ada0a1b95495608fa304c1e94056921  checks.log
b8b0b561ce20d0c1d1f58bcb902196e57f4adddb84e02385d5590bcd5f2b8e09  config.fragment
a3179467e44cbb2c7f5aa9a4e4d77d33cb923205475b6608dcb68abc440ebb03  decisions.tsv
e3556dc065f472b9b42b7f8160fb1101991c0dbd476790188e9f14d7b30beb40  dt-needs.tsv
ddce625d8644136015db0b799c04a6ba75acca59cba5b92bb3d1c022a2b4771e  lease.log
de91d2ea4e763f7c2c2cb7f6e9bd8032cd7843c532864b48384d2085e94b7f58  media.tsv
528777e89edb5204ef87b484c3645b98da2fc054ab59485c1a8ee08995f78802  objects.tsv
0405166e419b506ad776daa9a56047a5d00c981f1d7ef5f062a7f78685ad6a67  replay.log
3b8d63acea791d9faaf734ad88f88c1f6a1b0dcfb237db230e7d9a1bce1916f5  series.tsv
```
