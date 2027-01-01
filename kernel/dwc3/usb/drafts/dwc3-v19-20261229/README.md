# dwc3 v19（2026-12-29）—— 4/4 封 SMTP 接受，4/4 封 lore 归档

**2027-01-01：已在 [v19 原线程](https://lore.kernel.org/linux-usb/179879612125.2089501.12681367444182852555@mail.ustc.edu.cn/) 请求暂缓合入。** 原测试不足以证明切线前旧会话已结束。[投递和归档](SENT.md#暂缓合入)。

- 系列：`dwc3-v19-20261229`（cover + 1/3..3/3，共 4 件），对 v18 的 Rob Herring 评审与
  sashiko 3/3 逐条返工；仍按 Thinh Nguyen 的要求由 `drivers/usb/roles/usb-hs-mux.c` 管
  mux + 两个 connector role switch，dwc3 core 相对 usb-testing 零改动。
- **fix 轮（2026-12-29，按 `review-v19-20261229.md`）**：修 P1-1（0002 把
  `ERR_PTR(-EPROBE_DEFER)` 当命中直接返回，导致 connector→controller 直连形状回归）+ 全部
  P2-1..P2-8；三枚 patch 与 cover 已重出，门已重跑（§7）。
  精简稿 `From`：0001 `23ecef5bb65d`、0002 `a9b7fd107797`、0003 `5de9bd696e7a`（基座 `190437dbf`，三个 tree 与上机版逐一相同）。
- 基座：gregkh/usb `usb-testing` = `190437dbf86ed6ae20b8d57d45f9c559c49abfe9`
  （四文件 blob 与 v18 的 `ed33571be` 逐个一致，见 `BASELINE.tsv` / `PREP.md`）。
- 干净基线树：`/tmp/dwc3-v19-base`（`git -C /tmp/dwc3-v19-usb-testing worktree add
  --detach /tmp/dwc3-v19-base 190437dbf`，跑门后已 `git clean -fd` 清理回干净态）。
- 暂存/构建树（本次新建，可删）：`/tmp/dwc3-v19-fix-patchgen`（3 个连续 commit，patch 由此
  `git format-patch -v 19` 生成）、`/tmp/dwc3-v19-fix-build`（顺序 apply 后编译）。

## 1. 文件与内容

| 件 | 说明 |
|---|---|
| [v19-0000-cover-letter.patch](v19-0000-cover-letter.patch) | 正文 7 行：双口共用 D+/D- 的接线、role switch 分工和上机结果。变更说明、v18 链接和 AI 披露只在分隔线下列一次。 |
| `v19-0001-dt-bindings-usb-add-USB-HS-connector-mux.patch` | dt-bindings: usb: add USB HS connector mux（`usb-hs-mux.yaml` 141 行，**yaml 与上一版字节相同**（sha256 `8485b318...`，故 `0001-work/dt-binding-check.log` 沿用）；MAINTAINERS +6 按字母序） |
| `v19-0002-usb-roles-look-up-role-switches-attached-to-a-gr.patch` | usb: roles: look up role switches attached to a graph port（`class.c` +37：按 remote graph port 查 role switch；**只在 port 上已注册 switch 时采用（`!IS_ERR_OR_NULL(sw)`）**，否则返回 NULL 交回既有 connection 查找；commit message 改为准确描述，不再声称 existing lookups unchanged） |
| `v19-0003-usb-roles-add-USB-High-Speed-connector-multiplex.patch` | usb: roles: add USB High Speed connector multiplexer driver（`usb-hs-mux.c` 371 行 + Kconfig `select MULTIPLEXER` + MAINTAINERS `F:`；本版加 deselect 后先置 `active_port=-1`、probe 用 `usb_role_switch_get_role()` 同步 `ctrl_role`、初始 `mux_control_select(mux, 0)` 失败改返 `dev_err_probe`、`pick()` 首占优先注释） |
| `SEND.conf` | `SERIES_NAME=dwc3-v19-20261229`、`PATCH_VERSION=19`、To=Thinh，Cc=Greg/linux-usb/robh/krzk+dt/conor+dt/devicetree/linux-arm-msm/lkml/balbi/heikki（同 v18）；`PATCH_GLOB="v19-000[0-9]-*.patch"` |
| `BASELINE.tsv` | 四文件 pre-image blob sha（与 v18 BASELINE.tsv 逐个相同，实取验证）；注明 base=190437dbf 与 `--tree` 用法 |
| `SEND.sh` | shim：入口改为重组后的真路径 `kernel/upstream/scripts/send-gate.sh`；无参 dry-run / `--yes` 真发 |
| `PREP.md` | 备料阶段快照（顶部已标“历史快照，见 README”） |
| `SCHEMA-CONTRACT.md` | 契约（本次同步：required port@0/1/2 + 多余/重复由驱动 `-EINVAL`；`fwnode_get_parent(ep)` 草图与 API 区别；port reg = state，无 `mux-states`；P1-1 后的 lookup 语义与两个回归形状） |
| `0001-work/` / `0002-0003-work/` / `dts-work/` | 各 lane 证据 + 本次重跑的 build/checkpatch/msg-style 日志 |

### diffstat 实测（干净基线 190437dbf 上顺序 apply 0001→0002→0003，临时 index）

```
 .../devicetree/bindings/usb/usb-hs-mux.yaml        | 141 ++++++++
 MAINTAINERS                                        |   7 +
 drivers/usb/roles/Kconfig                          |   9 +
 drivers/usb/roles/Makefile                         |   1 +
 drivers/usb/roles/class.c                          |  37 ++
 drivers/usb/roles/usb-hs-mux.c                     | 371 +++++++++++++++++++++
 6 files changed, 566 insertions(+)
```

与三枚 patch 自带 diffstat 之和一致（147 + 37 + 1+9+1+371 = 566），且与 cover diffstat 逐行一致。

## 2. v19 vs v18 变更对照（Rob 5 条）

| # | v18 评审意见 | v19 落点 |
|---|---|---|
| 1 | `usb-controller` phandle "should be a port instead … insert a mux in the middle" | 删 `usb-controller`；mux 上游 `port@2` 连 controller HS endpoint，`port@0/1` 连两 connector（0001 + 0003 `fwnode_graph_get_remote_port_parent()`） |
| 2 | 不要新造类似 `mux-states` 的属性；endpoint 只放链路属性 | 删 `mux-state`；port 的 `reg` 即 mux state（video-mux 先例），endpoint 只留 `remote-endpoint`（0001 + 0002 按 remote port 查 + 0003 读 port `reg`）；**cover 已明写不加 `mux-states`**（P2-1：回信曾提 `mux-states`，与实际交付对齐） |
| 3 | `usb-role-switch` "Already has a type" | 删本地 `$ref: .../flag`，改用 `usb-drd.yaml#/properties/usb-role-switch`，并移到 mux 节点（0001 + 0002 改查 parent 标记 + 0003 按 port 注册 switch） |
| 4 | "You've duplicated everything from 'port@0'" | 两 connector port 共用一份 port schema（0001） |
| 5 | 硬件事实反问（mux 不属其它设备、无供电控制） | 回信 2026-12-29 已答（板级 2:1 开关、TLMM GPIO 29、未改 binding 前提）；本系列沿用该事实，不新增供电节点 |

## 3. v19 vs v18 变更对照（sashiko 13 条 = 1/3 五条 + 3/3 八条）

| 来源 | 级别 | 条目 | v19 落点 |
|---|---|---|---|
| 1/3 | Medium | custom usb-controller phandle instead of OF graph port | 0001 graph `port@2` + 0003 从 `port@2` endpoint 找 controller |
| 1/3 | Low | ports schema omits required port@0/port@1 | 0001 `required: port@0, port@1, port@2` |
| 1/3 | Low | custom mux-state endpoint property allows duplicate states | 0001 删 `mux-state`、改 port `reg`（天然互异）；0003 读 `reg` |
| 1/3 | Low | MAINTAINERS 条目顺序 | 0001 插在 `USB HID PID DRIVERS` 与 `USB INTEL XHCI ROLE MUX DRIVER` 之间（HID < HIGH < INTEL） |
| 1/3 | Low | Subject 多余词 "binding" | 0001 Subject 改为 `dt-bindings: usb: add USB HS connector mux` |
| 3/3 | Medium | `usb_hs_mux_set_role()` 吞 mux/controller 错误 | 0003 失败回滚 port/desired/active 并返回 `ret`；记录 `ctrl_role`，同 role 不重复调控制器回调（fix 轮：+ deselect 后 `active_port=-1`，回滚可恢复旧口） |
| 3/3 | Medium | `usb_hs_mux_cleanup()` 未把 controller 置回 NONE | 0003 cleanup 先注销两 switch，再在锁下 `ctrl_role != NONE` 时 `USB_ROLE_NONE`；unregister 在锁外（fix 轮：`ctrl_role` 由 probe 用 `usb_role_switch_get_role()` 同步，且仅在 probe 曾 ready 时重置） |
| 3/3 | Medium | probe 错误路径提前 `fwnode_handle_put()` | 0003 删 `err:` 释放循环，统一由 devm cleanup 先 unregister 后 put |
| 3/3 | Medium | probe 错误路径泄漏 endpoint fwnode | 0003 错误 `break` 路径 `fwnode_handle_put(ep)`，局部 `ctrl` 统一 `err:` 释放 |
| 3/3 | Low | 依赖隐藏的 `MULTIPLEXER` 而非 select | 0003 Kconfig 改 `select MULTIPLEXER`，删冗余 depends |
| 3/3 | Low | disabled controller 永久 defer | 0003 先 `fwnode_device_is_available(ctrl)`，disabled 返回 `-ENODEV`；缺 switch 时 `dev_err_probe(-EPROBE_DEFER)` |
| 3/3 | Low | unsigned `%d` 格式 | 0003 `mux_control_states()` 用 `%u` |
| 3/3 | Low | 死代码 | 0003 删空 `usb_hs_mux_remove()`、未读 drvdata、`errors` 计数器 |

## 4. 上机前的历史门禁读数（fix 轮，2026-12-29；精简稿见 §6）

### msg-style（整系列含 cover）—— GREEN，rc=0

```sh
python3 kernel/upstream/scripts/msg-style-check.py kernel/dwc3/usb/drafts/dwc3-v19-20261229/
```

原始读数（`0002-0003-work/msg-style.log`）：4 件全 OK，`VERDICT: GREEN`，rc=0
（cover 正文 16 行 / 最长 74 列 / 3 段；0001 8 行 / 70 列 / 2 段；0002 14 行 / 75 列 / 3 段；
0003 10 行 / 75 列 / 3 段）。无 RED、无 WARN。

### checkpatch（空目录口径，--no-tree --strict）—— 三枚 0E/0W/0C

```sh
perl /tmp/dwc3-v19-base/scripts/checkpatch.pl --no-tree --strict - < v19-000{1,2,3}-*.patch
```

原始读数（`0002-0003-work/checkpatch.log`）：0001 `0 errors, 0 warnings, 0 checks, 153 lines`；
0002 `0 errors, 0 warnings, 0 checks, 55 lines`；0003 `0 errors, 0 warnings, 0 checks, 395 lines`。

### apply 顺序（不改树）

- 单枚：0001 rc=0、0002 rc=0；0003 单枚 rc=1（仅 `MAINTAINERS:29006`，系列内依赖 0001 的条目，非基线漂移）。
- 临时 index 串接：`GIT_INDEX_FILE=/tmp/fix19.idx git -C /tmp/dwc3-v19-base read-tree HEAD`
  + 逐个 `git apply --cached` → 三枚全 rc=0，`git diff --cached --stat` = `6 files changed, 566 insertions(+)`；
  跑完 `/tmp/dwc3-v19-base` 仍 clean。

### 编译（W=1 drivers/usb/roles/）—— rc=0

`0002-0003-work/build.log`：`/tmp/dwc3-v19-fix-build`（190437dbf + 0001..0003 顺序 apply，未 commit）
上 `kbuild W=1 drivers/usb/roles/` rc=0：`CC class.o`、`CC usb-hs-mux.o`、`AR built-in.a`，
`grep -Ein "warning|error"` 无输出。`.config` 沿用上一轮（`CONFIG_USB_ROLE_SWITCH=y`、
`CONFIG_USB_HS_MUX=y`、`CONFIG_MULTIPLEXER=y`），`olddefconfig` + `prepare` rc=0。

### dt_binding_check —— 沿用上一版日志

0001 的 yaml 与上一版**字节相同**（sha256 `8485b31883457f80a779f105b8801f82cdd16898458f5f2bbf2ad56acb1fd258`，
141 行），因此 `0001-work/dt-binding-check.log`（`make ARCH=arm64 CHECK_DTBS=y
DT_SCHEMA_FILES=usb/usb-hs-mux.yaml dt_binding_check` rc=0，含负例）与 `dts-work/dtbs-check.log`
继续代表本版 yaml；本次未重跑（yaml 未变）。

### send-gate check（**仍未全绿，rc=1**）

```sh
bash kernel/upstream/scripts/send-gate.sh check \
  --series kernel/dwc3/usb/drafts/dwc3-v19-20261229 \
  --tree /tmp/dwc3-v19-base --base 190437dbf86ed6ae20b8d57d45f9c559c49abfe9
```

新 receipt：`device/reports/artifacts/send-gate/dwc3-v19-20261229-20261229T011349Z.txt`
（preflight receipt：`device/reports/artifacts/send-preflight/dwc3-v19-20261229-20261229T011349Z.txt`），
末尾 `VERDICT: FAIL` / `PREFLIGHT_FAIL`、rc=1。逐门读数：

| 门 | 读数 |
|---|---|
| G1 apply | cover 跳过；0001/0002/0003 累积全部 `[ok] applies clean on 190437dbf...`（第 1/2/3 枚）；末尾 `[warn] G1 外部 tree 回退后仍有 2 项未回退`（preflight 在 `--tree` 留下的两个新建文件，已 `git clean -fd` 清理，`/tmp/dwc3-v19-base` 现 clean） |
| G2 claim-check | 4/4 `RESULT: PASS (rc 0)` |
| G3 checkpatch --strict | cover 跳过；0001/0002/0003 三枚 `0 errors, 0 warnings, 0 checks`（153/55/395 行） |
| G5 msg-style | 4/4 绿（逐枚 `VERDICT: GREEN`） |
| G6 mail-sub-check | 列表订阅全 confirmed/not-needed |
| G8 send-rate | **FAIL（仍未解）**：`PACE family:dwc3：同系列族 dwc3-v18-20261216 已发过（2026-12-27T02:00:47Z）⇒ 两版间隔 ≥2 天` ⇒ `family:dwc3 PACE-BLOCKED`；`linux-usb` 窗口 1/2（其余 7 键 clear）。本次跑门时刻为 `2026-12-29T01:13Z`（UTC），距 02:00:47Z 还差 ~47 分钟 ⇒ 仍判红，未到窗口。 |
| G9 upstream-clean-check | WARN（不判红）：缺 narr-test-results/narr-rollback 等必填叙述项；未 `--clean-strict` |
| G10 cross-project-gate | **FAIL（环境，仍未解）**：`[FAIL] G10 找不到 cpg（跨项目门禁未安装/不在 PATH）⇒ 拒发` |
| G11 upstream-dup-check | WARN（rc=2 未判定：`no maintainer-tree mapping for touched paths`），不计入 verdict |

- 未用 `--no-cross-gate`、未用 `--override-reason`、未改 patch 绕门。
- 后续已恢复 `cpg`，`family:dwc3` 频率窗口已过，精简稿检查见 §6。
- 上一版 receipt（历史）：`...-20261229T004655Z.txt`（主）、`...T004631Z`、`...T004640Z`。

## 5. 上机实测（发送前必须如实）—— **已上机（2026-12-29）**

- **v19 形状已上机实测**（`kernel/usb/reports/dwc3-v19-hwtest-result-20261229.md` 与 `artifacts/dwc3-v19-hwtest-window-20261229/`）：
  - Phase A（机器可做项）：测试件 `fastboot boot` 零写盘起机 12.1 s；`/sys/class/mux/muxchip0`、三个 role-switch（`waiting_for_supplier=0`）、
    `gpio29 out low`、长边 device role `configured/g1/high-speed`、`PPM init 11 attempts`；panic/oops/BUG=0；
    QEMU `qemu-full-chain-smoke.sh` 4/4 PASS。
  - Phase B（物理交叉口窗口，用户动作，10:25–10:34 +0800）：
    - **C1 两口 device role**：长边基线 + 短边 `port1 [device]`/partner 在位/UDC `configured/g1/high-speed`（主机侧短边 NCM 枚举成功）；
    - **C2 两口 host role**：长边 `port0 [host]` → `usb 2-1: new SuperSpeed`（usb-storage `USB DISK 3.2`），
      短边 `port1 [host]` → `usb 1-1: new high-speed`（同样 usb-storage）；`xhci-hcd` 注册 4 次（每口各 2 次）；
    - **C3 GPIO29**：`out low → out high → out low → out high → out low → out high → out low`（随口翻转）；
    - **C7 同 role 换口不 reinit**（kprobe 13 个/142 命中/14 事件组）：3 次同 role 换口 + 3 次 device 拔出全为零 reinit（仅 `usb_hs_mux_set_role`
      + `mux_control_deselect/select_delay`）；32 次 reinit 命中全部落在 4 次真实 device↔host 角色切换（gadget_exit 4 / host_init 4 /
      host_exit 4 / gadget_init 4 / set_prtcap 8 / core_soft_reset 8，逐条可对账）；
    - boot_id 全程不变（`f4166eca-…`）；panic 0 / Oops 0 / BUG 0；WARNING 391 全为显示栈 vblank（测试件无显示栈，预期）；
    - 已 reboot 回生产槽 vk189（`7849ba13-…`，slot `_b`，pstore 空，device-lock free，`recovery.txt`）。
- [上机报告 §4B](../../../../usb/reports/dwc3-v19-hwtest-result-20261229.md)：cover 将 3 次换口未见 gadget 重新初始化或 DWC3 软复位限定在 device 模式；host 只报两口实测速率。
- 诚实边界：实板 DTS 改写与 dts-work 未决 5 条仍未做（不在本系列 patch 范围内）；短边 device 保持 ~13 s
  （略短于计划建议 ≥15 s）；短边 high-speed 枚举有 2 次重试后成功。
- 构建/检查级验证沿用前一版：`0002-0003-work/build.log`（W=1 `drivers/usb/roles/` rc=0）、`0001-work/dt-binding-check.log`
  （yaml 与上一版字节相同）、`dts-work/dtbs-check.log`。

## 6. 用户核对与投递

- [预检回执](../../../../../device/reports/artifacts/send-gate/dwc3-v19-20261229-20261229T031413Z.txt)：`PREFLIGHT_OK`，3/3 累积 apply，4/4 msg-style 绿，独立频率检查通过。G9 叙述提示及 G11 缺维护者树映射不阻断，未据此推断上游无重复工作。
- [本地核对单](../../../../../device/out/mail-20261229/APPROVAL-REQUEST.md)：指纹 `fc874e8237aa…`，To 1 / Cc 10。用户确认后通过 send-gate 发送一次；[投递记录](SENT.md)含逐封归档与回读结果。

## 7. fix 轮：P1-1 与 P2 逐条处置（2026-12-29）

| 编号 | 位置 | 处置 |
|---|---|---|
| **P1-1** | 0002 `class.c` | `usb_role_switch_at_endpoint()` 只接 `!IS_ERR_OR_NULL(sw)`；`ERR_PTR(-EPROBE_DEFER)` 视为该 port 无 switch，继续扫描/返回 NULL，交回 `device_connection_find_match()`/`fwnode_connection_find_match()`。commit message 改为准确描述（不再说 existing lookups unchanged），controller 端点 walk 的限制保持诚实。**静态论证**：mux 形状且 switch 未注册时，旧路径取 `remote_port_parent` = mux 节点（带 `usb-role-switch`）且该节点无 role switch 设备 ⇒ `usb_role_switch_match()` 返 `-EPROBE_DEFER`（deferral 保持）；connector→controller 直连形状（`imx8mp-evk.dts:672-685` `usb_con`/`typec_con_hs` ↔ `:916-935` `&usb_dwc3_0`，switch 由 `dwc3/drd.c:515-521` 注册在 controller 节点；`tegra234-p3740-0002+p3701-0008.dts:104-116,194-205` ↔ `phy/tegra/xusb.c:674-693`）旧路径命中 controller 节点上的 switch。 |
| P2-1 | cover | 正文加一句：port `reg` 即 mux state（照 video-mux 先例），因此不加 `mux-states` 属性；changelog 同步。未改成“已承诺 mux-states”。 |
| P2-2 | 0003 | `mux_control_deselect()` 后先 `mux->active_port = -1` 再 `mux_control_select()`；失败回滚看到 `active_port != old_active` 会重新 select 旧口。 |
| P2-3 | 0003 | probe 找到 `ctrl_sw` 后 `mux->ctrl_role = usb_role_switch_get_role(mux->ctrl_sw)`（本树 `drivers/usb/roles/class.c:102-129` 导出；dwc3 `dwc3_usb_role_switch_get()` 读回真实角色）；set_role 开头加注释说明锁序（`mux->lock` 把 mux 切换与控制器 role 变更配对；控制器回调只改 dr_mode；cleanup 的 unregister 在锁外）。另加 `was_ready` 门：只有 probe 曾 ready（真的接管过）才在 cleanup 把控制器设回 NONE，避免 P2-7 后的 probe 失败路径反改控制器状态。 |
| P2-4 | SCHEMA-CONTRACT.md | “exactly port@0/1/2” 改为 “required port@0/1/2；多余/重复/越界 reg 由驱动 `-EINVAL` 拒绝”。 |
| P2-5 | SCHEMA-CONTRACT.md / PREP.md | 草图改为 `fwnode_get_parent(ep)` 并注明 `fwnode_graph_get_port_parent()` 返回的是 port 的父**设备**节点（`drivers/base/property.c:1155-1175`）；PREP.md 顶部标为历史快照并指向本 README。 |
| P2-6 | 0003 | `usb_hs_mux_pick()` 加注释：“最早置非 NONE 的端口（最小 seq）占线”。 |
| P2-7 | 0003 | probe 初始 `mux_control_select(mux, 0)` 失败改为解锁 + `dev_err_probe(dev, ret, ...)`，不再 `ready=true` 返 0。 |
| P2-8 | 三枚 patch | 在 `/tmp/dwc3-v19-fix-patchgen`（以 `190437dbf` 为根）上把三枚做成连续 3 个 commit 后重新 `git format-patch -v 19`，`From` sha 与 `base-commit` 同链（旧版 0001 的 `From c7db7e39` 不在链上）。顺带：旧版 0001 缺文件尾 `-- \n2.53.0` 签名尾（`-- ` + 版本行），本版补齐；并删掉目录里上一轮残留的一枚旧 slug 重复 0001（`v19-0001-dt-bindings-usb-add-usb-hs-connector-mux.patch`，会导致 `PATCH_GLOB` 命中 5 件）。 |

## 8. 收尾（2026-12-29T01:2xZ）

- cover 正文去掉与尾部 `Changes in v19:` 重复的变更段（16 行 → 7 行）；整系列 `msg-style-check.py` 4/4 OK、`VERDICT: GREEN` rc=0。
- 重跑 `send-gate check`（cover 去重后，指纹对应现件）：receipt `device/reports/artifacts/send-gate/dwc3-v19-20261229-20261229T011719Z.txt`，仍为 rc=1：G10 缺 `cpg`（环境）+ G8 `family:dwc3` PACE-BLOCKED（窗口 ≥ 2026-12-29T02:00:47Z UTC）；其它门绿。跑后 `/tmp/dwc3-v19-base` 已 `git clean -fd` 回干净态。
- 当时状态：**备料完成、未上机、未发信、未 request/approve**。

## 9. 上机后收尾（2026-12-29T02:4xZ）

- Phase B 窗口证据已回收归档（`kernel/usb/reports/artifacts/dwc3-v19-hwtest-window-20261229/`），报告已追加 §4B；
  设备已回生产槽 vk189（slot `_b`、pstore 空、device-lock free）。
- 4 封正文共 443 → 226 词（不计标题、签署、变更说明、披露与 diff）。3 枚补丁的 `diff --git` 起至文件尾逐字节不变；保留签署，AI 披露每封一行。
