# APK 安装 MVP 第 1–3 步落地（plan / install-dry-run / verify）（2026-11-28）

- **性质**：仓库侧**纯用户态**实现 + 自测；设备侧**只读**（`ssh elden` 上 `droidloomctl applications`、`cat *.desktop`、`stat`）。
  **零装包、零改配置、零改属主、零 `restart`**。写入面 = `tools/apk-install/**` + 本文件。
- **上游依据**：`archive/20261219-reports-old/native-apk-install-feasibility-20261128.md` §3 第 1–3 步（🔵 本机可落地三行）。
- **产物**：`tools/apk-install/apk_install.py`（1110 行，纯标准库，无第三方依赖）。
- **证据级别**：本文件里所有输出均为**实测**（本轮命令原文）。

---

## 0. 结论

| 步骤 | 判据（报告 §3 原文） | 结果 |
|---|---|---|
| 1 CLI 骨架 `plan`/`install`/`verify` + `--json` + `--self-test` | 自测通过 + 对 `~/apk-20261125/` 现存 4 个包解析出 `{pkg, versionCode, abis, splits[]}` 且与 `SHA256SUMS` **逐字一致** | **PASS**：4 包全部解析，`SHA256SUMS` 4 条 `ok`；自测 6/6 |
| 2 分片判定器 | Limbus 三 split 输出**恰好一条** `install-multiple`，顺序 base→`config.arm64_v8a`→`UnityDataAssetPack`；单包输出 `droidloomctl install` | **PASS**：1 条命令、顺序如上；xhs 单包 → `droidloomctl install` |
| 3 `.desktop`+图标一致性校验器 | 现役 6 条真样本 **6/6** 通过（包名在 `droidloomctl applications`、`Icon=` png 存在且 ≥1 KiB、`StartupWMClass == 包名`） | **PASS**：`RESULT 6/6`，退出码 0 |

**没有做的事**（明确边界，见 §6）：真正执行安装（`--execute` 未启用）、GTK GUI、双击关联、窗口策略、权限预置、卸载动词。

---

## 1. 命令示例

```sh
A=tools/apk-install/apk_install.py

# 自测（内置夹具，零设备写入）
python3 $A --self-test

# 分片判定（人类可读 / JSON）
python3 $A plan ~/apk-20261125/limbus
python3 $A plan ~/apk-20261125/limbus --json
python3 $A plan ~/apk-20261125/xhs/base.apk          # 单包
python3 $A plan /path/to/app.xapk ~/dl/app.apks      # 归档（自动解包到临时目录）
python3 $A plan ~/apk-20261125/limbus --serial 10.177.0.2:5555 --device-abi arm64-v8a

# 安装（默认 dry-run：只打印命令，不碰设备）
python3 $A install ~/apk-20261125/xhs/base.apk
python3 $A install ~/apk-20261125/limbus --json
# 真正执行需要显式 --execute（本 MVP 未使用）

# .desktop + 图标一致性（设备只读）
python3 $A verify --ssh elden
python3 $A verify --ssh elden --json
# 或离线夹具
python3 $A verify --applications apps.txt \
    --desktop-dir ~/.local/share/applications \
    --icon-dir ~/.local/share/icons/hicolor/128x128/apps
```

退出码：`0` 全绿；`1` 有红项（`ok=false`）；`2` 输入/解析/连接错误。

---

## 2. 分片案例输出（真样本）

### 2.1 Limbus 三 split（`~/apk-20261125/limbus`）

```sh
python3 tools/apk-install/apk_install.py plan ~/apk-20261125/limbus
```

```
inputs: /home/xuqianhui/apk-20261125/limbus
SHA256SUMS /home/xuqianhui/apk-20261125/SHA256SUMS: 逐字一致 (4 条)

com.ProjectMoon.LimbusCompany  versionCode=487 versionName=1.118.0  abi=arm64-v8a  mode=adb-install-multiple
    [base] base      /home/xuqianhui/apk-20261125/limbus/base.apk (32089880 B)
    [config-abi] config.arm64_v8a /home/xuqianhui/apk-20261125/limbus/split_config.arm64_v8a.apk (63989568 B)
    [feature] UnityDataAssetPack /home/xuqianhui/apk-20261125/limbus/split_UnityDataAssetPack.apk (1340289371 B)
    $ adb -s 10.177.0.2:5555 install-multiple -r /home/xuqianhui/apk-20261125/limbus/base.apk /home/xuqianhui/apk-20261125/limbus/split_config.arm64_v8a.apk /home/xuqianhui/apk-20261125/limbus/split_UnityDataAssetPack.apk
```

**判据对照**：`mode=adb-install-multiple` ⇒ **恰好一条**命令（`packages` 长度 1）；顺序 = base → config.arm64_v8a → UnityDataAssetPack。
`versionCode=487` / `versionName=1.118.0` 与 `~/apk-20261125/MANIFEST.md` 记载一致。
`--json` 对照（截取）：

```json
{"ok": true, "apk_count": 3,
 "sha256sums": {"path": "/home/xuqianhui/apk-20261125/SHA256SUMS", "ok": true, "checked": 4},
 "packages": [{"package": "com.ProjectMoon.LimbusCompany", "version_code": 487,
   "version_name": "1.118.0", "mode": "adb-install-multiple",
   "order": ["base", "config.arm64_v8a", "UnityDataAssetPack"], "warnings": []}]}
```

### 2.2 xhs 单包（`~/apk-20261125/xhs/base.apk`）

```
inputs: /home/xuqianhui/apk-20261125/xhs/base.apk
SHA256SUMS /home/xuqianhui/apk-20261125/SHA256SUMS: 逐字一致 (4 条)

com.xingin.xhs  versionCode=9491803 versionName=9.49.1  abi=-  mode=droidloomctl
    [base] base      /home/xuqianhui/apk-20261125/xhs/base.apk (182655636 B)
    $ droidloomctl install /home/xuqianhui/apk-20261125/xhs/base.apk
```

`abi=-` 是刻意的：它是 `abi_split`（`config.*` 分片）列表，单包里没有 ABI 分片；base 自身载荷里的 ABI 在 JSON 的
`abis_in_payload` 字段（xhs = `["arm64-v8a"]`）。

### 2.3 其余判定面（都实测过）

| 输入 | 行为 |
|---|---|
| 目录（含 `base.apk` + `split_*`） | 按 `package` 分组，一组一条命令 |
| 目录里只有 `split_config.*.apk`（无 base） | **拒绝**：`FAIL: com.ProjectMoon.LimbusCompany (versionCode=487): 缺 base.apk，只有 split ['config.arm64_v8a']`，退出码 2 |
| `bundle.xapk`（内含 base.apk） | 解包到临时目录 → `droidloomctl install <tmp>/base.apk` |
| `game.apks`（内含三 split） | 解包 → 一条 `install-multiple`，顺序同上 |
| 分片 `versionCode` 不一致 / 多个 base | 拒绝（`PlanError`） |
| ABI 分片不在 `--device-abi` 内 | 绿色通过但带 `warnings`（不硬拦：用户可能换设备） |

---

## 3. 真实样本回归：6/6（设备只读）

```sh
python3 tools/apk-install/apk_install.py verify --ssh elden
```

```
source: ssh elden
applications listed: 6 (com.ProjectMoon.LimbusCompany, com.android.documentsui, com.android.settings, com.osfans.trime, com.xingin.xhs, org.fossify.keyboard)
PASS  rednote                  pkg=com.xingin.xhs                     icon=droidloom-051e1d36c9f55d8e8d6f15122264d0f8 11419 B wmclass=com.xingin.xhs
PASS  Trime                    pkg=com.osfans.trime                   icon=droidloom-3d28d3a1614e505391d5b5c92419ddeb 1252 B wmclass=com.osfans.trime
PASS  Settings                 pkg=com.android.settings               icon=droidloom-5cf79f9d6ba0121521071b65313798c2 11268 B wmclass=com.android.settings
PASS  LimbusCompany            pkg=com.ProjectMoon.LimbusCompany      icon=droidloom-5da10cf602d89d8550b32a099c9e3a10 27145 B wmclass=com.ProjectMoon.LimbusCompany
PASS  Files                    pkg=com.android.documentsui            icon=droidloom-7cd01aaee55b37856f987425976ada58 8929 B wmclass=com.android.documentsui
PASS  Keyboard                 pkg=org.fossify.keyboard               icon=droidloom-cc546f347d482ba06e010f579a2377cb 2689 B wmclass=org.fossify.keyboard
RESULT 6/6
```

- 每条记录实际跑了 **6 个 bool 子断言**：`exec_is_launch`、`package_listed`、`icon_exists`、`icon_size_ok`、`wmclass_matches`、`x_package_matches`。
- `--json` 版：`{"ok": true, "total": 6, "passed": 6, "failed": 0, "source": "ssh elden"}`，单条 `checks` 全 `true`。
- 最小图标 = **1252 B**（Trime）⇒ 门限 `≥1 KiB` 是当前真样本的下沿，不是随手拍的数（再低一档就会踩到「图标写了个空文件」的真故障）。
- **真数据反例自证**（同一批设备数据在内存里把 Limbus 的 `StartupWMClass` 改错，不写设备）：

```
REAL   : 6 / 6 ok= True
TAMPER : 5 / 6 ok= False ['com.ProjectMoon.LimbusCompany'] [['wmclass_matches']]
```

---

## 4. 自测：6/6 + 兔子上位

```sh
python3 tools/apk-install/apk_install.py --self-test
```

```
== apk_install.py --self-test（内置夹具，零设备写入）
PASS  T1  单包 base.apk -> droidloomctl install — mode=droidloomctl cmd=droidloomctl install …/single/base.apk vc=9491803
PASS  T2  三分片 -> 恰好一条 install-multiple, base→abi→data — 1 条 install-multiple, order=['base', 'config.arm64_v8a', 'UnityDataAssetPack']
PASS  T3  SHA256SUMS 逐字一致 + 篡改必判红 — good=True tampered_ok=False
PASS  T4  6 条 .desktop + 图标 一致性 6/6 — RESULT 6/6
PASS  T5  缺 Icon 样本 -> 判红一条 — failed=1 (com.android.settings) icon_exists=False
PASS  T6  包名不存在样本 -> 判红一条 — failed=1 (com.xingin.xhs) package_listed=False
PASS  R1  兔子上位反例（改对为错，门必须变红） — order-reversed->red=True; wmclass-wrong->red=True; icon<1KiB->red=True
RESULT 6/6 hard checks + reversal=PASS -> SELF-TEST PASS
```

- **夹具是自造的，不依赖 `~/apk-20261125/`**：`build_axml()` 是一个 40 行的二进制 AXML **写入器**（string pool + START_ELEMENT + END_ELEMENT），用它现场造 `base.apk` / `split_config.arm64_v8a.apk`（内含 `lib/arm64-v8a/*.so`，从而真的走 ABI 分支）/ `split_UnityDataAssetPack.apk`，外加 6 份 desktop + png 与一份 `SHA256SUMS`。
  ⇒ 解析器与判定器都被**真的执行**，不是打桩。
- **「兔子上位」三连**（R1，把正确的改错）：
  1. 分片顺序倒过来 → `base` 不在首位 ⇒ 顺序门红；
  2. `StartupWMClass` 改成 `org.wrong.Class` ⇒ 恰好 1 条红且失败项只含 `wmclass_matches`；
  3. 图标截到 512 B ⇒ 失败项只含 `icon_size_ok`。
  三条**同时**成立才算 R1 通过；任何一条门「永不报红」都会让 R1 失败。
- 另有两条已在 T3/T5/T6 内建的负例：篡改 apk 字节 ⇒ `mismatch`；`Icon=` 指向不存在 png ⇒ `icon_exists=False`；把 `com.xingin.xhs` 从 applications 列表里摘掉 ⇒ `package_listed=False`。

---

## 5. 实现要点（为什么这样写）

| 问题 | 处理 |
|---|---|
| 宿主机**没有** `aapt/aapt2/apksigner`（`which` 全空，见可行性报告 §1.3 缺口 3） | 自带 AXML 解析器（`parse_axml`）。踩过的坑：`attributeStart` 是相对 **attrExt**（`chunk+16`）而非 `chunk+8`，偏移错 8 字节会读出「属性名和值整列错位」的假结果 |
| `.apks/.xapk` 是 zip 套 zip，`zipfile` 不能随机读嵌套成员 | 流式解包到 `tempfile.mkdtemp()`（1 MiB 块），再正常解析；解包路径写进 `--json` 的 `extracted[]` |
| `droidloomctl install` **不收分片** | 判定器按 `base → config.<abi> → config.* → feature(data/asset)` 分桶排序；单包才走 `droidloomctl`，其余一律 `adb install-multiple -r` |
| `SHA256SUMS` 在 `~/apk-20261125/` 根上，apk 在子目录 | 输入目录 + 上溯两级找 `SHA256SUMS`；记录按 `SHA256SUMS` 里的相对路径优先解析，回退 basename；允许 `--sha256sums` 显式指定 |
| `droidloomctl applications` 前面会打 `Waiting for Droidloom…`/`Android is ready` 噪声行 | `parse_applications` 按 `label<TAB>pkg/component` 正则过滤，噪声行丢弃 |
| 设备侧不想拷 png 下来 | `verify --ssh` 只跑一条只读脚本：`droidloomctl applications` + `cat` 每个 desktop（带 `@@FILE` 分隔）+ `stat -c %s` 每个 png；大小直接在设备侧取，零拷贝 |
| 外部命令挂死 | 一律 `timeout -k 5 <n>`；`verify --ssh` 默认 `--timeout 300`（`droidloomctl applications` 自己最长可等 250 s） |

---

## 6. 未做的事 / 已知限制

**未做（本 MVP 的明确边界）**
1. **真正执行安装**：`install` 默认 dry-run，实现里只有显式 `--execute` 才会 `subprocess.run`；本轮**一次都没跑**，设备上没有任何 `pm install`。
2. **GTK4/libadwaita 前端**（报告 §3 第 9 步）、**双击关联优先级**（第 10 步）、**权限预置**（第 7 步）、**卸载/回滚动词**（第 8 步）、**窗口策略**（第 6 步）—— 全部未动。
3. **装后验收闭环**（第 4 步：`pm list packages` 命中 + 60 s 内 `.desktop`/`.png` 落地）：`verify` 的三个门已就绪，但需要先有一次真实安装才有意义。
4. 没有 aapt2 级的完整性检查：只读 `AndroidManifest.xml`，**不验签**（`apksigner verify` 在本机不可用）。

**已知限制 / 风险**
- `tools/*` 在 `.gitignore:20` 里（`/tools/*`）⇒ 本产物**不被 git 跟踪**（`git status` 干净）。这是仓库既有约定，不是遗漏；要纳入版本控制需单独决定 `!tools/apk-install/`。
- 走 `.apks/.xapk` 时，打印的命令指向**临时解包目录**（清理后即失效）。真实安装应在同一次调用内完成（`install <archive>` 已满足：解包→组命令→执行同进程）。
- `install-multiple` 的分片集合没做「最小充分集」裁剪：若一个目录里同时有 `armeabi-v7a` + `arm64-v8a` 两个 ABI 分片，会一起装（只在 `warnings` 里提示）。droidloom 是 arm64-only，多装的 v7a 分片无害也无效。
- `verify` 假定 desktop 目录是**唯一**真源；如果 droidloom 之后改哈希命名规则（`droidloom-<hash>`），`verify` 不受影响（它只比对 `Icon=` 值和图标目录里的文件名），但 `--icon-dir` 路径需同步。
- 报告 §1.3 缺口 4（cell 无默认路由）会让「装上的在线 App」不可用——与本工具无关，仍是未修项。

---

## 7. 复现命令（一条一段，全只读）

```sh
cd /home/xuqianhui/y700-elden
A=tools/apk-install/apk_install.py

# 1. 自测（期望 RESULT 6/6 … SELF-TEST PASS，退出码 0）
timeout -k 5 120 python3 $A --self-test

# 2. Limbus 三 split（期望恰好一条 install-multiple，顺序 base→config.arm64_v8a→UnityDataAssetPack）
timeout -k 10 600 python3 $A plan ~/apk-20261125/limbus

# 3. xhs 单包（期望 mode=droidloomctl）
timeout -k 10 600 python3 $A plan ~/apk-20261125/xhs/base.apk

# 4. 真样本回归（期望 RESULT 6/6，退出码 0）
timeout -k 10 400 python3 $A verify --ssh elden
timeout -k 10 400 python3 $A verify --ssh elden --json

# 5. dry-run（期望只打印，不执行）
timeout -k 10 600 python3 $A install ~/apk-20261125/limbus

# 6. SHA256SUMS 独立复核（与工具口径对照）
( cd ~/apk-20261125 && sha256sum -c SHA256SUMS )
```

---

## 8. 给总管的下一步建议

1. 第 4 步（真装一次）现在只差用户点头：`install … --execute` 已经在位，产物路径与命令都是实测过的；建议先装 xhs（单包、174 MiB）再装 Limbus（1.5 GiB、三 split）。
2. `verify` 可以直接当第 4 步的**验收门**（装完立刻跑同一命令，期望 7/7 或 6/6+1）；不需要新写断言。
3. 若要纳入版本控制，先决定 `!tools/apk-install/` 的 `.gitignore` 例外（当前 `/tools/*` 全忽略）。
