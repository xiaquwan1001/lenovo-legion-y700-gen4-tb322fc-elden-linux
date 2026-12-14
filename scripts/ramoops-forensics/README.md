# ramoops-forensics — 读「ramoops 物理区保不保内容」的两个取证模块

T134 ② 的取证件（2026-12-14）。报告 = `reports/ramoops-panic-20261214.md`。
两个模块都只碰 `0xc2000000` 这 4 MiB（DT `reserved-memory/ramoops@c2000000`），**不改内核、不改 DT、不写分区**。

| 模块 | 作用 | 会不会改数据 |
|---|---|---|
| `pstore_probe.ko` | 打印三个 zone 头（`sig/start/size`）+ 关键字命中数 + 把整区倒到 `/var/tmp/ramoops-region.bin` | 否（只 ioremap + memcpy_fromio） |
| `pstore_pat.ko` | `mode=1` 往 pmsg 数据区写 LCG 图案；`mode=2` 读回比对，打印 `badbytes/badbits/first_bad_off` | `mode=1` 会覆写图案区（默认 `off=0x40000 len=0x20000`，在 pmsg zone 内，远离 zone 头） |

## 为什么要它们

`/sys/fs/pstore` 空 **不能** 直接推出「没写过」：`persistent_ram_post_init()` 在头部被改坏时走
`found existing empty buffer` 提前 return，不做 `save_old`，于是记录在物理区里、但永远不导出。
`/dev/mem` 在这台机上是 `EINVAL`、`/proc/kcore` 不存在，所以只能自带一个只读 ioremap 的模块取证。

## 构建与使用

```bash
make -C scripts/ramoops-forensics ARCH=arm64 CROSS_COMPILE="ccache aarch64-linux-gnu-" \
     KDIR=$PWD/out/kernel-r98/wt OBJD=$PWD/out/kernel-r98/obj
scp 到设备后：
  insmod pstore_probe.ko            # dmesg | grep pprobe；/var/tmp/ramoops-region.bin
  insmod pstore_pat.ko mode=1       # 写图案
  systemctl reboot
  insmod pstore_pat.ko mode=2       # 读回：badbytes/badbits
```

Linux 6.13 起 `filp_open` 两参（`kernel_write` 的 `&f->f_pos` 仍然可用），本目录按 7.4 的签名写。
