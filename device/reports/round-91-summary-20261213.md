# 第九十一轮一页读数（2026-12-13，分栏键盘 v3 + 四方向推进 + 独立复核）

> 派单 = `.pi/plans/2026-12-13-r91.md`（扁平单文件；按 2026-12-13 新规不设 per-plan gate.sh）。
> 用户指令：① 分栏键盘「横屏空格没文字 icon / 可读性差 / 竖屏没错落」；② 各方向推进；③ 子代理复核交单独 reviewer；④ 至少一个子代理出触屏功能草案。

## 0 数字结论

| lane | 产物 | 读数 |
|---|---|---|
| **L0 键盘 v3（设备）** | `reports/stevia-split-kbd-v3-20261213.md`、`patches-userland/stevia-split-kbd-20261213/0002-*.patch`、`out/stevia-split-v3/` | 横屏两枚空格 **空格/空格**（装 `.mo` 后）、q 行 1–0 hint、字号 134%；竖屏 split **u=48（9.0 mm）**、`g=4/m=8`、a 行错落 12 px、中线最窄 78 px（直行 102）；横屏 `u=53`（直行留白 414 / a 行 361）；语义 `abq v v` PASS；设备 sha `fc67b798…8439` |
| **L1 触屏功能草案** | `reports/touch-feature-proposal-r91-20261213.md`、`TASKS/next/T132.md` | 全屏/区域截图**现成**（phosh D-Bus + QS 插件已在 elden8 deb；缺 `slurp`）；三指下滑**手势类不存在**，正解 = phoc 新增 `PhocGestureTouchSwipe`，过渡 = lisgd 3 指；录屏**零现成件**，首版 daemon + 磁贴；50 处 file:line |
| **L2 上游备料** | `reports/upstream-r91-20261213.md`、`out/upstream-r91/` | 12-14 camss ping-03 = 门禁（仅 D4 guard 需当日 refresh）；12-15 WCN7861 v5 = 全绿等 approve；12-20 aw88461 v2 = 只差间隔层（当日复跑）；M8 新发现 sashiko [Low]×2 未修；M11 17.75 d / M2 13.74 d |
| **L3 G2 镜像 Step 0** | `reports/droidloom-vendor-repack-r91-20261213.md`、`patches-userland/droidloom-vendor-probe-20261213/` | 61/64 两代离线重打包 **PASS**：added=1/removed=0/changed=0、`e2fsck -fn` clean、211 件 sha/mode/uid/gid/size 全等；supervisor 只查非 sparse + ext4 magic ⇒ P1-b 可行；新风险 = 上游升级会静默回退本地重打 |
| **L4 G3 重建方案** | `reports/g3-x86-rebuild-r91-20261213.md`、`out/g3-r91/rebuild-plan.sh` | 拆 G3-A（原生 Steam）与 G3-B（box64/Wine）；box64 优于 FEX（无 SVE、FEX 多一层 rootfs、PoC 已出过窗口）；主机侧 box64/wine/FEX/proton/qemu-aarch64-static **全 MISSING**；`--self-test` PASS |
| **L5 独立复核** | `reports/review-r91-20261213.md` | 首轮 PASS 35 / FAIL 4 / 未证实 3；四条 FAIL 逐条修复（报告落盘、SHA256SUMS、`.mo` 装后空格 OCR、L1 keybinding 事实、README 指针）⇒ 复跑 PASS 3 + 指针已修（`README.md:4` 现指 v3 报告）；L0-9 OCR = 空格/空格，对照装前 = space/space |

## 1 收口读数

- `check-doctor` = **FAIL=0 / WARN=2**（墙钟 14.5 s；WARN 为存量 perf/skip 类）。
- `reports-orphan-check --check` = **孤儿 0 篇**（6 篇新报告已在 `TASKS/README.md` 指针区各给一行 ≤4 名）。
- `reports/README.md` 已重新生成（1518 篇 / 391 组）。
- `out/droidloom-r91{,-64}` 大件已清（2.1 G + 1.1 G → 132 K×2），保留 sha/tsv/脚本。
- 零外发；设备只读 + L0 自身部署/出帧；设备已在横屏（Transform 270），OSK 为 v3。

## 2 发现 / 交下一轮

1. **CALENDAR 漂移（L2）**：`out/mail-20261209/CALENDAR.tsv` 缺 12-20（aw88461 v2）/12-21（dts v13）数据行；12-23 行已作废；H16/B25 末注仍写「5 封含 12-18 ping-07」而该行已 CANCELLED（实剩 4 封）。下一轮补行 + 订正计数，不改本轮已写读数。
2. **发送入口名漂移（L2）**：`scripts/send-rate.sh` 不存在（实件 `scripts/send/rate.py`）；`send-gate.sh check` 对**回复型** ping 报「缺 SEND.conf」（rc=2，非回归）。
3. **M8 sashiko 评审未覆盖（L2）**：`<sashiko-outbox-265059>`（12-12T05:14:34Z）对 v7 1/3 提 [Low]×2，仓内零报告；下一轮落判读/决定 v8。
4. **L1 P0 动作待授权**：开 `screenshot-quick-setting` 插件（零装包）+ 装 `slurp`（写设备）、装 `wf-recorder` 做录屏 daemon —— 均需用户一句放行。
5. **竖屏触摸语义未真点**：`device-ctl tap` 只标定 Transform 270；竖屏落点需先跑 `scripts/touch-calib.sh --run`。

## 3 指针

- L0：`reports/stevia-split-kbd-v3-20261213.md`、`out/stevia-split-v3/{land_v3_zh,port_v3_zh,land_v3c}.png`
- L1：`reports/touch-feature-proposal-r91-20261213.md`、`TASKS/next/T132.md`
- L2：`reports/upstream-r91-20261213.md`、`out/upstream-r91/`
- L3：`reports/droidloom-vendor-repack-r91-20261213.md`、`patches-userland/droidloom-vendor-probe-20261213/probe.sh`
- L4：`reports/g3-x86-rebuild-r91-20261213.md`、`out/g3-r91/rebuild-plan.sh`
- L5：`reports/review-r91-20261213.md`（§0 首轮矩阵 + §2 复跑）
