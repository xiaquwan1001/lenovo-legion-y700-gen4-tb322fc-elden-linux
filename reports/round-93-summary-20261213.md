# 第九十三轮一页读数（2026-12-13 16:00–18:0x：机判化 / phoc 三指下滑出件 / M8 v8 核实与修正 / G2 传感器路径）

> 派单 = `.pi/plans/2026-12-13-r93.md`（扁平单文件；三个 host worker 并行 + 主会话持设备 + 一个产出方之外的 reviewer）。
> 用户指令 = 「规划任务并派发」（16:00）。**零外发**（所有 `send-gate` 只 `check`）。
> 本轮中途网关重启（16:42）打死两条 lane，产物已落盘 ⇒ 用「只补完、不重做」的复活单补齐（L1/L2 均为复活单）。

## 0 数字结论

| lane | 产物 | 读数 |
|---|---|---|
| **L0 机判化（设备）** | `reports/t127-e3-r93-20261213.md`、`tools/uimdrag.c`、`out/t127-r93/` | E3 A/B 两极分明（A：`capabilities 4`/`keyboard yes`/input **8** ↔ B（停 `ydotool.service`）：`0`/`no`/**7**，A2 复原）；C5 全屏录屏 **1902×3038 / 132 帧 / 4.37 s**；**C6 区域录屏改机判 PASS**（`slurp` 190,303 254x356 ⇒ 成片 **762×1068**）；区域截图 `grim -g` ⇒ **765×1219** PNG；新件 `/usr/local/bin/uimdrag`（aarch64 静态） |
| **L1 M8 v8 + 日历** | `patches/upstream/m8-mdss-v8-20261213/`、`reports/upstream-r93-20261213.md` | **r92 §2.2 形态结构性发不出去**（3 形态矩阵：字面 meta 红 / 只删 min-max 数据层 `is too long` / v7 形态绿）⇒ 改 **v7 形态**（`mdss-common.yaml` `minItems: 1` + 两条通用 description，平台不再覆盖 `resets`）；四枚 = `4 files, 8+/6−`；`send-gate check` **VERDICT: OK**（仅 send-rate `family:m8-mdss PACE-BLOCKED`，非发送日）；**最早可行发信日 2026-12-18 UTC** |
| **L2 phoc 三指下滑** | `patches-userland/phoc-touch-swipe-20261213/`、`reports/phoc-touch-swipe-20261213.md` | 补丁 `23ae9b72…bc0b6` / **559+/4 files** / 干净树 apply rc=0；x86_64 `84da1820…` ＋ aarch64 `7f0bc336…` **两架构都出 ELF**，`nm` 见 `phoc_gesture_touch_swipe_new`=1；**未上机**（部署 = divert+hold+一次 `restart greetd`） |
| **L3 G2 传感器** | `reports/sensors-path-r93-20261213.md` | cell 镜像 211 文件里 **sensors HAL = 0**（`/vendor/bin/hw` 11 件 0 命中、`/vendor/lib64` 128 项 0 命中、VINTF 0 份、init 0 份）⇒ 宿主桩**单独翻不了** `devInitCheck: -19`；落点 = 镜像 fork 3 件、**不动 super**；探针（半天）先行 |
| **L4 独立复核** | `reports/review-r93-20261213.md` | **PASS 14 / FAIL 1 / 未证实 4**；唯一 FAIL = L3 报告「内容命中 18 个文件」现查 **17**（其自身清单也只有 17 行）⇒ 已按 Finding 订正 L3 报告（结论不变）；三条**判据自证**（PNG 尺寸改宽、补丁 context 改坏、yaml 塞 `maxItems`）全部变红 ⇒ 门有判别力 |

## 1 本轮抓到的四个实质缺陷（都不是文档问题）

1. **v8 的 binding 形态不可实现**（L1）：`mdss-common.yaml` 的 `items:` 列表同时是数量上限，`$ref` 是 AND 语义 ⇒「父零 diff」与「sm8750 两条 reset」不可兼得。三条对照读数
   `out/upstream-r93/{dt-binding-check.t1-raw.log,dt-validate-altA-vs-pure-parent.log,dt-validate-v7form-positive-control.log}`。
2. **`dt_binding_check` 的 rc 一直是假绿**（L1）：内核 `Documentation/devicetree/bindings/Makefile:45-48` 带 `|| true` ⇒ 今后 dt 门**按诊断文本判**，
   v7 README 里「rc=0 ×2」这条历史读数同样不可信。
3. **phosh 的截图 D-Bus 会在同一会话内静默失效**（L0）：`Screenshot/ScreenshotArea` 五次调用全 `(false,'')` 无日志，同刻 `grim`/`wf-recorder` 正常；
   源码级判读 = `src/screenshot-manager.c` 的 `self->frames` 卡死且无失败清理 ⇒ **r92 的 C3 PASS 现态改判 FAIL**，QS 磁贴（C1）/截图键（C4）在卡死解除前必然无效 ⇒ `PITFALLS #919`。
4. **`reports-orphan-check.py` 的反作弊连坐 bug**：一条合规多指针行（同行点 4 篇）被自己数成 4 次「同用途句」⇒ 整行作废、报告恒挂孤儿。
   已改成按「行」计数，`--selftest` **15/15**、门现 **1526/1526 有指针 / 孤儿 0**。

## 2 v8 门读数（内容门全绿，只差发送日）

```
G1 apply (lts-74 @06781135f, clean→clean)   0001=0 0002=0 0003=0（cover 无 diff 体，preflight 本就跳过）
G2 patch-claim-check                        4 枚全 0
G3 checkpatch --strict --no-tree            0001 0E/0W/0C(20) / 0002 0E/0W/0C(16) / 0003 0E/0W/0C(9)
G5 msg-style                                cover/0001/0002/0003 全 GREEN（3/3 原 RED「段落 4>3」，收口时两段并一段，diff 未动）
G6 mail-sub                                 全 confirmed / not-needed
dt-doc-validate mdss-common                 rc=0（0 字节输出）        ← 阴性对照 = 塞 maxItems 必红
dt-doc-validate qcom,sm8750-mdss            rc=0（0 字节输出）
dt-validate 数据层 sm8750/sm8550/sm8650     三份 example 均无 resets 报错（回归对照绿）
dt-validate 对照（3 条 reset）              is too long（仍然封顶 2）
dt-validate 对照（未改父 schema）           is too long（证明这次改父 schema 是必要的）
G8 send-rate(12-13 真实 now)                family:m8-mdss PACE-BLOCKED（v7 12-12 实发，间隔 ≥2 天）⇒ 当日重跑
VERDICT: OK（全部门绿，可进入 SEND 流程）
```

四枚 sha256：cover `a08695d6…ddf6` / 1/3 `d788416b…8f5b` / 2/3 `b18c4de8…803f` / 3/3 `8fd21868…e2bee`。
最早发信日 = **2026-12-18 UTC**（12-19..12-22 分别被 ping-01 / aw88461 v2 / dts v13 / q6apm 占键）。

## 3 四封外发备料（只读预跑，**当日必须重跑**）

| 日 | 件 | 预跑读数 |
|---|---|---|
| 12-14 | ping-03 camss | `rate --check` rc=0（7 键 clear）；日级 `gate.sh` rc=0 |
| 12-15 | wcn7861-bt-v5（**已放行**） | `rate` rc=0（9 键，`linux-bluetooth@` 窗口 1/2）；`send-gate check` **PREFLIGHT_OK**；件自带 `gate.sh` **GATE PASS** |
| 12-16 | ping-04 dwc3 v17 | `rate` rc=0（8 键 clear）；日级 `gate.sh` rc=0 |
| 12-17 | ping-08 pstore（末封） | `rate` rc=0（8 键 clear）；**该封不在日级 gate 的 `DRAFT_NAMES`** ⇒ 当日须补 `mail-sub-check --verify linux-fsdevel@` |

## 4 设备收工态

- `ydotool.service` = active、`ydotoold` ×1；`/proc/bus/input/devices` = 8；`dpkg -V phosh phoc phosh-osk-stevia` 无输出；
  `force-adaptive` = 4 项（`su -l` 口径读，`PITFALLS #918`）；测试 mp4 已从设备删除；唯一新增目录 `~/Pictures/Screenshots/`（空）。
- 清掉 r92 遗留僵尸：`/tmp/vtouch` 两个读 FIFO 的 `sh`、`/tmp/t133-taprun.sh` + defunct `pms-debug`、`/tmp/vt-fifo`。
- **未做**（需设备窗/人）：phoc 三指下滑部署 + C7/C8 真手指；C1 磁贴点击；phosh 截图卡死的解除（重启会话）；
  E3 的「B 段前后采 `OSK0.Visible`」一条。

## 5 指针

- L0：`reports/t127-e3-r93-20261213.md`、`tools/uimdrag.c`、`out/t127-r93/{full-132f.mp4,area-762x1068.mp4,region-shot-765x1219.png}`
- L1：`reports/upstream-r93-20261213.md`、`patches/upstream/m8-mdss-v8-20261213/`、`out/upstream-r93/v8b/`
- L2：`reports/phoc-touch-swipe-20261213.md`、`patches-userland/phoc-touch-swipe-20261213/`
- L3：`reports/sensors-path-r93-20261213.md`、`out/sensors-r93/`
- L4：`reports/review-r93-20261213.md`
- 新 PITFALLS：#917（`pkill -x ydotoold` 被 user unit 拉起）、#918（root 读 gsettings 得空 dconf）、#919（phosh 截图 D-Bus 静默失效）
