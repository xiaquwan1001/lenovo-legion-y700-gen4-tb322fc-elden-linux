# RESOURCES — 设备资源与资产索引（2026-12-25 重写）

> 旧版 84 KB 资产台账已过期（停在 2026-11-03，含大量已删除路径），已移入
> `device/archive/2026-12-25-docs-older/RESOURCES-README-20261225.md`。
> 本页只做现行资源入口索引；体积/落盘/备份账以 `device/versions/` 与 `kernel/build/versions/` 为准。

## 1. 仓内资产

| 资产 | 位置 | 说明 |
|---|---|---|
| 解锁前基线 / GPT 术前表 / getvar | `device/backup/HA2EXB0E-16+512/` | 唯一入库的 18 件文本证据；其余 `device/backup/` 为本机未跟踪大件（约 30 G） |
| canonical GPT 双表 | `device/assets/gpt-denial-limbus64/` | Denial 16 项 canonical（含 SHA256SUMS） |
| 设备参考快照 | `device/reference/` | 上游/厂商对照（armadaos、pengyuluo、vendor-qbg） |
| 固件与产物台账 | `device/versions/firmware-manifest.tsv`、`out-artifacts.tsv`、`out-images-sha256-20261105.tsv`、`backup-manifest.tsv`、`offsite-archives.tsv` | 逐项查表，不再在文档里手抄 |
| 构建产物身份 | `device/out/*.manifest` | 可复现指纹；`device/out/` 其余内容不入库 |
| 内核构建缓存账 | `kernel/build/versions/cache-ledger.tsv` | `kernel/cache/` 与仓外缓存软链对账，门禁 `kernel/build/scripts/cache-audit.sh --check` |
| 上游修复跟进台账 | `upstream/versions/upstream-watch.tsv`、`upstream/versions/upstream-patch-baseline.tsv` | 扫描器 `upstream/scripts/upstream-watch.py` |
| 版本账（内核） | `kernel/build/versions/vk-registry.tsv` | 唯一内核/镜像身份表；更新走 `vk-identity.py --update` |

## 2. 仓外 / 大件（不入库）

- 原厂 ROM 资产：`device/assets/android-20261119/`（319 MB，ignore；可由
  `Android/scripts/android-assets-extract-20261119.py` 重建）。
- 外置盘缓存（Samsung 1T）：`/mnt/Samsung/{l2,waydroid-build,ccache,mesa-out}`
  （脚本均支持 `L2_DIR` / `AOSP_TREE` / `CCACHE_DIR` / `SAMSUNG_MOUNT` 覆盖）。
- 本机产物：`device/out/`（约 61 G）、`device/backup/`（约 31 G）、`device/wt/`（约 4 G）、
  `kernel/cache/`（约 58 G）；清理/归档账见 `device/archive/2026-12-25-ledgers/` 与
  `device/versions/offsite-archives.tsv`。
- 云备份指纹：`device/archive/2026-12-25-ledgers/cloud-backup-20261016.MANIFEST.sha256`。

## 3. 外部参考 / 上游

- 内核子系统参考：`kernel/<subsystem>/reference/`；UEFI 参考：`uefi/reference/`；
  Android 工具链/资产索引：`Android/reference/`；Waydroid：`waydroid/reference/`。
- 上游 etiquette 与外发规范：`upstream/etiquette/`、`kernel/upstream/`。

## 4. 资源类脚本

- 固件清单门禁：`device/scripts/firmware-audit.sh`；
- 备份分诊：`device/scripts/backup-triage.sh`；云备份打包：`device/scripts/pack-cloud-backup.sh`；
- 缓存/out 对账：`kernel/build/scripts/cache-audit.sh`；
- 资产原厂提取/安装：`Android/scripts/android-assets-extract-20261119.py`、`device/scripts/asset-install-linux.sh`。
