# stevia T118(4b)「隐藏键盘区、只保留候选栏」（第七十二轮 lane I，2026-12-10）

> 基线 = 上一层补丁集 `../stevia-t116-t117-r72/`（v0.59.0 + 01–13 + 14/15），
> 源树 `/home/xuqianhui/elden-cache/wt/stevia-rebase-20261202`。
> 定因来源 = `reports/ux-ime-line-r72-20261210.md` §②4b（`PosCompletionBar` 与 `deck` 是同一 layer surface 的两个兄弟；
> exclusive-zone 跟 `height` 走），本轮逐行重核，行号以 `reports/stevia-candidate-only-r72-20261210.md` 为准。

| # | 补丁 | 改什么 | 行数 | 证据 |
|---|---|---|---|---|
| 16 | `16-0015-gschema-candidate-bar-only.patch` | 新增 `mobi.phosh.osk candidate-bar-only`（`b`，**默认 `false` = 现行为**） | 12+/0− | 报告 §3.1（离线 `gsettings` 读写 + `glib-compile-schemas --strict`） |
| 17 | `17-0016-candidate-bar-only-surface.patch` | 开关打开时：`deck` 隐藏；`check_resize` 不再用键盘 `min-height` 当地板 ⇒ surface 高度 = 候选条自身高度（exclusive-zone 随之）；另加一行高度 `g_debug` 作上机判据 | 42+/1− | 报告 §3.2（宿主 x86_64 逻辑自检 8 例 `FAILURES=0`）、§3.3（需上机 5 条） |

**顺序**：16 → 17（17 的语义依赖 16 的键；文本上互不依赖，可分别 check）。

## 验证

```console
$ git apply --check 16-… && git apply 16-… && git apply --check 17-… && git apply 17-…
16 CHECK OK / 17 CHECK OK
$ diff -q src/pos-input-surface.c       <源树>/src/pos-input-surface.c
$ diff -q data/mobi.phosh.osk.gschema.xml <源树>/data/mobi.phosh.osk.gschema.xml
ROUNDTRIP-IDENTICAL

$ ninja -C <源树>/_b-059-rebase -j12      # 槽位 -j12（build-slot），rc=0
$ scripts/preinstall-soname-check.sh ../out/stevia-T118-candidate-only-r72/phosh-osk-stevia
  [ok] NEEDED 21 项全部可在设备解析
```

产物：`out/stevia-T118-candidate-only-r72/phosh-osk-stevia` =
`db19015f7bf8822ad6f66db85c883f7da85f9296fc0c6f419164f7c62c013279`（2279576 B）。
**未部署**（设备仍是 T116/T117 件 `733828df…`）；回滚面不涉及。

## 与 T116/T117 的关系

两枚补丁**不碰** `completion_wants_trailing_space()`（源树 `:483`）与 `completer_only_fills_completion_bar()`（`:2761`）：
补丁里这两个标识符出现次数 = **0/0**，改动行号区间与 14/15 两件的区间**交集 = 0 行**（报告 §4）。
