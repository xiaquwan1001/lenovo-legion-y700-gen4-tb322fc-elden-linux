# iris 本机件重放到 v7.4-rc5（2026-11-30，主机侧，无设备）

基座：**v7.4-rc5 `fe6ff8d5d675`**（`wt/linux-7.4-rc3` 仓 tag，worktree `/tmp/iris-rc5`）。
本机 iris 改动的 canonical 形态 = `build/daily`（7.3.1 `4da9a8b6`）工作区 dirty 部分
（`git diff HEAD -- drivers/media/platform/qcom/iris/`，12 文件 +339/−36）。

## 件表（改 / 删 / 等）

| 件 | 判定 | 证据 |
|---|---|---|
| **0001** DRC/seek/START 组（= 上游 patchwork 1222157 的 7.3.1 backport，11 贴合 1） | **改**（重放到 rc5） | 10/11 hunk 对 rc5 `--fuzz=0` 原样过；唯一失败 = iris_vdec.c 插入 `iris_vdec_update_min_capture_bufs()` 的 hunk，纯上下文冲突（rc5 把 `[IRIS_FMT_*] = ` 下标格式表改成裸值表），手工重排上下文、插入行零改动 |
| **0002** colorspace 默认值（v4l2-compliance 系列 2/3 的 v3 形态） | **仍缺，原样重放** | rc5 `iris_vdec.c:52` 仍是 `V4L2_COLORSPACE_DEFAULT`；v3 对裸 rc5 `--fuzz=0` rc=0，对 0001 之后 rc=0（1 hunk offset 12） |
| v4l2-compliance 1/3（bus_info `platform:`） | **删**（上游已有） | rc5 `iris_vidc.c:487` 已是 `"platform:%s:%s"`；= 上游 `1facae9bc3c1`（Vishnu Reddy，2026-09-29） |
| v4l2-compliance 3/3（CAPTURE-only crop seed） | **删**（上游 s_fmt 重写取代） | rc5 `iris_vdec_s_fmt()` 两个 switch 分支都无条件 seed `inst->crop`（v3 commit message 引 iris_vdec.c:271-274/:309-312 @rc3，rc5 同） |
| dirty-16（replay-0003）的 iris "7.3-API adaptation"（`iris_get_int_buf_tbl` helper + `void iris_destroy_internal_buffer`） | **删**（上游早已有） | 7.3.1 基座就已含该重构（build/daily 对 HEAD 的 diff 里**没有**这些 hunk——replay-0003 的基座更老）；rc5 `iris_buffer.c:495/:651`、`iris_buffer.h:115` 现查吻合 |
| 板级 `&iris { status = "okay"; }`（elden.dts） | **等** | rc5 `sm8750.dtsi:3231` iris 节点仍 `status = "disabled"`、无 firmware-name；`arch/arm64/boot/dts/qcom/` 无 elden 文件（M3-DTS 仍 0 命中）——归 M3 lane，不入本系列 |

## 上游窗口事实（7.3.1 → v7.4-rc5）

- **`94d3305d990b055e1561e3b78275344b1f40c86e`**（2026-08-04 上游）：iris/venus 切到 generic PAS TZ API。
  rc5 `iris_firmware.c:7` = `#include <linux/firmware/qcom/qcom_pas.h>`，并新增固件 blob 代次扫描
  （`video-firmware.N.M`）。**与本系列 12 个文件零交集**（本机件不碰 iris_firmware/probe），
  但 rename 后的 vendor blob（`vpu35_p4.mbn` = signed vpu35_4v）能否过新代次扫描 + PAS 验签**只能上机验**（未验证面）。
- **series 1222157（DRC/seek/START，11 贴，2026-11-25）rc5 仍未合入**：rc5 全目录
  `early_capture` / `signal_eos` / `iris_vdec_update_min_capture_bufs` 均 0 命中。

## 门禁（2026-11-30 实测）

| 门 | 结果 |
|---|---|
| `patch -p1 --fuzz=0`（裸 rc5 依次 0001→0002） | **rc=0，零 offset 之外零噪声**，终态 +327/−35（12 文件） |
| `checkpatch.pl --strict` 0001 | **0E / 0W / 0C**（586 行） |
| `checkpatch.pl --strict` 0002 | **0E / 0C**；2 条 WARNING = `Unknown commit id '1facae9bc3c1'/'b530b95de22c'`——shallow 仓无这两个对象所致的元数据查询告警，非代码问题（v3 在含全历史的树上 0/0/0，见 V3-SEND.md §0） |
| `make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- -j8 drivers/media/platform/qcom/iris/` | **rc=0**（`LD [M] qcom-iris.o`；build-slot `y700-elden:iris-rc5 -j8`，已 drop） |
| `make M=... modules`（modpost/.ko） | **跑不了**：裸 rc5 同样失败（无全量内核 Module.symvers）——已用 pristine rc5 复跑证伪「补丁致败」，属环境限制，非补丁问题 |
| `scripts/qemu-full-chain-smoke.sh` | **未跑**：① 脚本硬编码 vk188 镜像（非 rc5 内核）；② QEMU virt 无 iris 硬件，驱动不 probe；本件验证面在 SM8750 设备（`fastboot boot` 窗口，本轮无设备） |

## 边界

- 0001 标 **NOT-FOR-UPSTREAM**：它是未合入上游系列的 backport，投递语义属 Neil Armstrong 的系列本身；
  本文件只解决「本机脏区在 rc5 上如何重建」。Signed-off-by 为占位。
- 0002 即已备好的 v3（代码区与已投 v2 逐字节同，v3 仅改 commit message；**未真发**，等解冻）。
- 未动 build/daily、build/replay-*、build/phoc*、build/droidloom*、TASKS/；未发任何邮件。
