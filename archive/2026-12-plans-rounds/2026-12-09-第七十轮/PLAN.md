# PLAN: 2026-12-09 第七十轮 — T113（cell 出网取 PI 读数）+ Krzysztof 线程处置

拍板（L0，2026-12-09）：用户两条交办并行：
① 派子代理做 `TASKS/next/T113.md`（给 cell 一条出网通路，取一条真实 PI `deviceRecognitionVerdict` 读数，受控可回滚）；
② 派子代理处理 Krzysztof（DT 维护者）的那封回信 + 整理我方与他的往来邮件与其风格偏好。

**L0 现查读数（本轮开工）**：HEAD `555c2616ec`；设备在线 Linux `7.3.6-debug-vk189-suspend-ga6726a2def8f`（vk200）；cell `u1001` release 61；
平板自身跑 `mihomo.service`（`mixed-port 7890`，仅 127.0.0.1），但其 DNS 解析失败（日志 `dns resolve failed: couldn't find ip`）⇒ 直连式代理不可用；
本工作站 `127.0.0.1:7890` 实测可用（`https://www.google.com` → 302，`https://droidguard.googleapis.com` → 404，均为真实响应）；
平板 `getent play.googleapis.com` = 172.217.118.4（DNS 本身可达，GFW 只挡 443）。

## 1. lane 表

| lane | 域 | 标签 | 允许写 | gate | 依赖 |
|---|---|---|---|---|---|
| **a** | T113：cell→Google 受控通路 + 真实 PI 读数 | worker | `scripts/cell-egress-proxy.sh`（新）、`reports/t113-*r70*.md`、`out/t113-r70/**` | `gate.sh --lane a` | **独占设备**（device-lock 整段持有）；宿主网络改动先备份 |
| **e** | Krzysztof 线程：往来邮件全账 + 风格偏好 + v5 投前处置 | researcher | `reports/wcn7861-krzysztof-thread-r70-20261209.md`、`out/wcn7861-krzysztof-r70/**` | `gate.sh --lane e` | 无设备；只读 lore/本地档 |
| **r** | 复核（规则 7） | reviewer | `reports/r70-review.md` | `gate.sh --lane r` | 依赖 a/e 落盘 |

**禁止面**：不 `git push`/`commit`（L0）；不改 `INDEX.md`/`TASKS/**`/`PITFALLS/**`/`versions/**`；不建可见窗口（`vscreen`）；
不重装 droidloom、不改 slot、不刷分区；不重启整机（需要先问用户）；外发一律先审批。

## 2. lane a 任务书（T113）

判据（写进报告，逐条带原始输出）：
1. `cell → droidguard.googleapis.com:443` 通（cell 内 `nc -vz` / `curl` 原始输出）；
2. SPIC 返回含 `deviceRecognitionVerdict` 的响应（**哪怕是空数组 `[]`**），记录 `MEETS_*` 命中；
3. 记录日期 / `release` / `ro.build.version.sdk` / GMS 版本；
4. 回滚：宿主网络改动还原后 `net-selfheal --check` rc=0；cell 回 `release 61` / `Android is ready` / 包数 139 / gms=0。

建议实现（可再评估，但须给判据）：
- 平板已有 `mihomo`（7890，DNS 坏）＋`socat`＋`python3`；工作站 `127.0.0.1:7890` 实测可出 Google。
- 优先在**平板**上让 mihomo 可用：`config.yaml` 备份 → `nameserver` 指向可达 DNS 或加一条 HTTP 上游（`type: http` → `192.168.7.9:<临时端口>`，由工作站的 `socat` 转发到它的 7890）→ 重启 mihomo → 平板 `curl -x` 判通。
- cell 侧：nft 独立表（如 `ip dl_cell_egress`）在 `prerouting iifname dlh1001` 上 `redirect to :<redir-port>`（mihomo `redir-port`），DNS 53 → 平板 `127.0.0.1:1053`（fake-ip）以便还原域名。**绝不写进 `droidloom_u1001*` 表**（supervisor 拥有）。
- 判据链必须能区分「转发到了代理」与「直接到了 Google」：先证明 cell 直连超时（阴性对照），再证明经代理通。

PI 读数步骤复用 r69b 已验证路径（`reports/droidloom-gapps-r69b-20261209.md` §8）：GApps add-on 仍在设备 `/usr/lib/droidloom/addons/gapps/`，
GApps 期数据在 `/var/lib/droidloom/users/1001/data.before-restore-*`；SPIC 变体 `out/droidloom-gapps-r69b/spic-queries-aligned.apk`（sha256 `da31df…c849`）。
任一重激活路径都必须先做 1.78 GB 备份核对（`out/droidloom-gapps-r69b/cell-u1001-pre-gapps-20261209.tar.zst`）。

## 3. lane e 任务书（Krzysztof）

输入：用户贴出的 2026-12-07T05:22Z 后 Krzysztof 回信（"Same comments as before. Why are you adding to commit msg obvious build commands? …"），
本地档 `patches/upstream/wcn7861-bt-{v2,v3,v4,v5,v5-prep}-*`、`reports/wcn7861-reply-draft-r34-20261206.md`、`reports/comm-lane-r34-20261206.md`、
`reports/mail-style-audit-20261208.md`、`versions/bot-review-handled.tsv`、`TASKS/UPSTREAM.md`、`TASKS/dim/D2.md`、`out/mail-20261209/CALENDAR.tsv`（B17 → 12-15）。

产出：
1. **往来全账**：按时间列他的每封（日期/MID/lore 链接/原文要点），并标「v5 是否已答（指到 diff 行或 commit msg 行）」；
2. **风格偏好**（每条必须带他的原话或我方已吸收的判据）：不讲构建/测试命令、不写版本史、直接给代码、fallback 必须论证、binding 形状（oneOf vs enum）等；
3. **裁定**：这封信是哪一版触发的（用 MID/时间/引文比对证明），v5 现有 commit message/补丁是否已完全消解「same comments」，还差什么；
4. **下一步**：是否回信（引用仓内既有裁决「不另发答 Krzysztof 的回信，v5 的 commit message 即答案」）、12-15 发送前的必改项、以及若他再提「same comments」的应对口径。

## 4. 收口（L0）
1. L0 独立复跑 `gate.sh --all` + 亲手重跑一条设备读数 + lane e 的两条关键引文核对。
2. SSOT：`INDEX.md` §0、`TASKS/NEXT.md` §4.0a、`TASKS/next/T113.md`、`TASKS/UPSTREAM.md`（B17 段）、`TASKS/HUMAN.md`（如新增）。
3. `check-doctor.sh` 全量 FAIL=0（WARN 归类）、工作区 clean、提交双推。
