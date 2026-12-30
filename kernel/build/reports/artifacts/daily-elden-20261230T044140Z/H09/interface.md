# H09 单设备窗口契约（主机，未上机）

**本文件不是授权。D01 当前禁止上机。** [静态证据](verify.txt) 显示默认 GTK4 行探针第 348 行会通过 SSH 在平板编译。执行器在任何 D01 设备调用前拒绝该文件摘要及可见编译指令，不信任外部 GTK4_ROW_PROBE，不省略第三轮 UI。须另批改为宿主交叉编译并经父会话重审，确认实际调用链符合要求；关键词扫描不能代替代码审查。H09 不改此入口。

## 入口与身份

- 仅从仓根，以 Bash 运行该批 O/H09/window.sh D00…D09（恰好一个卡号）；[副本](window.sh) 与 [摘要](window.sh.sha256) 仅作审查和比对。要求 Linux /proc、Bash、Python ≥3.11。无 dry-run、无模拟开关、无租约覆盖。父会话复核 H09 **及对应探针/清理**，指定独占设备别名、SSH 目标、供电、空闲、恢复路径及时间后，D 卡才可按原清单的真机共约启动外层唯一前台 critical 租约。先读技能及真实调度代码并按原清单预查，绝不由子脚本取租约。实际启动前先在主机核齐以下材料，尤其不可用 critical 来试错。
- 按原清单导出 RUN、TASK、A、O、E、W、SER（别名解析值），**另显式导出 TARGET（非裸序列号）、TAB（root@主机或 IPv4，不猜）**。D 卡根满足 E=A/TASK，W=O/TASK，均为本批绝对目录。TTL 要大于整卡预算和恢复时间，至多 24h。只支持默认调度板及已桥接的设备；[租约检查](window.sh#L90) 复核直接父进程、status JSON 唯一 held/critical/run、owner、目标、剩余 TTL、父进程持有并传下的 FLOCK pin 与 fd 9、TAB 的库计算锁路径；导出标志本身不算证明。未桥接、权限不足、元数据或调度 ABI 不符均停；不可自设锁变量、换机或套另一层命令。
- 非交互调用。父会话将已审主机 Bash 脚本放在 W/probe.sh，另将**本地、不入仓**的 W/review.tsv 按每行 键 TAB 值、无表头提供：RUN TASK TARGET TAB PROBE_SHA256 WINDOW_SHA256 IDLE RECOVERY UNTIL PROBE_TIMEOUT；仅 D01 加 UI_SHA256（审过的默认行探针）。两个确认项 IDLE、RECOVERY 仅在验证无人占用、恢复路径可用后填写 confirmed；UNTIL 为授权截止 Unix 秒、覆盖整卡且在 24h 内；PROBE_TIMEOUT 为单次 run 最长正整数秒、不得超过卡预算。不能自行生成授权，表本身不是签名。每轮用新目录，已存在则停止，不删除历史。
- [前置](window.sh#L119)：调用只读 daily-acceptance.py ready，要求 DAG 正确且已签所有结果摘要未变，含 H09/B01/B02/Q01。H00、H09、B01、D00 的已签 result.md 必须分别含 source.tsv、window.sh、identity.tsv、window-baseline.tsv 的 SHA-256 全文。B01 正好为清单的 14 键 + IMG/IMAGE/DT/RD/SLIM/BUNDLE/NEG 各自的 _SHA256，不 source。路径为仓内真实普通文件、无软链；IMG 和 BUNDLE 路径严格按 B01，RD/SLIM 绑定 H00，B02/modules.txt 为 tar -tzf 清单。NEG 只校验，绝不启动。模块限定本批配置的未压缩 .ko，逐个核对包内 vermagic、远端全路径/摘要/vermagic、modules.dep 覆盖及引用。D01 第一轮仅在新目录、staging、旧目录与临时包均无冲突且有余量时调用现有部署入口；失败止步，保留现场，不重装/覆盖。

## 探针与轮次

1. 第一个设备入口始终为 device-ctl who。核实 Linux、active=b、生产 UTS 后缀、boot_id、cmdline 唯一 serialno 与租约相同、根/槽；整文件 put 临时 POSIX sh 后以 sh 读取 boot_b 全分区与 GRUB 摘要、根挂载、失败单元、电源及空闲。SOC 35–100%（D08 下限 70%）、电池 0–<45°C、有 USB online 状态、无进行中的 systemd 作业及包管理/rsync 进程。确认独立供电和外部恢复仍是现场门。D00 输出 E/window-baseline.tsv，D 卡补齐人审 baseline.tsv；后续对比并核本机 O/D00/target.sha256，不提交目标标识。
2. [probe 接口](window.sh#L503)：主机调用 bash W原根/probe.sh run 和 restore。导出 PHASE=baseline|candidate、ROUND=1 起、E 和 W **改指各卡根下 round-N/阶段**，IMG 为 B01 候选绝对路径（baseline 不得启动），UTS 为该阶段实载核，另有 TAB、BOOT_ID。跨臂共享可用上一级本轮目录。run 在任何可逆改动前先把用户态、音量/路由、亮度、网络、附件/线缆等原值保存到该臂私有 W；restore 必须幂等，能处理 run 未进入/中途退出，恢复并读回逐项写入该臂 E，失败非零。不要后台化，不要另行租约、启动、部署、安装或改持久配置。只使用既有锁入口；新设备脚本 POSIX sh，整文件经 device-ctl put 至 /tmp 再 sh 并清理。人工物理项另列，不能用自动检查替代。日志、截图只留 W，入库仅脱敏数值和哈希。
3. D00 仅生产臂，quick → 探针及清理 → 一次普通生产到生产重启，禁止进 BL/部署。D01 三个独立生产→候选→生产轮次，只对候选调用探针，第三轮追加 --ui。D02–09 每卡一轮，先 baseline 探针（无前置对照的卡只读清点），清理后同 boot_id 重验生产再转候选；D09 两臂的预热和至少三次同输入负载由各自 run 完成；D08 的独立长时对照须事前另获授权，不能把两段八小时塞入一次窗口。D07 在成功测试后由执行器再走软路径、核槽并由已有锁内 fbx reboot 回生产，探针不得另外重启。
4. 软路径只经 device-ctl --yes boot-bootloader → fb-boot.sh --check → device-ctl fb-boot IMG；wait-ssh 180 另设墙钟 180 秒。核新的 boot_id、UTS、cmdline 及 DT 的板型、GPU/GMU、zap 和禁用的 ramoops。按设备 uptime ≥60/180 秒各记录 dmesg、失败单元、节点、服务和 deferred；不以 60 秒未就绪断言永久缺失。两次检查启动故障词及 /init，180 秒核 Phosh 三进程各一（comm 截断）、render、ALSA、FastRPC 和零失败单元。每次候选均强制 quick 无 FAIL 且核心项不可 SKIP；D00 为对照，另列 SKIP。自动检查不代替原文复核、长期运行后回归检查或物理验收。

## 退出、恢复与证据

- 墙钟约束应用到各子进程，前 85% 用于测试，超时 TERM 后 KILL 本命令组，rc=124；受控信号 INT/TERM/HUP 进入 finally 退出处理。清理上限 120 秒，超出总预算即停。仅在同目标、槽、UTS、boot_id 已核实的情况下才清理并普通重启；不明模式、设备身份不符、错误 UTS/旧 boot_id、槽闸失败或失联且无法确认时绝不猜测重启。已检明的目标 BL 须再次通过槽闸才能普通返回。若有测试主错则保留其 rc，同时单列恢复错；否则返回恢复错。SIGKILL、主机掉电或网络物理丢失无法保证执行清理。
- 回生产等新 boot_id（旧 SSH 尚可达时只等不重发重启，窗口 180 秒），等 systemd 收敛，复核原 UTS、active=b、boot_b/GRUB、根及失败单元无新增。身份/完整性不明时先隔离，不继续发设备命令。熄屏夹具的 --out 使用本轮私有 E 暂存区 W原根/round-N/screen（原始读回含 hostname），必须同时 rc=0、PASS 和 drm_dpms=Off 或 bl_power=4；仅发布脱敏 screen.txt 与原读回哈希。D01 正常结束后新 UTS 目录按清单保留，禁止擅删。外层结束后 **D 卡**必须按指定 SER 查 dev-lease status，任何非零或遗留持有者都不得签收；critical 异常须报告末态、最后已证身份、事件路径、清理缺项，请父会话另行授权 recover 验证，同一目标，禁强解锁、盲重试或换机。
- E原根/round-N/events.tsv 以 UTC 记录命令序号、动作、rc、stdout/stderr 哈希和末态；原始字节在 W原根/round-N/序号-动作.out 及 .err；阶段目录分开。调用者须逐条核实失败单元和故障原句、报告 SKIP、单独提交恢复及人工证据。只读参考：[mock.tsv](mock.tsv)、[模拟轨迹摘要](trace.tsv)、[参数序列](argv.tsv)。argv.tsv 的 argv 行是编号→JSON，sequence 行按案例给出编号有序列表；把 case 放回每个 JSON 首键并以紧凑 UTF-8 JSONL 顺序输出可重建原始参数日志。

## 仅主机重放

在本批仓根设置 RUN、TASK=H09、A/E/O/W 后运行 bash "$E/run-mock.sh"。此入口只将本目录文本复制到空的临时命名空间，需要当前审核过的宿主调度脚本、Python 3.14、x86-64 与可用的非特权 bwrap；不支持则停，不得提权或直接执行 mock.py.txt。调度器、只读排卡助手和桥接锁库为真实代码，配置、别名、身份、签收向量、设备命令、探针及 UI 均为合成夹具。不改项目签收或真实租约状态。模拟故障中的 recovery 是沙箱内隔离，不是已恢复真机。
