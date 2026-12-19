# Denial 线：elden 按 Denial Mobile 形状重建与上游设备支持（2026-12-18 立）

> 用户 2026-12-18 指令：「这次先走 denial 线：把本地驱动、内核等按 Denial Mobile 的形状跑通，能提 issue/PR 设备支持的尽量提」。
> 前置事实：`reports/linux-rebuild-plan-20261218.md`（Linux 根被覆盖、设备在 fastboot）、`archive/20261219-denial-line/denial-ecosystem-findings-20261218.md`（生态调研）。

## 0. 目标与验收

- **G-D1 设备可用**：设备开机进 Linux（先 vk212 参考内核 + 根，恢复取证面）。
- **G-D2 内核形状**：`denialwm/linux-perpetua`（`perpetua/v7.3`）上有 `devices/elden/` + 板级 DTS + 缺失驱动，能构建 `Image/modules/dtbs` 并过 `devices/check`、`devices/handoff/test`。
- **G-D3 整机形状**：phonewave `devices/elden/`（device.toml、boot/tail、README）+ boot.img 带模块/固件尾；`init_boot_b` 用共享 early userspace；根在 `userdata`/`denial` 分区上跑 Denial Mobile（Arch Linux ARM + Denial + phonewave 服务）或等价物。
- **G-D4 上游件**：linux-perpetua 设备 PR（按 `.github/CONTRIBUTING.md`）、phonewave 设备 PR、denial 只能提 issue；全部走 `upstream-gate`（全局规则 42）并留 SENT 台账。

## 1. 已完成（本轮）

- **LUN0 GPT 最终布局（2026-12-18 20:45，16 项）**：在 Limbus 捕获线要求下保留最小安卓集——`super`(22 GiB, 90504..5857671)、`vbmeta_system_a/b`(各 64 KiB)、`metadata`(64 MiB)、新 `userdata`(64 GiB, 5874688..22651903)；其后 `denial`(22651904..123869178, **386.11 GiB**, 4 MiB 对齐)；尾部 `pstoreblk`(8 MiB, 123869179..123871226)。删 `linux17/rawdump/pstoredump/旧 userdata`；LUN4 **未动**（a 槽安卓捕获、b 槽 Denial）。主/备表读回逐字节一致 + 设备端 sha256 一致（`3c158ad6…` / `dfe2768d…`）。详见 `archive/20261219-denial-line/denial-layout-20261218.md`；回退 = `backup/HA2EXB0E-16+512/edl-apply-readback-20261218-204510/rollback/`。
- **设备在 fastboot**（`HA2EXB0E fastboot`，20:47 CST）；`denial` 尚未写文件系统（等 rootfs 备好）。
- **护栏（2026-12-18 20:5x）**：canonical GPT 入库 `DEVICE/gpt-denial-limbus64/`；`scripts/elden-gpt-guard.py`（check/restore/self-test 6/6）；`scripts/make-stock-guarded-xml.py`（self-test 4/4）；`t2-stock-lun45.sh` 改用护栏 XML + 写后 guard（exit 8）；`android-ksu-flash.sh` §2b fastboot 三值护栏 PASS。详见 `archive/20261219-denial-line/denial-layout-20261218.md` §5。
- **主机侧备料**：`~/src/denial/phonewave`（上游 main）；`~/src/denial/linux-perpetua` 浅克隆进行中（perpetua/v7.3）。

## 2. 阻塞 / 下一步

- 无人工阻塞。下一步：S2 用参考内核 vk212 起机取证（S4 flash `boot_b`，先给旧 minbase 或新 Denial 根写到 `denial`），同步推进 linux-perpetua `devices/elden` 端口。

## 3. 后续阶段（建议顺序）

1. **S1 设备起机 + Step 0 取证**（add-device skill）：vk212 参考内核起机，抓 stock `/sys/firmware/fdt`（或从 `vendor_boot_b`/`dtbo_b` 重建并标记 reconstructed）、`/proc/iomem` 内核物理范围、`.config`/模块表、功能矩阵。
2. **S2 linux-perpetua 设备端口**：读 `devices/README` + `.claude/skills/add-device/SKILL.md`（已缓存 `/tmp/lp-add-device.md`）：
   - 以 `sm8750.dtsi`（perpetua/v7.3）+ `sm8750-oneplus-erhai.dts` 为模板，把本地 `sm8750-lenovo-elden.dts`（`out/kernel-r102/wt/...`）移植过去；补 `/chosen/fdt-handoff`。
   - `devices/elden/{device,kernel.config}`；缺失驱动按「先 upstream cherry-pick、再参考核重写」逐项入；`devices/check` / `devices/handoff/test` / checkpatch 三闸。
3. **S3 phonewave `devices/elden/`**：`device.toml`（tablet/sm8750/dt = `qcom/sm8750-lenovo-elden.dtb`，显示/触控/rtc/haptics 事实）、`boot/build-boot.sh`、`boot/tail/phone.conf`（sensors=adsp、rtc-offset?）、`stock-firmware.conf`；固件从本机 stock 分区（`backup/official-rom-15.10.259`、`backup/stock-elden`）提取并 SHA256SUMS 固定。
4. **S4 Denial Mobile 实机**：`init_boot_b` 用共享 early userspace（8 MiB 分区已有）；根写入 `userdata`（256.7 GiB，或用 `denial` 分区名）；`boot_b` 用 linux-perpetua `android-gki` 打包带 erofs tail 的 boot.img；起机验收（Denial mobile shell/触控/OSK/旋转/音频/WiFi/droidloom）。
5. **S5 上游提交**：`upstream-gate check` 出 receipt → linux-perpetua device PR（含 CONTRIBUTING 要求的设备说明、构建/检查/handoff 输出、功能清单、AI 模型披露、stock tree 附件）；phonewave devices/elden PR；denial issue（仅 issue）。

## 4. 关键事实与指针

- 设备：TB322FC / elden / SM8750P；LUN0 GPT 见 §1；LUN4（boot 链）有 `boot_a/b`、`init_boot_a/b`（8 MiB）、`vendor_boot_a/b`、`dtbo_a/b`、`vbmeta_a/b`。
- 本地参考内核树：`out/kernel-r102/wt`（7.4-rc6 + `elden 0001/13…0018`，HEAD `0c176e8fd`，UTS `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`）。
- 板 DTS：`out/kernel-r102/wt/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts`（`compatible = "lenovo,elden", "qcom,sm8750"`；面板 `csot,pp8807hb1-1`/`novatek,nt36536`；触控 `novatek,nt36536-ts`）。
- 上游模板：`devices/erhai`（OnePlus Pad 3，同为 SM8750，`sm8750-oneplus-erhai.dts`）、`devices/iceland`（OnePlus Pad 4，NT36536、sensors=adsp、rtc-offset=on）。
- 已完成调研：`archive/20261219-denial-line/denial-ecosystem-findings-20261218.md`；设备重建方案：`reports/linux-rebuild-plan-20261218.md`。
- 上游契约：`/tmp/lp-add-device.md`（可从仓库 `.claude/skills/add-device/SKILL.md` 重取）、`denialwm/linux-perpetua/.github/CONTRIBUTING.md`。
