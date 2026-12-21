# droidloom/ — droidloom 安卓容器（G2 主路线）

- `patches/` `drafts/`：容器侧补丁与备料。
- `scripts/`：升级/部署/验证脚本。
- `pitfalls/sessions/`：容器踩坑；`reports/`：验收与取证报告；`archive/`：归档。
- `external/`（本地不入库，已加 `.gitignore`）：原 `~/` 下散落的 droidloom 资产收束处
  - `dl-droidloom-51/` `dl-droidloom-52/` `dl-droidloom-67/` `dl58/`：历代发行包/解包
  - `downloads/droidloom-image-0.1.0-59-aarch64.pkg.tar.zst`：原 `~/下载/`
  - `src/droidloom/`：上游源码检出（原 `~/src/droidloom`，`DROIDLOOM_SOURCE` 默认值已同步）
  - `projects/armlinux-droidloom/`：`armlinux-droidloom` 独立仓本地检出（原 `~/projects/armlinux-droidloom`）
