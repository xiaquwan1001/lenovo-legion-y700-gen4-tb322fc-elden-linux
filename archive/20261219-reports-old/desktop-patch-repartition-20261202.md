# T88-P4 本地补丁分流台账（2026-12-02）

> 性质：纯文档/台账。未 commit、未动 TASKS/INDEX/PITFALLS、未 ssh 设备、未删任何补丁目录。
> 范围 = 桌面栈本地偏离件（patches-userland/**、patches/ 内 phoc-*、tools/、packaging/、systemd unit 源）+ 非桌面栈件的归口行。
> 机器可读台账 = `out/patch-repartition/desktop-stack.tsv`（一行一件，tab 分隔，54 行）。
> 依据输入 = `TASKS/next/T88.md`（§2/§4/§5）、`archive/20261219-reports-old/desktop-stack-baseline-migration-20261202.md`（P2 丢补丁表 + P4 三选一）、
> `archive/20261219-reports-old/device-desktop-stack-deviations-20261202.md`（偏离全表）、`archive/20261219-reports-old/forky-baseline-claim-audit-20261202.md`（现态复核）、
> `archive/20261219-reports-old/forky-vs-minimal-install-diff-20261202.md`（丢失能力 10 条，§8.1）、patches-userland/ 各目录 README。

## 0. 三行数字

- **总件数 = 54**（`wc -l out/patch-repartition/desktop-stack.tsv`；行 = 台账条目，非磁盘文件数）
- **各处置类计数**：still-needed-local **11** ／ resend-upstream **13**（其中 in-flight 随上游 MR 等 4 条单列）／ in-flight **4** ／
  already-upstream-drop **1**（gmobile，等发版）／ obsolete-drop **17** ／ obsolete 待上机验证 **1**（osk-versiongate）／
  非桌面栈归口 **6** ／ 上游备料工作面 **1**
- **不可核计数 = 7**：#14（versiongate 必要性需上机行为验证）、#36–38（iio-sensor-proxy 上游 v3.9 tag 状态未核——设备仍在跑自编 `3.9-3elden`，属运行路径内）、#41–42（Alpine aports 现行版未核）、#48（a11y drop-in 在 alternatives alias 路径下是否仍被加载，需上机）

## 1. 结论一句话

**forky 化后桌面栈运行路径上只剩三组本地偏离**：① gmobile elden 面板数据（上游已收、等发版）；
② iio-sensor-proxy 自编 3.9-3elden（唯一幸存 -elden 包）；③ 设备工具白名单（/usr/local 133 件 + systemd user 层 11 件，非补丁）。
其余 20 项自编补丁全部下机（audit §1.3-d strings 全 0 命中）；其中 **still-needed-local 11 件应按 P4 口径重打成 `packaging/elden-userland` 的 deb/divert**，
**resend-upstream 13 件 + in-flight 4 件等上游发信解冻（T88 §3 决策 4）后投递**。

## 2. 核对环境（父代理重跑 grep 的载体）

本地源码树（build/ 未全清，本轮又补拉了三个 shallow tag）：

| 组件 | 本地树 | 可核版本 |
|---|---|---|
| phoc | `build/phoc-baseline-20261129`（本轮 fetch 了 tag `v0.59.0` = `7a478582`） | v0.59.0 全量 grep |
| phosh | `build/verify-upstream/phosh`（本轮 shallow fetch tag） | v0.59.0 |
| pms | `build/verify-upstream/pms`（同上，repo = World/Phosh/phosh-mobile-settings） | v0.59.0 |
| stevia | `build/sync-stevia-20261129`（原在，本轮 fetch 了 `up-main` 分支与 MR !344 head） | v0.59.0 / main / !344 |
| gmobile | `build/sync-gmobile-20261129`（原在；本轮 fetch 了 `origin main` → FETCH_HEAD） | v0.7.5 / main |

关键复跑命令（每条都在本轮实际跑过，原始结果写在 TSV 第 4/5 列）：

```sh
# phoc：honor-any-mode 未修（v0.59.0:1946 仍判 preferred）
git -C build/phoc-baseline-20261129 grep -n 'state.mode->preferred' v0.59.0 -- src/output.c
# phoc：input-popup / edge-swipe / syncobj / 拖拽补偿 全部 = 0
git -C build/phoc-baseline-20261129 grep -c input_popup v0.59.0 -- src        # 0
git -C build/phoc-baseline-20261129 grep -c edge_swipe  v0.59.0 -- src        # 0
git -C build/phoc-baseline-20261129 grep -c syncobj     v0.59.0 -- src        # 0
git -C build/phoc-baseline-20261129 grep -icE 'drag.*offset|compensat' v0.59.0 -- src   # 0
# phoc !828 仍 open：
git ls-remote https://gitlab.gnome.org/World/Phosh/phoc.git refs/merge-requests/828/head   # 3e432b38…
# phosh：reclaim / mobile-friendly 逐应用标记 / scale 吸附 均不在 v0.59.0
git -C build/verify-upstream/phosh grep -c 'g_bus_watch_name' v0.59.0 -- src/rotation-manager.c   # 0
git -C build/verify-upstream/phosh grep -niE 'mobile.friendly' v0.59.0 -- src    # 只有 app-grid.c:269 过滤器
git -C build/verify-upstream/phosh grep -n 'logical_monitor->scale' v0.59.0 -- src/monitor-manager.c  # :522 直报，无吸附
# pms：无 Apps 面板
git -C build/verify-upstream/pms ls-tree v0.59.0 --name-only src/ | grep -i apps   # 只有 ms-hidden-apps-dialog / ms-application
# stevia：方向键/菜单键/BACKSPACE_VIA_IM/composes_by_itself/zh_CN 全部 = 0；pipe 空输出 bug 在
git -C build/sync-stevia-20261129 show v0.59.0:src/layouts/terminal.json | grep -cE '"(Left|Up|Right|Down|Home|End)"'  # 0
git -C build/sync-stevia-20261129 grep -c 'btn_layout_menu' v0.59.0            # 0
git -C build/sync-stevia-20261129 grep -c 'BACKSPACE_VIA_IM' v0.59.0 -- src    # 0
git -C build/sync-stevia-20261129 grep -c composes_by_itself v0.59.0 -- src    # 0
git -C build/sync-stevia-20261129 show v0.59.0:po/LINGUAS | grep -c zh_CN      # 0
git -C build/sync-stevia-20261129 show v0.59.0:src/completers/pos-completer-pipe.c | grep -n 'stdout_buf\['  # :315 仍越界读
# stevia !344（keypad backspace）仍 open、未进 main：
git -C build/sync-stevia-20261129 ls-remote origin refs/merge-requests/344/head   # 32d3f31…
git -C build/sync-stevia-20261129 grep -n 'KEY_BACKSPACE' up-main -- src/pos-keypad.c  # :109 仍在
# gmobile：v0.7.5 无 Lenovo；上游 main 已收（!131 merged，未发版）
git -C build/sync-gmobile-20261129 grep -ci elden v0.7.5 -- data               # 0（data/devices/display-panels/ 40 个面板）
git -C build/sync-gmobile-20261129 grep -il elden FETCH_HEAD -- data           # data/devices/display-panels/lenovo,elden.json
```

## 3. 与既有报告的两处勘误（本轮核对发现，未代改 SSOT）

1. **T88 §2「phosh-reclaim 0002 对应上游 !2005」映射有误**：!2005 = 我方 MR「monitor: Keep power save state consistent
   when output power setup fails」（`archive/20261219-reports-old/phosh2005-review-reply-20261201.md` 头行原文）；reclaim 0002 是独立的
   rotation-manager 系列，**从未投递**。台账行 4 与行 6/7 已分开。
2. **deviations §6「`pipe` 只在 0.59 树被我方补丁认」被 audit §1.3-e 反证**：stock stevia 0.59 自带 pipe completer 与
   `Completers.Pipe.command` 键；我方补丁补的是**完成条可见性**（`completer_composes_by_itself` 名字表，TSV 行 27）与
   空输出越界（行 28），不是 pipe 后端本身。

## 4. 处置类口径与代表行

- **still-needed-local（11）**：真机需要、上游没有，且属行为件——stevia layout/rime 7 件（行 21–27）、iio 3 件（行 36–38）、
  phosh scale 吸附（行 2，同时具备 resend 价值）。重落形态 = P4 口径的 deb/divert 进 `packaging/elden-userland`，不再散装 /usr/local。
- **resend-upstream（13）**：补丁本体正确、上游可收——phoc honor-any-mode（行 1）、ime-popup ×3（行 15–17）、edge-swipe（行 12）、
  syncobj（行 20）、phosh reclaim 0002/0003（行 4/5）、appmenu 0001（行 8）、pms apps-panel（行 34）、
  stevia pipe-empty-stdout（行 28）、zh_CN po（行 29）+ in-flight 4 件归入此列总账。
- **in-flight（4）**：!2005 本体 + 应答（行 6/7）、phoc !828（行 11）、stevia !344（行 31）——等上游动作，T88 §3 决策 4 发信冻结解除后跟进。
- **already-upstream-drop（1）**：gmobile elden 面板（行 33）——上游 main 已收（!131），**等下一个 gmobile 发版**即可撤；
  期间是 lost-capabilities #1 唯一纯数据丢失（圆角/挖孔几何回落默认，用户可见影响未测）。
- **obsolete-drop（17）**：0.46/0.55 时代件、无效首版、诊断件、重复实现、编环境 delta、工具链——逐行理由见 TSV。
- **obsolete 待验（1）**：phoc osk-versiongate（行 14）——官方栈同版本后门的前提消失，但需一次上机行为验证再定。
- **非桌面栈（6）+ 工作面（1）**：G2/相机、T85 xdg-nav、内核 M 系列、设备工具白名单（packaging/elden-userland 等）。

## 5. 丢失能力 10 条 ↔ 台账行对照（forky-vs-minimal §8.1 全覆盖）

| lost-# | 台账行 | 处置后状态 |
|---|---|---|
| 1 gmobile elden 面板 | 33 | 等发版（already-upstream-drop） |
| 2 IME popup | 15–17 | resend-upstream（#77 MR 备料齐） |
| 3 应用网格长按菜单 | 8/9 | 0001 resend；0002 按方案放弃 |
| 4 旋转 reclaim | 4/5 | resend-upstream |
| 5 report-supported-scale | 2 | resend-upstream（兼本机重打） |
| 6 stevia 中文布局/Rime/po | 21–29 | 7 件本机重打 + 2 件 resend |
| 7 OSK 按键震动 | 39（旧 0.46 件） | 改由 stevia 侧重落（上游 0.59 已有 trigger_feedback 框架） |
| 8 返回手势 | 12 | resend-upstream（lisgd 用户态替代在役） |
| 9 手势 !828 回移 | 11 | in-flight |
| 10 honor-any-mode | 1 | resend-upstream |
| 11 pms Apps 面板 | 34 | resend-upstream + rebase 0.59 |
| 12 osk-versiongate | 14 | 待上机验证后 obsolete |

## 6. 边界与残余

- 本轮**只读 + 两次本地 git fetch**（gmobile main、phoc/phosh/pms/stevia tag、stevia MR ref）；未 ssh 设备、未跑 adb、未 commit。
- 设备侧现态全部引自 12-02 audit/diff 两份只读复核报告，本轮未二次上机验证。
- 「重打为 deb/divert」「发信投递」两个动作均需父代理按 T88 §3 决策 4（上游发信冻结）与逐次批准口径放行，本台账不预执行。
