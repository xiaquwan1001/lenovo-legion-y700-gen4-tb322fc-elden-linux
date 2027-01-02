# 资源核对

[轮换口径与历史取回](../../reports/rotation-decision-20270102.md)。分开核对「有记录」「文件在盘」「与目标一致」；当前树里保留的记录也可能只供回滚或对照。

| 查什么 | 核对入口 |
|---|---|
| 设备、槽和分区 | [设备入口](../DEVICE/README.md)；按单元核当前布局。仓内的 Denial 16 项双表不是双系统现盘。 |
| 备份和固件 | [解锁前记录](../../backup/)、[备份指纹](../../versions/backup-manifest.tsv)、[固件清单](../../versions/firmware-manifest.tsv)、[异地记录](../../versions/offsite-archives.tsv)；取用前核对实件和校验值。 |
| 内核与镜像 | [版本号](../../../kernel/build/versions/vk-registry.tsv)、[身份账](../../../kernel/build/versions/vk-kernel-identity.tsv)、[核对工具](../../../kernel/build/scripts/vk-identity.py)。manifest 记录构建身份，不证明镜像存在或在机。 |
| 缓存和源码 | [布局表](../../versions/layout.tsv)、[缓存检查](../../../kernel/build/scripts/cache-audit.sh)。 |
| 上游 | [修复跟进](../../../upstream/versions/upstream-watch.tsv)；旧草稿和回执只用于核对版本，不表示仍适用。 |

在仓根只读盘点，不沿源码软链递归：

```sh
ls -A device/out/
du -sh device/out device/backup kernel/cache
git ls-files 'device/out/*.manifest'
kernel/build/scripts/cache-audit.sh --check
```
