# 第五十轮（2026-12-08）PLAN —— 追上一轮暴露的三处缺口：ATL GL 判据噪声 · jsoncpp 缺口 · limbus hosts 内容面（+ 常设通信 lane）

> 上一轮（第四十九轮）四 lane 各自留下**一条可自主推进的下一步**，本轮就做这三条 + 通信 lane。
> A/B 主机侧；C **只读设备**（整笔持锁）；D 只读。零外发。

## lane 表

| lane | 目标 | 执行者 | 写面 | gate |
|---|---|---|---|---|
| **A** | **ATL GL 判据噪声单点修**：真因两条 —— ① `ng` 正则里的 `glGetError` **是 `eglGetError` 的子串**（`eglGetError: 12288`=EGL_SUCCESS 被当 GL 失败）；② `gdk_gl_context_make_current\(\) failed` 连 **GSK 自打**的行一起数。改 `scripts/atl-run.sh` + `scripts/atl-sandbox.sh`（**两份同步**），加自检用例（NEG：`eglGetError: 12288` / GSK 自打行 ⇒ 不算 gl；POS：`GLESv2`/`glGetError` 真失败仍算），再用默认前缀复跑受影响 + 对照 APK 出前后读数 | L1 worker（`custom.ustc-pool/ustc-glm`） | `scripts/atl-run.sh`、`scripts/atl-sandbox.sh`、`reports/atl-gl-noise-r50-20261208.md`、`out/atl-gl-noise-r50-20261208/` | `gate.sh --lane a` |
| **B** | **jsoncpp 缺口可行性**（lanes B/r49 的 Top-1 新缺口，20 枚 `Json::*`）：先判三条路（ATL wrap 表补 / 前缀补 jsoncpp 库并导出符号 / APK 内自供核查），落地**成本最低且不污染系统**的一条，复跑 oculus 两枚看 stage 是否前进；阴性口径 = 若前进不了，必须给出「卡在哪一层」的命令级证据 | L1 worker（`custom.ustc-pool/ustc-glm`） | `patches-userland/atl-jsoncpp-20261208/`（如需）、`scripts/`（如需）、`reports/atl-jsoncpp-r50-20261208.md`、`out/atl-jsoncpp-r50-20261208/` | `gate.sh --lane b` |
| **C** | **limbus `/system/etc/hosts` 内容面**：r49 lane a 留的最后一条免重建面 —— 只读取证比对 cell `/system/etc/hosts` 与镜像/原版是否逐字节相同（cell 未起则从 droidloom image 只读挂载比），判「是否被改」；**零写盘、零 launch** | L1 worker（`custom.ustc-pool/ustc-glm`） | `reports/limbus-hosts-r50-20261208.md`、`out/limbus-hosts-r50-20261208/` | `gate.sh --lane c` |
| **D** | 常设通信 lane（D10）：窗口起点 `2026-12-07T10:38:31Z`；**加一项** = r49 的 3 条 Medium 判读（只登记处置，不改代码） | L1 `mail-io` | `reports/comm-lane-r50-20261208.md` | `gate.sh --lane d` |

## 判据

- **A**：① `scripts/atl-run.sh` 与 `scripts/atl-sandbox.sh` 的 GL 正则**同步**（同一用例集）；② 自检含 ≥2 条 NEG + ≥1 条 POS（`--self-test` 读数照抄）；③ 默认前缀复跑至少 `sample_sdl2_app`、`Moonlight.V+.12.14.18`、`sample_unity_app`、`oculus_vr_gl2tri3dOXR` 四枚，sdl2/Moonlight 归 `ran_ok`，unity 仍 `vulkan`、oculus 仍 `native_symbol`（防「把真失败洗掉」）；④ 报告给改前/改后同一命令的对照。
- **B**：① 三条路的成本/风险各一行；② 落地件在盘（补丁目录或脚本），并有回退一行；③ `scripts/atl-wrap-repro.sh --check` 缺项数改前/改后同命令对照；④ oculus 两枚改前/改后 stage（前进或明确阴性 + 卡点证据）。
- **C**：① 报告给出 `hosts` 两侧 sha256 + 逐字节/差异行数；② 明写「零写盘、未 launch」；③ 若走 image 只读挂载，给挂载命令与卸载证据。
- **D**：同 r49 口径（窗口、INBOX 计数、圆桌逐条、bot-review rc 与计数、零外发声明）+ 3 条 Medium 的判读结论各一行。

## 边界

- A/B 不改 ATL 源树（只改仓内夹具脚本 / 前缀副本）；不碰 `~/.local/atl-20261204`、`atl-wrap-20261205` 基线前缀的既有文件（要改就新建前缀）。
- C 只读；设备整笔持锁 `scripts/device-lock.sh -w 600`；`adb` 一律带 `-s`。
- 一律不碰 `TASKS/NEXT.md`/`INDEX.md`/`G2.md`（L0 收口时统一写）；`TASKS/next/` 各卡只许追加 ★ 节。
- 外部命令 `timeout -k`；下载/gh 走默认代理；`bot-review-check.py` 传 `--sent-mids "$(mktemp)"`（r49 教训）。

## 收尾（L0）

`bash gate.sh --all` rc=0 → `reports-index.py` → `docs-health --brief` → `check-doctor.sh` FAIL=0（WARN 逐条归类）→ session 文件 → commit。
