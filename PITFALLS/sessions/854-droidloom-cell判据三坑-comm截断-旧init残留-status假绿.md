# #854 droidloom cell 的三个判据坑：`ps comm` 15 字符截断、旧 cell init 残留 pid、`droidloomctl status` 重启后 1 s 就假绿

- **日期**：2026-12-06（第三十三轮，写 `scripts/droidloom-cell-override.sh` 时逐个踩到并修掉）

## 1. `ps -eo comm` 只有 15 字符

`android.hardware.graphics.composer3-service.droidloom` 在 `comm` 里被截成 `android.hardwar`，
所以 `ps -eo comm= | grep -cx "<全名>"` **恒 0**，会把「进程在」判成「进程不在」。

```sh
# 对：按 /proc/<pid>/cmdline 前缀（也天然避开 ps|grep 自匹配）
for d in /proc/[0-9]*; do
  case "$(tr '\000' '\n' < "$d/cmdline" 2>/dev/null)" in
    "$p"*|*/"$p"*) n=$((n+1)) ;;
  esac
done
```

## 2. 设备上同时存在多个 `comm=init`

旧 cell 的 init（实测 pid 457，root 是宿主根）和当前 cell 的 init（pid 26566）都在 `ps` 里；
「取第一个 init」会读到宿主根 ⇒ `/proc/457/root/system/lib64` 不存在 ⇒ 误判「base 分区没有目标件」。

```sh
# 取「root 里含 system/lib64」的那一个，且按 pid 从大到小
for p in $(ps -eo pid=,comm= | awk '$2=="init" && $1 != 1 {print $1}' | sort -rn); do
  [ -d "/proc/$p/root/system/lib64" ] && { echo "$p"; break; }
done
```

## 3. `droidloomctl status` 在 cell 重启后 1 s 就打 `Android is ready`

实测（exp3）：`systemctl --user restart droidloom.service` 后 1 s，status 已是 `…; Android is ready`，
而 Android 侧 `sys.boot_completed` 还要几十秒。⇒ **只认 status 会假绿**。

就绪判据 = ① cell init pid **变化**（排除上一轮）+ ② **地面真相** `adb -s 10.177.0.2:5555 shell getprop sys.boot_completed` = 1
+ ③ status 只作 WARN 读数。无 adb 时才退化到 status（并记 WARN）。

## 4. 顺带：用户单元 journal 里**没有** `Android is ready`

`droidloom-{57,58,59,61}-upgrade.sh` 的就绪主信号是 `journalctl --user -u droidloom.service | grep 'Android is ready'`；
本机 release 55 一次完整重启的 user journal 只有 `started cell u1001` / `Android connected` 等行 ⇒ 该主信号**恒假**。
升级脚本那边的等待会一直跑到窗口耗尽（不是判红，但会白等 ≤300 s）。修工具时别再指望这行。
