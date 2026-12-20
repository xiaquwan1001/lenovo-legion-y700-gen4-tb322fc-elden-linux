# #941 在役内核有 ADSP heap `reusable` bug 时，设备侧 `depmod -a` 也会触发同一 external abort：部署新 UTS 模块要在主机预生成 modules.dep，并 sync 后再切换

**日期**：2026-12-16（T137 上机部署期间实测）

## 事实

- 旧在役内核 vk211（`gecf6cff7cb06`）的 DT `adsp-rpc-remote-heap` 仍标 `reusable;`。即使运行时已把 THP 设为 `never`，
  在设备上解包 20 MB 模块并跑 `depmod -a <UTS>` 时（uptime 45940 s，`Comm: depmod`）再次 panic：
  `synchronous external abort` @ `__pi_memset_generic` ← `get_page_from_freelist` ← `__alloc_frozen_pages_noprof`
  ← `vma_alloc_zeroed_movable_folio`（普通 order-0 匿名页故障），fault PA `0xf3400000` 仍在 `adsp-rpc-remote-heap` 的 12 MiB 池内
  （`/var/crash/dmesg-kdump-19700130T131237Z.txt`）。⇒ THP=never 只降概率，不是修复；任何进程/任何页分配都可能命中。
- 该次复位发生在 `mv .new-<UTS> <UTS>` 之后、`depmod` 期间；ext4 journal 回滚把 rename/tar 一起丢了（重启后只剩旧 UTS 目录）。
- 第二轮改为：**主机侧 `depmod -b <modstage> -a <UTS>` 预生成 modules.dep 等元数据** → 整目录 tar 推设备 →
  解包 `.new-<UTS>` → `find .ko | wc -l` 校验 → `sync` → 原子 `mv` → `sync`；设备侧**不跑 depmod**，一轮通过。

## 判据 / 纪律

- 在役旧内核有已知页分配 bug 时，部署新 UTS 模块**不要在设备侧跑 depmod**（或任何可避免的重内存操作）：
  主机 `depmod -b <stage>`（交叉 ko 可直接跑）+ 打包全目录（含 `modules.dep*`/`modules.order`/`modules.builtin*`），设备只解包+sync+mv。
- 写入 `/lib/modules` 这类系统目录时，**swap 前 `sync`、swap 后 `sync`**，让复位后 journal 至少保留完整旧目录或完整新目录。
- 判据：`test -f /lib/modules/<UTS>/modules.dep` + `.ko` 计数（1520）+ 抽样 sha；上机后 `uname -r` 与 `/lib/modules/<UTS>` 一致。

**指针**：`reports/abrupt-reset-adsp-remote-heap-thp-20261216.md` §8 · `TASKS/next/T137.md` · `PITFALLS #940`
