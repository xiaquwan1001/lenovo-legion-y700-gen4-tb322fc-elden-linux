# #856 升级物料清单漏了 recipe：`cell-spec-*.json` 不在任何发布包里，靠人手拷 ⇒ 覆盖项那条修复等于没落地

- **日期**：2026-12-06（第三十四轮；`reports/droidloom-r34-61-first-run-20261206.md`）
- **现场**：第三十三轮把「合并 recipe 覆盖项」接进了 `droidloom-61-upgrade.sh`，报告里留一句「recipe 物料要进物料清单」。

## 结论

**recipe 只存在于源码树**：`build/droidloom-61-src/packaging/cell-spec-arm64.json`（53 条 `android_file_overrides`）。
发布包两件都不带它：

```sh
tar --zstd -tf droidloom-runtime-0.1.0-61-aarch64.pkg.tar.zst | grep -cE 'cell-spec|packaging'   # 0（678 条）
tar --zstd -tf droidloom-image-0.1.0-61-aarch64.pkg.tar.zst   | grep -cE 'cell-spec|packaging'   # 0（305 条）
```

而升级脚本 `merge_cell_overrides()` 的输入只有两个来源：`CELL_RECIPE` 或 `$PKG_DIR/cell-spec-<arch>.json`。
**缺件只 WARN**（判据 1 兜底）⇒ 手拷漏了不会红，只会让 61 档再犯一次 b2a（`libgui.so`/`installd` 覆盖项装不上）。

⇒ 修复必须把 recipe 与 host-bins 一样当**物料**：唯一入口 = `scripts/droidloom-61-stage.sh`。

## 判据 / 机检

```sh
scripts/droidloom-61-stage.sh --check     # 包 sha（GitHub digest 逐字）/ host-bins SHA256SUMS / recipe 结构（53 条，必须含 b2a 两条）/ 工具 --selftest
scripts/droidloom-61-stage.sh --mirror    # 落 out/droidloom-61/stage/{recipe,工具,MANIFEST.txt}（重启不丢）
scripts/droidloom-61-stage.sh --push      # 下发 /tmp/droidloom-61（含 recipe）+ /tmp/{升级脚本,合并工具}，逐件 sha + 设备侧解包复核
scripts/droidloom-61-stage.sh --selftest  # 零设备：recipe 缺 / 缺 b2a 两条 / host-bins 被改 三条负路 + 正路
```

check-doctor §48 A5：物料脚本必须存在、`--selftest` 通过、且「`RECIPE=/nonexistent` ⇒ `--check` 判红」（证明 recipe 是硬要求）。

## 附带事实（同一轮踩到的）

- **`/tmp` 是 tmpfs**：设备一复位，物料目录、升级脚本、合并工具全丢 ⇒ 回滚脚本都没了。窗口必须把
  `/tmp/droidloom-61-upgrade.sh`、`/tmp/droidloom-cell-override.sh`、recipe 各 `cp -a` 到 `/root/<lane>/` 并 `sync`。
- **仓内 `packaging/debian/.work/payload49/base/…/images/*.img` 是 48 MiB 截断副本**（erofs 头可读、`/system/bin` 目录在 EOF 外），
  `debugfs` 打不开、也不能当 base-49 取证源。要取 base-49 的 `/system/bin/*`，用
  `~/下载/droidloom-base-0.1.0-49-aarch64.pkg.tar.zst` 解出来的 959 MB 原件 + `dump.erofs --cat`（见 `out/droidloom-r34-20261206/installd-impact.md` §0）。
