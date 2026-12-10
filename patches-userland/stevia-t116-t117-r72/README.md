# stevia T117 + T116（第七十二轮 lane E，2026-12-10）

> 基线 = 上一层补丁集 `../stevia-059-rebase-20261202/`（v0.59.0 + 01–13）。
> 两枚补丁都只碰 `src/pos-input-surface.c`，**必须按编号顺序** apply 在 01–13 之后
> （15 号的上下文含 14 号新增的两行，14 号的上下文含 03 号改过的 `"pipe"` 列表行）。
> 源树 `/home/xuqianhui/elden-cache/wt/stevia-rebase-20261202`。

| # | 补丁 | 修什么 | 行数 | 证据 |
|---|---|---|---|---|
| 14 | `14-0013-completion-trailing-space.patch` | 候选上屏的空格按「末字符是否 ASCII 字母/数字」判：英文词补全保留空格，CJK 候选不再带空格 | 25+/1− | 报告 §1.1；离线逻辑自检 `out/stevia-t116-t117-r72/t117-logic-test`（9 例 FAILURES=0） |
| 15 | `15-0014-pipe-honors-word-completion.patch` | 把 `pipe` 从 `completer_composes_by_itself()` 拆到 `completer_only_fills_completion_bar()`，使其受 `completion_enabled`（布局菜单 word 补全开关）门控；Rime 豁免保留 | 21+/1− | 报告 §1.2（含 `pos-completer-pipe.c` 组字行为取证与 hint 模式副作用） |

## 验证

```console
$ # 工作树当前件（含 01–13 的全部改动）→ 按序 apply 14、15
$ git apply --check 14-0013-… && git apply 14-0013-… \
  && git apply --check 15-0014-… && git apply 15-0014-…
14 APPLIED / 15 APPLIED；与工作树 src/pos-input-surface.c 逐字节相同（ROUNDTRIP-IDENTICAL）

$ ninja -C <源树>/_b-059-rebase -j12        # 槽位申请 -j12（build-slot），rc=0
$ scripts/preinstall-soname-check.sh out/stevia-t116-t117-r72/phosh-osk-stevia
  [ok] NEEDED 21 项全部可在设备解析
```

产物：`out/stevia-t116-t117-r72/phosh-osk-stevia` = `733828df4cc3be3dbf513cb9089d4bf41bc9e3eeb218dd7571ecf20a6803092a`（2278216 B）；
已部署到设备 `/usr/bin/phosh-osk-stevia`（divert `elden-stevia-059-override` 与 `apt-mark hold` 均在位，未破坏）。
回滚 = `install -m 0755 /usr/bin/phosh-osk-stevia.r72-bak /usr/bin/phosh-osk-stevia` + 重启 `mobi.phosh.OSK.service`（报告 §3）。
