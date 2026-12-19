# Mobian 上游 MR 备料（LTS 7.2.15 内核 deb + `mobian-sm8750-7.2` 分支候选）— 2026-11-29

一页结论。**主机 lane E，零设备、零外发**：未 push、未建 MR、未发信、未碰 `TASKS/`、未派子代理。
投递仍需用户/账号放行（**T41 未批**）。槽位 `154840-981875-…`（build-slot）与 `154841-981994-…`（mem-slot）已收工 drop。

## 1. 分支

- 位置：`build/replay-20261129/pristine-7.2.15/`（物理 `~/elden-cache/…`），分支 **`mobian-sm8750-7.2`**
- HEAD：**`cc189448e`** = `debian: add Mobian-style packaging for sm8750 (7.2.15-1)`；父 = `freeze-lts` HEAD `b3cf537fb`（replay R1.2 树，未动）
- diff：vs `v7.2.15-base` = **184 files / +41197 −719**（其中 `debian/` 22 files +24863，纯内核 payload = R1.2 的 162/+16334/−719，一字未改）

## 2. debian/ 模板依据

- 只读 clone：**`external/qcom-linux-sdm670-7.3/`**（salsa `Mobian-team/devices/kernels/qcom-linux`，分支 `mobian-sdm670-7.3`，commit **`3c1fc08f4`**；`--depth 1` fetch，未改上游；gitlab.com/mobian1 同仓为镜像，salsa 先取到）
- 改点（其余照模板）：`KVER=7.2` / `KVENDOR=sm8750`；`Source: linux`（任务口径；Mobian 先例是 `linux-7.2-sm8750`，一行 sed 可切回，需用户裁决时提示）；`debian/config/arm64/config.elden` = 在机 `.config` 全量片；changelog `7.2.15-1`；`gbp.conf` 分支名改本分支；`debian/patches` 只留 Debian regdb 证书件（payload 在树内）

## 3. 构建（arm64 交叉，出件给绝对值）

- 命令：`dpkg-buildpackage -a arm64 -b -Pcross,nocheck -us -uc -d -j10`（`ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-`，rules cross profile 自带）；打包段补跑 `DEB_BUILD_OPTIONS=parallel=1 fakeroot debian/rules binary-arch`（竞态见 §5）
- **产物**（`build/replay-20261129/`）：
  - `linux-image-7.2-sm8750_7.2.15-1_arm64.deb` — **40,856,456 B**，sha256 **`71824ba640b00d1d123c511559e4445182b224284867e5e3ae94a48806535e54`**；含 `boot/vmlinuz-7.2-sm8750`（20,780,418 B）、**1494 个 .ko**、`qcom/sm8750-lenovo-elden.dtb`（149,098 B）
  - `linux-headers-7.2-sm8750_7.2.15-1_arm64.deb` — **9,391,856 B**，sha256 **`4428c0b6cbbe8355c4f9ba900895eb2880e1dfb5d8d8cc9f7365e7164458ebe6`**
  - `linux_7.2.15-1_arm64.buildinfo` / `.changes`（来自 dpkg-buildpackage 主跑；deb 最终字节以 binary-arch 补跑为准）
- 环境临时项（本机无 sudo）：`debhelper` 缺失 → `apt-get download debhelper libdebhelper-perl` + `dpkg-deb -x` 用户态解包（`/tmp/dhlocal/`），PATH/PERL5LIB 注入；Mobian CI 不受影响。

## 4. 与 Mobian 现有分支的差异面

见 `patches/distro/mobian-20261129-lts/mr-description.md` §5：payload 在树内（非 quilt）、`Source: linux`、全量设备 config 片（debian/arm64/mobian fragment 仍随包）。逐条证据表 = 同目录 `evidence.md`。

## 5. 构建坑（已规避，备上游化线索）

`Makefile.dtbinst` 高并行 `install: cannot create directory` 竞态（mkdir 竞争）→ `scripts/package/builddeb`（`set -eu`）首步即退 → 出过 388 KB / 23 KB 两个废包（已诊断留痕 `/tmp/dpkg-build-lts.log`、`/tmp/dpkg-pack-lts.log`）。规避 = 打包段 `-j1`；最小上游修法 = dtbinst 目录 order-only 依赖/串行 mkdir。**这算一个可独立上游化的小件**（kbuild 面，非 SM8750 专属）。

## 6. 阻塞与下一步

- **阻塞（非本轮）**：投递需用户放行（T41）；MR 投递时 payload 是否要改 quilt 系列形态、`Source:` 命名取 `linux` 还是 `linux-7.2-sm8750`，均按维护者/用户口径定。
- 下一步：① 用户放行后投递（按 AGENTS 外发三前提 + 发完报备）；② deb 上机 `fastboot boot` 零写盘首验（R1.2 残留项同源）；③ 可选：把 dtbinst 竞态单独立上游小 PR。

**Verify（已跑，输出见 `patches/distro/mobian-20261129-lts/evidence.md`）**：
`git -C build/replay-20261129/pristine-7.2.15 log --oneline -3`；`sha256sum` 两枚 deb；`git diff --stat v7.2.15-base..mobian-sm8750-7.2`。
