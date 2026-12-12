# PLAN — 第八十九轮（2026-12-12，三句放行后：droidloom 64 升级 / #119 评论投递 / 传感器立项）

> 用户 2026-12-12 17:5x 三句：**「可以发」**（droidloom #119 评论）/ **「升级」**（droidloom 64）/ **「可以立项」**（传感器面）。
> 依据 = `reports/h48-upstream-refresh-r88-20261212.md`（最新 = 64）、`reports/droidloom-64-prep-20261212.md`、
> `reports/h49-h50-land-r88-20261212.md`（升级前基线 = r87 五项 + 相机 1 台）、
> `reports/droidloom-cam-sensor-feasibility-r87-20261212.md` §2.2（传感器判词）、
> `patches-userland/droidloom-camera-stub-20261212/UPSTREAM-NOTE.md`（#119 草稿）。

## lane 表

| lane | 角色 | 写面（互斥） | gate | 依赖 | 资源 |
|---|---|---|---|---|---|
| **D 64 升级（设备）** | worker | 设备侧 droidloom 全链（61→64）+ `out/droidloom-64-r89/**` + `reports/droidloom-64-land-r89-20261212.md` | 判据三态：`droidloomctl status` → `Android is ready`；`adb` 在 `10.177.0.2:5555`；`systemctl --failed`=0；**升级后五项基线复取**（framework 服务数 / `am start -W` 的 Status+TotalTime / DRM 三处 / 相机设备数 / 传感器）；**失败即自动回滚**（脚本 rc=1）+ 回滚后核三件 sha | 设备在线、已放行 | 设备 30–45 min 串行 |
| **P #119 评论（上游写）** | worker | `out/droidloom-119/**` + `reports/droidloom-119-comment-r89-20261212.md` + `patches-userland/droidloom-camera-stub-20261212/SENT.md` | 发前查重（评论数仍 0）→ 发 → 回读逐字相等（comment id/URL/body sha）→ 记 SENT；**不夹带本机路径/机型**；AI 披露行在位 | 无 | 轻 |
| **S 传感器立项（主机）** | researcher | `TASKS/next/T131.md`（新）、`reports/droidloom-sensors-project-r89-20261212.md`、`patches-userland/droidloom-sensors-*/`（空壳/提纲可） | 立项件必须含：缺口三段（HAL/broker 端点/supervisor 白名单）、判据（`devInitCheck: 0` → 空列；再 accel 有数）、**gyro/compass 无数据源**的诚实边界、上游化动作（issue/PR 面）与不做的部分；**零设备写** | 无 | 轻 |

## 验收口径

- **D**：① 升级前后各存一份五项基线读数；② 失败必须真回滚（贴 rc 与回滚后读数）；③ 相机桩在 `Before=droidloomd.service` 就位 ⇒ 升级后设备数应仍为 **1**（若不成立写清原因，别猜）。
- **P**：外发内容与草稿逐字一致（除必要的读回差异）；不在评论里贴本机私有路径/产品名；发完立刻报备（本报告即报备）。
- **S**：立项 ≠ 开工；只出范围/判据/风险/上游化路径与「不建议现在做」的边界。
- 收口：`check-doctor` FAIL=0、`shipcheck` FAIL=0（WARN 归类）、工作区 clean、已推 `github/main`。

## 不派（本轮）

- 真正的传感器实现（立项后单独排期）、Waydroid 转正、PI 复跑（用户裁「暂不做」）。
- `versions/**` 大表、`INDEX.md`：L0 收口时写。
