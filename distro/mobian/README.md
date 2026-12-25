# distro/mobian/ — Mobian 下游打包与上游协作备料

> 2026-12-25 从 `kernel/build/patches/distro/`、`kernel/*/patches/(distro|local)/mobian-*`、
> `kernel/audio/drafts/mobian-ci-20261203/` 与 `device/patches/droid-juicer-elden-20261203/`
> 收拢到 `distro/mobian/`；旧路径文档/归档按同名目录等价理解。

## 目录

- `mobian-sm8750-7.3-20261210/`：7.3 线 Mobian 内核 debian 打包脚手架 + 11 枚 quilt
  （`debian/patches/sm8750/0001..0011`，原先按子系统散在 kernel 各目录，现已合回同一棵）。
- `mobian-sm8750-7.2-retired-20261212/`：7.2.15 退役快照（5 枚 patch + build-deb/pack-serial 脚本）。
- `mobian-20261121/` `mobian-20261123/` `mobian-20261124/`：droid-juicer / mobian-recipes 备料与 MR 文本
  （`mobian-recipes-elden-mr2/gate.sh` 为本地静态门）。
- `mobian-20261129-lts/`：LTS 路线 MR 备料（evidence / mr-description）。
- `mobian-ci-20261203/`：salsa fork CI/打包面小修（`debian/watch` 补丁、README、salsa-ci issue 草稿）。
- `droid-juicer-elden-20261203/`：`mobian1/droid-juicer !46` 合流定稿（`lenovo,elden.toml`）。
