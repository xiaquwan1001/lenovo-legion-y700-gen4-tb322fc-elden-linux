# ATL jsoncpp 缺口可行性（2026-12-08，第五十轮 lane B）

> 零设备、零外发、零系统写入（新前缀 = `~/.local/atl-jsoncpp-r50`，基线前缀只读、sha 前后一致，见
> `out/atl-jsoncpp-r50-20261208/baseline-prefix-sha.txt` 与收尾复核）。APK 只在 vscreen `lob-remake` 跑，
> 全部外层 `timeout -k`。证据 = `out/atl-jsoncpp-r50-20261208/`。

## §0 结论一句话

**jsoncpp 缺口可以跨、且成本极低（路线②，零编译零补丁）**；跨过之后两枚 oculus 都前进一层
（tri3d `3-native/failed to link` → 库全链上、卡「无 OpenXR runtime」；hittest `3-native` → `4-framework`），
新的墙是**设备/XR 运行时层**（无 active_runtime manifest），不是 ATL 符号层 —— 值：jsoncpp 这 20 枚从此不再是缺口，
但 oculus 两枚不会因此 ran_ok（需要 Monado/WiVRn 一类 runtime 才有下一步）。

## §1 三条路判（每条一行成本/风险）

| 路 | 成本/风险 | 判 |
|---|---|---|
| ① ATL wrap 表补（`bionic_` 前缀导出面或 wrap 机制） | 成本高：20 枚 C++ mangled 符号要逐枚 wrap/转投，改 ATL 源树（本轮边界禁止改源树，只能落补丁目录）；风险 = C++ ABI 对不齐（`asString` 返回 `__cxx11` 串） | 否 |
| ② 前缀补 jsoncpp 库并让 `Json::*` 可见 | 成本极低：宿主已有 `libjsoncpp.so.26`（1.9.6，`nm -D` 431 导出，22/25 缺项符号**逐枚同名**覆盖，同一 `_cxx11` ABI）；只做「新前缀 + 符号链接 + cfg.d 一行」，零编译 | **选这条** |
| ③ APK 内/上游自供核查 | 证据：APK 内只有 `libopenxr_loader.so`/`libopenxr_app.so`（`unzip -l`），**不带** libjsoncpp；`libopenxr_loader.so` 的 DT_NEEDED 硬依赖 `libjsoncpp.so.25`（Debian bullseye 的 jsoncpp 1.9.4 soname）——属 APK 构建期假定宿主有 jsoncpp，不是上游设计让它自供 ⇒ 真缺口 | 已核，非「不算缺口」 |

## §2 落地件（路线②）

- 新前缀 `~/.local/atl-jsoncpp-r50` = `cp -a ~/.local/atl-wrap-20261205`，共改两处：
  1. `lib/x86_64-linux-gnu/libjsoncpp.so.25 → /usr/lib/x86_64-linux-gnu/libjsoncpp.so.26`（符号链接）；
  2. `share/bionic_translation/cfg.d/jsoncpp-r50.cfg`：`libjsoncpp.so.25 libjsoncpp.so.25`（给
     `scripts/atl-wrap-repro.sh --check` 的提供方并集计数用；同名映射对 linker 是恒等重写，无害）。
- **运行期 key finding（命令级证据）**：shim linker 只从 `$XDG_DATA_DIRS`/`bionic_translation/cfg.d` 与
  `/etc/bionic_translation/cfg.d` 读 cfg（`bionic_translation/linker/dlfcn.c:365-377`；`shared/config/config.c:70`），
  **前缀内 cfg.d 从不被读**（宿主 `XDG_DATA_DIRS` 不含前缀 share，`/etc/bionic_translation` 不存在）。
  所以运行 ATL 时要带 `XDG_DATA_DIRS=$HOME/.local/atl-jsoncpp-r50/share:/usr/local/share:/usr/share`
  （不改任何脚本；不加时 `run-tri3d-jsoncpp-ldrname` 里 override 不生效、仍 `cannot locate symbol "xrLocateSpace"`）。
- 追加一处（跨过 jsoncpp 后暴露的下一层）：`cfg.d/openxr-loader-soname-r50.cfg`：
  `libopenxr_loader.so.1 libopenxr_loader.so` —— APK 自带 loader 文件名是 `libopenxr_loader.so`，
  而 `libopenxr_app.so` 的 DT_NEEDED 写 `libopenxr_loader.so.1`，不重写就 `library not found`。
- **未改 ATL 源树 ⇒ 无补丁目录**（`patches-userland/atl-jsoncpp-20261208/` 不需要，空缺即「未用」）。
- **回退一行**：`rm -rf ~/.local/atl-jsoncpp-r50`（全部改动都在该前缀内；基线前缀未动，无 `git apply -R` 需要）。
- 资源：零编译，未用 build-slot。

## §3 判据读数

### ① wrap-repro 缺项数改前/改后（同命令）

```sh
bash scripts/atl-wrap-repro.sh --check -p <前缀> \
  -a out/atl-20261204/src/atl_test_apks/oculus_vr_gl2tri3dOXR.apk -l libopenxr_loader.so \
  -o out/atl-jsoncpp-r50-20261208/check-<before|after>-tri3d
```

- 改前（`atl-wrap-20261205`）：**缺项 25**（jsoncpp 20 + `_ITM_*` 2 + `__gmon_start__` 1），rc=1。
- 改后（`atl-jsoncpp-r50`）：**缺项 3**（只剩 `_ITM_deregisterTMCloneTable`/`_ITM_registerTMCloneTable`/`__gmon_start__`），rc=1。
- 残 3 枚为**弱未定义符号**（`readelf -Ws` 标 WEAK；运行期由 glibc/动态链接器置 0，不阻塞装载）——
  这是 `--check` 静态判据的固有噪声面，不是真缺口；hittest 同读数（`check-after-hittest`）。
- libopenxr_app.so 的静态档（`check-after-tri3d-app`）：缺 35 枚 `xr*`，全部由 APK 自带 loader 提供
  （`comm` 后差集 = 0；`--check` 的提供方并集不含 APK 内库，属脚本已知口径）。

### ② oculus 两枚改前/改后 stage（`scripts/atl-run.sh`，vscreen lob-remake）

| APK | 改前（wrap 前缀，本轮复跑取证） | 改后（jsoncpp 前缀 + XDG_DATA_DIRS） |
|---|---|---|
| oculus_vr_gl2tri3dOXR | stage=3-native attribution=**native_symbol**（`failed to link libopenxr_app.so`）atl_rc=1 | **库全链上**（`finished linking libopenxr_loader.so` + `finished linking libopenxr_app.so`）；死因 = `RuntimeInterface::LoadRuntimes - failed to load a runtime` + `Failed to find default runtime` → SIGSEGV，atl_rc=139 |
| oculus_vr_gl2hittestOXR | stage=3-native attribution=**native_symbol**（atl_rc=134） | stage=**4-framework** attribution=unclear（同上无 runtime → SIGSEGV）atl_rc=139 |

阶段确实前进（3-native 符号墙 → 4-framework/XR 运行时墙）；六类归因没到 `ran_ok`，符合预期（无 XR runtime）。

### ③ 阴性口径（卡在哪一层，命令级）

链路逐层取证（`LINKER_PRINT_MISSING_SYMBOLS_AND_DIE=1`，`run-tri3d-jsoncpp-PRINT`/`run-tri3d-jsoncpp-xdg`）：
1. jsoncpp 层（已跨）：改前 `failed to link libopenxr_app.so`；根因 = `libopenxr_loader.so` NEEDED
   `libjsoncpp.so.25`，前缀/宿主都无该 soname。
2. loader soname 层（已跨）：`apkenv__open_lib called with <apk>/lib/libopenxr_loader.so.1`→
   `library 'libopenxr_loader.so.1' not found`；cfg.d 重写 `.so.1 → .so` 后 `finished linking libopenxr_loader.so`。
3. **当前墙 = OpenXR runtime 层（不在 ATL 符号面）**：
   `Error [GENERAL | xrEnumerateInstanceExtensionProperties | OpenXR-Loader] : RuntimeManifestFile::FindManifestFiles
   - failed to determine active runtime file path for this environment`（`atl-tri3d-after.log`）。
   loader 按 OpenXR 规范找 active_runtime manifest（Monado/WiVRn 一类），本机无 ⇒ 返回失败；
   app 不检查失败继续跑 ⇒ `Fatal signal 11 (SIGSEGV), code 1 (SEGV_MAPERR) fault addr (nil)`。
   下一步若要前进，需要装/ stub 一个 OpenXR runtime（超出本轮范围，属设备/XR 立项面）。

## §4 硬线复核

零设备动作；零外发；未改 `TASKS/`（只追加 `TASKS/next/T105.md` ★ 节）；未建 `:0` 窗（profile=lob-remake，
`DISPLAY=:3`，宿主 :0 剥离断言过）；基线前缀 sha 前后一致；未 git commit；未用 `:0`。
异常记录：跑 hittest/jsoncpp 首次时 lane A 正在改 `scripts/atl-run.sh`，撞上一次瞬时语法错（rc=2），
文件稳定后（`bash -n` 过）复跑成功，数据不受影响。
