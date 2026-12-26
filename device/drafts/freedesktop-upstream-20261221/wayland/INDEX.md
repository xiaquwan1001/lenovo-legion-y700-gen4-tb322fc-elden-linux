# wayland（`wayland/wayland`）

## 现状（2026-12-21）

- 上游：<https://gitlab.freedesktop.org/wayland/wayland>。
- 本地克隆 `~/src/wayland-1.26.0`：`git status` 干净，HEAD `87cc8a8`（tag `1.26.0`，2026-07-16），无本地分支/无修改。
- 用途仅为构建 `wayland-scanner 1.26.0` 到 `~/local/wayland-1.26.0`（用于 wayland-protocols 新协议 `--strict` 五模式与上游测试门验证，见 `phosh/ux/nav-343/reports/wayland-343-scanner-upgrade-20261220.md`）。

## 改动分类 / 是否可投

- **无本地改动**（没有针对 `wayland/wayland` 的补丁/补丁草稿）⇒ 无可投内容。

## 证据指针

- `phosh/ux/nav-343/reports/wayland-343-scanner-upgrade-20261220.md` §1（clone/构建命令、HEAD、tag）
- `../EVIDENCE/readonly-checks-20261221.md`（本轮 `git status`/`git log` 复核）
