# GATES — rebase-20261201（基线 mainline `7.4.0-rc5`，`fe6ff8d5d675c`）

环境：`wt/rel-20261130-rebase`（= `git worktree add` 的 rc5 只读基线树），checkpatch 取自 `build/daily/scripts/checkpatch.pl`。
**本轮未编译**（理由见 §3），**未做 DT 门**（N/A，理由见 §2）。

## 1. checkpatch.pl --strict（补丁走 stdin，`PITFALLS #725`）

```sh
cd /home/xuqianhui/y700-elden
for f in patches/upstream/rebase-20261201/*/*.patch; do
  echo "== $f"
  timeout -k 5 120 perl build/daily/scripts/checkpatch.pl --strict --no-tree - < "$f"
done
```

| 件 | total | ERROR | 结论 |
|---|---|---|---|
| `a2-battmgr/0001-…` | `0 errors, 0 warnings, 0 checks, 61 lines checked` | 0 | **过**（"no obvious style problems and is ready for submission"） |
| `p3-dpu-gamma/0001-…` | `0 errors, 1 warnings, 0 checks, 21 lines checked` | 0 | **过**（唯一 W = 假阳性，见下） |
| `m1-u6-pas-dtbfw/0001-…` | `0 errors, 0 warnings, 0 checks, 30 lines checked` | 0 | **过** |
| `m4-c-camss-v2/0001-…` | `0 errors, 0 warnings, 0 checks, 70 lines checked` | 0 | **过** |
| `m4-c-camss-v2/0002-…` | `0 errors, 0 warnings, 0 checks, 134 lines checked` | 0 | **过** |

唯一 W 的整行：

```
WARNING: Unknown commit id '39a750ff5fc9', maybe rebased or not pulled?
```

判定 = **浅克隆假阳性**，不是真问题：

```sh
timeout -k 5 60 curl -sSL -o /dev/null -w '%{http_code}\n' \
  'https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/commit/?id=39a750ff5fc9'   # 200
git -C build/daily log -1 --format='%H %ci %s' 39a750ff5fc9
# 39a750ff5fc9cab1085dc2d4b6a3f34fe1ad23c3 2026-01-22 01:22:37 +0200 Federico Amedeo Izzo
#   drm/msm/dpu: Add DSPP GC driver to provide GAMMA_LUT DRM property
```

提交真实存在（cgit commit 页 200）；`checkpatch` 的 `--git` 查找在本仓 `fetch --depth=50` 的浅历史上够不到它
（`git merge-base --is-ancestor` 报 NOT-ANCESTOR、`git log` 遍历到浅边界即 `Could not read …`），故报 Unknown。

## 2. DT 门：**N/A（5 个补丁文件 0 个 DT/yaml 文件）**

```sh
cd /home/xuqianhui/y700-elden
grep -h '^diff --git' patches/upstream/rebase-20261201/*/*.patch | awk '{print $3}'
# a/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c
# a/drivers/media/platform/qcom/camss/camss-csid.c
# a/drivers/media/platform/qcom/camss/camss-video.c
# a/drivers/power/supply/qcom_battmgr.c
# a/drivers/remoteproc/qcom_q6v5_pas.c
```

无 `arch/arm64/boot/dts/**`、无 `Documentation/devicetree/bindings/**` ⇒ `dt_binding_check` 与 `dtbs_check` 均无输入。

**但 A2 有 DT 前提，必须单独核**（DT 一变，A2 整个失效）：

```sh
timeout -k 5 60 curl -sSL 'https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/arch/arm64/boot/dts/qcom/sm8750-mtp.dts' \
  | grep -n -A3 'pmic-glink'
# 203:	pmic-glink {
# 204:		compatible = "qcom,sm8750-pmic-glink",
# 205:			     "qcom,sm8550-pmic-glink",
# 206:			     "qcom,pmic-glink";
```

`sm8750-mtp.dts` 200 / 34155 B、`sm8750-qrd.dts` 200 / 28931 B（与 11-29 读数同）⇒ 前提仍成立。

## 3. 编译：本轮**故意不跑**（诚实缺口）

任务口径 = 不编译全核，需要时单文件 + `build-slot take y700-elden:rebase-prep --jobs 8`。
本轮依据：5 个补丁的**代码正文与已发件逐字节相同**（见 `README.md` §3），而这些已发件在 11-29 一轮已在
`7.4-rc3` 树 + `rc3↔rc4` 逐文件对照（7/7 IDENTICAL）下编译干净；本轮只换基线到 rc5 且 5 个目标文件在
rc5 上的内容与 rc4 一致（下节 grep 取到的大小/md5 不变）⇒ 重新编译不产生新信息。

若要补跑（父代理可独立执行）：

```sh
cd /home/xuqianhui/y700-elden
build-slot take y700-elden:rebase-prep --jobs 8
cd wt/<某 rc5 树> && make O=/tmp/obj-rc5 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- defconfig \
  && make O=/tmp/obj-rc5 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- -j8 \
     drivers/power/supply/qcom_battmgr.o drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.o \
     drivers/remoteproc/qcom_q6v5_pas.o drivers/media/platform/qcom/camss/camss-csid.o \
     drivers/media/platform/qcom/camss/camss-video.o
build-slot drop
```

（`build-slot` 本轮未 take，故也没有 drop 动作。）

## 4. 内容级「是否已被上游覆盖」三树取数（全量命令，可独立复跑）

```sh
B='https://git.kernel.org/pub/scm/linux/kernel/git'
mkdir -p /tmp/rb && cd /tmp/rb
# torvalds + linux-next
for f in drivers/power/supply/qcom_battmgr.c drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c \
         drivers/remoteproc/qcom_q6v5_pas.c \
         drivers/media/platform/qcom/camss/camss-csid.c drivers/media/platform/qcom/camss/camss-video.c; do
  b=$(echo $f | tr '/' '_')
  timeout -k 5 90 curl -sSL -o "T_$b" -w "T $f %{http_code} %{size_download}B\n" \
    "https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/$f"
  timeout -k 5 90 curl -sSL -o "N_$b" -w "N $f %{http_code} %{size_download}B\n" \
    "https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git/plain/$f?h=master"
done
# 维护者树
timeout -k 5 90 curl -sSL -o SRE.c  -w 'sre for-next %{http_code} %{size_download}B\n' \
  "$B/sre/linux-power-supply.git/plain/drivers/power/supply/qcom_battmgr.c?h=for-next"
timeout -k 5 90 curl -sSL -o RP.c   -w 'rproc for-next %{http_code} %{size_download}B\n' \
  "$B/remoteproc/linux.git/plain/drivers/remoteproc/qcom_q6v5_pas.c?h=for-next"
timeout -k 5 90 curl -sSL -o MSM.c  -w 'msm-next %{http_code} %{size_download}B\n' \
  'https://gitlab.freedesktop.org/drm/msm/-/raw/msm-next/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c'
```

判定用的 grep（全部 `grep -c`，期望 0 = 未合入）：

```sh
grep -c 'QCOM_BATTMGR_SM8750\|qcom,sm8750-pmic-glink\|sm8750_bat_psy_desc' T_drivers_power_supply_qcom_battmgr.c N_drivers_power_supply_qcom_battmgr.c SRE.c
grep -c 'gamma_lut->length\|DPU_GAMMA_LUT_SIZE \* sizeof'                 T_drivers_gpu_drm_msm_disp_dpu1_dpu_crtc.c N_drivers_gpu_drm_msm_disp_dpu1_dpu_crtc.c MSM.c
grep -c 'dtb_firmware'                                                    T_drivers_remoteproc_qcom_q6v5_pas.c N_drivers_remoteproc_qcom_q6v5_pas.c RP.c   # 期望 30/30/30
grep -c '^disable_clocks:\|^put_parent:'                                  T_drivers_media_platform_qcom_camss_camss-csid.c N_drivers_media_platform_qcom_camss_camss-csid.c
grep -c 'camss_video_subdevs_set_stream'                                  T_drivers_media_platform_qcom_camss_camss-video.c N_drivers_media_platform_qcom_camss_camss-video.c
```

实测读数（2026-11-30T13:4xZ）：

| 文件 | torvalds | linux-next | 维护者树 |
|---|---|---|---|
| `qcom_battmgr.c` | 200 / 51204 B，命中 **0** | 200 / 56351 B，命中 **0** | `sre/…power-supply ?h=for-next` 200 / 56367 B，命中 **0** |
| `dpu_crtc.c` | 200 / 54528 B，命中 **0**（md5 `01a772dc…`） | 200 / 54528 B，命中 **0**（md5 同） | `drm/msm msm-next`（gitlab）200 / **54532 B**，命中 **0** |
| `qcom_q6v5_pas.c` | 200 / 52404 B，`dtb_firmware` **30** | 200 / 52857 B，**30** | `remoteproc/linux.git ?h=for-next` 200 / 52800 B，**30**（成员仍在第 118 行，`release_firmware` 仍只在失败分支第 284 行） |
| `camss-csid.c` | 200 / 32305 B，标签命中 **0**（md5 `75da63c0…`） | 200 / 32305 B，**0**（md5 同） | **取不到**（见 §5） |
| `camss-video.c` | 200 / 20045 B，`camss_video_subdevs_set_stream` **0**（md5 `ce4b9027…`） | 200 / 20045 B，**0**（md5 同） | **取不到**（见 §5） |

## 5. 维护者树的三个坑（本轮实测，别踩）

1. **`andersson/remoteproc.git` 是废弃树**：`?h=for-next` 200 但文件只有 **843 行 / 19582 B**（`grep -c dtb_firmware` = 0），
   summary 页写 `for-next Merge branches … 5 years`。现代代码在 **`remoteproc/linux.git`**（for-next 200 / 52800 B）。
   ⇒ 用错树会得出「M1-U6 已被上游做掉」的**假结论**。
2. **`mchehab/linux-media.git` 同样是古树**（`camss-csid.c` 1394 行、`CAMSS_CSID_*` 旧宏名）⇒ 不可用作 M4-c 判据。
   真 media tree 在 `git.linuxtv.org/media_tree.git`，但该 cgit 的 `/plain/` 对本仓**恒返回 7044 B 的仓库摘要页**
   （路径带不带 `?h=master`、带不带 `.git` 都一样，HTTP 200 但内容不对）⇒ **取数失败，留作缺口**。
3. `drm/drm-misc.git`、`drm/drm.git`、`media/media-tree.git`、`drm/msm.git` 在 kernel.org **无此仓库**（`git ls-remote` fatal）。
   msm 线的维护者树只能走 gitlab：`https://gitlab.freedesktop.org/drm/msm/-/raw/msm-next/<path>`（200）。
