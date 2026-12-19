# #834 `device-lock.sh` 与 `lib-device-lock.sh` 算出**两个不同锁文件** ⇒ 设备串行化形同虚设

**日期**：2026-12-04（Q2 设备窗事务队列落地时，由「并发争锁应当失败」这条阴性对照抓出来）
**类别**：并发 / 设备串行化（`.pi/CONCURRENCY.md` §2 第 5 条的实现层）

## 事实

两处算锁路径，口径差一个尾随下划线：

| 出处 | 代码 | 结果 |
|---|---|---|
| `scripts/lib-device-lock.sh`（`device-ctl`/`device-regression`/`atspi-probe`/`trial.sh` 等 **27+ 脚本**经它） | `printf '%s' "$_dl_tab" \| tr -c 'A-Za-z0-9' '_'` | `/tmp/elden-device-root_192_168_7_1.lock` |
| `scripts/device-lock.sh`（人肉入口 + `mod-loop.sh`/`kexec-boot.sh`/`to-fastboot.sh` 一族） | `$(echo "$TAB" \| tr -c 'A-Za-z0-9' '_'` | `/tmp/elden-device-root_192_168_7_1**_**.lock` |

`echo` 多输出的那个换行也被 `tr` 换成下划线 ⇒ 两条路径不同 ⇒ **两把锁**。
`/tmp` 里两个文件同时存在就是物证（2026-12-04 18:18 实测两者并存）：

```
$ ls -l /tmp/elden-device-*
-rw-rw-r-- 1 xuqianhui xuqianhui 0 Nov 30 16:40 /tmp/elden-device-root_192_168_7_1.lock
-rw-rw-r-- 1 xuqianhui xuqianhui 0 Dec  4 18:18 /tmp/elden-device-root_192_168_7_1_.lock
```

## 为什么会漏这么久

`device-lock.sh` 自己 `source` 了 lib 并 `export DEVICE_LOCK=$LOCK` 再 `device_lock_acquire`，
所以**它自己内部是自洽的**（拿自己的锁、写自己的 holder 信息）。只有当「一个 lane 用 `device-lock.sh`
包住整轮、另一个 lane 的脚本直接走 lib」时才暴露——而 `device-ctl` 正是后者，于是
「父代理用 `device-lock.sh` 串住设备窗」这条纪律**从未真正挡住并行的 `device-ctl` 调用**。
所有文档（`.pi/CONCURRENCY.md` §2.5、`.pi/ORCHESTRATION.md` §6、`archive/20261219-reports-old/device-automation-inventory-20261130.md`）
都写着「唯一实现 = `lib-device-lock.sh`、设备串行」——**纪律断言为真，实现为假**。

## 判据（怎么证明修好了）

- **① 单一口径**：`scripts/lib-device-lock.sh` 新增 `device_lock_path()`，路径只在这里算；
   `device-lock.sh` 改成 `LOCK=$(device_lock_path)`。`grep -rn 'elden-device-' scripts/` 只应剩这两处 + 一处注释。
- **② 跨家族互斥（双向，都要测）**：
  - lib 家族持锁（`flock -x 9 <lib 路径>`）⇒ `scripts/device-lock.sh --status` 必须 `BUSY`、
     `device-lock.sh true` 必须拒绝；
  - `device-lock.sh bash -c 'sleep 5'` 持有期间 ⇒ `bash -c '. scripts/lib-device-lock.sh; device_lock_acquire'`
     必须阻塞到 `LOCK_WAIT` 超时。
- **③ 事务级**：`scripts/device-job.sh` 在两笔 job 并发时，后到者必须等锁（`[lock] device busy`，rc=1），
   而不是插进前一笔的步骤之间。

## 规则（写下来防复发）

- **锁路径只许由 `device_lock_path()` 计算**；任何新脚本要拿锁一律 `source lib-device-lock.sh` +
  `device_lock_acquire`，**禁**自己拼 `/tmp/elden-device-*.lock`。
- 用 `printf '%s'` 而不是 `echo` 拼任何「进不了引号就进文件名」的路径（`echo` 的换行是隐形字符）。
- 「串行化」类纪律必须有**双向互斥的实测**（两家族各持一次锁各验一次），否则只是注释。

与 #712（软进 fastboot 的 selftest 6/6）成对：那条证明「动作能自动做」，这条证明「做完的排他性是真的」。
