# droid-juicer `lenovo,elden.toml`：配置已按本机事实写出，**端到端抽取未验通**（阻塞原因已定）

> 2026-12-03T11:2x–12:0xZ。目标 = 给 `mobian1/droid-juicer` 补一台 Lenovo Y700 Gen 4 的配置，
> 让不可再分发的固件在别人的机器上从 Android vendor 分区里抽出来。**未 push、未开 MR**。

## 1. 已完成（可复核的硬事实）

- 设备 DT `compatible` = **`lenovo,elden`**（`/proc/device-tree/compatible` 首项）⇒ 配置文件名 `lenovo,elden.toml` 正确。
- 16 件逐条对着 `versions/firmware-manifest.tsv` 的 `vendor-only` 行（每条都带 `android-vendor:vendor_a:/vendor/firmware/<path>` 来源）：
  `ath12k/PEACH/hw2.0` **8 件**、`qca` **5 件**（brhbtfw20/brhbtnv20/brhperifw20/brhperinv20/tmel_peach_20）、`awinic` **1 件**（y700-gen4-speakers）、
  `qcom/vpu` **1 件**（vpu35_p4）、根目录 **1 件**（novatek_ts_csot_3k_fw.bin）。**不含** `qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin`（来源未定案，manifest 记 `unknown`）。
- 配置已写：`out/droid-juicer-elden-20261203/lenovo,elden.toml`（TOML 解析通过：5 组 / 16 件），格式照 `google,blueline.toml` 口径（`partition/origin/destination/files`）。
- 已投到设备的 `/usr/share/droid-juicer/configs/lenovo,elden.toml`（sha `b5dfe221…`）。

## 2. 未完成：端到端抽取（两次阴性，原因分层）

| 尝试 | 做法 | 读数 |
|---|---|---|
| A | 直接 `droid-juicer -d lenovo,elden` | `ERROR … Unable to find device file for partition vendor!` ⇒ 本机 vendor **不是** `/dev/disk/by-partlabel/vendor`，它是 `super`（`/dev/sda10`）里的动态分区 |
| B | `scripts/android-super.py list /dev/sda10` 取 vendor 偏移（准备 dm-linear） | `error: primary slot 0: beyond EOF; backup slot 0: beyond EOF` ⇒ 本机 super 的 liblp 元数据在**为 Linux 回收空间**时已不可读（不是标准 liblp 布局） |
| C | 假 vendor：ext4 镜像 loop 挂载 + `/dev/disk/by-partlabel/vendor` 软链 + 空 postprocess，删掉一个目标件再跑 | `droid-juicer` 退出 0 但**什么都没抽**（`dj.out` 空、被删的 `qca/brhbtnv20.bin` 仍 MISSING）⇒ 该路径下工具未落盘，**原因未定**（可能：destination 基目录不是 `/usr/lib/firmware`、或它要求真实分区/挂载点、或 0.4.3 对 loop 设备不认） |

⇒ **诚实结论**：配置本身有事实依据，但「droid-juicer 在我们这台机器上能把这 16 件抽出来」**没有证据**。按项目纪律不得写成已验证。

## 3. 现场已恢复

- 被 C 步骤删掉的 `qca/brhbtnv20.bin` 已从仓内 `backup/fw/bluetooth/image/brhbtnv20.bin` 还原，sha `f91354b0…`（= manifest 值）。
- 设备侧清理：`/dev/disk/by-partlabel/vendor` 软链已删、测试 loop 已 detach、`/tmp/dj-*` 与 `/tmp/android-super.py` 已删、`/etc/droid-juicer/config.toml` 已还原（postprocess 两条命令在位）。
- 复核：`qca/` 五件与 `ath12k/PEACH/hw2.0` 八件 sha 与 manifest 一致；`systemctl --failed` = 0。

## 4. 下一会话从这里继续（判据先定，再动手）

1. **先定工具行为**（不需要设备）：读 `droid-juicer` 0.4.3 源码里 `partition` 解析与 destination 基目录的来源（`/etc/droid-juicer/config.toml` 是否要 `mount_point` 之类），并看它是否支持 super 动态分区；把「loop + by-partlabel 软链」这条路为什么静默不落盘查清。
2. **再判能不能在本机真验**：若工具只认真实分区，本机 super 元数据已不可读 ⇒ 只能靠「拿别人的 Android 机器/完整 super 镜像」验证；那就把「未验」写进 MR 描述，而不是硬凑。
3. **MR 文本**（cheap，可先做）：`configs/lenovo,elden.toml` + 一段说明（16 件不可分发、vendor 路径来自本机 manifest、动态分区机器需 distro 侧先暴露 `vendor`）。
