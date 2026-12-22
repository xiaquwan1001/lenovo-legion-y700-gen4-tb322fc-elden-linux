---
status: active
verified_at: 2026-12-22
review_after: 2027-03-22
source_commit: 8d21806c5004e11819871cf4b13851b5a523c64e
---
# armlinux-phosh — TRAJECTORY（方向 / 判据 / 未决）

> 本文只保留方向决策、判据与未决；提交/文件/报告计数与阶段流水不入本文，统一用 `git log` / `git ls-files` 现场生成。
> 旧版流水可从 git 历史复核：`git log -p -- TRAJECTORY.md`。

## 1. 方向与边界

- 通用 ARM Linux 上游跟进仓：Phosh / Phoc / Stevia / Gmobile / Phosh Mobile Settings / Wayland protocols + 桌面会话辅助脚本。
- 不含中文输入法栈（独立仓 `armlinux-ime`）、设备 gsettings/dconf/服务清单、设备 gmobile profile、机型特例。
- 设备 profile 与真机证据留源仓（见 `MIGRATION.md` 与 `README.md` 边界节）。

## 2. 关键决策与路线

1. **显示栈换代方式**：phoc 0.58+syncobj → 0.59 用 `dpkg-divert` + `apt-mark hold` 钉住；实证 phoc 0.59 单件不成立，需与 phosh 同批升级。
2. **升级策略收敛**：不全量更新（A 案 66 删阻断），改为 gmobile/stevia 选升 + 补丁投 main。
3. **上游优先 vs 下游改动**：记录用户裁决「停止下游改动」，上游 hover 判据与我们的 activate 重显链判据入库；H41 复核作废后两枚补丁降回上一基线。
4. **排障/投递自动化**：设备操作统一到 `device-ctl`，后续 `ux-capture`、`a11y-click` 等均接此入口。
5. **仓库通用化与红线**：从大仓拆出通用仓并冻结红线基线；ratchet 只允许减、不允许新增路径/新增行；历史 reports 与设备侧安装名走 allowlist。

## 3. 判据与红线

- 通用代码/文档不写产品/机型特例：`python3 tools/redline-check.py` 必须 rc=0（基线见 `tools/redline-allowlist.tsv`，只减不增）。
- 上游投递前按 upstream 贡献门禁自查；每条论断附可复现证据（报告/补丁/命令），不以“曾做到”代替判据闭环。
- 轨迹时效：`python3 tools/trajectory-check.py`（front-matter 必填/active 过期），`--selftest` 阴性样本必红。

## 4. 未决与后续

- phoc T136 旋转过渡：issue #438 / draft 补丁序列仍处上游化准备；MR !830 已提，!838 现查。
- phosh !1563（GTK4 移植）：两轮重基 + layer-shell 根因修复 + 插件端口 + 设备实测已完成，尚未 push/上游收口；T115 二阶遗留 `dpkg -V` 漂移追踪（`.deb` 重打）。
- stevia：MR !350 设计提案已发，等待上游反馈；分栏键盘 D5/D6 已上机 PASS。
- wayland-protocols：`wp_navigation_intent_v1` XML 草案与 #343 回帖已备，未投/未收口。
- pms：#26「标记为自适应」已实现并 C1–C6 PASS，后续跟随上游评审。
- 红线清理：按 ratchet 逐步收紧 allowlist，优先脚本硬编码本机路径与可参数化缓存/槽位标签；历史 reports、patch From/Origin 元数据与设备侧安装名不动。

## 5. 时间线入口与证据指针

- 完整提交史：`git log --reverse --date=short --pretty='%h %ad %s'`；文件级改动：`git log --reverse --stat`。
- 迁移 provenance：`MIGRATION.md`、`README.md`（tag 名见 `MIGRATION.md`）。
- 各组件报告：`reports/phoc-*`、`reports/phosh-*`、`reports/stevia-*`、`reports/gmobile-*`、`reports/pms-*`、`reports/gesture-*`、`reports/wayland-protocols-*`、`reports/ux-*`。
- 补丁与构建说明：`patches-userland/<组件>-*/README.md`、`patches-userland/upstream/`。
- 检查入口：`python3 tools/redline-check.py`；`python3 tools/trajectory-check.py`（`--selftest`）。
