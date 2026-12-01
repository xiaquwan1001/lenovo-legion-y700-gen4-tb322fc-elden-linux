# patches/upstream 代次目录归档候选（2026-12-01，只判定 + dry-run，**未 mv 任何一件**）

> 任务来源：`.pi/plans/2026-12-01-文档精简候选清单.md` 同批的 §C（父代理派工：patches/upstream 的
> `-v9/-v17` 历史代次只做判定与 dry-run，产出迁移清单 + 每件引用检查，**不实际 mv**）。
> 本文件 = 清单；**仓库里没有任何文件被移动/删除**（末尾 `git status --porcelain` 为证）。

## 0. 结论先行（数字全部本机现算，命令见 §5）

| 项 | 实测 | 说明 |
|---|---|---|
| `patches/upstream/` 条目 | **118** | 其中 **116 个目录** + `README.md` + `SEND-TEMPLATE.sh`（派工单写「118 个目录」= 把这两个文件也数进去了） |
| 归族后族数 | **63** | 只有一个目录的族 = 47（无历史代次可言，不进候选） |
| 多代次族 | **19** | 见 §2 |
| **归档候选** | **53 个目录 / 7.8 MiB（8,211,852 B）** | = 多代次族里除「本族现行件」以外的全部 |
| 其中 **零引用** | **0** | ⇒ 任何一件被 mv，都会留下「账上有名、盘上无件」的悬空路径 |
| A 类（只被历史叙事引用） | **23 件 / 3.4 MiB** | 只需原位留 `MOVED-TO` stub 即可，最省事 |
| B 类（被现役台账引用） | **11 件 / 3.3 MiB** | 先改 `TASKS/UPSTREAM.md` / `INDEX.md` / `TASKS/dim/*` 再 mv |
| C 类（被 patches/ 内其它系列引用） | **19 件 / 1.2 MiB** | 先改兄弟目录的 `README.md`/`GATES.md`/changelog 再 mv |

**一句话判定**：代次目录确实是纯历史堆积（53 件里 41 件只被历史叙事/兄弟目录引用），
但**没有一件是零引用**——本仓的账做得太全（与 `.pi/plans/2026-11-29-仓库精简清单-b.md` §5 同结论）。
所以「归档」这件事的正确形态 = **mv + 原位 stub + 引用批量改写**三步，不是单纯 mv；
本清单只给候选与每件的引用面，**动手仍要父代理/用户一次裁定**。

## 1. 判据（可复跑，无人工插值）

1. **归族**：目录名迭代剥离 `-(19|20)YYYYMMDD`、`-(19|20)YY-MM-DD`、`-sent[-日期]`、`-prep|-draft|-rfc|-resend|-fix`、`-vN[a-z]?`，直到名字不再变化。例：`elden-dts-v8-prep-20261121` → `elden-dts`。
2. **代次排序**：族内按 `(版本号, 日期)` 升序；**最后一个 = 本族现行件**，其余 = 候选。
   同版本不同日期（`haptics-v2-20261113` / `haptics-v2-20261117`）= 后日期为准。
3. **引用检查**：`git grep -z -l -F -e "patches/upstream/<dir>"`（**必须 `-z`**：非 ASCII 文件名会被 git 加引号并转义，
   不加 `-z` 会把 `"TASKS/sessions/…"` 这类路径整条漏算 —— 本轮实测漏掉 6/21 条），去掉目录自身内文件后分三类：
   现役台账（`TASKS/UPSTREAM.md` `TASKS/NEXT.md` `TASKS/GAPS.md` `TASKS/dim/` `INDEX.md` `TASKS/README.md` `RUNBOOK-BRINGUP/` `DEVICE/`）、
   `patches/` 内部、其余（`reports/` `TASKS/sessions/` `archive/` `PITFALLS/sessions/` `.pi/plans/` `.pi/memory/` `out/` = 历史面）。
4. **体积**：`du -sb patches/upstream/<dir>`。

## 2. 多代次族（19 个，族内升序）

| 族 | 目录（升序，最后一个 = 现行） |
|---|---|
| `aw86927` | aw86927-20261027 · aw86927-20261027-v2 · aw86927-v3-prep-20261124 · aw86927-v4-prep-20261124 |
| `aw88461` | aw88461-20261201 · aw88461-20261201-v2 · aw88461-20261201-v3 |
| `board-dts-single` | board-dts-single-20261113 · board-dts-single-20261113-sent-20261117 |
| `camss-csiphy-24` | camss-csiphy-24-20261102 · camss-csiphy-24-20261115 · camss-csiphy-24-v2-20261117 |
| `dpu-gamma-lut` | dpu-gamma-lut-v2-20261113 · dpu-gamma-lut-v2-20261113-sent-20261117 |
| `dwc3` | dwc3-v9-draft-20261111 · dwc3-v9-20261113 · dwc3-v9-20261117 · dwc3-v10-20261118 · dwc3-v10-20261120 · dwc3-v11-20261121 · dwc3-v12-20261123 · dwc3-v13-20261123 · dwc3-v14-20261124 · dwc3-v15-20261125 · dwc3-v16-20261125 · dwc3-v17-20261130 |
| `elden-dts` | elden-dts-v8-prep-20261121 · elden-dts-v8-20261125 · elden-dts-v9-prep-20261124 · elden-dts-v9-20261126 · elden-dts-v10-20261126 · elden-dts-v11-20261126 · elden-dts-v12-20261201 |
| `haptics` | haptics-v2-20261113 · haptics-v2-20261117 · haptics-v3-20261118 |
| `m3` | m3-2026-10-13 · m3-v2-2026-10-17 · m3-v3-2026-10-19 · m3-v4-20261026 |
| `m3-dwc3` | m3-dwc3-20261104 · m3-dwc3-v7-20261106 |
| `m3v5` | m3v5-20261030 · m3v5-fix-20261030 |
| `m4-camss` | m4-camss-2026-10-13 · m4-camss-v2-20261031 |
| `m4-camss-series` | m4-camss-series-20261027 · m4-camss-series-20261028 · m4-camss-series-20261028-v2 · m4-camss-series-20261029-v3 |
| `m6-b5-p4` | m6-b5-p4-20261026 · m6-b5-p4-rfc-20261027 |
| `m6-dsi-pll` | m6-dsi-pll-v2-20261113 · m6-dsi-pll-v2-20261113-sent-20261117 |
| `m8-mdss` | m8-mdss-v3-20261102 · m8-mdss-v4-20261113 · m8-mdss-v5-20261114 |
| `novatek-nt36536-panel` | novatek-nt36536-panel-v1-20261201 · novatek-nt36536-panel-v2-20261201 |
| `q28-dispcc` | q28-dispcc-2026-10-22 · q28-dispcc-v2-20261029 |
| `wl2868c` | wl2868c-20261028-v2 · wl2868c-v2-20261029 · wl2868c-v2b-20261030 · wl2868c-v4-20261031 · wl2868c-v5-20261102 · wl2868c-20261104-v6 · wl2868c-v7-20261106 · wl2868c-v9-20261107 · wl2868c-v10-20261111 · wl2868c-v11-20261113 · wl2868c-v12-20261117 |

## 3. 候选全表（53 件，按族名排序）

> 「外部引用」= 目录自身以外的文件数（`git grep -z -l -F`）；「现役台账 / patches 内部 / 纯历史」三列互斥相加 = 外部引用。
> 判定：A = 只被历史面引用（stub 即可）· B = 有现役台账引用（先改账）· C = 被 `patches/` 内兄弟目录引用（先改兄弟）。

| 代次目录（候选） | 本族现行件 | 体积 | 外部引用 | 其中现役台账 | 其中 patches/ 内部 | 其中纯历史 | 判定 |
|---|---|---|---|---|---|---|---|
| `aw86927-20261027` | `aw86927-v4-prep-20261124` | 30.2 KB | 21 | 0 | 0 | 21 | A 可归档（原位留 stub 即可） |
| `aw86927-20261027-v2` | `aw86927-v4-prep-20261124` | 19.3 KB | 15 | 0 | 0 | 15 | A 可归档（原位留 stub 即可） |
| `aw86927-v3-prep-20261124` | `aw86927-v4-prep-20261124` | 54.7 KB | 2 | 0 | 0 | 2 | A 可归档（原位留 stub 即可） |
| `aw88461-20261201` | `aw88461-20261201-v3` | 72.5 KB | 15 | 2 | 4 | 9 | B 先改现役台账 |
| `aw88461-20261201-v2` | `aw88461-20261201-v3` | 67.4 KB | 6 | 2 | 0 | 4 | B 先改现役台账 |
| `board-dts-single-20261113` | `board-dts-single-20261113-sent-20261117` | 7.5 KB | 15 | 0 | 4 | 11 | C 先改 patches 内交叉引用 |
| `camss-csiphy-24-20261102` | `camss-csiphy-24-v2-20261117` | 13.3 KB | 9 | 0 | 1 | 8 | C 先改 patches 内交叉引用 |
| `camss-csiphy-24-20261115` | `camss-csiphy-24-v2-20261117` | 37.3 KB | 6 | 0 | 0 | 6 | A 可归档（原位留 stub 即可） |
| `dpu-gamma-lut-v2-20261113` | `dpu-gamma-lut-v2-20261113-sent-20261117` | 6.1 KB | 5 | 0 | 2 | 3 | C 先改 patches 内交叉引用 |
| `dwc3-v9-draft-20261111` | `dwc3-v17-20261130` | 41.7 KB | 13 | 0 | 4 | 9 | C 先改 patches 内交叉引用 |
| `dwc3-v9-20261113` | `dwc3-v17-20261130` | 39.3 KB | 3 | 0 | 0 | 3 | A 可归档（原位留 stub 即可） |
| `dwc3-v9-20261117` | `dwc3-v17-20261130` | 45.8 KB | 4 | 0 | 3 | 1 | C 先改 patches 内交叉引用 |
| `dwc3-v10-20261118` | `dwc3-v17-20261130` | 46.7 KB | 3 | 0 | 0 | 3 | A 可归档（原位留 stub 即可） |
| `dwc3-v10-20261120` | `dwc3-v17-20261130` | 1617.7 KB | 21 | 1 | 3 | 17 | B 先改现役台账 |
| `dwc3-v11-20261121` | `dwc3-v17-20261130` | 309.2 KB | 12 | 1 | 2 | 9 | B 先改现役台账 |
| `dwc3-v12-20261123` | `dwc3-v17-20261130` | 493.8 KB | 5 | 0 | 3 | 2 | C 先改 patches 内交叉引用 |
| `dwc3-v13-20261123` | `dwc3-v17-20261130` | 49.7 KB | 3 | 0 | 1 | 2 | C 先改 patches 内交叉引用 |
| `dwc3-v14-20261124` | `dwc3-v17-20261130` | 938.6 KB | 7 | 1 | 2 | 4 | B 先改现役台账 |
| `dwc3-v15-20261125` | `dwc3-v17-20261130` | 87.2 KB | 4 | 0 | 0 | 4 | A 可归档（原位留 stub 即可） |
| `dwc3-v16-20261125` | `dwc3-v17-20261130` | 136.5 KB | 5 | 1 | 0 | 4 | B 先改现役台账 |
| `elden-dts-v8-prep-20261121` | `elden-dts-v12-20261201` | 1823.2 KB | 9 | 0 | 0 | 9 | A 可归档（原位留 stub 即可） |
| `elden-dts-v8-20261125` | `elden-dts-v12-20261201` | 53.5 KB | 1 | 0 | 0 | 1 | A 可归档（原位留 stub 即可） |
| `elden-dts-v9-prep-20261124` | `elden-dts-v12-20261201` | 897.3 KB | 2 | 0 | 0 | 2 | A 可归档（原位留 stub 即可） |
| `elden-dts-v9-20261126` | `elden-dts-v12-20261201` | 64.6 KB | 6 | 1 | 0 | 5 | B 先改现役台账 |
| `elden-dts-v10-20261126` | `elden-dts-v12-20261201` | 77.3 KB | 10 | 2 | 0 | 8 | B 先改现役台账 |
| `elden-dts-v11-20261126` | `elden-dts-v12-20261201` | 4.6 KB | 6 | 0 | 0 | 6 | A 可归档（原位留 stub 即可） |
| `haptics-v2-20261113` | `haptics-v3-20261118` | 21.6 KB | 5 | 0 | 0 | 5 | A 可归档（原位留 stub 即可） |
| `haptics-v2-20261117` | `haptics-v3-20261118` | 31.8 KB | 2 | 0 | 0 | 2 | A 可归档（原位留 stub 即可） |
| `m3-2026-10-13` | `m3-v4-20261026` | 27.0 KB | 14 | 1 | 1 | 12 | B 先改现役台账 |
| `m3-v2-2026-10-17` | `m3-v4-20261026` | 30.0 KB | 14 | 0 | 1 | 13 | C 先改 patches 内交叉引用 |
| `m3-v3-2026-10-19` | `m3-v4-20261026` | 15.6 KB | 7 | 0 | 0 | 7 | A 可归档（原位留 stub 即可） |
| `m3-dwc3-20261104` | `m3-dwc3-v7-20261106` | 69.8 KB | 10 | 0 | 4 | 6 | C 先改 patches 内交叉引用 |
| `m3v5-20261030` | `m3v5-fix-20261030` | 25.3 KB | 21 | 0 | 1 | 20 | C 先改 patches 内交叉引用 |
| `m4-camss-2026-10-13` | `m4-camss-v2-20261031` | 24.2 KB | 15 | 0 | 2 | 13 | C 先改 patches 内交叉引用 |
| `m4-camss-series-20261027` | `m4-camss-series-20261029-v3` | 84.5 KB | 11 | 0 | 0 | 11 | A 可归档（原位留 stub 即可） |
| `m4-camss-series-20261028` | `m4-camss-series-20261029-v3` | 100.2 KB | 20 | 0 | 2 | 18 | C 先改 patches 内交叉引用 |
| `m4-camss-series-20261028-v2` | `m4-camss-series-20261029-v3` | 98.8 KB | 17 | 0 | 2 | 15 | C 先改 patches 内交叉引用 |
| `m6-b5-p4-20261026` | `m6-b5-p4-rfc-20261027` | 47.6 KB | 9 | 0 | 1 | 8 | C 先改 patches 内交叉引用 |
| `m6-dsi-pll-v2-20261113` | `m6-dsi-pll-v2-20261113-sent-20261117` | 8.8 KB | 8 | 0 | 2 | 6 | C 先改 patches 内交叉引用 |
| `m8-mdss-v3-20261102` | `m8-mdss-v5-20261114` | 40.8 KB | 3 | 0 | 0 | 3 | A 可归档（原位留 stub 即可） |
| `m8-mdss-v4-20261113` | `m8-mdss-v5-20261114` | 13.1 KB | 5 | 0 | 1 | 4 | C 先改 patches 内交叉引用 |
| `novatek-nt36536-panel-v1-20261201` | `novatek-nt36536-panel-v2-20261201` | 38.8 KB | 4 | 2 | 0 | 2 | B 先改现役台账 |
| `q28-dispcc-2026-10-22` | `q28-dispcc-v2-20261029` | 7.2 KB | 17 | 1 | 1 | 15 | B 先改现役台账 |
| `wl2868c-20261028-v2` | `wl2868c-v12-20261117` | 4.8 KB | 3 | 0 | 0 | 3 | A 可归档（原位留 stub 即可） |
| `wl2868c-v2-20261029` | `wl2868c-v12-20261117` | 24.5 KB | 4 | 0 | 0 | 4 | A 可归档（原位留 stub 即可） |
| `wl2868c-v2b-20261030` | `wl2868c-v12-20261117` | 24.9 KB | 10 | 0 | 0 | 10 | A 可归档（原位留 stub 即可） |
| `wl2868c-v4-20261031` | `wl2868c-v12-20261117` | 28.0 KB | 8 | 0 | 0 | 8 | A 可归档（原位留 stub 即可） |
| `wl2868c-v5-20261102` | `wl2868c-v12-20261117` | 29.1 KB | 11 | 0 | 0 | 11 | A 可归档（原位留 stub 即可） |
| `wl2868c-20261104-v6` | `wl2868c-v12-20261117` | 44.7 KB | 9 | 0 | 2 | 7 | C 先改 patches 内交叉引用 |
| `wl2868c-v7-20261106` | `wl2868c-v12-20261117` | 64.0 KB | 5 | 0 | 1 | 4 | C 先改 patches 内交叉引用 |
| `wl2868c-v9-20261107` | `wl2868c-v12-20261117` | 23.3 KB | 7 | 0 | 0 | 7 | A 可归档（原位留 stub 即可） |
| `wl2868c-v10-20261111` | `wl2868c-v12-20261117` | 27.8 KB | 2 | 0 | 0 | 2 | A 可归档（原位留 stub 即可） |
| `wl2868c-v11-20261113` | `wl2868c-v12-20261117` | 27.9 KB | 5 | 0 | 1 | 4 | C 先改 patches 内交叉引用 |

### 3.1 A 类 23 件（3.4 MiB，最省事的一批）

`aw86927-20261027` · `aw86927-20261027-v2` · `aw86927-v3-prep-20261124` · `camss-csiphy-24-20261115` ·
`dwc3-v9-20261113` · `dwc3-v10-20261118` · `dwc3-v15-20261125` · `elden-dts-v8-prep-20261121`（1.8 MB，本批最大）·
`elden-dts-v8-20261125` · `elden-dts-v9-prep-20261124`（0.9 MB）· `elden-dts-v11-20261126` · `haptics-v2-20261113` ·
`haptics-v2-20261117` · `m3-v3-2026-10-19` · `m4-camss-series-20261027` · `m8-mdss-v3-20261102` ·
`wl2868c-20261028-v2` · `wl2868c-v2-20261029` · `wl2868c-v2b-20261030` · `wl2868c-v4-20261031` ·
`wl2868c-v5-20261102` · `wl2868c-v9-20261107` · `wl2868c-v10-20261111`

**注意**：A 类里两件是 1.8 MB / 0.9 MB 的 `*-prep` 目录（`elden-dts-v8-prep` / `v9-prep`），体积占了 A 类 79%；
它们被引用仅 9 / 2 处，全部在 `reports/` 与 `TASKS/sessions/`（历史面）。

### 3.2 B 类 11 件（先改现役台账，3.3 MiB）

| 目录 | 现役台账引用点（逐文件） |
|---|---|
| `aw88461-20261201` | `INDEX.md` · `TASKS/UPSTREAM.md` |
| `aw88461-20261201-v2` | `INDEX.md` · `TASKS/UPSTREAM.md` |
| `dwc3-v10-20261120` | `TASKS/UPSTREAM.md` |
| `dwc3-v11-20261121` | `TASKS/dim/D2.md` |
| `dwc3-v14-20261124` | `TASKS/dim/D2.md` |
| `dwc3-v16-20261125` | `TASKS/UPSTREAM.md` |
| `elden-dts-v9-20261126` | `TASKS/UPSTREAM.md` |
| `elden-dts-v10-20261126` | `TASKS/UPSTREAM.md` · `TASKS/dim/D2.md` |
| `m3-2026-10-13` | `TASKS/UPSTREAM.md` |
| `novatek-nt36536-panel-v1-20261201` | `TASKS/NEXT.md` · `TASKS/UPSTREAM.md` |
| `q28-dispcc-2026-10-22` | `TASKS/UPSTREAM.md` |

> 这 11 件的共同点：它们是**M 表「历次 vN 枚举」正文**里的被引件，正是 `.pi/plans/2026-12-01-文档精简候选清单.md`
> §2「需确认」组（M 行状态格下沉）的同一批对象。两件事必须**同一批裁定**，否则改一半 = 新的漂移。

## 4. 真要执行时的口径（本轮**未执行**，供裁定时照做）

1. **形态**：`mv patches/upstream/<dir> archive/topics/patches-upstream/<dir>/`（同 fs rename；`git mv` 会让 diff 可读，但会重写 53 个目录的全部文件 → 先确认 `.gitignore`/`.gitattributes` 无碍），
   并在原路径写一行 `README.md`：`→ 已代次归档（<日期>）：archive/topics/patches-upstream/<dir>；当前件 = <现行件>`。
   **留 stub 是硬要求**（零引用件 = 0，直接 mv 必留悬空路径）。
2. **顺序**：A（23 件，先 stub）→ C（19 件，改兄弟目录引用后再 stub）→ B（11 件，等 M 表下沉裁定同批做）。
3. **门禁**：每个批次后跑 `python3 scripts/reports-orphan-check.py --check`、`bash scripts/check-doc-assets.sh`、
   `python3 scripts/msg-style-check.py`（若动了 patch 正文）、`bash scripts/check-doctor.sh` 全量（FAIL=0）。
4. **回滚**：一批一个 commit，`git revert` 即回滚（`git mv` 可逆）；不要 `rm`。
5. **不要在设备窗口内做**：`patches/upstream/` 是在飞系列的发送源，`SEND-TEMPLATE.sh`/`send-preflight` 直接读目录名。
   归档必须在「投递暂停令」有效期内做，或先确认这些族**全部已投且不再发 vN**。

## 5. 复现命令（本轮实测）

```sh
cd /home/xuqianhui/y700-elden
ls -d patches/upstream/*/ | wc -l                              # 116 个目录（+2 个文件 = 118 条目）
du -sb patches/upstream/*/ | awk '{s+=$1} END {print s/1048576" MiB"}'   # 全量体积
# 单件引用检查（必须 -z，见 §1.3）
git grep -z -l -F -e 'patches/upstream/dwc3-v10-20261120' | tr '\0' '\n' | grep -v '^patches/upstream/dwc3-v10-20261120/'
# 归族/排序/分类 = 本文件 §3 表的生成口径（内联 python，见下）
```

归族与分类用的是**一段内联 python**（不落脚本：本 lane 的交付物是清单，不是工具；若要固化成
`scripts/patch-dir-audit.py` 需另立任务）。等价核心逻辑：

```python
import os,re
def fam(n):
    prev=None; x=n
    while x!=prev:
        prev=x
        x=re.sub(r'-(?:19|20)\d{6}$','',x); x=re.sub(r'-(?:19|20)\d{2}-\d{2}-\d{2}$','',x)
        x=re.sub(r'-sent(?:-(?:19|20)\d{6})?$','',x); x=re.sub(r'-(?:prep|draft|rfc|resend|fix)$','',x)
        x=re.sub(r'-v\d+[a-z]?$','',x)
    return x
```

## 6. 本轮交付状态

- **未 mv、未删除任何文件**（`git status --porcelain` 只多出本清单文件本身与同批 B 段新文件）。
- 未跑 `check-doctor.sh` 全量（派工单口径：父代理串行跑）。
- 未改 `patches/upstream/README.md`（本轮不新增工具/规则，只登记候选）。
