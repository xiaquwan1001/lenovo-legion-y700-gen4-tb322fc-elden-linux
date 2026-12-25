# 平板硬复位 × 「平板侧 hub / 自主 agent」线索重查 — 2026-12-15

> lane F（r106）· 对象 `root@192.168.7.1`（elden / TB322FC，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-gecf6cff7cb06`）
> 上位：`reports/reboot-investigation-20261215.md`、`-b.md`、`reports/reboot-investigation-20261214.md`、`TASKS/next/T134.md`
> **边界：全程只读**（`device/scripts/device-lock.sh` 持锁 + `timeout -k` + 只读 ssh；零写盘、不 launch、不重启、不改槽位/系统；未碰他人机）。
> 新增证据面 = **平板侧 pi-hub 的会话 JSONL 与 pi-hub journal**（前两轮没查过）；原始件 `out/reboot-inv-hub-20261215/`。

## §0 一页结论（结论先行）

1. **平板侧「hub / 自主 agent」实体已查清**：一台 Debian 平板上的 **pi-hub**（systemd **user** 单元 `pi-hub.service`，用户 `xuqianhui1001`，`node … pi-hub-server/bin/pi-hub.mjs serve`，监听 `0.0.0.0:6768`，`PI_HUB_IDLE_MS=600000`，`maxLive=6`，`Restart=always`，linger=yes）。每来一条用户消息它就 **`spawn pi --mode rpc --session-id <uuid>`** 起一个 pi-coding-agent 子进程；会话逐条落盘到 `/home/xuqianhui1001/.pi/agent/sessions/<cwd>/*.jsonl`。旁挂 `ustc-litellm.service`（`:4000` 密钥池）与**一次性** `night-agents.timer`（`OnCalendar=2026-12-12 00:32:00`，LAST 12-12 00:57、NEXT `-`，**不是每夜**）。宿主 x86 上另有一份独立的 pi-hub，与平板 6768 **无 ESTAB 连接**（不是它直推）。
2. **四次夜间硬复位（E1 12-13 23:35:36 · E2 23:57:31 · E3 12-14 00:45:03 · R4 12-15 00:10:49）时，平板侧确实都有多个 pi 会话正在干活且就在复位前落盘**：最后一条会话条目距复位 **1.5 s（E1）/ 11.8 s（E2）/ 15.5 s（E3）/ 2.7 s（R4）**，每次 2–4 路会话并发（`03-session-alignment.txt`）。⇒ 用户的线索**在事实上成立（4/4）**。
3. **但统计上它与「夜间用户开聊窗口」强混淆，不能据此升为因果**：全窗（12-12 00:31 → 12-15 11:30 ≈ 298 000 s）agent 活跃占比仅 **6.9%**（cov(300 s)=20 552 s），而 4 次夜间复位所在的 23:30–00:45 带内活跃覆盖本身 ≈ **66–100%**（B11 99.5%、B12 66.2%、B0 99.1%、B1 97.3%）⇒ 夜间复位撞上活跃的条件概率本来就 ≈ 0.7–1.0。
4. **逐假设判词**：「spawn 后 14–16 s」**反对**（E3 距最后 spawn 13 min53 s、R4 17 min18 s，只有 E1/E2 成立）；「agent 跑危险命令（`dd if=/dev/mem`、`/dev/pmsg0`、apt/sudo）」**反对**（E1 与 R4 复位前 1 h 内 0 条危险命令；E2 有 `dd /dev/mem` 在 5m51s 前、E3 有 pmsg 写/apt 在 12 min 前）；「负载/热/掉电/panic/内和 watchdog/用户态 reboot」沿用前报**反对**；「agent 活动是必要条件」**反对**（12-12 17:47、19:24、12-13 18:44 三个硬复位 boot 内会话条目 = **0**）；「agent 活动充分」**无区分力**（缺长时「活跃但未复位」的干净样本）。
5. **结论仍停在「硬复位，复位方在固件/安全域侧」**；本轮把「用户态可观测的 agent 活动」这一候选**记录为共同项但不成立为触发者**，并给出 3 条可检验的下一步（§4）。若要钉「谁拉低 PS_HOLD」，仍需要 XBL/TZ/hyp 侧日志面或 pmsg 死前现场加强（本机 APSS 侧到此封顶）。

## §1 平板侧 hub / 自主 agent 实体清单（命令 + 原始输出，详见 `out/reboot-inv-hub-20261215/01-entity-device.txt`）

| 项 | 读数（原文） | 判据命令（持锁只读） |
|---|---|---|
| 主体进程 | `xuqianh+ 1890 … /home/xuqianhui1001/.local/share/pi-node/v24.22.0/bin/node /opt/node-v24.22.0-linux-arm64/lib/node_modules/pi-hub-server/bin/pi-hub.mjs serve`（09:39:45 起） | `ps -eo user,pid,etime,comm,args` |
| 端口 | `LISTEN 0.0.0.0:6768`（pid 1890）；`127.0.0.1:4000 litellm`；`127.0.0.1:7890 mihomo`；`127.0.0.1:9090 BettboxCore` | `ss -ltnp` |
| 单元（user 1001） | `pi-hub.service`（`Restart=always`、`ExecStart=…pi-hub.mjs serve`、`WorkingDirectory=/home/xuqianhui1001`、`EnvironmentFile=…/hub.env`、`PI_HUB_IDLE_MS=600000`）、`ustc-litellm.service`（`ExecStart=%h/litellm/start.sh`） | `cat ~/.config/systemd/user/pi-hub.service`、`su -s /bin/sh xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 systemctl --user list-units --all'` |
| 定时/自启 | `night-agents.timer`（`OnCalendar=2026-12-12 00:32:00`，LAST `Sat 2026-12-12 00:57:37`，NEXT `-`）→ `night-agents.service`（`User=xuqianhui1001`，`ExecStart=~/bin/night-agents.sh`）；user 无 timer；`crontab -l -u xuqianhui1001` = `no crontab`；`/etc/cron.d` 仅 `e2scrub_all`；linger=`root` + `xuqianhui1001` | `systemctl list-timers --all`；`cat /etc/systemd/system/night-agents.*`；`ls /var/lib/systemd/linger` |
| 会话库 | `~/.pi/agent/sessions/{--home-xuqianhui1001--, --home-xuqianhui1001-projects-Median--, …-piliplus--}/*.jsonl`（24 个，12-10 起）；`subagent-artifacts/` | `ls -la ~/.pi/agent/sessions/`；`find … -name '*.jsonl' -printf '%TY-%Tm-%Td %TH:%TM %s %p'` |
| 配置/状态 | `~/.config/pi-hub/{hub.env(3 键), settings.json{maxLive:6,allowSelfUpdate:true}, hub-6768.json{pid:1890,…}, interrupted.json{SIGTERM 01:39:14Z}, devices.json(vivo-test revoked; V2454A android 17), update-cache.json(0.49.1)}` | `cat`/`sed 's/=.*/=<redacted>/'` |
| 日志面 | **user-1001.journal**（`node[pid]: … spawn pi --mode rpc … cwd=…`、`evict/open`、`reap <id> idle 646s`、`exit <id> 143 null`、`SIGTERM: closing hub + child sessions`）；`/var/log/elden-probe/probe.log`；`/root/powerlog.txt`；`/var/log/elden-abl/` | `journalctl -b <boot> _SYSTEMD_USER_UNIT=pi-hub.service` |
| 工作树 | `~/work/kirin-tool-linux`、`~/projects/{Median,piliplus,pi-hub}`、`~/pi-plugins`、`~/pi-relay`、`~/hw-stability`、`~/night-agents/logs`、`~/repos/ustc` | `ls -la ~` |
| 宿主侧 | 宿主自己的 `~/pi-hub-suite/pi-hub`（pid 2290）+ `pi-web`（127.0.0.1:8504）；`ss -tnp | grep 192.168.7.1:6768` = **空**；仓内 `grep -rn 6768 scripts/ reports/ TASKS/` 仅命中部署文档 | `ps`、`ss`、`grep` |

**行为链（原文）**：`node[388165]: 2026-12-14T15:35:04.114Z spawn pi --mode rpc --session-id ec8141f6-… cwd= /home/xuqianhui1001` → 会话 JSONL 逐条落盘（带 `timestamp`/toolCall/toolResult）→ 空闲 600 s 后 `reap … idle 646s` + `exit … 143`。**每次夜间硬复位都落在「有 2–4 个会话在写 JSONL」的时刻**。

## §2 时间线对齐（四次夜间硬复位 × hub/agent 活动；原始件 `03-session-alignment.txt`、`05-probe-windows.txt`）

| 事件 | 复位时刻 CST | 最后一条会话条目（距复位） | 几路活会话 | 复位前 hub 事件（spawn/reap/hub 重启） | 复位前 1 h 危险命令（扫描） | probe 末值（load1/tmax/屏） |
|---|---|---|---|---|---|---|
| **E1** | 12-13 **23:35:36**（窗口 23:35:35–45） | `f6c06e58` **23:35:34（1.5 s）**；`ec8141f6` 23:35:29（6.5 s）；`4538b174` 23:35:07 | 3 | spawn 23:35:04（ec8141f6）/23:35:11（f6c06e58）；**前 1 min hub 两次重启**（23:33:46、23:34:02 SIGTERM→新 node） | **0 条**（gh/git/cat/ls；23:35:29 发起 `git clone`） | 0.08 / 42.6 ℃ / 灭 |
| **E2** | 12-13 **23:57:31**（23:57:26–36） | `ecc61b53` **23:57:19（11.8 s）**；`751c6a76` 23:57:14；`4538b174` 23:57:11；`ec8141f6` 23:57:09 | 4（+1 静止） | spawn 23:57:12（ecc61b53）；23:56:02 reap 4538b174 | **1 类**：`sudo dd if=/dev/mem bs=4096 skip=$((0xc2000000/4096)) count=1`（ramoops）与 `0x81a00000`（xbl-dtlog）**23:51:40**（前 5m51s，返回「错误的地址」）；其余 apt-cache/curl/glab | 0.29 / 37.6 ℃ / 灭 |
| **E3** | 12-14 **00:45:03**（00:45:00.8–06） | `ec8141f6` **00:44:47（15.5 s）**；`751c6a76` 00:44:44（18.7 s，随后 `reap idle 653s`+`exit 143`） | 2 | spawn 00:30:53/00:31:00/00:31:10（boot 210e2542）；00:44:44 reap | **2 类**：`sudo -n apt-get install -y libusb-1.0-0-dev …`（00:32:26，dpkg 到 00:32:38）；`printf "TEST…" > /dev/pmsg0`（00:32:34）+ `elden-pmsg-heartbeat.sh`（00:33:51 起）；均在 12 min 前；无 modprobe/kexec/sysrq | 2.37 / 60.7（峰值 76.0）℃ / 亮 |
| **R4** | 12-15 **00:10:49**（±3 s） | `e2ae9d99` **00:10:46（2.7 s）**；`ec8141f6` 00:10:38（10.5 s）；`fcb96731` 00:10:35（13.7 s）；`4feeb5f6` 00:10:02 | 4 | 该 boot **8 次 spawn**（23:35:04…23:53:31）；**最后 spawn 距复位 17m18s**；23:56:02 reap 后再无 hub 日志事件 | **0 条**（git/glab/curl/ss/write pi-relay；`4feeb5f6` 在等 `median:r13-build` 后台门结束） | 0.83 / 69.9 ℃(P) / 灭 |

**判读（每条独立可复现）**：
- 四次「复位前 60 s 内有会话落盘」= **4/4**，且最后一条到复位的间隔 1.5–15.5 s ⇒ 会话不是「已空闲很久」，而是**正处在一轮工具调用/工具返回之间**（E1 在 `git clone` 刚发起、E2 在 `glab api` 返回、E3 在 `edit publish.sh` + 起 `dotnet publish` 后台、R4 在 `git fetch ustc` + `curl mihomo` 返回）。这比「进程存在」强得多：**死前 AP 侧用户态在满载工作**（与「先挂死再被复位」的形态不符，与 12-14 §2.3 已有结论一致但更硬）。
- **hub 自身不异常**：E1 前那次 hub 重启（23:33:46/23:34:02）是 `SIGTERM: closing hub + child sessions` 后 systemd 拉起（与 `f6c06e58` 在 23:47-23:53 调 `pi-hub status` / 改 settings 同段）；E2/E3/R4 前无 hub 崩溃（`journalctl … | grep -c Started`：boot a4874506 = 3（含 2 次重启），0eebe23a = 1）。
- **每 boot 的 spawn 数**：a4874506 = 8（全在 23:35–23:53）；0eebe23a = 2（08:33:54/08:33:58，**无消息**，10 min 后 idle reap，**未复位**）；c298aa27 = 0。
- **旧 journal 已轮转**：E1/E2/E3 的 boot journal（3a794ed5 / 08d76a1c / 210e2542）**已不在设备盘上**（`journalctl --header` 最早 9e61f7c2=12-14 15:00；75 MB/文件轮转顶掉），E1–E3 的 journal 末刻引用前报 `out/reboot-inv-20261214/raw/`；但**会话 JSONL 仍在**（本轮新增验证了 E1–E3）。

## §3 与既有已排除项对账 + 逐假设判词

既有已排除（沿用前两报，本轮未翻案）：APSS 无 panic/oops（pstore/kdump 阴性）、非电池掉轨（VBAT 4373 mV / 95%）、非内核 watchdog（Hard watchdog permanently disabled）、非用户态 reboot（powerlog 无 CLEAN-STOP、journal 无 shutdown 序列）、ABL `Reset by PSHOLD` + `Hard Reset`（与干净计划重启逐字相同 ⇒ 无区分力）。

| # | 假设 | 判词 | 依据（本轮读数） |
|---|---|---|---|
| H1 | 「每次夜间硬复位时，平板 hub 上都有 agent 在干活」 | **支持（事实层面 4/4）**，但见 H2/H6 | 四次最后会话条目距复位 1.5–15.5 s；每次 2–4 路活会话（§2） |
| H2 | 「spawn pi 后 14–16 s 触发」（12-14/上轮提出的形态） | **反对**（仅 2/4） | E3 距最后 spawn **13m53s**、R4 距最后 spawn **17m18s**；只有 E1（32 s）/E2（19 s）近似。另：12-15 08:33 两个 spawn 无消息 → 10 min 无复位 |
| H3 | 「agent 在复位前跑了危险/特权命令（`/dev/mem`、`/dev/pmsg0`、apt、modprobe、kexec、sysrq…）」 | **反对**（不具共同性） | E1 前 1 h **0 条**；R4 前 1 h **0 条**；E2 唯一 `dd if=/dev/mem`（23:51:40 前 5m51s，且返回「错误的地址」）、E3 apt+pmsg（12 min 前）。四次唯一共同动作都是普通的 git/glab/curl/编辑 |
| H4 | 「agent 负载 / 内存压力 / 热导致（或放大）」 | **反对** | load1 末值 0.08（E1）/0.29（E2）/2.37（E3）/0.83（R4）；tmax 42.6 / 37.6 / 60.7–76.0 / 69.9 ℃，均未到 70 ℃ 被动 trip / 105 ℃ 关机，内核无 thermal trip；前报 OOM=0 |
| H5 | 「agent 活动是硬复位的**必要**条件」 | **反对** | 12-12 17:47（B5）、12-12 19:24（B6）、12-13 18:44（B8）三个硬复位 boot 内 **会话条目 = 0**（`04-active-fraction.txt`）；更早 12-11 10:08 复位前也没有 hub（hub 12-12 00:21 才装） |
| H6 | 「agent 活动是**充分**条件 / 有富集」 | **无区分力** | 7× 粗富集（4/8 vs 6.9% 基线）被夜间带混淆抵消：四次有活动的复位全在 23:30–00:45 用户开聊带内，该带内活跃覆盖率本身 66–100%；缺「长时活跃且不复位」的干净样本（B0/B1 虽活跃 24/34 min 但属 12-12 装机期，无法确认是否计划重启） |
| H7 | 「hub 服务自身崩溃/重启风暴导致整机复位」 | **反对** | E1 前有 2 次 SIGTERM 重启（23:33:46、23:34:02），但 E2/E3/R4 前无 hub 重启；hub 重启只是 node 进程，不可能拉低 PS_HOLD |
| H8 | 「固件/安全域（TZ / AOP / Gunyah hyp）主动拉低 PS_HOLD 的硬复位」 | **仍不可判（剩余唯一自洽解释）** | 与前两报一致：APSS 三路阴性、ABL `PSHOLD`+`Hard Reset`、`Hyp version:1`、`HW Wdog Setting from PCD: Enabled`；本轮把最后一个用户态可见候选（agent 活动）核到「共同项但非因果」，未产生新支持 |
| H9 | 「用户态 reboot / panic / 掉电 / watchdog / 长按」 | 沿用前报 **反对**（H55 长按仍缺人工样本） | 详见 `reports/reboot-investigation-20261215{-b,}.md` §1 |

**净结果**：文本「夜间复位时 agent 在干活」**是真的**，但它是「用户 23:30 开聊 → hub spawn 会话 → 干到午夜」的结果；它与复位事件共享同一时间带，**不能从「同时」推出「因为」**。四个具体的 agent 动力学假设（H2/H3/H4/H7）全部落在反对侧；必要条件（H5）被三个无 agent 的硬复位否掉；丰富度（H6）被夜间带混淆。

## §4 下一步（可检验；在边界内给出单变量/观测/回滚）

1. **最低成本强化证据：把「死前现场」搬进 pstore**。设备已有 `/dev/pmsg0` 与 `hw-stability/tools/elden-pmsg-heartbeat.sh`（12-14 00:33 试跑过）。把它做成 `elden-pmsg-heartbeat.service`（开机自启、每 10 s 往 `/dev/pmsg0` 追加「up= loadavg procs cpu_freq_mhz pmic_icl」），下次硬复位后 `dmesg | grep` pmsg 即可看到**死前最后 10 s** 的负载/进程数/频率——这是把 H4（负载/热）与 H1（会话活动）同时可证伪的判据。回滚 = `systemctl disable --now` + 删 unit；已验证写 `/dev/pmsg0` 可行（12-14 00:32:34）。
2. **单变量可控复现（需 1 次用户/窗口配合，持 device-lock、零破坏）**：在平板 hub 上开一个「纯读对话」会话（只 `ls`/`cat`，**不含** sudo/apt/`/dev/mem`/写盘）连续 60 min，同时 `probe.log`+`pmsg` 观察；对照臂 = hub 空置同长（0 会话）。判据：若复位只在「有会话」臂出现（≥2/10 轮 or 1/60 min），则 H1 有支持；若两臂都 0，则夜间复位是偶发/带外触发（H8 加强）。回滚 = 关会话即可。**注意样本量小，一次不复位不能证否。**
3. **加一层「何时、谁」的只读记录**：pi-hub 的 `user-1001.journal` 已记 `spawn/open/reap/exit`，但没有 CPU/负载/网络无关——可在 hub 侧（不改内核）加一行「每 60 s 写一条 load1/会话数到 `~/.pi/hub-tick.log`」，配合 probe 做本报告 §2 的对齐，**不需要新设备面**。回滚 = 删脚本。
4. **若要钉「谁拉低 PS_HOLD」**：只能从 XBL/TZ/Gunyah hyp 侧取证（本机 APSS 侧到此封顶，`out/reboot-inv-20261215-b/abl-full-clean.txt` 全字段已穷举）。未取证边界：**H8 的「谁/为什么」仍是未取证**；本轮新增的是「用户态可见的最后一个候选（agent 活动）已被证到共同项、非因果」。

## §5 指针 / 原始件（`out/reboot-inv-hub-20261215/`）

- `01-entity-device.txt`：实体清单（进程/端口/unit/timer/config/会话库/工作树）+ 命令原文
- `02-hub-journal.txt`：boot a4874506 的 pi-hub journal（spawn/evict/reap/exit/SIGTERM）+ 各 boot 计数 + boot 0eebe23a 的 08:33 spawn 阴性样本
- `03-session-alignment.txt`：四次复位 × 会话 JSONL 对齐（最后条目时刻/距复位/最后 3-5 条工具调用原文）+ 危险命令扫描
- `04-active-fraction.txt`：逐 boot 的 agent 活跃占比（cov 300 s / 60 s）+ 反例
- `05-probe-windows.txt`：四次复位 probe 末段原文
- `06-host-side-and-commands.md`：宿主侧读数 + 命令↔产物对应表 + 启动台账（powerlog CLEAN-STOP / journal 轮转现状）
- `analyze_sessions.py` / `analyze_sessions2.py`：只读分析器（可复现）
- 前情：`reports/reboot-investigation-20261215.md`、`-b.md`、`reports/reboot-investigation-20261214.md`、`out/reboot-inv-20261214/**`、`TASKS/next/T134.md`、`PITFALLS #926/#927/#935`
