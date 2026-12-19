# vk 版本账欠账清算：`--only 05` **FAIL 20 → 0**（第十轮 lane B）

> 轮次：2026-12-04 第十轮 lane B（worker）。工作目录 `/home/xuqianhui/y700-elden`。
> 范围：只改 `versions/` 三张账表 + 本报告。**零设备操作（无 ssh/adb/fastboot）、零外发、未改 `patches/upstream/`、
> 未改 `TASKS/`、未 commit、未 push、未续轮**；**未跑无参 `scripts/vk-identity.py`**（身份表走最小手工补行，见 §3）。

## 0. 一句话

`--only 05` 的 20 条 FAIL 全部按「逐件裁定 + 落账」清掉：18 条 `uts_dup*` 逐件判为**刻意复用 UTS 串的合法例外**
（8 件 LTS-7.2 Mobian-deb 配对件 + 7 件 T82 零写盘试验件 + 3 件既有登记件的 kind 计数写死问题），
1 条「源树未登记」按 `kernel-src-archive.tsv` 三列定义补登 7 件 t82-*（外加 1 件 `vk197`，为了让完整性判据成立），
1 条「身份表过期」用**最小补行**（+15 行、−1 行重复项）把表对齐现扫描，源树残缺下判据进 C=2（降级一致）。
结果：`FAIL=0 WARN=5`，`gate.sh --lane b` rc=0。

## 1. 两态原始读数

### 1.1 改前（`bash scripts/check-doctor.sh --only 05`，2026-12-04 14:4x，rc=1）

```
汇总: FAIL=20  WARN=4  墙钟=5.343s
[FAIL] 新构建踩到硬错（命名/溯源规则 2026-10-08）→ lts72-20261203: uts_dup2
[FAIL] … lts72-dbg-20261203: uts_dup2 / lts72-dbg2-20261203: uts_dup2 / lts72-dsc-20261203: uts_dup2
[FAIL] … lts72-dtb736-20261203: uts_dup2 / lts72-panel-20261203: uts_dup2 / lts72-panel-dbg-20261203: uts_dup2
[FAIL] … lts72-panel2-20261203: uts_dup2
[FAIL] … m3v5-onboard-b: uts_dup7 / m3v5-onboard: uts_dup7
[FAIL] … t82-0003-0004-20261204: uts_dup4 / t82-dtsfix-20261203-rd: uts_dup4 / t82-dtsfix-20261203: uts_dup4
[FAIL] … t82-dtsfix12-20261203: uts_dup4 / t82-fixdts-0001-20261203: uts_dup4 / t82-fixdts-0001-rd: uts_dup4
[FAIL] … t82-preserve-mask-20261204: uts_dup4
[FAIL] … vk183-fastrpc: uts_dup7
[FAIL] 源树缺失且未在 versions/kernel-src-archive.tsv 逐行登记（无法证明是「暂不可核」）→ t82-0003-0004-20261204(a6726a2def8f)
       t82-dtsfix-20261203-rd(a6726a2def8f) t82-dtsfix-20261203(a6726a2def8f) t82-dtsfix12-20261203(a6726a2def8f)
       t82-fixdts-0001-20261203(a6726a2def8f) t82-fixdts-0001-rd(a6726a2def8f) t82-preserve-mask-20261204(a6726a2def8f)
[FAIL] 内核身份表已过期 → 跑 scripts/vk-identity.py > versions/vk-kernel-identity.tsv 并重提交
[WARN] 源树不可核 … 15 行身份暂不可核（736-chipid 736-dtsonly 736-replay m3v5-* vk172 vk173 vk181-daily vk182-camssv3 vk183-fastrpc vk192 vk198 vk199）
[WARN] 账本已登记的例外（13 件）
[WARN] 无版本号构建拷贝 1 个（boot-elden.img）
[WARN] 云盘归档 109 件（offsite）
```

### 1.2 改后（同日 14:5x，rc=0）

```
== 5. vk 版本账 ==（4.6s）
  [ok] registry vk50-199 单调、无重复（131 行）
  [ok] registry 号均有 manifest，且树自称 = 镜像内 = manifest
== 5d. 内核身份表 ==
  [warn] 源树不可核：22 行身份暂不可核（= 原 15 行 + 新登记 7 件 t82-*，`736-…` 起、至 `vk199` 止，逐行见 kernel-src-archive.tsv）
  [warn] 账本已登记的例外（28 件：736-chipid 736-dtsonly 736-replay + lts72-*(8) + m3v5-*(4) + t82-*(7) + vk172 vk173 vk182-camssv3 vk183-fastrpc vk189 vk197 vk198 vk199）
  [warn] 无版本号构建拷贝 1 个（boot-elden.img）
  [warn] 云盘归档 109 件（offsite）
  [warn] 内核身份表降级一致（C=2）：源树 geekidos-linux/ 在盘但历史残缺（2026-11-21 slim bundle）⇒ 只比可离线核对的列
  [ok]   registry 覆盖所有 ≥vk51 的现存构建号
  [ok]   已退役镜像 10 件
汇总: FAIL=0  WARN=5  墙钟=4.585s（预算：单门 16s / 总 20s，只 WARN）
```

WARN 由 4 → 5 是**预期**：原来那条「身份表已过期」FAIL 降级为「降级一致 C=2」WARN（口径不许把 C=2 说成 C=0）；
28 件「已登记例外」是 18 条 FAIL 的降级落点，逐件理由在 `versions/vk-ledger-known-issues.tsv` 里。

## 2. 逐条处置（18 + 1 + 1）

### 2.1 先定判据：为什么「改名」对 `uts_dup*` **不是**可选项

`uts_dupN` 不是文件名属性，而是**镜像内 UTS 串 ↔ 内核载荷 sha** 的派生聚合：`scripts/vk-identity.py:1133`
`utsbins[r[3]].add(r[4])`（`r[3]` = `img_uts`，`r[4]` = `kbin_sha`），`:1138-1139` 只要一个 UTS 串背后的
二进制数 > 1 就记 `uts_dupN`。因此：

* **改镜像/构建名**（`out/boot-elden-*.img`、manifest `version=`）：UTS 串与 payload 都不变 ⇒ flag 照旧，完全无效；
* **消除它的唯一技术手段** = 重新编译让 UTS 串变（改 `LOCALVERSION`），或把撞车的那颗二进制移出扫描目录（= 删/归档试验件，销毁证据）。

所以本轮对 18 条的裁定只有「**登记例外（附具体理由）**」与「**需人裁决/后续重编**」两种可行结论；
下面每件的理由都定位到**这套 UTS 串是为了跟哪一套模块树/模块包配对**，并给出可现查证据（manifest 的
`kernel_uts`/`kernel_payload_sha256`/`kernel=<树>` 或报告段落）。

### 2.2 处置表

| # | 构建 | 当前 flag | 处置 | 理由（具体到镜像与用途） |
|---|---|---|---|---|
| 1 | `lts72-20261203` | uts_dup2 | **登记例外** | T67 首验件 = Mobian deb 的内核**原样重放**（`Image.gz` 与 deb 内 `boot/vmlinuz-7.2-sm8750` 逐字节相同，`archive/20261219-reports-old/t67-lts72-device-20261203.md` 表 1）；UTS 就是 deb 打包口径 `7.2-sm8750`，与 deb 解出的 1494 个 `.ko`（`modinfo -F vermagic qcom_iris` = `7.2-sm8750`）配对。改串 ⇒ 直接拆散要验证的配对关系 |
| 2 | `lts72-dbg-20261203` | uts_dup2 | **登记例外** | 同上内核 + `initcall_debug` + msm `dyndbg`（只换 ramdisk/cmdline，manifest `kernel_payload_sha256=dd2ef496f5e2` 与 #1 相同），用于定位「驱动全 probe 0 但 component 绑定不发生」 |
| 3 | `lts72-dbg2-20261203` | uts_dup2 | **登记例外** | 同内核 + `dyndbg="file drivers/base/component.c +p"`；正是这一件读出「`adding component (ops dsi_ops)` 一次都没有」（`TASKS/next/T101.md` 真因链第 1 环）。内核未变 ⇒ 串必然同 |
| 4 | `lts72-dtb736-20261203` | uts_dup2 | **登记例外** | 7.2.15 内核 + **7.3.6 板 DTB**（`dtb_packed_from=out/t82-0001-20261203/artifacts/…`），用于排除「DT 形状」假设（T101.md 实验 2）；内核仍是 deb 件 ⇒ 同串 |
| 5 | `lts72-panel-20261203` | uts_dup2 | **登记例外** | T101 矩阵**A 臂（阴性对照）**：新编内核（payload 补面板驱动后重编，串尾 `+` = 构建树非 git 仓、`setlocalversion` 无 SCM 号可报）+ **旧 deb 模块**，即「UTS 不匹配」这一臂本身（T101.md 复测表 A 行：面板已绑定但仍无 `card0`，因为 DP/altmode 栈件 `=m` 且串不匹配 ⇒ 永不就绪） |
| 6 | `lts72-panel-dbg-20261203` | uts_dup2 | **登记例外** | 同 A 臂内核 + `component` 动态调试（B 臂，manifest payload 与 #5 同为 `ceebac233f80`）；用途 = 看 DP 那个 component 始终没到 |
| 7 | `lts72-panel2-20261203` | uts_dup2 | **登记例外** | deb 打包树（`kernel=build/mobian-lts-deb2-20261203/pristine-7.2.15/…/Image.gz`，payload `db3862060e5f`）重编件：按 deb 口径出件以便与设备上现成 `/lib/modules/7.2-sm8750` 配对，故串回到 `7.2-sm8750` |
| 8 | `lts72-dsc-20261203` | uts_dup2 | **登记例外** | T101 DSC 上机件（trial `VERDICT=PASS`，`archive/20261219-reports-old/t101-dsc-device-20261203.md`）：debian 打包路径重编内核 + 自带 `out/lts72-dsc-modules-20261203.tar.gz` 成对部署；串由打包口径决定（`7.2.15-sm8750+`），不写 vk 号 |
| 9 | `t82-dtsfix-20261203` | uts_dup4 | **登记例外** | 零写盘试验件：0001+0002+0003 三枚 DT 的 DTB + **逐字节复用 vk199 的 `Image.gz`**（payload `1604b219b22e` ≡ `out/boot-elden-vk199.img`），必须与在机 `/lib/modules/7.3.6-debug-vk189-suspend-ga6726a2def8f` 配对；`archive/20261219-reports-old/t82-dtsfix-build-20261203.md` §2（supervisor 裁决 D） |
| 10 | `t82-dtsfix-20261203-rd` | uts_dup4 | **登记例外** | 同上三枚 DT，ramdisk 换 64 MB 生产同代（slim initramfs 无固件 ⇒ `adsp.mdt -2` + 10 条 `stream 0x800` SMMU fault，`PITFALLS #390`）；内核与 #9 同一份 |
| 11 | `t82-dtsfix12-20261203` | uts_dup4 | **登记例外** | DT 子集件：只打 0001+0002（worktree `/tmp/t82boot2` 编 DTB），内核仍为 vk199 那份、ramdisk 生产同代（`archive/20261219-reports-old/t82-fixdts-device-20261203.md` 表第 3 行） |
| 12 | `t82-fixdts-0001-20261203` | uts_dup4 | **登记例外** | 单补丁件：只打 0001（gcc PD cx-only）的 DTB + vk199 内核，ramdisk = slim busybox（首筛用） |
| 13 | `t82-fixdts-0001-rd` | uts_dup4 | **登记例外** | #12 的 64 MB ramdisk 重打版（slim 版 `adsp.mdt -2` 不可用于 0002/音频判定，`archive/20261219-reports-old/t82-0001-coldboot-device-20261203.md`「为什么重打一张 rd 版」） |
| 14 | `t82-0003-0004-20261204` | uts_dup4 | **登记例外** | 0003(DT)+0004(`arm-smmu.c`/`msm_iommu.c`) 成对件：C 代码改了 ⇒ **必须重编 `Image.gz`**（payload `d324294e763d`，不能再复用 vk199），但 UTS 仍钉在机串才能加载 `/lib/modules`（`archive/20261219-reports-old/t82-0003-0004-build-20261204.md` §0） |
| 15 | `t82-preserve-mask-20261204` | uts_dup4 | **登记例外** | preserve 路径 `smr_mask_mask` 定宽补丁 0001（C 代码 ⇒ 重编，payload `b0af85aa7943`），同 UTS（`archive/20261219-reports-old/t82-preserve-mask-20261204.md` §0/§5） |
| 16 | `m3v5-onboard` | uts_dup7 | **登记例外（kind 修正）** | 已登记过，但 kind 写死为 `uts_dup12`；本轮在盘镜像从 12 → 7 颗二进制（云盘归档/退役后）⇒ 前缀不匹配而变 FAIL。**uts_dupN 是全场重算的派生聚合**（`vk-identity.py:1137-1139` + `fresh()` 的 `aggstrip()` 明确把它算作可重算派生量），写死计数必然随在盘件增减失效 ⇒ kind 改 `uts_dup` |
| 17 | `m3v5-onboard-b` | uts_dup7 | **登记例外（kind 修正）** | 同上（同一 M3-1 v5 pinned vk172 UTS 组） |
| 18 | `vk183-fastrpc` | uts_dup7 | **登记例外（kind 修正）** | 同上（传感器修复上机件，UTS 刻意钉 `-debug-vk172` 复用设备 `/lib/modules`）；表里原有两行同款 `uts_dup12` 一并修正 |
| 19 | **源树未登记的 7 件 `t82-*`** | src_missing | **补登记（非豁免）** | 三列（build/image/src_sha）**逐字取自现扫描**，未编造：7 件全部 `a6726a2def8f`；源树 = `build/replay-20261129/pristine-7.3.6`（非 `linux/` 约定路径 ⇒ 扫描源看不到该 sha），与 `736-*`/`vk198` 同口径登记「暂不可核」 |
| 20 | **内核身份表已过期** | C=1 | **最小补行 + 补 1 行完整性登记** | 见 §3；补登记 `vk197`（`4da9a8b69fc8-dirty`）是完整性判据的必要条件（`src_archive_complete()` 要求表内每个带 `src_sha` 的行都登记，否则降级失效） |

**没有一条走「需人裁决」**：18 条的证据都直接落在 manifest/报告原文上，且结论一致（串是为配对模块树而刻意选的）。

### 2.3 一处需要写明边界的事实（不是本轮结论的漏洞）

`uts_dup` 例外登记**按构建逐件生效**，不是按类别豁免。负向对照实测（只摘掉 `t82-preserve-mask-20261204` 一行登记、
其余不动，直接调 `gate_lines()`）：

```
negative-control FAIL lines:
  新构建踩到硬错（命名/溯源规则 2026-10-08）→ t82-preserve-mask-20261204: uts_dup4
```

⇒ 判据未被放宽：任何未登记的新 `uts_dupN` 仍会 FAIL。

## 3. 身份表更新（**最小手工补行**，不是重生成）

### 3.1 为什么不能跑无参 `scripts/vk-identity.py > versions/vk-kernel-identity.tsv`

禁令来自 `MEMORY.md` 2026-10-17/11-05 两条（`scripts/vk-identity.py:79-80` 亦有注）：现扫描只能看到
**在盘 33 件（32 个具名件 + `boot-elden.img` 默认拷贝） + 归档目录**，表里 120 件已退役/云盘归档件的 `src_ref`/`src_tag` 是当年从源树算出来的，
重生成会把它们清成 `missing`/空 ⇒ 账表被刷空。故本轮动作 = **只补现扫描里有、表里没有的行；删除一行重复行**。

### 3.2 前后读数

| 项 | 改前 | 改后 |
|---|---|---|
| 路径 | `versions/vk-kernel-identity.tsv` | 同 |
| sha256 | `933fa8bad49cf10b905f7eb44aeb4bdd70d88e9d3a706e7257bf3249c01e5d92` | `df0eb160ba455be5b2a8969b752b438d2c04117c3c9b491ad650439643f1adac` |
| 行数（`wc -l`） | 144（143 数据行 + 表头） | 158（157 数据行 + 表头） |
| 备份 | `/tmp/vk-identity-backup-20261204.tsv`（与改前逐字节相同，sha 见上） | — |

`git diff --stat versions/vk-kernel-identity.tsv` = **1 file changed, 15 insertions(+), 1 deletion(-)**：

* **+15**：`lts72-*` 8 行 + `t82-*` 7 行，逐行**原样取自现扫描输出**（`python3 scripts/vk-identity.py > /tmp/vk-new-20261204.tsv` 的对应行，
  插在 `736-replay` 与 `m3v5-onboard` 之后，保持 `basename` 排序）；
* **−1**：`(no-payload) dtbo-dummy.img … skip` 重复了一行（表内原本两行逐字相同，现扫描只产一行）⇒ 保留一行、删重复；
* 其余 142 行**逐字节未动**（用 `collections.Counter` 做前后多重集差分：`removed = {(no-payload) …×1}`、`added = 15 个新构建名`，无它）。

### 3.3 更新后的不变量核验

| 要求 | 读数 |
|---|---|
| 行数 ≥ 改前 | 158 ≥ 144 ✅ |
| 既有行的 sha/UTS 列未被清空 | 多重集差分显示既有行零变更；全表除 50 行 `(no-payload)`（uefi/dtbo，设计上无内核载荷）外，`img_uts`/`kbin_sha` 均非空 ✅ |
| `git diff` 只有预期行 | `15 insertions(+), 1 deletion(-)`，逐行核对为 15 新构建 + 1 重复行 ✅ |
| `scripts/vk-identity.py --check` | rc=0，stderr：`vk-kernel-identity.tsv 降级一致：只在离线列上比过（源树在盘但历史不全 …）` ✅ |
| `--all` 新鲜度档位 | `C=2`（= 降级一致；`src_tree_present()=True` 且 `src_tree_partial()=True`，`src_archive_complete(rows)=True`） ✅ |

## 4. 校验指令与读数（可现查）

```
bash scripts/check-doctor.sh --only 05                  # rc=0，汇总: FAIL=0 WARN=5
python3 scripts/vk-identity.py --check                  # rc=0（降级一致）
python3 scripts/vk-identity.py --all | grep -E '^C\s'   # C  2
git diff --stat                                         # versions/ 三表 + 本报告
git diff --cached --stat                                # 空（无 staged）
```

`git status --porcelain`（本轮相关）：仅 `versions/vk-kernel-identity.tsv`、`versions/kernel-src-archive.tsv`、
`versions/vk-ledger-known-issues.tsv` 修改 + 本报告未跟踪文件（其余条目属别的 lane）。

## 5. 留给后续（不在本 lane 范围，已逐条定责）

1. **LTS-7.2 线出件口径**：串之所以只能共用，是因为它被 Mobian deb 的 `KVENDOR=sm8750` 钉死。后续若要区分
   同一 deb 线上的多个实验内核，应把区分信息放进 **manifest `version=` + payload sha**（现已有），
   而不是改 UTS（改了就不配对）；跨「不同 deb 构建」的件才会自然换串。
2. **T82 线**：本轮 7 件都是零写盘试验件、串与 boot_b 在役件一致（与 `vk199`/`736-*` 同族）。
   收口时若要减少 `uts_dupN`，正确动作是把失效试验件走 `scripts/out-archive.py`/退役登记，而非改名。
3. **`reports/README.md` 索引（§31）**：本次实测 `python3 scripts/reports-index.py --check` rc=1，
   **且在本报告落盘之前就已 rc=1**（本轮其它 lane 新增报告所致）⇒ 属**轮末统一重生成**动作，不是 lane B 引入；
   本报告落盘后仍只是同一类「索引过期」，未新增门类。
4. **源树补洞**：`geekidos-linux/` 历史残缺（slim bundle 18 条祖先断链）依旧成立；C=2 是「可离线列没漂」，
   不是「全列一致」。补洞需网络（见 `versions/kernel-src-archive.tsv` 文件头恢复命令），补完应清空该表并重跑 `--check`。

## 6. 槽位声明（本人未占用任何槽位）

* 本轮 lane B **未做任何编译**（只跑 `bash`/`python3` 读扫描与门禁，单次 `--only 05` 墙钟 ~4.6 s），
  因此**未 `build-slot take`、未 `mem-slot take`**。
* 现查附录（同时刻，别的项目在用，与本 lane 无关）：

```
== 构建槽位（2026-12-04 14:49:38，预算 26；已预约 10，剩余 16）==
  144623-1474711-lobcorp_r421baseline -j10  owner=lobcorp:r421baseline   ← 非本项目
结论：可用 -j16
== 内存槽位（预算 24.5G；已预约 5.9G，剩余 18.6G）==
  144623-1474714-lobcorp_r421baseline 5.9G  owner=lobcorp:r421baseline   ← 非本项目
```

## 7. 收尾自检：`gate.sh --lane b`

```
$ bash .pi/plans/2026-12-04-第十轮-派发/gate.sh --lane b
（rc 与关键行见下方"末次运行"）
```

**末次运行**（本报告落盘后执行，原文，rc=0）：

```
$ bash .pi/plans/2026-12-04-第十轮-派发/gate.sh --lane b
ok: archive/20261219-reports-old/vk-ledger-debt-20261204.md (17286 B)
ok: archive/20261219-reports-old/vk-ledger-debt-20261204.md 含 改前 FAIL=20 读数
ok: --only 05 rc=0
ok: 05 汇总 FAIL=0
ok: 在飞补丁冻结
ok: 身份表受跟踪
ok: 身份表 158 行（≥100）
GATE rc=0
```

（`--only 05` 的门内日志同时留在 `/tmp/gate10-b.log`。）
