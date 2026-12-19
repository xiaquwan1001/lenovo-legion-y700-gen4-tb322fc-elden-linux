# mobian-ci-20261203 — 我方 salsa fork 的 CI/打包面小修（未推）

来源 = `archive/20261219-reports-old/mobian-ci-failure-20261203.md`（2026-12-03 lane 定因）与父代理实测。

| 件 | 内容 | 判据 |
|---|---|---|
| `0001-debian-watch-v7.x.patch` | `debian/watch` 的目录段 `v6.x` → `v7.x`（版本正则已抓 `7.2`，目录段还指 6.x ⇒ uscan 永远拿不到 7.x tarball） | `uscan --report` 能列出 7.2.x；补丁可 `git apply` 到 `mobian-sm8750-7.2` |

原始文件来自 salsa API（匿名可读）：`GET /projects/xuqianhui%2Fqcom-linux/repository/files/debian%2Fwatch/raw?ref=mobian-sm8750-7.2` = 200，130 B。

## 未推的原因

本机**没有 salsa.debian.org 的凭据**（`secret-tool lookup host salsa.debian.org` rc=1；`git credential fill` 无返回；`~/.config/pi-auto/tokens.env` 只有 `GITLAB_TOKEN`/`GH_TOKEN`）。
⇒ 需要用户给一把 salsa PAT（放进 `~/.config/pi-auto/tokens.env`，形如 `SALSA_TOKEN=`，0600），或由用户手动做三件（见 `archive/20261219-reports-old/mobian-ci-actions-20261203.md` §2）。
