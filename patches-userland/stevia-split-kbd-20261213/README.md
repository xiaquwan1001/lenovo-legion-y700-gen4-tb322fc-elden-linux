# stevia 分栏（split）几何 — 补丁目录 2026-12-13

**报告 = `reports/stevia-split-kbd-20261213.md`**（实现、构建、部署、上机读数都在那一份；本 README 只放操作面）。

## 文件

| 文件 | 说明 |
|---|---|
| `0001-osk-widget-split-two-thumb-layouts.patch` | 5 文件：`pos-osk-widget.c`（split 几何 + 命中）/ `pos-input-surface.c`（每布局追加 split 变体）/ `layouts/us-split.json`（新）/ `gresources.xml` + `layouts/meson.build`（登记） |

## 基线与门禁

- 基线 = `/home/xuqianhui/elden-cache/wt/stevia-rebase-20261202`（v0.59.0 + 13 枚本地补丁，`HEAD=810aba7`）。
- `git apply --check` 干净；对「预编辑快照」apply 后与该工作树**逐字节相同**（2026-12-13 实测）。
- 静态门（不碰设备）：`python3 scripts/check-split-kbd-geometry.py --layout <树>/src/layouts/us-split.json --src <树>/src/pos-osk-widget.c --measured 240 --selftest` ⇒ rc=0、13 个负控制全红。

## 构建

```console
$ ninja -C ~/elden-cache/wt/stevia-rebase-20261202/_b-059-rebase -j26
$ sha256sum _b-059-rebase/src/phosh-osk-stevia
```

产物台账：`out/stevia-split-20261213/phosh-osk-stevia`（sha256 `2e3ef4f0…c77a`，2 299 032 B，not stripped）。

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
