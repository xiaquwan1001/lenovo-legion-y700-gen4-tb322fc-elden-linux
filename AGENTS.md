# y700-elden — 项目说明与行为规范（唯一入口）

> **踩坑经验见 [`device/pitfalls/PITFALLS-INDEX.md`](device/pitfalls/PITFALLS-INDEX.md)（及 `<topic>/pitfalls/`）；设备口径见 [`device/docs/DEVICE/README.md`](device/docs/DEVICE/README.md)。**

**机型唯一**：联想拯救者 Y700 四代 = **TB322FC** = 代号 **elden** = SoC **SM8750(P)**。
研究面 = **让这块板子在主线 Linux 上功能完整**。

## 目标（按优先级）

- **G1 完整 Linux + 上游化**：主线 Linux **功能特性完整**，正确驱动全部原厂固件，向上游提交（checkpatch / DTC / `dtbs_check` 绿是出件前置）。
- **G2 安卓容器**：**主路线 = droidloom**（`droidloom/`）；Waydroid 冷备（`waydroid/`）。核心验收 = **可用性 + 风控/完整性等级**（GMS 登录、Play Integrity/SafetyNet、Widevine 能做到哪一级）。
- **拓展（不阻塞 G1–G3）**：UEFI 间接引导（`kernel/uefi/`）、Gunyah 虚拟化做 VM（`kernel/virtualization/`）。

## 仓库布局（按主题分仓，2026-12-21）

根目录只保留 `README.md` 与 `AGENTS.md`；其余全部按主题放入 `device/` `kernel/` `phosh/` `droidloom/` `waydroid/` `atl/` `ime/` `gaming/`。
每个主题内约定：`patches/`（补丁与备料）、`drafts/`（草稿/上游未定稿）、`scripts/`（脚本）、`reports/`（报告）、`pitfalls/`（踩坑）、`archive/`（归档），按需另有 `versions/` `reference/`。

- **设备文档**：`device/docs/DEVICE/README.md`（设备/分区/槽位）、`device/docs/RESOURCES/README.md`、`device/docs/RUNBOOK-BRINGUP/README.md`。
- **脚本落点**：通用设备/构建/刷写脚本 = `device/scripts/`；内核构建/配置脚本 = `kernel/build/scripts/`；上游发信工具 = `kernel/upstream/scripts/`；桌面栈脚本 = `phosh/scripts/`。
- **内核补丁**：`kernel/<子系统>/patches/`（上游系列备料见 `kernel/<子系统>/drafts/`，总则 `kernel/README.md`、`kernel/upstream/README.md`）。
- **踩坑**：`device/pitfalls/` 及 `<topic>/pitfalls/sessions/`，索引 `device/pitfalls/PITFALLS-INDEX.md`。
- **不纳管**：构建产物/运行镜像/备份（`device/out/` `device/backup/` `device/wt/` `device/logs/` `device/runs/` `kernel/cache/` 及上游源码软链）按 `.gitignore` 排除。

## 核心原则（每条只写判据口径，细节在指针处）

- **存储与文档**：扩容首选回收 Android 专属分区（`device/docs/DEVICE/README.md` §3）。
- **构建**：内核构建全走 `kbuild()`（`device/scripts/env-build.sh`）⇒ 槽位由它内部持/放（`build-slot take/drop`）、并行度用**授予值**；`ELDEN_NO_SLOT=1` 关掉（A/B 测量）、`ELDEN_SLOT_STRICT=1` 改成「拿不到就不编」。
- **chroot 构建免密入口**：phosh/phoc 一类只走 `sudo -n /usr/local/sbin/elden-chroot-build <源树> --name <名> [--test <名>…] -- <meson 参数…>`；封装 = `phosh/scripts/build-phosh-fork-tests.sh`（`--detach` 转后台）；**不要再写 `sudo bash ...`**（不在免密面内）。→ §附录 7.1
- **设备写入口优先**：能用 fastboot 完成的不进 EDL；先查 `device/scripts/` 既有入口（`slot-switch.sh`/`linux-gpt-apply.sh`/`gpt-slot-*.py`）；一次性写盘脚本不得只落 `out/`；归档 `.img` 禁跑 `fsck.f2fs -l` 一类原地改写工具。
- **上机先过 QEMU**：凡要烧设备/人肉看屏/`fastboot` 的验证，先写一条 QEMU 对照（`device/scripts/qemu-full-chain-smoke.sh`，单轮 ~35 s）；QEMU 判不了的面（真外设、EFI-stub 差异、电源域）显式写「需上机」。→ §附录 7.2
- **能力缺口默认上游化**：默认 = 查上游是否已有人在做 + **尝试提 PR/MR/issue**，并把缺口登记；本机规避只作「合入前临时手段」，**不得替代立项**。→ §附录 7.3
- **上游发信**：① 披露 AI 辅助；② 每条论断附可复现证据；③ 逐条回应 reviewer 不说套话；机器检查 `kernel/upstream/scripts/msg-style-check.py`。真正发出内核补丁/上游信件前须经用户二次核对（`kernel/upstream/scripts/send-approval.sh`）。→ §附录 7.5

## 项目记忆（只留「违反即事故」的一行判据）

- **开工两件事**（硬规则）：① 先查既有结论（`PITFALLS`/`<topic>/pitfalls`/相关报告）；② 确认在机内核/槽位与网络现态。
- 版本账：更新身份表**走** `kernel/build/scripts/vk-identity.py --update`（裸 `> 身份表` 会丢归档行）。
- 内核构建只走 `kernel/build/scripts/build-kernel.sh`（裸 `make` 按宿主 x86 重写 `.config`）；RAM 起新核前先部署整套 `/lib/modules/<UTS>`。
- **设备现态判据 = `device/scripts/device-ctl who`**：平板恒在 Linux，只看 `ssh 192.168.7.1`；`adb` 非空 ≠ 在 Android（同总线其他手机不属本项目，写操作前先确认归属）。
- 设备侧脚本只写 **POSIX sh**、整文件 `scp` 到 /tmp 再 `sh`；设备侧查进程统一 `ps -eo comm | grep -cx`（`pgrep -x` 曾有假阴性）。
- 本仓设备侧模式写字符组（`[t]tyACM`）+ `grep -vw $$`（`pkill -f`/`pgrep -f` 自匹配）。
- `PITFALLS` 编号只补不重排；正文行首 `N. ` 会被当成条目定义（有序列表写 `- **…**`）；条目标题必须含 `## #NNN`。
- **不要在本机平板上编译**（慢）：内核用 aarch64-linux-gnu，musl 用户态用 `~/toolchains/aarch64-linux-musl-cross`。
- **自编件替发行版同名包的二进制，只 `install` 会被 apt 静默冲掉**（实测 phoc 被换回原件）⇒ 必须 `dpkg-divert --divert <bin>.dpkg-dist` + `apt-mark hold`；脚本 `phosh/scripts/phoc-install.sh`。
- **权限/交互终端缺口 = 人工门**（需密码/交互终端不满足）⇒ 立即停并上报；**不得用旧镜像/旧产物/旧报告命令/降级通道绕过**。

## 禁止项与硬断言（踩坑结论；每条可判真假）

- 禁止在设备侧用 `pgrep -x`/`pkill -x` 判进程（busybox 语义相反）⇒ 用 `ps -eo comm | grep -cx <comm>`。
- 禁止用 `ssh 'cat > f'` 写设备文件 ⇒ 用 `device/scripts/device-ctl put <src> <dst>`，读回用 `get`。
- 禁止在归档 `.img` 上原地跑 `fsck.f2fs -l` 等改写工具 ⇒ 先复制副本再操作。
- 禁止裸 `make` 构建内核（会按宿主 x86 重写 `.config`）⇒ 只走 `kernel/build/scripts/build-kernel.sh` / `kbuild()`。
- 禁止在本机平板上编译（慢且会热复位）。
- 禁止跳过 QEMU 直接做需烧设备/看屏的验证 ⇒ 先跑 `device/scripts/qemu-full-chain-smoke.sh` 对照；QEMU 判不了的面显式写「需上机」。
- 禁止无设备证据写「已修复/已解决」；间歇性故障单次样本无效。
- 禁止同一失败第 3 次仍原样重试 ⇒ 改缓解措施或停下复盘。
- 禁止把密钥/token/凭据写进仓库；凭据问题直接上报用户。
- 禁止未备份就写分区/GPT/boot 槽/固件（先 dump 将覆盖分区 + GPT 双表 + 记回滚路径）；写后读回校验。
- 禁止跨容量档复用 GPT 二进制 ⇒ 每单元现 dump 再手术。
- 禁止用 `fastboot fetch` 备份（本机 ABL 不支持）⇒ 设备侧 `dd`/EDL 读回。
- 禁止设备侧脚本用 bashism ⇒ 一律 POSIX sh，整文件 `scp` 到 `/tmp` 再 `sh`。
- 禁止用 `reboot2 bootloader`/裸 `systemctl reboot --reboot-argument` 假定形态 ⇒ 只走 `device/scripts/lib-soft-bootloader.sh` 探测。
- 新踩坑先问「能否机械化」：能 ⇒ 加门禁/测试；不能 ⇒ 在本节加一行断言，因果链放 `<topic>/pitfalls/`。

---

# 附录：操作细则

## 7.1 chroot 构建免密入口

- 入口只有一条：`sudo -n /usr/local/sbin/elden-chroot-build <源树> --name <名> [--test <名>…] -- <meson 参数…>`。该脚本 root 拥有，sudoers 只放行这一条命令；chroot 内构建降权 **uid 1000**；源树白名单 = `~/y700-elden`、`~/elden-cache`、`~/src`、`/tmp`。
- 仓库侧封装 = `phosh/scripts/build-phosh-fork-tests.sh`（`--detach` 转后台）。
- **不要再写 `sudo bash ...`**——那条不在免密面内，会卡在密码提示（非交互会话直接死等）。
- 适用范围：phosh/phoc/stevia 这类要 sid 依赖齐的 chroot 构建。内核（aarch64-linux-gnu 交叉）与 musl 用户态不走这条。

## 7.2 上机之前先过 QEMU

- 判据：凡是要烧设备 / 人肉看屏 / 进 `fastboot` 的验证，先补一条 QEMU 对照（`device/scripts/qemu-full-chain-smoke.sh`）并配负数对照；QEMU 判不了的面（真外设、EFI-stub 差异、电源域）必须在报告里**显式写「需上机」**，不得用 QEMU 绿冒充上机绿。
- 配方与边界：`-M virt,acpi=off`；`ramfb` 能出字、`virtio-gpu` 不能（详见 `device/` 内相关报告）。

## 7.3 能力缺口与上游化

- 触发面：上游缺能力 / 驱动 / 控制链 / 接口（范例 = 数据线 SDP 只 100 mA，mainline 无 charger 控制链）。
- 默认动作三步：① 查上游是否已有人在做（issue / MR / 邮件列表）；② 按上游要求**尝试**提 PR/MR/issue；③ 把缺口写成待办记录，与「本机规避」并列记录，**不得用规避替代立项**。
- 上游化三问门（写代码前）：① 有对应主线子系统 → 必须用其框架；② 有同类芯片驱动 → 复用/扩展而非新写；③ 硬件事实进 DT/数据表、软件策略才进 C。
- G1 上游化分级与顺序：checkpatch / DTC / `dtbs_check` 绿是出件前置；投递前按目标仓贡献要求做查重与披露。
- G2 验收一律按「取证判定」写：GMS 登录 / Play Integrity / SafetyNet / Widevine 各自做到哪一级，附可复现证据；不预设「不可能」，也不承诺结果。

## 7.4 构建槽位与 A/B 测量

- 内核构建统一走 `kbuild()`（`device/scripts/env-build.sh`）：开编自动 `build-slot take`、结束（含失败）自动 `drop`，并行度用**授予值**。
- 开关：`ELDEN_NO_SLOT=1` 关掉自动槽位（A/B 测量用）、`ELDEN_SLOT_STRICT=1` 改成「拿不到就不编」。
- 非 kbuild 的构建才手动 `slots run`；手动 `build-slot take/drop` 只留给非 kbuild 场景。

## 7.5 外发审批与常设授权

- **外发策略**：内核补丁与上游信件在发送前必须显式通知用户做二次核对 —— 运行 `kernel/upstream/scripts/send-approval.sh --request --series <目录>` 生成待发摘要（含逐枚 Subject、收件人、preflight receipt、内容指纹），把摘要呈给用户；得到批准后才能发（`kernel/upstream/SEND-TEMPLATE.sh` 会校验 approved 行 + 指纹一致）。批准/发信台账在 `kernel/upstream/versions/`。**issue 评论 / 回信**（非新补丁）按「默认允许、发完报备」。
- **发信频率/节奏闸**：同一收件人域 / 同一邮件列表 / 同一系列族 ≤1 次/天；同一目标子系统列表 7 天内 ≤2 次；同一系列族两版之间 ≥2 天；答复不受限（逐条回应是维护者要的行为），只按地址限 ≤3 封/天。实现 = `kernel/upstream/scripts/send/rate.py`。
- **常设授权**：备料 / 编译 / 上机 / 简洁草案 / 可复现脚本 / diff+回滚方案这六类动作一律不必逐次请示。**仍保留的两道闸**：① 真正**发出**内核补丁/上游信件前跑 `send-approval.sh --request`；② 任何会**写设备槽位/分区**的动作仍走 `device/scripts/device-lock.sh` + 显式回滚命令，并写进报告（回退动作同轮写进报告）。
- **ATL 上游化**：`gitlab.com/android_translation_layer/{android_translation_layer,bionic_translation,art_standalone}` 的 issue / MR 投递默认允许；**发前必须**：① 逐字读过目标仓贡献要求；② 查重（同类 issue 与 MR 含 closed）；③ AI 辅助披露 + 可复现证据。同一仓每轮 ≤1 条。

## 7.6 执行原则

- 主机侧一切（构建/打包/编译/静态分析/检索/脚本/基准）+ 设备侧只读探测 + 常规设备写操作（经 `device/scripts/device-lock.sh` 串行访问）⇒ **直接执行**，不必逐条请示。
- 有写坏风险的写入（分区/GPT/boot 槽/dtbo/vbmeta/固件，以及任一次 `fastboot` 写前）⇒ **先备份**（将覆盖分区 + GPT 双表 dump + 记录回退路径；备份手段 = 设备侧 `dd` / 官方线刷包解出 / EDL 读回——本机 ABL 无 `fastboot fetch`），再执行；写后读回校验。
- 物理上必须人做（按键组合、插拔线缆/耳机、断电、EDL 短接）⇒ 停下，给精确步骤与预期现象，**请用户操作**。
- 执行中出现超出预期的错误（失败模式与已知 `PITFALLS`/`RUNBOOK` 不符、设备不回退、无可用通道、反复重启）⇒ **停止重试**，保留现场，给用户可执行的检查/恢复步骤。
- 凭据/账号/权限/隐私属外部干预，直接上报用户。
- 汇报先数字结论、后细节，一页内；状态词只允许「未解 / 未证实 / 未上机」；失败与半成品必落盘（证据进 `<topic>/reports/`、补丁进 `<topic>/patches/`）。
- 提交+推送绑定：本地 commit 后同轮推送 `github` 与 `origin` 双远端，不留领先提交过夜。
