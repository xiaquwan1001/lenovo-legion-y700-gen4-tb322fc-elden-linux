# y700-elden — 项目说明
**Canonical open work: `TASKS/README.md`**（§7 = M 系列上游化，循环里引用必须带章节；其余按未关闭小节的优先级排）
（工作面声明：续轮走 `auto_switch`（全局规则 15））

- **机械任务队列（pi-taskboard）**：跨会话待办入板 = `taskboard create <title> --cwd . [--level pN] --spec ...`；领取/进度/完成 = `claim` / `progress --note` / `done`（或工具 `taskboard` / `/board`）。任务指针 = `.pi/taskboard-pointer.md`（生成块，状态变更自动刷新）；漂移门 = `taskboard index --file .pi/taskboard-pointer.md --check`（已接入 `scripts/close-txn.sh` 的 gens 步，单据 `reports/taskboard-wire-20261217.md`）。**同一工作不双写**：未入板可留原路径，已入板只走板。pump 自动派发：本项目在 `allow.json` 已 enabled（也支持仅手工 claim）。

> **项目描述只在本文件（细则已下沉 `.pi/AGENT-OPS.md` §8）。** 做事规范见 **`.pi/AGENT-OPS.md`**（agent 行为/授权唯一入口）；
> 踩坑经验见 **`PITFALLS/README.md`**（开发经验唯一入口）；文档地图与状态见 **`INDEX.md`**（唯一入口）。

**机型唯一**：联想拯救者 Y700 四代 = **TB322FC** = 代号 **elden** = SoC **SM8750(P)**。
研究面 = **让这块板子在主线 Linux 上功能完整**（固件/驱动为主；刷写只是手段）。

## 目标（按优先级）

- **G1 完整 Linux + 上游化**：主线 Linux **功能特性完整**，正确驱动全部原厂固件（ADSP/CDSP/WCN7861/GPU/触屏/触觉/功放/tplg/相机…）；
  达标后**按模块向上游提交**（checkpatch/DTC/`dtbs_check` 绿；分级与顺序 **以 `TASKS/README.md` §7 为准**）。
- **G2 安卓容器**：**不依赖 Android 宿主**运行安卓应用；**主路线 = droidloom**（2026-11-28 用户裁决，Waydroid 降冷备；推翻条件 = `archive/20261219-reports-old/android-compat-route-decision-20261128.md`）。
  核心验收 = **可用性 + 风控/完整性等级**（GMS 登录、Play Integrity/SafetyNet、Widevine 能做到哪一级）；**取证判定，不预设"不可能"也不承诺**（`RESOURCES/README.md` §1.3、`TASKS/README.md` §5 Q1/§6）。
- **G3 x86 模拟**：以 **Steam 游戏**为验收载体，跑通 x86 用户态/游戏（Box64 + Wine/Proton）；**拓展（不阻塞 G1–G3）**：UEFI 间接引导、Gunyah 虚拟化做 VM（`TASKS/README.md` §4/§5）。

## 核心原则（每条只写判据口径，细则在指针处）

- **设备等价**：同型号多台**物理地位完全等价**，唯一差异 = 容量；身份 = **(SN, hwboardid, 容量)**；任务按单元**当前状态**分派，
  产出必须**设备无关**（运行时读实际 GPT/DT）；称 **U1 / U2**；备份 `backup/<SN>-<容量档>/`；**禁用** `new-tablet` 与「两轨分机」。→ `DEVICE/README.md`
- **存储与文档**：容量按体量一次给足、扩容首选回收 Android 专属分区（`DEVICE/README.md` §3），不写死配置；文档唯一入口 `INDEX.md`（§0 状态摘要、§2 入口阶梯）。
- **构建抢槽位**：内核构建全走 `kbuild()`（`scripts/env-build.sh`）⇒ 槽位由它内部持/放（`build-slot take/drop`；不要在外面手写配对）、并行度用**授予值**；
  `ELDEN_NO_SLOT=1` 关掉（A/B 测量）、`ELDEN_SLOT_STRICT=1` 改成「拿不到就不编」；非 kbuild 构建才手动 `slots`（全局规则 17/22/31）。
- **chroot 构建免密入口**：phosh/phoc 一类只走 `sudo -n /usr/local/sbin/elden-chroot-build <源树> --name <名> [--test <名>…] -- <meson 参数…>`；
  封装 = `scripts/build-phosh-fork-tests.sh --detach`；**不要再写 `sudo bash scripts/...`**（不在免密面内）。→ `.pi/AGENT-OPS.md` §8.1
- **设备写入口优先**：能用 fastboot 完成的不进 EDL；先查 `scripts/` 既有入口（`slot-switch.sh`/`linux-gpt-apply.sh`/`gpt-slot-*.py`）；一次性写盘脚本不得只落 `out/`；归档 `.img` 禁跑 `fsck.f2fs -l` 一类原地改写工具。→ `.pi/AGENT-OPS.md` §2
- **上机先过 QEMU**：凡要烧设备/人肉看屏/`fastboot` 的验证，先写一条 QEMU 对照（`scripts/qemu-full-chain-smoke.sh`，单轮 ~35 s）；
  QEMU 判不了的面（真外设、EFI-stub 差异、电源域）显式写「需上机」。→ `archive/20261219-reports-old/qemu-usage-survey-20261112.md`、`.pi/AGENT-OPS.md` §8.2
- **能力缺口默认上游化（2026-11-25 用户定）**：上游缺能力/驱动/控制链/接口时，默认 = 查上游是否已有人在做 + 按 `TASKS/README.md` §7
  口径**尝试提 PR/MR/issue**，并把缺口写成台账待办行；本机规避只作「合入前临时手段」，**不得替代立项**。投递仍按 §7 逐次批准。→ `.pi/AGENT-OPS.md` §8.3
- **上游发信**（三件前提）：① 开头披露 AI 辅助（作者校对，内容/测量/决定归作者）；② 每条论断附可复现证据；③ **逐条**回应 reviewer，不遗漏不说套话。
  风格硬线：写给人看、只写直接相关内容、**通用代码不得出现产品/平台特例**、不加「实际没用」的东西（技能 `upstream-kernel-style`，机器检查 `scripts/msg-style-check.py`）。
  **外发策略（2026-11-27 用户改）：默认一律允许，发完立刻报备**（同轮把 MID/链接、原始日志、lore 回读写进 `SENT.md` 与报告）；审批/频率闸全文 = `.pi/AGENT-OPS.md` §7。
- **通用技能在全局** `~/.pi/agent/skills/{android,software-development}/`；旧 `.pi/skills/<名>` 是历史写法（清单 `.pi/skills/README.md`）。自 2026-12-19 起，低使用/项目专属技能一律 `disable-model-invocation`（不自动注入；需要时 `/skill:<名>` 或 read 正文）。

> 模型/别名/并发/限流口径见全局 `rules/cross-project.md` + `models.json`/`settings.json` 的 `subagents` 段 + 技能 `ustc-model-gateway`、`subagent-dispatch`。

## 项目记忆（2026-11-13 收束：只留「违反即事故」的一行判据；细节在指针处）

- **开工三件事**（2026-11-14 立，硬规则）：① 核对最近 2–3 轮会话 vs 文档（不一致以有实测证据那条为准并同轮改文档）；
  ② 先查 `PITFALLS` 既有结论；③ 确认在机内核/槽位与网络现态。→ `.pi/AGENT-OPS.md` §0
- 版本账：更新身份表**只走** `scripts/vk-identity.py --update`（增量合并、行序无关，结构上不可能删行；裸 `> 身份表` 会丢归档行）；清镜像只走 `scripts/out-archive.py`（默认 dry-run）。
- 内核构建只走 `scripts/build-kernel.sh`（裸 `make` 按宿主 x86 重写 `.config`）；RAM 起新核前先部署整套 `/lib/modules/<UTS>`。
- **设备现态判据 = `scripts/device-ctl who`**：平板恒在 Linux，只看 `ssh 192.168.7.1`；`adb` 非空 ≠ 在 Android（P40 Pro 属他人任务，写操作先 `dev-lease status` 确认归属）。
- 设备侧脚本只写 **POSIX sh**、整文件 `scp` 到 /tmp 再 `sh`；设备侧查进程统一 `ps -eo comm | grep -cx`（`pgrep -x` 曾有假阴性）。
- `pkill -f`/`pgrep -f` 自匹配的成因与判据见技能 `pkill-self-match`；本仓设备侧模式写字符组（`[t]tyACM`）+ `grep -vw $$`。
- `PITFALLS` 编号只补不重排；正文行首 `N. ` 会被当成条目定义（有序列表写 `- **…**`）；条目标题必须含 `## #NNN`。
- **不要在本机平板上编译**（过热 → 断电重启到 BL）：内核用 aarch64-linux-gnu，musl 用户态用 `~/toolchains/aarch64-linux-musl-cross`。
- **自编件替发行版同名包的二进制，只 `install` 会被 apt 静默冲刷**（实测 phoc 被换回原件）⇒ 必须 `dpkg-divert --divert <bin>.dpkg-dist` + `apt-mark hold`；脚本 `scripts/phoc-install.sh`，细则 `PITFALLS #654`。
- 「收尾」= 产物落盘 + SSOT 同步 + 设备安全态 + `check-doctor` **FAIL=0**（WARN 逐条归类：本轮修 / 已登记豁免；C 类存量不阻塞）+ 工作区 clean。→ `.pi/AGENT-OPS.md` §5
- **权限/交互终端缺口 = 人工门**（`sudo_exec` 报 requires an interactive session、命令不在 NOPASSWD、需密码/交互终端）⇒ 立即停并上报；**不得用旧镜像/旧产物/旧报告命令/降级通道绕过**（2026-12-19 #948–#950）。→ `.pi/AGENT-OPS.md` §1
- 子代理派发口径 = 全局 `AGENTS.md` 硬性规则 8/24 + 技能 `subagent-dispatch`（别名/provider 现查 `~/.pi/agent/models.json`）；本项目编排形状见 `.pi/ORCHESTRATION.md` §4。
- **本仓对规则 24「只有三个标签」的例外（2026-12-12 用户窗内裁定：改写文档、不退役）**：`.pi/agents/*.md` 的角色卡是**活跃派工面**（活跃/停放计数现查 `ls .pi/agents/*.md` / `ls .pi/agents/_parked/*.md`；台账引用计数随轮次涨落，不在常驻层写死），语义 = `researcher`/`reviewer`/`worker` + 本仓角色正文；工具面仍一律 `tools: inherit`、模型不写 `model:`（继承全局位次，见 `rules/cross-project.md`「模型网关与限流」）。退役须同时改完这些台账，不能只删卡。
- **其余判据不在本文件**（b 槽签名、双层压缩、kexec 取证、`build/*` 删除前 bundle、geekidos-linux 浅克隆、顶层布局、EDL 工具链、Q28 协变量、`.pi/trash`）：见 `.pi/memory/`（`MEMORY.md` / `failures-kernel*.md` / `failures-device.md` / `notes-display.md` / `notes-q28-vk127-20261017-18.md`）与 `PITFALLS/`；检索 `mem <关键词>`。

## 细节（指针）

- 版本账/EDL/layout/git 修复：`.pi/memory/MEMORY.md`；相机/C5/Waydroid（HAL、IPA、AE、vendor.img）：`.pi/memory/notes-camera-waydroid.md`；换机/迁移/重建：`.pi/memory/notes-migration.md`。
- 设备侧细坑（条数 `grep -c '^---$'` 现查；Alpine/busybox、容器状态机、codec/audio/camera、SSH 部署）：`.pi/memory/failures-device.md`；刷机/AVB/kexec/EDK2-Mu/UEFI/内核打包：`.pi/memory/failures-kernel-*.md`（索引件 `failures-kernel.md`）。
- 协作口径（物理 POR、目视纠正、按字母顺序执行、观测节奏）：`.pi/memory/USER.md`；各件条目数现查 `grep -c '^---$' <文件>`。
