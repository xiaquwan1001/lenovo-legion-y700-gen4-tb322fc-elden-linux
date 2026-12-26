# 平板完整 Mobian + Phosh 软件包与 fcitx5/虚拟键盘落地（2026-12-21）

- 设备：TB322FC / elden（`root@192.168.7.1`），Linux `7.4.0-rc6-debug-vk189-...`，Debian forky/sid，用户 `xuqianhui1001`。
- 目标（用户交办）：装完整 Mobian 包 + phosh mobile 所需包，确保 fcitx5 与虚拟键盘正常使用。
- 全部设备写入经 `scripts/device-lock.sh`；未动内核/槽位/GPT/传感器状态。

## 0. 结论（数字先行）

| 项 | 结果 |
|---|---|
| 已装包数 | dpkg `ii` **1119 → 1565**（+446；apt 0 移除 / 0 升级） |
| Mobian meta | `mobian-base 0.5.6`、`mobian-phosh-base/-extras 0.5.6`、`mobian-phosh 0.5.6`、`mobian-phone-base 0.5.6`、`mobian-phosh-phone 0.5.6` 全 installed |
| Phosh meta | `phosh-core/full/phone/pim/tablet 57.1`、`phosh 0.59.0-1+b1`、`phoc 0.59.0-1`、`phosh-osk-stevia(-uim) 0.59.0-1` 全 installed；另 `phosh-tour/games/wallpapers/plugins/mobile-settings` 在 |
| fcitx5 | `fcitx5 5.1.25-2` + `fcitx5-rime 5.1.17-1` + `rime-data-luna-pinyin 0.0~git20261121.84685a7-1`；user unit **enabled + active**，`--disable waylandim`（不抢 IM 槽） |
| fcitx5 端到端 | GTK 测试窗（`GTK_IM_MODULE=fcitx`）+ uinput 真键盘注入 `nihao space enter` → 输出 **`你好\n`**（`e4 bd a0 e5 a5 bd 0a`） |
| 虚拟键盘（stevia） | 点输入框自动弹出；布局菜单含 **中国 (py)**（`uim-pinyin 1:2.0.0-3`）；OSK 点键 `nihao` + 点候选 → target entry `TEXT=6 你好` |
| 持久化 | `/etc/dconf/db/local` + `local.d/00-elden-ime`（`screen-keyboard-enabled=true` 已锁 + `sources=[('xkb','us'),('ibus','uim:cn')]` + `ignore-hw-keyboards=true`） |
| 已知残留 | `iio-sensor-proxy.service` failed（既有 B34，未动传感器安全态） |

## 1. 源与包

- `/etc/apt/sources.list.d/mobian.sources` 原已存在（`forky main`，`signed-by=/usr/share/keyrings/mobian-archive-keyring.gpg`）；补装 `mobian-archive-keyring 20251117.0` 后 `apt-get update` 命中 `repo.mobian.org forky`。
- `/etc/apt/preferences.d/mobian-pin`：`Pin: release o=Mobian` → **Pin-Priority 100**，确保同名包优先 Debian sid（不让 Mobian 覆盖桌面栈）。
- Debian sid 的 onnxruntime 过渡缺口（`libonnxruntime1.23` 仍依赖 `libonnxruntime-providers (= 1.23.2+dfsg-6.1+b1)` 而 sid 索引已只发 1.32）：从 USTC pool 取回同版 `libonnxruntime-providers_1.23.2+dfsg-6.1+b1_arm64.deb` 安装并补 `libdnnl3.6`；随后 `apt-get check` rc=0。
- 安装命令：`apt-get install -y -o Dpkg::Options::=--force-confold mobian-phosh phosh-tablet phosh-phone`（**432 新包**，550.4 MiB 下载，0 移除/0 升级），再 `mobian-phosh-phone`（+2 包）。
- 前置备份：`/root/pre-mobian-20261220/`（`sources.list`、`sources.list.d/`、`preferences.d/`、`dpkg-selections.txt` 1119 行）。

## 2. fcitx5（Rime 简体）

- `rime-data-luna-pinyin` 装上后写 `~xuqianhui1001/.local/share/fcitx5/rime/default.custom.yaml`（`schema_list`: `luna_pinyin_simp` 优先）。
- `/usr/local/libexec/fcitx5-profile-guard.sh`（启动前把 profile 钉回 `DefaultIM=rime`，防 PITFALLS #619）；`/etc/systemd/user/fcitx5.service` 加 `ExecStartPre=`，备份 `.bak-20261220`；`ExecStart=/usr/bin/fcitx5 -r --disable waylandim`。
- `systemctl --user enable --now fcitx5.service`（用户 1001）；日志：`Using Wayland native input method protocol: 0`、`Loaded addon rime`，`sm.puri.OSK0` owner 仍是 `phosh-osk-stevi`。
- 端到端：`zenity --entry` 以 `GTK_IM_MODULE=fcitx` 启动，root uinput 键注入 `nihao space enter` → `/tmp/fcitx-ime-out.txt` = `e4 bd a0 e5 a5 bd 0a`（`你好\n`）。
- 口径：GTK 应用默认不设 `GTK_IM_MODULE`（保 OSK 自动弹，既有 /etc/environment.d/50-elden-ime.conf 注释）；Qt 走 `QT_IM_MODULE=fcitx`，需要 fcitx 的 GTK 应用单独传 `GTK_IM_MODULE=fcitx`。

## 3. 虚拟键盘（stevia + uim-pinyin）

- `phosh-osk-stevia-uim 0.59.0-1`、`uim-pinyin 1:2.0.0-3` 已装（随 phosh-core 推荐/安装自带）。
- 用户 gsettings：`sources=[('xkb','us'),('ibus','uim:cn')]`、`screen-keyboard-enabled=true`、`mobi.phosh.osk ignore-hw-keyboards=true`、`mobi.phosh.osk.Completers default=''`（免 pipe 旧链）。
- 防冷启回落（既有 r144 观察）：`/etc/dconf/profile/user` 加 `system-db:local`，`/etc/dconf/db/local.d/00-elden-ime` 写上述键 + `locks/00-elden-ime` 锁 `screen-keyboard-enabled`，`dconf update` + `sync`。
- 真机读数：
  - 逻辑屏 950×595（`wlr-randr`: 1904x3040 Transform 90 Scale 3.199）；`device-ctl tap` 点应用网格搜索框 → OSK 自动弹出（grab `out/device-ctl/20261221-102450/grab.png`）。
  - globe 菜单出现 `English (US)` / `中国 (py)`（grab `…102527/grab.png`）；切中国 (py) → `中国 (py)` 布局 + 右上 `英/中` 切换（`…102535/grab.png`）。
  - 点 OSK 键 `n i h a o` 产生拼音候选条（`…103557/grab.png`），点首候选 `好` 后 GTK4 target `TEXT=6 你好`（`elden-osk-flow-target --dump`），流程闭环。
- 测试用小工具 `uinput-touch` 已部署 `/usr/local/bin/uinput-touch`（`device-ctl --install-uinput`，sha `f1f874e8…`）；测试靶子/临时文件已清理，OSK 已 `SetVisible false`。

## 4. 未动 / 回退

- 未动：内核、boot 槽、GPT、传感器服务（`elden-sensorspd` 仍 active、`iio-sensor-proxy` failed 既有）；未重启设备。
- 包回退：`apt-get remove --purge mobian-phosh mobian-phosh-base mobian-phosh-extras mobian-phosh-phone mobian-phone-base mobian-base phosh-full phosh-phone phosh-pim phosh-tablet phosh-core`（谨慎，会留依赖）；精确还原 selections 用 `/root/pre-mobian-20261220/dpkg-selections.txt`。
- IME 回退：停用 `fcitx5.service`；删除 `/etc/dconf/db/local.d/00-elden-ime*` 后 `dconf update`；`~/.local/share/fcitx5/rime/default.custom.yaml` 删除即可回到原 Rime 默认。
