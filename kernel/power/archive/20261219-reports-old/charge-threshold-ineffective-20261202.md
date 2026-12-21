# Research: `charge_control_end_threshold=80` 不生效（设备仍到 100% / Full / ~1 A）

> 性质：**只读取证**（`device-ctl ssh` 读 + 静态读内核源）。未写任何 sysfs、未改配置、未重启、未发信、未 commit。
> 设备读数窗口：**2026-12-02 11:31–11:39 CST**（内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`，UTS 与 `build/replay-20261129/pristine-7.3.6` 同属 7.3.6 基线）。
> 本文件是给父代理的产物；如需入仓，请把本文拷成 `archive/20261219-reports-old/charge-threshold-ineffective-20261202.md`（本轮按 Output 约定只写本路径）。

## Summary

该 sysfs 入口由 `drivers/power/supply/qcom_battmgr.c` 提供，**SM8750 走 `sm8750_bat_psy_desc`（= `sm8550_bat_props` 去掉 `POWER_NOW`）**，写入会真的封装成 PMIC-GLINK 消息 `BATTMGR_CHG_CTRL_LIMIT_EN (0x48) {enable=1, target_soc, delta_soc}` 发给 ADSP，**不是"只存不起来"**；而且读回值每次都会向固件发 `BATTMGR_BAT_PROPERTY_GET(prop=26)` 再回填，所以"读到 80"是**固件自己回的 80**。

但是**"设 80 却充到 100%"这条观察本身不构成反例**：upower 历史显示 11:00:49 就已 `100% / fully-charged`（07:23→08:30 与 10:30→11:00 两段充到满），而 80 是 **11:09:48** 才写进去的（sysfs mtime + 内容 80 可复核）。写入发生在"电池已经在 100%"之后，因此**"充到 100%"这一段与阈值无关**。

真正待判的是"已超阈值状态下充电器是否还会往电池灌电流"：11:12–11:22 的独立采样（`archive/20261219-reports-old/power-thermal-audit-20261202.md` §3.3）在 `cap=100 / end=80` 下测得 `current_now` 均值 +199…+1050 mA（进电池），而 11:31–11:39 本轮在 `cap=99 / end=80` 下测得 **−81…−110 mA（净放电，不充）**。两段互相矛盾，**必须用一次"降到 80% 以下再充"的 A/B 才能定性**。结论：**目前不能说"不生效"，也不能说"生效"，但可以确定驱动侧有两处"静默成功"缺陷，使任何失败都对用户不可见。**

## 结论表（每问一行）

| # | 问题 | 结论 | 依据强度 |
|---|---|---|---|
| 1 | 谁实现这个 sysfs 入口 / 是否有下发 | `qcom_battmgr.c`；SM8750 = `sm8750_bat_psy_desc`（`sm8550_bat_props` 去尾项），写入 → `0x48 BATTMGR_CHG_CTRL_LIMIT_EN{enable=1,target,delta}` 经 pmic_glink 发 ADSP；读回 → `BATTMGR_BAT_PROPERTY_GET(prop 26)` 现查固件 | **直接证据**（源码 file:line + 读延迟实测）高 |
| 2 | 写入是否生效 | **固件侧已接收**（固件回读 80；无 `unknown property`/`invalid payload`/超时告警）；**硬件是否执行未知**，且驱动把结果"洗白"（写恒返回 0、0x48 应答不解析 `result`） | 接收=**直接证据** 高；执行=**未定** |
| 3 | 本机有别的层在覆盖吗 | **没有**。`charge-watch.sh` 只写 `input_current_limit`（`/etc/charge.conf` 不存在 ⇒ LIMIT 分支直接 return，不碰阈值）；`psimon` 是内核线程（`kernel/sched/psi.c`）与电源无关；udev 只有 ICL 兜底；无 healthd / upower 写该属性；80 是 **11:09:48 人工写** | 直接证据 高 |
| 4 | 能否只靠 sysfs 限到 80% | **暂不能下结论**；若最终判"不能"，改法在**固件/ADSP 行为**层面（内核已把请求发到位），可上游化的是驱动那两处"静默成功"；最小验证 = 放到 <78% 再充，观察 `capacity` 是否停在 80±1 | 见 §4 |

## Findings

### 1) 归属与写入路径（`build/replay-20261129/pristine-7.3.6/drivers/power/supply/qcom_battmgr.c`）

1. **属性声明与写权限**：`POWER_SUPPLY_PROP_CHARGE_CONTROL_{START,END}_THRESHOLD` 是 power_supply 通用属性，`power_supply_sysfs.c` 映射成
   `charge_control_start_threshold` / `charge_control_end_threshold`。battmgr 侧：
   - `qcom_battmgr_bat_is_writeable()` 对这两个属性返回 1 —— **`qcom_battmgr.c:770-776`**
   - `qcom_battmgr_bat_set_property()` 分发到两个 setter —— **`:784-800`**（`-EAGAIN` if `!service_up`，`:790`）
   - 只有带 `.set_property`/`.property_is_writeable` 的 desc 才可写：`x1e80100_bat_psy_desc`（`:861-868`）、`sm8550_bat_psy_desc`（`:943-955`）、`sm8750_bat_psy_desc`（`:946-954`）；`sc8280xp`/`sm8350` 两个 desc **没有** set_property。
   - 源码：`support`（direct evidence）

2. **SM8750 实际用哪个 desc**：设备 `uevent` 里 `OF_COMPATIBLE_0=qcom,sm8750-pmic-glink` ⇒ `qcom_battmgr_of_variants[]`（`:1741-1748`）给出 `QCOM_BATTMGR_SM8750` ⇒ probe 走非 sc8280xp 分支（`:1822-1832`）选 `sm8750_bat_psy_desc`，其 `.properties = sm8550_bat_props`、`.num_properties = ARRAY_SIZE - 1`（`:946-954`）。`sm8550_bat_props` 里确实含两个阈值属性（**`:930-931`**）。设备侧 `charge_control_*` 两个文件存在且 `-rw-r--r--`，与源码一致。
   （direct evidence）

3. **写入路径（真的下发）**：
   ```
   720 static int qcom_battmgr_set_charge_end_threshold(struct qcom_battmgr *battmgr, int end_soc)
   725     end_soc = clamp(end_soc, CHARGE_CTRL_END_THR_MIN /*55*/, CHARGE_CTRL_END_THR_MAX /*100*/);
   727-728 if (battmgr->info.charge_ctrl_start && end_soc > start) delta_soc = end_soc - start;
   731     ret = qcom_battmgr_set_charge_control(battmgr, end_soc, delta_soc);
   733-735 if (!ret) { info.charge_ctrl_start = end_soc - delta_soc; info.charge_ctrl_end = end_soc; }
   738     return 0;          /* ← 丢弃 ret：超时/EINVAL/固件拒绝一律成功返回 */
   ```
   `qcom_battmgr_set_charge_control()`（**`:672-685`**）：
   ```
   675-683 request = { .hdr.owner = PMIC_GLINK_OWNER_BATTMGR, .hdr.type = PMIC_GLINK_REQ_RESP,
                     .hdr.opcode = BATTMGR_CHG_CTRL_LIMIT_EN /*0x48, :102*/,
                     .enable = 1, .target_soc = target_soc, .delta_soc = delta_soc };
   684     return qcom_battmgr_request(battmgr, &request, sizeof(request));
   ```
   `qcom_battmgr_request()`（**`:349-365`**）`pmic_glink_send()` 后 `wait_for_completion_timeout(..., HZ)`，1 s 内无 ack 返回 `-ETIMEDOUT`。
   ⇒ **写入确实经过 PMIC-GLINK 下发到 ADSP**，不是纯软件记账（direct evidence，源码逐行）。start_threshold 同构（`:687-718`，同样 `:717 return 0` 丢 ret）。

4. **读回路径（不是缓存）**：`qcom_battmgr_bat_get_property()` 每次先调
   `qcom_battmgr_bat_sm8350_update(psp)`（**`:511-533`**：非 sc8280xp/x1e 一律走它）→
   `qcom_battmgr_request_property(BATTMGR_BAT_PROPERTY_GET, prop=26)`（`:459-473`）→ 应答在
   **`:1581-1583 case BATT_CHG_CTRL_END_THR: battmgr->info.charge_ctrl_end = resp->intval.value`** 回填，
   返回给 sysfs 的正是 `battmgr->info.charge_ctrl_end`（`:644-646`）。
   **实测验证**（`read -r` 内建读 200 次，无 fork 开销）：
   ```
   type:                        12 µs/read   ← 无回调
   charge_control_end_threshold: 93 µs/read  ← 有 pmic_glink 往返
   capacity:                    101 µs/read
   charge_control_start_threshold: 101 µs/read
   type:                        13 µs/read
   ```
   ⇒ **每次 `cat charge_control_end_threshold` 都向固件问一次**；读到 80 ⇒ 固件返回 `result=0, value=80`
   （若 `result≠0`，`:1513 battmgr->error = result` 后 `goto out_complete`，get 会失败、sysfs 读报错；设备上无此现象，`dmesg` 里 `unknown property` 计数 = **0**、`unknown message` = **0**）。
   （direct evidence，高）

5. **驱动侧两处"静默成功"（真缺陷，与固件是否遵守无关）**：
   - 0x48 的应答处理**不解析 `result`**：`:1462-1464`
     ```
     case BATTMGR_CHG_CTRL_LIMIT_EN:
             battmgr->error = 0;      /* ← 无条件 0，忽略 resp->intval.result */
     ```
     对比同类属性 `BATTMGR_USB_PROPERTY_SET`（**`:1589-1595`**）：
     `battmgr->error = le32_to_cpu(resp->intval.result) ? -EREMOTEIO : 0;` —— **ICL 会报错，阈值不会**。
     sc8280xp 分支同病：`:1674-1677`。
   - `set_charge_{start,end}_threshold()` **无条件 `return 0`**（`:717` / `:738`），连 `-ETIMEDOUT` 都吞掉。
   ⇒ 用户态无论 `echo` 还是 `charge-ctl.sh limit 80` **永远看到成功**，无法用返回值判别固件是否执行。
   （direct evidence，高）

### 2) 写入"是否生效"：固件接收 = 是；硬件执行 = 未定

6. **固件已接收并保存 80**：证据链 = ① `info.charge_ctrl_end` 只有在 `!ret` 时才被写成 80（`:733-735`）⇒ 请求拿到了 ack；
   ② 读路径每次都向固件 GET prop 26 覆盖该缓存（见 Finding 4 的 93 µs 实测）⇒ 现在读到的 80 是**固件回的**；
   ③ `dmesg | grep -c "unknown property\|unknown message\|invalid payload"` = **0 / 0**（11:38 读）。
   （direct evidence，高）

7. **同类属性的实现差异（本机内核里"只有这一条控制链"）**：
   `grep -n "charge_behaviour\|CHARGE_BEHAVIOUR\|constant_charge" qcom_battmgr.c` → **rc=1，零命中**；
   设备 `ls /sys/class/power_supply/qcom-battmgr-bat/` 也**没有** `charge_behaviour` / `constant_charge_current_max`。
   即：battmgr 只暴露 `charge_control_start/end_threshold` 一对；真正限流的另一条链是
   `qcom-battmgr-usb/input_current_limit`（本机可写，`PITFALLS #734` / `reference/upstream-armadaos-freedom/patches/0150-…` 的本地 payload）。
   两者不是同一层：`input_current_limit` 限"从 USB 取多少"，`charge_control_end_threshold` 限"充到多少 SOC 停"。
   （direct evidence，高）

8. **时序证据推翻"复现"的因果**（关键发现，**这一步把原复现从"反例"降级为"无信息"**）：
   `upower` 电荷历史 `/var/lib/upower/history-charge-…-33.dat`（12-02）：
   ```
   12-02 07:23 83.000 charging → 07:32 86.000 → 07:51 92.000 → 08:22 99.000 → 08:30 100.000 charging
   12-02 09:28 99.000 discharging → 10:24 95.000 discharging
   12-02 10:30 95.000 charging → 10:53 96.000 → 11:00 97.000 → 11:00 100.000 fully-charged
   ```
   sysfs `charge_control_end_threshold` 的 mtime = **2026-12-02 11:09:48**（`charge_control_start_threshold` 仍为 12-01 09:21 = 开机时间，说明 11:09 那次是当天唯一一次写）。
   ⇒ **"充到 100%"发生在写入之前 9 分钟到 4 小时**；当时阈值还不是 80（DT 无 nvmem cell，见 Finding 9，故开机值为固件默认）。
   （direct evidence，高）

9. **开机不会带上 80（持久性缺失）**：设备 `/proc/device-tree/pmic-glink/` 里 **没有** `nvmem-cell-names`/`nvmem-cells`
   ⇒ `qcom_battmgr_charge_control_thresholds_init()`（`:741-768`，从 `charge_limit_en/end/delta` 读 SDAM）在 `:1791` 调用时 nvmem 读失败，
   `info.charge_ctrl_{start,end}` 保持 0，sysfs 初始值来自随后第一次 GET（固件自己的默认）。
   该 nvmem 机制上游只给 X1E80100 用（`x1-crd.dtsi:85-90`、`hamoa-pmics.dtsi:252-262`），elden DTS 未加。
   （源码 direct evidence；"重启后 80 消失"是**推断**，未做重启验证）
   另：仓内 `/etc/charge.conf` **不存在** ⇒ `charge-watch.sh` 的 LIMIT 分支（`scripts/charge-watch.sh:94-98`）直接 `return 0`，
   **不会**在开机/插拔时补写阈值。这也是"只有人工写才有效、重启即丢"的直接原因。

10. **矛盾点：超阈值状态下是否还灌电流，两段实测互反**
    - 独立采样（`archive/20261219-reports-old/power-thermal-audit-20261202.md` §3.3，窗口 **11:11:43–11:14:38**，`cap=100 / status=Full / end=80`）：
      `current_now` 均值 **+199.5 mA（屏亮）→ +1050.5 mA（屏灭稳态）**，`voltage_now` 4.4096 → 4.4380 V 单调上升。
      该报告 §3.1 的口径是"正号 = 流入电池"，并明说**符号是靠电压单调上升推断的**（直接读数是幅值）。
    - 本轮（窗口 **11:31–11:39**，`cap=99 / status=Charging / end=80`，12 点 × 5 s）：
      ```
      11:38:53 cap=99 st=Charging typ=N/A Ib=-81000  Vb=4424000 Iu=744000 Vu=4893000 end=80
      11:39:03 cap=99 st=Charging typ=N/A Ib=-102000 Vb=4424000 Iu=741000 Vu=4880000 end=80
      11:39:48 cap=99 st=Charging typ=N/A Ib=-85000  Vb=4423000 Iu=741000 Vu=4848000 end=80
      ```
      **电池侧 −81…−110 mA（净放电）、Vb 缓降、USB 侧进 741 mA 全被系统吃掉** ⇒ 这一窗口**看起来阈值是生效的**
      （99% 远高于 80%，充电器不往电池灌）。
    - 两段都在"超阈值"状态，结论相反。三种互斥解释，**本轮无法在只读前提下判别**：
      (i) **"仅对下一次充电会话生效"**：11:12–11:14 的 +1.05 A 是 10:30 开始那次充电会话（阈值写入前就启动）的收尾/涓流，不是新会话；
          ADSP 在会话结束时才把 limit 纳入，所以 11:25 之后就不再充了 —— **与唯一一条能自洽解释全部数据的假设吻合**（也正是 `TASKS/dim/D11.md` G7 自己写的猜测）；
      (ii) 固件根本不执行，11:25 后的 −90 mA 只是"电池满 + 系统负载 ≥ 输入"的自然态（巧合）；
      (iii) 符号/派生问题：`qcom,battery-current-inverted` 在 DT 里存在（`/proc/device-tree/pmic-glink/` 有该节点，长度 0 = bool true），
           `:583-590` 会取负；若某窗口 ADSP 上报方向翻转，正负会互串（`PITFALLS`/D14 已多次记 `status`/方向不可靠）。
    （矛盾，**未解决**，高优先）

### 3) 本机是否有别的层在覆盖（逐个排查，均为只读）

| 层 | 事实 | 是否碰 `charge_control_*` |
|---|---|---|
| `charge-watch.sh`（PID 661，etimes ≈ 94011 s） | 只写 `qcom-battmgr-usb/input_current_limit`（3 A→500 mA 洼地降档）；日志停在 `07:10:25 RECOVER … retry ICL 3000000 (attempt 1/2)`，之后无写入；`/etc/charge.conf` 与 `/etc/conf.d/charge-watch` **都不存在** | **否**（`scripts/charge-watch.sh:94-98` 有 LIMIT 分支但因 conf 缺失直接 return） |
| `psimon`（PID 614，PPID 2，3 个同名线程） | **内核线程**：`kernel/sched/psi.c:1312 task = kthread_create(psi_rtpoll_worker, group, "psimon")`（7.3.6 的 PSI rtpoll） | 否，与电源无关（**澄清：不是电源脚本**） |
| udev | `/etc/udev/rules.d/90-elden-charge.rules` 只有两条 `RUN+="/usr/local/sbin/charge-icl-fix.sh"`（`ATTR{type}=="USB"`），只顶 ICL | 否 |
| systemd | `systemctl list-units | grep -iE "charge|psimon|upower"` → 仅 `charge-watch.service`(active/enabled) + `upower.service`；无 timer 写阈值 | 否 |
| `upowerd` | 只读+写自己的 history | 否 |
| `healthd` | 早期 dmesg 有 `healthd: Discovered new charger device …` 与 `chargingPolicyPath not found`；**当前无进程**（`ps | grep healthd` 为空） | 未发现写（policy path not found） |
| 持有 power_supply fd 的进程 | 扫 `/proc/*/fd` 找 `power_supply`：**0 个** | — |
| `80` 的来源 | sysfs mtime **11:09:48**，值 80；`charge-ctl.sh limit 80`（`scripts/charge-ctl.sh:60-72`）就是这条写法的工具 | **人工写**（不是自动层） |

（direct evidence，高）

### 4) 判据与"要改什么"

11. **判据（回答第 4 问）**：
    - **现状：不能判"仅靠 sysfs 能不能限到 80%"。** 能确定的两件事是：
      (a) 内核把 `enable=1,target=80,delta=10` 真的发给了 ADSP，且 ADSP 回读 80（固件层不是"没收到"）；
      (b) 现有"充到 100%"的读数**全部发生在写入阈值之前**，因此**不能**作为反例。
    - **若最终判"不能"**，改法分层（**都不执行，只列计划**）：
      | 层 | 改什么 | 说明 |
      |---|---|---|
      | 上游（可做，代价小） | ① `qcom_battmgr.c:1462` / `:1674` 解析 `resp->intval.result`（`-EREMOTEIO`），② `:717`/`:738` 把 `ret` 返出去 | 让"固件拒绝"变成可见的 `EIO`，用户态/脚本才能判；这两条独立于"到底谁不生效"，是纯 bug fix，符合 §7 M 系列"按模块上游化" |
      | 上游（判据补充） | 读一次固件返回的 `result`（临时 debug print / tracepoint），或对 0x48 加 `dev_dbg` | 一次性把"接收"与"执行"分开；也可判断 SM8750 的 battmgr 固件是否实现该 opcode |
      | DT/本机 | 给 `pmic-glink` 加 `nvmem-cells = <&charge_limit_en/end/delta>` + `nvmem-cell-names`（SDAM 偏移见 `hamoa-pmics.dtsi:252-262`） | 解决"重启即丢"，属能力补齐；需先确认 SM8750 的 SDAM 布局与该偏移一致 |
      | 用户态（最省事） | 落 `/etc/charge.conf` 写 `LIMIT=80`（`charge-watch.sh` 已在跑，会周期校对） | 不解决"是否执行"，但保证"阈值一直在位"，让验证不被"重启丢值"干扰 |
    - **最小验证手段（计划，不执行）**：
      1. **主判据（决定性）**：自然放电到 **<78%**（阈值保持 80、`/etc/charge.conf` 落 `LIMIT=80` 防丢），插 PD，30 s 采样
         `capacity / status / charge_type / current_now / charge_control_end_threshold` 共 ≥20 min。
         **PASS** = `capacity` 停在 80±1、`current_now` 落 ~0（或小幅负）、不再上行；
         **FAIL** = `capacity` 越过 82 而 `end_threshold` 仍读 80 ⇒ 固件不执行（此时才谈上游/固件）。
      2. **阴性对照**：同一接线把阈值写 100 再走一遍，必须能充到 100（否则是接线/供电问题而非阈值问题）。
      3. **"会话边界"判别（区分解释 (i)/(ii)）**：在 **cap≈100、阈值 80** 下**拔插一次**，看之后是否立刻停止灌流；
         若拔插前灌、拔插后不灌 ⇒ 支持"仅对下一次充电会话生效"（解释 (i)）。
      4. 全程同时记 `current_now` 的**带符号**原始值（不要用幅值；本轮已见到符号是判据关键）。
    - **副作用提醒**：验证要**放电**，与"避免满电长期涓流发热"的目标一致，无额外风险；但插拔/写阈值都超出本轮只读授权。

### 5) 与 `TASKS/dim/D14.md` 的关系

- D14 的主体是 **SDP 100 mA ⇒ 净放电**，已用 `charge-watch.sh`（ICL 顶到 `current_max` + sag guard）闭环，报告 `archive/20261219-reports-old/usb-charging-dualport-20261126.md`、`PITFALLS #734`。
- 本问题是**另一条旋钮**（`charge_control_end_threshold`，电池视为"充到多少停"），但**同源**：两者都落在"策略在 ADSP，内核只有一层薄壳，本地脚本轮询兜底"这个形状上，故障模式也同族：
  - D14 的教训 ①"ADSP 每次重插把 ICL 拉回 100 mA" ⇒ 本问题对应"**重启/没有 conf 就丢阈值**"（Finding 9）；
  - D14 的教训 ③"电池充满后 ICL 写返回 EINVAL（静默）" ⇒ 本问题对应"**写阈值恒返回 0（更糟，连 EINVAL 都没有）**"（Finding 5）。
  ⇒ 建议把 D14 那条"静默失败"经验升级为**跨旋钮通则**：凡 battmgr 侧写入，都不要用返回值当判据，必须读回 + 观察实际电流。
- 另需注意：`PITFALLS/sessions/14-睡眠挂起.md` #79 写着"设到 ≤当前电量即停充走适配器"——这是**仓内既有断言**，与 11:12–11:14 的 +1.05 A（cap=100、end=80）**不一致**。建议在裁决前把它标为"未复现/待验"，不要拿它当依据。
- 归属建议：本问题与 `TASKS/dim/D11.md` G7（"`charge_control_end_threshold=80` 与实际 100% + 1.05 A 不符"）是**同一件事的两处记账**，且 `archive/20261219-reports-old/power-thermal-audit-20261202.md` §5-Z2 已提出只读核实动作。建议 D11-G7 与本报告合并口径，D14 只保留"共用静默失败通则"的交叉引用。

## Contradictions / Missing evidence

1. **【已解决·推翻原前提】** "设 80 却充到 100%"：upower 时序证明 100% 早于写入（08:30 / 11:00 vs 11:09:48）。原复现**不构成反例**。
2. **【未解决】** 同一"超阈值"状态下：11:12–11:14 有 +199…+1050 mA 进电池（cap=100/end=80），11:31–11:39 是 −81…−110 mA（cap=99/end=80）。两段冲突，无法在只读条件下判别"会话边界 / 不执行 / 符号翻转"。
3. **【证据质量】** 11:12–11:14 那段的**符号是靠电压单调上升推断的**（报告 §3.1 自述），原始 CSV（`out/power-audit-20261202/window-screen-on-3x60s.csv`）本轮未逐行核符号。父代理若要引用"1.05 A 进电池"，必须先核该 CSV 的符号列。
4. **【缺失】** 没有一次"低于 80% 起充"的观测；这是唯一能定性的实验。
5. **【未验证推断】** "重启后阈值丢 80"：依据是 DT 无 nvmem cell + `/etc/charge.conf` 不存在，未做重启实测（重启超授权）。
6. **【未验证】** 固件对 0x48 应答的 `result` 字段是否可能非 0——因为驱动不解析（Finding 5），从用户态不可见；`dmesg` 无告警不能证明 `result=0`，只能证明"有 ack 且 opcode 被识别"（`error=0` 是无条件赋值）。
7. **【外部事实】** 该特性来自 Fenglin Wu 的 8 补丁系列（2025-09-15 v4），自述**只在 QRD8650 与 X1E80100-CRD 上测过**，SM8750 未在其测试矩阵内；且该系列给 X1E80100 加 nvmem 的理由是"开机后固件没有接口能取回阈值"——与本次"SM8750 上 GET 能正常回 80"并不冲突，但说明**不同平台固件能力有差异**，"SM8750 支持"没有上游证据。

## Sources

Kept：
- `build/replay-20261129/pristine-7.3.6/drivers/power/supply/qcom_battmgr.c`（在机内核源；提供全部 file:line 证据：`:102`, `:349-365`, `:456-457`, `:459-473`, `:511-533`, `:641-646`, `:672-685`, `:687-718`, `:720-739`, `:741-768`, `:770-776`, `:784-800`, `:855-955`, `:1462-1464`, `:1581-1583`, `:1589-1595`, `:1674-1677`, `:1741-1748`, `:1791`, `:1822-1832`）
- `Documentation/ABI/testing/sysfs-class-power`（同树）：`charge_control_end_threshold` 语义 = "above which charging will stop… Reading back the value will show the actual threshold set by the driver" —— 用来说明"读回 80 名义上应等于实际阈值"，与实测不符时即为驱动/固件问题。
- 设备只读读数（2026-12-02 11:31–11:39，`device-ctl ssh`）：sysfs 值、mtime、`/proc/device-tree/pmic-glink/*`、upower 历史、`/run/charge-watch.log`、`systemctl`、udev、`/proc/*/fd` 扫描、读延迟 A/B。
- `archive/20261219-reports-old/power-thermal-audit-20261202.md` §1/§3.1/§3.3/§5-Z2（同日独立采样，构成"超阈值仍灌流"的唯一正面证据，并自述符号是推断）
- `TASKS/dim/D14.md`、`TASKS/dim/D11.md` G7、`PITFALLS/sessions/14-睡眠挂起.md` #79（仓内既有断言，用于交叉核对/纠偏）
- `scripts/charge-ctl.sh`（`:60-72` limit 写法）、`scripts/charge-watch.sh`（`:94-98` LIMIT 分支）、`rootfs/debian/udev/90-elden-charge.rules`（只碰 ICL）
- LWN `power: supply: Add several features support in qcom-battmgr driver`（v4, 2025-09-15, Fenglin Wu）— https://lwn.net/Articles/1038110/ ：特性来源、测试平台（QRD8650 / X1E80100）、nvmem 的由来。**direct quote**："It addresses the issue on X1E80100, where there is no interface to retrieve the thresholds from the battery management firmware after boot-up."

Rejected：
- 搜索结果 #3/#4/#6（`ratatoskr.run` 的 2026-06 thermal-mitigation 系列镜像）——与本问题无关（另一功能）。
- `out/mail-20261028/battmgr-verify/qcom_battmgr.c` 等旧快照 —— 与在机源码可能不同版本，未采用（避免版本混淆）。
- `PITFALLS #79` 的"设到 ≤当前电量即停充"作为**结论** —— 与 11:12–11:14 实测冲突，仅作为需纠偏的仓内断言引用。

## Next steps

1. **（父代理决策点）** 是否批准一次"放电到 <78% 再充"的 A/B（§4 步骤 1–3）。这是唯一能定性"能不能只靠 sysfs 限到 80%"的实验；不批准则本问题只能停在"固件已接收、执行未定"。
2. **不依赖实验就能做**：核 `out/power-audit-20261202/window-screen-on-3x60s.csv` 的 `current_now` **符号列**（只读），确认 11:12–11:14 是否真的"进电池"；若是，则"超阈值仍灌流"成立，实验优先级进一步提高。
3. **上游化立项（不等批准即可备料）**：`qcom_battmgr` 两处"静默成功"补丁（解析 0x48 的 `result`；`set_charge_*_threshold` 返回 `ret`）——3–6 行，checkpatch 友好，可并入 §7 M 系列。是否投递另按 `scripts/send-approval.sh` 走闸。
4. **口径收敛**：把 `TASKS/dim/D11.md` G7、`archive/20261219-reports-old/power-thermal-audit-20261202.md` Z2、`PITFALLS #79` 三处与本报告对齐（G7 的"可能是仅对下一次充电生效"目前**是**最自洽的假设，应写成待验而非结论；#79 的断言降级为待验）。
5. **可选（低优先）**：查 SM8750 侧 SDAM `charge_limit_*` 偏移是否与 `hamoa-pmics.dtsi` 一致，为"重启不丢阈值"的 DT 方案铺路。

---

```acceptance-report
{
  "criteriaSatisfied": [
    {
      "id": "criterion-1",
      "status": "satisfied",
      "evidence": "结论表 4 行 + 5 组 findings（每条带 file:line 或设备读数窗口）+ 7 条 contradictions + 5 条 next steps，全部写在 .pi/sessions/subagent-artifacts/outputs/1e52bb43-cfa7-474e-aef7-dc63354fc78d/research.md"
    }
  ],
  "changedFiles": [],
  "testsAddedOrUpdated": [],
  "commandsRun": [
    {
      "command": "grep/sed 读 build/replay-20261129/pristine-7.3.6/drivers/power/supply/qcom_battmgr.c",
      "result": "passed",
      "summary": "定位属性映射 :456-457、set/get 路径 :349-800、0x48 应答 :1462-1464 / :1674-1677、desc :855-955、probe :1791 / :1822-1832"
    },
    {
      "command": "device-ctl ssh（只读）: sysfs 值 / mtime / DT / upower 历史 / charge-watch 日志 / systemd / udev / /proc/*/fd 扫描",
      "result": "passed",
      "summary": "锁定 80 写入时刻 11:09:48、100% 达成时刻 08:30 与 11:00（写入之前）、无第三方层写该属性"
    },
    {
      "command": "device-ctl ssh（只读）: read -r 循环 200 次的读延迟 A/B（type vs charge_control_* vs capacity）",
      "result": "passed",
      "summary": "type 12-13 µs，charge_control_end_threshold 93 µs，capacity 101 µs ⇒ 每次读该属性都走 pmic_glink 向固件取"
    },
    {
      "command": "device-ctl ssh（只读）: 12 点 × 5 s 采样 cap/status/charge_type/current_now/voltage_now/end_threshold",
      "result": "passed",
      "summary": "11:38:53–11:39:48 cap=99 end=80 下电池电流 -81…-110 mA（净放电，不灌流）"
    }
  ],
  "validationOutput": [
    "grep -c 'unknown property' / 'unknown message' = 0 / 0（dmesg，11:38）",
    "grep -n 'charge_behaviour\\|constant_charge' qcom_battmgr.c → rc=1（本机无 charge_behaviour / constant_charge_current_max 实现）",
    "upower history: 12-02 08:30 100.000 charging；11:00 100.000 fully-charged；sysfs end_threshold mtime 2026-12-02 11:09:48",
    "/proc/device-tree/pmic-glink 无 nvmem-cell-names（nvmem 阈值初始化走不通）；/etc/charge.conf 不存在",
    "读延迟 A/B: type 12µs / end_threshold 93µs / capacity 101µs / start_threshold 101µs / type 13µs"
  ],
  "residualRisks": [
    "核心实验（放电到 <78% 再充）未做：'能不能只靠 sysfs 限到 80%' 仍为未定，报告只给出 PASS/FAIL 判据与三条互斥假设",
    "11:12–11:14 '1.05 A 进电池'的符号来自 power-thermal-audit 的推断（电压单调上升），原始 CSV 符号列未逐行核；若符号反了，则全部读数都支持'阈值生效'",
    "'重启后阈值丢 80' 是依据 DT 无 nvmem cell + 无 /etc/charge.conf 的推断，未做重启实测（超授权）",
    "固件 0x48 应答的 result 字段无法从用户态观测（驱动不解析），因此'固件未拒绝'不能当作已证事实",
    "在机内核是 7.3.6-debug-vk189（带本地 vk 补丁），本轮逐行引用的源码取自 pristine-7.3.6 基线；仅对 qcom_battmgr.c 与 build/daily 做过 diff（差异不涉及 charge_control 路径），未对 vk189 补丁集做穷尽核对"
  ],
  "noStagedFiles": true,
  "diffSummary": "无仓库改动；仅新增本轮产物文件（.pi/sessions/subagent-artifacts/... 下），未 commit",
  "reviewFindings": [
    "no blockers",
    "注意：任务正文要求 archive/20261219-reports-old/charge-threshold-ineffective-20261202.md，但 Output 段声明本 artifact 路径为权威 ⇒ 只写了本路径，父代理如需入仓请直接拷贝"
  ],
  "manualNotes": "关键纠偏：原复现的时间顺序不成立——100% 是 11:00（及 08:30）达成的，80 是 11:09:48 才写进去的（sysfs mtime + upower 历史双证），所以『设 80 却充到 100%』不能当作阈值失效的反例。真正可疑的是 11:12–11:22 独立采样在 cap=100 下测到的 +199…+1050 mA（但该报告的符号是推断的，需核 CSV）；本轮 11:31–11:39 在 cap=99 下测到的是 -81…-110 mA（不灌流）。另外确认 psimon 是 kernel/sched/psi.c 的内核线程（PSI rtpoll），与电源无关；udev/charge-watch/upower 都不写该阈值，80 是人工写、且因 DT 无 nvmem cell 与无 /etc/charge.conf，重启会丢。驱动侧发现两处真 bug（0x48 应答不解析 result；set_charge_*_threshold 无条件 return 0），已给最小补丁方向。"
}
```
