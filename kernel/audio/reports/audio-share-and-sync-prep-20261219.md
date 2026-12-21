# audio share 常驻服务 + 平板工作项目与环境同步 — 子代理准备清单

> 性质：**只读 / 规划**（零设备写、零 SSOT 改动、零 commit、零外发）。
> 本报告 = 供总管控产**下一批子代理派工单**的清单：每项给 目标 / 验收判据（可命令复核）/ 现状证据指针 /
> 依赖与前置 / 边界（能改什么·不能碰什么·备份与回退）/ 建议角色卡与模型口径 / 分步任务拆解 / 风险与停手条件 / 待用户裁决。
> 现查时间：**2026-12-19 21:4x–21:5x CST**，设备 `root@192.168.7.1`（USB-NCM）在线、只读探测；
> 主机侧只跑 `ls/cat/systemctl --user is-active/ss/as-cmd -l`。
> 口径：证据分【直接】（本轮实测原文）与【文档】（引已有报告/台账），不混用。

---

## 0. 结论（数字先行）

| 判据 | 现查 | 来源 |
|---|---|---|
| 设备在机 | 在线 / `uname -r` = `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb` / host=`elden` | 【直接】`scripts/device-ctl who` |
| 设备根 | Debian **forky/sid**，`/dev/sda17` ext4 **LABEL=linux**，189G 已用 **3.9G(3%)**（**重建后的新根**） | 【直接】`cat /etc/debian_version`、`df -h /`、`lsblk` |
| `systemctl --failed` | **0** | 【直接】`device-regression --quick` 21:5x 复跑（PASS ssh / session / failed-units） |
| 设备音频栈 | pipewire **active** / wireplumber **active**；Sink = `内置音频 Speaker playback`(vol 0.40)；Source = `内置音频 Internal analog microphone (WCD939x AMIC1)` | 【直接】`wpctl status` |
| UCM2 / tplg | 三件齐（tplg 18 236 B、HiFi.conf、conf.d 均 12-19 21:04） | 【直接】`ls -l` |
| **audio-share 客户端** | **整件丢失**：包未装 / `/usr/bin/as-client`、GUI、`.desktop`、图标、user unit、`config.json` 全无；user unit `is-enabled`=**not-found** | 【直接】`bash scripts/as-client-deploy.sh --check` = **MISS 10 条** |
| **客户端源码 fork** | `~/forks/audio-share` **不存在**；全机找不到任何 `audio-share-client*.deb` / `audio-share-gui*` | 【直接】`ls`/`find` |
| 仓内仅存件 | `rootfs/debian/audio-share/as-client.c`（631 行 / 15 502 B，2026-11-24）——**只是镜像**，不含 Makefile/GUI/deb/unit | 【直接】`wc -l`、`ls` |
| 主机侧服务端 | `audio-share-server.service` = **active**；`as-cmd -l` 有 **2** 个 sink（`ALC897 Digital` / `F27G32Q Pro`） | 【直接】`systemctl --user is-active`、`~/bin/as-cmd -l` |
| 设备→主机端口 | `192.168.7.9:65530` **PORT_OPEN** | 【直接】设备侧 `/dev/tcp` 探测 |
| 音频自愈件 | `wireplumber-alsa-selfheal` 四件 **全缺**（`is-active`=inactive） | 【直接】`ls -l`（对照 `scripts/deploy-wireplumber-alsa-wait.sh` 四件清单） |
| 平板开发环境（12-08/12-11 那一套） | **整层丢失**：无 `id_rsa`/`config`/`known_hosts`、无 `tokens.env`、无 keyring 目录、无 `mihomo/gh/glab/fnm/node/pi`、`/etc/profile.d` 无 `elden-dev.sh`/`zz-proxy.sh`/`zz-fnm.sh`、无 `/root/work`、无 `~/repos`、无 `~/elden-night`、无 `.pi` | 【直接】逐条 `ls`/`command -v` |
| 设备账户面 | `xuqianhui1001` `.ssh` 只有 `authorized_keys`(725 B, 12-19 21:04)；`Linger=no`；`sudo -n` 通 | 【直接】`ls`、`loginctl show-user` |
| 设备出网 | `/etc/apt/apt.conf.d/99host-proxy` 在（`http://192.168.7.9:7890`）；主机 `192.168.7.9:7890` socat LISTEN | 【直接】`cat`、`ss -ltnp` |
| 桌面/会话 | `greetd` 自动登录 `xuqianhui1001`（`/etc/greetd/config.toml` initial/default session）⇒ 开机即有 user manager 与 phosh | 【直接】`cat` |

**一句话**：两条线的共同根因都是「**2026-12-18/19 设备根被毁 → 重建 forky/sid 新根**」，12-19 21:1x 那次能力补充
（`reports/device-capability-restore-20261219.md`）把桌面/音频/触觉/IME/语音补齐了，但**没有覆盖**
（a）audio-share 客户端、（b）平板开发环境那一层。因此本轮不需要「新建一套机制」，主要是**把已有机制重新落回设备 +
把散落的建件收进仓库**（现在客户端建件只存在于一个已消失的 `~/forks/audio-share`）。

---

## 1. 本轮读过的入口与证据基线

- 台账/索引：`TASKS/README.md`（§0 封账口径 + 章节路由）、`TASKS/NEXT.md`（§4 维度总表 / 逐轮读数）、`INDEX.md` §0（12-19 18:0x 事故条 + 17:3x r140 条）。
- 音频：`rootfs/debian/audio-share/`（只 1 文件）、`scripts/as-client-deploy.sh`、`scripts/deploy-desktop-shell.sh` §10（L407–435）、
  `scripts/audio-ucm/`、`scripts/audio-tplg/`、`scripts/audio-alsa-init.sh`、`scripts/audio-path-verdict.sh`、`scripts/audio-metrics.py`、
  `scripts/wireplumber-alsa-selfheal.sh`、`scripts/systemd/wireplumber-alsa-selfheal.service`、
  `scripts/wait-alsa-card-ready.sh`、`scripts/systemd/wireplumber-alsa-wait.conf`、`scripts/deploy-wireplumber-alsa-wait.sh`。
- 同步/环境：`DEVICE/dev-terminal.md`、`DEVICE/README.md` §1.1/§1.1b、`reports/tablet-dev-workstation-20261212.md`、
  `reports/tablet-agent-parity-20261211.md`、`reports/dual-push-audit-20261211.md` §4。
- 现态/事故：`reports/device-state-check-restore-20261219.md`、`reports/device-capability-restore-20261219.md`、
  `reports/phosh-mobian-return-prep-20261219.md`、`reports/incident-20261219-mobian-rootfs-mistake.md`。
- 派工口径：`.pi/ORCHESTRATION.md`（§2 角色卡 / §4 模型 / §5 派工单字段 / §9.5 边做边落盘）、
  `~/.pi/agent/skills/software-development/subagent-dispatch/SKILL.md`、`~/.pi/agent/rules/subagents.md`、`.pi/AGENT-OPS.md` §1/§2/§3/§5。
- 台账历史：`.pi/memory/MEMORY.md:115`（audio-share 收编条）、`archive/topics/INDEX-§0-沿革-20261118-25.md:244`（audio-share 建成原文）、
  `PITFALLS` #654（divert+hold）、#922（greetd 反复失败 → codec pm_runtime 坏）。

**本轮没有改**：`DEVICE/` `TASKS/` `INDEX.md` `PITFALLS/` `scripts/` 任何文件；未 commit。
⚠ 本报告因此**暂无角度层指针**（`scripts/doctor/33-reports-orphan.sh` 会判孤儿），且 `reports/README.md` 未重生
（`scripts/doctor/31-reports-index.sh`）—— **收口由总管做**：挂一条指针 + `python3 scripts/reports-index.py`（或 `--fix` 入口）。

---

## 2. A 块 — audio share 常驻服务（设备侧）

### A0 现状盘点：有什么 / 缺什么

**有（主机侧，健康）**
- PC 服务端 user unit `~/.config/systemd/user/audio-share-server.service`（`ExecStart=%h/bin/as-cmd --bind=0.0.0.0`，
  `Restart=always`，`RestartSec=3`，`ExecStartPre` 30 s 等 sink），现查 **active**、sink 2 个。
- 装机入口 `scripts/as-client-deploy.sh`（`--check` / 默认 apply；含 10 条体检项）。
- 协议实现镜像 `rootfs/debian/audio-share/as-client.c`（TCP 命令 1/2/3 + protobuf AudioFormat + UDP PCM + `pw-cat --playback --raw -`）。

**缺（设备侧，全丢）**
1. 二进制：`/usr/bin/as-client`（musl 静态）、`/usr/bin/audio-share-client-run`（读 `config.json` 的 wrapper）。
2. GUI：`/usr/bin/audio-share-gui`（GTK3+python3-gi）、`/usr/share/applications/audio-share-client.desktop`、hicolor 图标。
3. 单元：`/usr/lib/systemd/user/audio-share-client.service`（包内）+ 配置 `~xuqianhui1001/.config/audio-share-client/config.json`。
4. **构建真源**：`~/forks/audio-share/linux-client/`（`as-client.c` + Makefile + `deb/build-deb.sh` + 单元 + README）**不存在**，本机也没有任何 deb 缓存。
5. 冷起音频自愈件（见 A4）：`wait-alsa-card-ready.sh`、`wireplumber.service.d/50-wait-alsa.conf`、`wireplumber-alsa-selfheal.sh`、`wireplumber-alsa-selfheal.service` 四件**全缺**。
6. 收敛门未覆盖它：`scripts/deploy-desktop-shell.sh` 只有 §10 音频（tplg+UCM+amixer）与 §11 触觉，**没有 audio-share 段**；
   `scripts/device-regression.sh` 的 `audio` 项只判 `wpctl` Sink 含 Speaker，**不判 audio-share**。

### A1 客户端建件回收 / 重建（**前置阻断项**）

- **目标**：让 `scripts/as-client-deploy.sh` 有可用的输入（deb 或可编源），把客户端**真源**搬进仓内（不再依赖 `~/forks/`）。
- **验收判据（命令）**：
  - `test -d ~/forks/audio-share/linux-client` 或 仓内新目录（建议 `rootfs/debian/audio-share/` 扩成完整建件：`as-client.c` + `Makefile` + `audio-share-client.service` + `README.md`）；
  - `ls -t $FORK_DIR/dist/audio-share-client_*_arm64.deb | head -1` 存在且 `dpkg-deb -I` 非空；
  - 回归：`sha256sum rootfs/debian/audio-share/as-client.c` 与 fork 内同名件一致（或显式声明「仓内为唯一真源」）。
- **现状证据指针**：【直接】`ls ~/forks/audio-share` → No such file；`find ~ -name 'audio-share-client*'` → 0；
  【文档】`.pi/memory/MEMORY.md:115`（「客户端源码 SSOT = 上游 fork `xiaquwan1001/audio-share` 的 `linux-client/`，本仓 `as-client.c` 只是镜像」）。
- **依赖与前置**：访问 `github.com` 在平板不通、主机通（代理 127.0.0.1:7890）；若走 clone 需凭据（`gh` / `~/.config/pi-auto/tokens.env`）。
- **边界**：可写 `rootfs/debian/audio-share/**`、`scripts/as-client-deploy.sh`（或新脚本，由总管定）；**不得**改 `TASKS/`/`DEVICE/`/`INDEX.md`。
  备份/回退：改 `as-client-deploy.sh` 前 `git diff` 留档；仓内不覆盖既有 `as-client.c` 前先 `cp` 到 `backup/`。
- **建议角色卡 / 模型口径**：`impl-worker`（单路径有界实现）；模型**不写 `model:`**（继承 `subagents.defaultModel`），**不写 `maxThinking`**，工具面继承。
- **分步拆解**：
  1. 先只读确认 fork 是否在别处有副本（`gh repo view xiaquwan1001/audio-share`、`find ~ -name linux-client`、云盘 `pan:backup/...`）。
  2. 有副本 → 直接取回；无副本 → 在仓内重建最小建件（见 D1 裁决：是否保留 GUI）。
  3. 用主机交叉工具链出 musl 静态 aarch64 `as-client`（对照 `scripts/as-client-deploy.sh` 头注的包内容清单）。
  4. 写 `--check` 能认的落点，并保持 `scripts/as-client-deploy.sh` 的两条已知坑（`/etc/systemd/user` 旧单元覆盖、`/usr/local/bin/as-client` 旧件搬走）。
- **风险与停手**：fork 取不到且用户未裁「最小件 vs 全套」→ 停，不在缺建件情况下硬改 `as-client.c` 语义（协议逐字节对齐 `NetClient/NetworkIO.kt`，改错会让服务端每 5 s 踢客户端）。
- **待裁**：D1。

### A2 systemd 常驻单元设计（开机自启 + 失败重启）

- **目标**：给出设备侧 `audio-share-client` 的单元定稿（形态、依赖、重启策略、超时），并落进建件。
- **现状【文档】**：历史形态 = **user unit**，`/usr/lib/systemd/user/audio-share-client.service`（deb 内），user=xuqianhui1001，
  配置 `/home/<dev>/.../.config/audio-share-client/config.json {host,port,target,latency,autostart}`；
  冷起自连实测通过（`archive/topics/INDEX-§0-沿革-20261118-25.md:244`：384 KB/s = f32/2ch/48 kHz 满速、
  `systemctl --user is-active` = active）。
- **设计要点（建议定稿）**：
  - `[Unit]`：`After=pipewire.service`、`Wants=pipewire.service`（**不要** `After=wireplumber.service` / `PartOf=`——`PITFALLS` 见
    `scripts/systemd/wireplumber-alsa-selfheal.service` 头注：`PartOf` ⇒ start-limit-hit，`After` ⇒ 4 ms 被 TERM）；
    **不要** `After=graphical-session.target` 之外再加硬依赖（`greetd` 自动登录已保证 user manager 在）。
  - `[Service]`：`Type=simple`、`Restart=always`、`RestartSec=3`、`StartLimitBurst` 别写成 0（默认 5/10 s 更安全）、
    `ExecStartPre=/bin/sh -c 'for i in $(seq 1 30); do wpctl status … | grep -q Speaker && exit 0; sleep 1; done; exit 0'`（等真 sink，**只等不报错**，
    口径抄 `scripts/wait-alsa-card-ready.sh`「不扰动被测量对象」）；`TimeoutStartSec` 有界。
  - 常驻保障：`Linger`（现查 **no**）。若希望「未登录也常驻」或「桌面会话重启不带走它」⇒ `loginctl enable-linger xuqianhui1001`；
    否则依赖 `greetd` 自动登录（现查存在）。这是 **D2 裁决点**。
  - `as-client` 自身已「链路断 → 每 3 s 重连，不退出」（`as-client.c` 头注：`Exit status: non-zero only on bad arguments; link loss reconnects forever`）
    ⇒ unit 的 `Restart=` 只管**进程死**，不要靠 unit 做重连。
- **验收判据（命令）**：
  ```sh
  runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 systemctl --user is-enabled audio-share-client   # enabled
  runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 systemctl --user is-active  audio-share-client   # active
  runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 systemctl --user show audio-share-client -p Restart -p RestartUSec -p ExecStart
  loginctl show-user xuqianhui1001 -p Linger      # 期望值与 D2 裁决一致
  # 失败重启判据：kill 掉进程后 3–8 s 内 NRestarts +1、state 回 active
  runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 systemctl --user show audio-share-client -p NRestarts -p ActiveState
  ```
- **边界**：可写单元文件与 `as-client-deploy.sh` 的部署段；**不要**动 `wireplumber.service` 本体（只加 drop-in，见 A4）。
  备份/回退：旧 unit/旧二进制按 `as-client-deploy.sh` 既有做法搬到 `/root/*.pre-deb`；卸载 = `systemctl --user disable --now audio-share-client` + `rm -f ~/.config/systemd/user/...`。
- **角色卡 / 模型**：`impl-worker`（写单元与脚本）+ `physical-exec`（真机落位/复核，持设备锁、串行）。模型不写 `model:`。
- **风险与停手**：`systemctl --user` 必须以 `runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001` 走（root 裸跑打到 root 的 user manager ⇒ 无合成器/无 PipeWire，**历史踩过**：`TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md:25`）；命中即停并改调用形。
- **待裁**：D2。

### A3 与 PipeWire / UCM 的关系（声音从哪一路出、凭什么「有 sink」）

- **目标**：明确 audio-share 客户端**只消费** PipeWire 的默认/指定 sink，不碰 UCM；并把「冷起没真 sink」这一层用既有自愈兜住。
- **现状【直接】**：`wpctl status` 的设备 = `49. 内置音频 [alsa]`、Sink = `50. 内置音频 Speaker playback`、
  Source = `51. 内置音频 Internal analog microphone (WCD939x AMIC1)`；`pw-cat` 在 `/usr/bin`（`as-client` 就是往 `pw-cat --playback --raw -` 灌 PCM）。
  主机侧 `as-cmd -l` 现查有 2 个 sink（`ALC897 Digital` / `F27G32Q Pro`）⇒ 服务端采集侧不缺。
- **缺口（设备）**：`scripts/deploy-wireplumber-alsa-wait.sh` 的四件**全不在机** ⇒ 冷起时 ADSP 音频图晚于声卡时
  WirePlumber ACP 探测失败 → 只剩「虚拟输出」→ `as-client` 的 `pw-cat` 无真 sink（历史观感 =「平板静音但两端都 active」的另一条成因，
  与 `MEMORY.md:115` 的主机侧 `as-cmd` 枚举空是**两条**独立故障，别混）。
- **依赖与前置**：`scripts/deploy-wireplumber-alsa-wait.sh`（幂等，`--verify-only` 已带判据）现成，可直接跑；UCM2/tplg 三件已在机。
- **验收判据（命令）**：
  ```sh
  runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 wpctl status | sed -n '/Sinks:/,/Sources:/p'   # 出现 Speaker playback
  runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 systemctl --user is-active wireplumber-alsa-selfheal
  bash scripts/deploy-wireplumber-alsa-wait.sh --verify-only            # 主机侧：四件 + drop-in + 节点
  bash scripts/device-regression.sh --quick                             # audio 项 PASS
  ```
- **边界**：只装四件 + enable unit；**不动** `wireplumber.service` 本体、不动 UCM 文件（UCM 由 §10 管）。
- **角色卡 / 模型**：`physical-exec`（上机幂等入口）。模型不写 `model:`。
- **风险与停手**：`wireplumber-alsa-selfheal.service` 只能 `After=pipewire.service`（三条实测坑写在脚本头注 ③④⑤）；
  若上机后 `wpctl status` 超过 8 s 不返回，按脚本口径 `SELFHEAL_WPCTL_TIMEOUT` 处理，不要无线重试。
- **待裁**：无（属「装回既有件」）。但需总管确认是否把 `deploy-wireplumber-alsa-wait.sh` 接进 §10 收敛段（见 A6）。

### A4 端到端验收（数字判据，不用耳朵听）

- **目标**：把「PC 声音 → 网络 → 平板出声」变成一条可复跑的数字判据。
- **验收判据（命令 / 数字）**：
  1. 设备侧会话流：`runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 wpctl status | grep -c pw-cat` ≥ 1；
  2. 连接真发生：`journalctl --user-unit audio-share-client -n 40 --no-pager` 命中 `TCP connected|play session` ≥ 1；
  3. 码率（历史实测满速）：`wpctl status` 里 `pw-cat` 挂 `Speaker playback [active]` + **~384 KB/s = f32/2ch/48 kHz**；
  4. 一键体检：`bash scripts/as-client-deploy.sh --check` → 期望 **0 MISS**（现查 10 MISS）；
  5. 音频链路本体回归（不依赖 audio-share）：`scripts/audio-path-verdict.sh --go`（三段判据 + 安全门，会短暂放 1 kHz 纯音）；
  6. 桌面回归：`scripts/device-regression.sh --quick`（`audio` PASS、`failed-units`=0）。
- **现状证据指针**：【直接】`as-client-deploy.sh --check` 10 MISS；【文档】`MEMORY.md:115`（端到端正常证据口径）、
  `archive/topics/INDEX-§0-沿革-20261118-25.md:244`（384 KB/s）。
- **风险与停手**：`audio-path-verdict.sh` 有一条安全门（sink monitor 地板 > −55 dBFS 判 SKIP）——**有人正在听歌时会 SKIP，不要绕过**；
  当前 21:5x `device-regression --quick` 的 `screenshot` 项 **FAIL（grab rc=1 bytes=0）**、`windows` **SKIP** ⇒ 属屏/会话现态（可能熄屏），
  **不得据此判音频或桌面坏**，先按 `device-ctl unlock`/唤醒口径复核。
- **角色卡 / 模型**：`verify-worker`（只读独立复核，不同 session 重跑同一 gate）。模型不写 `model:`、不写 `maxThinking`。

### A5 主机侧对齐（只读确认，一般不用改）

- **目标**：保证服务端一直在且能连。
- **验收判据**：`systemctl --user is-active audio-share-server` → active；`~/bin/as-cmd -l` → 至少 1 个 `id:`；
  `ss -ltn | grep 65530`；设备侧 `timeout 5 bash -c "cat </dev/null >/dev/tcp/192.168.7.9/65530"` → 通。
- **现状**：【直接】全部满足（ufw 一条因无 NOPASSWD 未读，见 §6 清单；历史口径在 `as-client-deploy.sh` 头注 ②）。
- **边界**：不动主机 user unit（现成 active）；改 ufw 需 sudo（**属人工门**，`.pi/AGENT-OPS.md` §1）。
- **待裁**：无。

### A6 把 audio-share 接进收敛门（防「下次重建又丢」）

- **目标**：新一轮根重建后，`deploy-desktop-shell.sh --check` MISS=0 就代表 audio-share 也在。
- **验收判据（命令）**：`bash scripts/deploy-desktop-shell.sh --check | grep -i audio-share`（新增段命中）；
  阴性对照：卸载客户端后 `--check` MISS ≥ 1。
- **边界**：只加**一段 `--check` + 一段幂等装回**（调 `as-client-deploy.sh`，不复制其逻辑）；**不写死** `~/forks` 路径（用 `AS_DEB=`/`FORK_DIR=` 覆盖）。
- **角色卡 / 模型**：`impl-worker`（改脚本）+ `verify-worker`（阴性对照）。
- **风险与停手**：`deploy-desktop-shell.sh` 已被 `device-capability-restore-20261219.md` 用过两轮（MISS 56→3），
  改它要**只增段**、不要动 §10/§11；改前 `git diff` 留档 + 跑 `bash -n`。

---

## 3. B 块 — 平板工作项目与环境同步

### B0 现状盘点：12-08/12-11 那一套现在还剩什么

**剩（【直接】现查）**
- 设备入口：`ssh elden` / `ssh elden-root`（主机 `~/.ssh/config` 三个别名：`elden`/`elden-root`/`elden-ts`）；
  设备两账户 `authorized_keys` 各 725 B（12-19 21:04 落位）；`xuqianhui1001` 在 `sudo` 且 `sudo -n` 通。
- 出网：`/etc/apt/apt.conf.d/99host-proxy` → `http://192.168.7.9:7890`；主机侧 `192.168.7.9:7890`（socat）LISTEN。
- 会话：`greetd` 自动登录 `xuqianhui1001`（`/etc/greetd/config.toml`）。
- 主机侧：`git-dual-push` / `git-ustc-sync`（`~/bin/`）、`pan-sync`、`rclone`、`~/.config/pi-auto/tokens.env`、`~/.ssh/id_rsa`。

**丢（【直接】现查全空）**
| 类别 | 12-08/12-11 曾在 | 现查 |
|---|---|---|
| SSH 出站身份 | `/root/.ssh` 与 `/home/xuqianhui1001/.ssh` 各一套 `id_rsa(.pub)`+`config`+`known_hosts`（同主机同一把 key） | 两个目录**只有** `authorized_keys` |
| 凭据 | `~/.config/pi-auto/tokens.env`（0600）、`~/.config/glab-cli/*`、`~/.config/gh/hosts.yml` | 全无 |
| 代理栈 | `/usr/local/bin/mihomo` + `/etc/mihomo/*` + `mihomo.service`（enable）；`/usr/share/Bettbox`；`/etc/profile.d/zz-proxy.sh` | 全无（`command -v mihomo` 空） |
| 工具链 | `gh` `glab` `fnm` `node v26.14` `mosh` `rg/fd/fzf/bat/tree` `gdb` `aria2` `git-lfs` `netcat-openbsd` | 无 `gh/glab/fnm/node`（`command -v` 空） |
| agent 面 | `~/.pi/agent/*`（settings/models/auth/skills/agents/memory/mcp.json）、`pi 1.9.1`、`litellm` + `ustc-litellm.service`、`pi-hub` | `~/.pi`、`/root/.pi` 均不存在 |
| 工作项目 | `/root/work/{Median,PiliPlus,pi-hub-suite}`（12-12）、`~/repos/{Median,PiliPlus,pi-hub-suite,pi-plugins}`（12-11）、`~/elden-night/{scripts,TASKS,PITFALLS,reports}` | 全无；`find ~ -name .git -maxdepth 3` = 0 |
| keyring | `gnome-keyring-daemon`（在跑）+ `~/.local/share/keyrings/默认密钥环.keyring` + 7 条 web-search 凭据 | 目录不存在（服务在跑） |
| 统一 env | `/etc/profile.d/elden-dev.sh`（PATH/ANDROID_HOME/USTC_KEY_1）、`zz-fnm.sh` | `/etc/profile.d` 只有 Debian 自带 6 个 |
| linger | `loginctl enable-linger root`（12-12 pi-hub） | `Linger=no`（`xuqianhui1001`） |

**文档真源（要读的）**：`DEVICE/dev-terminal.md`（§1 最小集 / §2 代理栈 / §2b SSH 与凭据 / §4 验收命令 / §5 五条坑）、
`DEVICE/README.md` §1.1b、`reports/tablet-dev-workstation-20261212.md`（§1 网络矩阵 / §2 已装件 / §3 模型面 / §5 仓 + aapt2 风险）、
`reports/tablet-agent-parity-20261211.md`（§3 同步面/不同步面、§7 MCP 绝对路径坑、§8 keyring 口径）、
`reports/dual-push-audit-20261211.md` §4（平板用 git 而非 rsync 铺）。

⚠ **重要事实**：这些「曾在」的机制**真源不在仓库里** —— `elden-dev.sh`、`zz-proxy.sh`、`zz-fnm.sh`、`mihomo` 配置拷贝步骤、
`tokens.env` 同步步骤、pi 对等面同步清单，都只写在**报告文字**里，没有任何脚本。
所以 B 块不是「跑一个脚本」，而是**先把散落的步骤收成一个幂等入口**（见 B8），否则每次重建都要重读四篇报告。

### B1 SSH 出站身份与反向通道（最小可用面）

- **目标**：设备能用同一把 key 出站（`git.ustc.edu.cn` 等）+ 能 `ssh pc` 回主机；主机仍能 `ssh elden`。
- **验收判据（命令）**：
  ```sh
  ssh elden 'ls -l ~/.ssh /root/.ssh'                              # 两处各有 id_rsa(600)/id_rsa.pub/config/known_hosts
  ssh elden 'ssh -o BatchMode=yes git@git.ustc.edu.cn'             # 出站握手（或 git ls-remote 用公共仓）
  ssh elden 'ssh -o BatchMode=yes pc hostname'                     # 反向别名（Host pc = 192.168.7.9）
  ssh elden 'grep -c "Host pc" ~/.ssh/config'                      # ≥1
  ```
- **现状证据指针**：【直接】设备 `.ssh` 只有 `authorized_keys`；`DEVICE/dev-terminal.md` §2b（同步内容与 5 站点 `ssh -T` 实测）；
  `reports/tablet-agent-parity-20261211.md` §7（反向别名 `pc`/`pc-campus` 与其判据）。
- **依赖与前置**：主机 `~/.ssh/id_rsa`（无口令）；设备 `authorized_keys` 已在（不用动）。
- **边界**：**只写**设备 `/root/.ssh` 与 `/home/xuqianhui1001/.ssh`（`device-ctl put` + `chmod 600/700`）；
  **禁止**把私钥写进仓库/报告（全局规则 2/27）；**不动** `authorized_keys`（入站授权）。回退：`rm` 新增的 4 个文件即可。
- **角色卡 / 模型**：`physical-exec`（上机落件）。模型不写 `model:`。
- **风险与停手**：私钥经 ssh 传输是允许的（同机主人口径，12-08 已做过）；若出现 `Permission denied` 且不是 key 问题 ⇒ 停（可能 `IdentitiesOnly` / 别名覆盖 User）。

### B2 出网与代理（决定后面能装什么）

- **目标**：明确「设备靠什么出网」并把它落成**可判据**的现态，不再依赖回忆。
- **现状【直接】**：WiFi 连 `ustc-guest` 是 **captive portal**（12-19 报告 §1），任何直连 HTTP(S) 被劫持；
  现唯一可用出口 = **主机 USB-NCM 侧代理** `http://192.168.7.9:7890`（apt 已走 `99host-proxy`；`curl -x` 到 mirrors/deb.debian.org = 200）。
  12-08/12-11 那套（`mihomo.service` 本地 7890 + `zz-proxy.sh` 自动注入）**不在机**。
- **验收判据（命令）**：
  ```sh
  ssh root@192.168.7.1 'nmcli -t -f NAME,DEVICE connection show --active | head -3'
  ssh root@192.168.7.1 'curl -sS -o /dev/null -w "%{http_code}\n" --proxy http://192.168.7.9:7890 https://deb.debian.org/'
  ssh root@192.168.7.1 'timeout 20 apt-get update -o Acquire::http::Timeout=10 2>&1 | tail -3'
  ```
- **依赖与前置**：主机 `192.168.7.9:7890`（现查 LISTEN）；主机侧 `10.0.0.0/8`-类代理是否仍开（Bettbox/mihomo 在主机）。
- **边界**：装 `mihomo` + service 属**设备写**（`apt`/`systemctl`），默认授权已开（`.pi/AGENT-OPS.md` §1「设备写授权默认开」）；
  **不要**改主机代理配置；**不要**把订阅/profile 内容写进报告（凭据面）。
- **角色卡 / 模型**：`physical-exec`；只读复核 `verify-worker`。
- **风险与停手**：`github.com` / `dl.google.com` 在平板上历史不可达（`reports/tablet-dev-workstation-20261212.md` §1）；
  若用户要求装需要这两个源的东西 ⇒ 停，报「需主机预置或改走 USTC 镜像」。
- **待裁**：D4。

### B3 工具链（按「最小 vs 对等」两档，别一次全装）

- **目标**：给出两档清单与各自的判据，让派工单能按用户裁决选档。
- **现成清单（【文档】直接抄，不重推）**：
  - **最小档（读码/改文/提 PR/传文件）**：`git` `curl` `vim` `tmux` `rsync` `jq` `gcc/clang/cmake/ninja` `ripgrep` `fd-find` `fzf` `bat` `tree` `mosh` `autossh` `socat` `python3-pip` `gdb` `aria2` `git-lfs` `netcat-openbsd` + `gh` + `glab` + `git-credential-glab`（平板变体）。
  - **对等档（能自己跑 pi agent，12-11 口径）**：`node v24.22`（`~/.local/share/pi-node` 或 `fnm` arm64）+ `pi 1.9.1` + `pi-hub` + `litellm`（`ustc-litellm.service`）+ `gnome-keyring` 7 条；12-12 再加 `flutter 3.50.2` `JDK 21` `Android cmdline-tools`（**aapt2 只有 x86_64 ⇒ arm64 上 AGP 8.x 可能直接失败，是已知未决风险**）。
- **验收判据（命令）**：
  ```sh
  ssh elden '. /etc/profile.d/elden-dev.sh 2>/dev/null; for c in git gh glab rg fdfind fzf bat mosh rg; do command -v $c >/dev/null || echo "MISS $c"; done'
  ssh elden 'pi --version; node -v; pi-hub --version'
  ssh elden 'gh auth status 2>&1 | head -2'
  ssh elden 'systemctl --user is-active ustc-litellm pi-hub 2>&1'
  ```
- **现状证据指针**：【直接】`command -v mihomo gh glab fnm node pi` → 全空；【文档】`DEVICE/dev-terminal.md` §1 表、
  `reports/tablet-dev-workstation-20261212.md` §2 表（版本都是命令回读值）、`reports/tablet-agent-parity-20261211.md` §2。
- **边界**：设备装包允许；**禁止**在平板上编内核（AGENTS.md 硬规则：过热 → 断电重启到 BL）；
  **不要**装 apt `nodejs`/`npm`（375 包 + 与 fnm PATH 打架，`DEVICE/dev-terminal.md` §1 备注）。
- **角色卡 / 模型**：`physical-exec`（装/验收）+ `verify-worker`（只读复核版本与判据）。
- **风险与停手**：版本要么从主机拷（同 arch 的 aarch64 件）、要么从 USTC/pypi/npm 镜像装；`flutter` 直接 rsync 会带 x86_64 `dart-sdk`（12-12 已踩）；
  USTC key 预算是**外部硬约束**（12-12 实测 6 把 key 全 422 `budget_exceeded`）⇒ 装完跑 agent 前先看 budget，别把失败归因到配置。
- **待裁**：D3。

### B4 工作项目（仓）同步方式与冲突处理

- **目标**：定稿「平板 ↔ 主机」的仓库同步协议（单一通道 + 冲突口径），并把判定写成命令。
- **已有两条历史路（【文档】）**：
  1. **git（12-11 起定为正路）**：平板 `~/.ssh/id_rsa` 与主机同一把、已登记 USTC GitLab ⇒ 平板可直接
     `git ls-remote git@git.ustc.edu.cn:xqh/<name>.git`；三仓已加 `ustc` remote 并 `reset --hard ustc/<branch>`
     （`reports/dual-push-audit-20261211.md` §4）。主机侧入口 = `~/bin/git-dual-push`（推 `origin` github + `git-ustc-sync`）/
     `~/bin/git-ustc-sync`（推 USTC 镜像 `xqh/<name>`）。
  2. **rsync 铺（12-12 用）**：`/root/work/{Median,PiliPlus,pi-hub-suite}`（`rsync -az`，主机侧 git clean）；**只作一次性预置**，
     不做日常同步（无冲突处理后手）。
- **冲突处理口径（已有判例，建议直接沿用）**：`reports/dual-push-audit-20261211.md` §3 —— USTC 与本地分叉时：
  打 tag 留档（`ustc-diverged-<date>`）→ `git merge ustc/main` → 解决冲突（取并集，例 `.gitignore`）→ **fast-forward 推**；
  **禁止** force push 到保护分支（实测被 `pre-receive hook declined`）。分叉的 jar/二进制不入 git。
- **验收判据（命令）**：
  ```sh
  # 平板
  ssh elden 'cd ~/repos/Median 2>/dev/null && git remote -v && git status --porcelain | wc -l'
  ssh elden 'git ls-remote git@git.ustc.edu.cn:xqh/Median.git HEAD'
  # 主机（双推后对账）
  git -C ~/Median log --oneline -1; git -C ~/Median ls-remote ustc HEAD   # 两值相等
  # 本仓（y700-elden）也适用：commit 后同轮推送（AGENTS.md 硬规则）
  ```
- **边界**：可写设备 `~/repos/*`（或 `~xuqianhui1001/repos`，**需 D5 定统一落点**）；**不得**把设备侧改动直接推上游（上游发信/开 MR 仍按 §7 逐批放行）；
  回退 = `git reset --hard ustc/<branch>`（12-11 已用过，属丢掉本地改动的操作 ⇒ 先 `git stash` 或打分支）。
- **角色卡 / 模型**：`impl-worker`（写同步脚本/文档段）+ `verify-worker`（对账 sha/HEAD）。
- **风险与停手**：设备 RTC 失效（`RTC time: 1970-01-25`，`tablet-agent-parity` §9）⇒ 任何夜间 timer 必须 `OnCalendar` + 非 `Persistent` + `After=network-online.target`；
  设备改完 push 失败时不要连试（可能是 7890 代理/出网断了）⇒ 停并落盘。
- **待裁**：D5（通道 + 落点 + 允许的仓库清单）。

### B5 配置与凭据面（同步什么、不同步什么、怎么合并）

- **目标**：把「主机→平板的配置对等面」写成清单 + 幂等入口，避免每次靠人肉重读报告。
- **已有清单（【文档】直接抄）**（`reports/tablet-agent-parity-20261211.md` §3）：
  - **同步面**：`AGENTS.md`、`SKILLS-INDEX.md`、`skills/`、`extensions/`、`agents/`、`memory/`、`npm/`、`pi-subagents/`、`projects-memory/`、`mcp.json`、`settings.json`、`models.json`、`models-store.json`、`auth.json`（600）。
  - **不同步面**：`sessions/`、`state/`、`reports/`、`_archive/`、`missions/`、`plans/`、`.git/`。
  - **必须改写（不是原样拷）**：`settings.json` 里绝对路径 `/home/xuqianhui/…` → `/home/xuqianhui1001/…` + `deviceId` 重新生成；
    `mcp.json` 的 `command` 指 `<home>/.local/share/pi-node/<ver>/bin/node`（绝对路径，不靠 PATH）；
    `.gitconfig` 删掉平板不存在的 helper（`-pifile`/`-keyring`/`-oauth-refresh`/`-glab`），只留 `!/usr/bin/gh auth git-credential` + 平板版 `git-credential-glab`。
  - **凭据口径（用户 2026-12-11 裁定，写死）**：web-search 走**系统 keyring**，属性 `service "pi web-search"` + `provider <id>` + `field apiKey|zone`；
    **不再有 `~/.pi/agent/web-search.env`**；加后端只走 `node ~/pi-plugins/web-search/bin/websearch.mjs key <provider> <value>`；
    平板 keyring 是**无口令明文**（安全性 = 600 文件），风险已写死。
  - **其它凭据**：`~/.config/pi-auto/tokens.env`（0600，主机有）→ 平板拷一份；`gh` 用 `gh auth token | ssh … 'gh auth login --with-token'`（**不要**直接拷 `hosts.yml`，实测 invalid）。
- **验收判据（命令）**：
  ```sh
  ssh elden 'ls ~/.pi/agent/{settings.json,models.json,auth.json,mcp.json} 2>&1'
  ssh elden 'pi -p "reply ok" 2>&1 | head -3'                      # 启动无 MCP 警告
  ssh elden 'secret-tool lookup service "pi web-search" provider exa field apiKey | wc -c'   # ≥1 = 有 key（不打印）
  ssh elden 'grep -c "/home/xuqianhui/" ~/.pi/agent/mcp.json ~/.pi/agent/settings.json'      # 0 命中
  ```
- **边界**：可写设备 `~xuqianhui1001/.pi/**`、`.config/pi-auto/tokens.env`、keyring；
  **禁止**把任何 token 写进仓库/报告/派工单（全局规则 2/27）；回退 = 删对应目录/条目（keyring 用 `secret-tool clear`）。
- **角色卡 / 模型**：`physical-exec`；复核 `verify-worker`。模型不写 `model:`。
- **风险与停手**：`mcp.json` 的绝对路径坑（12-11 实测 `spawn …node ENOENT`）是本块最容易复发的；若 `pi -p` 仍报 MCP 警告 ⇒ 停，先修路径；
  keyring 在 SSH 会话可用前提 = `DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus`（现查设备 user env 已带，见 §0 表）。
- **待裁**：D3（要不要做对等档）。

### B6 统一环境变量（`/etc/profile.d/elden-dev.sh` 真源缺失）

- **目标**：把 12-12 的 `/etc/profile.d/elden-dev.sh`（PATH / `ANDROID_HOME` / `USTC_KEY_1`）与 12-08 的 `zz-proxy.sh`、`zz-fnm.sh`
  **收成仓库里的可版本化文件**（现在只存在于报告正文 = 重建必丢）。
- **验收判据（命令）**：`ssh elden '. /etc/profile.d/elden-dev.sh; echo $PATH' | grep -c /opt/node`；
  `ssh elden 'ls /etc/profile.d/{elden-dev.sh,zz-proxy.sh,zz-fnm.sh} 2>/dev/null | wc -l'` = 3（按 D3 档位裁剪）；
  `ssh elden 'sh -n /etc/profile.d/elden-dev.sh'` rc=0（POSIX sh，设备侧只写 POSIX sh 硬规则）。
- **现状证据指针**：【直接】`ls /etc/profile.d/` 只有 `70-systemd-shell-extra.sh` 等 6 个 Debian 自带件；
  【文档】`reports/tablet-dev-workstation-20261212.md` §2 末行（提到该文件与内容）、`DEVICE/dev-terminal.md` §2（`zz-proxy.sh` 语义：**仅当 7890 真能连上才 export**）。
- **边界**：新增真源建议落 `packaging/elden-userland/extra/etc/profile.d/`（或由总管指定；**不写死** USTC key，key 只从 `/etc/pi-ustc.key` 读，0600）。
- **角色卡 / 模型**：`impl-worker`（落真源 + 部署段）+ `physical-exec`（上机）。
- **风险与停手**：`zz-proxy.sh` 的「连不上就不 export」是硬判据（12-08 踩过：无条件 export 会把整机网络搞死）——不满足就别加；
  凭据一律**不落仓库**（`USTC_KEY_1` 只能指向 0600 文件）。

### B7 备份 / 恢复口径（这块最容易出事，先定规矩）

- **目标**：明确「什么进备份、备份到哪、怎么验证」，避免又出现「重建后连建件都找不到」。
- **现状【直接】**：
  - 本次事故前唯一「设备侧完整副本」= `out/denial-rootfs/backup-20261219/denial-device-state-20261219.tar.zst`（59 566 902 B）
    但**跳过了 `/home`（11 G）与 `/root`（4 G）** ⇒ 平板 home 里的东西**没有任何备份**（`reports/phosh-mobian-return-prep-20261219.md` §0）。
  - 现有备份链：仓内 `backup/`（本次 `backup/device-root-pre-converge-20261219/pre-deploy-state.tar.zst` 1 250 694 B / 1631 条，
    只含新 sid 根的 `/etc` `/usr/local` `/home/xuqianhui1001`，**不含旧根**）；`scripts/pack-cloud-backup.sh`（云盘打包器，T1/T2 分层）
    + `~/bin/pan-sync` + `rclone`（云盘 `pan:backup/...`）。
- **建议口径（供裁决）**：
  - **建件进仓**（脚本/unit/env/清单 → `rootfs/` `packaging/` `scripts/`），**凭据不进仓**（keyring / `tokens.env` 只从主机重推）；
  - **设备 home 可再生**（`~/repos` 由 git 重拉、`~/.pi` 由主机 rsync 一致化）⇒ **不把 home 当备份对象**，改成「可重建脚本 + 判据」；
  - 真正不可再生的（tokens/凭据）**只存主机一份**，并在报告里写「怎么重推到设备」（不写值）。
- **验收判据（命令）**：`python3 -c` 或 `tar -t` 抽查 `backup/device-root-pre-converge-20261219/pre-deploy-state.tar.zst`；
  任一新建件（如 `elden-dev.sh`）在仓内 `git ls-files | grep -c` ≥1；`bash scripts/pack-cloud-backup.sh --list | head` 正常。
- **边界**：`/mnt/Samsung`、云盘写入属主机侧；**不得**在设备上跑 `fsck.f2fs -l` 之类原地改写（AGENTS.md 硬规则）；**不得**改 `backup/` 既有归档。
- **角色卡 / 模型**：`impl-worker`（口径落文档/脚本）；复核 `verify-worker`。
- **待裁**：D6（是否把「设备 home 可再生」写成正式口径）。

### B8 一键收敛入口（B 块的真正交付物）

- **目标**：一个幂等入口（建议 `scripts/deploy-tablet-devenv.sh [--check]`，**或**给 `deploy-desktop-shell.sh` 加独立段，
  由总管定），把 B1–B6 串起来，判据 = `--check` MISS=0。
- **验收判据（命令）**：
  ```sh
  bash scripts/deploy-tablet-devenv.sh --check            # 0 MISS（档位由 D3 决定）
  bash scripts/deploy-tablet-devenv.sh                    # 幂等装回
  bash scripts/deploy-desktop-shell.sh --check | tail -3  # 不回归（现查 MISS=3，均传感器，见 12-19 报告 §4）
  bash scripts/device-regression.sh --quick               # failed-units=0 / audio PASS
  ```
- **边界**：新脚本只能**调用既有入口**（`device-ctl put`、`apt-get`、`as-client-deploy.sh`、`deploy-wireplumber-alsa-wait.sh`），
  不复制它们的逻辑；**不写死**主机路径（用 `~`/环境变量）；**不碰** `TASKS/`/`DEVICE/`/`INDEX.md`。
- **角色卡 / 模型**：`impl-worker` 起草 + `physical-exec` 上机跑 + `verify-worker` 独立重跑 `--check`。
- **风险与停手**：设备现在 apt 依赖宿主代理（captive portal 环境）⇒ 任何 `apt-get` 步失败先看代理，不要当脚本 bug；
  任何要重启会话/服务的步要提示「可能掉 SSH」（`PITFALLS #922`：greetd 反复失败会坏 codec pm_runtime，只能整机重启）。

---

## 4. 建议的角色卡与模型口径（汇总）

> 口径真源：`.pi/ORCHESTRATION.md` §2/§4/§5/§9.5 + `~/.pi/agent/rules/subagents.md` + 技能 `subagent-dispatch`。
> 本项目例外（2026-12-12 用户窗内裁定）：`.pi/agents/*.md` 角色卡是**活跃派工面**（`researcher`/`reviewer`/`worker` 语义 + 本仓角色正文）。

| 用途 | 角色卡（`.pi/agents/` 现有） | 能否再派 | 模型口径 |
|---|---|---|---|
| 设备落位 / 装包 / 重启服务 / 只读复核设备 | `physical-exec` | 可（≤3 二级，设备动作串行） | **不写 `model:`**（继承全局 `subagents.defaultModel`），不写 `maxThinking`，`tools: inherit` |
| 写脚本 / 单元 / 建件 / 文档段（单路径互斥） | `impl-worker` | 叶（不可派） | 同上 |
| 独立只读复核（不同 session 重跑同 gate） | `verify-worker`（或 `reviewer`） | 叶 | 同上 |
| 只读调研（找 fork / 查现态） | `researcher` | 叶 | 同上 |
| 批次方案（若要求先出候选批次） | `task-planner` | 可 | 同上 |

硬口径（照抄，别忘）：
1. **设备动作永远串行**（`scripts/device-lock.sh` / `device-job.sh`），不得并行派上机。
2. **回执四段式**：结论 / 产物（真实存在，总管要 `ls` 验）/ 关键数字 / 复现命令。
3. **边做边落盘**（`.pi/ORCHESTRATION.md` §9.5）：每判定一个子项立刻追加进报告 + 落台账；长任务 `2>&1 | tee reports/artifacts/<topic>-<date>/<gate>.log`。
4. **worker 自报成功不可信**：产出方之外 `verify-worker` 独立重跑同一 gate，回「退出码 + 日志 20 行 + 产物哈希」。
5. 长跑设 `timeout -k <秒>`；停手条件写进派工单（哪些异常必须回总管）。
6. 子代理无 `auto_switch`（不加载 ambient 扩展）⇒ 只能做本轮，续轮由父会话保持。

---

## 5. 需要用户裁决的点

| ID | 裁决项 | 选项 | 影响面 | 建议 |
|---|---|---|---|---|
| **D1** | audio-share 客户端重建路线 | **A** 重 clone fork 的 `linux-client`（含 GUI/`.desktop`/图标/deb）；**B** 只出最小件（用仓内 `as-client.c` 交叉编 musl 静态 `as-client` + 手写 user unit + 手写 `audio-share-client-run` wrapper，不做 GUI/deb）；**C** 不做 | A 要凭据+网络，工作量大但一次到位；B 小而快（目标机器就是常驻服务 + 无 GUI 也能起），可先 B 后 A | **先 B**（满足「常驻服务」的目标；能力损失 = 桌面图标 GUI 与 deb 包管理），并把仓内建件补齐 |
| **D2** | 常驻单元形态与 Linger | **A** user unit（跟随 `greetd` 自动登录的 user manager）+ **不**开 linger（现状口径）；**B** user unit + `loginctl enable-linger xuqianhui1001`（未登录也常驻、桌面会话重启不带它）；**C** system unit `User=xuqianhui1001` | B 与 C 都需要重新验「音频栈不依赖图形会话」；A 依赖 greetd 自动登录（现查存在） | **A**（最少改动、与历史实测一致），把 B 记成「桌面会话不稳定时的后手」 |
| **D3** | 平板环境重建档位 | **A** 最小档（ssh + git + 代理 + gh/glab + 基础工具）；**B** 最小档 + pi agent（node/pi/tokens/`~/.pi` 对等面）；**C** 全对等档（12-11/12-12 全套：litellm + pi-hub + keyring + flutter/JDK/Android SDK） | B 要搬 `~/.pi/agent` 对等面（含绝对路径改写）与 keyring 无口令明文风险；C 已知 aapt2/arm64 风险 + USTC 预算硬约束 | **A → B 分两批**；C 单独立项（aapt2 风险未决） |
| **D4** | 平板出网路径定稿 | **A** 继续只用宿主代理 `192.168.7.9:7890`（apt `99host-proxy`，零设备侧配置）；**B** 装回 `mihomo.service` + `zz-proxy.sh`（平板自足）；**C** 换 WiFi / 解决 portal 认证 | A 依赖主机在线（主机断电时平板就装不了东西，但 pi 若走 USTC 直连仍可用）；B 与 A 互斥（7890 会撞） | **A 当默认**，把 B 只在「主机要断电」时启用（`DEVICE/dev-terminal.md` §2 两选一互斥口径） |
| **D5** | 仓同步协议与落点 | **A** 只用 git（USTC 镜像 + 主机 `git-dual-push`），平板落点统一 `~xuqianhui1001/repos/`；**B** 保留「主机 rsync 铺一次」作预置手段（大仓/大二进制），日常仍 git；**C** 换其它（自建 git server 等） | 决定是否要写 `rsync` 段；决定旧文档 `~/repos` vs `/root/work` 口径统一 | **B**：git 为唯一同步通道，rsync 仅预置（并写清「预置后立刻 `git status` 对账」）；落点统一 `~xuqianhui1001/repos/` |
| **D6** | 备份口径 | **A** 正式立「设备 home 可重建（不进备份），建件必须进仓」；**B** 仍要定期把设备 home 快照进 `backup/`（占空间） | A 需保证 B8 入口真能重建；B 违背「再生件不备份」的既有用户口径（12-19 17:4x） | **A**（与 12-19 用户口径一致），并在报告里逐项列出「重建命令」 |
| **D7** | 是否把 audio-share 与 devenv 接进收敛门 | **A** 两段都接进 `deploy-desktop-shell.sh`；**B** 各自独立脚本（`--check` 各自跑），由 `device-regression` 汇总 | 接进去 ⇒ 以后 `MISS=0` 即覆盖；独立 ⇒ 不碰 1557 行大脚本 | **A（audio-share 段）+ B（devenv 独立脚本）**，避免大脚本继续膨胀 |

---

## 6. 建议的派工/编排骨架（供总管改用）

> 文件域互斥、设备动作串行、每条 lane 有 `gate` 命令。`run-all` 之前先过 D1–D3（它们决定 lane 内容）。

| lane | 角色卡 | 文件边界（互斥） | gate 命令 | 依赖 | 设备？ |
|---|---|---|---|---|---|
| **A-1** 客户端建件回收（D1 裁决后） | `impl-worker` | `rootfs/debian/audio-share/**`、`scripts/as-client-deploy.sh` | 建件产出存在 + `dpkg-deb -I` 非空 + `git diff --stat` | D1 | 否 |
| **A-2** 单元与自愈件设计落盘 | `impl-worker` | `scripts/systemd/**`、`scripts/deploy-wireplumber-alsa-wait.sh`（是否改由总管定） | `bash -n` + `systemd-analyze verify`（主机有则跑） | A-1 | 否 |
| **A-3** 上机落位 + 端到端验收 | `physical-exec` | 设备侧文件；报告新增 `reports/audio-share-land-<date>.md` | `as-client-deploy.sh --check` 0 MISS；`systemctl --user is-active audio-share-client`；`wpctl status \| grep -c pw-cat` ≥1；`device-regression --quick` | A-1、A-2 | **是（持锁）** |
| **B-1** 环境真源入仓（env/代理/清单） | `impl-worker` | `packaging/elden-userland/extra/etc/profile.d/**`（或总管指定）、`scripts/deploy-tablet-devenv.sh`（新） | `sh -n` + `--check` 在空设备上 MISS 计数 >0（阴性对照） | D3、D4 | 否 |
| **B-2** SSH/凭据/代理落位 | `physical-exec` | 设备 `~/.ssh`、`/etc/apt/apt.conf.d/99host-proxy`、`/etc/profile.d/*` | §B1 / §B2 判据 | B-1 | **是（持锁）** |
| **B-3** 工作项目预置 + git 对账 | `physical-exec`（或 `impl-worker`+设备） | 设备 `~xuqianhui1001/repos/*` | `git -C … status --porcelain \| wc -l`=0；`git ls-remote git@git.ustc.edu.cn:xqh/…` 与本地 HEAD 相等 | B-2、D5 | **是（持锁）** |
| **复核** | `verify-worker`（或 `reviewer`） | 只读 | 独立重跑 A-3 与 B-1..B-3 的 gate，出 PASS/FAIL 矩阵 | 上述全绿后 | 只读设备 |

**已在本报告做过、不要再派的只读项**：现状盘点（§0/§A0/§B0）已直接取到证据；`as-client-deploy.sh --check` 已跑；
`wpctl status`、`ls /etc/profile.d`、`command -v` 那一组、`device-regression --quick`（21:5x 截断：PASS ssh/session/failed-units、
SKIP windows、FAIL screenshot）。

---

## 7. 风险与停手条件（汇总）

1. **屏/会话现态≠功能坏了**：21:5x `device-regression --quick` 的 `screenshot` FAIL（grab rc=1 bytes=0）与 `windows` SKIP
   可能是熄屏/DPMS（对照 `reports/device-capability-restore-20261219.md` 21:14 的 7P/1F/2S）。先唤醒再看，**不要**据此判音频或桌面红。
2. **`systemctl --user` 一律经 `runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001`**；root 裸跑打到 root 的 user manager（历史踩过）。
3. **`PITFALLS #922`**：`greetd` 反复失败重启 ⇒ 音频 codec pm_runtime 坏（`-110/-61`），只能整机重启。重启会话/服务的步要写明「失败即停、不要连试」。
4. **`PITFALLS #654`**：自编件替发行版同名包必须 `dpkg-divert` + `apt-mark hold`（本次 B 块大量 apt 装件，别覆盖 `git-credential-glab` 之类自建件）。
5. **设备出网 = 宿主代理**：`apt-get` 失败先看 `192.168.7.9:7890`/captive portal，不要当脚本 bug 重修。
6. **凭据红线**：私钥/token 不进仓库、不进报告、不进派工单；keyring 无口令明文（已写死的风险口径）。
7. **`sudo`/交互终端缺口 = 人工门**：本轮读 `ufw status` 时命中 `sudo: interactive authentication is required`（无 `sudo_exec`）⇒
   涉及主机侧 sudo 的判据一律写成「需用户主终端跑」并停，不得绕道。
8. **不许在平板上编内核**（过热 → 断电重启到 BL）；也**不要**在设备上跑 `fsck.f2fs -l` 之类原地改写工具。
9. **设备动作串行**：`scripts/device-lock.sh` / `device-job.sh`；同一工单 45 min 内 RUNNING 只能 `resume/steer`。
10. **子代理连续空转**（网关 429/502）先分因（同刻多工单 / `ustc-pool status`）；不重试同模型、不加轮次；同工单连续 2 次空转 ⇒ 换 `reviewer` 接手。

---

## 8. 本报告未做 / 待总管收口

- 未改任何 SSOT（`DEVICE/` `TASKS/` `INDEX.md` `PITFALLS/` 均未动）、未改 `scripts/`、未 commit、未外发。
- 未做**设备写**（无 `apt`、无 `put`、无 `systemctl restart`）—— 上机动作属 A-3/B-2/B-3 lane。
- 本报告暂无角度层指针 ⇒ `scripts/doctor/33-reports-orphan.sh` 会判孤儿；`reports/README.md`（§31 索引）也未重生。
  **收口请总管**：在 `TASKS/README.md`（或 `DEVICE/README.md` §1.1b 行）补一条指针 + 重生 `reports/README.md`；
- 未查：主机 `ufw status`（需 sudo，人工门）、设备 WiFi 认证长期方案、`VPN/cloud` 侧的 audio-share deb 是否在 `pan:backup/`（本机 `rclone` 在，但查询要走网络，本轮未做）。
