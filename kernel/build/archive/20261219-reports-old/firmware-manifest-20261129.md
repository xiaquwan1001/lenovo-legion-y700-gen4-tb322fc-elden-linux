# 固件台账落地（firmware-manifest）— P3 lane，2026-11-29

> 上游事实底稿 = `archive/20261219-reports-old/align-firmware-inventory-20261129.md`（本报告不重做任何来源/上游判定，只把现态清单化并接门）。
> 本轮设备侧**全程只读**（find / xargs sha256sum / dpkg -S / stat，经 `ssh elden-root`），未装删写任何设备文件。

## 1. 台账

`versions/firmware-manifest.tsv`：**121 件 / 48 199 678 字节**（设备 `du -sh /lib/firmware` = 43M，与逐件 size 和一致）。
列 = `path\tsha256\tsize\tsource\tadded_date\treplaceability\tnote`；`path` = 相对 `/lib/firmware`。
基准数据一次取全：`ssh elden-root 'cd /lib/firmware && find . -type f -print0 | xargs -0 sha256sum'` + `find -printf '%P\t%s\t%TY-%Tm-%Td'`；`dpkg -S /lib/firmware` 全树 0 命中（复现底稿结论 ⇒ 100% 手工注入，无包管兜底）。

### replaceability 三类计数（底稿①表逐域转录）

| replaceability | 件数 | 覆盖域 |
|---|---|---|
| `upstream`（上游有可直接取） | 101 | adsp/cdsp 全族（含 dtb/jsn，41+20 段）、gen80000_{aqe,gmu,sqe}（`.zst` 与未压双份）、SM8750-MTP/QRD tplg、regulatory.db*（wireless-regdb 系） |
| `vendor-only` | 18 | ath12k/PEACH 8 件、qca 5 件（tmel_peach 等）、awinic 2、novatek 触屏、Lenovo-Y700-Gen4-tplg、vpu35_p4.mbn |
| `unknown`（待人工确认） | 2 | `qcom/sm8750/gen80000_zap.mbn`（底稿 GPU 行只判了三件，zap 未判定）、`skl_hda_dsp_generic-tplg.bin`（底稿杂项行未判定） |

source 取值口径：vendor 提取件 = `android-vendor:vendor_a:/vendor/firmware/<path>`（**注意：vendor_a 内的确切路径是按 droid-juicer 镜像惯例推断，本轮设备上 vendor 分区未挂载、无法逐件核验**；regulatory 双份与 skl_hda source=`unknown`，note 里注明）。
`added_date` = 文件 mtime；ath12k/PEACH 7 件 mtime 为 epoch0 → `unknown`。

## 2. 双向门

`scripts/firmware-audit.sh`（POSIX sh）：`--check`（默认）= ① 盘→表（每个文件在表且 sha 一致）+ ② 表→盘（每条在盘且 sha 一致）+ ③ replaceability 计数摘要；退出码 0/1/2（环境错）/77（ssh 不可达诚实 SKIP）。`--selftest` = mktemp 夹具，正例绿 + 三阴性（改 sha / 表多 ghost 行 / 删表行）各自判红。设备侧只用只读命令。

doctor 接门：`scripts/doctor/36-firmware-manifest.sh`（编号 35 之后下一个空号），已注册进 `scripts/check-doctor.sh` 的 `ALL`（**只进全量档**——--check 需 ssh，~1.4 s 实测；fast 档保持纯 host）。语义转译：selftest 失效/台账坏 = FAIL；--check rc=1（漂移）= FAIL；rc=77（设备不可达）= warn SKIP。

### 使用方法

- 日常收尾：`bash scripts/check-doctor.sh --only 36`（或全量 doctor 自动带）。
- 单独跑：`bash scripts/firmware-audit.sh --check`。
- **换固件/新注入件后**：先在设备上完成操作并回归，然后更新 `versions/firmware-manifest.tsv` 对应行（sha256/added_date/note），重跑 `--check` 应回绿；台账更新是记账动作，不代替底稿的判定流程。

### 自测原始输出（本轮实跑）

```
$ bash scripts/firmware-audit.sh --selftest ; echo rc=$?
[ok] SELFTEST 正例：一致夹具绿
[ok] SELFTEST 阴性1（改 sha）判红 ✓
[ok] SELFTEST 阴性2（表多 ghost 行）判红 ✓
[ok] SELFTEST 阴性3（删一行表）判红 ✓
rc=0
$ bash scripts/firmware-audit.sh --check ; echo rc=$?
[info] 设备 = elden-root:/lib/firmware，台账 = versions/firmware-manifest.tsv
[ok] ① 盘→表：设备 121 个文件，未记账 0，sha 不一致 0，坏行 0
[ok] ② 表→盘：台账 121 条，盘上缺失 0，sha 不一致 0，坏行 0
[info] ③ 台账按 replaceability 计数：upstream=101 unknown=2 vendor-only=18
rc=0
$ FW_SSH=nosuchhost.invalid bash scripts/firmware-audit.sh --check ; echo rc=$?
[SKIP] 设备 nosuchhost.invalid 不可达（ssh 失败）—— 本次未核，不当 PASS
rc=77
```

## 3. 待人工确认（不阻塞门，只记 unknown）

1. `qcom/sm8750/gen80000_zap.mbn` 上游有无（对齐报告未判定）；
2. `skl_hda_dsp_generic-tplg.bin` 上游有无（对齐报告未判定）；
3. `regulatory.db*` 四件的包归属：dpkg -S 未命中但系 wireless-regdb 系手工拷贝，source 暂记 `unknown`；
4. vendor_a 内确切路径为惯例推断（vendor 分区本轮不可见），后续 vendor 提取批次若有日志可逐件校正。

## 结论

- 设备 43 MB / 121 件手工固件已全部落账 `versions/firmware-manifest.tsv`（一次 ssh 取全，sha256 基准），双向门 `--check` 本轮实测绿。
- 门已接 doctor §36（全量档），自检含三阴性反作弊；设备不可达时 rc=77 诚实 SKIP，不假绿。
- Verify：
  ```
  bash scripts/firmware-audit.sh --selftest   # rc=0
  bash scripts/firmware-audit.sh --check      # 有设备时 rc=0；无设备 rc=77
  bash scripts/check-doctor.sh --only 36      # FAIL=0
  ```

产物绝对路径：
- `/home/xuqianhui/y700-elden/versions/firmware-manifest.tsv`
- `/home/xuqianhui/y700-elden/scripts/firmware-audit.sh`
- `/home/xuqianhui/y700-elden/scripts/doctor/36-firmware-manifest.sh`
- `/home/xuqianhui/y700-elden/archive/20261219-reports-old/firmware-manifest-20261129.md`（本文件）
