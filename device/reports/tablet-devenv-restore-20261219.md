# 平板开发环境（12-08/12-11 那一套）重建 —— B 块落地报告（2026-12-19）

> 上游准备清单 = `reports/audio-share-and-sync-prep-20261219.md` **§3 B 块**（§B0–§B8）。
> lane：**设备写 lane**，持 `device/scripts/device-lock.sh`（经 `device/scripts/device-ctl`）；**不碰** audio-share（另一 lane）、
> **不碰** boot_b/GPT/内核/刷写/EDL/fastboot、**不启停**传感器（elden-sensorspd/hexagonrpcd*）、**不重启/不挂起**设备。
> 档位口径：**D3 = A（最小档）**（报告建议「A → B 分两批」）；B（pi agent 对等）/C（全对等）本轮只登记缺口，不落件。
> 出网口径：**D4 = A**（设备只用宿主代理 `192.168.7.9:7890`；**不装** mihomo ⇒ `zz-proxy.sh` 因 7890 未监听而自 no-op）。

## 0. 一页结论

| 项 | 结果 |
|---|---|
| `bash device/scripts/deploy-tablet-devenv.sh --check`（**阴性对照**，动手前） | 判据 32 项：**PASS 9 / MISS 23** |
| 同上（tier A 落位后、凭据面之前） | PASS 26 / MISS 6（6 项全是 `cred-*`） |
| 同上（`--apply-creds` 之后 = 收工态） | **PASS 32 / MISS 0**（rc=0） |
| 幂等复跑（再跑一遍 `--apply-creds`） | MISS 0；设备侧 `.bak-*` 计数 1 → 1（**不产生新备份**，内容不同才备份） |
| 已恢复（可安全复用主机既有配置 / apt 可装） | SSH 出站身份（`id_rsa(.pub)`+`config`+`known_hosts`，两账户）、`/etc/profile.d/{elden-dev,zz-proxy,zz-fnm}.sh`、最小档工具链（apt 82 包）、`/usr/local/bin/git-credential-glab`（平板变体）、`.gitconfig`（平板变体）、`~/repos` |
| 已恢复（凭据面，**照报告 §B5/§2b 复用主机既有件**） | `~/.config/pi-auto/tokens.env`(0600，两账户) · `~/.config/glab-cli/{config.yml,aliases.yml}` · `gh auth login --with-token`（两账户） |
| **未恢复 / 阻塞** | ① keyring 7 条 web-search 凭据（**无口令明文密钥环** + 凭据搬运，需用户放行）；② pi agent 对等面（`node`/`pi`/`~/.pi/agent/**`/`pi-hub`/`litellm`，= D3 **B/C 档**）；③ 工作项目仓 clone（`~/repos/*`，= **D5 待裁** + B-3 lane）；④ `loginctl enable-linger`（D2 建议 A = 不开）；⑤ `mihomo`/`Bettbox`（D4 已选 A，不装） |
| 需用户操作 | 见 §6 |
| 回退 | 见 §5（全部一条命令级；有 2026-12-19 21:43 的设备原态归档） |

## 1. §B0 现状盘点（动手前实测，2026-12-19 21:3x）

日志：`reports/artifacts/tablet-devenv-restore-20261219/probe{1,2,3,4}.log`（另两条只读探针为内联调用、未单独落盘）（`device/scripts/device-ctl ssh`，持锁一条远端命令）。

- 设备：`Linux elden 7.4.0-rc6-debug-vk189-…`，`Debian GNU/Linux forky/sid`，根 `/dev/sda17` 189G 用 3.9G，`dpkg -l` = **1010** 包；RTC 仍坏（`rtc_date 1970-01-04`）。
- 账户：`xuqianhui1001`(1001, sudo) + `root`；两处 `.ssh/` **只有** `authorized_keys`（各 725 B / 600）。
- 缺件（与 §B0 表逐条一致，无一臆测）：`id_rsa/config/known_hosts`（两账户）、`~/.config/pi-auto/tokens.env`、`~/.config/{glab-cli,gh}`、`mihomo`/`/etc/mihomo`/`/usr/share/Bettbox`/`mihomo.service`、`/etc/profile.d/{elden-dev,zz-proxy,zz-fnm}.sh`（只有 Debian 自带 6 个）、`/root/.pi`、`~xuqianhui1001/.pi`、`/root/work`、`~/repos`、`~/elden-night`、keyring 目录（两账户均空）、`Linger=no`（两账户）。
- 工具：**`git` 也丢了**（`command -v git` = MISS）；有 `curl vim tmux rsync jq tree socat pw-cat wpctl`；无 `gcc/clang/cmake/ninja/rg/fdfind/fzf/bat/mosh/autossh/pip3/gdb/aria2c/git-lfs/nc/gh/glab/fnm/node/npm/pi/secret-tool`。
- apt 现态：`/etc/apt/sources.list` = `deb http://mirrors.ustc.edu.cn/debian sid main`；`/etc/apt/apt.conf.d/99host-proxy` 在（`http://192.168.7.9:7890`）；apt lists 已在盘（Packages 65 MB）⇒ **20 个候选包全部有 candidate**（git 1:2.55.0-1、gh 2.46.0-4、glab 1.53.0-2、ripgrep 16.0.0-1、mosh 1.4.0-1 …）。
- 出网（`probe2.log`）：`nmcli` 活动连接 = `ustc-guest:wlan0`（captive portal，**直连 HTTPS 全挂**：`curl --max-time 5 https://deb.debian.org/` → `000`）；**经宿主代理 `http://192.168.7.9:7890` 全部通**：`deb.debian.org` 200 · `github.com` 200 · `api.github.com` 200 · `git.ustc.edu.cn` 302 · `api.llm.ustc.edu.cn/v1/models` 401（活）。**直连 TCP 22 不通**（`nc -z git.ustc.edu.cn 22` FAIL），**经代理 CONNECT 通**（`git.ustc.edu.cn:22` / `ssh.github.com:443` 两条 banner 均出）⇒ 设备侧外部 SSH 必须挂 `ProxyCommand nc -X connect -x 192.168.7.9:7890`。
- 主机侧：`192.168.7.9:7890`（socat pid 2339）LISTEN；宿主 `~/.ssh/id_rsa`(3243 B) / `id_rsa.pub`(725 B, `SHA256:8l6+vt+co8M4341zCOScq+vax04ZFwVhtXYzDBwxA7U`) / `config`(2912 B) / `known_hosts`(10346 B) 在；`~/.config/pi-auto/tokens.env` 在（键名 7 个：`GH_TOKEN`/`GITLAB_TOKEN`/`GITLAB_TOKEN_COM`/`GITLAB_TOKEN_GNOME`/`GITLAB_TOKEN_SALSA`/`GITLAB_TOKEN_FREEDESKTOP`/`USTC_MAIL_PW`，**本报告不记任何值**）；`~/.config/glab-cli/config.yml`、`~/.config/gh/hosts.yml` 在。

> 结论：§B0 表**全部复现**，无一条与现查冲突。

## 2. 交付物（真源入仓 + 幂等入口）

**为什么必须有这些件**：§B0 已定性 —— `elden-dev.sh`/`zz-proxy.sh`/`zz-fnm.sh`/`git-credential-glab`/`mcp.json` 对等面/
`tokens.env` 同步步骤/mihomo 配置步骤**只写在报告文字里**，没有任何脚本 ⇒ 设备重建即整层丢失（12-19 已复发一次）。

| 产物 | 角色 |
|---|---|
| `device/scripts/deploy-tablet-devenv.sh`（新，755，20 720 B） | **唯一幂等入口**：`--check`（0 MISS 门）/ 无参（tier A 落位）/ `--apply-creds`（+凭据面）/ `--tier B`（未实现，只提示 D3 待裁）。只调既有入口（`device-ctl put/ssh/get`、`device-lock.sh`、`apt-get`），**不复制**它们逻辑，**不重启**任何服务 |
| `scripts/tablet-devenv/manifest.tsv`（新） | **判据清单（唯一）**：37 行 = tier A 26 + cred 6 + tier B/C `note` 5；列 `id / tier / kind(file·tool·unit·note) / spec / desc` |
| `scripts/tablet-devenv/device-ssh-config.in`（新） | 设备 `~/.ssh/config` 模板：反向别名 `pc`/`pc-campus` + 5 站出站（`@ELDEN_PROXY@` 部署期替换，默认 `192.168.7.9:7890`） |
| `scripts/tablet-devenv/device-gitconfig`（新） | 设备 `~/.gitconfig`：5 站 → `/usr/local/bin/git-credential-glab`；GitHub → `!/usr/bin/gh auth git-credential`；**不含**主机专属 helper（`-pifile`/`-keyring`/`-oauth-refresh`/`-oauth-guarded`） |
| `packaging/elden-userland/extra/etc/profile.d/elden-dev.sh`（新） | PATH（`$HOME/.local/bin` + 存在才加的 pi-node/`/opt/node`）+ `ANDROID_HOME`（存在才设）+ `USTC_KEY_1`（**只从 0600 `/etc/pi-ustc.key` 读，key 不落仓**） |
| `packaging/elden-userland/extra/etc/profile.d/zz-proxy.sh`（新） | **仅当 `127.0.0.1:7890` 真能连上才 export**（`nc -z`/`ss` 探针；12-08 踩过「无条件 export 把整机网络搞死」）；no_proxy 白名单 = 宿主 `/etc/environment` 同口径 |
| `packaging/elden-userland/extra/etc/profile.d/zz-fnm.sh`（新） | `FNM_DIR=/usr/local/share/fnm` + `fnm env --use-on-cd --shell sh`；**fnm 未装时 no-op** |
| `packaging/elden-userland/extra/usr/local/bin/git-credential-glab`（新，755） | **平板变体**（12-08 只在设备上有件、无仓库源，本轮补回）：host → `tokens.env` 键 映射（`git.ustc.edu.cn→GITLAB_TOKEN`、`gitlab.com→…_COM`、`gitlab.gnome.org→…_GNOME`、`salsa.debian.org→…_SALSA`、`gitlab.freedesktop.org→…_FREEDESKTOP`）；不碰 keyring；退回 `glab auth git-credential` 套 8 s 硬超时 |
| `backup/device-devenv-pre-20261219/pre-devenv-state.tar.gz`（3936 B，19 条） | 落位**前**设备原态（两账户 `.ssh`、`/etc/profile.d`、`/etc/apt/apt.conf.d`、`/etc/sudoers.d`） |
| `reports/trials/20261219T143225Z-devenv-restore-tierA-20261219.json` | trial record（`--reset warm --probe none`，verdict PASS，无 reboot/无镜像部署） |
| `reports/artifacts/tablet-devenv-restore-20261219/` | 原始日志：`probe*.log`、`check-before`、`apply-tierA`、`apply-creds`、`apply-creds-idempotent`、`b1-b6-gates.log`、`desktop-shell-check.log`、`device-regression-quick.log`、`check-doctor.log` |

**口径遵守（自检）**：真源中**无任何 token/私钥/口令**（`grep` 过）；脚本日志里 `tokens.env` 只打印 sha256+字节（宿主→设备同一件，889… 略）；
`--check` 只报 PASS/MISS 与计数（`token_lines=3` 这类计数，不打印值）。

## 3. 落位与验收（设备侧实测读数）

### 3.1 落位动作（全部经 `device-ctl put`：scp→`.dctl-new`→两侧 sha256→原子 mv；`PITFALLS #800`）

1. **备份**：设备侧 `tar czf /root/devenv-pre-20261219.tar.gz` + `dpkg -l > /root/devenv-pre-dpkg.txt`，`device-ctl get` 取回 `backup/device-devenv-pre-20261219/`（sha256 两侧一致，19 条）。
2. **B1 SSH 身份**（两账户）：`id_rsa`(600, sha 与宿主**一致**)、`id_rsa.pub`(644, 指纹 `SHA256:8l6+vt+co8M4341zCOScq+vax04ZFwVhtXYzDBwxA7U` **match**)、`known_hosts`(600)、`config`(600, 代理 `192.168.7.9:7890`)。`authorized_keys` **未动**（各 725 B / 600）。
3. **B6 env + helper**：`/etc/profile.d/{elden-dev,zz-proxy,zz-fnm}.sh`(644 root:root) + `/usr/local/bin/git-credential-glab`(755) —— 4 件 `sh -n` rc=0。
4. **B5 配置**：`/root/.gitconfig` 与 `~xuqianhui1001/.gitconfig`（1767 B，同一份）+ `~/repos`（owner 1001）。
5. **B3 工具链**：`apt-get install -y --no-install-recommends git gh glab ripgrep fd-find fzf bat mosh autossh python3-pip gdb aria2 git-lfs netcat-openbsd build-essential cmake ninja-build`（**82 新包**，`--no-install-recommends`；`dpkg ii` 1010 → **1079**）。版本回读：`git 2.55.0` / `gh 2.46.0` / `glab 1.53.0` / `ripgrep 16.0.0` / `mosh 1.4.0`。**未装** apt `nodejs`/`npm`（反例守卫 `guard-no-apt-nodejs` = PASS）。
6. **凭据面**（`--apply-creds`，照 §B5/§2b）：`tokens.env`(882 B, 600, 两账户)、`glab-cli/config.yml`(2304 B, 600, 两账户；`token_lines=3`)、`aliases.yml`(32 B)、`gh auth login --with-token`（**stdin 直灌**，不落设备盘、不进日志；两账户）。
7. 覆盖写一律「**内容不同才** `cp -a dst dst.bak-<ts>`」：本轮产生 16 个 `.bak-*`，其中 15 个与新版**逐字节相同**（第一次运行造成）已按 sha 比对删除；**保留 1 个** = 设备原默认 `glab-cli/config.yml.bak-20261219-142420`（内容确实不同）。

### 3.2 §B1–§B6 判据（命令与读数，`b1-b6-gates.log`）

| 判据（报告原文口径） | 读数 |
|---|---|
| `ssh elden 'ls -l ~/.ssh /root/.ssh'` | 两处各 5 件：`authorized_keys config id_rsa id_rsa.pub known_hosts` |
| `ssh root@… 'ssh -o BatchMode=yes -T git@git.ustc.edu.cn'` | **`Welcome to GitLab, @xqh!`** |
| `ssh root@… 'ssh -o BatchMode=yes -T git@github.com'` | **`Hi xiaquwan1001! You've successfully authenticated…`** |
| `ssh root@… 'ssh -o BatchMode=yes pc hostname'` | **`xuqianhui`**（反向别名通） |
| 设备 `git ls-remote git@git.ustc.edu.cn:xqh/Median.git HEAD` | **`906d0cb470ec2e309965a5b96fe20a8aea23563e`** rc=0 |
| 设备 `git ls-remote git@github.com:appshubcc/Bettbox.git HEAD` | **`2bc11e95f919bb96fa8ea1caa98c921d46a611b6`** |
| 设备 `printf 'protocol=https\nhost=git.ustc.edu.cn\n\n' \| git-credential-glab get` | `username=oauth2` + `password=<REDACTED len=55>`（**不打印值**） |
| `ssh elden '. /etc/profile.d/elden-dev.sh; echo $PATH'` | `/usr/local/bin:/usr/bin:/bin:/usr/games:/home/xuqianhui1001/.local/bin`（**档位 A 无 node ⇒ 报告 B6 的 `grep /opt/node` 判据按 D3 裁剪**，报告 §B6 原文已写「按 D3 档位裁剪」） |
| `ssh elden 'ls /etc/profile.d/{elden-dev.sh,zz-proxy.sh,zz-fnm.sh} \| wc -l'` | **3**；`sh -n` rc=0 |
| `zz-proxy.sh` 语义 | source 后 `http_proxy=none`（7890 未监听 ⇒ 正确 no-op） |
| `outbound-proxy-http` | 设备 `curl --proxy http://192.168.7.9:7890 http://mirrors.ustc.edu.cn/debian/` → **200** |
| B5 凭据文件权限 | `600 /home/xuqianhui1001/.config/pi-auto/tokens.env`；`gh auth status` 两账户 `logged in` |
| B7 备份 | `pre-devenv-state.tar.gz` 3936 B / 19 条可 `tar -t`（`root/.ssh/…` `etc/profile.d/…` `etc/apt/apt.conf.d/…`）；**未改** `backup/` 既有归档 |
| 主机→设备入口未回归 | `ssh elden 'echo ok'` = ok；`ssh elden-root 'echo ok-elden-root'` = ok；`ssh elden 'sudo -n true'` = ok |

### 3.3 不回归门（§B8 判据）

- **`bash device/scripts/deploy-tablet-devenv.sh --check` → MISS 0/32**（rc=0）；**阴性对照**（动手前）MISS 23/32 ⇒ 门不是死门。
- `bash phosh/scripts/deploy-desktop-shell.sh --check` → **MISS=2**（报告 12-19 记录为 MISS=3，**本 lane 未改它**）：
  ① `elden-sensorproxy-sync 状态 = disabled`（**传感器面，禁碰**）；② §26 `droidloom-cell-net.sh --selftest` 红（P2 幂等跳过规则，**与本 lane 无关**，属另一域）。
  其余含 §27（audio-share 客户端 0 MISS、wireplumber 四件一致）均 `ok`。
- `bash device/scripts/device-regression.sh --quick` → **6 PASS / 2 FAIL / 2 SKIP**：`ssh` PASS、`session` PASS（phoc=1 phosh=1）、
  **`failed-units` = 0 PASS**、**`audio` PASS**（`Speaker playback`）、`a11y` PASS、`lock-state` PASS；
  FAIL = `screenshot`（grab rc=1 bytes=0）+ `topbar-color`（DPMS/熄屏）—— 正是报告 §7-1 的**已知屏态**，**不据此判桌面/音频红**；SKIP = `windows`(0 toplevel) + `ui-row`(需 `--ui`)。
- `bash scripts/check-doctor.sh` → **FAIL=5 / WARN=18**，逐条**无一来自设备写**：
  ① `scripts/README.md` 过期（新增脚本未入索引；**同一处另有「反作弊②收尾」连带红**）；② `reports/README.md` 过期；③ 孤儿报告 9 篇；④ 设备固件台账漂移（`awinic/y700-gen4-haptic.bin` sha 不一致 + `qcom/vpu/vpu35_p4.mbn` 台账有盘上无 —— **既有账实差异，非本轮**）。
  ①②③ = **索引/指针收口，属总管**（`scripts/README.md` 已被另一 lane 改过，单写者口径下我不动）；④ = 既有欠账。

## 4. 未恢复 / 阻塞（逐项 + 为什么）

| 项 | 状态 | 阻塞点（照报告口径） |
|---|---|---|
| keyring 7 条 web-search 凭据（`firecrawl/brave/exa/tavily/anysearch/brightdata(apiKey+zone)`） | **未做** | 需「**无口令明文密钥环**」口径的再确认 + 凭据搬运（`secret-tool store`）；12-11 用户裁定「keyring 为单一存储」但**风险已写死**（等同 600 文件）⇒ 属**凭据面外部干预**，按派工单停手上报。前置件：`libsecret-tools`（`secret-tool`）**未装**、`~xuqianhui1001/.local/share/keyrings/` **空** |
| pi agent 对等面（`node v24/v26` + `pi 1.9.1` + `~/.pi/agent/{settings,mcp,models,auth}.json` + `pi-hub` + `litellm` + `ustc-litellm.service` + `gnome-keyring`） | **未做** | = **D3 的 B/C 档**，用户未裁；B 档还要搬 `~/.pi/agent` 对等面（**绝对路径改写** + `deviceId` 重生成，`mcp.json` 的 node 绝对路径坑 12-11 踩过）+ `loginctl enable-linger`（= D2，建议 A 不开） |
| 工作项目仓（`~/repos/{Median,PiliPlus,pi-hub-suite,pi-plugins}`、`~/elden-night/{scripts,TASKS,PITFALLS,reports}`） | **未做**（只建了 `~/repos`） | = **D5 待裁**（落点 `~xuqianhui1001/repos/` 是报告建议，未裁）+ 属 §6 的 **B-3 lane**；另设备 RTC 坏（1970）⇒ 夜间 timer 必须 `OnCalendar` + 非 `Persistent`。**前置已具备**：`git ls-remote git@git.ustc.edu.cn:xqh/Median.git` 已通 ⇒ 一旦 D5 裁 B 即可直接 clone |
| `mihomo`/`Bettbox`/`zz-proxy` 生效路径 | **不做（D4=A）** | D4 已选宿主代理；D4 B（mihomo）与 A **互斥**（都占 7890）。`zz-proxy.sh` 已就位，装了 mihomo 即自动生效 |
| `flutter 3.50.2` / `JDK 21` / `Android cmdline-tools`（12-12 那批） | **不做（D3=C）** | aapt2 只有 x86_64 ⇒ arm64 上 AGP 8.x 可能直接失败（**未决风险**）+ USTC key 预算硬约束（12-12 实测 422 `budget_exceeded`） |
| `clang`（最小档列表里的 `/clang`） | 未装 | 与 `gcc 16.2` 功能重叠（`build-essential` 已装），**再装会多 39 包（llvm-23 全家）**；要装一条命令：`apt-get install -y --no-install-recommends clang`（本报告不代做，避免无谓体积） |

## 5. 回退路径（同轮回退，全部可逆；无分区/GPT/固件写入）

1. **回到落位前设备原态**（推荐）：
   `bash device/scripts/device-ctl get backup/device-devenv-pre-20261219/pre-devenv-state.tar.gz` 的反向 —— 设备侧 `cd / && tar xzf /root/devenv-pre-20261219.tar.gz`（只含 `root/.ssh`、`home/xuqianhui1001/.ssh`、`etc/profile.d`、`etc/apt/apt.conf.d`、`etc/sudoers.d`），随后 `rm -f` 新增件。
2. **逐件下架**（最小回退，会保留 `authorized_keys`）：
   - `rm -f /root/.ssh/{id_rsa,id_rsa.pub,config,known_hosts}` 与 `/home/xuqianhui1001/.ssh/{同}`；
   - `rm -f /etc/profile.d/{elden-dev,zz-proxy,zz-fnm}.sh /usr/local/bin/git-credential-glab`；
   - `rm -f /root/.gitconfig /home/xuqianhui1001/.gitconfig`、`rmdir /home/xuqianhui1001/repos`（空目录）；
   - 凭据面：`rm -f /root/.config/{pi-auto/tokens.env,glab-cli/config.yml,gh/hosts.yml}` 与 1001 同路径；`glab-cli/config.yml` 原默认件在 `*.bak-20261219-142420`（要恢复就 `mv` 回去）。
3. **下架包**：`apt-get remove gh glab ripgrep fd-find fzf bat mosh autossh python3-pip gdb aria2 git-lfs netcat-openbsd build-essential cmake ninja-build`（`git` **不建议**下架 —— 最小档核心）。
4. **覆盖件旧版**：设备侧 `*.bak-<ts>`（本轮保留 1 个，见 §3.1-7）。
5. **仓内**：本轮**未 commit**（脚本/文档改动由父会话收口）；`git status --porcelain` 见 §8。

## 6. 需用户操作 / 待裁决

1. **keyring 7 条 web-search 凭据**（要不要搬）：涉及「平板密钥环**无口令明文**」口径 + 从主机 keyring 取值（`secret-tool lookup` 读 + 装机写）。要搬则：先 `apt-get install -y libsecret-tools`，再逐条
   `secret-tool store --label "pi web-search <provider> <field>" service "pi web-search" provider <id> field apiKey|zone`（**在用户会话 `DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus` 下、以 1001 身份**）。→ **等用户放行**（本 lane 不代做）。
2. **D3 裁决**：本轮到 A 为止；B（pi agent 对等）/C（flutter/JDK/Android）**未做**。若裁 B，下一批需要：`fnm-arm64.zip`（**不是** `fnm-linux.zip`，x86_64 会报格式错）+ `node` + `pi 1.9.1` 整树 + `~/.pi/agent` 对等面（**绝对路径改写 `/home/xuqianhui/` → `/home/xuqianhui1001/`**，`mcp.json` 的 `command` 指 `<home>/.local/share/pi-node/<ver>/bin/node`）+ `deviceId` 重生成。
3. **D5 裁决**：工作项目仓落点与通道（建议：`git` 唯一通道 + 落点 `~xuqianhui1001/repos/`）。裁了就能直接 clone（SSH 已验证通）。若某仓要走 rsync 预置，需另说（大仓/大二进制）。
4. **外部认证类**（**本 lane 未做，也不该代做**）：`glab auth login`（若 token 失效需重新签 PAT，可能带 2FA）、GitHub 2FA/token 轮换、任何 pin/2FA 门。
5. **索引/指针收口（总管）**：`python3 scripts/gen-scripts-index.py`（消 `scripts/README.md` 过期 2 条 FAIL）+ `python3 scripts/reports-index.py` + 给本报告在角度层补合规指针（消孤儿）。

## 7. 本轮发现的坑/事实（给下一个会话）

1. **`device/scripts/device-ctl ssh` 默认 `S_TIMEOUT=10 s`**：第一次 `apt-get install` 就是被它切断的 —— **ssh 客户端被杀，设备上的 apt 继续跑**（实测 10 s 后断开、apt 仍跑到结束，`dpkg` 锁未坏）。**长命令必须 `S_TIMEOUT=<n> device/scripts/device-ctl ssh …`**（本脚本所有远端调用都显式给；apt 给 900）。
2. **设备 WiFi 是 captive portal ⇒ 直连 TCP/HTTPS 全挂**（不只是 github/dl.google）：连 `git.ustc.edu.cn:22` 直连也不通。设备上任何出网要显式带代理：
   `curl --proxy http://192.168.7.9:7890` / `ssh` 用 `ProxyCommand nc -X connect -x 192.168.7.9:7890 %h %p` / `apt` 走 `99host-proxy`。
   **`git` over HTTPS 在设备上未配 proxy env ⇒ 不通**（D4=A 口径「零设备侧配置」的代价）；**git over SSH 通**（`config` 里已挂 ProxyCommand）⇒ 这是当前推荐通道。
3. **Debian 的 `bat` 二进制叫 `batcat`**（`command -v bat` 恒 MISS，别据此判缺件）。
4. **`glab` 会在 `~/.config/glab-cli/` 自建默认 `config.yml`（`git_protocol: ssh`，无 token）** —— 本轮设备上 21:45 出现过（apt 装完 glab 后），
   若 `--check` 只判「文件在」会**假 PASS** ⇒ 已把 `cred-glab-config-*` 改成 unit 判据：**600 + 有 `token:` 行 + 含 `git.ustc.edu.cn`**（默认空配置不算）。
5. **`grep -qE 'credential-(pifile|…)'` 会被 `.gitconfig` 的注释头命中** ⇒ 判据要 `grep -vE '^[[:space:]]*#'` 后再判（已修）。
6. **`/etc/profile.d/*.bak-<ts>` 不会被 source**（后缀不是 `.sh`），但 `~/.ssh/id_rsa.bak-*` 是**私钥的重复副本** ⇒ 本轮按 sha 比对删掉了 15 个同名副本（只留内容确实不同的那 1 个）。
7. **设备时钟比宿主慢约 30 min**（RTC 1970）⇒ 设备侧文件时间戳与宿主日志对不上时，别当「并发写入」误判。
8. **登录 shell 的 PATH 里 `~/.local/bin` 会出现两次**（`elden-dev.sh` 追加一次 + Debian 的 `~/.profile` 前置一次）——**无畦**（同名同目录），但别误判成脚本 bug；root 侧无此重复（root 无 `~/.profile`）。`/etc/profile` 本身**不**设 `~/.local/bin`（实测 Debian 13 第 5/7 行只设系统 PATH）。
9. **本轮报告自身是孤儿（待总管补指针）**：`check-doctor` 里「孤儿报告 9 篇」一条含本文件；符合 `AGENT-OPS` §3 「新落盘报告必须被引用」⇒ 请总管在角度层（如 `TASKS/README.md` 或 `DEVICE/README.md` §1.1b）补一行合规指针。

## 8. 复现命令（全部宿主侧）

```bash
# 只读判据（0 MISS = 收敛；阴性对照可先删件再看 MISS 涨）
bash device/scripts/deploy-tablet-devenv.sh --check

# 幂等落位（tier A；已收敛时再跑无副作用：不产生 .bak，不重装包）
bash device/scripts/deploy-tablet-devenv.sh

# + 凭据面（照 §B5/§2b 复用宿主既有件；不打印值）
bash device/scripts/deploy-tablet-devenv.sh --apply-creds

# 关键判据（设备侧）
device/scripts/device-ctl ssh 'ssh -o BatchMode=yes -T git@git.ustc.edu.cn; ssh -o BatchMode=yes pc hostname'
device/scripts/device-ctl ssh 'cd /tmp && git ls-remote git@git.ustc.edu.cn:xqh/Median.git HEAD'

# 不回归
bash phosh/scripts/deploy-desktop-shell.sh --check | tail -3
bash device/scripts/device-regression.sh --quick
bash scripts/check-doctor.sh | tail -3
```

## 9. 本轮未做 / 交总管收口

- **未 commit**（脚本/文档改动由父会话收口）；`git status --porcelain` 本轮新增/改动：
  `?? device/scripts/deploy-tablet-devenv.sh`、`?? scripts/tablet-devenv/`、`?? packaging/elden-userland/extra/etc/profile.d/`、
  `?? packaging/elden-userland/extra/usr/local/bin/git-credential-glab`、`?? reports/tablet-devenv-restore-20261219.md`、
  `?? reports/trials/20261219T143225Z-devenv-restore-tierA-20261219.json`、`?? reports/artifacts/tablet-devenv-restore-20261219/`（14 个日志，已 git 跟踪：`.gitignore` 第 191 行 `!reports/artifacts/**/`）；
  `backup/device-devenv-pre-20261219/` 在盘但**被 `.gitignore:80 /backup/*` 忽略**（不入库，属既有口径）。
- **未写** `TASKS/` `DEVICE/` `INDEX.md` `RESOURCES/` `PITFALLS/` `AGENTS.md` `SEARCH` 类 SSOT（`§B7` 的「设备 home 可再生」口径要写进文档也由总管收口）。
- **未重生** `scripts/README.md` / `reports/README.md`（check-doctor FAIL ①②③，见 §3.3）。
- **未碰**：audio-share（另一 lane 同轮在设备上有动作，`as-client-deploy --check` 0 MISS 为其成果，非本 lane）、传感器/`hexagonrpcd*`、boot_b/GPT/内核、刷写/EDL/fastboot、主机代理配置、宿主机 sudo 面。
- **未验证**：`glab api --hostname git.ustc.edu.cn /user` 真调用（**需用户裁 D3/D5 后**再判是否需要；`glab auth status` 的 `Invalid token` 是 1.53 假警报，见 `DEVICE/dev-terminal.md` §2b）；`gh auth status` 已 PASS 但**未做写操作**（无 PR/issue）。
