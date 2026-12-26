## 仓库布局（按主题分仓，2026-12-21）

根目录只保留 `README.md` 与 `AGENTS.md`；其余全部按主题放入 `distro/` `device/` `kernel/` `uefi/` `Android/` `phosh/` `droidloom/` `waydroid/` `atl/` `ime/` `gaming/` `upstream/` `forensic/` `hostnet/` `integrity/` `sensors-userspace/`。
每个主题内约定：`patches/`（补丁与备料）、`drafts/`（草稿/上游未定稿）、`scripts/`（脚本）、`reports/`（报告）、`pitfalls/`（踩坑）、`archive/`（归档），按需另有 `versions/` `reference/`。

- **设备文档**：入口 `git ls-files 'device/docs/*'`（设备/分区/槽位、资源、上机手册）；`device/` 只放「怎么和设备打交道」（设备控制/取证/写读/刷写），不放「设备上装什么」。
- **发行版用户态**：`distro/`（`distro/README.md`）= 装进设备的 Linux 发行版面——`rootfs/`（根构建配方）、`initramfs/`（`init` 真源）、`packaging/elden-userland/`（用户态固化包）、`mobian/`（Mobian 下游打包/配方/CI 备料）。
- **上游跟进闭环**：`upstream/`（`upstream/README.md`；扫描 `upstream/scripts/upstream-watch.py`、退役棘轮 `upstream/scripts/upstream-retire-check.py`、台账 `upstream/versions/*.tsv`）；投递礼仪/文风技能包在 `upstream/etiquette/`；内核投递门在 `kernel/upstream/`。
- **桌面栈**：`phosh/` 按上游组件分 `shell/` `phoc/` `stevia/` `pms/` `gtk/` `ux/`（各含自己的 `patches/ drafts/ reports/ scripts/`）；主题级构建/部署脚本留 `phosh/scripts/`。
- **取证通道**：`forensic/`（pstore/kexec/kdump/forensic-channel 报告与脚本）；内核态 pstore 补丁备料仍在 `kernel/general/drafts/`。
- **主机侧网络/代理/时间**：`hostnet/`（`hostnet/scripts/`、`hostnet/waydroid-proxy/`）。
- **安卓容器鉴权/完整性**：`integrity/`（Play Integrity / Widevine / AppSealing / KSU / ZUXOS 风控面）。
- **传感器用户态**：`sensors-userspace/`（libssc / iio-sensor-proxy / sensorspd 用户态；内核态在 `kernel/sensors/`，部署包在 `distro/packaging/elden-userland/`）。
- **脚本落点**：通用设备/刷写脚本 = `device/scripts/`；取证脚本 = `forensic/scripts/`；主机网络/代理/时间 = `hostnet/scripts/`；发行版构建/校验脚本 = `distro/scripts/`；内核构建/配置脚本 = `kernel/build/scripts/`；上游发信工具 = `kernel/upstream/scripts/`；桌面栈脚本 = `phosh/scripts/`（组件探针在 `phosh/<组件>/scripts/`）；UEFI/引导链脚本 = `uefi/<小节>/scripts/`（`mu-silicium/` `grub-esp/` `slot-gpt-bcb/`）。
- **内核补丁**：`kernel/<子系统>/patches/`（上游系列备料见 `kernel/<子系统>/drafts/`；投递规则复核 `git log -5 -- kernel/upstream/README.md`）。
- **踩坑**：`device/pitfalls/` 及 `<topic>/pitfalls/sessions/`；检索 `device/scripts/pitfall query`，索引 `git log -3 -- device/pitfalls/PITFALLS-INDEX.md`。
- **不纳管**：构建产物/运行镜像/备份（`device/out/` `device/backup/` `device/wt/` `device/logs/` `device/runs/` `kernel/cache/` 及上游源码软链）按 `.gitignore` 排除。

## 核心原则（每条只写判据口径，细节在指针处）

- **chroot 构建免密入口**：phosh/phoc 一类只走 `sudo -n /usr/local/sbin/elden-chroot-build <源树> --name <名> [--test <名>…] -- <meson 参数…>`；封装 = `phosh/scripts/build-phosh-fork-tests.sh`（`--detach` 转后台）
- **设备写入口优先**：能用 fastboot 完成的不进 EDL；先查 `device/scripts/` 既有入口（`slot-switch.sh`/`linux-gpt-apply.sh`/`gpt-slot-*.py`）；归档 `.img` 禁跑 `fsck.f2fs -l` 一类原地改写工具。
- **`fastboot boot` 必须走槽闸**：统一入口 `device-ctl fb-boot <img>` / `device/scripts/fb-boot.sh <img>`（`lib-fastboot.sh` 的 `fb_boot_safe`/`fb_boot_guard`）。两系统共存下 a 槽 = stock Android（`dtbo_a` 含原厂 Android overlay），b 槽 = Linux（`dtbo_b` 为假件）；ABL 只把 **active 槽** 的 dtbo 合并进内核 DT ⇒ active=a 时 `fastboot boot` 必卡 Lenovo logo 后回 fastboot。先 `slot-switch.sh b`（或确认 `dtbo_a` 已全 0 再 `FB_ALLOW_ACTIVE_A=1`）。
- **上机先过 QEMU**：凡要烧设备/人肉看屏/`fastboot` 的验证，先写一条 QEMU 对照（`device/scripts/qemu-full-chain-smoke.sh`，单轮 ~35 s）；QEMU 判不了的面（真外设、EFI-stub 差异、电源域）显式写「需上机」。
- **能力缺口默认上游化**：默认 = 查上游是否已有人在做 + **尝试提 PR/MR/issue**，并把缺口登记；本机规避只作「合入前临时手段」，**不得替代立项**。
- **上游发信**：① 披露 AI 辅助；② 每条论断附可复现证据；③ 逐条回应 reviewer 不说套话；机器检查 `kernel/upstream/scripts/msg-style-check.py`。真正发出内核补丁/上游信件前须经用户二次核对（`kernel/upstream/scripts/send-gate.sh`）。
- **脚本硬编码**：新增/改写脚本用 `$(dirname "$0")`/仓根派生路径与环境变量（`ELDEN_SERIAL`、`TAB`、`SAMSUNG_MOUNT`/`L2_DIR`、`DEV_USER` 等）覆盖，不写死个人家目录、用户名、单机序列号。

## 项目记忆（只留「违反即事故」的一行判据）

- 版本账：更新身份表**走** `kernel/build/scripts/vk-identity.py --update`（裸 `> 身份表` 会丢归档行）。
- 内核构建只走 `kernel/build/scripts/build-kernel.sh`（裸 `make` 按宿主 x86 重写 `.config`）；RAM 起新核前先部署整套 `/lib/modules/<UTS>`。
- **设备现态判据 = `device/scripts/device-ctl who`**：平板恒在 Linux，只看 `ssh 192.168.7.1`；`adb` 非空 ≠ 在 Android（同总线其他手机不属本项目，写操作前先确认归属）。
- 设备侧脚本只写 **POSIX sh**、整文件 `scp` 到 /tmp 再 `sh`；设备侧查进程统一 `ps -eo comm | grep -cx`（`pgrep -x` 曾有假阴性）。
- 本仓设备侧模式写字符组（`[t]tyACM`）+ `grep -vw $$`（`pkill -f`/`pgrep -f` 自匹配）。
- **不要在本机平板上编译**（慢）：内核用 aarch64-linux-gnu，musl 用户态用 `~/toolchains/aarch64-linux-musl-cross`。
- **自编件替发行版同名包的二进制，只 `install` 会被 apt 静默冲掉**（实测 phoc 被换回原件）⇒ 必须 `dpkg-divert --divert <bin>.dpkg-dist` + `apt-mark hold`；脚本 `phosh/scripts/phoc-install.sh`。
- **权限/交互终端缺口 = 人工门**（需密码/交互终端不满足）⇒ 立即停并上报；**不得用旧镜像/旧产物/旧报告命令/降级通道绕过**。

## 禁止项与硬断言（踩坑结论；每条可判真假）

- 禁止在设备侧用 `pgrep -x`/`pkill -x` 判进程（busybox 语义相反）⇒ 用 `ps -eo comm | grep -cx <comm>`。
- 禁止在归档 `.img` 上原地跑 `fsck.f2fs -l` 等改写工具 ⇒ 先复制副本再操作。
- 禁止无设备证据写「已修复/已解决」；间歇性故障单次样本无效。
- 禁止在仓根对 `.` 跑 `grep -rn`/`find`/`grep -rln`（会无差别扫进被忽略的 `kernel/cache/` 巨型树与 `device/out/`，子代理/会话实测多次 240s+ 卡死）⇒ 只查定向路径，或 `git grep ... -- ':!kernel/cache' ':!device/out'`；全树必须显式 `--exclude-dir={.git,out,cache,node_modules}`；因果链见 #953。
- 禁止未备份就写分区/GPT/boot 槽/固件（先 dump 将覆盖分区 + GPT 双表 + 记回滚路径）；写后读回校验。
- 禁止跨容量档复用 GPT 二进制 ⇒ 每单元现 dump 再手术。
- 禁止用 `fastboot fetch` 备份（本机 ABL 不支持）⇒ 设备侧 `dd`/EDL 读回。
- kexec 暖启若旧核加载过 `qcom_iris`（未 quiesce PAS/video_mem），新核首次写 `video@9c300000` 会 external abort；暖启取证前先 `rmmod qcom_iris`（或旧核启动 `blacklist qcom_iris`），修复走驱动 `.shutdown`/kexec quiesce。
- 只走 `device/scripts/lib-soft-bootloader.sh` 探测。
- 禁止在 active=a（stock Android，`dtbo_a` 非假件）时直接 `fastboot boot`：ABL 会把 active 槽的 dtbo 合进内核 DT ⇒ 卡 Lenovo logo 后回 fastboot（#194/#600）；先 `device/scripts/slot-switch.sh b`，`device-ctl who` 现态行会提示 active 槽。
- 新踩坑先问「能否机械化」：能 ⇒ 加门禁/测试；不能 ⇒ 在本节加一行断言，因果链放 `<topic>/pitfalls/`。
- 汇报先数字结论、后细节，一页内；状态词只允许「未解 / 未证实 / 未上机」；失败与半成品必落盘（证据进 `<topic>/reports/`、补丁进 `<topic>/patches/`）。

