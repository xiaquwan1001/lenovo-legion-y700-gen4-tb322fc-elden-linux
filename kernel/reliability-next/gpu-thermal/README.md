# GPU 散热绑定

- [vk189 在机读数与 vk218 成品对照](reports/gpu-bindings-20261231.md) · [只读样本](reports/artifacts/gpu-bindings-20261231/vk189.tsv)
- [设备采集](scripts/read-gpu-thermal.sh) · [宿主核对](scripts/check-gpu-thermal.py) · [边界回归](scripts/test-gpu-thermal.py)

这里只检查冷却档是否能绑定。温升、降频与降温后的恢复须独立验证；不修改日用热表。
