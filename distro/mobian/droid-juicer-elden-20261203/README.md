# droid-juicer `lenovo,elden.toml` — **不新开 MR，已按裁决合流进 `!46`**

> 独立 reviewer 核验初判 = **FAIL / BLOCK**（`archive/20261219-reports-old/outbound-review-20261203.md` §3）。
> **2026-12-03 22:0xZ 用户裁决：按 Linux 内核规范与职责定** ⇒ 采纳 `!46` 口径，已合流并推送。

## 裁决口径（判据 = 驱动硬编码名 + Android 打包职责）

- **落位名由驱动决定，不能原名直取**：`ath12k/hw.h` 的 `ATH12K_AMSS_FILE="amss.bin"`、`ATH12K_M3_FILE="m3.bin"`、
  `ATH12K_AUX_UC_FILE="aux_ucode.bin"`、`ATH12K_REGDB_FILE_NAME="regdb.bin"`，BDF 走 `board.bin`/`board-2.bin`
  （`pci.c:1859` 的 `MODULE_FIRMWARE(.../PEACH/hw2.0/*)`）；`btqca` 硬编码 `qca/` 前缀；`iris` 请求 `qcom/vpu/vpu35_p4.mbn`
  （`iris_platform_vpu3x.c:48`）。⇒ 原厂 `amss20.bin`/`phy_ucode20.elf`/`bdwlan.elf`/`vpu35_4v.mbn` **必须 rename**。
- **源分区按 Android 打包职责**：DSP/PEACH 件在 `modem`（NON-HLOS），BT 在 `bluetooth`，触摸/awinic/GPU/VPU 在 `vendor`。
  支持证据：本机原厂 `vendor_a` 清单（`out/android-min-avb-20261118/inv-vendor_a.tsv`，4269 条）**没有**那批 PEACH 件。
- **不归 droid-juicer 的**：`board-2.bin` 由 `bdwlan.e01..e41` 拼装、ADSP/CDSP 的 split `.mdt+.bNN`、自研 tplg/haptic
  ⇒ 由板级固件包提供（`!46` 文件尾注释已列）。

## 已执行（2026-12-03T13:57Z）

| 动作 | 结果 |
|---|---|
| 合流补一条真实缺口 | `vendor/firmware/vpu35_4v.mbn` → `qcom/vpu/vpu35_p4.mbn`（设备侧 md5 `cec2092a…` 与仓内备份逐字节相同，`iris` 消费） |
| 推送 | `--force-with-lease` 到既有分支 `configs/lenovo-elden`：`ea9fe3d..b8795b9`（fast-forward），**未新开 MR** |
| MR `!46` | `opened` / 2 commits / `user_notes_count=1`（更新说明 note `4387231095`）/ `updated_at 13:57:37Z` |
| 本目录 | 本 toml = 线上 `b8795b9` 的同一份；`9 组 / 20 件 / 2 folders`，`tomllib` 解析通过 |

## 2026-12-27 追加修正（P1：Adreno destination）

- 源码语义复核（`device/reports/droid-juicer-46-source-audit-20261226.md` §4-F1）：`gen80000_{gmu,sqe,aqe}` 被
  `adreno_request_fw()` 以 `qcom/<name>` 请求，不会读 `qcom/sm8750/<name>`；只有 `gen80000_zap.mbn` 由板级 DT 指名。
- 推送 `--force-with-lease` 到既有分支：`b8795b9..03966c9`（新增 1 个 clean commit，未改写既有提交），**未新开 MR**。
- MR `!46`：3 commits / head `03966c9f`；本目录 toml 已同步为 `03966c9`（`10 组 / 20 件 / 2 folders`）。
- 未上机验证：设备无 `droid-juicer` 可执行文件/配置目录且 `droid-juicer.service` masked（诚实限定，MR note 已写明）。

> 回滚：`reset --hard ea9fe3d5` + `push --force-with-lease`，或关闭 `!46`；仓内 = `git checkout -- patches-userland/droid-juicer-elden-20261203/`。

## 仍未验（诚实限定）

- 整表 20 件的出处：本机只能复核 2 件（live `/lib/firmware` 的 vpu 与 ath12k 目录），其余依赖原厂清单与 `!46` 的分区判断。
- `MR-DESCRIPTION.md`（旧草稿，1420 C）**已作废**，不要用它开新 MR；`!46` 描述是权威文本。
