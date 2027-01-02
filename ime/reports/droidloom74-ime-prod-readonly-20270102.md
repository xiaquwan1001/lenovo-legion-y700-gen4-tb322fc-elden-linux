# Droidloom 74 生产选中输入法只读核查（2027-01-02）

**1 窗，Droidloom 74 宿主三件 3/3 相符，cell 三项读数取得 2/3。** 默认值为 `com.android.droidloom.ime/.HostInputMethod`，可用列表有 2 项。系统选中字段未匹配，不能将默认值当作当前绑定，也未测中文实输。

## Linux 宿主 · `t-20261226-435c54`

[本窗读数](artifacts/droidloom74-ime-prod-readonly-20270102/window.txt#L19-L26)：`/usr/share/droidloom/package.json` 的 release 为 74。`/usr/bin` 下 `droidloomd`、`droidloom-wayland`、`droidloom-supervisor` 的 SHA-256 逐一与 [74 升级留档](../../droidloom/reports/artifacts/droidloom-74-upgrade-20261228/after-baseline.txt#L63-L65) 相等。`/etc/droidloom/cell.json` 的 `android_runtime_directories` 有 3 条，目标 `/droidloom/ime` 1 条，源精确为 `/usr/lib/droidloom/current/ime`。源目录 0755，内有 `droidloom-framework.rc`（0644、3853 B）。这是投影声明，不是挂载或选用证明。

## cell 默认、可用和选中

[就绪判据及字段](artifacts/droidloom74-ime-prod-readonly-20270102/window.txt#L27-L33)：平板 Linux 侧 `adb` 进程 1 个，持有唯一的 IPv4 回环 5037 监听。为避免 adb 客户端自动启动服务，直接向**既有服务**发 `host:devices-l`（等价于 `adb devices -l`），仅 `10.177.0.2:5555` 精确命中 1 行且状态为 `device`、transport ID 唯一时，按该 ID 分三次限时只读 shell。未启动或重连 ADB、未选其他目标、未安装或切换输入法。

| 查询 | 本窗结果 |
|---|---|
| `settings get secure default_input_method` | `com.android.droidloom.ime/.HostInputMethod` |
| `ime list -s -a` | `org.fossify.keyboard/.services.SimpleKeyboardIME`、`com.android.droidloom.ime/.HostInputMethod`。这是可用列表，不等于全部启用。 |
| `dumpsys input_method` 选中字段 | cell 内过滤，未返回匹配项；没有读取或保存完整输出。 |

过滤仅匹配去掉行首空白后以 `mSelectedMethodId=`、`mSelectedInputMethodId=`、`mCurMethodId=` 或 `mCurId=` 开头的字段。**缺项不等于没有选中 IME**：同行非首字段、其他键名或格式均可能漏掉。未重查。后续先核对应 Android 版本字段格式，再在另获准的现连窗口仅提取选中值；中文候选、提交上屏、退格和焦点切换仍需独立交互窗，用非私密文本验证。

## 单窗与复跑条件

父会话 03:48:14–30 UTC 核 [B01](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/B01/identity.tsv) IMAGE/SLIM 摘要，[QEMU](../../device/scripts/qemu-full-chain-smoke.sh) J1–J4 4/4，仅作安全对照，不证明生产同核或用户态。

- [03:59:55–58 UTC](artifacts/droidloom74-ime-prod-readonly-20270102/window.txt#L13-L18)，`t-20270102-160702` 与 [PMS 面板](../../phosh/pms/reports/pms-panel-prod-readonly-20270102.md) 共用一次前台 `dev-lease run elden:pms-ime-ro -s y700 --mode exclusive --wait 60 --ttl 10m -- …`。y700、elden、SSH 目标均解析为租约同机；fd 9 与不带覆盖的[仓库锁](../../device/scripts/lib-device-lock.sh)同文件，独占写锁。设备首步 [device-ctl](../../device/scripts/device-ctl) `who`（隔离工作站 adb，禁用 fastboot 回退）：TB322FC/elden、host elden、Linux `_b`。
- 随后仅限时 `device-ctl ssh`。前后均为 DT `lenovo,elden` + `qcom,sm8750`、Linux `_b`、根源及 UTS 与 [D00](../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/D00/window-baseline.tsv) 一致，窗内 boot_id 摘要相同，DSI-1 Off / bl_power 4。[退出](artifacts/droidloom74-ime-prod-readonly-20270102/window.txt#L34-L37)：工作站临时命令日志已清，rc=0，`dev-lease status -s y700 --json` 回读 `leased=0 free=1 leases=0 queue=0 own=0`。未上传、部署、改包或设置、启停服务、唤屏、操作桌面、输入或录音。另开窗须重新过准入，未获租、身份或屏态异常、权限错误、超时即停，不重发。

## 前两次申请（未上机，另计）

[排队与退出](artifacts/droidloom74-ime-prod-readonly-20270102/window.txt#L1-L11)：`t-20270102-e34c9f` 03:04:32–03:05:32 UTC、`t-20270102-8e9461` 03:25:33–03:26:33 UTC，均为两主题合并申请，各等 60 秒仍忙，首错 rc=3。两次均未获租、未进入前台、设备查询 0 次；03:05:33、03:26:33 UTC 分别回读 `leased=1 free=0 leases=1 queue=0 own=0`，未抢占、未释放他人租约、未重发。
