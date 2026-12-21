# #828 `slot-attr.py` 的两处静默失效：依赖件未部署 + LUN 解析不认新内核布局

> 2026-12-03 实测（T82 上机轮开工时撞到）。两处缺陷叠加，效果是 **A/B 槽位健康门恒 WARN**，
> 也就是 `PITFALLS #152`（`boot_b succ=0` 静默进倒计时）那道保护长期形同虚设。

## 现象

```
$ scripts/trial.sh gate --slot b
[trial] GATE=WARN 读不到 boot_b 槽属性（slot-attr.py 缺失？）line=''
```

## 根因 1：依赖件从未部署

`/usr/local/sbin/slot-attr.py` 在机（11-27 件），但它 `exec_module` 同目录的 `partlun.py`
⇒ `FileNotFoundError: '/usr/local/sbin/partlun.py'`。仓内 `scripts/partlun.py` 12,375 B 一直在，
**没有任何部署脚本负责它**（`grep -rn "usr/local/sbin" scripts/deploy-desktop-shell.sh` 里没有 slot-attr/partlun）。
即「设备侧工具只手工 scp 过一次」的典型（同族 = D16「patch 过的 systemd 单元没部署」）。

修：`scripts/device-ctl put scripts/partlun.py /usr/local/sbin/partlun.py` + `chmod 755`。

## 根因 2：`lun_from_sysfs()` 只认旧内核布局

部署后变成：

```
slot-attr: 拒绝：/dev/sde 是 LUN0，但槽属性表在 LUN4（--allow-wrong-lun 可强制）
```

`partlun.py` 的 `TARGET_RE = r"target\d+:\d+:(\d+)"` 假设 LUN 在 **target 段**（旧布局
`target0:0:4/0:0:0:0`）。现役内核实路径是：

```
/sys/devices/platform/soc@0/1d84000.ufs/host0/target0:0:0/0:0:0:4/block/sde
```

即 target 段恒 `0`、**LUN 挪到 SCSI 设备段**（`h:b:t:lun`）。旧逻辑读到 0 ⇒ 与静态表（`boot_b → LUN4`）不符 ⇒ 拒。

修：两段都看，非 0 者即真 LUN（另一个位置恒 0）：

```python
DEV_RE = re.compile(r"/(\d+):(\d+):(\d+):(\d+)/block/")
for cand in (t_lun, d_lun):
    if cand: return cand
```

`--selftest` 已加新布局两例（sde→4、sda→0），负面对照：旧逻辑对同一条真实路径仍返回 0。

## 判据（可复现）

| 检查 | 修前 | 修后 |
|---|---|---|
| `python3 /usr/local/sbin/slot-attr.py show` | `FileNotFoundError: partlun.py` | 正常打印 GPT 属性 |
| `python3 /usr/local/sbin/slot-attr.py show`（partlun 已部署） | `拒绝：/dev/sde 是 LUN0，但槽属性表在 LUN4` | `boot_b byte6=0x77 retry=6 active=1 succ=1 unbootable=0` |
| `scripts/trial.sh gate --slot b` | `GATE=WARN` | `GATE=OK` |
| `python3 scripts/partlun.py --selftest` | — | `PASS (FAIL=0)`，含新布局两例 |

## 一般化

- **设备侧 py 工具只要 import 兄弟模块，部署清单就必须显式包含那个兄弟文件**；判据 = 在设备上真跑一次子命令，
  不是「文件在不在」。
- **sysfs 路径契约随内核变**：解析 `target*:*:*` 这类路径的脚本必须同时覆盖 target 段与 SCSI 设备段，
  并给新旧两种真实路径各一条 selftest 用例；否则门禁会在换内核后静默降级成 WARN（不是 FAIL）。
- 门禁返回 WARN 而没人看 = 等同没有门。凡是「读不到 ⇒ WARN」的读法，要在同轮把 WARN 追到根因。
