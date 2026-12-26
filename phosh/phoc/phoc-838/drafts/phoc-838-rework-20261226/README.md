# phoc !838 rework — guidog 2026-12-25 两 note 的本地整改（2026-12-26）

> 仅本地产物：未 push、未改 GitLab MR/描述/评论、未外发、未碰设备（设备验证由独立 lane 完成，见「设备验证」节与报告指针）。
> 上游 MR：`World/Phosh/phoc!838`（Draft），fork 分支 `xuqianhui1001/phoc:layout-transaction-per-output`。

## 现状与漂移

- MR head / fork 分支：`9311df362f2aa61298d25b24a4d52d7f5fb8f109`（未漂移），2 枚 commit：
  `0434b668`（per-output 改造）+ `9311df36`（行为改动 + 格式 churn）。
- guidog 2026-12-25 两条 note 已核实存在：
  - `2976364`（`src/layer-surface.c` old_line 256）: "unrelated indent changes (remember what we talked about on the Phosh side)?"
  - `2976365`: "…but you also change behavior. I'd make the MR really about one thing only: making transactions per output."
- **目标分支 main 漂移**：`51808950fc4fb2cf3fc4c22d1d608b5ee9038fe9` → `01b6fde7da975d08d60f7e920c35ce6c69d3494a`（+4 commits：`620fbcbd` wlroots libinput 补丁、`822c0fb6` merge、`0bce4650` testlib timeout 修复、`01b6fde7` merge）。4 枚新提交只改
  `subprojects/packagefiles/wlroots/0001-backend-libinput-add-support-for-v1.33.patch`、`subprojects/wlroots.wrap`、`tests/testlib.c`，
  **与 !838 改动的 5 个 `src/` 文件零交集**。main 最新 pipeline `1172550` = success。
- 处置：按任务书先 STOP-DRIFT 上报；经 supervisor 裁决选 **B：基于当前 main `01b6fde7` 重建 0001**（一次干净 rebase），0002b 叠在其上，不做外发。

## 拆分决定与重建结果

干净克隆 `/tmp/phoc-838-rework-20261226`（源 `gitlab.gnome.org/World/Phosh/phoc` main `01b6fde7`）：

| 本地分支 | commit | 角色 | 与旧版对比 |
|---|---|---|---|
| `rework-838-per-output` | `a3178084c9685e92d8ec4487f3e41f8123d309da` | 0001 纯 per-output，单 commit | `git range-diff 51808950fc..0434b668 01b6fde7..a3178084` = `=`（逐字等价，仅基座变化）；stat 5 files, 43+/17- |
| `rework-838-behavior` | `6883eff27eef51b8211238ac21961361396e1635` | 0002b 清洗后的后续行为（独立分支，不随 !838 推送） | 旧 9311df36 为 4 files, 81+/25-；0002b 为 4 files, 71+/14-（去掉 10 行无关 churn） |

- 0001 保留原作者 `Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`、原 commit message、原 `Signed-off-by` + `Assisted-by: pi coding agent (LLM)`；diff 与旧 0001 等价（range-diff 与基座对比见 `range-diff-and-base-check.txt`；旧 base 对比：series 0001 与旧 commit diff 仅邮件头/尾差异）。
- 0002b 仅保留行为逻辑：`phoc_layer_surface_leave_transaction()` 于 unmap/destroy 离场、仅 mapped surface 入事务、abort 时 `generation++` + stale ack 防护、`pending_generation` 字段/声明。已剔除：
  - `src/layer-surface.c` `handle_surface_commit()` 花括号改动（恢复原样）
  - `src/layer-surface.h` 结构体列对齐改动（保持原对齐，只加 `guint pending_generation;`）
  - `src/layout-transaction.c` 的 `gint64`→`int64_t` 与结构体列对齐改动（保持 `gint64` 与原对齐，只加 `generation`）
  - `src/layout-transaction.h` 缩进未动（新声明按既有列宽）
- 产物：`0001-layout-transaction-Track-layout-transactions-per-out.patch`、`0002b-layout-transaction-Do-not-wait-for-configures-that-never-get-acked.patch`；在干净 `01b6fde7` 上用 `git apply --check` 顺序通过（0001 OK，随后 0002b OK）；`git diff --check` 两枚均无空白错误。

## 构建验证（aarch64 chroot）

命令：`sudo -n /usr/local/sbin/elden-chroot-build <源树> --name <名> --subprojects-from /opt/elden/arm64-sid/build-phoc-src0580/phoc -- -Dbuildtype=release -Dembed-wlroots=enabled -Dgtk_doc=false -Dman=false -Dwlroots:renderers=gles2 -Dtests=false -Dxwayland=disabled`

| 验证树 | 构建名 | 结果 | 日志 |
|---|---|---|---|
| 0001（`rework-838-per-output`） | `phoc-838-0001-r126` | **RESULT: PASS**（712/712，`Linking target src/phoc`） | `build-0001-only.log` |
| 0001+0002b（`rework-838-behavior`） | `phoc-838-0001-0002b-r126` | **RESULT: PASS**（712/712，`Linking target src/phoc`） | `build-0001-0002b.log` |

仅既有 gvdb `-fanalyzer` 输出，无本改动新增告警。

## 设备验证（真机，2026-12-26；独立 lane）

> 完整读数与恢复校验：`phosh/phoc/phoc-838/reports/t136-mr838-split-device-20261226.md`；风险分析：`phosh/phoc/phoc-838/reports/t136-mr838-split-risk-20261226.md`；
> 证据 artifacts：`phosh/phoc/reports/artifacts/phoc-838-split-device-20261226/`（`MANIFEST.txt`/`data/`/`logs/`/`screens/`）；
> 工作副本（gitignored）：`device/out/t136-mr838-split-device-20261226/`。

- 上机件：纯 0001 = `9db96256…`（838904 B）；0001+0002b = `bd29f397…`（773408 B，**仅作后续拆分验证，不随 !838 推送**）。
- **纯 0001 干净锁屏 11 次旋转**：`Timeout (3000ms)` Δ0、`assertion` Δ0、`critical` 0、`phoc=1 phosh=1`、无 core、`dmesg` 0。
- **foot + stevia OSK 工况**：两件均出现 3 条 `Timeout (3000ms)`；纯 0001 另 3 条 stale-ack assertion，含 0002b 为 0（4 轮 12 Timeout / 0 assertion，仅后续 MR 证据）。
- debug 域定位：3 s 超时源为已 mapped 的 stevia `osk` layer surface 二次 configure（55→61）不 ack——独立缺陷，未解；0002b 的 mapped-only / leave-on-unmap 设计上覆盖不到。
- 部署面新发现：设备开工现态为 stock `0f2b6bd8…`（Debian `phoc 0.59.0-1`，r119 在役件 `cc4052b7…` 不在机）；main 件需 main 版 gschema（`mobi.phosh.phoc` 新键 `hide-cursor-timeout`）否则 greetd 空转。收尾已逐项核对还原 stock。
- 未上机/未证实：多输出与热插拔（R2/R5/R6 单输出无法验）；0002b `unmap/destroy leave` 是否被真实触发；stevia `osk` 不 ack 的归属侧；0004 freeze 叠 0002b 的运行时形态。
- 回填口径：`MR-DESCRIPTION.md` 只加 per-output 本件设备验证行（不含 0002b 行为）；`REPLY-838.md` 如实提 OSK 超时仍存与未上机项。

## 门禁 preflight（本地，不发）

- reply：`upstream-gate check --channel gitlab --kind reply --repo World/Phosh/phoc --issue 838 --draft REPLY-838.md --no-receipt --offline --placement "layout-transaction.c: per-output transaction changes stay in phoc's layout transaction code" --motivation "revert unrelated formatting churn and scope the MR to per-output transactions" --reuse "existing PhocLayoutTransaction and PhocOutput" --reviewed-by xuqianhui`：
  `rc=1 FAIL=1(仅 U4 缺 --dedup-evidence) WARN=2`；正文项 U7/U8(real-device+URL)/U9(披露)/U11/U21 全 PASS。日志 `preflight-reply.log`。
- mr：`upstream-gate check --channel gitlab --kind mr --repo World/Phosh/phoc --issue 838 --draft MR-DESCRIPTION.md --no-receipt --offline --placement ... --motivation "make layout transactions per output" --reuse ... --changes ... --files-changed 5 --env "main 01b6fde7da975d08d60f7e920c35ce6c69d3494a, aarch64, embedded wlroots 0.20.2, tablet with single DSI output" --repro ... --reviewed-by xuqianhui`：
  `rc=1 FAIL=1(仅 U4 缺 --dedup-evidence) WARN=2`（U1 组件名未在正文、U10 正文无 `#838`）；U7/U8(real-device)/U9/U10(Signed-off-by)/U11/U16/U17/U18 PASS。日志 `preflight-description.log`。
- 说明：`upstream-gate dedup --forge gitlab --repo World/Phosh/phoc --keywords "layout-transaction,per-output,transaction per output,output transform"` 走 `glab api` 仍返回 `404 Not Found`（未生成 dedup 证据，`dedup-evidence-20261226.json` 不存在）；U4 如实记 FAIL。正式外发前仍需 dedup 证据并重取 receipt。

## 待用户放行的外部动作（均未执行）

详见 `PUSH-COMMANDS.sh`（默认只打印“待用户放行”并退出 2；必须显式 `PHOC_838_RELEASE=1` 才会执行）：

1. force-push 重建后的 0001 到 fork 的 `layout-transaction-per-output`：
   `git -C /tmp/phoc-838-rework-20261226 push --force-with-lease=refs/heads/layout-transaction-per-output:9311df362f2aa61298d25b24a4d52d7f5fb8f109 ssh://git@ssh.gitlab.gnome.org/xuqianhui1001/phoc.git rework-838-per-output:refs/heads/layout-transaction-per-output`
2. 用 GitLab API `PUT /projects/World%2FPhosh%2Fphoc/merge_requests/838` 把标题改为 `layout-transaction: Track transactions per output`（去 Draft 前缀），描述换成 `MR-DESCRIPTION.md`（只留 per-output 段 + 构建/设备验证 + Signed-off-by + 披露）。
3. 回帖 `REPLY-838.md`（回应 2976364 格式已回退、2976365 scope 已拆；含 “rebased onto current main 01b6fde7”、单输出设备验证读数、OSK 3 s 超时未解与未上机项、Assisted-by）。
4. 后续 MR 准备：等 !838 合入后把 `rework-838-behavior`（0002b）rebase 到新 main，推到 fork 新分支再开 MR（depends on !838）。
5. 外发前门禁：U4 dedup 仍 404（见上）；发前需重跑 `upstream-gate dedup` 并带 `--dedup-evidence` 重取 receipt。

## 回滚点

- fork 远端与 MR 现态未动：仍 `9311df362f2aa61298d25b24a4d52d7f5fb8f109`；旧本地工作树 `/tmp/phoc-r120` 与旧备料 `phosh/phoc/phoc-838/drafts/phoc-upstream-draft-20261217/` 均未改动。
- 本地重建树 `/tmp/phoc-838-rework-20261226`（分支 `rework-838-per-output` / `rework-838-behavior`）；回滚时可直接删除该临时克隆，仓内无来源文件改动。
- 设备侧：测试件已全部卸下，收尾读回 `/usr/bin/phoc = 0f2b6bd8…`（stock，`dpkg -V` rc=0）、无 divert/hold、`/opt/elden-phoc-059` 不存在、gschema/gsettings/`Transform=270` 已还原（详见设备报告 §5）；r119 件 `cc4052b7…` 不在机（未替他人补回）。
