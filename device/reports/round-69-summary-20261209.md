# 第六十九轮一页读数（2026-12-09）

> 范围：用户交办「各个方向的，比如 atl、phosh、droidloom、limbus 游戏反作弊等等」⇒ 6 条 lane 并行，**零实发**、设备只一条 lane 持锁、**零写盘**。
> 过程 = `TASKS/sessions/2026-12-09-第六十九轮.md`；派单 = `.pi/plans/2026-12-09-第六十九轮/{PLAN.md,gate.sh}`。
> L0 独立复跑（规则 7）：`gate.sh --all` = **PASS=54 FAIL=0 SKIP=0**；另亲手重跑 lane a 的 verdict 对、lane c 的 `--selftest`、lane d 的回填门、lane e 的原始协议行、lane f 的 send-log 计数。

## 1. lane 读数一览

| lane | 方向 | 一句话结论 | 关键数字 | 报告 |
|---|---|---|---|---|
| a | ATL 缺口 | `setTransitionGroup(Z)V` 归层判对 = `api-impl` 的 `ViewGroup` 桩缺 setter，**已实现**；`Restarter` 判「非单签名可收口」 | spic `java_class/SIGABRT` → **`5-window/ran_ok`**；覆盖面 **11/16 → 12/16**；自检 15/0 | `reports/atl-gap-r69-20261209.md` |
| b | phosh/phoc | 四线程全部取得读数，**`!2018` 无新评审 ⇒ 未改版**；T28 断点落到函数+行号 | pipeline `1161145` = `manual / Blocked`；断点 = `input-popup.c:83` 早退 `:90/:95/:102` + `relay.c:231` 门A | `reports/phosh-phoc-follow-r69-20261209.md`、`reports/t28-relay-r69-20261209.md` |
| c | droidloom | **上游零推进**；T73 判据脚本化并自证 | release 仍 `0.1.0-63`、`origin/main` 距离 0、`#106` 零回复；T110 = retire **0**/keep **7**/unknown **0**；脚本 `--selftest` **PASS=12 FAIL=0** | `reports/droidloom-upstream-follow-r69-20261209.md`、`reports/droidloom-rotation-criteria-r69-20261209.md` |
| d | limbus / G2 C2 | **推荐放弃在 droidloom 上过关**，明确不做「重建 image identity/props 面」；四条路线各带推翻条件 | PI 客户端类 **94**/方法引用 **225** 全在 `classes2.dex`，调用点 = `firebase/auth/internal/{zzb,zze}` ⇒ **PI 属 Firebase Auth，不是 AppSealing**；`.so` 明文 PI/SafetyNet/Widevine = **0** | `reports/limbus-verdict-r69-20261209.md`、`reports/limbus-g2-integrity-r69-20261209.md` |
| e | 设备（旋转+完整性） | **T73 在 release 61 不复现**（12-04 的「configure 计数 = 0」已消失）；完整性面判否 | `xdg_toplevel.configure` 每步 **≥1**（55 期 = 0）；`mBounds` `1902×2898 ↔ 3039×1761`；GMS 包 **0/139**；DRM 仅 `clearkey`；`media.drm` 服务不存在 | `reports/droidloom-rotation-r69-20261209.md` |
| f | D10 通信 | **零实发**；窗内增量 4 封全不需行动 | `send-log 12-09 = 2`（无新增）；bot-review rc=3、未处理 **High 0**；B14 三闸全绿 ⇒ 12-10T00:10Z 可发 | `reports/d10-monitor-r69-20261209.md`、`reports/comm-lane-r69-20261209.md` |

## 2. 三条实质变化（会改台账口径的）

1. **T73 的现役症状消失**：cell 61 上旋转会触发 `xdg_toplevel.configure`（两向各 ≥1 次）、Android 显示尺寸与窗口
   `mBounds` 同步翻转、两向 grim 截图无拉伸/裁切、90→normal→90 三步逐项一致 ⇒ 可结项；判据脚本
   `scripts/droidloom-rotation-check.sh` 已能复算（同一脚本对 12-04 旧读数仍判 RED，阴性方向有效）。
2. **limbus 反作弊线收束为「放弃」**：免重编 0（r49）+ 属性/mounts/SELinux/syscall 全阴性 + 本轮新证（PI 调用点在 Firebase Auth、
   `.so` 明文 0 条 PI 字面）⇒ 四条剩余路线全判不做/放弃，各留复启条件。**limbus 的可用场景改为 Steam/Proton（用户在跑）+ stock Android**。
3. **G2 C2 完整性面「不可测」而不是「差参数」**：droidloom cell **未装 GMS（0/139 包）**、`dumpsys media.drm` 服务都不存在、
   DRM HAL 只有 clearkey ⇒ PI 的「可测」这一档直接判否、Widevine 判否定（不是 L3 的问题）。

## 3. 工具面（本轮新增/修正）

- **新增判据**：`scripts/droidloom-rotation-check.sh`（`--check/--selftest/--template`，三态退出码，造坏 3 例 + 容差侧 1 例）。
- **新 PITFALLS #879**：`send-rate.py` 重复 `--cc` 只保留最后一个（6 键算成 2 键）⇒ 频门假绿 ⇒ 一律合并成单个 `--cc`。
- **新 PITFALLS #880**：门禁 `latest()` 用引号包 glob ⇒ 产物在盘也判「缺报告」（r69 首版 2 lane 假红）；且 `--all` 里两个 lane
  共用族通配 ⇒ 后落盘 lane 的报告把前一个 lane 的判据接走 ⇒ 硬线「lane 门禁只认显式文件名」。
- **新 PITFALLS #881**：子代理 `nohup device-lock.sh sleep 7100` 后台占锁，模型连接一失败就留 **2 小时空锁**（本轮已 kill + 核对设备无损）；
  持锁只用「就地包命令」或「前台 `bash -c`」。
- **`PITFALLS #866` 口径补正**：本轮出口方向反转（代理 IPv4 = 302 真站、IPv6 = 406 varnish），但 **API 只有列表端点能读**
  （`merge_requests?iids[]=` + token + `curl -6`），单对象端点两出口都 406、网页深页是 `Client Challenge`。

## 4. 零实发与设备安全态

- `versions/send-log.tsv` 2026-12-09 事件数 = **2**（01:55:42Z tplg / 03:23:58Z reply-loic，均在本轮前）⇒ 本轮零实发。
- 设备收尾：内核 vk200（`7.3.6-debug-vk189-suspend-ga6726a2def8f`）、slot `_b` Active=1/Successful=1、
  `window-policy` sha256 前后一致（`8e7d18da…d5`）、transform 回 normal、`device-lock.sh --status` = **free**、`systemctl --failed` 空。

## 5. 收尾机检（`scripts/check-doctor.sh` 全量，2026-12-09 13:5x CST）

- **FAIL=0**（rc=0）。首次全量 4 FAIL，全部是本轮自招、当轮修掉：
  ① `scripts/README.md` 过期（新增 `droidloom-rotation-check.sh`）⇒ `gen-scripts-index.py` 重生成（540 入口）；
  ② `reports/README.md` 过期 ⇒ `reports-index.py` 重生成（1358 篇 / 353 组）；
  ③ 孤儿报告 1 篇 `comm-lane-r69-20261209.md` ⇒ 在 `TASKS/NEXT.md` r69 指针块补指针（现 100.0% / 孤儿 0）；
  ④ 门 §60「自称零外发却有实发痕迹」= `comm-lane-r69` 的 12-10 RUNBOOK 表里写了期望回执行 `Result: 250` ⇒
     改为「成功时是 `Result: 2xx`（本轮未执行）」的期望式表述（**门没错，是措辞把「未来期望」写成了「已发生」**）。
- **WARN 20 条，全为存量/已登记类**（逐类）：内核源树 23 行「暂不可核」+ 身份表降级一致（`versions/kernel-src-archive.tsv`）、
  vk 账本登记例外 6 条、无版本号构建拷贝 1 个（`boot-elden.img`）、云盘归档 109 件（`versions/offsite-archives.tsv`）、
  `build/daily/vmlinux` 无 BTF、kexec 夹具 `/init` 历史快照漂移、`out/d23-kdump` 缺 vk199 镜像、订阅台账 1 个 `unknown`
  （`linux-firmware@`）、§42 preflight 全量自检按预算 SKIP、4 条已登记本地 divert + 1 条白名单遗留件（均 2027-03-31 到期）、
  在机 UTS 命中 vk199/vk200 两行、bt `hci0` 未上电、`/tmp` 6 棵新建树 + 5 条未登记 worktree（tree-lease 类）。
  **没有一条由本轮引入**。
- 收尾状态：工作区 clean、`origin` 与 `github` 双远端已推到 `821b50acff`、build-slot/mem-slot/设备锁全空。
