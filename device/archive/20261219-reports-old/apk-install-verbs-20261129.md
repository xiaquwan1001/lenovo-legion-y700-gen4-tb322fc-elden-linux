# T51 第 4 步：`apk_install.py` 真装/卸载动词 + ssh 拓扑 + doctor §34 门（2026-11-29）

> 上一轮（11-28）只到 `plan`/`verify` + `install` 的 dry-run。本轮补：**真装（含装后校验）**、**卸载（fail-closed）**、
> **ssh 拓扑**（cell adb 与 `droidloomctl` 只在平板本机可达 ⇒ 主机侧必须经 `ssh <host>`，且 apk 得先传上去），
> 并把整件接进 `check-doctor` §34 防回归。

## 1. 做了什么（`tools/apk-install/apk_install.py`）

| 动词 | 行为 | 判据 |
|---|---|---|
| `install` | 默认 dry-run；`--execute` 真跑，**装完必须能在 cell 里查到包名**（`adb -s <serial> shell pm list packages <pkg>` 命中），否则整体判失败；`--no-postcheck` 可跳 | rc=0 当且仅当「命令 rc=0 且 postcheck present」 |
| `install --ssh <host>` | 先把 apk `scp` 到 `<host>/<--remote-dir>`（默认 `/tmp/apk-install`，只换目录名），再把命令里的路径换成平板侧路径后执行；`--no-copy` 表示「文件已在平板」 | 传完逐个 `scp -q`，任一步非 0 即中止（不装半套） |
| `uninstall <pkg>` | 默认 dry-run；**前置 = 该包在 cell 里存在**（查不到 → `absent` 拒绝；cell adb 不可达 → `unavailable` 也拒绝，fail-closed）；`--execute` 后必须**查不到**该包才算成功；`--keep-data` → `adb uninstall -k`；包名先过 `PKG_NAME_RE`（`rm -rf /` 这类直接 rc=2） | 见 §2 实测 |
| `wrap_remote()` | 统一的「设备侧命令 → 主机侧可执行」包装：`timeout -k 5 <t> ssh <host> '<argv 逐字 quote>'` | T10 断言 remote 串逐字 |

## 2. 实测（真设备，只读路径）

```
$ ./apk_install.py uninstall com.ProjectMoon.LimbusCompany --ssh elden
DRY-RUN（未执行，加 --execute 才真卸）: timeout -k 5 300 ssh elden 'adb -s 10.177.0.2:5555 uninstall com.ProjectMoon.LimbusCompany'

$ ./apk_install.py uninstall com.example.nothere --ssh elden
apk-install uninstall: FAIL: 目标包不在 cell 里（absent）⇒ 拒绝卸载          # rc=1

$ ./apk_install.py uninstall 'rm -rf /'
apk-install uninstall: FAIL: 包名不合法：'rm -rf /'（要形如 com.example.app）  # rc=2

$ ./apk_install.py uninstall com.xingin.xhs --keep-data --ssh elden
DRY-RUN: timeout -k 5 300 ssh elden 'adb -s 10.177.0.2:5555 uninstall -k com.xingin.xhs'

$ ./apk_install.py install ~/apk-20261125/limbus --ssh elden      # dry-run
  $ timeout -k 5 1800 ssh elden 'adb -s 10.177.0.2:5555 install-multiple -r /home/…/base.apk /home/…/split_config.arm64_v8a.apk /home/…/split_UnityDataAssetPack.apk'
```

**传输链路实测**（4 KiB 随机探针，不装任何应用；验完即删）：
```
copy_apks_to_remote(["/tmp/tiny-apk-probe.bin"], "elden", "/tmp/apk-install")
→ {'/tmp/tiny-apk-probe.bin': '/tmp/apk-install/tiny-apk-probe.bin'}
local  sha256 331113be…8c9a
remote sha256 331113be…8c9a      # MATCH
$ ssh elden 'rm -rf /tmp/apk-install'   # 已清
```

**回归**：`verify --ssh elden` 仍 **6/6**（rednote/Trime/Settings/LimbusCompany/Files/Keyboard，图标最小 1252 B）；
`plan ~/apk-20261125/limbus` 仍 `versionCode=487 / 1.118.0`、三 split 一条 `install-multiple`。

## 3. 自测（`--self-test`，纯本地夹具 + 假 runner，不碰设备）

`RESULT 11/11 hard checks + reversal=PASS`：

| id | 判据 |
|---|---|
| T1–T4 | 分片判定 / SHA256SUMS 逐字 + 篡改必红 / 6 条 desktop 一致性 6/6 |
| T5–T6 | 缺 Icon 样本判红 / 包名不存在判红 |
| **T7** | `uninstall` 命令组装（`-k` 只进卸载段） |
| **T8** | `uninstall` 前置 fail-closed（`unavailable`/`absent`/`present` 三态） |
| **T9** | 端到端（假 runner）：dry-run=0 / execute=0 / **重复卸载必拒（rc=1）** |
| **T10** | ssh 包装：remote 串 = `adb -s S uninstall pkg` 逐字 |
| **T11** | ssh 模式 apk 路径映射（只换目录） |
| R1 | 兔子上位四连：顺序反 / wmclass 错 / 图标 <1 KiB / **装完查不到包名** ⇒ 都必须判红 |

## 4. 门（防回归）

新增 **`scripts/doctor/34-apk-install.sh`**（接进 `check-doctor` 的 `ALL` 与 `FAST`）：
跑工具自带 `--self-test`，要求 `rc=0` 且输出里出现 R1 的反例串（`order-reversed->red=True`、`postcheck-absent->red=True`），
否则「门绿了也不算数」。三态：rc=0 ok / rc=1 FAIL（附前 5 条 FAIL 行）/ 其它 rc = warn「未核」。

```
$ bash scripts/check-doctor.sh --only 34
== 34. apk-install 自测门（plan/install/uninstall/verify + 兔子上位反例） ==（0.058s）
  [ok]   自测全绿（11/11 hard checks + reversal=PASS -> SELF-TEST PASS）
  [ok]   反作弊通过（R1 四连反例都在，且都判红；FAIL 行 = 0）
$ bash scripts/check-doctor.sh --fast     # 34 节含在内，总墙钟 3.111s（预算 6s）
```

## 5. 未做 / 边界

- **没有真装/真卸一个真应用**：真装会把 limbus `1.118.0` 覆盖到现役应用上（含 1.34 GB `UnityDataAssetPack` 走 USB-NCM，慢且会打断正在跑的游戏），
  真卸会动用户数据 ⇒ 留给用户在窗口里按需跑；本轮只证到「命令形态 + 前置/后置判据 + 传输链路 sha 一致」。
- **GUI 前端 / 双击 `.apk` 关联 / cell 默认路由**（T51 的另三块）未做。
- 缓存与幂等：`--remote-dir` 里的文件不做「已存在且 sha 相同就跳过」，每次都传（后续可加）。

---

## 6. 追加（同轮）：`--serial auto` = 从 `adb devices` 里挑**唯一**一台

- 原默认写死 `10.177.0.2:5555`；换 cell / 多 cell / 设备重编号时会「装到不确定的设备上」。
- 现在默认 `--serial auto`（仍认 `$APK_INSTALL_SERIAL` 覆盖）：`resolve_serial()` 读 `adb devices`（经 `--ssh` 时在平板上读），
  **0 台 / 多台都报错退出（rc=2）**，只有恰好 1 台 `state=device` 才用；显式给 serial 则不查设备。
- 自测 **T12** 覆盖三态（1 台接受 / 多台拒 / 0 台拒）+ 显式 serial 直通 ⇒ `--self-test` 现 **12/12 + R1**。
- 设备实测：`uninstall com.ProjectMoon.LimbusCompany --serial auto --ssh elden` ⇒ 自动解析成 `adb -s 10.177.0.2:5555 uninstall …`；
  `plan ~/apk-20261125/limbus --ssh elden` 同样解析成功（`mode=adb-install-multiple`）。

---

## 7. 追加（同轮）：双击 `.apk` 图形入口 + MIME 关联（T51 的「双击关联」项）

设备事实先查：`zenity` 在、PyGObject GTK3 可导入、`notify-send` 不在 ⇒ 用 zenity 做对话框。

| 件 | 落点 | 作用 |
|---|---|---|
| `tools/apk-install/apk_install.py` | `/usr/lib/elden/apk-install/apk_install.py`（644） | 工具本体（设备侧用本地 adb，不带 `--ssh`） |
| `packaging/elden-userland/files/usr/local/bin/apk-install-gui` | `/usr/local/bin/apk-install-gui`（755） | zenity 三对话框：选包 → 计划确认 → 进度 → 结果；`APK_INSTALL_GUI_DRY=1` 只打印命令（供门/自测） |
| `packaging/elden-userland/files/usr/share/applications/apk-install.desktop` | `/usr/share/applications/`（644） | `MimeType=application/vnd.android.package-archive`，`Exec=…%f`，`NoDisplay=true`（不进网格） |

注册与判据：`update-desktop-database` + `xdg-mime default apk-install.desktop application/vnd.android.package-archive`。

**`deploy-desktop-shell.sh` 新增 §21**（幂等，判据四件 + 一件自检）：
```
$ scripts/deploy-desktop-shell.sh --check      # 装后
== 21) 双击 .apk 图形入口（apk-install-gui + MIME 关联，#T51）==
  ok    apk_install.py 与仓内一致（/usr/lib/elden/apk-install/apk_install.py）
  ok    apk-install-gui 与仓内一致
  ok    apk-install.desktop 与仓内一致
  ok    MIME 默认处理器 = apk-install.desktop
  ok    设备上 --self-test 绿（12/12 hard checks + reversal=PASS -> SELF-TEST PASS）
结果: 达标（MISS=0）
```
**反作弊（门会红）**：往设备上的 `apk-install-gui` 追加一行注记后
```
  MISS  apk-install-gui 缺或与仓内不一致（设备 0b94bb06…）⇒ 重跑本脚本
结果: 未达标（MISS=1）
```
重跑 deploy（不带 `--check`）即恢复，再 `--check` 回到 MISS=0。

其它实测：`APK_INSTALL_GUI_DRY=1 /usr/local/bin/apk-install-gui /tmp/fake/app.apk`
→ `python3 /usr/lib/elden/apk-install/apk_install.py install "/tmp/fake/app.apk" --serial auto --execute`；
`desktop-file-validate` = rc=0（仅一条 Categories 可扩展的 hint）。
`MANIFEST.tsv` 补 3 行（工具源同步进 `files/usr/lib/elden/apk-install/`），`packaging/verify.sh --offline` = **FAIL=0**。

**未做**：真双击装一个包（要用户手指 + 一个真 apk；1.34 GB 的 limbus 走 USB-NCM 很慢）。
程序内选择器/进度条的视觉细节也没人看过 ⇒ 列为待目视项。

---

## 8. 追加：`plan --ssh` 的输出不再误导（2026-11-29）

之前 `plan` 打的是**主机路径 + 未包装命令**，而 `--execute --ssh` 实际会先 scp 上平板再把路径换成平板侧路径 ⇒
读者照 plan 抄命令会在平板上找不到文件。现在：

- `build_plan(..., ssh=)` 把 `command_line` 直接渲染成 **wrap_remote 后**的形态（`timeout … ssh <host> 'adb …'`）；
- 头部新增 `executed on: ssh elden（serial=10.177.0.2:5555）`；
- ssh 模式下多一行 `note:` 说明「`--execute` 会先 scp 到 `--remote-dir`（默认 `/tmp/apk-install`），随后命令里的路径换成平板侧路径」；
- 自测加 **T13**（local 形态 = `droidloomctl install …` / ssh 形态 = `timeout … ssh elden …`，且 `device.executed_on` 两态正确）⇒ `--self-test` **13/13 + R1**。

设备侧同步：`/usr/lib/elden/apk-install/apk_install.py` 已更新（MANIFEST 同行 sha/size 同步，`packaging/verify --offline` FAIL=0），
`deploy-desktop-shell.sh --check` §21 五件全绿（含设备上 `--self-test` 13/13）。

---

## 9. 追加：卸载入口接进图形界面（`apk-manager.desktop`，2026-11-29）

| 件 | 行为 |
|---|---|
| `apk-install-gui --menu` | zenity 二选一（安装 APK… / 卸载已安装的应用…）——由新桌面入口 `apk-manager.desktop` 拉起（**可见**，应用网格里点得到；`apk-install.desktop` 仍 `NoDisplay=true` 只当 MIME 处理器） |
| `--uninstall` / 菜单选「卸载」 | 列表来自 `droidloomctl applications`（本地，不经 ssh），每行 `<包名> <显示名>`；选中 → 二次确认（明说「数据一并删除，要保数据用命令行 `--keep-data`」）→ 进度 → 结果 |
| `APK_INSTALL_GUI_DRY=1` | 两条路径都只打印**将执行**的命令（卸载分支还列出候选包名），不弹任何窗口 —— 因为无 DISPLAY 时 zenity 必失败，干跑必须绕开它 |

**实测（设备侧干跑）**：
```
$ APK_INSTALL_GUI_DRY=1 /usr/local/bin/apk-install-gui --uninstall
python3 /usr/lib/elden/apk-install/apk_install.py uninstall <pkg> --serial auto --execute
  candidate: com.ProjectMoon.LimbusCompany
  candidate: com.android.documentsui
  candidate: com.android.settings
  …（共 6 个）

$ droidloomctl applications | sed -n 's/^\([^[:space:]]\+\)[[:space:]]\+\([A-Za-z0-9_.]\+\)\/[^[:space:]]*/\2 \1/p'
com.ProjectMoon.LimbusCompany LimbusCompany
com.android.documentsui Files
com.android.settings Settings
```
（解析修过一次：原先直接把 `<包>/<Activity>` 当包名，`uninstall` 会拿整个组件串去卸 —— 现在列表与选中值都是**纯包名**。）

`deploy-desktop-shell.sh §21` 扩到 **6 件判据**（原 5 件 + `apk-manager.desktop` sha）：
```
$ scripts/deploy-desktop-shell.sh --check
  ok    apk_install.py 与仓内一致（/usr/lib/elden/apk-install/apk_install.py）
  ok    apk-install-gui 与仓内一致
  ok    apk-install.desktop 与仓内一致
  ok    apk-manager.desktop 与仓内一致（应用网格入口）
  ok    MIME 默认处理器 = apk-install.desktop
  ok    设备上 --self-test 绿（13/13 hard checks + reversal=PASS -> SELF-TEST PASS）
结果: 达标（MISS=0）
```
`packaging/verify.sh --offline` = **FAIL=0**（MANIFEST 新增 `apk-manager.desktop` 一行）。

**未做**：真点一次「卸载」或「安装」（要用户手指 + 会真删/真覆盖应用）；菜单/列表的视觉排版也没人看过。

---

## 10. 追加：GUI 脚本自己的自测（`--selftest`，机器判据，2026-11-29）

图形入口以前只有「人工目视」一条判据（要手指、要显示器），脚本里的解析逻辑改错了没人发现。现在：

| 判据 | 内容 |
|---|---|
| T1 | `parse_apps` 正常样本（含名称段、非包行、空行）→ 期望逐字输出 `<包名> <显示名>` |
| T2 | **回归 2026-11-29 修过的真 bug**：输出里不许再出现 `包/Activity` 整串（否则 `uninstall` 会拿组件串去卸） |
| T3a/T3b | 两条干跑模板必须含 `apk_install.py install|uninstall` + `--serial` + `--execute` |
| T4 | 缺工具时必须 rc≠0（fail-closed） |

跑法（不需要设备、不弹窗）：`APK_INSTALL_TOOL=$PWD/tools/apk-install/apk_install.py sh …/apk-install-gui --selftest` ⇒ **SELFTEST PASS (4/4)**。

**反作弊（门会红）**：把 `parse_apps` 的 sed 改回「整串」写法 ⇒ `SELFTEST FAIL (2 failed)`（T1+T2），还原即 PASS。

接线：`check-doctor §34` 增两条 —— `apk-install-gui --selftest` 必须绿、脚本里必须存在 `parse_apps` 纯函数
（防有人又把解析散回内联 `sed`，那样自测就覆盖不到）。

设备侧：新脚本已装（MANIFEST 同行 sha/size/mode 同步），设备上同一自测 **4/4 绿**；`deploy §21 --check` 六件全绿。
