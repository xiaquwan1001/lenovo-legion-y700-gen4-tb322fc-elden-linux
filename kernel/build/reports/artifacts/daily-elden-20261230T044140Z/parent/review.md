# elden-20261230T044140Z · 主机复核

**13/13 张主机卡签收，逐条复算报告 SHA 一致。** [台账](../accepted.tsv) 仅用于本批 [验收清单](../../../../drafts/vk214-daily-acceptance.md) 编排，ready 只余 D00；止步不派。候选 vk215 未上机、未部署，不能据此认定达到 vk212 日常水平。

- [H08](../H08/result.md)：[24 枚补丁](../H08/integration.tsv) 重放 tree `c8b0d3566ed471f67f32e4b0909d8889d2b6c4e7`；GPR 3/7 仅 elden，mtp/qrd 保持 1/2；NTC 双引用回读通过，实体温度未证实。
- [B01](../B01/result.md)：[身份单](../B01/identity.tsv)、[配置](B01-final.cfg)、[父复核](B01-replay.txt)。候选与 NEG 同配置，仅撤 v3 三文件；boot SHA-256 `c0ed1c0d35cfe6d961f9093ca79bb1aefe2cc565b996365bdbbc28464c2bc8ed`。旧仓断链，独立仓同名 tag、完整提交及载荷核实后 vk215 clean/ok，[身份门自测](B01-identity-selftest.txt) 25/25。旧行逐字保留，未写豁免。历史 --gate 6 条 FAIL（4 条 UTS 重复、6 缺源合报、22 缺件合报），--check rc=1 与构建前相同，仍未解。
- [B02](../B02/result.md)：[父复核](B02-replay.txt) 原 vk214 与候选缺口 9→0，[三项变异](../B02/negative.tsv) 各自唯一命中。152/152 DT 属性、186 项配置、27/27 ABI；逐个 modinfo 验 1,522 个模块，1,033 条依赖，缺失和循环均为 0。
- [Q01](../Q01/result.md)：[10 臂矩阵](../Q01/matrix.tsv) 和 [原始证据复核](Q01-audit.txt)。全链 4/4，重叠拒绝 5/5；非重叠正常注册，NEG 先报 invalid magic 再 panic；kdump 预留 671088640/0 字节，仅验证预留。全链改为独立 qfc-*，不再清空共享 /tmp/qfc。真机外设、功耗、恢复与稳定性均未证实。

## 前置卡复核记录

- H00 锁定 BASE `38d060ca77529cafec597c5858bb937b4a774b27`；[构建槽复核](build-slot.txt) 记录宿主 `--quiet` 不回显授予数的故障和退出清理对照。主机 PATH 要包含 `$HOME/agent-utility/local-scripts/host-budget`，`ELDEN_SLOT_STRICT=1`。
- H01–H07 交付后，按 [父查验代码](verify.py.txt) 在私有 index 从 BASE 逐件 `git apply --cached` 再与原卡工作树核差异，逐项复核范围、对象和负例后才释放对应树。记录：[显示](H01-replay.txt)、[输入](H02-replay.txt)、[音频](H03-replay.txt)、[无线](H04-replay.txt)、[平台](H05-replay.txt)、[媒体](H06-replay.txt)、[取证](H07-replay.txt)。查验代码须置于本批 `device/out/daily-elden-20261230T044140Z/parent/`，且仅在原卡树存在时作工作树比较；已释放的树不要复用。归档时构建日志有 `build.txt`，配置有 `config.cfg` 或 `config.fragment.txt`，逐件 cmp 一致。
- H03 22/22 个实物摘要与清单一致、13/13 项覆盖、6 路径重放无差异；静态发送取 `gdev->svc.id`，没有把所有板客户端固定为 3。模型只检查端口查表，不能证明 DSP 回包或出声。
- H05 [最初 5/6](../H05/initial/result.md) 和 [最初重放](H05-initial-replay.txt) 仅有 PMIC 降流。父接办后增加独立 NTC、绑定和三条离线控制流测试，见 [最终 6/6](../H05/result.md)。重放 10 枚后 32/32 项、53 配置、34/34 实物；初次括号错误仍在原日志，最终编译没有该错误。H08 必须核双引用，D05 须另核读数。若归档规则排除了 `.py`，测试的相同字节副本在 [ntc-host-test.py.txt](../H05/ntc-host-test.py.txt)。
- H09 父会话审查执行器，并以独立命名空间复跑 [46 个场景](H09-replay.txt)，结果表与 1581 行 argv 日志逐字节一致。签收的是离线执行器，非真机窗口。H09 报告里的设备端编译问题发生在下面的探针变更之前；不改历史报告、签收摘要或其拒绝规则。

## D01 之前的宿主修订（不签 D 卡）

[行探针](../../../../../../phosh/gtk/gtk-10837/scripts/gtk4-row-probe.sh) 原版把 C 源传上平板编译；现在使用宿主 musl 工具链，失败直接退出，连接前校验 AArch64 ELF 无 INTERP/DYNAMIC，传入的是经 `device-ctl put` 核验的二进制和完整 POSIX sh。远端每次使用独立目录，清理只针对该目录。处理器、调用和清理错误不能被本地旧文件抵消。首次 `-static` 生成 static PIE，有 DYNAMIC 段而遭拒；改用 `-static -no-pie` 保持原断言。旧版与现在的 C 源逐字节相同。

在仓根执行 `bash phosh/gtk/gtk-10837/scripts/gtk4-row-probe-selftest.sh` 和 `bash phosh/gtk/gtk-10837/scripts/gtk4-row-probe.sh --build-only --out device/out/daily-elden-20261230T044140Z/parent/row-probe`。前者为 [纯文本传输桩](../../../../../../phosh/gtk/gtk-10837/scripts/gtk4-row-probe-selftest.sh)，不运行二进制、无真实截图或设备客户端；后者不取设备锁。9/9 主机用例、`bash -n`、设备段 `sh -n`、`shellcheck -S error` 均返回 0；[摘要与门禁对照](UI-host.txt) SHA-256 `d90976a2a36b489495d40cd37f2df23f5a710471c637631fd8fe71927613ecdd`。真实 UI、UID 权限、窗口预置、温度和现场恢复未证实。未生成 review.tsv，不得继承为任何 D 卡通过。
