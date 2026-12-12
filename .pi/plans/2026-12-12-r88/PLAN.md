# PLAN — 第八十八轮（2026-12-12，放行落位批：H49 cell-net 脚本 / H50 相机枚举桩 / H48 口径更新）

> 用户 2026-12-12 16:5x 三句：**H49 可以 / H50 可以 / H48 要更新（「上游已经到 7.0」）/ PI 暂不做 / 派子代理**。
> **H48 口径更正（用户 17:0x 原话）**：「上游已经到 7.0」是**打错字**，真实口径 = 「**跟上上游最新即可**」⇒ 不追「7.0」这个字面对象，只核「最新代次 = ?」。
> 依据 = `reports/cellnet-timeout-r87-20261212.md`、`reports/droidloom-cam-sensor-feasibility-r87-20261212.md` §2.1、
> `TASKS/HUMAN.md` H48/H49/H50、`reports/g2-func-r87-20261212.md`。
> 设备写**本轮已放行**（H49/H50），但仍按纪律：整笔持 `scripts/device-lock.sh`、先备份、可回滚、判据可复跑。

## lane 表

| lane | 角色 | 写面（互斥） | gate | 依赖 | 资源 |
|---|---|---|---|---|---|
| **D 设备落位（H49+H50 串行，同一 worker）** | worker | 设备侧 `/usr/local/sbin/droidloom-cell-net.sh`(+`.bak`)、相机桩（`/usr/local/bin/…` 或 `/usr/libexec/…` + `/etc/dbus-1/system.d/*.conf` + 一个 systemd unit）、`out/h50-camera-stub-r88/**`、`reports/h49-h50-land-r88-20261212.md` | H49：设备件 sha = 主机件 `e97a7bcc…`，`bash -n` 通过，旧件留 `.bak`；H50：cell `dumpsys media.camera` 的 `Number of camera devices:` **0→1** + provider 段 `0 devices→1 devices`；**阴性对照** = 桩停掉/移除后回 0 | 设备在线 + 已放行 | 设备 30–45 min 串行 |
| **U H48 口径更新（主机侧）** | researcher | `reports/h48-upstream-refresh-r88-20261212.md`、`TASKS/HUMAN.md` H48 段、`TASKS/next/T110.md` 的现查读数行、`scripts/droidloom-*-upgrade.sh` 的 release 常量（若上游确有新代次） | 「上游已经到 7.0」必须**落到可核对象**：droidloom releases/tags/base 资产 / Linux tag / vk registry 四路现查，逐路给读数和结论；**取不到就写「四路都没有 7.0，最大 = X」**，不许顺着猜测写 | 网络只读（gh/git ls-remote） | 轻（≤60 请求） |

## 验收口径

- **D**：两条都得有「改前读数 → 落位 → 改后读数 → 回滚手段」四段；H50 必须给「桩为什么必须在 `droidloom.service` 之前/重启后重枚举」的时序证据；**不得**改 `boot_b`、不改 cell 数据、不装 APK。
- **U**：H48 原文里的「64 / base 49 / T110 #8#9」全部用现查读数重述；若上游确无 7.0，明写「用户口径未落到对象」并把候选清单列出（这就是下一轮要问的一句）。
- 收口：`check-doctor` FAIL=0、`shipcheck` FAIL=0（WARN 归类）、工作区 clean、已推 `github/main`。

## 不派（本轮）

- Play Integrity（用户「暂不做」）：N5/T113 复跑继续挂起，只在台账写明口径变更。
- `versions/**` 大表、`INDEX.md`：L0 收口时写。
- 任何 droidloom 升级上机（H48 仍待裁；U 只更新口径与备料）。
