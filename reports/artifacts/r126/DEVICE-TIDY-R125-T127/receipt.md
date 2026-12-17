# 回执 — r126 lane B · DEVICE-TIDY-R125-T127（2026-12-17）

## 1. 结论

**PASS（① r125 render unit 对齐 + 在线 verify F 项漂移消除；② T127 cursor-capture 上机 + 真机正/负对照 + OSK0.Visible A/B 采样；收尾安全态全绿）**

- ① `packaging/elden-userland/out/units/systemd/wifi-assoc-scan-rescue.service`（render 产物，sha `3aeffa23…4341271`）
  已部署到设备 `/etc/systemd/system/wifi-assoc-scan-rescue.service`（先备份 r123 手落版 `a33c7c62…` → 设备 `/root/wifi-assoc-scan-rescue.service.r123-bak-20261217` 与 `out/device-tidy-r126-20261217/backup/`），
  `daemon-reload` rc=0；`systemctl show`：`ActiveState=active / SubState=running / UnitFileState=enabled / MainPID=75583`（服务未重启，进程未中断）。
  在线 `bash packaging/elden-userland/tools/verify.sh`：**部署前 FAIL=49 WARN=0 → 部署后 FAIL=48 WARN=0**，恰好消除
  `FAIL /etc/systemd/system/wifi-assoc-scan-rescue.service: 设备上的单元与渲染产物不一致（设备 a33c7c62… / 渲染 3aeffa23…）` 一条；
  余 48 条为既有无关漂移（`/init` 1、`net-selfheal.sh` 1、`elden-pinyin` aux 22 + shards 22、`greetd.service` 1、F3 xdpyinfo 1），与 r125 §5 预告一致（该 unit 之外无新增）。
- ② `cursor-capture`：先装 `out/tools-r79/cursor-capture`（sha `45f92872…`）→ `--selftest` **25/25 PASS**，但真机抓帧 **rc=6**
  （`compositor advertised no readable shm format for the capture (need ARGB8888 or XRGB8888)`）。WAYLAND_DEBUG 实测 phoc 只发
  `ext_image_copy_capture_session_v1.shm_format(0x34324258 = WL_SHM_FORMAT_XBGR8888 'XB24')`（dmabuf 才有 AR24/XR24）⇒ 根因 =
  wlroots GLES2 在 Mali/panfrost 上 `preferred_read_format=DRM_FORMAT_XBGR8888`，而 cursor-capture.c 只认 ARGB8888/XRGB8888 且不接 dmabuf。
  经 supervisor 裁定 **B**：最小改 `tools/cursor-capture.c` 增加 `WL_SHM_FORMAT_XBGR8888` 接受与解码（保留原 ARGB8888/XRGB8888；`--selftest` 仍 **25/25 PASS**）；
  重建 `out/tools-r79/cursor-capture`（sha `5c786f3e…`，76512 B）并复装设备 `/usr/local/bin/cursor-capture`（旧件备份 `45f92872…`）。
  **真机正/负对照**：`wlrctl pointer move` 定位逻辑 `(317,506)`（物理 `(951,1518)`，scale 3 / Transform normal）后：
  - 阳性：`cursor-capture`（默认 PAINT_CURSORS）vs `--no-cursors` 在光标区差 **920 px**、最大通道差 **765**，bbox `(948,1518)–(990,1587)`（42×69 px）；两次默认抓帧逐字节相同（稳定）。
  - 阴性：同一 920 px 光标掩膜内，`grim` 帧 `>200` 亮像素 **0 个**（均值最大通道 22.0、最大 80；光标核心掩膜 560 px 上 grim 均值 9.5 ≈ 无光标帧 10.8）；光标只在带 PAINT_CURSORS 的 cursor-capture 中出现。
- ② `OSK0.Visible` A/B（`ignore-hw-keyboards=true`，编辑 `gnome-text-editor /tmp/r126-osk.txt`，每次点击前 `SetVisible false` 并核 false，`wlrctl pointer click` 逻辑 `(317,700)`）：
  - **A 臂**（`ydotool.service` active、`ydotoold`=1、`/proc/bus/input/devices` I:=8、ds-probe `capabilities 4 / keyboard yes`）：点击文本区 → `Visible=true`（A1/A2 两次均 true，可重复）。
  - **B 臂**（`systemctl --user stop ydotool.service` rc=0、inactive、`ydotoold`=0、I:=7、ds-probe `capabilities 0 / keyboard no`）：停服务后未点击时 `Visible=true`（焦点仍在文本输入，能力变更触发重显，已记录）；隐藏后点击文本区 → `Visible=true`（B1/B2 两次均 true）。
  - **判读**：`ignore-hw-keyboards=true` 下 **OSK 不被 ydotoold 的虚拟键盘能力压制** —— 与 stevia `pos-hw-tracker.c` 一致（`ignore_hw_kb=true ⇒ allow_active=TRUE`），两臂点击均可弹；即 T127 §2「`ignore-hw-keyboards=true` 时 OSK 是否真被压」= **否**（该档本身豁免硬件键盘检测）。
  - 恢复自证：`start ydotool.service` rc=0；A 臂态回到 active / ydotoold=1 / I:=8 / capabilities 4 / keyboard yes；关编辑器（pid 杀，`gnome-text` 计数 0）；`Visible=false`；`ignore-hw-keyboards=true`；`cursor-size=24`、`cursor-theme='Adwaita'` 原值。
- 收尾：`ustcnet:wlan0:activated`（wlan0 connected，IPv4 `114.214.185.238`）、`wifi-scan-refresh` active、`wifi-assoc-scan-rescue` active/**enabled**、
  `systemctl --failed`=0、`ydotool.service` active、`mobi.phosh.OSK.service` active、`OSK0.Visible=false`、toplevels 空、`device-lock --status`=free。
- 零越界：未 commit/push；未改 `TASKS/**`、`INDEX.md`、`packaging/**`；无口令明文；设备侧临时件 `/tmp/r126-*` 已清。

## 2. 产物路径

| 类 | 路径 |
|---|---|
| 报告 | `reports/device-tidy-r126-20261217.md` |
| 本回执 | `reports/artifacts/r126/DEVICE-TIDY-R125-T127/receipt.md` |
| 步骤日志 | `reports/artifacts/r126/DEVICE-TIDY-R125-T127/{01-unit-deploy,02-cursor-capture,03-cursor-capture-rebuild,04-cursor-ab-clean,05-osk-visible-ab,06-osk-visible-ab-clean,07-final-state}.log` |
| 主机备份 | `out/device-tidy-r126-20261217/backup/{wifi-assoc-scan-rescue.service.r123-before-r126.bak,cursor-capture.r79-old-45f92872}` |
| 真机帧（cursor） | `out/device-tidy-r126-20261217/shots3/{grim_clean,grim_after_restore,cc_nc,cc_cur,cc_cur_b}.png`；`shots/{grim1}.png`、`shots2/`（含早期状态污染帧，见报告 §2.4） |
| 真机帧（OSK） | `out/device-tidy-r126-20261217/shots3/{osk_editor_open,osk_A_click1,osk_A_click2,osk_B_click1,osk_B_click2,osk2_A1,osk2_A2,osk2_B1,osk2_B2}.png` |
| 补丁 | `out/device-tidy-r126-20261217/cursor-capture-xbgr8888.patch`（= `git diff tools/cursor-capture.c`） |
| 构建日志 | `out/device-tidy-r126-20261217/{build-host,build-cross}.log` |
| 设备侧编排脚本 | `out/device-tidy-r126-20261217/step-{a-r125,b-cursor,b2-cursor,b3-cursor,d-osk,d2-osk,e-final}.sh` |

## 3. 关键数字

- 设备 unit sha：改前 `a33c7c62a56d59742296fa7592af320f4c2be1420110ea53a369043dc8366ba0`（537 B，r123 手落）→ 改后 `3aeffa23b96d8b05ebeb876a64423212dbc14a8d47018d3c7af84c58f4341271`（653 B）= 主机 render 产物 sha；`/etc/conf.d/wifi-assoc-scan-rescue`（`c4ff730d…`）与 `/usr/local/sbin/wifi-assoc-scan-rescue.sh`（`50724b4c…`）双端同 sha，未动。
- 在线 verify：`verify_before_rc=1 FAIL=49 WARN=0`；`verify_after_rc=1 FAIL=48 WARN=0`；`wifi-assoc-scan-rescue.service` FAIL 行消失；余 48 条见报告 §1.3。`git status --short packaging/` = 0 行（`verify.sh` 的 render 未改仓库文件）。
- cursor-capture：旧件 sha `45f92872f6d0c3421d7f4beedd4e8ed8aa3472a05f0aa6e3cb21f877f29ccf61` → 新件 `5c786f3e9ad9ce4abedade6399d4b0833f95fccb6cdfbce3559e838a453459db`（均 76512 B，aarch64）；`--selftest` 设备侧/主机侧均 **PASS 25 passed, 0 failed**。
- 真机帧：`cc_cur`/`cc_cur_b` sha `f6ddc199…`（一致）；`cc_nc` sha `d00fde58…`；`grim_clean`=`grim_after_restore`（sha `567a3e17…`，1904×3042，硬件光标恢复后 grim 仍无光标）；cursor-capture 帧 1904×3040。
- 光标掩膜：920 px，bbox `(948,1518,990,1587)`；`cc_cur` 掩膜内均值最大通道 161.2（450 px >200）；`cc_nc` 25.0；`grim` 22.0 / max 80 / >200 计数 **0**；核心掩膜（Δ>300，560 px）grim 9.5 ≈ cc_nc 10.8。
- `wlrctl pointer move` 口径：相对位移；`-20000,-20000` 夹到角落再 `+317,+506` 落逻辑 `(317,506)`（物理 `(951,1518)`，scale 3）；光标 bbox 左上 `(948,1518)`（热点偏移 ~1 逻辑 px）。
- OSK：`ignore-hw-keyboards=true`（全程未变）；A 臂 `Visible`：false→(click)true→(hide)false→(click)true；B 臂：停后 true→(hide)false→(click)true→(hide)false→(click)true；恢复后 active/1/8/caps 4；`Visible=false`。
- 收尾：`systemctl --failed`=0；lock free；uname 未变 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（uptime 5:40，未重启）。

## 4. 复现命令

```bash
cd /home/xuqianhui/y700-elden

# 0) 锁与基线
scripts/device-lock.sh --status
timeout -k 5 20 ssh -o BatchMode=yes root@192.168.7.1 'sha256sum /etc/systemd/system/wifi-assoc-scan-rescue.service /usr/local/bin/cursor-capture'

# 1) r125 unit 部署 + 在线 verify（部署前后对照）
timeout -k 10 600 scripts/device-lock.sh -w 1800 bash out/device-tidy-r126-20261217/step-a-r125.sh
#    或最小回退：把 backup 的 a33c7c62… 放回 /etc/systemd/system/ 后 systemctl daemon-reload
#    scripts/device-ctl put out/device-tidy-r126-20261217/backup/wifi-assoc-scan-rescue.service.r123-before-r126.bak \
#      /etc/systemd/system/wifi-assoc-scan-rescue.service --mode 644 --owner root:root

# 2) cursor-capture 重建 + 上机 + 真机正/负对照
timeout -k 10 180 bash scripts/build-cursor-capture.sh          # host selftest 25/25
timeout -k 10 180 bash scripts/build-cursor-capture.sh --cross  # aarch64 → out/tools-r79/cursor-capture
timeout -k 10 600 scripts/device-lock.sh -w 1800 bash out/device-tidy-r126-20261217/step-b2-cursor.sh
timeout -k 10 600 scripts/device-lock.sh -w 1800 bash out/device-tidy-r126-20261217/step-b3-cursor.sh
#    像素判读（主机 python3 + PIL）见报告 §2.5 命令

# 3) OSK0.Visible A/B
timeout -k 10 600 scripts/device-lock.sh -w 1800 bash out/device-tidy-r126-20261217/step-d2-osk.sh

# 4) 收尾自证
timeout -k 10 300 scripts/device-lock.sh -w 1800 bash out/device-tidy-r126-20261217/step-e-final.sh
scripts/device-lock.sh --status

# 5) 写面自证
git diff --cached --name-only | wc -l     # 期望 0
git status --short | head
```
