# 平板成为第二台 agent 机（与 PC 对等）— 2026-12-11

> 目的：PC 夜间断电 / USTC 网关冷却期间，平板能独立跑 pi agent 推进轻量项目
> （Median / PiliPlus / pi-hub / pi-plugins；y700 与 lobcorp 是重型编译、limbus 缺前置，不在其上做）。
> 本文件只记「做了什么 + 判据读数 + 与宿主的不对称」，机制细节看各件路径。

## 1. 账户与入口（先前的"SSH 前置问题"结论）

- 平板上**没有 `elden` 账户**，账户是 `xuqianhui1001`（uid 1001）。`ssh elden@192.168.7.1` 里的 `elden@`
  会覆盖 `~/.ssh/config` 里的 `User xuqianhui1001` ⇒ 走密码认证 ⇒ 必然 `Permission denied`。
- 正确入口：`ssh elden`（别名）或 `ssh elden-root`；`sudo -n` NOPASSWD 全程可用（`/etc/sudoers.d/010-xuqianhui1001`）。
- 顺带修正：`~/.local/bin` 原为 `root:root`（旧 root 安装遗留）⇒ 已 `chown` 给 1001。

## 2. 运行时（与宿主同版本，未在平板上编译）

| 件 | 版本 / 位置 | 判据 |
|---|---|---|
| Node | `v24.22.0`（npmmirror 二进制，`~/.local/share/pi-node/v24.22.0`） | `node -v` |
| pi | `1.9.1`（宿主整树 rsync，含 `prebuilds/linux-arm64/linux-platform-x11.node`） | `pi --version`；入口 `~/.local/bin/pi → ~/.pi/agent/bin/pi` |
| litellm | `1.109.1`（`uv tool install`，python 3.13；宿主是 3.12） | `127.0.0.1:4000` LISTEN、`/health/liveliness` 200 |

## 3. 配置对等面（宿主 → 平板）

- `settings.json`：仅两处改动 —— ① 绝对路径 `/home/xuqianhui/…` → `/home/xuqianhui1001/…`（`pi-subagents` 那个包）；
  ② `deviceId` 重新生成（不让两台共用设备身份）。`packages` 11 条全部 `pi list` 命中（含 `npm:@pi-archimedes/sudo@2.16.0`）。
- `models.json` / `models-store.json` / `auth.json`（9 个 provider，600 权限）逐字节一致。
- 同步面：`AGENTS.md`、`SKILLS-INDEX.md`、`skills/`、`extensions/`、`agents/`、`memory/`、`npm/`、`pi-subagents/`、`projects-memory/`、`mcp.json`。
- 不同步面：`sessions/`(3.6G)、`state/`、`reports/`、`_archive/`、`missions/`、`plans/`、`.git/`（都不影响行为）。
- 退役的非对等件：平板旧的 `extensions/ustc-gateway.ts`（自建 USTC provider）已移到
  `~/.pi/agent/_archive-extensions/`——模型面改由本地 litellm 承担，与宿主同构。

## 4. 网关（平板本地实例）

- `~/litellm`（5.1M，排除 logs/backups/reports/sessions-litellm）+ 用户级 systemd 单元
  `~/.config/systemd/user/ustc-litellm.service`（`ExecStart=%h/litellm/start.sh`，`Restart=always`），
  `loginctl enable-linger` 已开 ⇒ 不登录也常驻。单实例 `:4000`（宿主的 blue/green + watchdog 未搬，平板不需要）。
- **必要偏差 1**：`Environment=LITELLM_LOCAL_MODEL_COST_MAP=True`。平板访问不到
  `raw.githubusercontent.com`，否则启动时 3 次重试各等 30–60 s（实测起不来）。
- **必要偏差 2（宿主补丁清单已补齐）**：`proxy/utils.py` 的 None 守卫（`upstream stream is None` → 502）、
  `_logging.py` 的 `datefmt` 加日期、`prisma>=0.11,<1.0`。三件照 `~/litellm/README.md`「重打清单」原样补上，
  备份 `*.bak-<时间戳>`。

## 5. 网络现态（决定了"能做什么"）

| 目标 | 平板可达性 |
|---|---|
| `api.llm.ustc.edu.cn` | ✅ 直连（`/v1/models` 10 个模型） |
| `api.deepseek.com` | ✅（**同一账号**的另一把 key，已配） |
| `registry.npmjs.org` / `pypi.org` / `npmmirror` / `mirrors.ustc` / `gitlab.freedesktop` | ✅ |
| `github.com` / `codeload.github.com` / `gitee.com` | ❌ TCP 443 全挡 ⇒ **仓库必须由 PC 预置**，平板离线改、回推等 PC |

预置仓（rsync 到 `~/repos/`）：`Median`(136M)、`PiliPlus`(161M)、`pi-hub-suite`(353M)、`pi-plugins`(960M)。
设备侧作业素材：`~/elden-night/{scripts,TASKS,PITFALLS,reports}`。

## 6. 端到端判据（实测）

- 通道 A（本地网关 `custom.ustc-pool/ustc-dsf`）：小请求 200 OK；插件工具注册可查（模型自述 `auto_switch` / `session_handoff` 均在）。
- 通道 B（`deepseek/deepseek-flash` 官方直连）：**真活通过** —— 在 `~/repos/Median` 跑 `git log`/读 CHANGELOG/写文件，
  产出 `~/reports/tablet-parity-probe.md`（6 行摘要，版本 2.8.0 / versionCode 110 / 提交 `c61c22d`）。
- **当前池子到墙**：12h 档 6 把 key 全在 99–100%（k1、k4 已 100%），`ustc-pool budget` 读数
  「已到墙：k1, k4，1h56m 后重置」 ⇒ 此刻走通道 A 的大请求返回 502
  `upstream stream is None`（= 上游 422 budget_exceeded 后 fallback 链无 chunk）。**这不是配置缺陷，正是"冷却期"本身**。

## 7. MCP 与反向 SSH（2026-12-11 22:2x 补）

### MCP（用户贴的截图告警：`spawn …node ENOENT`）

- 根因 = `mcp.json` 从宿主整份 rsync 过来，里面是**宿主的绝对路径**：`/usr/bin/node`（平板无）、
  `/home/xuqianhui/.local/share/pi-node/current/bin/node`（平板在 `xuqianhui1001` 下）、
  `/home/xuqianhui/pi-plugins/*.mjs`、`PI_WECHAT_STATE`。
- 修法：在平板把 mcp.json 里 `/home/xuqianhui/` → `/home/xuqianhui1001/`，两个 server 的 `command` 一律指
  `<home>/.local/share/pi-node/v24.22.0/bin/node`（绝对路径，不靠 PATH，MCP 是 pi 自己 spawn 的）。
- 另补 `~/.pi/agent/web-search.env`（宿主 526 B，后端 API key 的真源；`web-search.json` 两边都没有）。
- 判据：`pi -p` 启动**无 MCP 警告**；模型自报 `wechat_send`=yes、`mcp__web_search__web_search`=yes、`auto_switch`=yes；
  wechat 网关手测 JSON-RPC（initialize + tools/list）返回 3 个工具（`wechat_send`/`wechat_pull`/`wechat_status`）。
- 仍缺一项：`brightdata` 后端的 key 在宿主 keyring（`secret-tool`）里，平板没有 → 该后端不可用，其余 6 个照常。

### 反向 SSH（平板 → PC）

- 实测本来就通（平板 `~/.ssh/id_rsa` 与宿主同一把、已登记；宿主 sshd 监听 `0.0.0.0:22`），只缺别名。
- 已在平板 `~/.ssh/config` 追加：`Host pc` → `192.168.7.9`（USB-NCM），`Host pc-campus` → `114.214.195.61`（校园网），
  均 `IdentityFile ~/.ssh/id_rsa` + `ServerAliveInterval 30`。
- 判据：平板 `ssh pc` → 返回宿主 `hostname`/`whoami`（实测通过）。

## 8. 凭据面：平板自建 keyring（2026-12-11 22:3x）

**结论：能，且已完成；而且它对 SSH/agent 会话直接可用。**

| 项 | 读数 |
|---|---|
| 守护进程 | `gnome-keyring-daemon.service`（user systemd，`--components=pkcs11,secrets`）开机即在跑 |
| 会话总线 | `/run/user/1001/bus` NPROTO 存在，SSH 会话里 `DBUS_SESSION_BUS_ADDRESS` 已指过去 |
| 客户端 | `libsecret-tools` 原未装，已 `apt install`（`secret-tool` 就位） |
| 默认密钥环 | `~/.local/share/keyrings/默认密钥环.keyring`（600）；**文件是 `[keyring]` 明文格式** ⇒ 无口令、`lock-on-idle=false`、`lock-after=false` ⇒ **重启后自动可用，不会卡在锁态** |
| 实测 | SSH 会话里 `secret-tool store/lookup` 往返 rc=0；probe 条目已清 |

**凭据统一为一种格式、每机只有一份副本（2026-12-11 22:5x 用户裁定）**：

- 单一存储 = **系统 keyring**，属性固定为
  `secret-tool store --label "pi web-search <provider> <field>" service "pi web-search" provider <id> field apiKey|zone`
  （与插件 `keyringAttrs()` 逐字一致；`zone` 仅 brightdata 用）。
- 两台机器各 7 条：`firecrawl/brave/exa/tavily/anysearch/brightdata(apiKey+zone)`；
  **`~/.pi/agent/web-search.env` 已在两侧删除**（宿主原文件里其实也存了一份 `BRIGHTDATA_API_KEY`，
  与 keyring 同值 `sha256:45fb1660…` ⇒ 本来就是个重复副本）。
- 判据（两侧各跑一次）：`web_providers list` ⇒ **7/7 `[ready] key=keyring:secret-tool`**；
  真搜各一次 —— 宿主 Brave 1 命中、平板 Exa 1 命中。
- 以后加后端只走一个入口：`node ~/pi-plugins/web-search/bin/websearch.mjs key <provider> <value>`（默认写 keyring），
  不要再回 env 文件，否则又变成两份。
- 顺带发现：**firecrawl 额度已用尽**（HTTP 402，`2026-12-20T11:37Z` 重置）⇒ 该后端现在会走 fallback，不是配置问题。

**不搬/不需要的**：`github`/`gitee` 类 token（平板到不了那两个站）；USTC GitLab 走 **SSH 密钥**（已登记，不经 keyring）；
`npm` 发布 token（发布不在平板上做）。平板侧的 `gh`/`glab` 与 `/usr/local/bin/git-credential-glab` 本来就已就位。

**风险口径（写死）**：平板这个密钥环是**无口令明文** —— 安全性等同一把 600 权限文件，**不是加密存储**；
宿主的 login keyring 才是加密的，但它依赖已登录图形会话（无 bus 时查询快速失败；插件有 5 s 上限 + miss 缓存，不会挂死）。
真正的保护靠 `~` 权限与不落仓库（全局规则 2/27）。

## 9. 宿主的已知不对称（不影响使用，记着别误判）

- 宿主有 blue/green 双色 + `litellm-watchdog` + `campus-route-pin`/`pin-egress`；平板是单实例 + `Restart=always`。
- 宿主 `~/litellm/tools/seed-ledger.py` 每次启动会探上游校准账本；平板同样跑（读数是同一批 key，账一致）。
- 平板 RTC 失效（`RTC time: 1970-01-25`，`fake-hwclock` 已 mask）⇒ **夜间定时器一律 `OnCalendar` + 非 `Persistent`**，
  且 `After=network-online.target`，否则断电重启会按 1970 年乱跑。
- 可回收：旧 pi release 1.6.0/1.8.0/1.9.0（502M）+ 旧 node 22.23.5（201M）。
