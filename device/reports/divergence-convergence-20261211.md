# 分叉收敛（第一批，2026-12-11）——q6apm 回移 / rpmhpd 删死码 / a830 归一 / iris 定性更正

> 依据 = `reports/upstream-replacement-inventory-20261211.md`（非上游改动清单）§0「先处理分叉」。
> 本批改的是**本机内核树**（`build/replay-20261129/pristine-7.3.6`，分支 `q6apm-dest-domain`）与设备上的 Mesa 状态；
> 未改任何上游投递件、未外发。**过程中出过一次设备侧事故（§4），如实记录。**

---

## 1 q6apm：把上游的「GPR dest domain 解析」回移（K8 的一半）

- **分叉事实**：上游 mainline（≥7.4）在 `audioreach.h` 有
  `static inline u16 audioreach_gpr_dest_domain(gpr_device_t *gdev)`，并在 4 处发送点用 `gdev->domain_id`
  覆盖写死的 `GPR_DOMAIN_ID_ADSP`；我们树只有 `audioreach.c:265` 的写死值 ⇒ **上游已有、我们没有**。
- **本机做法**（`6478d0d15`）：加同一枚 inline；`q6apm_send_cmd_sync()`、`audioreach_graph_send_cmd_sync()`、
  `audioreach_compr_set_param()`、`audioreach_shared_memory_send_eos()` 四处改为按设备域取值；
  两个函数签名 `const struct gpr_pkt *` → `struct gpr_pkt *`（与上游一致，因为要写包头）。
  依赖前提已核：`struct apr_device.domain_id` 在 7.3.6 就存在（`include/linux/soc/qcom/apr.h:141`），无需回移 gpr 核心。
- **保留的本地件**：`sm8750.dtsi` 的 `q6apm: service@3` / `q6prm: service@7`（`patches/0005-q6apm-gpr-downstream-client-ports.patch`）——
  那是**本板 ADSP 固件只应答 downstream 静态 client port** 的要求，与上游这条修复无关，不能一起删。
- **判据**：`kbuild sound/soc/qcom/qdsp6/` rc=0（6 个 .o + built-in.a，0 warning）。
  **未做**：上机听一次音频（与 §5 同一轮设备验证）。

## 2 rpmhpd：删掉只在本树存在的 `presync_floor` 死码（K5）

- **事实**：`presync_floor` 是本树独有（上游 7.4 无该字段）；U3 已判**不可达**（`gfx`/`gmxc` 在
  `pm_genpd_summary` 里 0 consumer，GPU 走 GMU/AOP 不经 rpmpd，见 `archive/20261219-reports-old/u3-rpmhpd-presync-floor-20261027.md`）。
- **本机做法**（`d43934de2`）：删字段、文档、两个初始化项与 `rpmhpd_aggregate_corner()` 的 `else if` 分支。
- **判据**：删后 `drivers/pmdomain/qcom/rpmhpd.c` 与 pristine `7.3.6`（`41f5cbb1b`）**逐字节相同**；
  `kbuild drivers/pmdomain/qcom/rpmhpd.o` rc=0。上机判据 = `pm_genpd_summary` 无新增 `sync_state pending`。

## 3 a830 chip id：不是「我们超前」，是「基线内正确」——顺带核清 Mesa 边界（K4 更正）

清单初稿写「建议把内核改回 `0x44050000`」是**错的**，现查更正：

| 事实 | 读数 |
|---|---|
| 上游 mainline（7.4） | `a8xx_catalog.c:1535` `.chip_ids = ADRENO_CHIP_IDS(0x44050001)`；`sm8750.dtsi:2187` `compatible = "qcom,adreno-44050001"`（a830 的 catalog 已从 `a6xx_catalog.c` 拆到 `a8xx_catalog.c`，所以先前按老路径查不到） |
| 本树（7.3.6 基线） | 上游值 = `0x44050000`；本地 `a6726a2de` 把它前移成 5001 |
| Mesa | 26.2.x（forky/trixie-backports）**没有** `Adreno 830v1`/`0xffff44050001`；26.3.1（sid）才有 |

⇒ 两条自洽路线，二选一：

- **A（本次采用）**：树跟随自己的基线值 `0x44050000`（撤销 `a6726a2de`，提交 `ba87323e8`），
  Mesa 用**发行版原件**（现 26.2.8-2），本地 mesa 补丁与 divert 全部消失。将来基线 ≥7.4 且 Mesa ≥26.3 时一起切 5001。
- **B（已弃）**：留 5001 + 打补丁的 Mesa（26.2.x），代价 = 2 个 divert + 2 个 hold + 每次 Mesa 安全更新都要重打。

## 4 事故：Mesa 被 apt 升到 26.2.8-2，桌面起来不了（已定因，待 §5 恢复）

**经过**：清理陈旧 divert 时判定「现文件 = 发行版原件」，于是 `apt-mark unhold` +
`apt-get install --reinstall mesa-libgallium libegl-mesa0`。apt 取了**候选版 26.2.8-2**（forky）并连带升级
`libgl1-mesa-dri/mesa-vulkan-drivers/...` 到 26.2.8-2。重启 greetd 后：

```
MESA: error: fd_pipe_new2:49: unsupported GPU id 0x0 / chip id 0xe844050001
greetd.service loaded failed failed   (每 6 s 一轮)
```

**因**：当时在机内核报 `0x44050001`（`a6726a2de`），而 forky 的 Mesa 26.2.8-2 与 26.2.7 一样**不认 830v1**
⇒ 与 `archive/20261219-reports-old/vk198-736-persist-20261129.md` §1 的 A/B 完全一致。此前能跑是因为盘上那两枚是**自编件**
（`libgallium` 24 773 816 B / `libEGL` 464 552 B），dpkg 视角一直是「被 divert 顶掉的本地件」。

**教训**（写进清单与 B6 口径）：`dpkg -V` 报 `missing …dpkg-dist` 时，**不能**据此认为「当前文件是发行版原件」——
rename 型 divert 的目标缺失只说明原件丢了，`/usr` 下那份可能是自编件；判据要加 `dpkg-divert --list` +
文件尺寸/来源三方对齐。

**回滚材料**（设备 `/root/bak-mesa-20261211/`，sha256 见文件）：
`libgallium-26.2.7-1.so.patched-20261202`（`d4638527…`）、`libEGL_mesa.so.0.0.0`（`3cc76405…`）；
发行版原件另有 `/root/elden-mesa-stock/*.dpkg-dist`。apt 缓存里 26.2.7-1 的 deb 也在。

**现态（2026-12-11 01:0xZ）**：Mesa 全栈 26.2.8-2、`dpkg -V` 干净、无 divert 无 hold；桌面仍是 down，
等 §5 的新内核（chip id 回 5000）起来即恢复。

## 5 本轮内核增量（同批构建，一次上机验）

`41f5cbb1b..HEAD`（分支 `q6apm-dest-domain`）现在 = 7 个提交；相对在机内核（`a6726a2de`）的**净差**：

| 提交 | 内容 | 净影响 |
|---|---|---|
| `6478d0d15` | q6apm GPR dest domain | +17 −4 |
| `d43934de2` | rpmhpd presync_floor 删除 | −8，文件回 pristine |
| `ba87323e8` | a830 chip id 回 `0x44050000`（撤销 `a6726a2de`） | 与在机相反（净 0：树里两提交抵消） |

上机判据（一次会话做完）：① 桌面/EGL 起来（`ps -eo comm | grep -cx phoc` = 1，journal 无 `unsupported GPU`）；
② 音频放一次（`aplay`/播客）无 `q6apm` 报错；③ `pm_genpd_summary` 无新增 `sync_state pending`；
④ `dpkg -V` 仍为空、`dpkg-divert --list` 只剩 phoc/stevia 两条。

## 6 iris：定性更正（K9）——不是「我们落后上游」，是「我们在背一个未合系列」

现查（patchwork API，2026-12-11）：

| 事实 | 读数 |
|---|---|
| 系列 1222157 | `media: iris: fix the decoder source change, seek and START sequences`，**v1**，2026-11-25，**11 贴全部 `state=new`**、`tags={}` ⇒ 未合入任何树 |
| 我们的 iris 12 文件 ±364 | = 该系列逐贴 backport（`patches/backport-iris-drc-1222157/0001-combined…`，sha `900184e7…`）+ 4 行 `iris_vb2_signal_eos()` 垫片（该 helper 来自另一枚**同样未合**的上游提交） |
| colorspace REC709 | **我们自己的贴**（`patches/upstream/v4l2-compliance-iris-20261127/0002-v2-…`，2026-11-28 已投，MID `<20261228003737…>`，状态未合） |
| 上游 7.4 的 iris | 是**另一主题**的重构：`formats[]` 去索引化 + UBWC 能力门控（`iris_vdec_formats_noubwc_cap`）、`iris_hw_caps.ubwc` gating；与本系列不冲突但**同区域**（`iris_vdec.c`、`iris_instance.h`） |

⇒ 判定：**今天没有上游件可换**（两条都还没合）。真风险是「下次抬基线时，这 11 贴要在新形状上重贴」。
做法（写进重放清单，不是本轮动作）：抬到 7.4/7.5 时**先取上游 iris 为基**（含 UBWC 门控），再把 1222157 的
11 贴按新版 `formats[]`/`crop` 形状重贴，最后贴 colorspace 那 4 行；判据 = `framemd5` 90/90 与软解一致
（方法见 `archive/20261219-reports-old/iris-backport-1222157-20261127.md` §2.3）。

## 7 phosh T120 区（U2）：上游已同向修，本地已回滚 ⇒ 结项

上游 `World/Phosh/phosh` **`!2017` home: Revert "Reveal activity only when drag finished"
（2026-12-03 合入）**，与我们 r73 的「T120 补丁判死代码、回滚 elden6」是同一结论；设备 `phosh 0.59.0-1+b1+elden6`
不含 T120 改动。⇒ 无非上游件可删，等 phosh 0.60 发布后随包升级即可。

## 8 上机验收（2026-12-11 02:1x，`fastboot boot` 零写盘 + 写入 boot_b 后冷启）

**最终件 = vk201**：`out/boot-elden-vk201.img` 85 848 064 B sha `d02b8f7e…9502965`，UTS `7.3.6-debug-vk189-suspend-gb479fc4471fd`（分支 `daily-736-clean` = `41f5cbb1b` + 7 枚，见 `patches/replay-20261211/`），自签件 readback sha `f77d410b…385d607`，已写入 `boot_b` 并冷启。下表为冷启后现查（2026-12-11 03:0xZ）。

| 判据 | 读数 | 结论 |
|---|---|---|
| 内核起来了 | `uname -r` = `7.3.6-…-gba87323e8009`；`journalctl -b \| grep -c 'version magic'` = **0**（1505 个 .ko 全匹配） | ✅ |
| GPU/EGL（K4 目的） | compatible = `qcom,adreno-44050000`；`phoc`=**1**、`phosh`=1；`unsupported GPU id` / `failed to add backend` = **0** | ✅ 发行版 Mesa 26.2.8-2 + 内核 5000 直接可用 |
| 音频（q6apm 目的） | `/proc/asound/cards` = `sm8750 - Lenovo-Y700-Gen4`；APR/GPR 注册 = `gprsvc:service:2:3`、`:2:7`；`pw-play` 播 2 s 双声道 wav **rc=0**；`grep -ci 'apr:.*error'` = **0** | ✅（听觉侧未做人耳判定） |
| 电源域（rpmhpd 目的） | `pm_genpd_summary` 120 行，`sync_state` 相关告警 **0** | ✅ |
| Mesa 回发行版 | `dpkg -V mesa-libgallium libegl-mesa0` 空；`dpkg-divert --list` 只剩 `phoc`/`stevia` | ✅ |
| 会话/单元 | `systemctl --failed` = **0**；`iio-sensor-proxy` active；`Iris Decoder /dev/video17`、`Encoder /dev/video18` 在 | ✅ |
| 冷启（写盘后） | `flash-b.sh` readback `f77d410b…` 与本地一致；`systemctl reboot` 后同 UTS，桌面/GPU/声卡/传感器全绿 | ✅ |
| SMR mask（§8.1 补遗） | `journalctl -b | grep -c 'SMR mask .* out of range'` = **0**（补 0007 前 = 22） | ✅ |

**未验**：① 人耳听感；② iris 解码 framemd5（本轮未改 iris，未复跑）；③ 长时间 suspend/唤醒。

### 8.1 漏件与补回：`arm-smmu` preserve-mask 测宽（check-doctor 抓到）

第一次上机（UTS `…-gba87323e8009`）全绿，但 `check-doctor` 报 **`SMR mask .* out of range` 计数 = 22**：
本轮重建的树里没有 `arm_smmu_measure_smr_mask_width()`（`patches-userland/arm-smmu-preserve-mask-20261204/0001-*`，
**fork-local、只活在旧树的临时 worktree 里，从未进重放系列**）⇒ preserve-boot-mappings 路径下 smr_mask_mask 只剩固件用到的位宽，
26 个 master 里 22 个被判越界、丢 IOMMU attach。补回后作为第 7 枚进系列（`b479fc447`）重打 vk201。

**教训**（进清单）：非上游件不能只看 `patches/` 与 payload 两处——**`patches-userland/` 里的内核补丁（如本例）也不在重放系列里**，
这类「只活在树里或临时 worktree」的件没有登记处，只能靠门禁（这里是 `smr-out-of-range`）抗。

## 9 事故二：vk 号误用（`VERSION=vk200` 覆盖既有产物）

- **现象**：新内核打包时直接用 `VERSION=vk200`，而 vk200 已被 `replay-736-preserve-mask`（2026-12-04）占用
  ⇒ `out/boot-elden-vk200.img`、同 `.manifest` 与 `bootslot-b/boot_b.img` 的 vk200 版本被覆盖。
- **影响（已陈清，实际未丢件）**：`out/` 侧的两份被覆盖，但 **vk200 的镜像原件早就被 `out-archive` 归档到
  `backup/out-history-20261205/boot-elden-vk200.img`（85 848 064 B，sha 与 registry 记的 `4947b447…` 同源）**；
  丢的只是它的 `.manifest`。已用 `scripts/manifest-from-image.py` 从归档镜像重建 manifest
  （`kernel_payload_sha256=b0af85aa7943…` 与身份表 vk200 行逐字一致），并因缺 `config_sha256` 登记进
  `versions/manifest-incomplete-allowlist.txt`。身份表的 vk200 行同步改为 `tree_head=(absent)/tree_state=(absent)`
  ｜`tree_head_diff`（从镜像重建的 manifest 不带树侧字段）。设备 `boot_b` 现装的是本轮新内核（预期结果）。
- **顺带清掉两个构建残留**（否则新鲜度门会被它们搅红）：`out/dtbo-dummy.img`（归档里已有同名件，重建后变重复行）、
  `out/boot-elden.img`（`build-boot.sh` 的默认输出名，导致身份表多一行 `(unversioned)` 而使降级比对失效）。
- **纠正**：改用 `scripts/vk-alloc.sh alloc` 取号（得 **vk201**）；`versions/vk-registry.tsv` 的 vk200 行已加事故注记。
- **教训**：打包前先看 `versions/vk-registry.tsv` 尾部；`VERSION=` 不是自由变量，`build-boot.sh` 不查重名。
- **附带发现**：`build-boot.sh` 每次会在 `out/` 里重生 `boot-elden.img` 与 `dtbo-dummy.img`，两者都会让 §5/§5d
  判红（前者多一行 `(unversioned)`，后者与归档同名件变成重复行）——收尾必须删掉，否则「最后一个构建者让账本过期」。
