# #852 droidloom 升级只换文件不合并 `cell.json` 的 `android_file_overrides` ⇒ 新版 recipe 的新覆盖项永远装不上（表现 = 加载期 CANNOT LINK / 进程不起）

- **日期**：2026-12-06（第三十三轮；`reports/droidloom-b2a-recipe-override-r33-20261206.md`）
- **现场**：升到 61 后 `surfaceflinger` 每 5 s `F linker: CANNOT LINK EXECUTABLE … cannot locate symbol …writeLaneGrant…`，而 61 的 `runtime/lib64/libgui.so` 明明定义了它。

## 结论

`droidloom-supervisor` 在 cell 启动、`pivot_root` 之前逐条把 `cell.json` 的 `android_file_overrides[]`
做「只读可执行文件 bind」（`development.rs:188` 校验、`:831` 绑定、`:1156` 函数本体、`:861` 要求目标在 base 分区**已存在**；
`linux_plan.rs:529` 同语义）。⇒ **这条通路是数据，不是代码**。

`cell.json` 由 `droidloom-package-helper setup` **按发布包的 `packaging/cell-spec-*.json` 生成**，之后不再自动更新；
我们的 `droidloom-{54,55,57,58,59,61}-upgrade.sh` 只 `cp` 文件 + 换 `package.json`，**从不重新生成/合并 `cell.json`**。

现查（61 recipe vs 设备）：漏 **2 条** —— `bin/installd`、`lib64/libgui.so`（61 的 `packaging/cell-spec-arm64.json:171-172` 本来就有）。

## 判据 / 机检

```sh
# 只读，跑在设备上（物料 = 新版本源码树的 packaging/cell-spec-<arch>.json）
sh scripts/droidloom-cell-override.sh --diff-recipe /tmp/r33/cell-spec-arm64.json
#   0 = 无差异；1 = 有漏项（逐条列出）；3 = 前置缺件
# 合并（自带备份 + 重启 + 就绪判据 + boot_id 守卫 + 失败自动回滚）
sh scripts/droidloom-cell-override.sh --apply --from-recipe /tmp/r33/cell-spec-arm64.json
```

## 静态门（check-doctor §48，2026-12-06 起）

`scripts/doctor/48-cell-overrides.sh`（全量档）守 4 条：① 门接线在位；② `droidloom-61-upgrade.sh` 的 apply 流程
**既定义也调用** `merge_cell_overrides`；③ 工具实现 `--merge-recipe` / `--diff-recipe` 且 `--selftest` 真跑通过；
④ 反作弊：把 apply 里的调用摘掉 ⇒ ② 必须判红。⇒ 以后再有人「只换文件不合并」，check-doctor 直接红。

升级脚本侧接线（已落）：`merge_cell_overrides()` 在 `install_new` 之后、`start_all` 之前调用，
recipe 找 `$PKG_DIR/cell-spec-arm64.json`（或 `cell-spec-$(uname -m).json`）；缺件只 WARN（缺覆盖项会被「cell 起不来 → 自动回滚」兜住），
`CELL_OVERRIDE=0` 可关（A/B 测量）。该脚本自检 11/11（新增用例 `cell_override_merge`）。

## 机制自证（55 态，零风险）

把 61 的 `libgui.so` 放进 55 的 `runtime/lib64`（x9 已证无害）+ 一条覆盖项 ⇒
cell 内 `/proc/<init>/root/system/lib64/libgui.so` 的 sha256 与源件**完全一致**（`5045d33d…`）、
`writeLaneGrant` 定义数 1、`Android is ready`；回滚后 `cell.json` md5 复原、`boot_id` 未变。

## 可复用口径

- 看到「加载期找不到符号、但库就在 runtime 里」先查 **`cell.json` 覆盖项有没有这条**，别先怀疑代码或 linker 配置。
- 升级脚本的验收要包含 `--diff-recipe` 退出码；**`--from-recipe` 才是升级路径的正解**（不要手抄一条覆盖项）。
