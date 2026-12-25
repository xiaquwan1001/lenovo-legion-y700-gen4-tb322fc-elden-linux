# mobian-sm8750-7.2 备料证据表（逐条可复跑）

对应 `mr-description.md`。证据命令全部本机可跑（零设备、零外发）。

| # | 论断 | 证据命令 | 结果（本轮实测） |
|---|---|---|---|
| 1 | 内核版本 = 7.2.15 LTS | `git -C build/replay-20261129/pristine-7.2.15 log --oneline -3` | 见下；Makefile `VERSION=7 PATCHLEVEL=2 SUBLEVEL=15 EXTRAVERSION=`；基点 tar.xz sha256 `d0f6b1d7…809ab` 与 kernel.org sha256sums.asc 一致 |
| 2 | 分支/commit | 同上 + `git -C … branch --show-current` | `mobian-sm8750-7.2`，HEAD `cc189448e`（debian 打包 commit），父 `b3cf537fb`（freeze-lts HEAD） |
| 3 | payload 量 | `git diff --stat v7.2.15-base..mobian-sm8750-7.2` | 184 files, +41197 −719（其中 debian/ 22 files +24863；纯内核 payload = freeze-lts 的 162/+16334/−719） |
| 4 | 板 DTB | `dpkg-deb -c linux-image-7.2-sm8750_7.2.15-1_arm64.deb \| grep elden` | `usr/lib/linux-image-7.2-sm8750/qcom/sm8750-lenovo-elden.dtb` 149098 B |
| 5 | 内核镜像 | `dpkg-deb -c … \| grep vmlinuz` | `boot/vmlinuz-7.2-sm8750` 20780418 B（与 replay 报告的 Image.gz 20781190 B 同源，deb 内为未 gzip 的 vmlinuz） |
| 6 | 模块数 | `dpkg-deb -c … \| grep -c '\.ko$'` | 1494（= replay 报告 modules 计数；对照在机 7.3.1 1505，−11 全为 7.2 无源的 7.3 新驱动） |
| 7 | deb 完整性 | `sha256sum linux-image-… linux-headers-…` | image `71824ba6…35e54`（40856456 B）；headers `4428c0b6…58ebe6`（9391856 B） |
| 8 | 打包元数据 | `dpkg-deb -f linux-image-… Package Source Version Architecture` | `linux-image-7.2-sm8750 / linux / 7.2.15-1 / arm64` |
| 9 | debian/ 模板依据 | `git -C external/qcom-linux-sdm670-7.3 log --oneline -1` | `3c1fc08f4 d/changelog: release version 7.3.6-1`（salsa `mobian-sdm670-7.3`，只读 clone，未改上游） |
| 10 | 构建复现 | `dpkg-buildpackage -a arm64 -b -Pcross,nocheck -us -uc -d -j10`（交叉 toolchain aarch64-linux-gnu-） | rc=0；日志 `/tmp/dpkg-build-lts2.log`；打包段竞态规避见 §4 |
| 11 | 驱动面 | `git diff --name-only v7.2.15-base..mobian-sm8750-7.2 \| grep drivers/` | media 31 / gpu 25 / usb 14 / net 10 / clk 5 / input 4 / regulator+power 6 / iommu 3 / bluetooth 3 / phy 2 / 其余 ~14 |

## 本轮三条 Verify 命令（复跑输出）

```
$ git -C build/replay-20261129/pristine-7.2.15 log --oneline -3
cc189448e debian: add Mobian-style packaging for sm8750 (7.2.15-1)
b3cf537fb elden dirty-16 (iris vdec G4 + board DTS + coresight) + iris 7.3-API adaptation (int_buf_tbl helper, void destroy_internal_buffer)
4ab2ef5ea drm/msm/dsi/phy: program PLL_SYSTEM_MUXES on the first PHY enable

$ sha256sum build/replay-20261129/linux-image-7.2-sm8750_7.2.15-1_arm64.deb build/replay-20261129/linux-headers-7.2-sm8750_7.2.15-1_arm64.deb
71824ba640b00d1d123c511559e4445182b224284867e5e3ae94a48806535e54  …/linux-image-7.2-sm8750_7.2.15-1_arm64.deb
4428c0b6cbbe8355c4f9ba900895eb2880e1dfb5d8d8cc9f7365e7164458ebe6  …/linux-headers-7.2-sm8750_7.2.15-1_arm64.deb

$ git -C build/replay-20261129/pristine-7.2.15 diff --stat v7.2.15-base..mobian-sm8750-7.2 | tail -1
184 files changed, 41197 insertions(+), 719 deletions(-)
```

## 打包段竞态（分类：上游 kbuild 并行 bug，非本项目代码）

现象：`make -j10 dtbs_install` 内 `install: cannot create directory '…/cix'`（Makefile.dtbinst 并行 mkdir 竞态）
→ `scripts/package/builddeb` `set -eu` 首步即退 → 打出只含部分 dtb 的废包（曾得 388 KB / 23 KB 两个坏包）。
最小规避：打包段 `DEB_BUILD_OPTIONS=parallel=1 fakeroot debian/rules binary-arch`（内核对象已最新，秒级收尾）。
最小上游修法（备料）：Makefile.dtbinst 的 `$(install-dtb)` 目标加目录 `order-only` 前置或 `mkdir -p` 串行化。
