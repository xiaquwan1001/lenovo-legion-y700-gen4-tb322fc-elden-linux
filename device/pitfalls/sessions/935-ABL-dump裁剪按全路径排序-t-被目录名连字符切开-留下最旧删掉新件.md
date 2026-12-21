# #935 ABL 自动落盘裁剪按**全路径**排序：`-t-` 被目录名 `elden-abl` 切开 ⇒ 常量键、留下最旧 20 份、每次新写的都被删

**日期**：2026-12-15（调查 12-15 00:10 硬复位时发现；T134 ④ 的观测器自伤）

## 事实

- `packaging/elden-userland/extra/usr/local/sbin/elden-abl-dump.sh`（= 设备 `/usr/local/sbin/elden-abl-dump.sh`）每次启动落盘
  `/var/log/elden-abl/<btime>-<boot_id8>.img`，然后跑裁剪：
  ```sh
  ls -1 "$OUTDIR"/*.img | sort -t- -k1,1nr | tail -n +$((KEEP + 1)) | while read -r old; do rm -f "$old" "${old%.img}.meta"; done
  ```
- `-t-` 指定 `-` 为分隔符，但喂进去的是**绝对路径** `/var/log/elden-abl/1797...`：
  字段 1 = `/var/log/elden`（每行相同），`-k1,1nr` 的数值键变成常量 ⇒ 排序退化，`tail -n +21` 剪掉的是
  **刚写的/最新的**那批，而不是最旧的。
- 实测（2026-12-15）：journal 连续记录每次 boot 都 `wrote …/<btime>-<bootid>.img`（如 `1797242396-a4874506.img`、
  `1797263992-0eebe23a.img`），但 `ls /var/log/elden-abl/*.img` 永远停在 20 份最旧的（btime `1797180333…1797225872`，
  12-14 09:29–13:24）——13:24 之后每一次启动的 ABL 证据都被自家裁剪删掉了。
- 本轮靠「复位后第一时间直读 `logfs` 分区」补到了当前启动器镜像（`out/reboot-inv-20261215/abl-current-logfs.img`），
  但 12-14 13:24 之后那些 boot 的 ABL 块已被后续启动覆盖，不可恢复。

## 判据 / 纪律

- 裁剪排序**只喂文件名**（basename），用 `sort -rn`（对 `1797264669-xxxx.img` 取前导数字）或
  `sort -t- -k1,1nr` 都行；修法 = `( cd "$OUTDIR" && ls -1 *.img ) | sort -rn | tail -n +$((KEEP + 1))`，
  `rm -f "$OUTDIR/$old" "$OUTDIR/${old%.img}.meta"`。
- 任何「按路径某一字段排序 / 截取」的命令，先确认分隔符不会在目录段出现：
  `printf '%s\n' "$OUTDIR"/x-1.img | sort -t- -k1,1nr` 单测一行、或直接用夹具目录跑 `KEEP=3`。
- 阴性对照（本轮已做）：临时目录放 3 个旧文件名 `170000000{1,2,3}-a.img`（+`.meta`），`OUTDIR=/tmp/abl-selftest KEEP=3` 跑修复后脚本
  ⇒ 产出 `1797264669-0eebe23a.img` 且 `1700000001` 被删、余 3 份；旧版逻辑在同样夹具下会删掉新件。
- 设备件与仓库件 sha 必须一致（`scripts/device-ctl put` 会校 sha；本次 `f89932a71c5e…b1b6`）。

**指针**：`packaging/elden-userland/extra/usr/local/sbin/elden-abl-dump.sh` ·
`reports/reboot-investigation-20261215.md` §2.5 · `TASKS/next/T134.md` ④ · `PITFALLS #926`（ABL 取证口径）
