# 回执 — r125 lane J · UNIT-PACKAGING（2026-12-17）

## 1. 结论

**PASS（主机侧，零设备动作）—— `wifi-assoc-scan-rescue` 已纳入 `packaging/elden-userland/` 生成链。**

- 按 `wifi-scan-refresh` 既有约定新增：`services.tsv` 一行（`ours`/`longrun`/`--loop`/`session-bus`+`net-manager`/log `/var/log/wifi-assoc-scan-rescue.log`/respawn 5/`multi-user.target`/enabled 1）+
  `files/usr/local/sbin/wifi-assoc-scan-rescue.sh`（与仓库 `scripts/wifi-assoc-scan-rescue.sh` 逐字节一致，sha `50724b4c…b5a8b840`）+
  `files/etc/conf.d/wifi-assoc-scan-rescue`（来自 r123 `out/wifi-p40-r123-20261217/wifi-assoc-scan-rescue.confd`，sha `c4ff730d…8990d14285`）；
  `MANIFEST.tsv` 补两行（对齐 `files/`，按 `elden-reap-session-worker.sh` 先例）。
- `render.py --check` rc=0（29 服务 / 26 默认启用）；`render.py` rc=0 → 新生成 `out/units/systemd/wifi-assoc-scan-rescue.service` +
  `out/units/openrc/wifi-assoc-scan-rescue` + `enable.tsv` +1 行；既有 24 个 unit 逐字未变。
- `verify.sh --offline` **rc=0，FAIL=0 WARN=0**（A 155 行自洽；C 新服务资产对齐；D 25+25 unit 结构 ok；E 7 条红线全 ok）。
- render 产物 systemd unit 与设备侧现役手落 unit（r123 记录 sha `a33c7c62…c8366ba0`）差异仅 3 行：
  2 行 GENERATED 头注释 + 缺 `ConditionPathExists=/usr/local/sbin/wifi-assoc-scan-rescue.sh`；其余（Description/Requires/After/
  ExecStart `--loop`/EnvironmentFile/Restart/日志 append/WantedBy）逐字一致。confd 与脚本双端同 sha（无差）。
- 设备侧未动、未 ssh/未 `sync-from-device.sh`、未部署、未改设备 unit/confd；未 commit/push；未越界写白名单外文件。
- 非阻塞发现：`tools/check-coupling.sh` rc=1 / FAIL=12，全部位于既有未触碰文件（`openrc-enable.sh`×4、`q28-watchdog.sh`×6、
  `tools/verify.sh`×2）；新增 4 件对耦合 token grep 零命中 ⇒ 本 entry 不引入回归。

## 2. 产物路径

| 类 | 路径 |
|---|---|
| 报告 | `reports/unit-packaging-r125-20261217.md` |
| 本回执 | `reports/artifacts/r125/UNIT-PACKAGING/receipt.md` |
| 日志 | `out/unit-packaging-r125-20261217/{01-render-check,02-render,03-verify-offline,04-sha-compare,05-unit-diff,06-check-coupling}.log` |
| 源表 | `packaging/elden-userland/services.tsv`（+1 行）、`packaging/elden-userland/MANIFEST.tsv`（+2 行） |
| 文件副本 | `packaging/elden-userland/files/usr/local/sbin/wifi-assoc-scan-rescue.sh`、`packaging/elden-userland/files/etc/conf.d/wifi-assoc-scan-rescue` |
| 渲染产物 | `packaging/elden-userland/out/units/systemd/wifi-assoc-scan-rescue.service`、`packaging/elden-userland/out/units/openrc/wifi-assoc-scan-rescue`、`packaging/elden-userland/out/units/enable.tsv` |

## 3. 关键数字

- 服务数：28 → **29**；默认启用：25 → **26**；渲染 unit：24 → **25 systemd + 25 openrc**
- 脚本 sha：`50724b4cd2c76e78a1f0f753d1e6991a804e9cad4bf6faa469b8b503b5a8b840`（仓库 `scripts/` = `files/` = r123 设备侧记录，`cmp` 相同，4789 B / 755）
- confd sha：`c4ff730d0ffd5f8f32220edc3c83cf727fe7f92a54ba82b7dadd6a8990d14285`（r123 staging = `files/` = r123 设备侧记录，`cmp` 相同，318 B / 644）
- unit 比对：设备手落 `a33c7c62a56d59742296fa7592af320f4c2be1420110ea53a369043dc8366ba0` vs render `3aeffa23b96d8b05ebeb876a64423212dbc14a8d47018d3c7af84c58f4341271`；diff = 3 行（GENERATED×2 + 缺 ConditionPathExists）
- `verify.sh --offline`：**FAIL=0 WARN=0**（A 155 行 / A2 双源 0 / D 25+25 / E 7 ok / F·I offline SKIP）
- `scripts/check-userland-mirror.sh --check`：rc=0，同 sha 配对 **35**（+1），白名单外漂移 0
- `check-coupling.sh`：FAIL=12（既有文件，非本 entry）；新增件命中 0
- 设备动作次数：**0**；commit/push：**0 / 0**
- 下一轮在线 verify 预告：需重部署 render 版 unit（`3aeffa23…`）或为 render 增加 ConditionPathExists 支持，否则在线 F 段该 unit 将报一条预期 drift。

## 4. 复现命令

```bash
cd /home/xuqianhui/y700-elden
cmp scripts/wifi-assoc-scan-rescue.sh packaging/elden-userland/files/usr/local/sbin/wifi-assoc-scan-rescue.sh
cmp out/wifi-p40-r123-20261217/wifi-assoc-scan-rescue.confd packaging/elden-userland/files/etc/conf.d/wifi-assoc-scan-rescue
sha256sum scripts/wifi-assoc-scan-rescue.sh packaging/elden-userland/files/usr/local/sbin/wifi-assoc-scan-rescue.sh \
          out/wifi-p40-r123-20261217/wifi-assoc-scan-rescue.confd packaging/elden-userland/files/etc/conf.d/wifi-assoc-scan-rescue \
          out/wifi-p40-r123-20261217/wifi-assoc-scan-rescue.service packaging/elden-userland/out/units/systemd/wifi-assoc-scan-rescue.service
python3 packaging/elden-userland/tools/render.py --check
python3 packaging/elden-userland/tools/render.py
bash packaging/elden-userland/tools/verify.sh --offline
bash scripts/check-userland-mirror.sh --check
diff -u out/wifi-p40-r123-20261217/wifi-assoc-scan-rescue.service packaging/elden-userland/out/units/systemd/wifi-assoc-scan-rescue.service
git status --porcelain packaging/elden-userland/
```
