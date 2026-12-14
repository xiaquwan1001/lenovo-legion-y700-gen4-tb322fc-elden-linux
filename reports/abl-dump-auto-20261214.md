# ABL logfs 自动落盘（T134 ④）—— 设备侧 oneshot，每次启动 dump 一份

> 2026-12-14（T134 ④ 落地）。立项与判据 = `TASKS/next/T134.md`；事故与取证顺序 = `reports/reboot-investigation-20261214.md`、`PITFALLS #926`。
> 做这件事的原因（一句话）：ABL 把**本次启动**的日志写进 `logfs` 且**每次启动重写**，2026-12-13 夜连挂三次时，只因第三次之后没人及时读，前两次的 `PM: Reset by …` / `Reset Type: …` 就永久丢了。

## §0 一页读数

| 项 | 读数 | 证据 |
|---|---|---|
| 新增件（仓库） | `packaging/elden-userland/extra/usr/local/sbin/elden-abl-dump.sh`（POSIX sh，3 356 B）+ `services.tsv` 一行 `abl-dump ours oneshot` | `git diff --stat` |
| 渲染件 | `packaging/elden-userland/out/units/systemd/abl-dump.service`（464 B，`Requires=local-fs.target`、`Type=oneshot`、`WantedBy=multi-user.target`） | `python3 packaging/elden-userland/tools/render.py` ⇒ 26 服务/23 默认启用 |
| 设备安装 | `/usr/local/sbin/elden-abl-dump.sh` 0755 + `/etc/systemd/system/abl-dump.service`；`systemctl enable --now` ⇒ 自启链接 `multi-user.target.wants/abl-dump.service` | `systemctl status abl-dump` |
| 首跑 | `wrote /var/log/elden-abl/1797180333-0ce0f586.img (8388608 B) meta=…/1797180333-0ce0f586.meta`；`CPU: 15ms`、`Mem peak 18.7M`、`status=0/SUCCESS` | `journalctl -u abl-dump` |
| 幂等 | 第二次 `systemctl start` ⇒ `已有 …（8388608 B），不动`，文件数与 sha 不变 | 同上 |
| **本次镜像含 E3 现场** | `scripts/abl-log.sh -i <img> -g 'PM: Reset by\|Reset Type\|VBAT'` ⇒ `PM: Reset by PSHOLD` / `PM: Reset Type: Hard Reset` / `VBAT: 4040mV` | `/tmp/abl-now.img`（8 MiB，从设备 scp） |
| 阴性对照 | 把镜像全零化后 `-i` ⇒ **rc=1** 且点名 `unexpected root entry 2: '\x00…'`（判据不是恒绿） | `/tmp/abl-bad.img` |
| 离线包门 | `packaging/elden-userland/tools/verify.sh --offline` ⇒ **FAIL=0 WARN=0**；新服务被识别 `ok abl-dump → /usr/local/sbin/elden-abl-dump.sh（extra）` | `/tmp/pv.txt` |
| 在线包门 | `verify.sh`（连设备）⇒ **FAIL=48**，**全部是存量漂移**（`/init`、`net-selfheal.sh`、`elden-pinyin/aux/*.json`、`ime-focusd`/`ffrumble`/`reboot2` 重编等），**没有一条与 abl-dump 相关**；本项不修存量 | 同上 |

## §1 做了什么

1. **设备侧脚本** `elden-abl-dump.sh`（POSIX sh；设备侧脚本纪律）：
   - 分区解析：`PART` 显式 ⇒ 否则 `/dev/disk/by-partlabel/logfs` ⇒ 兜底 `/dev/sde68`；不是块设备 ⇒ rc=1（不静默）。
   - `dd if=$PART bs=1M count=8 conv=fsync` 到 `*.part` 再 `mv`（原子落盘，半截文件不会被当成有效件）。
   - 文件名 = **`<btime>-<boot_id 前 8 位>.img`**（btime 来自 `/proc/stat`：这是本机**唯一不受 RTC 跳变影响**的时刻锚，见 `PITFALLS #926`）。
   - 侧车 `.meta`：`btime / boot_id / uname -r / /proc/cmdline / part / pstore 列表`。
   - 裁剪：按 btime 倒序保留最近 `KEEP=20` 份；`< 1 MiB` 判失败；重跑幂等。
2. **服务语义进唯一真源**：`services.tsv` 加一行（`ours`/`oneshot`/`log=/var/log/elden-abl-dump.log`/`need+after=fs-local`/`wantedby=multi-user.target`/`enabled=1`），unit 由 `render.py` 渲染（不手写 unit，符合包纪律）。
3. **宿主解析入口补一条腿**：`scripts/abl-log.sh` 新增 `-i <image>`，直接解析已落盘的镜像（原先只能 ssh 现读）。这样「复位后取证」不再依赖宿主在线。
4. **在设备上装了并跑通**（本轮设备写，用户已授权默认开）。

## §2 判据（下次复位怎么用，3 条命令）

```bash
# 1) 复位后（无论宿主在不在线），设备自己已经存了一份：
ssh root@192.168.7.1 'ls -lt /var/log/elden-abl/*.img | head -3; cat $(ls -t /var/log/elden-abl/*.meta | head -1)'
# 2) 解析最老一份（= 上一次启动，即发生复位的那次）：
ssh root@192.168.7.1 'ls -1t /var/log/elden-abl/*.img | tail -1' > /tmp/oldest
scp root@192.168.7.1:$(cat /tmp/oldest) /tmp/abl-oldest.img
bash scripts/abl-log.sh -i /tmp/abl-oldest.img -g 'PM: Reset by|Reset Type|ddr_init|VBAT'
# 3) 与 powerlog / btime 交叉（硬 vs 干净的完整判据）：
ssh root@192.168.7.1 'grep -c "$(cut -c1-8 /proc/sys/kernel/random/boot_id)" /root/powerlog.txt'
```

- 硬复位（`Reset by PSHOLD` + powerlog 该 boot_id 无 `CLEAN-STOP`）⇒ 进 `T134` ①（PON reason 导出）；
- 干净重启（有 `CLEAN-STOP`）⇒ 不是事故；
- `Reset Type: Warm Reset` / `PMIC WD` 等 ⇒ 按 `T134` 的判据表分类。

## §3 未证实 / 边界

1. **只覆盖「下次启动还能起来」的情形**：如果 logfs 分区本身被清/重分区（换 rootfs、EDL 回刷），镜像自然没了。
2. **镜像 8 MiB 整块 dump**（不解析）：每份 8 MiB × 20 份 = 160 MiB 上限，`/var/log` 在 190 G 根上可忽略；若以后要省空间再改成只抽 `UEFILOG1.TXT`（解析器在宿主，设备侧不做解析是有意的：设备侧只写 POSIX sh、不引入 python）。
3. **E1/E2 已经补不回来**（logfs 已被后续启动覆盖）——本轮只保证「以后不再丢」。
4. 在线包门的 48 条 FAIL 是**存量漂移**（与本次改动无关），未在本项处理；要收敛另开包同步批（`tools/sync-from-device.sh` + 人工评审 diff）。

## 指针

- 件：`packaging/elden-userland/extra/usr/local/sbin/elden-abl-dump.sh`、`packaging/elden-userland/services.tsv`（`abl-dump` 行）、`packaging/elden-userland/out/units/systemd/abl-dump.service`、`scripts/abl-log.sh`（`-i`）
- 设备：`/usr/local/sbin/elden-abl-dump.sh`、`/etc/systemd/system/abl-dump.service`、`/var/log/elden-abl/`
- 关联：`TASKS/next/T134.md`（④ 已落地，① PON 导出与本项并行派发）、`reports/reboot-investigation-20261214.md`、`PITFALLS #926`

## §4 开机时真正的坑（2026-12-14 11:27 实测，已修）

- **现象**：装完后的第一次重启，`abl-dump.service` **failed**：`没有块设备（PARTLABEL=logfs 未解析到，且 /dev/disk/by-partlabel/logfs 不存在）`。即 multi-user.target 到时（开机 ~35 s），udev 还没建那个 by-partlabel 链接 ⇒ 那一份 ABL 日志**没落盘**。
- **修法（v2）**：脚本里先 `udevadm settle --timeout=30` 催一次，再最多等 `WAIT=60` s（每秒重试解析 by-partlabel）；unit 不改。
- **复测**：下一次重启（11:29:30）`Starting abl-dump` → 11:29:31 `wrote …/1797218960-4e3e54c5.img`（**1 s 完成**）；连续三个 boot 各自一份 `.img`+`.meta`，无重复无漏。
- 教训（已进 `PITFALLS #926` 同类口径）：**开机早期读块设备的服务必须自带「等设备」**，不能假设 `by-partlabel` 在 `multi-user.target` 之前就绪。
