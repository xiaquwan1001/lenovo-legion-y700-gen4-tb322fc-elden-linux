# Limbus / AppSealing 反作弊检测面 · 社区情报台账（r96 lane LB）

- 日期：2026-12-13（本轮，CST）
- lane：**LB**，预算 ~1 h；判据来源 = `.pi/plans/2026-12-13-r96/PLAN.md` §1/§2 LB
- 真源台账：`out/limbus-intel-r96/intel.tsv`（**23 行**，列 = source / url 或 feed_id / 原文摘录 / 声称的检测面 / 可信度）
- 原始落盘：`out/limbus-intel-r96/raw/`（`search-*.json` 酷安原始响应 22 份、`feed-<id>.json` 15 份、`replies-<id>-p{1,2}.json` 30 份、`details.json` 汇总、`tools-list.json`）
- **零设备写声明**：本轮**未上机、未 launch、未重启、未改任何镜像/模块**，唯一设备相关动作 = 读本机既有 `out/limbus-howto-20261205/base.apk`（已在本机磁盘上）。零外发（未发帖/未回帖/未开 issue）。
- **情报 ≠ 判据**：本文件所有行都是「线索」，命中不下结论；每条新线索给的是**下一步单变量实验设计**，不是「已证明」。

---

## 1. 通道实测（含对派单「坑」的修正）

| 项 | 实测 | 证据 |
|---|---|---|
| bridge | 用户 22:30 已开客户端（pid 3903395），`127.0.0.1:47654` LISTEN，`agent-bridge.json` 在位（326 B） | `ss -ltnp`、`ls ~/.local/share/com.coolapk.desktop/` |
| token | 64 B，取法同派单 | 直接调用成功 |
| `tools/list` | **46** 个工具（与派单一致） | `raw/tools-list.json` |
| 参数名 | **`q`** 确认（`keyword` 返 400） | 派单已记，本轮复现 |
| **`type:"feed"`** | **派单说「实测返空」，本 lane 实测可用**（`边狱巴士` p1 返 20 条 feed） | `raw/search-bianyu-p1.json`（那次是省略 type 的）；`raw/probe-feed.json`、`raw/search-*` 中的 `type:"feed"` 调用 |
| 差异根因（推断，非源文陈述） | `type=all` 时 `data.data` = **group 列表**（每项 `{description, entities[]}`）；`type=feed` 时 `data.data` = **feed 实体列表**（每项直接是 feed）。第一版解析器按 group 读 ⇒ 20 条 feed 全被当成「20 个 entities 为空的 group」，看起来像「返空」。**不是 bridge 的问题** | `raw/probe-feed.json` 第一项键集 97 个（含 `message`/`dateline`/`username`），`description`/`entities` 均无 |
| 检索命中面 | 中文名是 **边狱巴士**；`林布斯` / `limbus` / `AppSealing` / `边狱公司` 在酷安 feed 面几乎为 0（`林布斯` 只命中用户名） | `raw/search-*.json` |
| 评论抓取 | `coolapk_feed_replies` 每页 ~10–40 条，`page 2` 常空；**回复数远小于 `replynum`**（43 条只抓到 12、307 条只抓到 40）⇒ 「没抓到」≠「没有」 | `raw/replies-*.json` |
| XDA/Reddit | `web_search` 可用（brave/exa）；**firecrawl 配额耗尽（HTTP 402）**，`auto` 会自动换 provider | 搜索返回头部的 provider 行 |

---

## 2. 情报概况（23 行，详见 TSV）

- 酷安 15 行（rimbus/limbus 直接经验 4 条 + 通用环境检测口径 8 条 + 近邻对象反例 3 条）
- XDA 3 行、Reddit 3 行、GitHub 1 行（AppSealing 一手 RE）、本机直接证据 1 行（我们自己的 `base.apk` manifest）
- **最有价值的一条**不是酷安而是 GitHub `ARandomPerson7/Appsealing-Reversal`（AppSealing 2.32/2.33 一手逆向，含「检测项 → syscall」清单与「报告明文落盘」事实，与我们 T57 的 `.hkr` 观察直接对上）。
- **对 limbus 最直接的三条**：Reddit r/Project_Moon（"Wanted me to remove two apps. Mt manager and lucky patcher. I hide them and it works fine."）、Reddit r/Magisk（"limbus company was detecting the magisk app on an unrooted phone"）、XDA 4426615 p2（Magisk29+TrickyStore+PIF+ZygiskAssistant 即 **STRONG integrity 全绿**仍被检测，HMA 单独也不够）。

---

## 3. 与 T57 已取证面的「已排除」逐条对账

> 真源 = `TASKS/next/T57.md`（第四十轮收口 §、第四十九/五十轮静态面 §、第六十九轮裁决 §）。左列是社区**声称**的检测面，右列是我们**已有结论**。

| # | 社区声称的检测面 | 来源行 | T57 已有结论 | 对账判 |
|---|---|---|---|---|
| 1 | `mounts` 文本匹配（含 droidloom/宿主路径明文可见） | GitHub RE（`/proc/self/mountstats`）、我们 A 类 bind 观察 | **已排除**：R1 切片 `grep -c droidloom` 92→31、总行 327→316，`Kill Process`=3 / `Root_Detection=1` / `20059` 逐项不变（`archive/20261219-reports-old/t57-r1-mounts-20261130.md`） | **已排除**（社区面已被实验否证，不再投） |
| 2 | 属性面（`ro.product.name` / `ro.build.fingerprint` / `flavor` / `device` / `incremental` / `ro.bootimage.build.fingerprint` 六键） | 酷安 75197699「Property Modified」、74918700「改机型」 | **六键全阴性**（r19/r20/r22/r30），且 uprobe 7 入口 93 279 事件证 `foreach=0` ⇒ 「全表枚举找可疑属性」在 API 层否证 | **已排除**（这一层结案；社区「改机型」诉求对应的是真机会有的持久标记，我们栈里不存在） |
| 3 | `/proc/self/maps` 内容（品牌串 / 库路径） | 酷安泛论、GitHub RE（maps 只按库名找基址、不读内容） | **已阴性/不可判定**：R1 收窄为大概率阴性；r49 静态证 `sscanf+strstr("libcovault-appsec.so"/"base.apk"/"libil2cpp.so")` 找基址，**不读内容、不哈希**；r23 修正 `-i` 漏检（`PITFALLS #840`） | **已排除**（静态面独立佐证） |
| 4 | 子进程 / `popen` 面 | 无社区提及 | **已削弱**：sched fork+exec tracepoint 全程 **0 次 `sched_process_exec`**；仅一个 fork-only 子进程 414740 | **已排除**（社区无新证据） |
| 5 | **SELinux enforcing**（`getenforce`） | 酷安 **两例独立** 声称「seliunx 为默认模式就可以玩了」/「看看你的 seliunx 是不是默认模式」 | **结构不可达**：宿主内核**没编 `CONFIG_SECURITY_SELINUX`**、`/sys/fs/selinux` 不存在、`selinux_compat.c:63-65` 恒返回 0；R0 kprobe 两轮 `/sys/fs/selinux*`+`/proc/self/attr*` **0 命中** | **结构不可达**（社区这条对我们无效，**不要再投**；见 §5 备注） |
| 6 | `.hkr` 报告里的判据 | GitHub RE：「报告**明文**，含 what was detected」 | **23 键无判据**：字段全集 23 键、无 mount/device/bind 键、无 `Suspicious_*/Frida/Xposed/Integrity`，被判/未判差集只有 4 个**结论位** | **未测**（"报告里有没有别的文件" 这一半从没查过 —— 见 §5 L1） |
| 7 | `/data/adb` 存在性 | 酷安 74163109「腾讯系风控文件隔离」把 `/data/adb` 列为检测路径 | **不成立**：单变量删 `/data/adb` 后仍 `20059` | **已排除** |
| 8 | USB 调试 / 开发者选项 | 酷安 74024855（Shizuku 与 limbus 互斥） | **已证伪**（T57 原行「已证伪 USB 调试」） | **已排除**（社区这条与我们相反，登记为矛盾，见 §6） |
| 9 | Play Integrity / SafetyNet / 设备认证 | 酷安 75439960、XDA 4637429、74918700（TEESimulator/keybox） | **不是 limbus 的判定面**：r69 证 PI 客户端是 Firebase Auth 自带依赖（94 类/225 引用），`libcovault-appsec.so` 明文 `safetynet|attest|integrity|widevine` 命中 **0** | **已排除**（但社区给了一条**独立反证**：XDA poter140 在 STRONG 全绿下仍被 limbus 检测 ⇒ 与我们「PI 不是判据」一致） |

---

## 4. 四档分类

### 4.1 已排除（不再投实验，6 面）
`mounts` 文本、属性面六键（含 `ro.bootimage.build.fingerprint`）、`maps` 内容、子进程 exec、`/data/adb`、USB 调试/开发者选项。
→ 本轮社区情报**没有**给出任何推翻这 6 条的新证据；GitHub 一手 RE 反而从静态侧独立佐证了 `maps`（只找基址不读内容）与 `mountstats`（我们 kprobe 也看到 4 次读）。

### 4.2 结构不可达（3 面）
| 面 | 为什么不可达 | 社区来源 | 结论 |
|---|---|---|---|
| SELinux enforcing | 宿主内核无 `CONFIG_SECURITY_SELINUX`；`is_selinux_enabled/getenforce` 恒 0 | 酷安 57668828、62302790 两例 | 社区这条在**真机**上可能成立（Magisk 能真改 enforcing），在**我们栈里没有开关**；「外观版」R0 已证明 app 根本不读 `/sys/fs/selinux`，投入 = 0 收益 |
| TEE / keybox / hardware attestation | cell 内无 TEE、无 GMS（0/139 包）、`media.drm` 仅 clearkey | 酷安 74918700、75439960 | 无法伪造到「可用」级别；且不是 AppSealing 判定面（r69） |
| 内核侧信道（perf 调度抖动 / syscall 时序指纹） | 需要在内核里真做提权才有该特征；我们的 cell **没有提权动作**（无 su、无 LKM 注入） | 酷安 75029125、75197699 | 对 AppSealing **无证据**（一手 RE 明说 AppSealing 的 root 检查「very basic」，只有 mountstats/environ/hosts/TracerPid/task status） |

### 4.3 未测（本轮新识别，可做，按成本排序见 §5）
| 面 | 依据 | 为什么此前没被覆盖 |
|---|---|---|
| **U1 `.sealing_reports` 目录全枚举**（不只 `*.hkr`） | GitHub RE：`/data/user/0/<pkg>/.sealing_reports/<pkg>` 是**明文**报告，「contains a more detailed report of what was detected」 | T57 只按 `*.hkr` 取，`PITFALLS` 里也只记 23 键；同目录还有 164 B 的 `.so.hkr`，说明**目录里有多种件** |
| **U2 cell 内已装包清单 vs AppSealing 已知黑名单** | Reddit 1hdpge2（MT管理器/Lucky Patcher 具名）、1i7vnm8（装了 Magisk 管理器即判 root）、酷安 65388660/73406610（「检测到入侵」/「入侵软件」→ 隐藏应用列表） | T57 只测过「删 `/data/adb`」「su 清单 ENOENT」，**从没列过 cell 里到底装了哪些包** |
| **U3 `/proc/self/environ` 内容** | GitHub RE 的 strace 明写 `fopen -> /proc/self/environ // maybe check environment variables for su` | 与我们 r49 静态结论**冲突**（`.so` 明文 `environ` 命中 0，载荷密文）；r24 syscall 全族采集里也没把 environ 单列。**两边都没定论** |
| **U4 `/proc/modules` + `/proc/kallsyms` + `/sys/module` 可见性** | 酷安 75036431 实测口吻：`/proc/modules` 全局可读，可 grep 出 kernelsu，kallsyms 3000+ 符号 ⇒ 「用户态隐藏摸不到的内核面」 | T57 试过 `uname -r`/`CONFIG_LOCALVERSION`（A/B 两臂都 kill）与 mounts 文本，**没查过 cell 里 `/proc/modules` 的内容**（cell 共享宿主内核，模块名/参数可能带品牌串） |
| **U5 `/proc/self/mountstats` 内容**（区分于 mounts 文本） | GitHub RE 第一条 strace 命中就是 mountstats；我们 kprobe 也看到判定线程读 mountstats ×4 | R1 只改了 `mounts` 文本（R1 判据 = `grep -c droidloom /proc/self/mounts`），**mountstats 的内容（每挂载点统计行，含 device 名/挂载选项）没被单变量改过** |
| **U6 `TracerPid`** | GitHub RE：`/proc/pid/status` 的 TracerPid | 我们 r24 观察到 app **ptrace 自己的 fork-only 子进程**；反向（app 自己被 trace）没测。低成本只读核对，但**几乎必为 0**（我们没 attach app），列为末位 |

### 4.4 新线索（社区说法，尚无我们侧证据，且**指向与我们不同的因果**）
| 线索 | 原文要点 | 为什么算「新」 | 初步判（**线索，非判据**） |
|---|---|---|---|
| N1 「两边都隐藏才行」 | 酷安 73406610：先「检测到越狱环境」→ 调完后「检测到入侵软件」→ 再回退隐藏应用列表到 3.6.1 | 说明 limbus 的 AppSealing **至少两段独立判定**，且第二段是**应用清单**类 | 与我们只见到 `Root_Detection=1`/`20059` 单一结论位**不矛盾但也不吻合**：我们已读过的全部 `.hkr` 里从没出现过「入侵/hacking tool」结论位（T57 只记了 23 键全集与 4 个结论位） ⇒ 我们是死在**第一段**（root），没走到第二段 |
| N2 「KSU/APatch 才过，Magisk 不过」 | 酷安 61589099（换 ku 和 apatch 才过）、62302790（换 ksu）、57668828（ksu+隐藏应用列表） | 说明**判定能区分提权框架实现**（文件/包名/内核痕迹），不是纯「有没有 root」 | 我们的 cell **完全没有提权框架**，却仍被判 root ⇒ 我们的触发项是**另一种「非 root 的 root 证据」**（容器/宿主痕迹），社区这套经验**不能直接搬** |
| N3 「strong integrity 全绿仍被检测」 | XDA 4426615 p2 poter140 | 直接否定「把 PI 修绿就行」 | 与 r69 一致（PI 不是 limbus 判据）；**新信息**是它把「连 HMA 都不够」也说了 |
| N4 「检测 magisk 管理器包名即可判 root（无需真 root）」 | Reddit 1i7vnm8 | 给出「包名级判定足以触发」的机制证据 | 支持 U2：**包名清单**是廉价且真实的判定通道；我们 cell 若装了任何名称可疑的包（AOSP 测试件、cuttlefish 专属包）就是嫌疑人 |
| N5 AppSealing 的 root 检查「very basic」 | GitHub RE 结论段 | 反直觉：既然很弱，我们却被稳稳判死 ⇒ 我们踩的是**最显眼的那一条** | 支持把 U1/U2/U4 排在「深度通道」之前：**先找明牌** |

---

## 5. 每条新线索的单变量实验（按成本排序）

统一模板（每个实验都必须走完四步，缺一步不算判决）：
**前置门** → **单变量改动** → **`.hkr` 三判据** → **回滚**。
- 前置门（每次实验前都要过）：`droidloomctl status` = `Android is ready`；`resolve-activity com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity` 可解析；本次 launch **真有 pid** + 新报告 mtime > launch（`droidloomctl launch` 会空发，见 r36 方法学）；基线 = `Root_Detection=1` / `20059` / `Kill Process` 计数 **3** / 存活 ~3.9 s。
- `.hkr` 三判据：`Root_Detection` 翻 **0** ∧ `Kill Process`=0 ∧ 存活 >60 s（`.hkr` 完整件要 ~60 s 才落盘）。
- 回滚：逐字节 sha 回基线 + `Android is ready` + `resolve-activity` 可解析 + 阴性对照复跑**仍 kill**（证判据没被吞）。
- **本轮全部未执行**（零设备写）。下表只给设计与成本。

| 序 | 实验 | 成本 | 前置门 | 单变量（只改一个键/一件事） | 判据 | 回滚 | 若阴性的后果 |
|---|---|---|---|---|---|---|---|
| **L1** | **U1 `.sealing_reports` 目录全枚举（只读）** | **~5 min，零改动、零写盘** | cell 已 ready（无需 launch 一次新实验；用最近一份报告目录即可） | 无（纯只读 `ls -laR` + `cat` 非 `*.hkr` 件） | 不判 kill；判「报告里有没有点名检测项」 | 无需 | 若全是 `.hkr` 23 键 ⇒ 与 r49 一致，U1 关闭；否则**直接拿到检测项名** |
| **L2** | **U2 cell 已装包清单对账（只读）** | **~10 min，零改动** | 同上 | 无（`pm list packages -f` 全量落盘，与 AppSealing 已知黑名单 + 「名字含 root/su/magisk/xposed/frida/hack」粗筛对照） | 不判 kill；判「有没有明牌」 | 无需 | **有命中** ⇒ 下一轮做「只卸载/改名这一个包」的严格单变量（device write，需父代理批准）；**无命中** ⇒ 包名面在我们 build 收窄（与 manifest 无 `<package>` 清单的本轮直接证据一致） |
| **L3** | **U4 `/proc/modules` 内容（只读）** | **~5 min，零改动** | cell 已 ready | 无（读 cell 内 `/proc/modules`、`/proc/kallsyms` 的 `grep -i droidloom\|binder\|kvm`、`ls /sys/module`） | 不判 kill；判「内核痕迹面有没有品牌串」 | 无需 | 有 ⇒ 下一轮做「模块名/参数脱敏」（需重编，成本高，先算判决价值）；无 ⇒ U4 关闭 |
| **L4** | **U3 `/proc/self/environ`（只读取样 → 单变量）** | 只读 ~10 min；单变量 ~40 min（1 次 launch + 回滚） | 抓 app pid（r36 抢跑脚本可复用） | 取样后若发现 droidloom 特有变量（如 `LD_PRELOAD`/`DROIDLOOM_*`）⇒ 只清那**一个**变量 | 三判据全套 | supervisor 逐字节还原（`0f175d5c…`）+ 阴性对照 | 取样就有结论（有/无品牌串）；单变量阴性 ⇒ environ 面排除 |
| **L5** | **U5 `mountstats` 内容（单变量）** | ~40 min（同 R1 量级：改 cell mount 参数 → 重启 cell） | 同标准前置门 | 只改**一处** mount 的 source/device 字段（让 mountstats 行不再带品牌串），`mounts` 文本保持不变（与 R1 区分） | 三判据全套 | cell root 还原 + sha 回基线 | 阴性 ⇒ mounts 家族（文本+统计）**整体**结案；阳性 ⇒ 与 R1 冲突，须复核 R1 切片是否漏了 stats |
| **L6** | **U6 `TracerPid`（只读核对）** | ~5 min | 抓 pid | 无 | 不判 | 无需 | 必为 0（我们没 attach app），**优先级最低**，建议直接并入 L4 的同一次抢跑取样 |
| — | **N2/N3 派生的「重编镜像」路线**（改 `libbinder` 串、改 identity 生成） | **> 半天 + 超 2026-11-28 裁决** | — | — | — | — | **不建议**：本轮社区情报**没有**给出「重编能过」的任何证据（GitHub RE 反而说 AppSealing 的 root 检查很弱 ⇒ 明牌更可能在 U1/U2/U4） |

**建议执行顺序 = L1 → L2 → L3（三条都是零改动只读，合计 ~20 min，可同一次 device-lock 窗做完）→ 再据读数决定 L4/L5。**
L1/L2/L3 **不需要 launch**，因此不动 `T57` 的「推翻条件」里任何设备窗判据；**恢复实验（L4/L5）必须由父会话单独裁定**（PLAN §2 LB 备注）。

---

## 6. 矛盾与缺口（不静默消解）

1. **SELinux**：酷安两例独立声称「SELinux 默认模式就能玩」（2025-01/2025-03）vs 我们「结构不可达 + R0 kprobe 0 命中」。两边并不真正冲突：真机上 Magisk 能改 enforcing，我们栈里没有开关；且 R0 证明 app **不读** `/sys/fs/selinux`。**登记为「对我们无效」而不是「社区错了」**。
2. **USB 调试**：酷安 74024855 说 Shizuku（ADB）与 limbus 互斥 ⇒ 暗示查 ADB/开发者选项；T57 原行写「已证伪 USB 调试」。可能两者都对：真机上 Shizuku 留下的是**ADB 已启用 + 授权记录**，与我们测的「USB 调试开关」不是同一件事。**未验证**，不升级为线索。
3. **`environ`**：GitHub RE（strace 命中 `fopen /proc/self/environ`）vs 我们 r49 静态（`.so` 明文 `environ` 命中 0）。可能是「明文字符串在密文载荷里」或「RE 那次抓的是另一个 AppSealing 版本/另一个 app 的委托库」。**两边都留**。
4. **`.hkr` 报告内容**：GitHub RE 说报告**明文含「检测到了什么」**；我们 r49 说 23 键只有 4 个结论位、无检测项名。最可能的解释（**推断**）= 他读的是 `/data/user/0/<pkg>/.sealing_reports/<pkg>` 主报告，我们读的是 `*.hkr`（另一种件）。**这正是 L1 要解决的第一件事。**
5. **版本漂移**：一手 RE 覆盖 AppSealing **2.32.0.0 / 2.33.0.0**，Limbus 在役是 **2.35.1.0**（T57 原行）。2.33 起「改用 `kill`+`__NR_exit` 系统调用强杀」（RE 的 Update 段），与我们的 `signal(14)+alarm` 观察**不完全一致** ⇒ 我们的 build 可能仍是旧退出路径或走了 SIGALRM 分支。**不据此改任何结论**。
6. **酷安回复抓不全**：43 条只拿到 12、307 条只拿到 40（`page:2` 多空）。所以「社区没提到 X」这类否定判断**不成立**——本次台账只有「提到过什么」，没有「没提到什么」。
7. **未覆盖源**：B 站/贴吧/QQ 群/NGA 未查（超 lane 预算）；XDA 只查了 3 个线程；`limbus 模拟器` 在酷安 **0 命中**（与我们「已证伪模拟器检测（`Emulator_Detection` 42 次全空）」一致，但样本太小不足以当证据）。

---

## 7. 最小复现命令

```bash
cd /home/xuqianhui/y700-elden
TOK=$(python3 -c "import json;print(json.load(open('$HOME/.local/share/com.coolapk.desktop/agent-bridge.json'))['token'])")

# 1) 一次搜索（type 必须显式 feed，page 从 1 起）
timeout -k 5 60 curl -s -m 55 -H "Authorization: Bearer $TOK" -H 'content-type: application/json' \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"coolapk_search","arguments":{"q":"边狱巴士","type":"feed","page":1}}}' \
  http://127.0.0.1:47654/mcp | python3 -c "import sys,json;d=json.load(sys.stdin);i=json.loads(d['result']['content'][0]['text']);print([(e['id'],e['username']) for e in i['data']['data'] if e.get('entityType')=='feed'])"

# 2) 全量复跑（22 次搜索 + 15 feed 详情 + 30 页评论）
timeout -k 5 900 python3 out/limbus-intel-r96/run_mcp.py     # → raw/search-*.json + raw/hits.json
timeout -k 5 900 python3 out/limbus-intel-r96/fetch_details.py # → raw/feed-*.json / replies-*.json / details.json
timeout -k 5 60  python3 out/limbus-intel-r96/gen_tsv.py      # → intel.tsv（23 行）

# 3) 本机直接证据：manifest 字符串池里没有第三方 <package> 名
timeout -k 5 60 unzip -o -q out/limbus-howto-20261205/base.apk AndroidManifest.xml -d out/limbus-intel-r96/apk
strings -el out/limbus-intel-r96/apk/AndroidManifest.xml | grep -E '^[a-z0-9_]+\.[a-z0-9_]+(\.[a-z0-9_]+)+$'
```

---

## 8. 结论（给父会话）

1. **社区不存在「limbus 专用 AppSealing 绕过」**：所有能过 limbus 的经验都是**通用环境隐藏**（隐藏应用列表/HMA + 换提权框架 + PIF），且**最新反馈是越来越难过**（61589099「现在 ksu 也过不了了」）。
2. **社区证据一致指向「包名/应用清单面」与「明牌痕迹」**，而不是我们花了大半年做的深度通道（属性/maps/mounts/scripts）。GitHub 一手 RE 的定性是「AppSealing 的 root 检查 very basic」，与「我们被稳稳判死」形成反差 ⇒ **假设应改为：我们踩的是最显眼的那一条**。
3. **本轮真正的新增可执行项只有 5 个未测面（U1–U5），其中 U1/U2/U4 是零改动只读、合计 ~20 min**，且能直接回答「`.sealing_reports` 里到底有没有点名检测项」「cell 里有没有明牌包」「cell 能看到哪些内核模块」。
4. **不建议**据此恢复 limbus 实验窗（L4/L5 需 device write + cell 重启），**也不建议**重回「重编镜像」路线。是否恢复由父会话按 PLAN §2 LB 备注裁定。
5. 情报面 0 条能推翻 T57 现有「已排除」6 面；3 条属结构不可达；本轮**没有**任何行构成「已证明可过」。
