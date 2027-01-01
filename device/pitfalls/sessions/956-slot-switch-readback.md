# #956 切槽读回要匹配完整 fastboot 键；`qbootctl -x` 不是成功位

## 现象（2026-12-31）

[回 b 槽记录](../../../Android/archive/reports/android-zuxos-firstboot-fixture-device-20261231-a2-blocked.md)：切前显示 `unbootable=? retry=?`，切后 Linux SSH 已通，`qbootctl -m b` 输出 `already marked successful` 和 `Marked boot successful`，随后只有 `_b`，旧脚本却报未确认成功、rc=1。这不是 Android 或 Linux 启动失败。

## 判据

- fastboot 原文是 [`slot-unbootable:b: no`](../../reports/artifacts/d1-ondevice-20261226/03-fastboot-pre.txt)。按冒号加空格分列，第一列是 `slot-unbootable:b`；旧脚本只比对 `slot-unbootable`，导致不可启动保护失效。
- 同日 vk189 真机只读复核：`python3 -B /usr/local/sbin/slot-attr.py show` 报 `FileNotFoundError: /usr/local/sbin/partlun.py`（该脚本与[发行包副本](../../../distro/packaging/elden-userland/files/usr/local/sbin/slot-attr.py) 同 sha256）。旧路径丢弃异常后改查 `qbootctl -x`，只得到槽后缀，永远匹配不到 `boot_b … succ=1`。实测 `qbootctl -a` 返回 `Active slot: _b`，`qbootctl -n b` 返回 `SLOT _b: is marked successful`，均 rc=0。成功位不等于 retry 计数，也不证明 GPT 双表一致。

## 规避

[切槽脚本](../../scripts/slot-switch.sh) 切前完整匹配目标槽键，读数缺失或异常即停。回 Linux 后先查 active，再查目标槽成功位；已置位不写，明确否定才单发 `-m` 并独立复读 `-n`。错槽、仅有后缀或写命令自报成功均不能通过。见[离线回归](../../scripts/slot-switch-selftest.sh)。新版完整切槽往返未上机。
