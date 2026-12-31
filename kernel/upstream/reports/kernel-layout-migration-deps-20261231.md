# kernel 目录迁移 M1：可迁移的报告与必须原位保留的输入（2026-12-31 UTC）

**6,637 件中，首批只建议移动 4 篇报告，原位改 1 篇反链、按首次入库移除 3 个占位；其余 6,629 件冻结。** 先试 A0 一篇，复核后 A1、B1、C1 可并行。4 批共写 12 个互异路径，23 处链接只改相对地址。**本提交只新增盘点和证据，未移动任何文件，不授权后续写入。**

按[路线与迁移规则](../../README.md#L5-L34)和[三线判据](elden-kernel-roadmap-20261231.md)，基线为 `c24fd58d7a9e98134ecfaf270754e318dce01f99`。扫描的是该提交的独立工作树，不是主工作区的 index、未跟踪件或外部缓存。另读 [vk218 的独立提交](https://github.com/xiaquwan1001/lenovo-legion-y700-gen4-tb322fc-elden-linux/commit/28db689f0df7ba44d7253ae45d0af9a916b19638)（本地 Git 对象），不混进基线集合。所有行号都相对于所属快照。

## 1. 批次图和写入边界

`M1 复核 → A0 → 单主题复核 → {A1 ∥ B1 ∥ C1} → 汇总复核 → 另案评审消费者`。没有中间搬运、复制或兼容软链。未通过单主题复核不能展开。共享的 README、索引和路线报告不交给三路并写。

|批次|唯一目的地（保留文件名）|同一提交的范围及停线条件|
|---|---|---|
|A0 试点|[平台](../../daily-next/platform/) 下 `reports/`；[B34 受控注入记录](https://github.com/xiaquwan1001/lenovo-legion-y700-gen4-tb322fc-elden-linux/blob/c24fd58d7a9e98134ecfaf270754e318dce01f99/kernel/sensors/reports/iio-b34-failed-state-20261221.md)|移 1，去该叶占位。基线无静态入链、无本地 Markdown 出链，字节不变；第 4、28 行是仓根路径，[旧计划](../../sensors/reports/iio-b34-evidence-plan-20261221.md)与[采样器](../../sensors/scripts/iio-b34.sh#L21-L24)原位。设备和 out 样本不是本次交付，不运行文中命令。|
|A1|同叶；[B34 重启和压力对照](https://github.com/xiaquwan1001/lenovo-legion-y700-gen4-tb322fc-elden-linux/blob/c24fd58d7a9e98134ecfaf270754e318dce01f99/kernel/sensors/reports/iio-b34-e2-e3-20261221.md)|只移 1，不碰占位；同为零入链、零本地 Markdown 出链，字节不变。第 30 行引用同一原位采样器。两篇只是历史报告，不据此给 D07 签收。|
|B1|[USB 恢复](../../reliability-next/usb-recovery/) 下 `reports/`；[Held-C 的 VBUS 反例](https://github.com/xiaquwan1001/lenovo-legion-y700-gen4-tb322fc-elden-linux/blob/c24fd58d7a9e98134ecfaf270754e318dce01f99/kernel/usb/reports/dwc3-v19-h2-held-c-20261229.md)|移 1，去占位；改 9 处出链（4 附件、2 脚本、2 补丁、1 前序报告），只改 [DD 对照第 37 行](../../usb/reports/dwc3-v19-h2-dd-model-20261230.md#L37)的 1 个反链，不移 DD 对照。[提取器](../../usb/scripts/hs-mux-h2-held.py#L12-L29)按自身层级取 A 补丁和同目录模块，不移实验件。|
|C1|[回移评估](../../mainline-next/backports/) 下 `reports/`；[逆序预读 v2 对照](https://github.com/xiaquwan1001/lenovo-legion-y700-gen4-tb322fc-elden-linux/blob/c24fd58d7a9e98134ecfaf270754e318dce01f99/kernel/general/reports/mmap-ra-v2-20261230.md)|移 1，去占位；无静态入链，改 13 处出链（8 份串口数据、3 个工具/探针、配置和回信草稿各 1）。作为不引入的负例，不是日用补丁。[构建脚本](../../general/scripts/mmap-ra-v2/build.sh#L4-L11)依赖自身深度和外部材料，不运行，不改信件。|

[批次表](artifacts/kernel-layout-migration-deps-20261231/batches.tsv)逐行给前置、离线前后检查和回滚模板；[链接替换表](artifacts/kernel-layout-migration-deps-20261231/links.tsv)以旧文档、行、旧 href 三元组定位，必须逐字匹配，不能整行替换。只改 Markdown 链接的目标地址，保留片段、正文、换行、模式。首件只去本叶 `.gitkeep`。附件与复现脚本均原位；如所有者要求材料随迁、反链不可改、外部调用未排清或原件已漂移，**停该批，原位保留**。不就地改写这份基线清单。回滚由对应批负责人在获准的独立分支上整提交反向撤销，核原件 OID、反链、占位与去除新路径；撤 A0 先撤其下游，禁止全树 reset。

### 读表方法

- [路径表](artifacts/kernel-layout-migration-deps-20261231/paths.tsv)覆盖整个基线 `kernel/`。2,301 行 = 1,799 个文件 + 502 个不相交的冻结子树；尾 `/` 表示子树，按基线 `git ls-tree -r -z` 展开，每个子件同路径、同冻结策略，不能把子树当作可移动包。`git_oid` 是原 blob/tree ID，`files` 是展开件数；`after_oid` 只给 5 篇拟写文档的内存投影，不是签收 SHA-256。回滚源一律为批前提交的 `old`。
- 只有 `move` 换路径；`hold` 的唯一目标为原位，`relink` 原位改链接，`retire` 的 target 是被撤的占位自身而非另一份原件。`frozen=1` 禁止本次布局工作写入；0 仅表示可提审。`reader/writer` 优先填实际消费者、生成方或批次；`none` 表示本次无写者，非断言历史上无人写。泛称 review/callers 是保守冻结的归口，未逐一证实动态调用。
- `leaf` 是问题归属，不是第二份落点。26 个目标叶均有原件锚点；剔除 build/upstream 后，86 篇一级报告按主问题给出 A 40、B 18、C 28 的建议，非试迁的 82 篇仍不动。路线交叉处只取一个主问题，例如 DD 对照在 B 修反链，不再安排 C 写。系列、历史、快照不按文件名推断可迁性。
- [引用索引](artifacts/kernel-layout-migration-deps-20261231/references.tsv)留 469 个去重的来源/行/目标：316 个文件字面量、42 个目录前缀（脚本、发行版构建配方和来源表、发信日程，含注释），另取 108 个文件和 3 个目录 Markdown 引用（验收表、差距/路线、RUN 跨区、旧主题报告入链等）。只记能解析到基线树的边，非全仓断链证明。例如 [ignore-serial 第 23 行](../../usb/reports/dwc3-v19-h2-c1-a1-ignore-serial-20261230.md#L23)的 ram-dmesg.log 在基线缺失，该报告不列入首批。另在两次提交用 `git grep -nIF` 对五篇文档的 basename、Git blob ID 和内容 SHA-256 反查跟踪文本，排除缓存和 device/out；两次均只中 DD 文档间 2 行及指向 Held-C 的 1 行。M1 自身是历史快照，重扫时排除本报告及其 TSV；不得为消除命中改历史证据。
## 2. 五个入口实测与停线条件

### RUN、补丁和签收

[逐 RUN 摘要](artifacts/kernel-layout-migration-deps-20261231/runs.tsv)前四行属于基线：485 个跟踪件；vk215、vk216 两次、vk217 分别 13/14/14/14 份签收，**55/55** 份 result 原文 SHA-256 匹配。B01 有序清单 24/26/26/27，**103/103** 行路径和 SHA 匹配，末行 tree_after 等于对应 identity 的 TREE（未实际重放）。另核 vk215 的 H01–H08 和 H05/initial 共 9 张子表、32 行，全部匹配。3 份 D01 报告不在签收内。负例只在内存中改读数：给已签 H06 正文追加一字节，签收检查拒绝；给 #9 替换件传全零摘要，重放探针拒绝。不能按 vk 号去重 RUN。

1. [daily-acceptance.py](../../build/scripts/daily-acceptance.py#L10-L11) 固定取[验收表](../../build/drafts/vk214-daily-acceptance.md#L19-L44)；[46–48 行](../../build/scripts/daily-acceptance.py#L46-L48)按表所在目录解析链接；[52–69、89–90 行](../../build/scripts/daily-acceptance.py#L52-L90)按 `daily-$RUN/accepted.tsv → <卡>/result.md` 校验前置与字节。check 只查表，ready 才验签收，缺表视为空，故还要核清单和行数。只有父会话签收，变更标准、身份或输入开新 RUN。不要改 [DTS 审计](../../dts/reports/dts-hardware-audit-20261222.md#L63-L77)：[H06 任务](../../build/drafts/vk214-daily-acceptance.md#L137)直链且[已签 H06](../../build/reports/artifacts/daily-elden-20261230T044140Z/H06/result.md#L7)记了文件名与行段。改表补链接也会改变 H00 的 PLAN。
2. H00 的 kernel 路径 109 行中 107 行与基线相符；vk215 的 [CHECK、PLAN](../../build/reports/artifacts/daily-elden-20261230T044140Z/H00/source.tsv#L33-L37) 两项均能在 `cd3d069ed7` 原路径逐字验回，属于既有版本差异，不更新旧表。每批另有 5 个外部/运行产物摘要，未取件。[旧复核文本](../../build/reports/artifacts/daily-elden-20261230T152154Z/recheck.py.txt#L4-L23)还取首批 owners、additional、配置与各卡清单，依赖活动树和 out；只读，不执行归档脚本。4 RUN 的 H00/B01 与两件窗口替换件合并去重共 **56 个冻结路径**，其中 51 件补丁，按路径表 basis 中的 H00/B01/port 查；同一件可有多个读方。
3. [probe-vk216-window.py:11–40](../../build/scripts/probe-vk216-window.py#L11-L40) 从 parents[3] 固定到 `daily-elden-20261230T152154Z`，先验 [H00/source.tsv](../../build/reports/artifacts/daily-elden-20261230T152154Z/H00/source.tsv#L43) 和 [B01/series.tsv](../../build/reports/artifacts/daily-elden-20261230T152154Z/B01/series.tsv) 自身 SHA，再按仓根逐条验 V3 与 26 件。前 24 件实际来自 **044140Z**，后两件为 APSS/SCMI 的 local；V3 仍在 general/drafts，不能因 B 线接管就挪走。[53–75 行](../../build/scripts/probe-vk216-window.py#L53-L75)先试正贴，#15 只在反贴成立时略过；#9/#11 的 USB、电池移植件只在正贴失败时选用。离线另显式校验两个 PORTS，合计 **31/31** 个 SHA（含两表）。真正 probe 写 Git 对象，未运行；后续另审时还须在隔离对象库核[固定窗口和阴性对照](../../build/reports/vk216-window-75-20261231.md#L35-L50)，不能用改 EXPECTED 代替。
4. **并发边界**：观察点 `28db689f0d` 比基线 112 A、2 M，包含 `daily-elden-20261231T050528Z` 的 102 件、两张版本账、manifest、诊断补丁及蓝牙报告和附件。vk218 单列 14/14 签收、H00 29/29 个 kernel 输入、B01 28/28 行；第 28 件 `kernel/wifi-bt/patches/candidate-wcn7861-peri-timeout-diag.patch` 不在基线，整组冻结。未碰主工作区或其 index。汇合前以父会话给定的新基点重扫新增 RUN、未提交写者、外部调用及交集；不要把观察点 cherry-pick 进盘点分支。版本分配由 [vk-alloc.sh](../../../device/scripts/vk-alloc.sh#L23-L56) 管理，身份表只由 [vk-identity.py --update](../../build/scripts/vk-identity.py#L1167) 增量维护，M1 两者均不调用。

### 构建树、设备和发行版

- [env-build.sh:15–17、47–59](../../../device/scripts/env-build.sh#L15-L59) 的优先级是非空 KDIR → [current-tree 第 18 行](../../general/patches/current-tree#L18) → kernel/linux。指针去注释、裁尾、取首个非空行，唯一有效值为 `kernel/cache/build/replay-20261129/pristine-7.3.6`；相对路径按仓根，不按 cwd，也不是最新 RUN。两棵本地树在独立工作树均不存在，有值但不存在只警告，不自动换回 linux。装载脚本还可能设置 ccache，故不 source。读方有 [build-kernel:121](../../build/scripts/build-kernel.sh#L121)、[iterate:26,71](../../../device/scripts/iterate.sh#L26-L71)、[mod-loop:24,80](../../../device/scripts/mod-loop.sh#L24-L80)、[build-boot:13,55,132](../../../device/scripts/build-boot.sh#L13-L132)，后者再查身份、生成 manifest；[trial:382](../../../device/scripts/trial.sh#L382) 固定取 q28 探针。
- **不等价的读方**：[ABI 检查:65,82–83](../../build/scripts/check-abi-config.sh#L62-L83) 直接取指针，参考配置按 mtime 从 2 个 daily、1 个 vk127 兜底件选；[模块检查:23–31](../../build/scripts/check-modular-config.sh#L23-L31) 的缓存 glob 有机会覆盖已给 KDIR；[相机部署:56](../../camera/scripts/deploy-camera-modules.sh#L56) 只抽取以 build/ 开头的值，当前指针不匹配；[片段入口:25](../../build/scripts/apply-kernel-fragment.sh#L25) 引用的同目录 env-build.sh 在基线缺失。另有 4 条跟踪软链，kbuild-sanity 和 M8 两条跨目录补丁链可解析，camera/dl-cam 的 __cxxabi_config.h 目标缺失。均为既有差异，冻结，不能借迁移绕过检查。
- [check-init.sh:103–113](../../../distro/scripts/check-init.sh#L103-L113) 从 [init](../../../distro/initramfs/init#L275-L678) 连注释提取 sbin 下 10 个 .sh 名，先 device/scripts 再 `kernel/*/scripts/$base`，短路不递归。16 个 kernel 脚本根，直下 172 文件；命中 device 的 openrc-enable（注释），kernel 的 ath12k-retry、audio-alsa-init、bt-up、camera-modules-load、charge-watch、payload-modules-load 共 6。net-up、time-sync、start-desktop 在 hostnet/phosh 和打包树有同名件，默认 3 WARN，不证明已安装。移到 `kernel/<线>/<叶>/scripts` 会漏检；不能只看返回码。[深检](../../../distro/scripts/check-init.sh#L133-L143)可触发重建，盘点未运行。
- [打包根](../../../distro/packaging/elden-userland/build/common.sh#L28-L29)是 distro，[来源表:10–11](../../../distro/packaging/elden-userland/sources.tsv#L10-L11)、[马达配方:14–19](../../../distro/packaging/elden-userland/build/elden-hapticd.sh#L14-L19)、[传感器配方:15–20](../../../distro/packaging/elden-userland/build/eldroid-sensord.sh#L15-L20) 直接用 ../kernel 下两份 C 和两份脚本。另有[看似普通的 USB 报告附件](../../usb/scripts/hs-mux-h2-a1-check.py#L18-L24)被读作镜像摘要；整个 reports/ 不能按文档打包移动。
### 草稿发现和发信账

[发现集合](artifacts/kernel-layout-migration-deps-20261231/discovery.tsv)逐项列 root、series、scripts、hook、rate。default 才是现有默认集合；deep、outside 是漏扫对照，并不表示应该全部并入。

- [upstream-blob-drift.sh:63–76](../scripts/upstream-blob-drift.sh#L63-L76) 取 `*/drafts` 5 根及 `kernel/*/drafts` 10 根，非注释里的 18。后者为 audio、build、camera、display、dts、general、interconnect、power、virtualization、wifi-bt。[435–457](../scripts/upstream-blob-drift.sh#L435-L457) 只选各根下深 1/2 且直接含 `*.patch` 或 `BASELINE.tsv` 的目录；实际收 **96**（kernel 89+5，外部 0+2），basename 仅 78 种。用原函数只做 collect_series，仓根相对路径按 LC_ALL=C 排序逐行 LF 后 SHA-256 为 `1aaa41710bc308b01a0431702e232a31d699506a04ce2094c4b615230269b5e7`。显式 --series 优先，SERIES_ROOTS 是替换非追加；[解析](../scripts/upstream-blob-drift.sh#L306-L349)优先 BASELINE，其次 patch index，[写基线](../scripts/upstream-blob-drift.sh#L535-L564)是另一动作，不做。
- 多一层的 `kernel/*/*/drafts` 已有 **19 根、77 个同条件目录**（64+13）不在默认集合，包括 [DWC3 v19](../../dwc3/usb/drafts/dwc3-v19-20261229/)。同构的 -next 新叶也不可见。37 份 kernel BASELINE 分布为默认 20、深层 16、drafts 外 1。不能把 display 与 dts 里同名的 dispcc-reset-v2-20261113 合并，也不能用递归 glob 捞入历史副本。显式[预检:310、626](../scripts/send/preflight.sh#L310-L626)能检查指定目录，不代表默认全扫可见。
- [send/rate.py:70–72、112](../scripts/send/rate.py#L70-L112) 取 parents[4] 下 versions 的发信和例外账；[295–310](../scripts/send/rate.py#L295-L310) 共 8 模式：顶层和 kernel 一层主题的 drafts 各扫系列深 1/2、各扫 archive/topics/patches-upstream 一层，另扫 `device/out/mail-*` 直下或 logs/。resolve 去重后命中 **33**（kernel drafts 17、archive 16，其余模式合计 0）；[事件解析](../scripts/send/rate.py#L261-L292) 29 可解析、4 跳过。另有 23 件 `sent-*.txt` 在外（深层系列 18、上游报告 4、设备读回 1），13 件形如 `*-sent-*.txt` 的 gate 日志（device 8、kernel 5），另 2 件 40-sent.txt；文件名不等于发信事件。
- [回填:312–333](../scripts/send/rate.py#L312-L333) 读取的账为 **99 行**，按原 source 字符串或事件 ID 去重；存量 ID 用首个 Message-ID，新事件可含全部 ID，目录名还参与系列推断。独立工作树的 33 个绝对路径与账面原串精确相交 **0**，只读 `backfill(write=False)` 得 21 条拟增、4 跳过，**不是漏记 21 次，不得写回**。工作区位置、未跟踪 mail 目录和源路径改名都可能改变结果。
- [发送闸目录:60–62](../scripts/send/gate.sh#L60-L62)和[记录入口:471–499](../scripts/send/gate.sh#L471-L499) 另向 device/reports/artifacts/send-gate/logs 写带系列前缀的日志并[显式记账](../scripts/send/rate.py#L726-L745)；[指纹:126–195](../scripts/send/approval.sh#L126-L195) 取选件摘要和 SEND.conf，不保证路径等价。[日程:4–8](../versions/send-schedule.tsv#L4-L8) 固定 3 个系列目录及 1 个依赖回信路径，[执行器](../scripts/mail-schedule-run.sh#L118-L147) 逐行消费，也有[回信追加账](../scripts/mail-schedule-run.sh#L101-L104)。冻结整套 drafts、BASELINE、SEND.*、日志、回执、日程与 versions；不跑外联、预检、排程、回填写入。定时器/未决投递或上游回读未清时禁止切换，不能在另一 worktree 以旧凭据或新路径重试。

## 3. 可复核的离线检查

从含本次报告和证据的干净独立工作树仓根、同一个 Bash 会话顺序执行。需本地具备基线、观察点和 vk215 历史对象；缺对象停下，不拉取。以下只核文本和 Git 对象，不执行历史证据中的脚本。建议每批先固定父提交并按 [batches.tsv](artifacts/kernel-layout-migration-deps-20261231/batches.tsv) 第 5 列预检（须先人工核批准前置），本批为单独提交时按第 6 列后检。下列第一段只打印两列供审阅，**不自动执行 TSV**。期望 A0/A1/B1/C1 分别只变 3/2/4/3 个路径；后检还要求预期 blob、普通文件模式、旧路径消失，额外变动即停。第 7 列回滚模板仅供后续获准迁移使用，WAVE 必须是明确的本批提交。

### 3.1 分区、链接和每批写入投影

预期 2,301 行、6,637 件、12 个写路径、5 篇文档；运行投影不写对象。分批变更以后仍用固定基线复算快照，另核新基点差异，不能把基线投影当成新工作树实测。

```bash
set -eu
export GIT_NO_LAZY_FETCH=1
unset PYTHONOPTIMIZE
D=kernel/upstream/reports/artifacts/kernel-layout-migration-deps-20261231
python3 -B - "$D" <<'PY'
import csv, posixpath as pp, subprocess as sp, sys
from pathlib import Path
from collections import Counter
D=Path(sys.argv[1]); base='c24fd58d7a9e98134ecfaf270754e318dce01f99'
def table(name): return list(csv.DictReader((D/(name+'.tsv')).read_text().splitlines(),delimiter='\t',quoting=csv.QUOTE_NONE))
def git(*args): return sp.check_output(['git', *args])
items={}
for entry in git('ls-tree','-rtz',base,'--','kernel').decode().strip('\0').split('\0'):
    meta,p=entry.split('\t'); _,k,oid=meta.split(); items[p+('/' if k=='tree' else '')]=oid
orig={p:o for p,o in items.items() if not p.endswith('/')}
paths=table('paths'); owner={}; blobs={}; covered=Counter(); dest={}
for r in paths:
    p,t,b=r['old'],r['target'],r['batch']
    assert items[p]==r['git_oid'] and (r['frozen']=='1')==(b=='-')==(r['op']=='hold')
    s=[q for q in orig if q.startswith(p)] if p.endswith('/') else [p]
    assert len(s)==int(r['files']); covered.update(s)
    if r['leaf']!='-': assert 'kernel/'+r['leaf']+'/.gitkeep' in orig
    if b=='-': assert t==p; continue
    assert not p.endswith('/') and (t==p or t not in orig)
    for q in {p,t}: assert q not in owner; owner[q]=b
    if r['op']!='retire':
        dest[p]=t; blobs[p]=git('cat-file','blob',base+':'+p).decode().splitlines(True)
assert covered==Counter(orig.keys()) and len(orig)==6637 and len(owner)==12
assert len({r['leaf'] for r in paths if r['leaf']!='-'})==26
assert len({r['target'].casefold() for r in paths})==len(paths)
for e in table('links'):
    p=e['doc']; i=int(e['line'])-1; q=e['referent']
    assert e['batch']==owner[p] and orig[q]==e['git_blob']
    for doc,href,expected in [(p,e['old_href'],q),(dest[p],e['new_href'],dest.get(q,q))]:
        assert pp.normpath(pp.join(pp.dirname(doc),href.split('#')[0]))==expected
    a='('+e['old_href']+')'; assert blobs[p][i].count(a)==1
    blobs[p][i]=blobs[p][i].replace(a,'('+e['new_href']+')')
for r in paths:
    if r['old'] in blobs:
        data=''.join(blobs[r['old']]).encode()
        assert sp.check_output(['git','hash-object','--stdin'],input=data).decode().strip()==r['after_oid']
print(len(paths),len(covered),Counter(owner.values()),len(blobs))
PY
for batch in A0 A1 B1 C1; do
    awk -F '\t' -v b="$batch" '$1==b {print $5; print $6}' "$D/batches.tsv"
done
```

### 3.2 固定输入与签收

每行输出 RUN、签收数、H00 kernel 项、历史差异数、B01 件数。再查当前工作树的任务表和各 RUN 前置队列。基线 24 张卡、R00 需要 22 张，四次 ready 分别只列 D00、D01、D01、D01；新 RUN 独立核，不由旧快照推断。

```bash
set -eu
python3 -B - "$D" <<'PY'
import csv, hashlib, runpy, subprocess as sp, sys
from pathlib import Path
for r in csv.DictReader((Path(sys.argv[1])/'runs.tsv').read_text().splitlines(),delimiter='\t'):
    def raw(p,rev=r['commit']):return sp.check_output(['git','cat-file','blob',rev+':'+p])
    def sha(data):return hashlib.sha256(data).hexdigest()
    def rows(data):return list(csv.DictReader((s for s in data.decode().splitlines() if not s.startswith('#')),delimiter='\t'))
    a='kernel/build/reports/artifacts/'+r['run']+'/'
    acc,h,b=[raw(a+p) for p in ['accepted.tsv','H00/source.tsv','B01/series.tsv']]
    assert [sha(t) for t in [acc,h,b]]==[r[x+'_sha256'] for x in ['accepted','h00','b01']]
    signed=[x.split('\t') for x in acc.decode().splitlines()]
    assert len(dict(signed))==len(signed)==int(r['accepted_ok'])
    for key,d in signed:assert sha(raw(a+key+'/result.md'))==d
    hs=[x for x in rows(h) if x['value'].startswith('kernel/') and x['sha256']]
    bad=[x for x in hs if sha(raw(x['value']))!=x['sha256']]
    assert len(hs)==int(r['h00_kernel']) and (','.join(x['key'] for x in bad) or '-')==r['h00_diff_keys']
    for x in bad:assert sha(raw(x['value'],'cd3d069ed7'))==x['sha256']
    bs=rows(b); assert len(bs)==int(r['b01_ok']) and bs[-1]['tree_after']==r['final_tree']
    for i,x in enumerate(bs,1):assert int(x['order'])==i and sha(raw(x['path']))==x['sha256']
    print(r['run'],len(signed),len(hs),len(bad),len(bs))
q=runpy.run_path('kernel/build/scripts/probe-vk216-window.py')
assert [n for n,p in q['patches']()]==list(range(27)) and sorted(q['PORTS'])==[9,11]
for pair in q['PORTS'].values():q['checked'](*pair)
PY
p=kernel/build/scripts/daily-acceptance.py
python3 -B "$p" check
for f in kernel/build/reports/artifacts/daily-elden-*/accepted.tsv; do
    test -s "$f"; r=${f%/*}; python3 -B "$p" ready --run "${r##*daily-}"
done
```

### 3.3 发现集合

应为 default 15/96、deep 19/77、挂钩 10、日志 33、账 99。必须比路径而不只比数量。消费者切换另开评审，先用隔离夹具验证：原深度和新深度各一正例，同名跨主题不合并；空目录、深度 3 的子目录、归档副本不误收；device 同名钩优先，漏钩仍有负例；发送日志覆盖重复路径、同一多件事件改路径、非 250 和 gate 前缀。对照实际部署点须另存脱敏基线，新增/缺失逐条解释，不把上面的既有盲区静默当作重排收益。

```bash
set -eu
python3 -B - "$D" <<'PY'
from pathlib import Path as P
import csv,re,sys,runpy
rows=list(csv.DictReader((P(sys.argv[1])/'discovery.tsv').read_text().splitlines(),delimiter='\t'))
def keys(kind,scope):return {r['key'] for r in rows if (r['kind'],r['scope'])==(kind,scope)}
def paths(pat):return {p.as_posix() for p in P().glob(pat) if p.is_dir()}
roots=paths('*/drafts')|paths('kernel/*/drafts'); deep=paths('kernel/*/*/drafts')
assert roots==keys('root','default') and deep==keys('root','deep')
assert paths('kernel/*/scripts')==keys('scripts','root')
for row in rows:
    if row['kind']=='scripts':assert sum(f.is_file() for f in P(row['key']).iterdir())==int(row['detail'])
ptr=P('kernel/general/patches/current-tree').read_text().splitlines()
assert [v for s in ptr if (v:=s.split('#')[0].rstrip())]==['kernel/cache/build/replay-20261129/pristine-7.3.6']
for label,dirs in [('default',roots),('deep',deep)]:
    found={str(p) for r in dirs for g in ['*','*/*'] for p in P(r).glob(g) if p.is_dir() and not p.is_symlink()
           and ((p/'BASELINE.tsv').exists() or any(p.glob('*.patch')))}
    assert found==keys('series',label); print(label,len(dirs),len(found))
init=P('distro/initramfs/init').read_text()
hooks=set(re.findall(r'/usr/local/sbin/([A-Za-z0-9._-]+\.sh)',init))
expected={r['key']:r['detail'] if r['scope']!='warn' else '-' for r in rows if r['kind']=='hook'}
actual={h:';'.join(str(p) for p in (list(P().glob('device/scripts/'+h)) or sorted(P().glob('kernel/*/scripts/'+h)))) or '-' for h in hooks}
assert actual==expected
rate=runpy.run_path('kernel/upstream/scripts/send/rate.py')
logs=rate['discover_logs'](P.cwd()); assert {str(p.relative_to(P.cwd())) for p in logs}==keys('rate','hit')
assert sum(bool(rate['events_from_log'](p)) for p in logs)==29
ledger=rate['read_ledger'](rate['LEDGER']);print(len(hooks),len(logs),len(ledger))
assert len(ledger)==99
PY
```

**未证实**：主工作区未跟踪内容、外部调度/调用方、缓存树与运行产物、实际迁移后的重放和回滚。未构建、未上机、未部署、未外发。以上盘点不代表内核行为等价或发信准入。
