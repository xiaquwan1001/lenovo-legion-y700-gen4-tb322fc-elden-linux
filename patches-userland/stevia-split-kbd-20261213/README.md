# stevia 分栏（split）几何 — 补丁目录 2026-12-13

**报告 = `reports/stevia-split-kbd-20261213.md`**（实现、构建、部署、上机读数都在那一份；本 README 只放操作面）。

## 文件

| 文件 | 说明 |
|---|---|
| `0001-osk-widget-split-two-thumb-layouts.patch` | 5 文件：`pos-osk-widget.c`（split 几何 + 逐行错落 + `null` 分界 / `@marker@` 功能键 + 命中）/ `pos-input-surface.c`（每布局追加 split 变体）/ `layouts/us-split.json`（新：4 层 × 4 行、中间键两侧各一份）/ `gresources.xml` + `layouts/meson.build`（登记） |

## 基线与门禁

- 基线 = `/home/xuqianhui/elden-cache/wt/stevia-rebase-20261202`（v0.59.0 + 13 枚本地补丁，`HEAD=810aba7`）。
- `git apply --check` 干净；对「预编辑快照」apply 后与该工作树**逐字节相同**（2026-12-13 实测）。
- 静态门（不碰设备）：`python3 scripts/check-split-kbd-geometry.py --layout <树>/src/layouts/us-split.json --src <树>/src/pos-osk-widget.c --measured 240 --selftest` ⇒ rc=0、13 个负控制全红。

## 构建

```console
$ ninja -C ~/elden-cache/wt/stevia-rebase-20261202/_b-059-rebase -j26
$ sha256sum _b-059-rebase/src/phosh-osk-stevia
```

产物台账：`out/stevia-split-20261213/phosh-osk-stevia.v2`（sha256 `66d22dcc…a3e`，2 299 616 B，not stripped；v1 件 `phosh-osk-stevia` = `2e3ef4f0…c77a` 留档）。

**v2 几何（用户 2026-12-13 裁决后）**：`stagger=[0,0.5,0,0]`（a 行内缩 0.5 键，左右镜像）、`g`/`v`/`&`/`;` 分界线两侧各一枚、
空格两枚 2u 贴簇内缘；布局文件写全 4 行（`null` = 簇分界，`@menu@/@symbols@/@shift@/@backspace@/@enter@/@space@/@space2@` = 功能键标记）。
**开关 = 布局菜单两项**（`English (US)` / `English (US) (Split)`），不自动切。

## 部署 / 回滚（设备）

```console
$ scripts/device-ctl put out/stevia-split-20261213/phosh-osk-stevia /tmp/x --mode 755
$ scripts/device-ctl ssh 'install -m755 /tmp/x /usr/bin/phosh-osk-stevia'
$ scripts/device-ctl ssh 'systemctl --user -M xuqianhui1001@.host restart mobi.phosh.OSK'
# 回滚：
$ scripts/device-ctl put out/stevia-split-20261213/phosh-osk-stevia.pre-split /tmp/y --mode 755   # sha 55a7aba7…792c
```

`dpkg-divert`（`elden-stevia-059-override` → `.dpkg-dist`）与 `apt-mark hold phosh-osk-stevia` 均在位，apt 不会静默冲掉自编件。

**选中 split**：布局菜单第 2 项 `English (US) (Split)`；本仓没有 gschema 开关（见报告 §5 §9.1 未决）。
