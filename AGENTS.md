
# 仓库布局与准则

根目录只留 `README.md` 与 `AGENTS.md`。其余按主题归档，主题内约定：`patches/`（补丁与备料）、`drafts/`（草稿/上游未定稿）、`scripts/`、`reports/`、`pitfalls/`、`archive/`，按需另有 `versions/` `reference/`。主题清单与入口见 `README.md` 仓库地图。

## 落点规则

- `device/` 只放"怎么和设备打交道"（控制/取证/写读/刷写），不放"设备上装什么"。
- `forensic/`：pstore/kexec/kdump/forensic-channel 报告与脚本；内核态 pstore 补丁备料仍在 `kernel/general/drafts/`。
- `hostnet/`：主机侧网络/代理/时间。
- 脚本落点：通用设备/刷写 = `device/scripts/`；取证 = `forensic/scripts/`；主机网络 = `hostnet/scripts/`；发行版构建 = `distro/scripts/`；内核构建 = `kernel/build/scripts/`；上游发信 = `kernel/upstream/scripts/`；桌面栈 = `phosh/scripts/`；UEFI/引导链 = `uefi/<小节>/scripts/`。
- 设备文档入口：`device/docs/{DEVICE,RESOURCES,RUNBOOK-BRINGUP}`。
- 决策与踩坑以 Git 中的 Markdown 正文为准，不能只留在会话、任务板、索引或本地数据库。收尾时将本次正文和对应索引一起提交；提交后 `git status --short --ignored -- <本次文档路径…>` 应无输出。
- 决策：在所属主题的 `reports/<事项>-decision-YYYYMMDD.md` 记录结论、取舍与证据；已有专题文档就原位更新，不另抄一份。归档后用 `git log --follow -- <正文路径>` 追溯。
- 踩坑：`<topic>/pitfalls/sessions/` 正文及[总索引](device/pitfalls/PITFALLS-INDEX.md)；检索 `device/scripts/pitfall query`。`pitfalls.db` 只作本地检索，不入库。
- 汇报：先数字结论、后细节，状态词只允许「未解/未证实/未上机/未部署」；失败与半成品必落盘（证据进 `<topic>/reports/`、补丁进 `<topic>/patches/`）。
- 不纳管：构建产物/运行镜像/备份按 `.gitignore` 排除（`device/out/` `device/backup/` `device/wt/` `device/logs/` `device/runs/` `kernel/cache/` 及上游源码软链）。

## 核心原则（每条只写判据口径，细节在指针处）

- **chroot 构建免密入口**：phosh/phoc 只走 `sudo -n /usr/local/sbin/elden-chroot-build <源树> --name <名> [--test <名>…] -- <meson 参数…>`；封装 `phosh/scripts/build-phosh-fork-tests.sh`。
- **主线是 Linux**：卡 ZUXOS 动画查系统初始化/重启循环；[开机向导仅作派单漂移反例](Android/archive/reports/zuxos-boot-scope-decision-20261231.md)，不得建卡、派单或为此重置设备。
- **真机允许派发**：旧会话的禁用措辞不作为全局禁令；夜间无人值守时，已验证稳定的常规操作（含 fastboot 查询、槽闸内 RAM 启动、可回退的标准切槽）不逐轮等确认；跳过直接写 GPT、改引导或可能挂死需现场救援的操作。租约、QEMU、备份和读回要求不变，见[准入边界](device/reports/unattended-device-decision-20261231.md)。
- **设备写入口优先**：能用 fastboot 的不进 EDL；先查 `device/scripts/` 既有入口（`slot-switch.sh`/`linux-gpt-apply.sh`/`gpt-slot-*.py`）。
- **`fastboot boot` 必须走槽闸**：统一入口 `device-ctl fb-boot <img>` / `device/scripts/fb-boot.sh`。两系统共存下 active=a 时 `fastboot boot` 卡 Lenovo logo 可能因为dtbo合并；先 `slot-switch.sh b`。因果链见 #194/#600。
- **上机先过 QEMU**：凡要烧设备/人肉看屏/`fastboot` 的验证，先写一条 QEMU 对照（`device/scripts/qemu-full-chain-smoke.sh`）；QEMU 判不了的面显式写"需上机"。
- **先验真机前提再扩测**：最小 QEMU 对照后，先在准入范围内实测能否决路线的同机前提；缺证先补最小实测或记录具体阻塞，实机反证即停该路线，不再堆依赖它的模拟矩阵或派下游卡（[B17 反例](forensic/pitfalls/sessions/980-b17-device-first.md)）。
- **未上机必须留卡**：每轮收尾或交接前，凡仍需真机验证的项（含仅离线、仅 QEMU、只读前置或部分实测），按[待测登记](.agents/skills/elden-decision-review/SKILL.md#待测登记)在 taskboard 新建或更新 `[需后续上机]` 卡，回读并汇报卡号；接续和前置变化时复查，不只看 `--ready`。
- **停下前复核**：准备等授权/`ready=0`/报告写“待裁”时，先按[决策复核](.agents/skills/elden-decision-review/SKILL.md)倒查依赖与权限；只问确实需要人的动作，不因任务板无卡全局停工。
- **能力缺口默认上游化**：默认查上游是否已有人在做 + 尝试提 PR/MR/issue 并登记。
- **上游发信**：机器检查 [msg-style-check.py](kernel/upstream/scripts/msg-style-check.py)；实发前须经用户核对定稿（[send-gate.sh](kernel/upstream/scripts/send-gate.sh)）。[普通原线程回信](upstream/etiquette/upstream-mail-ustc/SKILL.md#1-内核原线程回信)展示全文与收件人后，同版明确同意一次即可，不另索审阅声明；须本人报送的发现不代发。
- **内核线 DCO 签署**:父会话发布前核对提交和正文的署名来源，U10 只判存在；非内核上游仓（如 fdo MR）不要求签名
- **脚本**：不写死个人家目录、用户名、单机序列号。

## 项目记忆（只留"违反即事故"的一行判据）

- 版本账：更新身份表走 `kernel/build/scripts/vk-identity.py --update`（裸 `>` 会丢归档行）。
- 内核构建只走 `kernel/build/scripts/build-kernel.sh`（裸 `make` 会按宿主 x86 重写 `.config`）；RAM 起新核前先部署整套 `/lib/modules/<UTS>`。
- 设备现态判据 = `device/scripts/device-ctl who`。
- 设备侧脚本写先 POSIX sh、整文件 `scp` 到 /tmp 再 `sh`；查进程统一 `ps -eo comm | grep -cx`（`pgrep -x` 有假阴性）。
- 本仓设备侧模式写字符组（`[t]tyACM`）+ `grep -vw $$`（`pkill -f`/`pgrep -f` 自匹配）。
- 不要在本机平板上编译：内核用 aarch64-linux-gnu，musl 用户态用 `~/toolchains/aarch64-linux-musl-cross`。
- 自编件替发行版同名包，只 `install` 会被 apt 静默冲掉 ⇒ 必须 `dpkg-divert --divert <bin>.dpkg-dist` + `apt-mark hold`；脚本 `phosh/scripts/phoc-install.sh`。
- 权限/交互终端缺口 = 人工门（需密码/交互终端不满足）⇒ 立即停并上报；不得用旧镜像/旧产物/旧报告命令/降级通道绕过。

## 禁止项与硬断言（每条可判真假）

- 禁止在归档 `.img` 上原地跑 `fsck.f2fs -l` 等改写工具 ⇒ 先复制副本再操作。
- 禁止无设备证据写"已修复/已解决"；间歇性故障单次样本无效。
- 禁止在仓根对 `.` 跑 `grep -rn`/`find`/`grep -rln`（会扫进被忽略的 `kernel/cache/` 巨型树与 `device/out/`）⇒ 只查定向路径，或 `git grep ... -- ':!kernel/cache' ':!device/out'`；全树必须显式 `--exclude-dir={.git,out,cache,node_modules}`。
- 禁止未备份就写分区/GPT/boot 槽/固件（先 dump 将覆盖分区 + GPT 双表 + 记回滚路径）；写后读回校验。
- 禁止跨容量档复用 GPT 二进制
- 禁止用 `fastboot fetch` 备份（本机 ABL 不支持）⇒ 设备侧 `dd`/EDL 读回。
- kexec 暖启若旧核加载过 `qcom_iris`（未 quiesce PAS/video_mem），新核首次写 `video@9c300000` 会 external abort；暖启取证前先 `rmmod qcom_iris`（或旧核启动 `blacklist qcom_iris`），修复走驱动 `.shutdown`/kexec quiesce。
- 走 `device/scripts/lib-soft-bootloader.sh` 探测。
- 禁止在 active=a（stock Android，`dtbo_a` 非假件）时直接 `fastboot boot`：ABL 会把 active 槽的 dtbo 合进内核 DT ⇒ 卡 Lenovo logo 后回 fastboot；先 `device/scripts/slot-switch.sh b`，`device-ctl who` 现态行会提示 active 槽。
- 新踩坑先问"能否机械化"：能 ⇒ 加门禁/测试；不能 ⇒ 在本节加一行断言，因果链放 `<topic>/pitfalls/`。
