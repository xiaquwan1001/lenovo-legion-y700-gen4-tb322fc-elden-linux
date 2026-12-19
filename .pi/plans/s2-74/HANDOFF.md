# S2（7.4-rc6 重贴）— 交接卡 / 明早自动化 brief

写于 CST 2026-12-10 23:2x。上一轮已做完的部分见 `reports/lts-74-s2-20261210.md`（读数）+
`patches/replay-20261210-74/README.md`（15 枚序列与裁决）。**不要重做**。

## 已定的事实（不要再验证）

- 基座 = torvalds **v7.4-rc6**（`292ac9b69`，tree `5f43bb84d`）；本地 tag `v7.4-base` = `a2a317968`。
  rc **没有 tarball**（kernel.org/USTC/TUNA 全 404）⇒ 只能 `git clone --depth 1 -b v7.4-rc6` 走 git.kernel.org **noproxy 直连**（90 s / 2.1 GB）。
- 工作树 `/home/xuqianhui/elden-cache/wt/lts-74`（分支 `lts-74`，重放仓 `/home/xuqianhui/elden-cache/build/replay-20261129/pristine-7.3.6`）。
  HEAD 系列 = `v7.4-base` + 16 枚（0003/a830 有意跳过：上游 `a8xx_catalog.c` 整篇取代）。
- 双向保留门已 PASS（6 条例外逐条 `--allow PATH=理由`，见 `patches/replay-20261210-74/README.md`）；selftest 4/4。
- `build-kernel.sh dtbs` / `Image.gz dtbs modules`（23:18:55）/ `dtbs_check` 三条 **rc=0**；dtb = 153380 B。
- 编译期踩到 7.4 的 `v4l2_subdev_pad_ops` 新形参（`client_info`）：`gc08a8.c`/`s5kjns.c` 四处签名 + 两处 `init_state` 调用点已跟改。
- 设备现役 = vk202（7.3.8）在 boot_b，SSH 通（`192.168.7.1`，主机侧 `enx021e5eede102` 192.168.7.9）。
  设备 Mesa `26.2.8-2` ⇒ a830 chip id 本地降级 `0x44050000`（上游是 `0x44050001`）。

## 待办（按顺序，全部非人工）

1. ~~等编译~~ → **rc=0**（`/tmp/lts74-build3.log`，`Image.gz` 21 242 164 B，符号守卫 OK，`warning:` 0）。
2. ~~`dtbs_check`~~ → **rc=0 / 3 warning**（`/tmp/lts74-dtbscheck.log`）：`splash_region` 无 unit name、
   `dsi@ae96000` 多余 cells（都本板可修，不阻塞）、coresight `arm,primecell-periphid` 不在上游 schema（上游缺口）。
3. 模块部署：`DEPLOY_ANY_UTS=1 bash scripts/deploy-modules.sh --from ~/elden-cache/wt/lts-74 --lock`；
   vk 号先 `scripts/vk-alloc.sh alloc s2-74 "<note>"`；打包：
   `KDIR=~/elden-cache/wt/lts-74 VERSION=vk<新号> RAMDISK=/home/xuqianhui/y700-elden/out/ramdisk-vk181-working.cpio.gz bash scripts/build-boot.sh`
   （**不传 `LOCALVERSION=`**；ramdisk 只能用 `ramdisk-vk181-working.cpio.gz`，slim busybox 会假阴性）。
4. **上机（只在 08:00 之后做，深夜不做）**：
   `bash scripts/device-ctl boot-bootloader --yes` → `fastboot boot out/boot-elden-vk<新号>.img`（零写盘），
   判据四件：phoc/phosh=1、无 `unsupported GPU`、音卡 `sm8750 - Lenovo-Y700-Gen4` 且 `pw-play` rc=0、`pm_genpd_summary` sync_state pending=0；
   外加 `version magic` 错=0、`systemctl --failed`=0、`dpkg -V` 空。过完再 `bash scripts/flash-b.sh out/boot-elden-vk<新号>.img --reboot` 冷启复核。
5. **翻车第一嫌疑 = GMU 地址**：本轮按上游改成 `gmu@3d6c000`，但设备现役 DT 是 `3d37000`。
   若 `adreno` probe 失败 / 桌面不亮 / 无 `msm_dpu … adreno` 日志 ⇒ 把 `sm8750.dtsi` 的 GMU 节点改回 `3d37000` 重编（先查原厂 DTB 定谁对）。
6. 收尾：`check-doctor` FAIL=0（`scripts/doctor/05-vk.sh`、`pitfalls-index.py`、`gen-scripts-index.py`、`reports-index.py` 重跑）；
   `versions/kernel-src-archive.tsv` 登记 `lts-74`；`versions/kernel-local-ledger.tsv` 加「a830 chip id 降级」件；
   `TASKS/UPSTREAM.md` 指针行；把 `reports/lts-74-s2-20261210.md` §7/§8 补成终读数（含 dtbs_check、framemd5）。

## 明早必须补的两条验证（别忘，S2 的验收面）

- **iris**：0004 零冲突落上，但上游 7.4 改的是 `formats[]` 去索引 + `iris_hw_caps.ubwc` 门控这个主题 ⇒ 必须跑
  `framemd5` 90/90 与软解一致（方法 = `archive/20261219-reports-old/iris-backport-1222157-20261127.md` §2.3）。
- **相机**：camss 出图抽检（gc08a8/s5kjns 的 pad ops 签名是这轮新改的，编译过 ≠ 出图对）。

## 卡人的（不要自己试）

- 设备物理动作（断电/按键/插拔）留用户。
- phoc T114 上游化要用户放行（`TASKS/HUMAN.md` H25）。
- S3（删 `wl2868c` + fastrpc non-secure）等 7.5，别提前删。

## 关键路径

- 树 `/home/xuqianhui/elden-cache/wt/lts-74`（HEAD `dece4c3a1` 起，之后可能又有提交）
- 编译日志 `/tmp/lts74-build2.log`
- 读数 `reports/lts-74-s2-20261210.md`；序列说明 `patches/replay-20261210-74/README.md`
- 方案 `reports/upstream-divergence-plan-20261210.md` §4 S2
