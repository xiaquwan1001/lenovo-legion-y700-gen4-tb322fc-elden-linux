# #914 交叉编出来的 phosh 插件目录 = `/usr/local/lib/aarch64-linux-gnu/phosh/plugins`，而包把插件装到 `/usr/lib/phosh/plugins` ⇒ 所有插件型快捷设置/状态图标静默不生效

## 症状（2026-12-13 r92 实测）

- `gsettings set mobi.phosh.shell.plugins quick-settings "['screenshot-quick-setting']"` 写入成功、读回正确，
  但 **phosh 日志立刻打**：`phosh[…]: Custom quick setting 'screenshot-quick-setting' not found`。
- 换成**官方自带**的 id（`dark-mode-quick-setting`）报同一句 ⇒ 不是我们写的 id 错。
- **更关键**：会话启动时（11:00:04）日志里已经有 `wifi-hotspot-quick-setting` / `mobile-data-quick-setting` /
  `location-quick-setting` 三条同款报错 ⇒ **这是存量构建缺陷，不是某次改动引入**。
- `gsettings get`、`.plugin` 文件（`Id=screenshot-quick-setting`、`Types=quick-setting;`）、
  `libphosh-plugin-*.so` 全都在位，`dpkg -S` 指向 `phosh` 包、路径 `/usr/lib/phosh/plugins/`。

## 判据（一条命令就能定因）

```sh
strings /usr/libexec/phosh | grep 'phosh/plugins'
# 实测：/usr/local/lib/aarch64-linux-gnu/phosh/plugins      ← 二进制里编死的插件目录
ls /usr/lib/phosh/plugins/*.plugin | wc -l                   # 包实际装的位置（21 个）
ls /usr/local/lib/aarch64-linux-gnu/phosh/plugins            # 实测：不存在
```

⇒ 二进制按 `prefix=/usr/local` 编的，deb 按 `--prefix=/usr` 装的；两者对不上，插件管理器扫不到任何 `.plugin`。
（`PITFALLS #23` 只写了「`shared_module` → `/usr/lib/phosh/plugins` + 同名 `.plugin` 两个都要装」，
没覆盖**交叉编译 prefix 与打包 prefix 不一致**这一面。）

## 临时修（设备侧，即时可回退）

```sh
mkdir -p /usr/local/lib/aarch64-linux-gnu/phosh
ln -sfn /usr/lib/phosh/plugins /usr/local/lib/aarch64-linux-gnu/phosh/plugins
```

- **必须重启会话**才生效（插件管理器在 phosh 启动时扫描；改 gsettings 只会再触发一次同样失败的查找）。
- 回退 = `rm /usr/local/lib/aarch64-linux-gnu/phosh/plugins`（空目录可一并 `rmdir`）。

## 正解（打包侧，尚未做）

- 重编 phosh 时让二进制与安装目录一致：`meson setup --prefix=/usr --libdir=lib/aarch64-linux-gnu`
  （或按 Debian 惯例 `--libdir=lib/<multiarch>`），使编译期插件目录 = `/usr/lib/<multiarch>/phosh/plugins`，
  并把包内插件路径同步成同一处；**两侧只能有一个真源**。
- 复核判据：重打包后 `strings /usr/libexec/phosh | grep 'phosh/plugins'` 必须等于 `dpkg -L phosh | grep '\.plugin$'`
  的目录（写进打包 verify 的 A 段，像 `verify.sh` 对 `MANIFEST.tsv` 那样机检）。
- 在正解落地前，`packaging/elden-userland` 侧可以带一条安装钩子建同样的 symlink（当前**没有**做，避免与将来的正解打架）。

## 为什么会拖到现在

插件型快捷设置在我们这块板上从来没人用过（`quick-settings` 一直是 `@as []`），
所以「日志早就报 not found」这件事没人看见；直到 T132 想开截图磁贴才暴露。
教训：**新增一个用户可见功能前，先看这类"一直在报但没人读"的日志**（`journalctl -b -t phosh | grep -i plugin`）。
