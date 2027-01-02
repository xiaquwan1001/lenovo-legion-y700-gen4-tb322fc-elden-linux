# phoc #438 预算化输出过渡动画系列（2027-01-02）

- 上游基线：`World/Phosh/phoc` `main` `0aea1d6de7aa344540e692b3a0e7196f1c5ea957`（含 `0001` = 已 rebase 到 `0aea1d6d` 的正式 MR `!838` `b964a1d36fcc`）
- 上游讨论：[phoc#438](https://gitlab.gnome.org/World/Phosh/phoc/-/issues/438)（2027-01-02 回帖 note `2981682`） · [!838](https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/838)
- 工作树复用：`/tmp/phoc-838-rework-20261226`（分支 `t136-transition-budget-20270102`，HEAD `82c5466`）

## 相对 2026-12-17 旧稿的整理项

1. **基线更新**：从旧 `51808950fc` rebase 到当前 `main` `0aea1d6d` + 已 rebase 的 `!838` (`b964a1d3`) + 清理后的 `0002b`。
2. **`0006` 合入 `0005`**：按原规划把预算控制合并进动画补丁 `0005`，并做三处收口：
   - 抽出纯函数 `phoc_output_transition_budget_ms (guint configured_ms, gint64 frozen_us)`（`src/output.{c,h}`），明确 `0` 关闭、`<400 ms` 保持配置、`400–999 ms` 封顶 `150 ms`（对齐上游 `phoc_output_lower_shield(..., 150)`）、`≥1000 ms`（含 3 s 事务超时）跳过淡出，使用 64 位微秒算术。
   - 修复 `output_manager_apply_config()` 多输出循环里 `ok &= wlr_output_commit_state(); if (!ok)` 会因前一个输出失败而误清当前输出过渡的问题（改为只检查本输出的 `committed`）。
   - 新增上游风格 GLib 单元测试 `tests/test-output-transition.c`（5 项子测试：disabled / fast-freeze / slow-cap / skip / GSettings schema `mobi.phosh.phoc` `output-transition-duration` 默认 200 与 0/150 读写）。
3. **DCO 边界**：`0001`–`0004` 沿用既有补丁提交；新改写并合并的 `0005` 仅标 `Assisted-by: pi coding agent (LLM)`，不代签 `Signed-off-by`，待发布前由本人核对。

## 补丁序列（5 枚）

| # | 文件 | 说明 |
|---|---|---|
| 0001 | `0001-layout-transaction-Track-layout-transactions-per-out.patch` | 对应 `!838` (`b964a1d3`) |
| 0002 | `0002-layout-transaction-Do-not-wait-for-configures-that-n.patch` | 后续 MR 备料（`0002b`） |
| 0003 | `0003-layer-shell-effects-Keep-folded-drag-surfaces-folded.patch` | 折叠 drag surface 尺寸变化同步 folded margin |
| 0004 | `0004-output-Freeze-last-frame-instead-of-raising-shield-o.patch` | 事务期冻结上一帧替代黑盾牌 |
| 0005 | `0005-output-Add-budgeted-output-transition-animation.patch` | 预算化交叉淡出 + GSetting + 单元测试 `test-output-transition` |

## 本地离线验证（2027-01-02）

- 风格与补丁卫生：`tools/check-indent .` rc=0；`git diff --check` rc=0；干净 `0aea1d6d` 逐枚 `git apply --check` 5/5 rc=0。
- arm64 chroot 静态内嵌 wlroots 0.20.2 构建（`-Dbuildtype=release -Dembed-wlroots=enabled -Dwlroots:default_library=static -Dwlroots:renderers=gles2 -Dxwayland=disabled`）：
  - **过渡预算件**（`82c5466`，`-Dtests=true`）：**823/823 targets PASS**；`meson test` 4/4 PASS（`settings` 0.06 s、`utils` 0.07 s、`output-transition` 0.09 s [5/5 子测试]、`outputs-states` 0.11 s）；`readelf -d` 无 `libwlroots` NEEDED、无 RUNPATH。
  - **基线黑盾牌件**（`8a232c5` = `0aea1d6d + 0001 + 0002b`，`-Dtests=false`）：**711/711 targets PASS**。
- 预备产物目录（不入 Git）：`device/out/phoc-438-ab-prep-20270102/`
  - `phoc-baseline-shield-arm64` (`bcf8fcfdf34f5839…`)
  - `phoc-transition-budget-arm64` (`57e800705d066e11…`)
  - `gschemas.compiled` (`8023a80f08aff5ac…`) + `mobi.phosh.phoc.gschema.xml` (`a6bc193cd7250a72…`)

## 真机三臂（四档）对照结果（2027-01-02 已完成，`t-20270102-bbc6a5`）

完整数据与日志见 [phoc-438-budget-ab-20270102.md](../../reports/phoc-438-budget-ab-20270102.md) 与 [phoc-438-ab-20270102-data/](../../reports/phoc-438-ab-20270102-data/)：

- 四档（A/B/C1/C2）× 三场景（锁屏 + 解锁前台 `foot` + 解锁前台 `firefox`，各 11 次旋转）+ 5 组 `phoc-layer-stall`（`550/1200/never`）按[汇总](../../reports/phoc-438-ab-20270102-data/summary.csv)计主对照 132 次、预算 20 次，含另存的首轮共 251 次，0 crash/assertion/GPU reset：
  - **黑帧**：A 录得 **779 帧纯黑**（`min mean=0.0`），B / C1 / C2 全部 **0 黑帧**。
  - **竖↔横净增**：C1（150 ms）事务后尾段比 A 快 **18.3–65.9 ms**（Stevia 3 s 超时自动跳过快 **90.1 ms**）；C2（200 ms）在无封顶场景略慢（`firefox_fg +12.2 ms`）且锁屏 3/6 轮自然封顶到 150 ms。
  - **预算路径**：`C2_stall550` 4/4 封顶 150 ms、`C1/C2_stall1200` 8/8 跳过、`C2_stallnever` 4/4 超时跳过 + `C1/C2_foot_fg` 6/6 真实 Stevia 超时跳过（均附 journal `g_debug` 读数）。
- **默认值定稿**：推荐上游 MR 默认采用 **`150 ms`**（对齐上游 `PHOC_ANIM_DURATION_SHIELD_MS = 150`，保持 `≥400 ms` 封顶 150 ms 与 `≥1000 ms` 跳过逻辑以保护自定义大时长用户；待 `!838` 落地后提 MR 前将 `0005` schema 默认值与单测由 `200` 改为 `150` 并重跑 `meson test`）。

| 档位 | 二进制 | `output-transition-duration` | 预期行为 |
|---|---|---|---|
| A（上游基线） | `phoc-baseline-shield-arm64` | N/A | 事务期黑盾牌 + 结束后 150 ms `lower_shield` 淡出（`T_txn + 150 ms`） |
| B（纯冻结） | `phoc-transition-budget-arm64` | `0` | 事务期冻结上一帧 + 结束后 0 ms 直切新布局 |
| C1（零增量淡出，**定稿推荐**） | `phoc-transition-budget-arm64` | `150` | 事务期冻结 + 150 ms 交叉淡出（≥1000 ms 跳过） |
| C2（原型预算淡出） | `phoc-transition-budget-arm64` | `200` | 事务期冻结 + <400 ms 用 200 ms、400–999 ms 封顶 150 ms、≥1000 ms 跳过 |

部署与回滚约束：通过 `phosh/scripts/phoc-install.sh`（`dpkg-divert` + `apt-mark hold`）切换二进制；临时把 `mobi.phosh.phoc.gschema.xml` 装入 schema 目录并 `glib-compile-schemas`（或在 `GSETTINGS_SCHEMA_DIR` 下测完还原原 XML 并重编）；测试完毕恢复原 `/usr/bin/phoc` 与原 schema。
