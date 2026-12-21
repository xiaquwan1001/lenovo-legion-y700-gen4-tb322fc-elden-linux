# crash rotation — `/var/crash` 自动轮转离线件（T134 ② kdump 欠账①）

> 状态：**离线件由 worker lane 产出（2026-12-14 18:2x），同日 18:44 由父会话上机落地**——
> 脚本 `/usr/local/sbin/elden-crash-rotate.sh`、service（render 产物）、timer 已装并 `enable --now`，
> 首次 oneshot rc=0，**dry-run 已按 §6 步骤②对齐真实样本名**；上机读数见 §0.1。
>
> 相关：`reports/kdump-panic-capture-20261214.md`（§3「代价」与 §6「剩余」两处欠账行由父会话收口时改）、
> PITFALLS `#929`/`#930`/`#931`。

## 0.1 上机补记（2026-12-14 18:44，父会话）

```text
put ok: /usr/local/sbin/elden-crash-rotate.sh (755)
put ok: /etc/systemd/system/elden-crash-rotate.service (644)
put ok: /etc/systemd/system/elden-crash-rotate.timer (644)
Created symlink /etc/systemd/system/timers.target.wants/elden-crash-rotate.timer
systemctl start elden-crash-rotate.service   → rc=0
dry-run（--json，实盘 /var/crash）:
  total_bytes=766 745 044  keep=5  cap_mb=2048
  group ts=19700128T190532Z  idx=0  size=161 369 135  action=keep   ← 640M panic 新样本（dmesg+meta+vmcore）
  group ts=19700128T160447Z  idx=1  size=189 890 258  action=keep   ← 1024M 基线样本
timer: NEXT Tue 2026-12-15 00:00:00 CST / LAST Mon 2026-12-14 18:44:03 CST
systemctl --failed → 0
```

⇒ §6 的「装机后必须做」第 1、2 步已完成（真实件名与脚本 glob 完全一致：`dmesg-kdump-<ts>.txt` /
`kdump-<ts>.meta` / `vmcore-kdump-<ts>`，无裸 `vmcore`）；第 3 步（实件名不符）未触发。

## 1 现状数字与「多少份撑爆」

- 每次 panic 在 `/var/crash` 落**一组** dump（`scripts/make-kdump-initrd.sh` 的 TS 命名）：
  - `dmesg-kdump-<ts>.txt` ≈ **0.23 MB**（实测 227 877–228 862 B）
  - `kdump-<ts>.meta`（十几行）
  - `vmcore-kdump-<ts>` ≈ **190 MB**（实测样本 189 661 128 B）
- ⇒ **一组 ≈ 190 MB**（vmcore 主导）。
- 根盘现状：**190 G 总 / 157 G 已用 / 剩 26 G**（`reports/kdump-panic-capture-20261214.md` 背景）。
- **撑爆算式**（剩余空间全靠 dump 吃掉的上界）：
  - `26 GiB = 26 × 1024 = 26 624 MiB`
  - `26 624 MiB ÷ 190 MiB/份 ≈ 140.1` ⇒ **约 140 次 panic** 就把剩余 26 G 写满；
  - 留 10 % 余量更保守：`26 624 × 0.9 ÷ 190 ≈ 126` 次。
- 当前已留 1 份 190 MB 的样本（占剩余空间的 ~0.7 %）。

## 2 判据口径（双轨，任一触发即裁；默认 dry-run）

脚本 `packaging/elden-userland/extra/usr/local/sbin/elden-crash-rotate.sh`：

1. **份数**：每组 dump 按文件名里的 TS token（`YYYYmmddTHHMMSSZ` = kdump 的 `$TS`）**降序**排，
   只保留最新 **N** 组（默认 `KEEP=5`）。同一 `<ts>` 的 dmesg/meta/vmcore 视为**一组同删**。
2. **体量**：`/var/crash` 的**表观大小**总和超过 `CAP_MB`（默认 2048 MiB）时，从**最老**的组开始删，
   直到 ≤ 上限。
3. 排序**只用文件名 TS，不用 mtime**（同秒多组时 mtime 无法分先后，见 PITFALLS `#931`）。
4. **安全边界（防误删）**：只删 basename 匹配 `dmesg-kdump-*.txt` / `kdump-*.meta` / `vmcore*` 的件；
   `kdump_lock`、`core.*`、`.kdump-rehearse-*`、`.init-*`、空目录一律不碰。
5. **默认 dry-run**，`--apply` 才真删；`--json` 或表格输出每个候选组 + 判据来源（`keep`/`count`/`size`），当证据用。
6. **参数非法即拒**：`--keep abc` / `--cap-mb xyz` 等非正整数 ⇒ **rc=2 且零删除**（不静默当 0 处理）。
7. **目录不存在即退**：`/var/crash` 不存在 ⇒ rc=0 直接退出，等价 systemd `ConditionPathIsDirectory=/var/crash`
   （渲染器不支持 Condition，改由脚本内判据实现）。

稳态估算：默认 `KEEP=5` ⇒ 常驻 ≈ `5 × 190 ≈ 950 MiB` < `CAP_MB=2048`，所以平时只由「份数」判据裁剪；
`CAP_MB` 是安全网（单组更大 / 目录里另有非 dump 件时才由它兜底）。

## 3 迁移件（生成 vs 手写，避免漂移）

本仓约定：`services.tsv` 是服务语义唯一真源，`out/units/` 与 `enable.tsv` 由 `render.py` 生成；
`render.py` 每次运行会**清空** `out/units/systemd/`，且**不渲染 timer**。因此：

| 文件 | 生成 / 手写 | 说明 |
|---|---|---|
| `packaging/elden-userland/extra/usr/local/sbin/elden-crash-rotate.sh` | **手写（仓库新增件→extra/）** | 未上机的新件归 `extra/`（`files/` 只放逐字采自设备的件，见 `extra/README.md`） |
| `packaging/elden-userland/services.tsv`（新增 `elden-crash-rotate` 行） | 手改真源 | `ours` / `oneshot` / `exec=…-crash-rotate.sh --apply` / `env=KEEP=5;CAP_MB=2048` / `enabled=1` |
| `packaging/elden-userland/out/units/systemd/elden-crash-rotate.service` | **生成** | 由 `python3 packaging/elden-userland/tools/render.py` 产出（勿手改） |
| `packaging/elden-userland/out/units/openrc/elden-crash-rotate` | **生成** | 同上（OpenRC 侧） |
| `packaging/elden-userland/out/units/enable.tsv`（`elden-crash-rotate` 一行） | **生成** | 同上，随 services.tsv 的 `enabled=1` 自动出现 |
| `packaging/elden-userland/extra/usr/lib/systemd/system/elden-crash-rotate.timer` | **手写** | render 不渲染 timer 且会清空 out/units/systemd/ ⇒ timer 落 extra/（先例：`extra/usr/lib/systemd/user/elden-vosk-bridge.service`） |
| `PITFALLS/sessions/931-…md` + `PITFALLS/README.md` 一行 | 手写 + 生成索引 | 索引行由 `python3 scripts/pitfalls-index.py --write` 重建 |

**生成命令**（改完 services.tsv 后必跑，勿手改 `out/`）：
```bash
python3 packaging/elden-userland/tools/render.py                 # 重生成 out/units + enable.tsv
python3 scripts/pitfalls-index.py --write                        # 重生成 PITFALLS 索引表（新增 #931 后）
bash    packaging/elden-userland/tools/verify.sh --offline       # 门禁（应 FAIL=0 WARN=0）
```

`elden-crash-rotate.service`（oneshot，generated）要点：`ExecStart=/usr/local/sbin/elden-crash-rotate.sh --apply`、
`Environment="KEEP=5" "CAP_MB=2048"`、`Requires=local-fs.target`、`WantedBy=multi-user.target`。

`elden-crash-rotate.timer`（手写）要点：`OnCalendar=daily`（每天一次）+ `OnBootSec=5min`（开机 5 min 后一次）
+ `Persistent=true`（**只对 OnCalendar 的错过补跑生效，对 OnBootSec 无效**，见 `#931`）+ `WantedBy=timers.target`。
⚠️ service 随 `multi-user.target` 开机即跑一次，timer 的 `OnBootSec=5min` 是二次幂等 pass；
timer 需在设备上单独 `systemctl enable --now elden-crash-rotate.timer`（render 不写 timer 的 enable）。

## 4 四例 selftest 实测输出（真输出，未编数字）

命令：`sh packaging/elden-userland/extra/usr/local/sbin/elden-crash-rotate.sh --selftest`
夹具：`mktemp` 假 `/var/crash`，`truncate` 造 sparse 假件（表观 190 MiB、真占 ~0），不碰真 `/var/crash`。

```
== elden-crash-rotate selftest ==
  ok    a. rc=0 (0)
  ok    a. dmesg 剩 2 份 (2)
  ok    a. meta 剩 2 份 (2)
  ok    a. vmcore 剩 2 份 (2)
  ok    a. 保留的正是最新 2 组 (dmesg-kdump-20260104T000000Z.txt dmesg-kdump-20260105T000000Z.txt )
  ok    a. 保留组的 dmesg/meta/vmcore 三件配套齐全 (1)
  info  a. 释放(表观) = 570.7 MiB（3 组 × ≈190 MiB）
  ok    b. rc=0 (0)
  ok    b. 超限按最老优先删：只剩最新 2 组 (dmesg-kdump-20260203T000000Z.txt dmesg-kdump-20260204T000000Z.txt )
  ok    b. 最新组 vmcore 保留
  ok    b. 最老组 01 已删
  ok    b. 次老组 02 已删
  ok    c. rc=0 (0)
  ok    c. 零改动（kdump_lock/core.*/notes 未被碰）
  ok    c. kdump_lock 与 core.* 仍在
  ok    d. 非法 keep 非零退出（rc=2）
  ok    d. 非法 keep 不删任何件 (15)
  ok    d. 非法 cap-mb 非零退出
  ok    d. 非法 cap-mb 不删任何件 (15)
== selftest: PASS（四例全 ok）==
```

四例覆盖面：
- **(a) 份数**：5 组 × ≈190 MB，`--keep 2` ⇒ 只剩最新 2 组且 dmesg/meta/vmcore 三件配套；释放 **570.7 MiB**（3 × ≈190）。
- **(b) 体量**：4 组 ≈761 MiB，`--keep 10 --cap-mb 500` ⇒ 纯靠 cap 从最老删，删 01/02 后剩 03+04（≈380 MiB）≤500。
- **(c) 阴性对照**：目录只有 `kdump_lock`/`core.*`/`notes.txt` ⇒ rc=0、目录零改动、保护件全在。
- **(d) 判别力**：`--keep abc`（及 `--cap-mb xyz`）⇒ **rc=2 非零退出且零删除**（15 件前后不变），不静默当 0。

补充证据（dry-run 不删、表格/JSON 输出可当证据，手工夹具实测节选）：
```
# elden-crash-rotate dir=… keep=1 cap_mb=100000 mode=dry-run total=570.7 MiB
TS                         SIZE_MiB ACTION  REASON FILES
20260403T000000Z              190.2 keep    keep   …/dmesg-kdump-…, …/kdump-….meta, …/vmcore-kdump-…
20260402T000000Z              190.2 DELETE  count  …
20260401T000000Z              190.2 DELETE  count  …
```
（dry-run 后目录件数与名称不变；`kdump_lock` 未被列出/未被动。）

## 5 门禁读数

```
bash -n  elden-crash-rotate.sh                        # 通过（另 sh -n 亦通过）
sh        elden-crash-rotate.sh --selftest            # rc=0，四例全 ok
bash      packaging/elden-userland/tools/verify.sh --offline   # FAIL=0 WARN=0
python3   scripts/pitfalls-index.py --check           # OK（715 行与 sessions/ 一致）
python3   scripts/doctor/s07-08-docs.py .             # §7/§8 全 ok，rc=0
```

## 6 明确声明：**本件原为离线产物，已于 2026-12-14 18:44 上机**（读数见 §0.1）

- 脚本/单元/timer 全是**离线产物**，**未部署到设备**，因此 `files/` 里没有副本、`MANIFEST.tsv` 也没有对应行
  （新件按 README 约定落 `extra/`，等真部署后再由 `tools/sync-from-device.sh` 收进 `files/` + MANIFEST）。
- **装机后必须做**：
  1. 把脚本与 timer 拷到设备（脚本→`/usr/local/sbin/`、timer→`/usr/lib/systemd/system/`），
     service 由 `render.py` 产物安装；`systemctl daemon-reload && systemctl enable --now elden-crash-rotate.timer`。
  2. **先跑一次 dry-run 对齐实件名**：`/usr/local/sbin/elden-crash-rotate.sh --dir /var/crash`
     （不带 `--apply`），核对输出里每组的 `TS` 与 `FILES` 是否正好是设备现有样本
     （`dmesg-kdump-<ts>.txt` / `kdump-<ts>.meta` / `vmcore-kdump-<ts>`），确认「保留 1 份 190 MB 样本」落在 `keep`；
     与预期一致后再让 timer 自动 `--apply`（或手动 `--apply` 一次）。
  3. 若设备实件名与本脚本 glob（`vmcore*` 等）不符（例如出现裸 `vmcore` 无 TS），需在报告/脚本里补一例再上机。

## 7 剩余 / 待父会话收口

- `reports/kdump-panic-capture-20261214.md` §3、§6 两处欠账行**已由父会话收口改绿**（同日）。
- 预留 `crashkernel=` 试降 640M **已做并上机**（vk211，`MemTotal` +384 MiB，panic 现场仍落盘）= `reports/crashkernel-640m-r101-20261214.md`。
- 未做的只剩：`files/` 侧副本 —— 首次 `tools/sync-from-device.sh` 后脚本会自动从 `extra/` 转到 `files/` + MANIFEST（下一轮顺手跑）。
