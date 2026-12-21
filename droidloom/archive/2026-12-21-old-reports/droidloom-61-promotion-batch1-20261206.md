# 61 转正评估 · 第一批（2026-12-06 第三十五轮）：audio / ime / camera(AE) / 持久性 3× —— 14/14 PASS，**已转正**

- 窗口：`out/droidloom-r35-20261206/window.sh`（探针先下发；boot_id 守卫；串口锚点切片；`APPLIED` 守卫；必回滚）
- 产物：`post61.txt`、`verdict.txt`、`acc61-audio.log`、`acc61-ime.log`、`cam61.log`、`persist.tsv`、`serial-window.log`、`final.txt`
- 55 基线读数（本轮实测，同口径）：`acc55-audio`（tone 5456.3 / silent 0.0）、`acc55-ime`（client_enable=1 + Visible=true）、`cam55.log`（`cam -c 2 --capture=5` rc=0，Exposure 32 行）

## 0. 结论行

**61 档在本批四组判据上 14/14 全绿，无主机复位（boot_id `8e4e77db-…` 全程不变）。** 判据与 55 同口径；
收尾按项目默认**显式回滚到 55**（`cell.json` 51 / `Android is ready` / `adb=1` / `--failed=0` 已核实）。

## 1. 机器可读判决（`out/droidloom-r35-20261206/verdict.txt`）

```
PASS  release=61
PASS  adb boot_completed=1
PASS  surfaceflinger=1
PASS  composer3=1
PASS  system_server=1
PASS  no logcat CANNOT LINK sf
PASS  no dmesg exited4
PASS  diff-recipe rc=0
PASS  audio PASS
PASS  ime PASS
PASS  camera rc=0
PASS  camera AE lines>=20
PASS  persist 3/3
PASS  no host reboot (boot_id)
VERDICT PASS
```

读数出处（全部设备侧）：`post61.txt`（release 61 / Android 17 / cell.json 53 / 三进程 1/1/1 / 无 CANNOT LINK / `diff-recipe rc=0`）、
`acc61-audio.log`（tone 5318.1 ≥200、silent 0.0 <32）、`acc61-ime.log`（client_enable=1、Visible=true）、
`cam61.log`（`cam -c 2 --capture=5` rc=0、`Exposure` 33 行 ⇒ IPA soft AE 真在跑）、`persist.tsv`。

## 2. 持久性（3 次 cell 重启，`persist.tsv`）

```
#  pid0    pid1   changed adb_ok diff_req waited
1  47682   59343  1       1      rc=0     10s
2  59343   61671  1       1      rc=0     10s
3  61671   64013  1       1      rc=0     10s
```

每次都是 init pid 真变化 + adb 主信号 10 s 内 `sys.boot_completed=1` + `cell.json` 与 recipe `diff=0`（覆盖项不漂）。

## 3. 与本轮 16:13 abrupt 复位的关系（PITFALLS #859）

同窗口第一次跑在 `apply` 启动 20 s 内整机复位（用户看到色带）。本轮在其后做了 6 组对照，**均不复现**：

| 对照 | 结果 |
|---|---|
| 55 态只停 cell ×3（`stopcell/rounds.tsv`） | 0 复位；串口无 `serial closed`；grim 正常；起回 adb=1 各 10 s |
| 55 态停 cell → 停 droidloomd（嵌套合成器退出、phoc 接管） | 0 复位 |
| 先 push 物料（/tmp tmpfs 1.3 GB）再停 cell | 0 复位 |
| 完整 61 apply + 四组评估 + 3 次重启 + 回滚（本报告） | 0 复位 |

⇒ 「停 cell / 停合成器 / tmpfs 占用 / 换文件」都不构成可复现触发；16:13 那次仍按**间歇性/硬件面**挂账
（证据已在 `~/hw-stability/evidence/inbox/20261206-y700-elden-abrupt-reset-color-bands/`，色带是其唯一现场特征）。
后续 61 上机照旧带 boot_id 守卫 + 串口切片，一旦复现即按 #859 口径取证。

## 4. 余项

1. **持久性里的「1 次主机重启后仍 ready」未做**：会打断会话，需单独批/人工安排（可以和下一次计划内重启合并）。
2. ~~转正 = 改默认版本~~ → **已执行，见 §5**（用户 2026-12-06 批准）。
3. 建议转正后再跑一轮「长时（≥30 min）」观察，作为第二批准入证据。

## 5. 转正执行（用户 2026-12-06 批准：「可以转正 61」）

同一窗口**第二次全跑（`KEEP_61=1`，不回滚）**：`VERDICT PASS 14/14`（`state.jsonl` 末行 `release=61`），
apply rc=0、备份 `/root/droidloom-backup-61-20261206-165509`。

转正后设备现查（2026-12-06 16:57 CST）：

| 项 | 值 |
|---|---|
| `package.json` release | **61** |
| `droidloomctl status` | `cell u1001 is running … Android is ready` |
| Android | `ro.build.version.release=17`、`sys.boot_completed=1` |
| `cell.json` 覆盖项 | **53**（= 61 recipe 合并后） |
| `systemctl --failed` | 0 |
| boot_id | `8e4e77db-…`（两次 apply 期间未变，无主机复位） |

语义变化：**项目默认版本 = 61**（55 退为回滚目标）。回滚命令 = 设备侧
`sh /root/droidloom-61-material/droidloom-61-upgrade.sh --rollback`（会先取单实例锁，恢复最近一次备份的文件 + `cell.json`）。
上一批 55 基线读数仍保留在 `out/droidloom-r35-20261206/acc55-*`、`cam55.log` 供对照。

**未做**：持久性里的「1 次主机重启后仍 ready」——需计划内重启，和下次你安排的重启合并即可（重启后判据 = release 61 + `adb=1` + `cell.json` 53 + `diff-recipe rc=0`）。
