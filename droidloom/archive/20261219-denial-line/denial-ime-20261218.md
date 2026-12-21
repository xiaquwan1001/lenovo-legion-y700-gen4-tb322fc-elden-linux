# Denial Mobile 中文输入法（IME）链路实测与打通（2026-12-18，lane I）

> 设备：TB322FC / elden，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（vk212），
> 根 = Denial Mobile（Debian 13 trixie，denial 0.7.4-1），会话用户 `xuqianhui1001`（uid 1001），
> `WAYLAND_DISPLAY=wayland-1`，`XDG_RUNTIME_DIR=/run/user/1001`。
> 基线 = Phosh 线 fcitx5-rime + OSK + 候选/中英切换（G1-38 / G2 C11，`reports/ime-osk-*.md`、`scripts/deploy-zh-ime.sh`）。
> 状态：**已实测打通**（2026-12-18 晚；见 §2–§4）。

## 1. Denial 输入法架构（设备侧实测 + 上游只读）

### 1.1 合成器侧（deniald 0.7.4-1，实测）

`wayland-info`（`wayland-utils 1.2.0-2`，本轮装的，回退 = `apt-get remove wayland-utils`）在现役会话列的全局里，
输入/IME 相关 5 个全在（原始输出 `out/denial-ime-20261218/logs/probe9-wayland-info.log`）：

| 全局 | 版本 | wayland-info name | 说明 |
|---|---|---|---|
| `denial_text_input_panel_manager_v1` | 2 | 40 | Denial 私有：把 text-input 面板（OSK）状态/请求交给 Flutter 壳 |
| `zwp_text_input_manager_v3` | 2 | 41 | 标准 text-input-v3（客户端启用文本输入） |
| `zwp_input_method_manager_v2` | 1 | 42 | 标准 input-method-v2（**外部输入法槽位**，fcitx5 waylandim 用） |
| `zwp_virtual_keyboard_manager_v1` | 1 | 43 | 虚拟键盘（wtype/ydotool 类） |
| `zwlr_foreign_toplevel_manager_v1` | 3 | 38 | fcitx5 取焦点窗口名可用 |

`deniald` 二进制静态取证（`logs/probe5-protocols.log`、`probe7-ime-detail.log`、`probe10-fcitx-data.log`）：
- 协议名命中：`zwp_text_input_manager_v3`×2、`zwp_input_method_manager_v2`×2、`zwp_input_popup_surface_v2`×3、
  `zwp_virtual_keyboard_manager_v1`×2、`denial_text_input_panel_manager_v1`×2、`denial_keyboard_inset_v1`×2。
- **原生 fcitx5 客户端代码**：含源码路径串 `src/bin/deniald/wayland_frontend/input/fcitx`、`src/bin/deniald/fcitx_keyboard`，
  D-Bus 名字/接口串 `org.fcitx.Fcitx5`、`org.fcitx.Fcitx5.VirtualKeyboard`、`org.fcitx.Fcitx5.VirtualKeyboardBackend1`、
  `org.fcitx.Fcitx.Controller1`（`SetCurrentIM`、`ProcessKeyEvent`）；UI 字段串 `preedit`、`candidates`、`candidate`、`labels`、
  `current`、`methods`、`group`、`input_panel_visible`、`content_hint`、`content_purpose`、`suggestions`。
- ⇒ Denial 的模型 = **自带 OSK（Flutter 壳画键）+ 原生接 fcitx5**：OSK 按键由 deniald 经 fcitx5 的 D-Bus 虚拟键盘后端
  （`VirtualKeyboardBackend1.ProcessKeyEvent`）送进 fcitx5，fcitx5 回来的 preedit/候选由 Denial 自己的面板画；
  同时 fcitx5 也以 `zwp_input_method_v2` 输入法身份注册（上游 issue #436/#245 明写照此跑）。
- 内置 OSK 自带词表只覆盖拉丁语：`/usr/share/denial/dictionaries/` = `de/es/fr/it/nl/pt.words.gz`（AOSP LatinIME 来源，
  `/usr/share/doc/denial/DICTIONARIES.md`），**无 zh 词典**；`/usr/lib/denial/flutter` 里无 pinyin 资源。⇒ 中文必须外挂 fcitx5+Rime。

### 1.2 上游只读证据（未发帖）

- `denialwm/denial#436`（0.7.3）：环境栏写「Input method: fcitx5 (Wayland `zwp_input_method_v2` + `VirtualKeyboardBackend1`)」，
  正文确认 `deniald` 在 `fcitx::takes_keys(state)` 时把 OSK 键走 `fcitx::press_key()` → `VirtualKeyboardBackend1.ProcessKeyEvent`；
  并提到 `pinyin` composition / candidate strip / preedit 在该栈「normal」可用。已知 0.7.3 缺陷：Ctrl/Alt 快捷键、
  `keyboard-us` Shift 大写、Droidloom 的 OSK BackSpace/Enter 四处在 fcitx 在跑时坏（我们只需中文，先记录）。
- `denialwm/denial#245`：环境写「fcitx5 5.1.23, running as the Wayland input method (`zwp_input_method_v2`, **no GTK_IM_MODULE**;
  `QT_IM_MODULE=fcitx`)」；副作用 = fcitx5 在跑时 polkit 认证对话框被合成器断连（**本机未复测，记为已知风险**）。
- Denial `README.md`（`/usr/share/doc/denial/README.md` L65/L69）：mobile 壳自带多布局 OSK；无中文引擎，
  `archive/20261219-denial-line/denial-ecosystem-findings-20261218.md` L40 结论一致。

### 1.3 设备现状与基线差距（实测）

| 项 | 读数 | 判读 |
|---|---|---|
| 会话 | `greetd`→`denial-session`→`deniald --wayland --flutter-bundle /usr/lib/denial/flutter`；`Xwayland :0`；`wayland-1` 在 `/run/user/1001` | PASS |
| 会话 env（`/proc/<deniald>/environ`） | `QT_IM_MODULE=fcitx`、`XMODIFIERS=@im=fcitx`、`XDG_CURRENT_DESKTOP=Denial`、**无 `GTK_IM_MODULE`** | 与上游 #245 环境一致（GTK 走 text-input-v3） |
| fcitx5 包 | `fcitx5 5.1.12-2`、`fcitx5-rime 5.1.10-2`、`fcitx5-frontend-gtk3/gtk4`、`libfcitx5-qt6-1`、`fcitx5-modules`、`librime1t64 1.13.1` | 已装 |
| fcitx5 进程 | `pgrep -xc fcitx5` = **0** | 未跑 |
| `/etc/systemd/user/fcitx5.service` | 存在但 **disabled**，且 `ExecStart=/usr/bin/fcitx5 -r --disable waylandim`（Phosh 期口径） | 两个原因导致 0 进程；Denial 需要 **保留 waylandim** |
| `elden-ime-focusd.service` | 存在 disabled（Phosh kimpanel 桥） | Denial 原生接 fcitx，无需它 |
| Rime schema | `find / -name '*.schema.yaml'` = **0**；`librime-data` 仅文档包，实际数据来自 `rime-prelude`/`rime-essay`（`/usr/share/rime-data/{default,fcitx5,key_bindings,punctuation,symbols}.yaml` + `essay.txt`） | **缺拼音方案**；`apt` 有 `rime-data-luna-pinyin 0.0~git20250412.781ba52-1` |
| 用户 fcitx5 profile | `~xuqianhui1001/.config/fcitx5/profile`：`DefaultIM=rime`，组含 `rime` + `keyboard-us` | 已就绪（构建期铺的） |
| Denial settings.json | `keyboard.layouts=[us]`，无 IME 开关键 | 内置 OSK 仅拉丁布局 |

## 2. 配置与启动（已完成）

| 项 | 落盘 |
|---|---|
| fcitx5 用户服务 | `/etc/systemd/user/fcitx5.service`：`ExecStart=/usr/bin/fcitx5 -r`（**去掉** `--disable waylandim`；原 Phosh 口径备份 `out/denial-ime-20261218/backup/fcitx5.service.orig`），`ExecStartPre=/usr/local/libexec/fcitx5-profile-guard.sh`；enabled，`systemctl --user -M xuqianhui1001@ active` |
| 用户 profile | `~xuqianhui1001/.config/fcitx5/profile`：`DefaultIM=rime`，组含 `rime` + `keyboard-us`（原档 `backup/fcitx5-profile.orig`） |
| Rime 数据 | `rime-data-luna-pinyin 0.0~git20250412.781ba52-1` 已装（`/usr/share/rime-data/luna_pinyin*.yaml`）；`fcitx5-remote -n` = `rime` |
| 校验脚本 | `/tmp/keyinject.py` 原用 `<llHHi`（16 B = 32 位 `input_event`）写 aarch64 `/dev/uinput` 必 `EINVAL`；修为 `<qqHHi`（24 B）→ `/root/keyinject-fixed.py`（本轮实测用件） |
| 重复进程清理 | 早期遗留一个 **root 的** `fcitx5`（PID 53301）与用户服务实例并存；已 kill，现仅 `xuqianhui1001` 一个 `/usr/bin/fcitx5 -r` |

## 3. 实机验证（2026-12-18 23:47 CST，实测）

- 方法：`foot -e sh -c 'cat > /tmp/ime-out.txt'` 作为输入客户端 → root `/root/keyinject-fixed.py` 用 **uinput 真键盘**（不是被 Denial 限权的 `zwp_virtual_keyboard`）注入 `n i h a o`（Rime 拼音组词）→ `space` 选首候选 → `enter`；读 `/tmp/ime-out.txt`。
- 读数：`/tmp/ime-out.txt` = `e4 bd a0 e5 a5 bd 0a` = **`你好` + 换行**（7 B）⇒ **中文经 fcitx5-rime 组词并上屏到 Wayland 客户端成功**。
- 截图：`out/denial-ime-20261218/ime-composing.png`（30878 B，`n i h a o` 组词/候选期）、`out/denial-ime-20261218/ime-committed.png`（31544 B，上屏后）。
- 说明：`wtype` 走 `zwp_virtual_keyboard_manager_v1` 被 Denial 拒绝（`virtual keyboard is restricted to Denial's active input method`，日志 `logs/step3-wtype-nihao.log`）；uinput 键盘走 libinput→合成器，等同实体键盘。按 Denial 架构（`deniald` 含 `fcitx` 客户端 + `VirtualKeyboardBackend1.ProcessKeyEvent`，上游 #436），壳内 OSK 按键在 fcitx 运行时走同一 fcitx 路径；**OSK 触摸逐键**本机未单独复测（属手指验收/后续）。
- 遗留（上游 #436/#245 已登记）：fcitx 运行时 Ctrl/Alt 快捷键、`keyboard-us` Shift 大写、droidloom OSK 的 BackSpace/Enter 可能异常；polkit 认证对话框与 fcitx waylandim 冲突未复测。

## 4. 回退

```sh
systemctl --user -M xuqianhui1001@ disable --now fcitx5
cp out/denial-ime-20261218/backup/fcitx5.service.orig /etc/systemd/user/fcitx5.service
cp out/denial-ime-20261218/backup/fcitx5-profile.orig /home/xuqianhui1001/.config/fcitx5/profile
apt-get remove rime-data-luna-pinyin wayland-utils   # 如不再需要
```

## 5. 台账（子项完成即记）

- 22:34–22:38 只读探测（probe1–probe15，日志 `out/denial-ime-20261218/logs/`）。
- 22:36:53 观测到会话被外部重启一次（greetd restart counter=5，boot_id 未变、无重启），新 deniald PID 50499/wayland-1 重建；本轮未做该动作，记录备查。
- 23:47 实测：fcitx5(用户服务) + rime；uinput 真键盘 `nihao`+space+enter → `/tmp/ime-out.txt` = `你好\n`（UTF-8 十六进制 `e4 bd a0 e5 a5 bd 0a`）；截图两张；清理 root 遗留 fcitx5。
- 23:45 截屏 `/tmp/now.png` 证实加固前 Rime 已可用（候选「湖北 互补 湖泊…」= 繁体 luna_pinyin）；用户判为误判并裁定「切简体方案 + 顺便加固」。

## 6. 加固与简体方案（2026-12-18 23:46–23:52）

用户裁定「切简体方案 + 顺便加固」。入口：`scripts/denial-ime-harden.sh [apply|check]`（host 侧，持 device-lock）；
设备侧 payload `scripts/denial-ime-harden-device.sh`（整文件 scp 到 `/tmp` 以 root `sh` 执行，幂等）。

### 6.1 改动（设备侧）

1. **Rime 简体优先 + 消 missing schema 告警**：写 `~xuqianhui1001/.local/share/fcitx5/rime/default.custom.yaml`：
   ```yaml
   patch:
     schema_list:
       - schema: luna_pinyin_simp
       - schema: luna_pinyin
       - schema: luna_pinyin_fluency
       - schema: stroke
   ```
   luna-pinyin 包自带的 `/usr/share/rime-data/default.yaml` 清单还列 `bopomofo/bopomofo_tw/cangjie5/terra_pinyin`（未安装），
   每次部署都报 `missing input schema`（`deployment_tasks.cc:208`，无害但刷屏）——重写清单只列已装方案后告警归零。
2. **fcitx5 profile 守门（ExecStartPre）**：`/usr/local/libexec/fcitx5-profile-guard.sh`（awk 原子替换）
   在每次 fcitx5 启动前把 `~/.config/fcitx5/profile` 的 `DefaultIM` 与 `Groups/0/Items/0.Name` 钉回 `rime`；
   `/etc/systemd/user/fcitx5.service` 加 `ExecStartPre=/usr/local/libexec/fcitx5-profile-guard.sh`
   （旧件备份 `/etc/systemd/user/fcitx5.service.bak-20261218`）。针对 PITFALLS #619 复发形态：
   fcitx5 退出会把当前 IM 写回 profile（实测 23:36:22 被写成 `DefaultIM=keyboard-us`），新 IC 会拿英文。
3. **按 #619 顺序重启**：停 unit → kill -9 残留（确认 `pgrep -x fcitx5`=0）→ 写 profile（rime 在 `Items/0`）→ 起 unit。
   备份：`~/.config/fcitx5/profile.bak-20261218`；写后 `systemctl --user daemon-reload`（unit 变更提示）。

### 6.2 验收（`bash scripts/denial-ime-harden.sh check` = ALL-PASS）

| 判据 | 读数 |
|---|---|
| fcitx5 user unit | `active`；uid 1001 实例数 = 1 |
| 当前 IM | `fcitx5-remote -n` = `rime` |
| 当前 Rime 方案 | `busctl --user call org.fcitx.Fcitx5 /rime org.fcitx.Fcitx.Rime1 GetCurrentSchema` = `"luna_pinyin_simp"` |
| `ListAllSchemas` | `as 4 "luna_pinyin_simp" "luna_pinyin" "luna_pinyin_fluency" "stroke"` |
| profile | `DefaultIM=rime`、`Items/0 Name=rime` |
| `build/default.yaml` schema_list 首位 | `luna_pinyin_simp`（部署已再生，`default.custom` 时间戳 1797608815） |
| `missing input schema` 告警 | 当前实例启动以来计数 **0** |
| unit 守门 | `ExecStartPre=/usr/local/libexec/fcitx5-profile-guard.sh` 在位 |

旁证：23:46:56 加固重启后 fcitx5 active（PID 52646）；23:47 另有一个 root 起的 fcitx5（PID 53301，`user@0.service` 下，
别的 lane 的测试实例，不共享 xuqianhui1001 的 DBus session），`check` 的实例计数已限定 uid 1001。

### 6.3 回退

```sh
# 设备侧（root）
cp /etc/systemd/user/fcitx5.service.bak-20261218 /etc/systemd/user/fcitx5.service
cp /home/xuqianhui1001/.config/fcitx5/profile.bak-20261218 /home/xuqianhui1001/.config/fcitx5/profile
rm -f /home/xuqianhui1001/.local/share/fcitx5/rime/default.custom.yaml /usr/local/libexec/fcitx5-profile-guard.sh
# 按 #619 顺序重启 fcitx5（停 → kill 残留 → 起）
```
