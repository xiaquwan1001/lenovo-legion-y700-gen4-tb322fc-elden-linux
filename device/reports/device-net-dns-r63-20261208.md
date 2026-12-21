# 设备网络（#3）：github 类域名被劫持到黑洞 IP —— 判据、证据、已落修法

> 用户 2026-12-08 报：「dns 服务器可能有问题，浏览器和 apt 无法上网」。
> 本报告 = 只读取证 + 两条可回滚修法（apt 自动代理 + 浏览器 PAC）。设备写面**仅**这 4 个文件 + 一行 hosts。
> 取证时间 2026-12-08 14:00–14:16 CST；设备 `root@192.168.7.1`（内核 7.3.6-debug-vk189）。

## §0 一页结论

| 项 | 读数 |
|---|---|
| systemd-resolved 本身 | **没坏**：`resolvectl status` 正常，`deb.debian.org` / `mirrors.ustc.edu.cn` / `www.bilibili.com` 全部秒解析，`curl` 200 |
| 真故障面 | **`github.com` 被解析到黑洞 IP**：轮替出现 `57.155.223.240` / `20.6.7.17` / `20.247.166.64`，三者 **TCP 443 能连上、TLS 永不应答**（`openssl s_client` 无输出） |
| 不是单台解析器问题 | 换服务器也一样：`@202.38.64.18`（USTC）、`@223.5.5.5`（阿里）、`@1.1.1.1`、**IPv6 上的 Quad9/Google/Cloudflare** 全返回上面那批地址 ⇒ **网络侧 DNS 劫持**，不是配置写错 |
| 直连真地址可行但抖 | `--resolve github.com:443:20.205.243.166` 5 次里 **1 次** 200（0.84 s），其余挂死 ⇒ 上游对 GitHub 有额外限速/干扰 |
| 浏览器实测（headless Firefox 160.0.1） | 修前：`https://github.com/` **45 s 超时（rc=124）**；`bilibili`/`debian` 2 s / 1 s 正常 |
| 修法 | ① apt 走 `Proxy-Auto-Detect`（宿主可达才用代理，否则 DIRECT）② 浏览器走 PAC（**只**把被劫持域名走代理）③ `/etc/hosts` pin github 真地址 |
| 修后实测 | Firefox `https://github.com/` **rc=0（558 KB 截图，17 s）**；`www.bilibili.com` 仍 1 s（直连，没绕路）；`apt-get update` 3.1 s 全命中 |

## §1 证据（原始命令）

```bash
# 1) 解析结果轮替（同一台机、连续两次）
getent ahostsv4 github.com | head -1     # 57.155.223.240
getent ahostsv4 github.com | head -1     # 20.6.7.17      （十几分钟后）

# 2) 换解析器 —— 全都给同一批黑洞地址
for r in 202.38.64.18 223.5.5.5 1.1.1.1; do dig +short @$r github.com A; done
#   20.247.166.64 / 20.247.166.64 / 20.6.7.17
for r in 2620:fe::fe 2606:4700:4700::1111 2001:4860:4860::8888; do dig +short @$r github.com A; done
#   20.6.7.17 / 20.247.166.64 / 20.6.7.17
curl -sS -H 'accept: application/dns-json' 'https://dns.alidns.com/resolve?name=github.com&type=A'
#   "data":"57.155.223.240"        ← DoH 也一样（说明不是 UDP/53 单点被劫）

# 3) 黑洞判据：TCP 通、TLS 不通
timeout 5 bash -c 'echo > /dev/tcp/20.247.166.64/443'; echo $?     # 0（连上了）
curl --resolve github.com:443:20.247.166.64 https://github.com/    # 挂死
openssl s_client -connect 57.155.223.240:443 -servername github.com </dev/null  # 无输出

# 4) 真地址可行
curl --resolve github.com:443:140.82.112.3 https://github.com/ -o /dev/null -w '%{http_code}\n'  # 200（2.2 s）

# 5) 浏览器级复现（修前）
firefox --headless --no-remote --profile /tmp/ffprof-r63 --screenshot /tmp/x.png https://github.com/
#   rc=124（45 s 超时）
```

**apt 的读数**：`apt-get update` 修前**能跑通**（`已下载 8,097 kB，27 秒，296 kB/s`），
`/var/log/apt/term.log` 无 `E:`/`Err:`、journal 里 `Temporary failure in name resolution` **0 命中**
⇒ 用户遇到的「apt 上不了网」大概率是**同一类域名**（或那次 WiFi 掉线窗口：本次启动
`CTRL-EVENT-DISCONNECTED` 3 次），不是 apt 配置。

## §2 已落修法（都可回滚）

### 2.1 apt：宿主可达才走代理

- `/usr/local/sbin/elden-proxy-detect`（755）：`bash -c 'echo > /dev/tcp/192.168.7.9/7890'` 1 s 内成功
  ⇒ 输出 `http://192.168.7.9:7890`，否则 **`DIRECT`**（关键：拔线/宿主没开代理时 apt 不会硬失败）。
- `/etc/apt/apt.conf.d/99-elden-proxy-auto`：
  ```
  Acquire::http::Proxy-Auto-Detect  "/usr/local/sbin/elden-proxy-detect";
  Acquire::https::Proxy-Auto-Detect "/usr/local/sbin/elden-proxy-detect";
  ```
- 实测：`detect: http://192.168.7.9:7890` → `apt-get update` **3.1 s** 全命中。
- 回滚：删这两件即可（apt 完全恢复原行为）。

### 2.2 浏览器：PAC，只代理被劫持域名

- `/etc/elden-proxy.pac`：域名表内（`github.com` 及 `*.github.com` / `*.githubusercontent.com` /
  `ghcr.io` / `*.github.io` 等）返回 `PROXY 192.168.7.9:7890; DIRECT`，**其余一律 DIRECT**
  ⇒ 校园镜像与视频站不走代理（实测 bilibili 仍 1 s）。
- 用户级：`org.gnome.system.proxy mode='auto'` + `autoconfig-url='file:///etc/elden-proxy.pac'`（uid 1001）。
- 实测：Firefox `https://github.com/` **rc=0（558 KB，17 s）**。
- 回滚：`gsettings set org.gnome.system.proxy mode 'none'`（PAC 文件留着无害）。

### 2.3 `/etc/hosts` pin（给不走 PAC 的 CLI 用）

```
20.205.243.166 github.com
20.205.243.166 www.github.com
```
备份 `/etc/hosts.bak-r63-20261208`。比黑洞地址强（黑洞 0/5 成功，真地址约 1/5），但**别指望它稳**：
shell 里取 GitHub 资源建议显式 `-x http://192.168.7.9:7890` 或 `https_proxy=` 临时导出。

## §3 待人工 / 后续

1. **代理暴露是否常驻**：宿主侧现在由 `192.168.7.9:7890` 的转发进程提供（`ss -lntp` 可见），
   但仓库正式配方是 `scripts/host-net-proxy.sh`（暴露 `192.168.7.9:7897`，当前**7897 不通**）。
   建议二选一收敛（要么把探测脚本指到 7897 并启用 unit，要么把 host-net-proxy 的 EXPOSE_PORT 改 7890），
   否则下次宿主重启后「代理可达」的判据可能变。
2. **劫持面盘点**：本轮只按症状修了 github 族。若还有别的站点上不去，先用
   `getent ahostsv4 <域>` + `curl --resolve <域>:443:<真IP>` 两行判是不是同一类，再决定加不打进 PAC。
3. **上游/校园网报修**：DNS 劫持不是本机能修的；若长期如此，值得向校网络中心报一次（判据同上）。
