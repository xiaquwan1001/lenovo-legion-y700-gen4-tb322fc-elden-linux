# 平板开发终端：12 月 8 日环境快照

历史包单和网络设置不代表在役配置。另见[恢复记录](../../reports/tablet-devenv-restore-20261219.md)。

> 立档 2026-12-08。入口指针 = `DEVICE/README.md` §1.1b。适用范围：**只在平板上做轻量工作**（读代码、改文档/脚本、小改补丁、`gh` 提 PR、抓网页、传文件），
> **不**在平板上编内核（项目硬规则：不要在本机平板上编译，过热 → 断电重启到 BL）。

## 1. 已装的最小集（2026-12-08 实测，平板 = Debian forky/sid aarch64，根 190G 用 113G）

| 用途 | 包/来源 | 备注 |
|---|---|---|
| 代理客户端（GUI） | `bettbox 1.20.3+2026120101`（官方 `Bettbox-1.20.3-linux-arm64.deb`，36% 体积是 `BettboxCore`） | 主机的 bettbox 配置已拷到 `~xuqianhui1001/.local/share/com.appshub.bettbox`（含订阅 profile + token）；旧配置在 `config.json.bak-20261127-*` |
| 代理内核（无头） | `/usr/local/bin/mihomo` v1.19.34（上游 `MetaCubeX/mihomo`，静态 arm64）+ `/etc/mihomo/{config.yaml,geoip.metadb,GeoSite.dat,ASN.mmdb}` | 配置/geo 从 bettbox 目录拷出；`systemd/mihomo.service` **已 enable**，mixed-port 7890 |
| GitHub CLI | `gh 2.106.1`（官方 arm64 deb，比 Debian 的 2.46 新） | 用主机同 token；`gh auth setup-git` 已写 `credential.https://github.com.helper`（root 与 1001 两账户都配了） |
| GitLab CLI | `glab 1.53`（Debian） | 未登录（要 token 时手工 `glab auth login`） |
| 连接韧性 | `mosh`（含 `mosh-server`）、`autossh`、`socat` | 平板 WiFi 抖动时不掉 tmux 会话 |
| 搜索/浏览 | `ripgrep`(rg)、`fd-find`(fdfind)、`fzf`、`bat`(batcat)、`tree` | 原有：git/curl/vim/tmux/gcc/clang/cmake/ninja/jq/rsync/htop/python3 |
| Python/调试/下载 | `python3-pip`(26.3, 带 venv)、`gdb 18.1`、`aria2`、`git-lfs` | pip 装东西用 `python3 -m venv`（forky 是 PEP 668 externally-managed） |
| Node 版本管理 | **`fnm 1.39.0`**（上游 `Schniz/fnm` 的 **`fnm-arm64.zip`**，`fnm-linux.zip` 是 x86_64 会报「可执行文件格式错误」） | 共享目录 `FNM_DIR=/usr/local/share/fnm`（hook 在 `/etc/profile.d/zz-fnm.sh`，`--use-on-cd`），**不装 apt 的 `nodejs`/`npm`**（apt `npm` 会拖 375 个包） |
| Node/npm | `node v26.14.0`（LTS，fnm 装）+ `npm 11.21.3` | `npm view express version` 走代理实测通（5.3.0） |
| SSH 客户端辅助 | `netcat-openbsd`、`git-credential-glab`（平板变体，见 §2b） | `~/.ssh/config` 里 GitHub 的 `ProxyCommand ... nc -X connect -x 127.0.0.1:7890` 靠 nc |

（不装 apt `nodejs`/`npm` 的理由：两者 375 包 / 37 MB，且与 fnm 的 PATH 打架。）

## 2. 代理栈（两选一，互斥：都占 7890/9090）

```sh
# A. 无头（默认，已 enable，SSH 开发走这条）
systemctl start|stop|status mihomo
# B. GUI（bettbox；起之前先 stop mihomo）
systemctl stop mihomo && /usr/share/Bettbox/Bettbox &
```

- **自动注入**：`/etc/profile.d/zz-proxy.sh` 只在 `127.0.0.1:7890` 真能连上时才 `export http(s)_proxy/all_proxy/no_proxy`（宿主同口径的 no_proxy 白名单）；代理没起就什么都不设，不会把整机网络搞死。
- 非登录 shell / GUI 程序不走这段，需要显式 `https_proxy=http://127.0.0.1:7890`。
- 订阅更新：GUI 里手动更新 profile；或从主机重拷 `profiles/*.yaml` → `/etc/mihomo/config.yaml`（拷完 `mihomo -t -d /etc/mihomo` 验一次）。

## 2b. SSH 密钥与 config

- **单一密钥策略照抄主机**：全站只用 `~/.ssh/id_rsa`（RSA4096），同步到 `/root/.ssh` 与 `/home/xuqianhui1001/.ssh` 两处（600 / 目录 700）。
- 同步内容：`id_rsa(.pub)`、`config`、`known_hosts`（主机条目在前 + 设备原有条目去重合并，旧文件留 `.bak-*`）、`pi-tunnel(.pub)`、`vlab-vm14838.pem`。
- **`authorized_keys` 未动**（设备原有的入站授权保持原样）。
- 实测：`ssh -T` 五个站点全绿 —— github.com=`xiaquwan1001`、gitlab.com=`xiaquwan1001`、gitlab.gnome.org=`xuqianhui1001`、git.ustc.edu.cn=`xqh`、salsa.debian.org=`xuqianhui`；`git ls-remote` 实测 github / salsa / gitlab.gnome.org(`World/Phosh/phosh.git`、`GNOME/libadwaita.git`) 均出 SHA。
- **glab**：`~/.config/glab-cli/{config.yml,aliases.yml}` 已同步（两账户），版本与主机一致 1.53.0，`git_protocol` 保持 **https**（与主机同口径）。
- **git 的 GitLab 凭据**：`/usr/local/bin/git-credential-glab` = **平板变体**（主机版只服务 `git.ustc.edu.cn`，其余实例在主机上走 keyring 系列 helper；平板无 keyring ⇒ 变体按 `host → tokens.env 键` 映射，覆盖不了再退回 `glab auth git-credential` 并套硬超时）。`.gitconfig` 里 `git.ustc.edu.cn`/`gitlab.com`/`gitlab.gnome.org`/`salsa.debian.org`/`gitlab.freedesktop.org` 五个主机都挂这个 helper（root + 1001 两账户），GitHub 仍走 `gh auth git-credential`。
- **token 真源与真假警报**：`~/.config/pi-auto/tokens.env`（0600，从主机同步）里的 token 实测**全部有效** —— `glab auth status` 报的 `Invalid token provided in configuration file` 是 **glab 1.53 状态探测的假警报**（三个站点 `glab api --hostname <host> /user` 都返回正常 JSON，`printf 'protocol=https\nhost=<host>\n\n' | git credential fill` 也都出 token）；别据此重建 PAT。
- `glab api` 写法的坑：`glab api user` / `glab api /user` 都报 `unknown command`，必须 `glab api --hostname <host> /user`（`-h` 在部分子命令里是 help）。

## 3. WiFi 实测矩阵（2026-12-08，`iw dev wlan0 station dump` 的 `beacon rx` 判读）

| AP | 频段 | 结果 |
|---|---|---|
| **ustcnet**（校园） | 5 GHz 5805 | 连通、`beacon rx` ≈6/s 正常；**但节点全是黑洞**（`curl https://api.github.com` 超时、`ping 223.5.5.5` 通）⇒ 只能当无代理出口 |
| **P40 Pro 热点（5 GHz 模式）** | 5745（11ac/**VHT-only，无 HE Operation**） | **不可用**：关联成功但 6 s 内 BEACON-LOSS、4-way 未完成、`beacon rx` 恒 = 1、每 10–15 s 拆链、200 s 内从不拿到 IPv4。关 `powersave` 无效；**客户端强制 20/40 MHz 仍失败**（`disable_vht=1` / +`disable_ht40=1`），空口抓包证明 AP beacon 正常、固件报 `BEACON_MISS` ⇒ 判 **Y700/ath12k 侧**（不是频段问题：ustcnet 5805/40 MHz、vivo 5180 均正常）。证据 = `archive/topics/WIFI-BMISS-2026-10-06.md` §15。`connection.autoconnect` 已置 no |
| **P40 Pro 热点（2.4 GHz 模式）** | 2457（20 MHz，11n） | **可用**：秒连、`beacon rx` 9.8/s、秒拿 `192.168.43.167/24`、DHCP 正常。⇒ 同一热点换 2.4 GHz 即好，失败只落在其 5 GHz 模式 |
| **vivo X200 Ultra 热点** | 手机热点 | **可用**：约 15 s 拿到 IPv4、`beacon rx` ≈6/s、github 直连 4 s / 走代理 0.8 s。`autoconnect=yes priority=10`（ustcnet 优先级 0） |

## 4. 验收命令（换机/重装后按顺序跑）

```sh
ssh root@192.168.7.1 'nmcli -t -f NAME,DEVICE connection show --active | head -3'   # 在哪个 AP 上
ssh root@192.168.7.1 'iw dev wlan0 station dump | grep -E "beacon rx|signal"'       # ≥5/s 才算链路正常
ssh root@192.168.7.1 'systemctl is-active mihomo; curl -sS --proxy http://127.0.0.1:7890 -o /dev/null -w "%{http_code}\n" https://api.github.com/'
ssh root@192.168.7.1 'gh auth status; git ls-remote https://github.com/appshubcc/Bettbox HEAD'
ssh root@192.168.7.1 'mihomo -t -d /etc/mihomo'                                     # 订阅/配置是否还合法
```

预期：`200` / `Logged in ... xiaquwan1001` / `configuration file ... test is successful`。

## 5. 已知坑

- 拷主机 `.gitconfig` 到别的机器会带进**主机专属 credential helper**（`git-credential-pifile`/`-keyring`/`-oauth-refresh`/`-glab`），路径在平板上不存在 ⇒ 必须删掉，只留 `!/usr/bin/gh auth git-credential`。
- 主机 `~/.config/gh/hosts.yml` 里的 token 字段不足以直接复用（平板上实测报 `token is invalid`）；正确做法 `gh auth token | ssh root@… 'gh auth login --with-token'`。
- 设备侧 `pkill -f "/usr/share/Bettbox/Bettbox"` 会**自匹配 ssh 命令自己**（rc=255 掉线）；写字符组 `[B]ettbox`（见技能 `pkill-self-match`）。
- fnm 的官方 `fnm-linux.zip` 是 **x86_64**，aarch64 必须取 **`fnm-arm64.zip`**（装错只在执行时报「可执行文件格式错误」）。
- `~/.ssh/config` 的 GitHub 段用 `nc -X connect` 走本地 7890；没装 `netcat-openbsd` 时 `ssh -T git@github.com` 会直接报 `ProxyCommand` 失败。
- bettbox GUI 首次启动会打印 `[Script] Execution failed: JS Script Error: main is not defined` —— 是主机配置里带的脚本，不影响代理（实测 7890 出网 200）。
