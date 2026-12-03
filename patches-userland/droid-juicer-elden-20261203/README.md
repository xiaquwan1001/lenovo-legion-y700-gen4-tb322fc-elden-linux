# droid-juicer `lenovo,elden.toml`（2026-12-03）

上游面：`mobian1/droid-juicer`（gitlab.com）。**本目录只是待投备件，未 push、未开 MR。**

| 文件 | 用途 |
|---|---|
| `lenovo,elden.toml` | 配置本体：`dynpart = "super"` + 5 组 / 16 件（来源 = `versions/firmware-manifest.tsv` 的 vendor-only 行） |
| `MR-DESCRIPTION.md` | MR 描述草稿，含「机制已验 / 整表未验」的诚实限定 |

事实与判据：`reports/droid-juicer-elden-20261203.md`（含 §5 源码定因与两处更正）、
`reports/droid-juicer-source-analysis-20261203.md`（源码行级分析、R1/R2/R3 三条真验路线）。

要点（改配置前先看）：

- `partition` 解析 = `/dev/disk/by-partlabel/<partition>`（A/B 时先看 `/dev/mapper/<partition>_<slot>`），**不解析 liblp**；
  super 机型必须写 `dynpart = "super"`，工具会自己起 `make-dynpart-mappings@super`。
- `origin` 是**相对 vendor 挂载点**的目录（本机记录为 `firmware/...`），`destination` 才是落盘目录（`/lib/firmware{,/updates}`）。
- 本机 `vendor_a` 只剩 1/16 件、原厂 vendor 清单也没有那 15 件 ⇒ **16 件出处不可在本机复核**；MR 描述必须保留该限定。
