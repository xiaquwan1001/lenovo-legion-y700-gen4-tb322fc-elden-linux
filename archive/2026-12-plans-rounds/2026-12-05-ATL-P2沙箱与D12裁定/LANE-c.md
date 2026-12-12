# LANE c — ATL P2：bwrap 沙箱 + `.desktop` 桌面集成（2026-12-05）

- 产出：`scripts/atl-sandbox.sh`(467 行) / `scripts/atl-desktop.sh`(240 行) / `reports/atl-p2-sandbox-20261205.md`(13741 B) / `out/atl-p2-20261205/`。
- 沙箱：bwrap 根只含 `/usr` `/etc`（+usr 软链）+ ro 绑定 ATL 前缀/art/APK；可写区 = per-apk `appdata|art-cache|home|tmp`；
  `--dev-bind /dev`、`--proc /proc`、`--unshare-pid`；共享 `/tmp/.X11-unix`、`$XDG_RUNTIME_DIR`、`/tmp/vscreen/<profile>/run`；断网要显式 `--net`。
- 显示隔离：外层 `env -u WAYLAND_DISPLAY -u DISPLAY` + 只认 vscreen `lob-remake` + 内层两条断言（`REFUSE` ⇒ exit 2）。
- 真跑：`demo_app.apk` ⇒ `stage=5-window attribution=ran_ok window_hit=1`，`window_hits=|demo_application|3465972`，
  截图 `out/atl-p2-20261205/demo_app/window-{12,18}.png`（2560×1440，实渲染 "hello PoC world!"）；未碰 `:0`。
- 桌面集成：`--install` 落 `share/applications/atl-<stem>.desktop` + `bin/atl-<stem>`（Exec 走沙箱包装器，不指向裸 ATL）；
  安装→卸载后 `find` 回到只有前缀本身、`--residue` rc=0。
- 残留判据：`--residue` rc0=干净 / rc1=列出残留 / rc2=前缀不存在；伪造残留（`applications/fake.desktop` + `data/leftover`）实测 rc=1。
- self-test：`atl-sandbox` 7 条（3 条 `NEG`：写只读前缀被拒、WAYLAND_DISPLAY 非空 REFUSE、DISPLAY=:0 REFUSE）；
  `atl-desktop` 8 条（4 条 `NEG`：Exec 不含裸 ATL、伪造残留 rc=1、前缀不存在 rc=2）。均离线、非 GUI、<0.3 s。
- 门：`bash .pi/plans/2026-12-05-ATL-P2沙箱与D12裁定/gate.sh --lane c` ⇒ rc=0。
- 回滚：删 `out/atl-p2-20261205/` + 两脚本；`--uninstall` 后 `--residue` 必 rc=0；`~/.local/atl-20261204` 全程只读（探针未落盘）。
- 缺口（报告 §8）：`--net` 语义按「加隔离」实现待确认；非机密性沙箱（`$XDG_RUNTIME_DIR` 整目录共享）；只测了纯 Java 的 `demo_app`。
- 收尾：`vscreen residue` 孤儿 0；`ps -eo pid,comm | grep -c '[a]ndroid'`=0；零设备写、零外发、未碰 SSOT。
