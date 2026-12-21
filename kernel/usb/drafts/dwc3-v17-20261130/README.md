# dwc3 v17 备料（2026-11-30）—— v16 对 v7.4-rc5 的 rebase 重出，未投递

- 任务：T69 ③ —— v16（2026-11-26T14:23Z 已投，sashiko no issues，等 Thinh/Greg）的
  基座被大改（Thinh End Transfer 重构 + dwc3-qcom glue/extcon 重排）⇒ 重放到最新上游。
- 目标树：**v7.4-rc5 = `fe6ff8d5d675c01793b9f051d16055dd4aa75244`**（TUNA shallow fetch，
  2026-11-30 现查最新 `v7.4-rc*`；v16 基线是 rc3 = aebb727447）。
- 工作树：`/tmp/dwc3-v17`（detached 于 rc5；上游仓 `wt/linux-7.4-rc3/.git`（坏 HEAD 的 shallow 仓，
  本轮只 fetch 了 rc4/rc5 两个 tag、修 HEAD 之外的任何东西都没动）。
- 结果：**三枚全部零冲突**（`git am` rc=0；`patch -p1 --fuzz=0 --dry-run` rc=0，无 fuzz 无 offset）。
  与 v16 的 diff 段对比：
  - 1/3、2/3 **逐字节相同**；三枚 patch-id 与 v16 完全一致
    （`4aa77681f9b6` / `5688adec43ea` / `60721b9fb7fb`）。
  - 3/3 恰好 6 行元数据差异：core.c/core.h 两条 `index` 行（pre-image 换成 rc5 的）
    + core.h 四个 hunk 的 `@@` 行号 +1（Thinh 的 End Transfer 在 core.h:774 加了
    `DWC3_EP_PENDING_NOOP_START`，把我们 hunk 往下顶了一行）。**正文零变化**。
- 基座变化逐条回应（细节在 cover `Changes since v16`）：
  1. Thinh End Transfer 7 枚：只碰我们 core.h 的两行外围（NOOP 标志 + `dwc3_remove_requests()`
     签名加 `bool interrupt`）；本系列**不调用** `dwc3_remove_requests()`、不碰 gadget 路径 ⇒ 无语义冲突。
  2. dwc3-qcom glue 重排（runtime-suspend 回调、extcon 出 glue 进 `dwc3-qcom-legacy.c`）：
     本系列不碰 qcom glue；重排后的 `dwc3-qcom.o`/`dwc3-qcom-legacy.o`/`dwc3-generic-plat.o`
     对着补丁后的 core.h 编译通过。
  3. 我们改的 6 个文件里 rc3→rc5 的上游净变化 = **3 行**（core.c 的
     `mutex_init(&dwc->connect_mutex)` + core.h 的两行），全部在 hunk 之外；
     binding/class.c/drd.c/debugfs.c 两代基线逐字节相同。
  4. v16 无维护者回信（收件箱 SINCE 2026-11-22 = 0，2026-11-30 现查；lore/patchwork
     本轮被 Anubis 挡，归档不可达——cover 第 4 条如实写明检索范围）。
- **Assisted-by 披露**：v15/v16 cover 承诺的「整套重出时把 per-patch AI 披露补回三枚」
  在本轮兑现——每枚 tearline 下都有 `*** AI-assistance disclosure ***` 段；cover 披露段保留。
- 文件：`v17-0000-cover-letter.patch`（重写开头 + `Changes since v16` + 门禁表更新 + 历代 changelog 照抄）
  + `v17-000{1,2,3}-…patch`（diff 段 = v16 内容，tearline 下加 rebase 说明 + 披露段）。
- 投递：**未发**（本轮禁止发信）。放行后建议沿用 v16 口径：`To: Thinh Nguyen`，
  `Cc: gregkh + linux-usb + robh/krzk+dt/conor+dt/devicetree/linux-arm-msm/lkml`，新线程。
- 门禁数字（命令与原始输出见 `../../../archive/20261219-reports-old/dwc3-v17-rebase-20261130.md`）：
  | 门 | 结果 |
  |---|---|
  | G1 apply | `git am` 3/3 rc=0；`patch --fuzz=0 --dry-run` 3/3 rc=0，无 fuzz/offset |
  | G2 checkpatch `--strict` | 0E/0W/0C ×3（122 / 63 / 624 行） |
  | G3 build | defconfig + `make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- drivers/usb/dwc3/ drivers/usb/roles/` rc=0（22 对象，含重排后 qcom glue 三件）；`W=1` rc=0 |
  | G4 dt_binding_check（定向） | rc=0，0 诊断 |
  | G5/G6 dtbs_check / 样例 | 未重跑（binding 与 v16 逐字节同，v16 判定继续有效） |
  | G7 上机 | **未做**：rc5 基座镜像尚未上板；cover 已如实写「planned before merge」 |
- build slot：`build-slot take y700-elden:dwc3v17 --jobs 8` → 收工 `drop`（本轮已闭环）。
- 回退：本目录整体删除即可；`/tmp/dwc3-v17`、`/tmp/dwc3-v17-plain`、`/tmp/kb-dwc3-v17` 为临时产物可删；
  `wt/linux-7.4-rc3/.git` 里只新增了 `refs/tags/v7.4-rc4`、`refs/tags/v7.4-rc5` 两个 tag。
