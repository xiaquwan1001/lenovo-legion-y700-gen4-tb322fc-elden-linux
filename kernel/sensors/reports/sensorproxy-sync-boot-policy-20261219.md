# `elden-sensorproxy-sync` 开机策略 —— 收敛门（enabled）与「无 sensorspd 不阻塞 boot」两全

> 角色：reviewer（**只读调查/设计**：只做只读 SSH 探测，未 enable/disable/start/stop 任何 unit，未重启/挂起，
> 未改设备任何文件，未改 SSOT，未 commit）。
> 设备：TB322FC/elden，`root@192.168.7.1`，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`。
> 设备时钟比宿主慢 ~25 min（宿主 22:32 时设备 22:07）；下面**设备侧 journal 时刻照抄**，需要换宿主时间时另标注。
> 关联件：`rootfs/debian/units-extra/elden-sensorproxy-sync.service`、
> `packaging/elden-userland/files/usr/local/sbin/elden-sensorproxy-sync.sh`、
> `scripts/deploy-desktop-shell.sh` §19/§20（955–1037）、§8b（345–361）、
> `packaging/elden-userland/files/etc/systemd/system/elden-sensorspd.service`（实际路径见下）、
> `PITFALLS` #732/#741/#744/#772/#773、`reports/hexagonrpcd-692-investigation-20261219.md` §3/§4、
> `reports/device-capability-restore-20261219.md` §3/§4、`reports/forensic-channel-serial-ramoops-20261219.md`。

---

## 0. 结论（数字先行）

1. **现在「阻塞最多 240 s」不是理论值，是 12-19 这台设备上实测发生过的**：boot `-1`（12-19 19:08:53）
   `elden-sensorproxy-sync.service` 起跑 → 19:12:53.775 `start operation timed out`（正好 240.0 s）
   → 19:12:53.800 `Failed with result 'timeout'` → 19:12:53.801 `Reached target multi-user.target`
   （**kill 后 0.8 ms 才达成**）。即：**它确实是 multi-user.target 的阻塞者**；`graphical.target`
   `Requires=multi-user.target` + `After=multi-user.target` ⇒ 连带阻塞。
2. **而且它不只是「慢」：在新根（forky/sid）上它还会以 `failed` 收场**（`Result=timeout`），
   会直接顶掉 `scripts/device-regression.sh --quick` 的 `failed-units == 0` 判据
   （`scripts/device-regression.sh:20,195`）—— 这就是「为什么当初必须把它 disable 掉」的真实机理。
3. **脚本自己的「150 s 上限」是假的**：`BUDGET/INTERVAL = 150/5 = 30` 次循环，每次还要跑
   `timeout 8 ssccli --sensor accelerometer --timeout 3`；设备实测（本次只读）：
   有数据时 **3–4 s** 一次、非法传感器名 0 s（rc=255）。无 attach 时 `--timeout 3` ⇒ 每次 ≈3 s
   + `sleep 5` ≈ **8 s/轮 × 30 ≈ 240 s**，恰好吃满 `TimeoutStartSec=240` 被 systemd 杀。
   旧根（boot `-2`，12-17 23:53）那次是 150 s 正常 exit 0（当时 root 上 ssccli 行为不同）——**两种结果都实测过**。
4. **推荐方案 = B（改 unit 不阻塞）+ 最小 D（收敛门口径编码「sensorspd disabled 安全态」）**，
   `elden-sensorspd` **继续 disabled（手工单次 start）**；A（enable sensorspd 开机自启）**留作后续阶段**，
   前置 = 只读前置门全绿 + 用户在场 + 取证通道 `--check` PASS + 冷启单变量复验一次成功。
5. **一个现在就会被踩到的次生事实**（先说在前面）：`--check` 现在 MISS=1 是因为 `elden-sensorspd`
   是**手工 start 且 running**（所以 §19 的 `HasAccelerometer` 与 §20 的 `SubState=running` 都绿）。
   **一旦真的冷重启、sensorspd 仍 disabled，这两个判据会各多出 1 条 MISS**（§19 `HasAccelerometer=false`、
   §20 `SubState=dead`）⇒ `--check` 会从 MISS=1 变 **MISS≈2–3**。
   ⇒ 「只改 sync unit」不够，**门本身要能表达「sensorspd disabled = 安全态」**（D 的必要性）。
   **在门改好之前不要重启这台设备**（重启会丢传感器现态）。见 §4.3 / §5.1。

---

## 1. 现态实测（2026-12-19 22:0x–22:3x 设备时钟，只读）

```
elden-sensorspd.service            is-enabled=disabled  is-active=active  SubState=running
elden-sensorproxy-sync.service     is-enabled=disabled  is-active=inactive SubState=dead  Result=success
iio-sensor-proxy.service           is-enabled=static    is-active=active   SubState=running
hexagonrpcd.service                is-enabled=masked    is-active=inactive
hexagonrpcd-adsp-sensorspd.service is-enabled=masked    is-active=inactive
systemctl --failed                 = 0
/etc/systemd/system/elden-sensorproxy-sync.service  sha=f1e856d5…（= 仓内 units-extra 逐字节一致）
/usr/local/sbin/elden-sensorproxy-sync.sh           sha=3ddfaa2f…（= 仓内逐字节一致）
§20 五件：Type=simple / RestartPreventExitStatus=4 / SubState=running / NRestarts=0 / attach 失败=0
三属性：HasAccelerometer=true  HasAmbientLight=true  HasProximity=true
multi-user.target.wants/ 里传感器相关链接：无（只有 elden-time-baseline.service）
systemd 263；/etc/elden-init-mode=systemd；/init → exec /sbin/init（rootfs/persistent-overlay/init:670-675）
```

设备直读证据（journal，设备时钟）：

| boot | 时刻 | 事件 |
|---|---|---|
| `-2`（12-17 23:53） | 23:53:41 Start → 23:56:11 Finished（150 s 整） | 脚本自报 `SSC accelerometer not streaming after 150s - leaving iio-sensor-proxy untouched`，`Deactivated successfully`（exit 0） |
| `-1`（12-19 19:08） | 19:08:53.736 Start → 19:12:53.775 `start operation timed out. Terminating.` → 19:12:53.800 `Failed with result 'timeout'` → **19:12:53.801 `Reached target multi-user.target`** | 阻塞 240.0 s，且以 failed 收场（同一 boot 里 21:05:07 / 21:14:39 又各起过一次，同样 240 s timeout） |
| `0`（12-19 21:00） | 21:00:02.651 Start → 21:02:44.61 `Main process exited, code=killed, status=15/TERM`，`Result=success` | 21:02:44 是安全态处置里的 `systemctl disable --now elden-sensorproxy-sync` 停掉的（见 `device-capability-restore-20261219.md` §3） |

参考：当前 boot（sync disabled）`systemd-analyze` = 9.084 s kernel + 2m43.215 s userspace = 2m52.3 s，
blame 头名 `elden-time-baseline.service` 2m41.342 s（**与本节题无关的既有 boot 耗时大户**，见 §5.3 P2）。
即：**sync 修好后的验收看「blame 里不该出现 sensorproxy」与「multi-user/graphical 达成时刻不被它顶掉」**，
而不是看总 boot 秒数（总时长被 time-baseline 主导）。

`ssccli` 实测（只读）：`--sensor accelerometer --timeout 3` 有数据时 **3–4 s**；`--sensor nonexistent_xyz` 0 s、rc=255。
⇒ 无 attach 时每轮 ≈ 3 s + `sleep 5` = 8 s，30 轮 ≈ **240 s**（= `TimeoutStartSec`）⇒ 被 systemd kill。

---

## 2. 机理：为什么会阻塞、为什么变 failed

- `elden-sensorproxy-sync.service`：`Type=oneshot` + `TimeoutStartSec=240` + `WantedBy=multi-user.target`
  （unit 第 5–15 行）+ `ExecStart=…/elden-sensorproxy-sync.sh`。
- systemd 语义：`WantedBy=` 会把本单元的 start job 并进 `multi-user.target` 的事务，**target 的 start job
  要等它的依赖 job 完成**；oneshot 的 start job 直到 `ExecStart` 退出（或超时被杀）才算完 ⇒
  `multi-user.target` 被拖住整整 240 s（boot `-1` 实测 0.8 ms 后达成 = 直接因果）。
  `graphical.target` 的 `Requires=multi-user.target` + `After=multi-user.target`
  （设备 `systemctl show graphical.target`）⇒ 也被拖住；`scripts/deploy-desktop-shell.sh:360-361` 的
  「graphical.target active」判据、§8b 的启动队列概念都受影响。
- 脚本逻辑（`elden-sensorproxy-sync.sh:15-41`）：`BUDGET=${BUDGET:-150}`、`INTERVAL=${INTERVAL:-5}`，
  `while [ "$i" -lt $((BUDGET / INTERVAL)) ]`（= **30 次**）里 `timeout 8 ssccli … --timeout 3 | grep -q …`
  + `sleep 5`。**BUDGET 并不按挂钟算**：有 ssccli 时每轮耗时 = ssccli 时长 + 5 s ⇒ 无 attach 时 ≈8 s × 30 ≈ 240 s。
  所以「脚本自封顶 150 s」在装了 libssc-bin 的新根上不成立。
- 两个状态合起来才是真痛：**① boot 被拖 240 s；② 到点被 systemd 杀 → unit failed → `--failed` 不再是 0**。

---

## 3. 候选方案逐条分析

> 所有候选都先受一个硬约束：`scripts/deploy-desktop-shell.sh` §19（955–1001）在 `--check` 里固定判四件——
> 脚本 sha 一致 / unit sha 与 `units-extra` 一致 / **`systemctl is-enabled elden-sensorproxy-sync.service` = enabled**
> / `HasAccelerometer=true`（975–978）。§20（1008–1037）固定判五件（1020–1029）。
> 任何方案只要动 unit/脚本文件，就必须同轮把仓内文件改掉并重跑 `bash scripts/deploy-desktop-shell.sh`
> （sha 门自动跟随）；**不要用设备侧 drop-in 绕**（sha 门看不见 drop-in，会留静默漂移）。

### A. 允许 `elden-sensorspd` 开机自启（`systemctl enable elden-sensorspd`）

**做法**：enable → 每次 boot 自动 `FastRPC attach`；sync 有 sensors 可等，boot 正常。

**利**：语义最直白（传感器一直是活的）；`--check` 四/五件天然全绿（不用改门）；用户开机即得自动旋转。

**弊 / 失败模式（逐条有实据）**：

1. **DSP 配置面一错就变成「开机硬崩循环」，而且 systemd 的启动限速拦不住**：
   `#692/#737` 的失败路径是 ADSP 断言 → 板级复位（`reports/hexagonrpcd-692-investigation-20261219.md` §0/§2.1）。
   12-19 21:24 就是：误用 9 B `sns_reg.conf` 假桩 + registry 嵌套 → `PDM: service 'qsh_process' crash … sns_registry_4`
   → `fatal error received` → 板级复位。`StartLimitIntervalSec=300/Burst=3` 是 **systemd 内存里的计数，重启即归零**，
   对「每次 boot 都复位」的循环**无效**；`RestartPreventExitStatus=4` 只挡 ENOSPC（#772），不挡「DSP 崩→整机复位」。
   这正是 #732 的「5 连短 boot 硬崩循环」形态（那次的 unit 也是本来就 enabled，踩法是 unmask）。
   回滚要进 initramfs/`fastboot boot systemd.mask=…`（#732 处置段），**不是 ssh 能救**。
2. **硬复位会顺手毁掉已落盘文件**：21:24 复位后 `/usr/local/lib/libhexagonrpc.so.0.5`（72360 B）变全 0
   （报告 §0.3）+ `sns_reg.conf` 9 B 假桩、registry 嵌套——**根重建/树铺错这种常见运维动作，在 sensorspd enabled 时
   等价于「下一次开机可能自崩」**。12-18 那次 enable 是**事后**做的，**从未做过一次「enabled 状态下的冷启复测」**
   （报告 §1「稳的边界」原文已写明）。12-19 本轮又是**新根 + 单次手工 start 成功**（任务书现态），
   还没有 enabled 冷启的实测证据。
3. **风险不对称**：一次错误 = 设备变砖式循环（要靠用户物理 POR / 进 initramfs）。而「传感器开机就活」这个收益
   目前**没有验收载体在等它**（`device-regression.sh --quick` 不查传感器；`deploy-desktop-shell.sh` §19 只要
   `HasAccelerometer=true`，**手动 start 后也 true**——即今天这台就是这样绿的）。
4. **forensic 通道已就绪**（`reports/forensic-channel-serial-ramoops-20261219.md` §0：宿主串口 logger + device
   `pstore/blk` + kdump `kexec_crash_loaded=1`，21:24 现场两份都采到了）⇒ 事故**能取证**，但**不能阻止循环**。
   「能取证」≠「可接受让设备每次开机都冒这个险」。按 `hexagonrpcd-692-investigation-20261219.md` §3.0，D22 还挂着
   「用户裁决重开」，且明确写：**严禁 `systemctl enable elden-sensorspd`**（复验期）。

**回滚**：`systemctl disable --now elden-sensorspd`（已 prompt 时）；已进循环则按 #732 的 initramfs 救援
（`mount -o rw /dev/sda17 /mnt/root` → 删 `multi-user.target.wants/elden-sensorspd.service` → `sync` → `umount` → `reboot -f`）
或 `scripts/boot-img-cmdline.py <daily.img> --append "systemd.mask=elden-sensorspd.service"` + `fastboot boot`。

**结论**：**不作为本轮答案**；只作为「前置就绪 + 用户在场 + 取证窗口」之后的可选第二阶段（见 §4.4）。

### B. 改 sync unit，让它不阻塞 boot

unit 现文本（16 行）：`Type=oneshot` / `TimeoutStartSec=240` / `WantedBy=multi-user.target`，
注释第 4 行还写着「故意不写 After=elden-sensorspd.service（那是跑常驻 daemon 的 oneshot，永不 start 完成）」
—— **这句已过时**：#772 已把 `elden-sensorspd.service` 改成 `Type=simple`（`…/elden-sensorspd.service:23`），
start job 在 fork 之后即完成。子方案：

- **B1（推荐）`Type=oneshot` → `Type=simple`**：
  systemd 对 `Type=simple` 在 fork 出主进程后即把 start job 记完成 ⇒ **本单元不再参与 boot 关键路径**
  （multi-user/graphical 不被它等）；脚本在后台继续轮询，结束（exit 0）后单元变 inactive(dead)/success，
  **不会进 `--failed`**。删掉 `TimeoutStartSec=240`（对 Type=simple 无意义，只约束 fork 前那一瞬），
  运行时长改由**脚本的挂钟预算**封顶（见 B4 的脚本修）。
  副作用：`systemctl start elden-sensorproxy-sync` 变成**立刻返回**（job 在 fork 即完）——影响
  `scripts/deploy-desktop-shell.sh:990-991` 的 run 分支（它接着就读属性，可能还没 sync 完）⇒ 草案改成
  `systemctl start --wait --wait-timeout=180`（设备 systemd 263 实测支持 `--wait` / `--wait-timeout=`，见 §1）。
- **B2 `WantedBy=graphical.target`（或 `After=graphical.target`）**：**无效**。`graphical.target`
  `Requires=multi-user.target` ⇒ WantedBy=graphical 仍要把 graphical 的 job 等它跑完；
  `WantedBy=multi-user.target` + `After=graphical.target` 直接造 ordering cycle（graphical After multi-user、
  又经本单元绕回 multi-user）。别选。
- **B3 `Condition*=…` / `ExecCondition=…`**：
  - `ConditionPathExists=/…` 之类判不出来「sensorspd 是否在跑」；`ConditionPathExists=/dev/fastrpc-adsp` 也不行
    （该节点由 fastrpc 驱动建立，**与 sensorspd 起没起无关**——本次实测它在且 `fastrpc:fastrpc`）。
  - `ExecCondition=/usr/bin/systemctl is-active --quiet elden-sensorspd.service`（systemd 263 支持；
    inactive 时 systemctl 返回 3，落在 1–254 ⇒ **unit 被跳过、不算 failed、start job 立刻完**）——
    **单用它可以当「oneshot 下的瞬时跳过」**；但只剩一个洞：若 sensorspd 是 running 而 SSC 其实不出数
    （attach 慢/坏），oneshot 仍会阻塞 boot 直到脚本预算耗尽。
  - 若配 `After=elden-sensorspd.service`：这是**纯排序**（不 `Wants`/`Requires`，**不会**把 disabled 的
    sensorspd 拉起来），只在「sensorspd 确实进了同一事务」时生效 ⇒ 没有把 sensorspd 变相自启的风险；
    #772 后 Type=simple 让这个 After 不再死等（原文注释的顾虑消失）。
- **B4 Timer 化**（`elden-sensorproxy-sync.timer` + `OnBootSec=`，service 不带 `[Install]`）：
  真不阻塞，但 §19 判的是 `is-enabled elden-sensorproxy-sync.service`，timer 触发型 service 的 `is-enabled`
  是 `static`/`indirect` ⇒ **门要改口径**，且 `rootfs/debian/stage.sh:114-120` 只给 `*.timer` 建 wants 链、
  `scripts/denial-rootfs-build.sh:284` 按名字 enable service；多一个件多一处 sha/门。不如 B1 小。
- **B5 `DefaultDependencies=no` / `RemainAfterExit` / `KillMode=` 等**：与阻塞无关，别绕。

**B 共同需要的脚本修（B4/B5 也一样，不是可选项）**：
`BUDGET` 改成**挂钟**预算（`deadline=$(date +%s)+BUDGET`），否则「150 s 上限」在装了 libssc-bin 的根上仍是 240 s
（本次 boot `-1` 实测）。并且**无 sensorspd 时立刻退**（脚本里判 `systemctl is-active --quiet elden-sensorspd.service`
或 `/dev/fastrpc-adsp` 在否），别白烧 30 次 ssccli（每次 3 s）。这样：无 sensorspd 的 boot，
sync 单元毫秒级退 0（`Result=success`，`--failed=0`），且 Type=simple 兜底「就算它慢也不阻塞 boot」。

**B 的失败模式**：Type=simple 后没人再兜「脚本卡死」吗？脚本有 `timeout 8` 每次 ssccli + `sleep`，
挂钟预算封顶（≤150 s）⇒ 最坏 150 s 后 exit 0（且不 failed）。若脚本被杀（手动 stop/关机）→ TERM → status 15；
关机/手动停不会把 unit 记 failed（本次 boot `0` 实测 `Result=success`）。

**回滚**：仓内 unit/脚本 git 回退 + 重跑 `bash scripts/deploy-desktop-shell.sh`（会把旧 sha 推回，`daemon-reload`），
设备侧 `systemctl daemon-reload && systemctl reset-failed elden-sensorproxy-sync`。

### C. 由 `/init` 或其它开机钩子顺序拉 sensorspd→sync

**事实**：`/init`（`rootfs/persistent-overlay/init`）在 `init_mode=systemd`（设备实测 `/etc/elden-init-mode=systemd`）
时只做：相机/载荷模块加载（:354/:367）、usb gadget、sshd，最后 `exec /sbin/init`（:670–675）。
它在自建内**不跑 udev**（`systemd-udevd` 是 systemd 的事）。

**弊**：
1. 在这里 start `hexagonrpcd -s` = **绕开 systemd 的 `Type=simple` / `StartLimitBurst=3` / `Restart=on-failure`
   / `RestartPreventExitStatus=4` / `User=fastrpc` 全套保护**（`#772` 的修法全在 unit 里）；且此刻
   `/dev/fastrpc-adsp` 的 owner/udev 属性还没打（`60-hexagonrpcd-elden.rules` / `81-libssc-elden.rules`
   由 udev 应用），要自己再实现一遍 ⇒ 把 #692/#772 的来源改良成更脆的来源。
2. `/init` 是**双份真相**（RAM 与 disk 两世界，文件头自己写着「Never edit /init on the device」），
   在它里面加传感器逻辑会同时改变 initramfs；回滚/验证面大（QEMU smoke + initpreflight 等）。
3. 且它解决不了「无 sensorspd 时不阻塞」的根问题：只要 sync 仍是 oneshot WantedBy=multi-user，它还是等。
4. 「钩子顺序拉」等价于把 A 的自动 attach 风险换个地方实现，**没有消掉 §3.A 的循环风险**。

**结论**：**不选**。排序/拉起 sensorspd 是 systemd 的活（`After=` + 需要时才 `Wants=`），不该进 `/init`。

### D. 保持 sensorspd disabled，改收敛门口径

**必须与 B 组合**（单 D 不动 unit 的话，sync 一旦 enabled 就还是阻塞 240 s + failed，见 §2）。

**要改哪几行**（`scripts/deploy-desktop-shell.sh`，行号为现工作树）：
- §19（955–1001）：现 `is-enabled`=enabled（975–976）+ `HasAccelerometer=true`（977–978）是硬门。
  - 加一条静态判据 `systemctl show -p Type --value elden-sensorproxy-sync.service` = `simple`（与 §20 给
    `elden-sensorspd` 判 `Type=simple` 同款口径，1022–1023），让「不阻塞」这件事本身也可判。
  - `HasAccelerometer` 分支：`true` → ok；`false` 且 `elden-sensorspd` **disabled** → **`warn`**（不计 MISS：
    这是安全态，不是故障）；`false` 且 enabled → 仍 `no`。
- §20（1008–1037）：现 `{ SubState=running && NRestarts=0 }`（1026–1027）。补安全态：
  `disabled` 时允许 `SubState=dead` 且 `NRestarts=0`（并 ok 一行注明「安全态」）；`enabled` 时仍要 `running/0`。
  其余三件（unit sha / Type / RestartPreventExitStatus / attach 失败 0）不变。
- **注意**：判「disabled」要用 `systemctl is-enabled elden-sensorspd.service` 字串
  （device 实测 = `disabled`；masked 时要单独判，按 `deploy-ssc-sensors.sh:96` 的教训：**判字串不判 rc**）。
- 可选：§19 的 `--check` 一行信息明确写「sensorspd disabled 安全态 + sync enabled + Type=simple」，
  避免读报告的人把 `HasAccelerometer=false` 当缺陷。

**利**：改动最小、零设备风险（只读门）；把「设计上就是关的传感器」和「坏了」分开；重启后 `--check` 仍可 MISS=0。
**弊**：传感器开机默认不在（自动旋转等要手动 start 才有）；门变宽一点（需要人读 warn 行）。
**回滚**：git revert 门改动，无设备侧痕迹。

### E. 其它

- **E1 drop-in**：`/etc/systemd/system/elden-sensorproxy-sync.service.d/` 改 Type/After —— **不行**：
  §19 只比对主 unit 的 sha（966–967、973–974），drop-in 看不见 ⇒ 静默漂移。要改就改仓内 unit。
- **E2 直接让 `iio-sensor-proxy` 晚起/等 svc400**：属 G1-34/D16 的另一条线
  （`rootfs/persistent-overlay/README.md:77` 记了设备侧曾改 iio 时序但「待下次冷启最终验证」）；
  改了它可让 sync 意义变小，但仍解不了「不阻塞」与「门口径」。另开活。
- **E3 跨 boot 熔断器**（防 A 的启动循环的可选加固）：把「上次 attach 开始但未成功」落盘（如
  `/var/lib/elden/sensorspd-attempt`），下个 boot 若标记在则 `ConditionPathExists=!…` 跳过 attach。
  但「attach 成功」的信号不结实（Type=simple 的 ExecStartPost 在 fork 后即跑，不代表 DSP 成功；要靠 sync
  的 `HasAccelerometer=true` 去清标记，有竞态）⇒ 只作为 A 的阶段二加固，不在本轮做。
- **E4 把 `elden-time-baseline.service` 也顺手 Type=simplize**：**不在本单范围**（见 §5.3 P2 备注）。

---

## 4. 推荐方案 + 改动草案

**推荐 = B1（unit Type=simple + 纯排序 After=elden-sensorspd.service）+ B 的脚本修（挂钟预算 + 无 sensorspd 快退）
+ D 的最小口径（§19/§20 认「sensorspd disabled 安全态」）；`elden-sensorspd` 保持 disabled（手工单次 start）。**

理由：① 只有它同时满足「sync 仍 enabled（`is-enabled`=enabled，§19 975 行过）」与
「**任何**情形都不阻塞 boot」（Type=simple 对「sensorspd active 但不出数」这种坏路径也不阻塞，
比只加 ExecCondition 的 oneshot 强）；② 不动 `/init`、不引入新 unit、不改 enable 语义，回滚是纯文件回退；
③ 不 enable sensorspd ⇒ #732/#772 的硬崩循环面**保持关闭**，等 A 的前置齐了再单独推进；
④ D 只把「安全态」写进门，不放松真失败判据（enabled 时仍要求 running / HasAccelerometer=true）。

### 4.1 `rootfs/debian/units-extra/elden-sensorproxy-sync.service`（改 4 行 + 注）

```diff
@@
-# 注意：故意不写 After=elden-sensorspd.service（那是跑常驻 daemon 的 oneshot，永不 start 完成）。
+# 2026-12-19 改（本报告 §4）：原注释「故意不写 After=elden-sensorspd.service」已过时——
+#   #772 后 elden-sensorspd 是 Type=simple（start job 在 fork 后即完成），After= 不再死等。
+#   After= 是**纯排序**（不 Wants/Requires），不会把 disabled 的 sensorspd 拉起来。
+# 2026-12-19 改：Type=oneshot → Type=simple —— oneshot 会把 multi-user.target（进而 graphical.target，
+#   Requires+After multi-user）等本单元跑完；实测无 sensorspd 时阻塞 **240 s** 且以 timeout/failed 收场
+#   （boot -1 19:08:53→19:12:53，multi-user 恰在 kill 后 0.8 ms 达成）。simple 后 start job 在 fork 即完，
+#   不参与 boot 关键路径；运行时长由脚本挂钟预算封顶。TimeoutStartSec 对 simple 无意义，删。
 [Unit]
 Description=Restart iio-sensor-proxy once the SSC accelerometer streams (D16 boot race)
-After=local-fs.target
+After=local-fs.target elden-sensorspd.service
 
 [Service]
-Type=oneshot
+Type=simple
 ExecStart=/usr/local/sbin/elden-sensorproxy-sync.sh
-TimeoutStartSec=240
 
 [Install]
 WantedBy=multi-user.target
```

（可选：加 `ExecCondition=/usr/bin/systemctl is-active --quiet elden-sensorspd.service` 作为「无 sensorspd 秒退」的
第二道；但脚本里已做同一件事，**二选一即可**，避免两处判据漂移。草案选脚本内判，便于 journal 留一行原因。）

### 4.2 `packaging/elden-userland/files/usr/local/sbin/elden-sensorproxy-sync.sh`

```diff
 set -u
-BUDGET=${BUDGET:-150}      # 总等待上限（秒）
+BUDGET=${BUDGET:-150}      # 总等待上限（秒）——2026-12-19 起按**挂钟**算（见下）
 INTERVAL=${INTERVAL:-5}
-PROP='net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy HasAccelerometer'
 SSCCLI=${SSCCLI:-ssccli}
 
 getprop() {
 	busctl get-property net.hadess.SensorProxy /net/hadess/SensorProxy \
 		net.hadess.SensorProxy HasAccelerometer 2>/dev/null | awk '{print $2}'
 }
 
+# 2026-12-19：sensorspd 没在跑（disabled 安全态 / 还没手工起）⇒ 本 boot 不会有 SSC 出数，立刻退 0。
+#   原因：旧循环 30 轮 ×（ssccli --timeout 3 ≈3 s + sleep 5）= ~240 s ⇒ 吃满 TimeoutStartSec 被 systemd 杀成 failed
+#   （boot -1 实测），并把 multi-user.target 拖 240 s；空跑 30 次 ssccli 也没意义。
+#   注意：判据用 is-active（不是 is-enabled）——手工 start 后 enabled=disabled 但 active 也要继续等。
+#   After=elden-sensorspd.service（纯排序）保证 enabled 的 boot 里本脚本跑到时它已是 active（Type=simple）。
+if ! systemctl is-active --quiet elden-sensorspd.service 2>/dev/null; then
+	echo "elden-sensorproxy-sync: elden-sensorspd not active - nothing to sync"
+	exit 0
+fi
+
 i=0
-while [ "$i" -lt $((BUDGET / INTERVAL)) ]; do
-	i=$((i + 1))
+deadline=$(( $(date +%s) + BUDGET ))
+while [ "$(date +%s)" -lt "$deadline" ]; do
+	i=$((i + 1))
 	if timeout 8 "$SSCCLI" --sensor accelerometer --timeout 3 2>/dev/null \
 		| grep -q 'Accelerometer sensor measurement'; then
 		if [ "$(getprop)" != "true" ]; then
 			systemctl restart iio-sensor-proxy 2>/dev/null || true
 			sleep 3
 		fi
 		echo "elden-sensorproxy-sync: ready after $((i * INTERVAL))s (HasAccelerometer=$(getprop))"
 		exit 0
 	fi
 	sleep "$INTERVAL"
 done
 echo "elden-sensorproxy-sync: SSC accelerometer not streaming after ${BUDGET}s - leaving iio-sensor-proxy untouched" >&2
 exit 0
```

细节：
- `date +%s` 在 busybox/coreutils 都可用（设备是 Debian forky/sid，coreutils `date` 在）。
- `ready after …` 的 `$((i * INTERVAL))` 在挂钟循环下**估计值会偏小**（每次实际 ≈8 s）——改成
  `$(( $(date +%s) - start ))`，其中 `start=$(date +%s)` 在循环前取，更贴合实测。
- 去掉 `PROP=…` 死变量（第 18 行，从未引用；`getprop` 里是内联字面量）。
- 可顺便把 `--timeout 3` 降到 `--timeout 1` 让轮询更密（可选，非必需）。
- `set -u` 下新变量都先赋值。

### 4.3 `scripts/deploy-desktop-shell.sh` §19 / §20（最小口径改；行号=现工作树）

§19（955–1001）草案要点：

```diff
 SPS_DST=/usr/local/sbin/elden-sensorproxy-sync.sh
 SPS_UNIT_DST=/etc/systemd/system/elden-sensorproxy-sync.service
@@  --check 分支（970–979）：
+		_sps_type=$("${SSH[@]}" "systemctl show -p Type --value elden-sensorproxy-sync.service 2>/dev/null" 2>/dev/null || true)
+		_ssd_en=$("${SSH[@]}" 'systemctl is-enabled elden-sensorspd.service 2>/dev/null' 2>/dev/null || true)
 		[ "$_sps_en" = enabled ] && ok "elden-sensorproxy-sync enabled（重启后仍会跑）" \
 			|| no "elden-sensorproxy-sync 状态 = ${_sps_en:-?}（要 enabled）"
+		[ "$_sps_type" = simple ] && ok "sync Type=simple（不阻塞 multi-user/graphical 的 boot 队列）" \
+			|| no "sync Type=${_sps_type:-?}（要 simple：oneshot 会在无 sensorspd 的 boot 阻塞最多 240 s 并 failed）"
-		[ "$_sps_acc" = true ] && ok "HasAccelerometer=true（传感器链已在报数）" \
-			|| no "HasAccelerometer=${_sps_acc:-?}（要 true：查 elden-sensorspd / SSC attach / 本单元 journal）"
+		if [ "$_sps_acc" = true ]; then
+			ok "HasAccelerometer=true（传感器链已在报数）"
+		elif [ "$_ssd_en" = disabled ]; then
+			warn "HasAccelerometer=${_sps_acc:-?}（elden-sensorspd=disabled 安全态：手工 start 后才会出数，非 MISS）"
+		else
+			no "HasAccelerometer=${_sps_acc:-?}（要 true：查 elden-sensorspd / SSC attach / 本单元 journal）"
+		fi
```

- run 分支（980–999）：把 `systemctl start elden-sensorproxy-sync.service` 改成
  `systemctl start --wait --wait-timeout=180 elden-sensorproxy-sync.service`（Type=simple 后 `start` 立返；
  `--wait` 等它终止，设备 systemd 263 实测有此项，见 §1；无 sensorspd 时脚本秒退 → 立刻返回）。
  另加 `systemctl reset-failed elden-sensorproxy-sync.service`（清旧的 timeout/failed 残留；当前 `--failed=0`
  但曾出现 `Result=timeout`，重装时该清）。
- 末尾一行 `no "HasAccelerometer=…"` 同样按上面的 disabled 安全态分三支（warn/no）。

§20（1008–1037）草案要点：
```diff
+		_ssd_en=$("${SSH[@]}" 'systemctl is-enabled elden-sensorspd.service 2>/dev/null' 2>/dev/null || true)
 		if [ "$MODE" = check ]; then
@@
-		{ [ "$_ssd_sub" = running ] && [ "${_ssd_nr:-x}" = 0 ]; } && ok "SubState=running 且 NRestarts=0（没有静默重启 loop）" \
-			|| no "SubState=${_ssd_sub:-?} / NRestarts=${_ssd_nr:-?}（要 running / 0）"
+		if [ "$_ssd_sub" = running ] && [ "${_ssd_nr:-x}" = 0 ]; then
+			ok "SubState=running 且 NRestarts=0（没有静默重启 loop）"
+		elif [ "$_ssd_en" = disabled ] && [ "$_ssd_sub" = dead ] && [ "${_ssd_nr:-x}" = 0 ]; then
+			ok "sensorspd disabled 安全态：SubState=dead 且 NRestarts=0（手工 start 才会 running，非 MISS）"
+		else
+			no "SubState=${_ssd_sub:-?} / NRestarts=${_ssd_nr:-?}（要 running / 0，或 disabled 安全态的 dead / 0）"
+		fi
```
（`_ssd_att`、sha、Type、RestartPreventExitStatus 三件不动。sha 门随仓内 unit 自动跟随。）

- 其它文件**不用改**：`rootfs/debian/stage.sh:126-134`（按 `WantedBy=` 自动建 wants 链，仍 multi-user.target）、
  `scripts/denial-rootfs-build.sh:284`（按名 enable，仍 enabled）、`scripts/doctor/22-desktop-chain.py:100-117`
  （ANCHORS 只锚 `elden-sensorspd.service` / `RestartPreventExitStatus`，不含 sync unit）。

### 4.4 可选第二阶段：A（enable `elden-sensorspd`）的前置清单——**本轮不做**

只有同时满足下面才推进（每条都是实据门槛，缺一不可）：
1. 只读前置门全绿（见 `hexagonrpcd-692-investigation-20261219.md` §4 建议的 `sensors-served-root-gate.sh`：
   `sns_reg.conf` sha=`577bae86…`/271 B + `sha256sum -c hrpcd-config.manifest`=140/140 OK +
   `test ! -d sensors/registry/registry` + 顶层 registry 345 文件 + `hexagonrpcd-patched --version` 能跑 + overlay
   空且 fastrpc 可写）；
2. `scripts/forensic-channel.sh --check` = PASS（串口 logger + pstore/blk + kdump）；
3. **用户在场**（可物理 POR）且已裁决重开 D22；
4. 先做**一次** `systemctl start elden-sensorspd` 单变量复验（保持 disabled，按报告 §3.3），通过后才 enable；
5. enable 后还要再做**一次冷启复验**（enabled 状态下第一次冷启），并通过 §5.2 判据；
6. 建议同时落 E3 的跨 boot 熔断器（条件：可用 pstore 的上次 boot console 里「crash detected in adsp」或落盘标记）。

---

## 5. 验收判据

> 前提：先 `bash scripts/deploy-desktop-shell.sh` 落新 unit/脚本并 enable 一次（**设备写**，本报告未执行），
> 再 `systemctl daemon-reload; systemctl reset-failed elden-sensorproxy-sync.service`。

### 5.1 情形 S-without：冷启、sensorspd **仍 disabled**（当前稳态；**需一次真重启**，可在无 sensorspd 时做，**不涉及 DSP attach**）

| 判据 | 期望 |
|---|---|
| `systemctl is-enabled elden-sensorproxy-sync.service` | `enabled` |
| `systemctl show -p Type -p Result -p ExecMainStatus elden-sensorproxy-sync.service` | `Type=simple` / `Result=success` / `ExecMainStatus=0` |
| `journalctl -b -u elden-sensorproxy-sync.service` | 出现 `elden-sensorspd not active - nothing to sync`；**没有** `start operation timed out` / `Failed` |
| `systemctl is-active elden-sensorproxy-sync.service`（boot 完成后） | `inactive`（dead，success）——**不是 failed**；「enabled+active」只在 sensorspd active 的窗口里成立，稳态是 enabled+dead |
| 阻塞判据（两次 journal 时刻差） | `Starting elden-sensorproxy-sync` → `Deactivated successfully/Finished` 间隔 **< 2 s**（实测应为毫秒级）；`Reached target multi-user.target` 不再贴在它之后（对比 boot -1 的 240.0 s / 0.8 ms） |
| `systemd-analyze blame \| grep -i sensorproxy` | **无行**（或 < 1 s） |
| `systemctl --failed --no-legend \| wc -l` | **0**（不再被 sync timeout 顶掉 `device-regression.sh --quick` 的 failed-units） |
| `scripts/deploy-desktop-shell.sh --check` | **MISS=0**（按 §4.3 门改后）：sync sha/enabled/Type 绿；§19 HasAccelerometer=false → **WARN**（安全态）；§20 SubState=dead+disabled+NRestarts=0 → ok（安全态）；attach 失败=0 ok |
| `iio-sensor-proxy.service` | 仍 `active`（sync 快退路径**不应**去 restart 它——脚本首判就退；可用 `systemctl show -p NRestarts iio-sensor-proxy` 或 journal 查无 restart 记录） |
| 总 boot 时长 | 应 ≈ 基准（现 9.084 s kernel + 2m43 userspace；大户是 `elden-time-baseline.service` 2m41，**与本单无关**） |

**S-without 不需要 sensorspd/hexagonrpcd 任何动作**；只是重启。**但重启前必须先落 §4.1–§4.3 的改动**，
否则（a）sync enabled 又会 240 s 阻塞+failed；（b）§19/§20 各多 1 MISS（`--check` 从 MISS=1 变 2–3）。
**重启需用户/总管批准**（本报告是只读单，未执行）。

### 5.2 情形 S-with：冷启、sensorspd **enabled**（可选第二阶段，**需用户在场 + 取证窗口 + 物理 POR 兜底**）

1. 前置：§4.4 的 1–3 全绿；`scripts/forensic-channel.sh --arm sensorspd-coldboot`。
2. `systemctl enable elden-sensorspd.service`（这行是设备写，属阶段二）；`systemctl reboot`。
3. 复位若发生（失败）：串口切 `PDM … crash`/`fatal error received`/`serial closed`；等自回 ~40 s；
   按 `hexagonrpcd-692-investigation-20261219.md` §3.4 恢复；**不要** `remoteproc stop`（#773）。
4. 成功判据：
   - 宿主 `/var/log/elden-serial/ttyACM0.log` **无** `serial closed` 跨过该次 boot；`journalctl --list-boots` 只多 1 个 boot；
   - `systemctl show -p ActiveState,SubState,Result,NRestarts,ExecMainStatus elden-sensorspd` = `active/running/success/0/0`；
     `ps -o etime -C hexagonrpcd-pat` > 180 s；
   - `journalctl -b -u elden-sensorproxy-sync`：`ready after Ns (HasAccelerometer=true)`，`Result=success`；
     `Starting → Finished` 间隔 ≤ ~20 s；**blame 里不出现 240 s 级 sensorproxy**（Type=simple 下不会被算阻塞，
     `Reached target multi-user.target` 也不该等它）；
   - 三属性 `HasAccelerometer/HasAmbientLight/HasProximity` = `b true` ×3；
     `ssccli --sensor accelerometer` 出值（Z ≈ ±9.5 m/s²）；
   - overlay 4 件字节数（#744）：`cam_registry_dump.txt 18628` / `fstempfile 6851` / `sns_reg_version 9` / `registry/DIR 3`；
   - `systemctl --failed` = 0；`bash scripts/deploy-desktop-shell.sh --check` MISS=0。

### 5.3 三属性 true 的复验步骤（S-without 稳态下要手动看传感器时；与现有手册一致）

```bash
# 0) 只读前置门（先绿；见 4.4-1，属报告 §4 建议件；本轮无此脚本则不跳过人工核对）
# 1) 手工起一次（保持 disabled；同一 boot 只能 attach 一次，#741）
ssh root@192.168.7.1 'systemctl reset-failed elden-sensorspd; systemctl start elden-sensorspd'
# 2) 等 attach（10 s 内）后复核 running；再让代理同步（脚本会等到出数并 restart iio-sensor-proxy）
ssh root@192.168.7.1 'systemctl start --wait --wait-timeout=180 elden-sensorproxy-sync.service'
# 3) 判据
ssh root@192.168.7.1 'busctl get-property net.hadess.SensorProxy /net/hadess/SensorProxy \
   net.hadess.SensorProxy HasAccelerometer HasAmbientLight HasProximity'
#  期望 b true ×3；另 ssccli --sensor accelerometer（Z≈±9.5）、overlay 字节数、systemctl --failed=0
```
（S-without 下 sync 冷启会秒退；步骤 2 的 `systemctl start --wait` 是**手动补跑**，不是开机自动。）

**哪些需要真重启 / 用户在场**：
- S-without 验收 = **真重启一次**（无传感器动作，风险低；需总管/用户批准，因为重启会让当前手工态的传感器消失）。
- S-with（阶段二）= **真重启 + 用户在场**（复位失败代价）+ 取证 `--arm` + 物理 POR 兜底。
- 其余（`--check`、sha、is-enabled、journal 回看、`systemd-analyze blame`）都是只读，随时可跑。

---

## 6. 风险与回滚（推荐方案）

| 风险 | 触发 | 缓解/回滚 |
|---|---|---|
| Type=simple 后「`systemctl start` 立返」使 deploy run 分支过早读属性 | §19 run 分支 990–991 | 草案改 `--wait --wait-timeout=180`（systemd 263 支持） |
| 脚本卡死 → 单元长期 active（不阻塞 boot 但显脏） | ssccli 挂起（已有 `timeout 8` 兜） | 挂钟 `deadline` 封顶 ≤ BUDGET（150 s），到点 exit 0 |
| `After=elden-sensorspd.service` 在别人把 sensorspd 改回 oneshot 时死等 | 未来回退 #772 | unit 注释写明前提；§20 仍判 `Type=simple` |
| 门放宽（warn）掩盖真故障 | sensorspd 被误 disable | warn 行明写「sensorspd disabled 安全态」；sensorspd=enabled 时仍 `no`；§20 attach 失败、NRestarts 仍硬判 |
| 冷重启后忘记重跑 deploy（新 unit 没落） | 只 reboot 没 deploy | 先 deploy 再 reboot（§5.1 前提）；或重启后 `--check` 会报 sync sha/Type MISS 提示 |
| 回滚 | 任何不满 | 仓内 `git revert` 上述三件 → `bash scripts/deploy-desktop-shell.sh`（sha 自动推回 + `daemon-reload`）；设备侧 `systemctl reset-failed elden-sensorproxy-sync; systemctl disable elden-sensorproxy-sync`（回到今天的 disabled 态） |

**P2 备注（不属本单，report-only）**：
- `elden-time-baseline.service`（`rootfs/debian/units-extra/elden-time-baseline.service:13` `Type=oneshot` +
  `TimeoutStartSec=300` + `WantedBy=multi-user.target`）当前 **2m41.342 s/次** 占满 blame 榜首，
  与 sync 同一种「oneshot 卡 multi-user」形状（它内部等 NTP 最长 180 s，`WantedBy=multi-user.target` 让整个 boot 等它）。
  今天 `--check` 全绿不查它。是否改成「不阻塞 boot 的同步」另立单，不建议混进本单。
- `elden-sensorproxy-sync.sh:18` `PROP=` 死变量（从未引用）——草案顺手删。
- 本轮未运行 `scripts/deploy-desktop-shell.sh --check` 全量（它会 `device-ctl grab` 写设备 `/tmp`、抢设备锁）；
  只逐条只读复算 §19/§20 的原始读数（见 §1），MISS=1 与任务书一致（sync is-enabled=disabled）。

---

## 7. 证据指针 / 改动文件

| 项 | 路径/读数 |
|---|---|
| unit 真源 | `rootfs/debian/units-extra/elden-sensorproxy-sync.service`（16 行，sha `f1e856d5…`） |
| 脚本真源 | `packaging/elden-userland/files/usr/local/sbin/elden-sensorproxy-sync.sh`（41 行，sha `3ddfaa2f…`） |
| sensorspd unit | `packaging/elden-userland/files/etc/systemd/system/elden-sensorspd.service`（Type=simple :23，sha `9d7e4f64…`） |
| 收敛门 | `scripts/deploy-desktop-shell.sh` §19 955–1001、§20 1008–1037、§8b 345–361；§27 1554+（audio-share，无关） |
| 重建根自动 enable | `rootfs/debian/stage.sh:114-134`（按 WantedBy）；`scripts/denial-rootfs-build.sh:284`（按名 enable） |
| 回归门 | `scripts/device-regression.sh:20,195`（failed-units==0）；`scripts/doctor/22-desktop-chain.py:100-117`（NONPKG/ANCHORS 不含 sync） |
| `/init` 交接 | `rootfs/persistent-overlay/init:277-287,647-675`（init_mode=systemd → exec /sbin/init） |
| PITFALLS | #732 `PITFALLS/sessions/365-unmask-enabled-unit导致开机硬崩循环.md`；#741 `580-…`；#744 `583-…`；#772/#773 `609-sensor-unit-flap-pdleak.md` |
| 事故根因/安全复验 | `reports/hexagonrpcd-692-investigation-20261219.md` §0–§4 |
| 能力恢复/安全态处置 | `reports/device-capability-restore-20261219.md` §3/§4 |
| 取证通道 | `reports/forensic-channel-serial-ramoops-20261219.md` §0/§3 |
| 本轮设备只读读数 | 见 §1 表（journal boot -2/-1/0 时刻、systemctl 读数、ssccli 计时、`systemd-analyze`、`--failed=0`） |

**本轮改动**：只新增本报告 `reports/sensorproxy-sync-boot-policy-20261219.md`。
未动：`scripts/`、`rootfs/`、`packaging/`、`PITFALLS/`、`TASKS/`、`INDEX.md`、`versions/`；**未 commit**；
**设备侧零改动**（全部只读 ssh；未 enable/disable/start/stop、未评估/未重启/未挂起）。

---

## 8. 落实与上机验证（2026-12-19 22:4x–23:0x CST，父会话）

- 已按推荐 B+D 改动：`rootfs/debian/units-extra/elden-sensorproxy-sync.service`（Type=simple、After=local-fs/elden-sensorspd、去 TimeoutStartSec）、`packaging/elden-userland/files/usr/local/sbin/elden-sensorproxy-sync.sh`（无 sensorspd 秒退 + 挂钟预算）、`scripts/deploy-desktop-shell.sh` §19/§20（Type 判据 + disabled 安全态 warn/ok）。
- `bash scripts/deploy-desktop-shell.sh` 落位并 `enable elden-sensorproxy-sync`（Type=simple, enabled）。
- **冷启实测（S-without，sensorspd=disabled）**：`reboot -f` 后 `elden-sensorproxy-sync.sh` 立即输出 `elden-sensorspd not active - nothing to sync` 并 exit 0（<1s），**不再阻塞 boot 240 s**；`systemctl --failed=0`；`elden-sensorspd`=disabled/inactive、`iio-sensor-proxy`=inactive、`HasAccelerometer` 不在 bus（安全态）。
- 冷启中另见**既有独立阻塞项**：`elden-time-baseline.service` 在 captive portal 网络下等待 NTP/300s 阻塞 `multi-user.target/graphical.target`（与 sync 无关；本轮手工 `systemctl stop elden-time-baseline` 后两个 target 即 active，桌面恢复；该 unit 未改，留作后续裁决）。
- 未解决（留账）：`scripts/droidloom-cell-net.sh --selftest` 在本机 host resolver 夹具下偶发红（P5/R2/R3，非本轮改动），导致 `deploy-desktop-shell.sh --check` 在 host 环境偶发 `MISS=1`（设备侧判据全绿，`WARN=1` 为 sensorspd disabled 安全态）；按用户指示停手，未继续修该 selftest。
