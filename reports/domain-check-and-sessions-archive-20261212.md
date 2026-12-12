# 按域局部检查 + 会话轨迹 7 天归档（2026-12-12 主会话）

> **性质**：用户指令「不做强行扁平化，可以改成按域局部检查；会话记录归档 7 天以前的」。
> 写面 = `scripts/check-doctor.sh`、`versions/doctor-domains.tsv`（新）、`scripts/sessions-archive-old.sh`（新）、
> `scripts/doctor/65-sessions-window.sh`（新）、`archive/pi-sessions/`（归档产物）、`.gitignore`、`.pi/AGENT-OPS.md`、`RESOURCES/README.md`。
> **零设备写、零外发、零构建**。前两批 = `reports/warn-register-decoupling-20261212.md`、`reports/plans-flatten-decoupling-20261212.md`。

---

## 0 读数

| 量 | 前 | 后 |
|---|---|---|
| `scripts/` 子目录 | 15 个（**不拍平**，改为按域检查） | 15 个（★ 保持） |
| 检查入口 | 全量 63 门（10.6 s）/ `--only` 单门 | 全量 **64 门**（10.9 s）/ `--only` 单门 / **`--domain <域>` 局部** |
| 域 | — | **6 域**（kernel 13 / device 14 / docs 17 / mail 6 / ledger 8 / host 6），每门恰好一域，每次自校验 |
| `.pi/sessions/` | **1.2 G**（294 jsonl + 128 会话目录 + subagent-artifacts 206 M） | **448 M**（78 jsonl + 48 目录 + subagent-artifacts 206 M）；762.2 MiB → **179.3 MiB** tar.zst |
| `subagent-artifacts/` | 206 M / 1297 件，最老 mtime 2026-12-05 13:59 | **同 7 天窗口，但按 mtime 判**（无日期前缀）；现查 **0 件超窗** |
| `check-doctor` | FAIL=0 / WARN=0 | **FAIL=0 / WARN=0**（全量 10.9 s；fast 3.7 s） |
| `check-doc-assets` | PASS | **PASS**（2559 条 / missing 0） |

---

## 1 「不做强行扁平化」→ 按域局部检查

### 1.1 为什么放弃物理拍平（评估结论）

`scripts/` 的 15 个子目录里，`send/`（6 件邮件链）、`audio-ucm/`（3 件 ALSA 配置 + install.sh）、
`systemd/`（4 个 unit 文件）、`doctor/`（64 个门）**是语义分组**，且被引用面绑死
（`scripts/send/rate.py`、`scripts/doctor/_lib.sh` 这类路径在 verify / 门 / 文档里成百处）。
拍平只换来少 3–5 个目录，却要动数百处引用 —— 收益与风险不成比例。
而真正的耦合点（`ALL`/`FAST` 双清单）已有「门写了没人跑」机检兜底（A3），不是软肋。

⇒ **保留分组，把「检查入口」做成按域**：改动落在哪一域，就只跑那一域。

### 1.2 域表（`versions/doctor-domains.tsv`，6 域 / 64 门）

| 域 | 门数 | 边界（改什么时跑） | 实测墙钟 |
|---|---|---|---|
| `kernel` | 13 | 内核/镜像/DTS：vk 账本、manifest、ABI、模块化、b 槽签名、boot.img 几何、payload Kconfig、构建槽、固件切换 | 4.8 s |
| `device` | 14 | 上机前后：根镜像、写前预检、零到桌面链、用户态镜像、APK、sysroot、固件台账、桌面基线、弹窗泄漏、部署一致、单 DM、cell 覆盖、串口证据、设备作业 | 3.5 s |
| `docs` | 17 | 文档/台账/计划：SESSIONS 快照、HISTORY、钩子、资产路径、布局、时间序、入口文档与索引对账、TASKS 计数/路由、报告索引/孤儿、会话归档、计划结构、下沉回找、人工待办、**会话保留窗口** | 9.9 s |
| `mail` | 6 | 外发链：订阅台账、风格门、上游化台账、发信预检、台账阈值、零外发声明 | **0.2 s** |
| `ledger` | 8 | 搬/删/收口：退役入口、out 大件、out 生命周期、候选件 sha、仓边界、待办队列、收尾事务、本机件台账 | 5.1 s |
| `host` | 6 | 多 lane/共享面：静态卫生、设备命令卫生、宿主队列、lane 写者边界、通信巡检、内核树地契 | **0.6 s** |

### 1.3 判据（三条，每次全量跑都自校验，坏表 ⇒ `[FAIL]`）

1. 表里出现的 section 必须都在 `ALL` 里（防错字 / 已删门）；
2. `ALL` 的每一门必须**恰好**属于一个域（防漏门：漏了 = 该门没有局部入口）；
3. 域内 section 按 `ALL` 顺序重排（报告段序稳定）。

实测输出：`[ok] 域表覆盖全部 64 门且每门恰好一域（--domain 可用）`。

### 1.4 用法

```bash
bash scripts/check-doctor.sh --domains              # 域 ↔ 门映射
bash scripts/check-doctor.sh --domain mail          # 只跑外发面（0.2 s）
bash scripts/check-doctor.sh --domain docs --fast   # 域 ∩ 廉价档（2.4 s）
bash scripts/check-doctor.sh --domain kernel        # 只跑内核面（4.8 s）
```

- `--only` 与 `--domain` 互斥（单门调试 vs 局部域检）；未知域 ⇒ rc=2 并列出可用域（实测 rc=2）。
- **局部跑不触发「WARN 台账腐化」误报**：`--summary` 加 `--require-full` 只在全量（`LIST == ALL`）时判腐化；
  局部运行只报命中数（实测 `[ok] WARN 台账本轮命中 0 行（局部运行，未触发行不作腐化判据）`）。
- 局部跑**不能代替收尾的全量**（口径已写进 `.pi/AGENT-OPS.md` §5）。

---

## 2 会话轨迹归档（7 天窗口）

### 2.1 脚本 `scripts/sessions-archive-old.sh`（可复跑，默认 dry-run）

三关全过才删原件，任一不过 ⇒ 保留原件并 rc=1：

| 关 | 判据 |
|---|---|
| ① | 压缩件 `zstd -t` 通过 |
| ② | `tar -tf` 清单条数 ≥ 顶层件数 |
| ③ | 逐件清单 `MANIFEST-<stamp>.tsv`（size / type / path）+ `ARCHIVES.tsv`（总字节 / zst 大小 / sha256 / 件数）落盘 |

边界口径分两类（脚本与 §65 门必须一致）：**A 类** = 会话轨迹（`*.jsonl` / `<ts>_<uuid>/`）按**文件名前缀日期**（checkout 会重置 mtime）；
**B 类** = `subagent-artifacts/` 一级条目按 **mtime**（文件名是 uuid、没有日期；构件 mtime 由产出时刻决定）。`*.sh` 与 `.last-cleanup` 不计。
`--no-subagent` 可关闭 B 类。反作弊 `--selftest` = **6 条**（假目录）：边界筛选 / apply 后旧删新留 / zstd -t / MANIFEST / 无 zstd 时 rc≠0 且**不裸删**（K5 用 `ZSTD_BIN` 测试钩子，不改判据）/ **K6 subagent-artifacts 按 mtime：老件入选、新件不入选**。

### 2.2 实跑读数

```
== sessions-archive-old（边界 2026-12-05，7 天）==
  待归档 293 件 / 762.2 MiB
  归档完成：archive/pi-sessions/20261212T204253-lt2026-12-05.tar.zst（179.3 MiB）
  清单：archive/pi-sessions/MANIFEST-20261212T204253.tsv
  记录：archive/pi-sessions/ARCHIVES.tsv
```

- 耗时 **4.95 s**（zstd -3 -T6）；压缩比约 **4.25 : 1**。
- `.pi/sessions/` 由 **1.2 G → 448 M**（省 762 MiB 原始体积；zst 占 179 MiB）。
- `.gitignore` 增 `/archive/pi-sessions/*.tar.zst`（压缩件不入库；`MANIFEST-*.tsv` 与 `ARCHIVES.tsv` 入库可查）。
- 恢复：`cd .pi && tar -xf ../archive/pi-sessions/20261212T204253-lt2026-12-05.tar.zst -C sessions`（同命令印在 MANIFEST 头部注释里）。

### 2.3 新增 §65 门（防「归档一次性、之后又涨回 1.2 G」）

`scripts/doctor/65-sessions-window.sh`：`.pi/sessions` 有早于 7 天未归档件 ⇒ `[warn]` 并点名件数 + 最老日期 + 一条可直接跑的归档命令；无超窗件 ⇒ `[ok]`；目录不存在 ⇒ `[ok]`（诚实「不适用」，不当未核）。
反作弊 **5 条**（超窗必 warn 且点名 A/B 两类件数 / 窗口内不误报 / 无目录不判未核 / `SESSIONS_KEEP_DAYS` 生效 / subagent-artifacts 新件不误报）。已接入 `ALL` + `FAST` + `docs` 域。
现查：`[ok] 无超过 7 天的未归档件（边界 2026-12-05；现存 130 个一级条目）`。

> **与 pi 自带清理的关系**：`subagent-artifacts/.last-cleanup`（epoch 1797055126 = 2026-12-12 13:58）说明 pi 自己也做 cleanup，
> 现查最老件 mtime = 2026-12-05 13:59（已在 7 天窗口内，所以本轮 **0 件可归档**）。
> 本节的定位 = **统一口径 + 可审计**：窗口以 `SESSIONS_KEEP_DAYS`（默认 7）为准，脚本给可复跑入口、门给触发点，
> 两者判据同源（A 类文件名日期 / B 类 mtime），不会因为 pi 侧窗口变化而静默漂移。

---

## 3 复跑

```bash
bash scripts/sessions-archive-old.sh --selftest          # K1–K5
bash scripts/sessions-archive-old.sh                     # dry-run：看下次该归档多少
bash scripts/doctor/65-sessions-window.sh --selftest     # S1–S4
bash scripts/check-doctor.sh --domains                   # 域表
bash scripts/check-doctor.sh --domain mail               # 0.2 s
timeout -k 10 600 bash scripts/check-doctor.sh           # FAIL=0 / WARN=0
```

## 4 遗留

- `subagent-artifacts/` **已纳入同一 7 天窗口**（用户 2026-12-12 追加：「一样的保留 7 天」）；本轮实跑 0 件可归档
  （最老 mtime 2026-12-05 13:59，仍在窗口内）。以后由 §65 门在超窗时点名，或每周手动 `--apply`。
- 下一步可选项：把 `--apply` 挂到一个 systemd `--user` timer（每周一次），门作为兜底审计；目前未挂（避免无人值守删数据）。
