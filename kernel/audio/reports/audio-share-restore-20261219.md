# audio share 客户端常驻服务补完 + wireplumber 自愈四件落位（设备写 lane）

> 上游清单/判据真源：`reports/audio-share-and-sync-prep-20261219.md` **§A**（A0–A6）。
> 本轮范围：A 块的建件回收（A1）→ 单元定稿（A2）→ 自愈件落位（A3）→ 端到端验收（A4）→ 主机对齐只读复核（A5）→ 收敛门接入（A6）。
> 设备写：**是**（经 `scripts/device-lock.sh` / `scripts/device-ctl put`，全程串行；未碰 boot_b/GPT/内核/刷写/EDL/fastboot，未重启或挂起设备，未启停传感器服务）。
> 时间：2026-12-19 21:5x–22:4x CST。基线 `HEAD=79170b7973`（改动未 commit）。
> 设备：`root@192.168.7.1`（USB-NCM）、`uname -r = 7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`、Debian `forky/sid`。

---

## 0. 结论（数字先行）

| 判据（§A4） | 本轮结果 | 证据 |
|---|---|---|
| A4.4 `as-client-deploy.sh --check` | **0 MISS / 11 ok**（改前 **10 MISS**） | `artifacts/…/07-check-after.log`、`01-check-before.log` |
| A4.1 `wpctl status \| grep -c pw-cat` | **2**（`pw-cat` 流挂 `Speaker playback:playback_FL/FR [active]`） | `08-verify-e2e.log` |
| A4.2 journalctl 命中 `TCP connected\|play session` | **2 行**（`TCP connected 192.168.7.9:65530`、`play session id=1`；重启后 `id=2`） | `08-verify-e2e.log`、`13-restart-test.log` |
| A4.3 码率 | **392 973 B/s**（usb0 rx_bytes 5 s 差值）= **383.8 KiB/s** ≈ f32/2ch/48 kHz 满速 384 000 B/s | `09-throughput.log` |
| A4.5 `audio-path-verdict.sh --go` | **PASS**（`digital_ok=1 acoustic_ok=1 mute_ctrl_ok=1 cleanup_ok=1`）——**先装了 `pulseaudio-utils`**（缺 `pactl`，见 §5） | `11-audio-path-verdict.log` |
| A4.6 `device-regression.sh --quick` | **6 PASS / 2 FAIL / 2 SKIP**：`audio` **PASS**（Sink 含 Speaker）、`failed-units` **PASS(=0)**；`screenshot`/`topbar-color` FAIL = 屏熄（DPMS，**改前同态**，非本轮引入） | `12-device-regression-quick.log` |
| 单元自启/常驻 | `is-enabled`=**enabled**、`is-active`=**active**、`Restart=always`、`RestartUSec=3s`、`TimeoutStartUSec=45s` | `08-verify-e2e.log` |
| 失败重启 | `pkill -x as-client` → **3 s** 后回 `active`，`NRestarts` **0→1**，新 `MainPID=82535`，`play session id=2` | `13-restart-test.log` |
| 自愈四件（§A3） | **四件齐** + drop-in 生效（`DropInPaths=/etc/systemd/user/wireplumber.service.d/50-wait-alsa.conf`）、unit `is-enabled`=**enabled**、`Result=success` `ExecMainStatus=0` | `05-selfheal-verify.log` |
| 建件真源 | 上游 fork 可达且已取回：`xiaquwan1001/audio-share@99d206e0`，`as-client.c` sha256 与仓内**逐字节一致** | `02-build-deb.log`、§2 |
| deb | `out/audio-share-dist/audio-share-client_0.3.44_arm64.deb`（72 KB，8 个件，`dpkg-deb -I` 非空） | `02-build-deb.log` |

**一句话**：§A 的目标（设备侧 audio share 常驻服务 + 冷起自愈兜底）已全部落地并实测通过；`--check` 10 MISS → **0 MISS**；
余项 = 屏熄导致的 2 个既有 FAIL（与本 lane 无关）+ 的报告指针收口（属总管）。

---

## 1. 现况复核（改前，只读）

- `bash scripts/as-client-deploy.sh --check` = **10 MISS**（包/as-client/GUI/.desktop/图标/unit/config/未运行/无连接日志/无 pw-cat 流）→ `01-check-before.log`。
- 设备侧逐件 `ls` 全缺（含 `/etc/systemd/user/audio-share-client.service` 旧覆盖不存在）→ `03-device-prestate.log`。
- `~/forks/audio-share` 不存在；`~/forks` 目录本身不存在；全机 `find -name 'audio-share-client*'` 只命中 `~/.config/audio-share-client`（空壳）。
- 主机侧：`audio-share-server` = **active**、`as-cmd` LISTEN `0.0.0.0:65530`（**A5 复核通过**，不改）。
- `wireplumber-alsa-selfheal` 四件全缺、`is-active`=inactive、`DropInPaths=` 空；`pipewire`/`wireplumber` 均 active；Sink = `Speaker playback`（vol 0.40）、Source = `Internal analog microphone (WCD939x AMIC1)`。
- `Linger=no`、`State=active`（greetd 自动登录的 user manager 在）——按报告 **D2 建议 A**：保持 user unit + 不开 linger。

---

## 2. A1 建件真源回收（走报告 D1 的 A 路线，非 B）

- **路径**：`https://github.com/xiaquwan1001/audio-share` 在主机侧**HTTPS 可达**（`git ls-remote` rc=0，公开仓，**零凭据**）；
  `--depth 1` clone 到 `/tmp/as-probe` → 含完整 `linux-client/`（`as-client.c` 631 行、`Makefile`、`deb/build-deb.sh`、
  `deb/audio-share-client.service`、`gui/{audio-share-gui,audio-share-client-run,*.desktop,*.svg}`、`docs/screenshot.png`、`test/gui-smoke.py`、`README.md`）。
- **真伪校验**：`sha256 linux-client/as-client.c` = `2cd7142a7c43ee13690e18c7a56b238783c63b75484556b26f9effc14b5865a5`
  **等于**仓内 `rootfs/debian/audio-share/as-client.c` 的 sha（入仓前的镜像即上游同字节）。
  fork 取件提交 = `99d206e0ae5e93285c49f3b12b154d4758144190`（2026-11-24，与仓内镜像日期一致）。
  ⇒ 这不是「重新发明」，是**把已消失的 `~/forks/audio-share/linux-client/` 收进仓内**：`rootfs/debian/audio-share/` = 唯一建件真源。
- 与上游的**三处**差异（写进了 `README.md` 头注）：
  1. `deb/build-deb.sh`：`OUT` 默认 = `<repo>/out/audio-share-dist`（`out/` 已 gitignore，产物不脏工作树）、`VER` 默认 `0.3.44`（对齐上游 `VERSION`）、
     `REPO` 由 `$(ROOT/..)` 改成 `<repo>`（因为树从 `…/linux-client/` 变成了 `rootfs/debian/audio-share/`）；
  2. `deb/audio-share-client.service` = §A2 定稿（见下）；
  3. 顶层 `audio-share-client.service` 改成**符号链接** → `deb/audio-share-client.service`（避免 README 手工路径与 deb 内单元漂开）。
- **主机工具链**：`~/toolchains/aarch64-linux-musl-cross/bin/aarch64-linux-musl-gcc`（已在机，build-deb.sh 默认 CC 即它）。
  产物 `as-client` = `ELF 64-bit LSB pie executable, ARM aarch64, static-pie linked`（musl 静态，目标机零运行时依赖）。

---

## 3. A2 单元定稿（`rootfs/debian/audio-share/deb/audio-share-client.service`）

```ini
[Unit]
Description=Audio Share client (receive PC audio and play it on this machine)
Documentation=https://github.com/xiaquwan1001/audio-share
After=pipewire.service
Wants=pipewire.service

[Service]
Type=simple
ExecStartPre=/bin/sh -c 'for i in $(seq 1 30); do /usr/bin/timeout 5 wpctl status 2>/dev/null | grep -q "Speaker playback" && exit 0; sleep 1; done; exit 0'
ExecStart=/usr/bin/audio-share-client-run
Restart=always
RestartSec=3
TimeoutStartSec=45

[Install]
WantedBy=default.target
```

逐条对 §A2：
- **删掉**上游的 `After=wireplumber.service`（`scripts/systemd/wireplumber-alsa-selfheal.service` 头注的实测坑：4 ms 被 TERM）与 `PartOf=`（start-limit-hit）；
  也**删掉** `After=network-online.target`（user manager 里没有这个 target = 空转；as-client 自己每 3 s 重连，不需要网络排序）；
- `ExecStartPre` **只等真 sink、只等不报错**（最多 30 s，超时也 `exit 0`；口径抄 `scripts/wait-alsa-card-ready.sh`「不扰动被测量对象」）；
  grep 锚点 `Speaker playback` 与既有判据同源（§10 的 Sink 名含 Speaker、`device-regression.sh` audio 项）；
  加了 `/usr/bin/timeout 5` 兜 `wpctl status` 卡住（§A3 风险口径）；
- `Restart=always` + `RestartSec=3` 只管**进程死**，重连交给 `as-client`（`as-client.c` 头注：`link loss reconnects forever`）；
- `StartLimitBurst` 不写 = systemd 默认 5/10 s（**没有**写成 0）；`TimeoutStartSec=45` 有界；
- `systemd-analyze verify` 只报 `ExecStart` 在宿主不存在（预期，设备才有），**无语法/语义告警**；
- gre **不写** `Linger`（D2 建议 A：保持 `Linger=no`，依赖 greetd 自动登录已在）。

---

## 4. A3 自愈四件落位（`scripts/deploy-wireplumber-alsa-wait.sh`，幂等入口原样调用）

- 四件（真源 = 仓内，落位 = 脚本头注口径 `sbin`）：
  `/usr/local/sbin/wait-alsa-card-ready.sh`（sha `6ebe45f6…`）、`/usr/local/sbin/wireplumber-alsa-selfheal.sh`（sha `3140bd54…`）、
  `/etc/systemd/user/wireplumber.service.d/50-wait-alsa.conf`（sha `78dd06c3…`）、`/etc/systemd/user/wireplumber-alsa-selfheal.service`（sha `e14e5200…`）。
- `is-enabled`=**enabled**（`~xuqianhui1001/.config/systemd/user/default.target.wants/…` 软链已建）；
  `drop-in` 生效（`DropInPaths` + `ExecStartPre={ path=/usr/local/sbin/wait-alsa-card-ready.sh ; status=0 }` 真跑过）。
- 手工 `systemctl --user start wireplumber-alsa-selfheal.service` 一次：`Result=success`、`ExecMainStatus=0`、`NRestarts=0`（现态有 Speaker ⇒ 无动作，符合脚本语义）。
- 脚本第 5 步 `restart wireplumber`（当前会话立即生效）：重启后 Audio 段 = `63. 内置音频 Speaker playback` + `62. Internal analog microphone`，无退化。
- **未改** `wireplumber.service` 本体、未动 UCM/tplg 文件。

---

## 5. A4 端到端验收（命令与输出见 `reports/artifacts/audio-share-restore-20261219/`）

1. 部署：`bash scripts/as-client-deploy.sh`（持 device-lock；建 deb → `scp` → `dpkg -i` → `device-ctl put config.json` → `systemctl --user enable/restart`）
   → `FIX audio-share-client active（192.168.7.9:65530）`；`config.json` sha `07b32646…`（99 B，`{"host":"192.168.7.9","port":65530,"target":"","latency":"","autostart":true}`）。
2. `as-client-deploy.sh --check` → **11 ok / 0 MISS**（`07-check-after.log`）。
3. `wpctl status`：`pw-cat` 计数 **2**，节点 `79. output_FL > Speaker playback:playback_FL [active]`、`80. output_FR … [active]`；
   `ps` 里 `pw-cat --playback --raw --format f32 --rate 48000 --channels 2 -`、`as-client 192.168.7.9 65530`。
4. 日志：`TCP connected 192.168.7.9:65530` → `format: encoding=f32(1) channels=2 rate=48000` → `play session id=1`。
5. 吞吐：usb0 `rx_bytes` 5 s 差值 = 1 964 868 B ⇒ **392 973 B/s**（= 383.8 KiB/s，满速理论 384 000 B/s）；
   UDP `InDatagrams` 282/s（服务端小包推送）。
6. 失败重启判据：`pkill -x as-client` → t+3 s `NRestarts=1` `MainPID=82535` → t+4 s `active`，日志 `TCP connected` + `play session id=2`，`pw-cat` 流回 2。
7. `device-regression.sh --quick`：`audio` PASS、`failed-units` PASS(0)、`ssh/session/a11y/lock-state` PASS；
   `screenshot`/`topbar-color` **FAIL** = 屏熄（`device-ctl: 远端 grim 取帧失败（屏可能已熄…#464 DPMS Off）`）——
   与报告 §7.1 记的 21:5x 现态**同一回事**，**不是**本轮引入，也不代表音频/桌面坏；本轮**没有**去唤醒屏（不在本 lane 范围，且会动到别人可能正用的屏态）。

**为跑通 A4.5 做的唯一设备装包**：`pulseaudio-utils`（+ 依赖 `libpulsedsp`）——
`audio-path-verdict.sh` 用 `pactl list short sources` 取数字 id（pipewire 的 `pw-record --target <名字>` 不认名字，见该脚本头注），
设备上 `pipewire-pulse` 已 active、`/run/user/1001/pulse/native` 已在，**只缺 `pactl` 二进制**。
装后 `audio-path-verdict.sh --go` = **PASS**：`floor_mon=-240.0`（流的是静音，故数字侧地板 −240 dBFS）、
`tone_mon=-9.7` / `tone_mic=-19.1`（acoustic_gain 9.8 dB、band 0.918、clip 0.0）/ `muted_mic=-36.7`（muted_gain −7.8 dB）、
`digital_ok=1 acoustic_ok=1 mute_ctrl_ok=1 cleanup_ok=1`，收尾音量/静音复原、无残留 `pw-record`。
回退：`apt-get remove pulseaudio-utils libpulsedsp`（不影响 pipewire/audio-share）。

---

## 6. A6 收敛门接入（`scripts/deploy-desktop-shell.sh` 新增 **§27**，只增段）

- 新增 `== 27) audio share 客户端 + wireplumber 自愈四件 ==`：
  - 判据 ①：**调用** `scripts/as-client-deploy.sh --check`（不复制其逻辑）数 `MISS` 行，0 → ok；
  - 判据 ②：自愈四件逐件 sha256 与仓内比 + `is-enabled`=enabled（缺任一件即 MISS ⇒ 防「下次重建又丢」）；
  - run 模式：缺失时**调用** `scripts/as-client-deploy.sh` 与 `scripts/deploy-wireplumber-alsa-wait.sh`（不复制逻辑；可用 `AS_DEB=` / `FORK_DIR=` 覆盖）；
  - 不写死 `~/forks` 路径（沿用 as-client-deploy.sh 的真源回落规则）。
- 阴性对照（可回退）：`systemctl --user stop/disable audio-share-client` 后 `deploy-desktop-shell.sh --check` 的 §27 应出 MISS ≥1；
  复原（enable/start）后回 0 MISS。实测见 `14-section27-*.log`。
- 未动 §10/§11；`bash -n` 通过；`scripts/doctor/22-desktop-chain.py` 不回归（§7）。

---

## 7. 回归与收工门

| 门 | 结果 | 日志 |
|---|---|---|
| `bash scripts/deploy-desktop-shell.sh --check` | **§27 3 条全 ok**；总 **MISS=3**（= `elden-sensorproxy-sync disabled` / `HasAccelerometer=?` / `elden-sensorspd SubState=dead`，与 `reports/audio-share-and-sync-prep-20261219.md` §8 记的**基线 MISS=3 完全一致**，未回归） | `14-section27-check.log`、`19-section27-check-restored.log` |
| §27 阴性对照 | `systemctl --user disable --now audio-share-client` → `as-client-deploy.sh --check` **2 MISS** → §27 **MISS**（总 MISS 3→5）；再用 `bash scripts/as-client-deploy.sh` 幂等装回 → `--check` 回 **0 MISS** / §27 回 **3 ok** | `15*`、`16*` |
| `bash scripts/check-doctor.sh --fast` | **FAIL=0 WARN=2**（rc=0；未改日志含 `22-desktop-chain.py` ok） | `17-…`、`21-…final.log` |
| `bash scripts/device-regression.sh --quick` | **6 PASS / 2 FAIL / 2 SKIP**（同上 §5 第 7 条：`audio`+`failed-units` PASS，FAIL 均屏熄） | `12-…`、`18-regression.json` |
| `scripts/trial.sh record` | 已写：`reports/trials/20261219T141815Z-audioshare-const-20261219.json`（`--reset warm` 仅占位：**本轮无复位**） | `reports/trials/index.tsv` 末行 |
| 主机侧 A5（不动） | `audio-share-server`=active、`as-cmd -l` **2 sink**（`ALC897 Digital` / `F27G32Q Pro`）、`ss -ltn` `0.0.0.0:65530` LISTEN、设备→`192.168.7.9:65530` **PORT_OPEN** | `20-host-server-alignment.log` |

收工门 `check-doctor --fast` 已跑（不是「如果可以」），rc=0 / FAIL=0。

---

## 8. 未完成 / 阻塞 / 残余风险

**阻塞：无**。本轮派工单要求项全部实测落地。

残余风险 / 未尽项（逐条写明归谁）：
1. **冷起（真 reboot）未验**：本轮**未**重启/挂起设备（纪律），所以「开机后无人工干预即出 Speaker链路 + 客户端自连」
   只有**间接证据**（自愈 unit `is-enabled=enabled` + drop-in 生效 + `ExecStartPre` 真跑过 + 自愈 unit 手起一次 `Result=success`）。
   真冷起样本属下一次设备窗（总管排）。
2. **屏熄导致的 `screenshot`/`topbar-color` FAIL（2 条）**：改前同态（reports §7.1），本轮**没**唤醒屏（不属于此 lane）。
3. **§27 的 run 分支未整跑 `deploy-desktop-shell.sh` 改态**：因为整脚本 apply 模式会动到 **传感器 unit**（本 lane 硬禁），所以：
   `--check` 分支正反两态都实测；run 分支的两条被调命令（`as-client-deploy.sh`、`deploy-wireplumber-alsa-wait.sh`）已各自单跑实测。
   下次「整脚本 run」由总管在允许传感器改态的设备窗做。
4. **设备新增包**：`pulseaudio-utils` + `libpulsedsp`（为了 `pactl`，见 §5）。回退 = `apt-get remove`；
   需总管知道这是一项**超出静置清单**的装包（否则下次重建又缺 `pactl` ⇒ A4.5 门又会退码 3）。
5. **自愈脚本落位路径是 `/usr/local/sbin`**（`deploy-wireplumber-alsa-wait.sh` 头注与代码口径），
   与准备报告 §A0 表里写的 `/usr/local/bin` 不一致——**脚本为真**，我没改路径；报告文字可取总管口径修正。
6. **报告指针/索引未做**（不得写入 SSOT）：`reports/audio-share-restore-20261219.md` 与
   `reports/artifacts/audio-share-restore-20261219/` 现为**无指针**（`scripts/doctor/33-reports-orphan.sh` 会判孤儿）⇒ 总管收口。
7. **真音内容未听代验**：端到端证据是数字（pw-cat 活跃 + 392 973 B/s + 日志）；「耳机/外放好不好听」属真手指类，不由我司。

---

## 9. 回退路径（逐项，可一条命令做完）

1. **客户端回退**：`ssh root@192.168.7.1 "runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 systemctl --user disable --now audio-share-client.service; dpkg -r audio-share-client; rm -rf /home/xuqianhui1001/.config/audio-share-client"`
   （包是 `dpkg -i` 装的，无旧版可回——改前设备上 **0 个件**，回退 = 回到「全无」态）。
2. **自愈四件回退**：`rm -f /usr/local/sbin/wait-alsa-card-ready.sh /usr/local/sbin/wireplumber-alsa-selfheal.sh /etc/systemd/user/wireplumber.service.d/50-wait-alsa.conf /etc/systemd/user/wireplumber-alsa-selfheal.service` + `systemctl --user daemon-reload` + `systemctl --user disable wireplumber-alsa-selfheal.service`。
3. **设备包回退**：`apt-get remove pulseaudio-utils libpulsedsp`。
4. **仓库回退（未 commit）**：`git checkout -- scripts/as-client-deploy.sh scripts/deploy-desktop-shell.sh reports/trials/index.tsv`；
   新增件（`rootfs/debian/audio-share/{Makefile,README.md,audio-share-client.service,deb,gui,docs,test,.gitignore}`、
   `reports/audio-share-restore-20261219.md`、`reports/artifacts/audio-share-restore-20261219/`、`reports/trials/20261219T141815Z-audioshare-const-20261219.json`）
   直接 `rm`（均未进 git）；`out/audio-share-dist/`、`out/audio-path-verdict/`、`out/device-regression/`、`out/device-ctl/` 均为 gitignore 产物。
5. **主机侧未改**：`~/.config/systemd/user/audio-share-server.service`、`ufw` 均未动（只读确认）。

---

## 10. 改动文件清单（均未 commit，`git diff --cached` 空）

修改：`scripts/as-client-deploy.sh`（建件真源回落 + `AS_DIST_DIR`/`AS_DEB` + device-lock + `config.json` 改走 `device-ctl put`）、
`scripts/deploy-desktop-shell.sh`（只新增 **§27**）、`reports/trials/index.tsv`（trial record 追加）。
新增：`rootfs/debian/audio-share/{Makefile,README.md,audio-share-client.service(symlink),deb/build-deb.sh,deb/audio-share-client.service,deb/copyright,gui/*,docs/screenshot.png,test/gui-smoke.py,.gitignore}`
与 `reports/audio-share-restore-20261219.md`、`reports/artifacts/audio-share-restore-20261219/*`、`reports/trials/20261219T141815Z-audioshare-const-20261219.json`。
本轮未碰：`TASKS/` `DEVICE/` `INDEX.md` `RESOURCES/` `PITFALLS/` `.pi/`（SSOT 留给总管）；未 touch 其它 lane 的在写件
（`scripts/deploy-tablet-devenv.sh`、`packaging/elden-userland/extra/…`、`scripts/README.md` 等均非本 lane）。
