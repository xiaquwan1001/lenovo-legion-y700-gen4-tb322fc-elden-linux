# T57 R0 实测：AppSealing 判定线程**完全不看 SELinux**，唯一脏输入就是 mounts 文本（2026-11-30，设备只读 tracing）

> 方法 = `archive/20261219-reports-old/t57-mounts-next-experiment-20261130.md` 的 **R0**（零配置改动，只把 kprobe 扩到 `/sys/**` 与 `/proc/**`）。
> 工具 = 宿主 ftrace kprobe events（`do_sys_openat2` / `vfs_statx` / `do_faccessat`），对 cell 进程不可见；
> 两次 `droidloomctl launch com.ProjectMoon.LimbusCompany`，每次采集后立即清 `kprobe_events`、`buffer_size_kb` 回 7。
> **本报告不改任何 cell 配置、不改 image、不重启 cell。**

## §0 一页结论

| 假说 | R0 判定 | 证据 |
|---|---|---|
| **R2「`getenforce=Disabled` 是判据」** | **否证（文件读面）** | 两轮 trace 里 **`/sys/fs/selinux/*` 命中 = 0**，`/proc/self/attr/*` 命中 = 0；判定线程 `Thread-3` 的完整读取集见下 |
| **R1「mounts 文本是判据」** | **仍成立，且是唯一剩下的脏输入** | `Thread-3` 在判定窗口内读 `mounts`×4 + `mountstats`×2，随后 faccessat 一串 `su` 路径（全 ENOENT）、再读 `/proc/self/maps` |
| 其它常见面 | 都不成立 | `/system/build.prop`、`/proc/version`、`/proc/cmdline` **均 0 命中来自 app**（`/proc/cmdline` 的 40 次全来自宿主 `modprobe`） |

**判定线程 `Thread-3` 的完整读取集（第二轮 trace 去重，逐字）**：
```
/proc/self/mounts
/proc/self/mountstats
/sbin/su
/system/bin/su
/system/xbin/{su,sugote,sugote-mksh,.tmpsu,daemonsu}
/proc/self/maps
```
⇒ 其中只有 **mounts 文本**能反映我们的环境（92 行含 `droidloom` 字样 + 61 条 sysfs 桥带品牌串）；`su` 全不存在、`maps` 是查 hook（正常）。

## §1 采集与原始读数

脚本 `/tmp/r0-selinux-trace.sh` / `/tmp/r0b.sh`（设备 root，跑完即清事件）：

```sh
T=/sys/kernel/tracing
echo 'p:lim_open do_sys_openat2 fname=+0($arg2):ustring' >> $T/kprobe_events
echo 'p:lim_stat vfs_statx fname=+0($arg2):ustring'      >> $T/kprobe_events
echo 'p:lim_acc  do_faccessat fname=+0($arg2):ustring'   >> $T/kprobe_events
# 轮 1 过滤：/sys/fs/selinux* | /sys/kernel/security* | /proc/self/mount{ s,s,mountinfo,stats }
# 轮 2 过滤：再扩 /proc/self/attr* | /proc/self/{maps,exe,status} | /proc/{mounts,filesystems,cmdline,version}
#           | /system/{build.prop,xbin*} | /sbin/su | /default.prop | /init.rc
```

| 轮 | 事件数 | 明细（路径 → 次数） | kill |
|---|---|---|---|
| 1 | 26 | `/sys/kernel/security/safesetid/uid_allowlist_policy` 6（binder/ActivityManager，**非 app**）、`/proc/self/mounts` 4、`/proc/self/mountstats` 2、`(fault)` 14 | **有**，`E AppSealing: Kill Process [20059]` |
| 2 | 193 | `/proc/cmdline` 40（**全 modprobe**）、`/proc/self/maps` 38（app 14 + 宿主 awk 12 + 其它线程）、`/proc/self/exe` 16、`/system/xbin/su` 11、`/proc/self/mounts` 7、`/proc/filesystems` 5、`/proc/self/mountstats` 4、`/system/bin/su` 3、`/system/xbin/{.tmpsu,sugote,sugote-mksh}` 各 2 | **有**（同 `[20059]`） |

`Thread-3` 的时间线（轮 2，`61014.641–.671`）：mounts+mountstats →（0.011 s 后）`su` 六连 faccessat →（0.018 s 后）`/proc/self/maps`。与既有结论「launch 后 ~0.10 s 首代、+3.25 s 第二代」一致。

## §2 为什么这足以否掉 R2

- AppSealing 是 **in-process native**（JNI），它的每一次读盘都走 `do_sys_openat2`/`vfs_statx`/`do_faccessat` ⇒ 若它用 libselinux 的 `is_selinux_enabled()`/`security_getenforce()`，必然打开 `/sys/fs/selinux/enforce` 或 `/sys/fs/selinux/mount`；两轮 0 命中。
- 也不看 `/proc/self/attr/current`（unconfined 判定的另一条常见路径），也不看 `build.prop`/`version`/`cmdline`。
- ⇒ **`getenforce=Disabled` 这条线可以关掉**，R1（mounts）从「两个候选之一」升为「唯一候选」。副作用：`archive/20261219-reports-old/limbus-selinux-enforcing-20261129.md` 里「外观版 SELinux」的工程投入可以取消。

## §3 下一步（R1，需写操作，未做）

`archive/20261219-reports-old/t57-mounts-next-experiment-20261130.md` 的切片 **O1+O2+O3**（还原 sysfs `s_id`、删 `/system/xbin` PATH override、摘 10 条 `compat/removed-app` 覆盖）
⇒ 预期 `grep -c droidloom /proc/self/mounts` 171→99、总行 326→315，需重编 droidloomd + 重启 cell。
判据同 R0：launch 后 `grep -c "Kill Process"` = 0 ∧ `pidof` 存活 >60 s ∧ 新 `.hkr` 无 `Root_Detection`。
**阴性对照**：若 O1..O3 后仍 kill，则 mounts 也被排除，转 A 类文件内容 / `maps` 内容 / `popen` 子进程。

## §4 诚实边界

- 只覆盖 `open*/stat*/faccessat` 三类入口；若 AppSealing 用 `statfs`/`readlink`/`getxattr` 判 SELinux，本轮看不到（下一轮可加 `vfs_statfs` 探针）。
- 两轮都只有一次 launch 的窗口（每次 ~8 s），「0 命中」= 该窗口 0，不等于进程生命周期内 0。
- `(fault)` 事件 = ustring 解引用失败（内核线程/无效指针），不计入判据。
