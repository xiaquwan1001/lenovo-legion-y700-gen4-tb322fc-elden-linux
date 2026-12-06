# lane a — droidloom 61 卡 boot phase：composer dylib ABI/依赖差分

## 背景（可直接用，不用再查）

T104（`TASKS/next/T104.md`）已用 12 个单变量档定因：**唯一充分变量 = `runtime/lib64/libdroidloom_composer.dylib.so`**
（61 树 + 55 其余件 + 只叠 61 composer ⇒ FAIL；55 树 + 61 只叠 composer ⇒ FAIL；55 树 + 61 其他 7 个 dylib 不叠 composer ⇒ PASS）。
61 composer 与 55 runtime 其余件**不兼容**，失败形态 = 停在 `Android boot phase`、无 adb、`droidloomctl status` 非 ready。

本轮任务 = **把「不兼容」变成可检验的机制结论**：差分两个二进制的动态依赖 / 导出符号 / 版本需求，回答：
- 61 composer 是否 `DT_NEEDED` 了 55 runtime 树里不存在的库（SONAME 级）？
- 61 composer 是否要求更高版本的 GLIBC/GLIBCXX/C++ ABI 符号，而 55 树里的库提供不了？
- 是否新增/删除了导出符号（AIDL composer 接口版本、`Droidloom*` 符号）？是否 SONAME/版本节点变了？
- 是否 `.comment` 链接器/工具链不同（LLD vs GNU ld）导致行为差？

## 输入（父代理已取好，`sha256sum` 亲测）

| 文件 | sha256 | 大小 |
|---|---|---|
| `out/droidloom-composer-abi-20261206/composer-55.dylib.so`（设备在役，release 55） | `eb3787b07e72a27f419ec6d0dc47a155a3a4d6710989d71a5bcbb4250ea82a8a` | 103 864 B |
| `out/droidloom-composer-abi-20261206/composer-61.dylib.so`（`~/.cache/pi-tmp/dl61/pkg/image/usr/lib/droidloom/runtime/lib64/`，release 61） | `f39934fa46d7c51610e931752d1ab8ce8a3a957fa814952692493d40395e9998` | 103 928 B |

对照树（**只读**）：
- 61 整包 runtime/lib64：`~/.cache/pi-tmp/dl61/pkg/image/usr/lib/droidloom/runtime/lib64/`
- 55 在役 runtime/lib64 列表：`ssh elden 'ls -l /usr/lib/droidloom/runtime/lib64/'`（只读；**不要**启动/停止 cell、不要写设备）
- 若需 55 件本体，用 `ssh elden 'cat <path>'` 只读拉取到 `out/droidloom-composer-abi-20261206/`。

## 要做的事

1. `readelf -d`（DT_NEEDED / SONAME / RPATH / RUNPATH / FLAGS / FLAGS_1 / TEXTREL / BIND_NOW）逐项对比，DT_NEEDED 集合差分（61 有 / 55 无、55 有 / 61 无）。
2. `nm -D --defined-only` / `nm -D -u` / `objdump -T`：符号集差分、版本化符号（`GLIBC_`、`GLIBCXX_`、`CXXABI_`、`VERS_`、`ANDROID_`）最高需求版本对比。
3. `readelf -p .comment`、`readelf -n`（build-id）、`readelf -V`（版本需求/定义节）、`.dynsym`/`.dynstr`/`.rodata`/`.text` 段大小。
4. `strings` 差分（去重后）：AIDL composer 接口名/版本串、`droidloom` 品牌串、`libdroidloom_*` 依赖名。
5. **交叉核验**：61 composer 的每个 DT_NEEDED，在 55 runtime/lib64 树里是否存在同名 SONAME（列表来自设备只读 `ls` + 61 包内列表）；缺失项即「dlopen 必失败」候选，并核对 55 树同名库的 SONAME（`readelf -d`）。
6. 结论表 `abi.tsv`（`class/item/ref55/ref61/verdict` ≥10 行）+ 报告 `reports/droidloom-composer-abi-r30-20261206.md`，报告必须有 `ROOTCAUSE:` 一行（或 `NO-DIFF:` 一行说明「ABI 面看不出，需行为面，附可检验下一步」）。

## 硬边界

- **只读设备**：仅 `ssh elden`（普通用户）读 `/usr/lib/droidloom/runtime/lib64/` 与 `cat`；不 ssh elden-root 写、不 systemctl、不 droidloomctl、不占设备锁。
- 不修改 `TASKS/next/T104.md`（父代理收口同步）；只写自己的 out/report。
- 不删输入两个 dylib。
- 报告里每个数字都要能指回一条命令；文件放 `out/droidloom-composer-abi-20261206/` 下（`readelf-diff.tsv`、`symbols-*.txt`、`needed.tsv`、`strings-diff.txt`、`abi.tsv` 等）。

## 验收（`gate.sh --lane a` 会自动查，报告里也要写清）

- 两个输入 sha 与上表一致；
- `abi.tsv` ≥10 行、含 `verdict` 列；
- DT_NEEDED 差分逐条列出（含「61 独有且 55 树缺失」的判定）；
- 符号/版本差分有计数与清单；
- 报告含 `ROOTCAUSE:` 或 `NO-DIFF:` 一行 + 可检验下一步（≤3 条）。

## 结果（2026-12-06，lane a 收工）

- **NO-DIFF（x12 方向）**：DT_NEEDED 集合逐字相同（3 条），SONAME/RPATH/FLAGS/TEXTREL 同；61 导出 64→69（+5 个 `Composer::{configure,set_refresh_rates,choose_rate,modes,active_rate}`，0 删除）；UND 36→37（唯一新增 `memcmp@LIBC`，3 个调用点全在新方法内）；版本节点仍只有 `libc.so→LIBC`。⇒ 55 树 + 61 composer 在**符号解析面完全可加载**。
- **交叉核验**：61 的 3 条 NEEDED 里唯一树内件 `libdroidloom_transport.dylib.so` 在 55 树存在且与 61 包**逐字节同件**（`b78baebb…b44be1`）；`libstd.dylib.so`/`libc.so` 两版树内都无（cell 侧解析，非判别项）。**「61 独有且 55 树缺 SONAME」= 0 条**。
- **反方向才是硬不兼容**：61 的 `composer_aidl` 导入 `Composer::{active_rate,modes}`，55 composer 无此二符号 ⇒ 61 aidl + 55 composer = `undefined symbol`（T104 x11 的加载期解释）。
- 负结果（防误读）：`Composer::validate_display` 1024→1032 B 但同窗口指令数 260→260、仅 2 条 `mov` 差 ⇒ **未新增校验分支**；两版共用同一批 21 条错误串，无新文案；`.comment` 两版均不存在 ⇒ 工具链（LLD/GNU ld）**不可判定**。
- 出处：`out/droidloom-composer-abi-20261206/{abi.tsv(35 行),needed.tsv,readelf-*,symbols-*,exports-size-diff.txt,reloc-diff.txt,memcmp-callers-61.txt,strings-diff.txt}`、`reports/droidloom-composer-abi-r30-20261206.md`。
- 未证的边界：x12 的「装得进却停在 boot phase」只能来自新 API 的调用契约/行为面，本轮**未取证到**具体分支（下一步见报告 §7 第 1 条：`present_display`/`reserve` 的同窗口指令流 diff 找「61 独读、55 不写」的字段偏移）。
