# 驱动级静态质量审计（W=1 / sparse / smatch）— 2026-12-01

对象 = 树外/自写驱动 + 在飞系列触碰的上游文件，对比基线 `v7.3.6-base`（pristine linux-7.3.6 tag）。
工作面：worktree `/tmp/drvq/wt`（HEAD = `a6726a2de`）与 `/tmp/drvq/base`（`41f5cbb1b` pristine），
`O=` 输出目录 `/tmp/drvq/out` 与 `/tmp/drvq/out-base`，配置 = 日常线 `.config` 经 `olddefconfig`。
交叉编译 `aarch64-linux-gnu-gcc 15.2.0`，`-j6`（build-slot 195613-2379606-y700-elden_drvq）。

## 方法（命令原文）

- 形式：**整目录目标形式**（`make W=1 O=… drivers/xxx/`），非 `M=`；make 会先自动完成 prepare。
- W=1 生效性已核验（`V=1` 抽查 aw86927 编译行：含 `KBUILD_EXTRA_WARN1`、`-Wall -Wextra -Wunused -Wunused-const-variable` 等）。

```
make O=/tmp/drvq/out ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- -j6 W=1 \
  drivers/input/misc/ drivers/input/touchscreen/ sound/soc/codecs/ drivers/phy/ \
  drivers/power/sequencing/ drivers/usb/dwc3/ drivers/usb/roles/ drivers/mux/ \
  drivers/gpu/drm/msm/ drivers/media/platform/qcom/camss/ \
  drivers/hwtracing/coresight/ drivers/power/supply/
# 日志：/tmp/drvq/w1.log（首轮）、/tmp/drvq/w1b.log、/tmp/drvq/w1c.log、/tmp/drvq/w1-final.log（全量复跑）
# 基线：同命令 + O=/tmp/drvq/out-base，worktree = v7.3.6-base；日志 /tmp/drvq/w1-base.log
```

- aw88395 主体（`aw88395.c`）默认 config 只开了 `SND_SOC_AW88395_LIB`；为覆盖主文件，在 **out/ 目录配置**（worktree 之外不改任何源）临时 `-e SND_SOC_AW88395` 后单独复跑 `sound/soc/codecs/`（`/tmp/drvq/w1c.log`）。

## 环境判定

- **sparse：未安装**（`apt list --installed | grep sparse` 无果；候选 0.6.4-5ubuntu3）。→ `make C=1 CHECK=sparse` **未跑，已列为待装**（装好后同 worktree 一条命令即可补跑：`make C=1 W=1 O=/tmp/drvq/out ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- drivers/...`）。
- **smatch：本机无**（无二进制、无源码树、无 `/usr/lib/smatch`）。→ 未跑，已列为待装（smatch 需单独 clone + build + db）。

## 总表（W=1）

| 文件 | 我们引入的告警 | 上游既有（v7.3.6-base） | 类型 | 可安全修 |
|---|---|---|---|---|
| drivers/input/misc/aw86927.c | **0** | 0（base 树已含早期版本，亦 0） | — | n/a |
| drivers/input/touchscreen/novatek-nvt36xxx-spi.c | **0** | 不存在于 base（纯树外） | — | n/a |
| sound/soc/codecs/aw88395/（aw88395.c / aw88395_device.c / aw88395_lib.c） | **0** | 不存在于 base（纯树外） | — | n/a |
| sound/soc/codecs/aw88461.c | **0** | 不存在于 base（纯树外） | — | n/a |
| drivers/phy/phy-nxp-ptn3222.c | **0** | 0（base 已含同名文件） | — | n/a |
| drivers/power/sequencing/pwrseq-qcom-wcn.c | **0** | 0 | — | n/a |
| drivers/usb/dwc3/{core.c,core.h,debugfs.c,drd.c} | **0** | 0 | — | n/a |
| drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c | **0** | 0 | — | n/a |
| drivers/media/platform/qcom/camss/{camss-csiphy-3ph-1-0.c,camss.h,camss-video.c} | **0** | 0 | — | n/a |
| drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c | **0** | 0 | — | n/a |
| drivers/hwtracing/coresight/{coresight-ctcu-core.c,coresight-tpda.c} | **0** | 0 | — | n/a |
| drivers/power/supply/qcom_battmgr.c | **0** | 0 | — | n/a |
| drivers/mux/gpio.c、drivers/usb/roles/class.c（系列连带触碰） | **0** | 0 | — | n/a |
| drivers/phy/qualcomm/phy-qcom-mipi-csi2-{3ph-dphy,core}.c/.h（系列连带触碰） | **0** | 0 | — | n/a |

**结论：W=1 三份日志（当前树 + 全量复跑 + 基线）合计 0 条 `warning:`。**
因此：无「我们引入」vs「上游既有」的区分需要做；**本枚零 patch**（patches/upstream/driver-warnings-20261201/ 只含 README，见下）。

## 未跑的道（待装清单）

1. `sparse`（`make C=1 CHECK=sparse`）——apt 装后补跑，命令已写在上文方法节。
2. `smatch`——需 clone_smatch + 生成 kernel db 后 `make C=2 CHECK="smatch -p=kernel"`。
3. 二级告警强化（W=12 / `KCFLAGS=-Wshadow`）不在本枚范围。

## 哪些告警必须等驱动上游化一起修

本枚 W=1 无任何告警，此节无现案；口径先立此存照：
- **整个驱动未上游的**（novatek-nvt36xxx-spi、aw88395 全家、aw88461）：修任何告警都应随该驱动**首投系列**一起走，单独修没人 review；
- **在飞系列的**（dwc3/camss/dpu/coresight/battmgr/aw88461）：发现的新告警应**并入对应在飞系列的 v+1**，不单开 patch 集，避免打乱 series 顺序；
- 只有「系列已发完、告警与 series 主题无关」的零风险项（缺 static / 未使用变量 / `%zu`）才适合走独立 patch 集（即本目录的定位）。

## 复核指引

```
# 当前树计数
grep -cE ' warning:' /tmp/drvq/w1-final.log      # → 0
grep -cE ' warning:' /tmp/drvq/w1c.log           # → 0（aw88395 主件补跑）
# 基线计数
grep -cE ' warning:' /tmp/drvq/w1-base.log       # → 0
# W=1 生效性抽查（V=1 看编译行含 KBUILD_EXTRA_WARN1 / -Wextra）
```

变更面：本报告 + `patches/upstream/driver-warnings-20261201/README.md`；不 commit、不投递、未改线树/TASKS/INDEX/scripts。
