# 资源核对

[轮换口径与历史取回](../../reports/rotation-decision-20270102.md)。分开核对「有记录」「文件在盘」「与目标一致」；当前树里保留的记录也可能只供回滚或对照。

| 查什么 | 核对入口 |
|---|---|
| 设备、槽和分区 | [设备入口](../DEVICE/README.md)；按单元核当前布局。仓内的 Denial 16 项双表不是双系统现盘。 |
| 备份和固件 | [解锁前记录](../../backup/)、[备份指纹](../../versions/backup-manifest.tsv)、[固件清单](../../versions/firmware-manifest.tsv)、[异地记录](../../versions/offsite-archives.tsv)；取用前核对实件和校验值。 |
| 内核与镜像 | [版本号](../../../kernel/build/versions/vk-registry.tsv)、[身份账](../../../kernel/build/versions/vk-kernel-identity.tsv)、[核对工具](../../../kernel/build/scripts/vk-identity.py)。manifest 记录构建身份，不证明镜像存在或在机。 |
| 缓存和源码 | [布局表](../../versions/layout.tsv)、[缓存账](../../../kernel/build/versions/cache-ledger.tsv)、[缓存检查](../../../kernel/build/scripts/cache-audit.sh)。 |
| 上游 | [修复跟进](../../../upstream/versions/upstream-watch.tsv)；旧草稿和回执只用于核对版本，不表示仍适用。 |

**2027-01-02 核盘**：检查通过只说明登记目录符合预期，不保证仓库历史、构建依赖或恢复件完整。

- 原 `kernel/cache/src/geekidos-linux/` 不在盘；`kernel/linux` 与 `kernel/geekidos-linux` 均为断链。当前日用与 7.5 工作树分属不同浅仓，先用 `git -C <工作树> rev-parse --path-format=absolute --git-common-dir` 核归属，再核目标提交。不能把[专项浅仓](../../../kernel/upstream/reports/mail-schedule-recovery-20261229.md)当旧克隆的完整替代。
- `device/out/min-restore-20261119/` 原路径不存在，[旧账](../../versions/out-candidate-sha.tsv)有 4 条对应指纹。未确认其他副本，不作可用恢复集。两处原路径如重现，检查会报错，须先核实实件。
- `device/runs/` 已于 [12 月 30 日清理](../../reports/repo-slim-audit-20261230.md)，由[测试脚本](../../scripts/autotest-cycle.sh)按需创建。没有新回执时无需建空目录。

在主工作树仓根只读盘点，不沿源码软链递归：

```sh
ls -A device/out/
du -sh device/out device/backup kernel/cache
git ls-files 'device/out/*.manifest'
kernel/build/scripts/cache-audit.sh --check
```
