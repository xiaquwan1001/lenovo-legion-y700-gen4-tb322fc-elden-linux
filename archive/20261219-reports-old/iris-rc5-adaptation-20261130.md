# iris 本机件重放到 v7.4-rc5 —— 改/删/等绝对值（2026-11-30，主机侧，无设备）

- **触发**：T69 ④——上游 `94d3305d990b055e1561e3b78275344b1f40c86e`（2026-08-04）把 iris 切到 generic
  PAS TZ API，本地 dirty-16/iris rebase 风险待判。
- **基座**：v7.4-rc5 `fe6ff8d5d675`（`wt/linux-7.4-rc3` shallow 仓 tag；worktree `/tmp/iris-rc5`，保留未删）。
- **本机件的 canonical 形态**：`build/daily`（7.3.1 `4da9a8b69fc85`，只读）工作区 dirty 的
  `drivers/media/platform/qcom/iris/` 部分 = `git diff HEAD` **12 文件 +339/−36**（补丁全文留档
  `/tmp/local-iris-vs-731.patch`，733 行）。未动 build/daily 一字节。
- **产物**：`patches/upstream/iris-rc5-20261130/`（0001 + 0002 + README.md）。

## §0 一页结论：三条绝对值

| 判定 | 文件数 | 行数 | 证据 |
|---|---|---|---|
| **改**（重放到 rc5，产 0001+0002） | 12 | **+327/−35**（0001 = +306/−31，12 文件；0002 = +21/−4，1 文件） | 裸 rc5 依次 `patch -p1 --fuzz=0` rc=0；`make … drivers/media/platform/qcom/iris/` **rc=0**；checkpatch --strict 0001 **0E/0W/0C**、0002 0E（2 条 shallow 仓 commit-id 查询 WARN） |
| **删**（上游已有，不携带） | 3 组 | bus_info 1 行；crop-seed ~13 行（本地形态）；int_buf_tbl/void-destroy 重构（仅存在于 replay-0003 的老基座形态 +165/−131，对 7.3.1 基座本就不存在） | rc5 `iris_vidc.c:487`=`platform:`（上游 `1facae9bc3c1`）；rc5 s_fmt 双分支 seed crop；rc5 `iris_buffer.c:495/:651` 已含重构 |
| **等** | 4 项 | — | ① series 1222157（DRC/seek/START）rc5 仍未合入（rc5 `early_capture`/`signal_eos`/`update_min_capture_bufs` 全 0 命中）；② colorspace v3 已备未发（邮箱冻结）；③ 板级 `&iris status okay`（rc5 sm8750.dtsi 仍 disabled、无 elden.dts，归 M3）；④ 新 PAS 路径下 rename 固件的代次扫描/验签只能上机验 |

**编译 rc = 0**（指定门禁 `make drivers/media/platform/qcom/iris/`，-j8，build-slot 已 take/drop）。

## §1 本机 iris 改动到底是什么（先查清再谈 rebase）

`build/daily` dirty 区按逻辑分组（= 两条线，互相无重叠行）：

1. **DRC / seek / START 组**（= backport 上游 patchwork series **1222157**，Neil Armstrong，
   2026-11-25，11 贴；`patches/backport-iris-drc-1222157/0001-combined-applied-on-4da9a8b6.patch`，
   670 行 12 文件）：
   - `iris_vb2.c/h`：`iris_vb2_signal_eos()` helper（4 行内联抽出）、`vb2_start_streaming_called()`
     门（防 STREAMON 前的 buf_queue 提前补 EOS）、`sequence_out/cap` 清零、
     stop_streaming 期间的 `input_stopping` 窗口、DRC 状态位清理；
   - `iris_vdec.c/h`：`iris_vdec_update_min_capture_bufs()`（ctrl + min_reqbufs_allocation 二合一）、
     VP9 seek 的 no-op settings change（`vp9_seek_psc`/`iris_vdec_src_change_after_seek`）、
     FFmpeg 早开 CAPTURE 的 unchanged 首次 IPSC（`early_capture`/`iris_vdec_first_src_change_unchanged`）、
     unsignalled DRC 的 PSC_LAST 完成路径（`drc_unsignalled`/`iris_vdec_src_change_complete`）、
     `iris_vdec_drc_reconfigure()`（START 时补 `iris_alloc_and_queue_additional_output_int_bufs`）；
   - `iris_hfi_gen2_response.c`：output buffer 的 PSC_LAST 分叉（resume-in-place / unsignalled /
     常规三分支）、`handle_src_change` 记旧格式做比较、`read_input_subcr_params` 改用 helper；
   - `iris_hfi_gen1_response.c`：同 helper 化（gen1 路径等价改）；
   - `iris_hfi_gen2_command.c`：resolution 按固件原值发送（不再对齐后发送）；
   - `iris_buffer.c/h`：`iris_alloc_and_queue_additional_output_int_bufs()`（DRC 后补配固件持有的
     internal buffer）、buffer_done 的 LAST+ERROR 组合发 EOS；
   - `iris_common.c`：seek 不清 `last_buffer_dequeued`、streamon_output `v4l2_m2m_clear_state`；
   - `iris_instance.h`：5 个新 bool 字段；
   - `iris_vidc.c`：`V4L2_DEC_CMD_START` 在无 DRC/DRAIN 可恢复时直接返回（防 EBUSY）。
2. **v4l2 ABI 合规组**（`patches/upstream/v4l2-compliance-iris-20261127/`，v1 已投 2026-11-27）：
   bus_info 前缀（1/3）、colorspace 默认（2/3 → v2 已投 → v3 只改 message 未发）、crop seed（3/3）。

另：`patches/replay-20261229-lts/0003-*` 里的 iris 部分（"iris 7.3-API adaptation"）**不是**对 7.3.1
的增量——7.3.1 基座已含 `iris_get_int_buf_tbl`/`void iris_destroy_internal_buffer`，那一段只对
replay-0003 的更老基座（elden payload vk64 tree state）有意义，rc5 现查逐条吻合 ⇒ 与本 lane 无关。

## §2 逐枚 dry-run（`patch -p1 --fuzz=0 --dry-run`，对裸 v7.4-rc5）

| 枚 | 结果 | 处置 |
|---|---|---|
| backport-1222157 combined | **10/11 hunk 过**；iris_vdec.c hunk#1 FAILED@62 | **改**：上下文冲突唯一成因 = rc5 把 `static const u32 iris_vdec_formats_cap[] = { [IRIS_FMT_NV12] = … }` 下标表改成裸值表；插入内容（`iris_vdec_update_min_capture_bufs` 12 行）零改动，重排上下文后过 |
| v4l2 0002 v3（colorspace） | **rc=0** | **仍缺**，原样收编为 0002 |
| v4l2 0001（bus_info） | rc=0 但多余 | **删**：rc5 已是 `platform:`（上游 `1facae9bc3c1`）；重放只会 no-op 撞上下文 |
| v4l2 0003（crop seed） | 1/1 hunk FAILED | **删**：rc5 s_fmt 两个分支无条件 seed `inst->crop`，语义已被上游实现取代 |
| replay-0003 iris 部分 | 2 hunk FAILED（gen2_response@472、vdec@66） | **删**（对 rc5 而言全是上游已有内容的重复） |

## §3 必改件的具体改法（0001 唯一手工点）

文件：`drivers/media/platform/qcom/iris/iris_vdec.c`，`iris_vdec_inst_init()` 结束后。

- 旧（补丁原文，对 7.3.1 基座）：
  ```c
  static const u32 iris_vdec_formats_cap[] = {
  	[IRIS_FMT_NV12] = V4L2_PIX_FMT_NV12,
  	[IRIS_FMT_QC08C] = V4L2_PIX_FMT_QC08C,
  ```
- 新（rc5 基座，仅上下文两行换为裸值形式，插入体不变）：
  ```c
  void iris_vdec_update_min_capture_bufs(struct iris_inst *inst)
  {
  	u32 count = inst->buffers[BUF_OUTPUT].min_count;
  	struct v4l2_ctrl *ctrl;

  	ctrl = v4l2_ctrl_find(&inst->ctrl_handler, V4L2_CID_MIN_BUFFERS_FOR_CAPTURE);
  	if (ctrl)
  		v4l2_ctrl_s_ctrl(ctrl, count);

  	v4l2_m2m_get_dst_vq(inst->m2m_ctx)->min_reqbufs_allocation = count;
  }

  static const u32 iris_vdec_formats_cap[] = {
  	V4L2_PIX_FMT_NV12,
  	V4L2_PIX_FMT_QC08C,
  ```
（`enum iris_fmt_type_out/cap` 本身 rc5 已删——上游格式表重构，非本机改动。）

## §4 门禁与复现

```sh
# 基座
git -C wt/linux-7.4-rc3 worktree add /tmp/iris-rc5 --detach fe6ff8d5d675
cd /tmp/iris-rc5
# 重放
patch -p1 --fuzz=0 < patches/upstream/iris-rc5-20261130/0001-iris-drc-seek-start-backport-on-v7.4-rc5.patch   # rc=0
patch -p1 --fuzz=0 < patches/upstream/iris-rc5-20261130/0002-iris-fill-default-colorspace-v3.patch            # rc=0（1 hunk offset 12）
# 终态自校验：git diff = 12 files, +327/−35
./scripts/checkpatch.pl --strict patches/upstream/iris-rc5-20261130/0001-…patch   # 0E/0W/0C, 586 lines
./scripts/checkpatch.pl --strict patches/upstream/iris-rc5-20261130/0002-…patch   # 0E/0C + 2 shallow commit-id WARN
build-slot take y700-elden:iris-rc5 --jobs 8
cp build/daily/.config .config && make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- -j8 olddefconfig
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- -j8 drivers/media/platform/qcom/iris/   # rc=0, LD [M] qcom-iris.o
build-slot drop 093424-279313-y700-elden_iris-rc5
```

- **qemu-full-chain-smoke 未跑**，原因：① 脚本默认镜像 = `out/vk188-bootfiles/Image`（vk188 UTS，
  非 rc5 内核，跑了也测不到本件）；② QEMU `-M virt` 无 iris 设备，`qcom,sm8750-iris` 不 probe，
  本件全部语义（DRC/seek/START、colorspace）都在设备侧才有观测面。真验证 = SM8750 `fastboot boot`
  窗口 + `v4l2-compliance -d /dev/video17`（期望 ≥47/48，残留 1 项 = controls #8，见 REPORT §3）。

## §5 已验证 / 未验证面

**已验证（主机侧）**：① 三种形态 dry-run 逐枚判定（表 §2）；② 0001+0002 对裸 rc5 `--fuzz=0` 可复现
应用，终态 +327/−35；③ 终态与 build/daily 语义等价性核对——12 文件 diff 后**仅剩**预期三类残差
（colorspace 行当时未贴、rc5 上游侧新重构 kref/ubwc/vb2-lock、crop/格式表上游形态），其余逐字节同；
④ checkpatch / 交叉编译门禁数字；⑤ modpost 失败已用 pristine rc5 复跑证伪为环境限制。

**未验证（需设备 / 需上游）**：① rc5+本系列在 SM8750 上的解码功能与 v4l2-compliance 分数（新 PAS
路径 94d3305d990b0 下固件加载 → probe → 解码全链）；② rename 后 signed blob 过 rc5 新固件代次扫描
（`video-firmware.2.x` 判 Gen2）+ PAS 验签；③ series 1222157 上游合入后本 backport 的退出（等）；
④ colorspace v3 投递（等解冻）；⑤ 板级 `&iris` enable（等 M3 elden DTS）。

## §6 残留风险

- 0001 的 hunk 重排只在「插入点上下文」层面动过，但 1222157 原系列是对**更新基座**写的，rc5 的
  `iris_vdec_s_fmt()` 重写区（crop/格式表）与系列第 4 贴（s_fmt 处的 `fw_min_count=0` 等）有语义
  邻接——dry-run 全过 + 编译过，但**运行时行为要靠上机回归**（风险评级：低-中）。
- rc5 `iris_firmware.c` 的固件代次扫描逻辑较新，若对 signed vpu35_4v.mbn 判代失败会直接换 fallback
  名或拒绝——上机时第一检查点。
- build/daily 的 dirty 区仍是「7.3.1 + 全部本机件」形态；下次换基（7.4 stable）应直接以本目录
  0001+0002 为准，replay-0003 的 iris 段可永久退役。
