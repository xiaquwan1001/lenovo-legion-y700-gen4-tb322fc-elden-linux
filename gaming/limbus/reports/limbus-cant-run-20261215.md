# limbus 为什么现在运行不了（r106 lane D，2026-12-15）

> 性质：**纯只读**。本轮唯一设备动作 = 一次 `scripts/device-lock.sh -w 300` 持锁窗口（11:25:14–11:25:16 CST）内的
> `ssh` 只读查询 + `adb -s 10.177.0.2:5555 shell` 只读查询；**未 launch、未写盘、未重启 cell、未改任何镜像/补丁**。
> 唯一写入面 = 本报告 + `out/limbus-cant-run-20261215/**` + `.pi/plans/2026-12-15-r106/LANE-D.md`。
> 证据分级：**[实测]**（本轮原始输出，命令与日志见 §1 / `out/limbus-cant-run-20261215/device-readonly.log`）/
> **[既有实证]**（复用本仓已有报告判词，不重推）/ **[未取证]**（只有线索，**不得当结论**）。

---

## 0. 结论（一句话）

**limbus 启动后约 0.1–0.2 秒被游戏自带的 AppSealing 反作弊（2.35.1.0）判定为「正在 root 设备上启动」并主动杀掉**（`Root_Detection=1`、`ErrCode 20059`、`msg = Launching the App on rooting device is not allowed`）[实测]。这不是 droidloom cell 坏了、也不是 APK 损坏：cell 在役且 `Android is ready`、APK 已装（`versionName 1.118.0`）[实测]。
这是「运行形态被判 root」的结构性门槛，既有取证已把可读检测面逐条排除、**免重编路线 = 0**，第六十九轮裁决推荐**放弃在 droidloom 上过关（R-d）**（可走 Steam/Proton 版或原厂 Android）[既有实证]。

---

## 1. 当前设备 / cell 只读复核（[实测]，2026-12-15 11:25 CST）

原始输出全文：`out/limbus-cant-run-20261215/device-readonly.log`；探针脚本：`out/limbus-cant-run-20261215/probe.sh`。

| 项 | 读数 | 指针 |
|---|---|---|
| 设备在线 | 在线（Linux），内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-gecf6cff7cb06`，uptime 1:45，`systemctl --failed` = 0，`boot_id c298aa27-…` | log §1、§11 |
| cell 状态 | `droidloomctl status` = `cell u1001 is running from /etc/droidloom/cell.json; Android is ready`；adb `10.177.0.2:5555 device` | log §2、§4 |
| cell 内基本态 | `sys.boot_completed=1`、`ro.product.name=droidloom_elden`、Android 17、`getenforce=Disabled` | log §5 |
| 安装态 | `com.ProjectMoon.LimbusCompany` 已装：`versionName=1.118.0` / `versionCode=487`，`firstInstallTime=lastUpdateTime=2026-11-26 07:06:21`；`resolve-activity` = `.LimbusCompanyActivity` | log §6 |
| 最近一次 launch 报告 | 最新 `.hkr` = `2026-12-15AM031300.hkr`（mtime `2026-12-15 11:13:00.187 +0800`，779 B）：`COREVERSION 2.35.1.0`、**`Root_Detection=1`**、**`ErrCode=20059`**、`hackingDetectedTimeFromLaunch=88`、`Emulator_Detection` 空 | log §8 |
| 最近一次 launch 日志 | logcat `12-15 03:13:00.181 E AppSealing: !!!!!!!!!!! Kill Process ..........................[20059]`；`03:13:03.212 ActivityManager: Process … (pid 2516) has died`；报告目录 mtime 11:13:00（说明当日 11:09–11:13 有 3 次 launch 报告落盘，均同型） | log §10、§7 |
| 当前进程 | `ps` 无 limbus/appsealing 残留进程 | log §11 |
| 报告目录全貌（附带只读） | `.sealing_reports/com_ProjectMoon_LimbusCompany/` 里文件类型 = `.hkr` / `.ro` / `.str` / `.so.hkr` / `requestExit.ext`；最新一代 `.str`/`.ro` 是中间件（`Root_Detection` 空、`ErrCode -1 / 20061`），最终 `.hkr` 才写 `Root_Detection=1/20059`；**没有点名检测项的文件** | log §7、§9 与末尾附注 |

说明：journal 里 09:39:12 有一次 `droidloom.service Main process exited status=1` 并于 09:39:15 重启（本轮窗口之前发生，非本 lane 动作）；窗口内 cell 正常 ready [实测]。

---

## 2. 三层原因

### 2.1 直接原因（已实证）

- **判定 + 杀进程**：AppSealing 在启动早期自己执行 root 判定（历史 kprobe/uprobe 显示判定线程读 `/proc/self/mounts`×6、`/proc/self/mountstats`×4、su 清单、`/proc/self/maps`，并在判定后挂 `signal(14)+alarm` 看门狗），判定成立后主动 `Kill Process`；历史读数 `hackTime` 47–132 ms，本轮新报告 `88 ms` [实测 + 既有实证：`TASKS/next/T57.md`、`archive/20261219-reports-old/limbus-logo-exit-20261129.md`、`archive/20261219-reports-old/limbus-hkr-fields-20261129.md`]。
- **错误码含义**：`20059` = `[20059] Launching the App on rooting device is not allowed. The APP will be closed.`；反汇编里 `20059` 是**本地编译期常量**（`0x977fc: mov w2, #0x4e5b @0x977fc`，函数 `0x92fc0–0x9f8e4`）[既有实证：`reports/limbus-appsealing-static-r49-20261208.md` §①.5(a)、①-3]。
- **不是模拟器检测**：`.hkr` 的 `Emulator_Detection` / `Emulator_ProductName` / `Emulator_Version` / `HOUDINI_SYSTEM` 全空，历史 42 次全空 [实测 + `TASKS/next/T57.md`]。
- **报告不写判定依据**：`.hkr` 字段全集 23 键，无 mount/device/bind 键、无 `Suspicious_*`/Frida/Xposed；「被判」与「未判」样本差集只有 4 个**结论位**（`Root_Detection`/`ErrCode`/`msg`/`hackingDetectedTimeFromLaunch`）[既有实证：`TASKS/next/T57.md`、`archive/20261219-reports-old/limbus-hkr-fields-20261129.md`]。

### 2.2 结构性门槛（为何修不了）

判定体在加密载荷里，而**能读到的检测面已逐条阴性或不可达**：

- **属性面**：`ro.product.name`、`ro.build.fingerprint` 前两段、`ro.build.flavor`、`ro.product.device`、`ro.build.version.incremental`、`ro.bootimage.build.fingerprint` **逐键单变量全阴性**；uprobe 7 入口 93 279 事件证 `foreach=0` ⇒「全表枚举找可疑属性」在 API 层否证 [既有实证：`TASKS/next/T57.md` r19/r20/r22/r28/r30 段、`limbus-singlekey-bootimage-r30-20261206.md`（旧报告已删除，见 git 历史）]。
- **内核串面**：`CONFIG_LOCALVERSION` A/B 两臂都 kill（`KERNEL_VER` 后缀段非判据）[既有实证：`limbus-r36-localversion-ab-20261206.md`（旧报告已删除，见 git 历史）]。
- **mounts 文本面**：切片把 `grep -c droidloom /proc/self/mounts` 92→31、总行 327→316，仍在 +87 ms 被杀 [既有实证：`archive/20261219-reports-old/t57-r1-mounts-20261130.md`]。
- **SELinux**：宿主内核没编 `CONFIG_SECURITY_SELINUX`、`selinux_compat.c` 的 `getenforce` 恒 0；R0 kprobe 两轮 SELinux 面 **0 命中** ⇒ 结构不可达，外观版 SELinux 无收益 [既有实证：`TASKS/next/T57.md`、`archive/20261219-reports-old/t57-r0-selinux-refuted-20261130.md`]。
- **maps / hosts / 其他**：静态确认 `/proc/self/maps` 只按库名找基址、不读内容不哈希；`/system/etc/hosts` 与 AOSP 原版逐字节相同；`/data/adb` 单变量与 USB 调试已证伪；`libbinder` 等长中性化会让 cell 起不来 [既有实证：`reports/limbus-appsealing-static-r49-20261208.md`、`reports/limbus-hosts-r50-20261208.md`、`TASKS/next/T57.md`]。
- **免重编路 = 0**：r49 对 `libcovault-appsec.so`（1 774 064 B）24 行四分类 = 已阴性 10 / 免重编可改 1（且只是判定之后的报告/文案/退出）/ 须重建 image 2 / 架构性不可达 10；判定体在加密 `assets/AppSealing/*`（21 件，熵 ≈7.9–8.0）[既有实证：`reports/limbus-appsealing-static-r49-20261208.md` §②]。
- **路线裁决**：r69 压成 4 条路线并**推荐 R-d 放弃**（R-a 重建 image 身份面 = 不做；R-b cell mount 残 31 条 = 不做；R-c 完整性/GMS = 不做且不是 limbus 判定面）；APK 内的 Play Integrity 调用点属 Firebase Auth 自带依赖，且本形态 PI 三档结构性不满足（过了 AppSealing 还有第二道门）[既有实证：`gaming/archive/2026-12-21-decisions/limbus-verdict-r69-20261209.md` §0/§2/§3、`reports/limbus-g2-integrity-r69-20261209.md`]。
- **T57 状态**：**🟢 收口（取证完成、无可行过法）**，不是「没查」 [既有实证：`TASKS/next/T57.md` 第四十轮段]。

### 2.3 未取证（不要当结论）

- **r96 新识别的 5 个未测面**：**U1** `.sealing_reports` 目录全枚举（此前只按 `*.hkr` 取）；**U2** cell 已装包清单对账；**U3** `/proc/self/environ` 内容；**U4** `/proc/modules`+`/proc/kallsyms` 可见性；**U5** `mountstats` 内容（R1 只改 `mounts` 文本）；另有 U6 `TracerPid`（几乎必为 0，低优先）[既有实证：r96 报告 §4.3/§5]。
  - 本轮顺带只读覆盖了 U1 的**一半**：目录里只有 `.hkr`/`.ro`/`.str`/`.so.hkr`，没看到点名检测项的文件 [实测 §1]；U2/U3/U4/U5/U6 **仍未测**。
- **社区情报（23 行）**：无 limbus 专用绕过；能过的都是通用环境隐藏（隐藏应用列表/HMA + 换提权框架 + PIF），且「现在 KSU 也过不了了」、XDA 有「STRONG 全绿 + HMA 仍被检测」报告；GitHub 一手 RE（AppSealing 2.32–2.33）的「root 检查 very basic」与「报告明文含检测项」两条，与我们 2.35.1.0 的观测**不一致**（版本漂移 + 可能读的是另一种报告件），**情报 ≠ 判据** [既有实证：`reports/limbus-intel-r96-20261213.md` §4/§6]。

---

## 3. 微信发送结果（发给用户）

- **网关状态（发送前）**：`wechat_status` = `service active`、`heartbeatFresh=true`、`credentials.ok=true`、入站队列 depth=2；**`contextStale=true`**（最近一次 stale 标记 `2026-12-15T01:02:16.717Z`，`sendMessage ret=-2 errmsg=prepare failed`）[实测：MCP `wechat_status` 2026-12-15T03:23Z]。
- **正文**：`out/limbus-cant-run-20261215/wechat.txt`，**1189 字符**，sha256 `cb463d738cb8bfb3d157b203cd0b0b34363ad30e7de55550780c4fa88dffa784`（落盘正文已把版本号订正为 `1.118.0`；首次入队文本里误写 `1.18.0`，因未发出故不影响用户）；无凭据类关键词。
- **发送**：MCP `wechat_send`（slug=`y700-elden`, priority=`now`, reply=true）→ **已入队**，outbox 文件 `2026-12-15T03-26-31-292Z-oolgis.json`、item id `1797305191292-ih5sx4`（2026-12-15T03:26:31Z）。
- **结果 = 未发出**：网关 daemon 自动尝试 3 次（03:26:32.798Z / 03:26:51.534Z / 03:27:10.305Z），均返回
  `Error: sendMessage ret=-2 errmsg=prepare failed`、`reason=context-stale`；随后条目移入 `~/.pi/wechat/failed/2026-12-15T03-26-31-292Z-oolgis.json`（`attempts=3`、`lastError` 同上）、outbox 空、**无消息 id** [实测：`gateway.log` 尾、failed 条目]。
- **网关提示 / 下一步**：`context_token 过期（不是凭据失效）：给 bot 发一条微信刷新，或等下一次入站后自动重试`。lane 本身上报后未重试；**父会话**随后按同一正文再入队 1 次（03:44:57Z，daemon 03:44:59 / 03:45:17 / 03:45:36Z 三次 `send-failed` 同为 context-stale），然后在用户 03:53:50Z 微信发 `test` 刷新后重新入队（03:55:47Z）成功。详见下方补记与 `~/.pi/wechat/gateway.log`。
- **补记（2026-12-15T03:53–03:56Z，父会话）：用户微信发来 `test` 刷新 context（inbound `03:53:50.151Z`）后，按同一正文重新 `wechat_send`（slug=`y700-elden`, priority=`now`, reply=true）⇒ 网关 `03:55:59.637Z` 记为 `kind=sent, chars=1190`，落 `~/.pi/wechat/sent/2026-12-15T03-55-47-774Z-9o7qxr.json`（id `1797306947774-23u63x`，`sentAt=2026-12-15T03:55:59.636Z`）；`heartbeat.json` 现 `contextStale=false, sent=1`。**已成功送达用户微信**（正文 sha 见上；多 1 字符来自入队时补的「【结论】」版 = 1190 字符，落盘稿 1189 字符同义）。

---

## 4. 边界与未做

- 未 launch、未重启/停止 cell、未写设备任何文件、未改镜像/模块/补丁；未写 `TASKS/**`、`versions/**`、其他 lane；未 git commit/push。
- 未对 U2–U6 做新取证（属另一轮设备窗决策，按 r96 设计与父会话裁定）。
- 未做任何密文载荷解密/内存 dump（越界面，r69 已判不投）。

## 5. 复现命令

```bash
cd /home/xuqianhui/y700-elden
# 设备只读复核（零写盘；本报告 §1 原始输出）
timeout -k 10 300 scripts/device-lock.sh -w 300 bash out/limbus-cant-run-20261215/probe.sh
# 微信正文 sha / 字数 / 凭据关键词阴性
sha256sum out/limbus-cant-run-20261215/wechat.txt && wc -m out/limbus-cant-run-20261215/wechat.txt
! grep -Eic 'password|token|credentials|keyring' out/limbus-cant-run-20261215/wechat.txt
# 网关发送记录
tail -5 ~/.pi/wechat/gateway.log; ls -la ~/.pi/wechat/failed/ | tail -3
# 既有判词指针（不重跑）
#   T57 收口      : TASKS/next/T57.md（第四十轮 / r49 / r69 段）
#   静态四分类    : reports/limbus-appsealing-static-r49-20261208.md
#   路线裁决 R-d  : gaming/archive/2026-12-21-decisions/limbus-verdict-r69-20261209.md
#   社区情报 23 行: reports/limbus-intel-r96-20261213.md
```
