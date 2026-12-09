# LANE-d 回执（第六十九轮，2026-12-09）

## 1. 结论

- **推荐 = 放弃（R-d）**：droidloom 上 limbus 不再投过关实验；limbus 归 Steam/Proton（用户在跑）+ stock Android 两个场景。
- **明确不做 = R-a 重建 image 的 identity/props 面**（无 AOSP 树 + 无构建环境 + 用户 11-28 已出列 + 6 键同改曾有 PM 不可解析副作用 + 可读属性键已逐键阴性）。
- R-b（cell mount 残 31 条）/ R-c（GMS/PI 面）同判**不做**，各留复启条件；四条路线表见报告 §2。
- **新增实测（本轮）**：limbus `classes2.dex` 定义 Play Core Integrity 客户端 **94 类 / 225 method 引用**；`classes.dex` 引用 7 个方法，调用点 = `com.google.firebase.auth.internal.{zzb,zze}` ⇒ **PI 是 Firebase Auth 自带依赖，不是 AppSealing**；`.so` 明文 `safetynet|attest|integrity|widevine` 命中 **0**。
- G2 C2 取证面已到命令级（G1–G10，三层：主机静态 / 设备只读 / 需装包），droidloom cell 现状**全部写「待 lane e 读数」占位**，零臆测数值。

## 2. 产物路径

| 产物 | 说明 |
|---|---|
| `reports/limbus-verdict-r69-20261209.md` | 产出 A：4 条路线（代价/判据/推翻条件/风险）+ 推荐 + 不做 + 5 条 HUMAN 候选 |
| `reports/limbus-g2-integrity-r69-20261209.md` | 产出 B：PI/SafetyNet/Widevine/key-attestation 判定链 + 命令清单 + 判定表 + 待设备占位表 |
| `out/limbus-r69/dex-scan.py` | dex 类型/方法/字段前缀统计（修正版 string_data 解析） |
| `out/limbus-r69/dex-caller-xref.py` | 找「谁 invoke 了某包前缀的方法」 |
| `out/limbus-r69/E1-E3-evidence.txt` | 本轮全部实测原文（命令 + 输出，含 SPIC sha256） |

## 3. 关键数字（每条都能指回命令或文件）

| 数 | 值 | 指针 |
|---|---|---|
| PI 客户端类（classes2.dex 定义） | **94**；method 引用 **225**，field **178** | `out/limbus-r69/E1-E3-evidence.txt` E1a |
| classes.dex 里 PI 方法引用 / 定义 | **7 / 0** | 同上 |
| 调用点 | `firebase/auth/internal/zzb`（`IntegrityManagerFactory.create`、`IntegrityTokenResponse.token`×2）、`zze`（`requestIntegrityToken` + Builder 4 方法） | 同上 E1b |
| `.so` 明文 PI/SafetyNet/Widevine 字面 | **0**（firebase 仅 2 条 crashlytics 路径） | 同上 E2；`20-strings-ascii.txt:5204-5205` |
| SPIC 取证件 | 11 219 447 B，`a9b0036e…3e471` | 同上 E3 |
| 既有免重编路 / mounts 切片 | 免重编 **0**；mounts 92→31 仍 +87 ms 杀 | r49 §①-3；`TASKS/next/T57.md` r1 段 |
| 既有 PI/Widevine 上限 | `deviceRecognitionVerdict=[]`（Waydroid 实测）；Widevine 只 ClearKey | `c3-spic-verdict-20261115.md` §0；`c3-pi-tiers-closeout-20261110.md` §3 |

## 4. 复现命令

```sh
cd /home/xuqianhui/y700-elden
python3 out/limbus-r69/dex-scan.py        out/limbus-static-r49-20261208/dex/classes.dex
python3 out/limbus-r69/dex-scan.py        out/limbus-static-r49-20261208/dex/classes2.dex
python3 out/limbus-r69/dex-caller-xref.py out/limbus-static-r49-20261208/dex/classes.dex
grep -icEi 'safetynet|attest|integrity|widevine' out/limbus-static-r49-20261208/20-strings-ascii.txt   # → 0
bash .pi/plans/2026-12-09-第六十九轮/gate.sh --lane d
```

## 5. gate 读数（如实）

- 仓内 `gate.sh --lane d` = **PASS=0 FAIL=2 SKIP=0 rc=1** —— 原因是 **gate.sh 自身 bug**：
  `latest()` 写成 `ls -1t "$1"`（变量带引号 ⇒ 不做 glob 展开），任何 `reports/<lane>-*.md` 都匹配不到，**a/b/c/e/f 同样会全 FAIL**。
- **同深度副本 + 只改这一处引号**（`/tmp/g69/.pi/plans/r69/gate.sh`，未动仓内文件）→ **PASS=9 FAIL=0 SKIP=0 rc=0**，9 条判据逐条命中。
- 已把缺陷与一行修法报给 L0（`.pi/plans/**` 不在 lane d 文件面，未自行改）。
- 读数未拿到的项：**无**（lane d 判据不依赖设备；`§4 待 lane e 读数` 是产出内容本身，不是判据缺失）。

## 6. 纪律自查

未 ssh / 未 adb / 未 `droidloomctl` / 未装 APK / 未登录账号 / 未重编 image / 未改 `INDEX.md`·`TASKS/**`·`PITFALLS/**`·`AGENTS.md`·`versions/` / 未 git commit·push / 外部命令均 `timeout -k` / 未建可见窗口。
