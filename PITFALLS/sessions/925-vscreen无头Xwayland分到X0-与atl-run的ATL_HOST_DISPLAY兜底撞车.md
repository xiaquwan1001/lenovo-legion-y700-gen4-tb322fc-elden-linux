# #925 `vscreen start` 的无头 Xwayland 会抢 `:0`，撞上 `atl-run.sh` 的 `ATL_HOST_DISPLAY` 兜底 ⇒ 首次运行被自家闸 `REFUSE` 拦下

**现象（2026-12-13 r96 ATL lane 收尾补跑，2026-12-14 06:0x CST）**

- `scripts/atl-run.sh` 的显示隔离闸按设计要拒「`DISPLAY` 等于宿主桌面」，兜底值 = `ATL_HOST_DISPLAY=${ATL_HOST_DISPLAY:-:0}`。
- 本轮 `vscreen start lob-remake` 之后，`/tmp/.X11-unix/X0` 由**本用户** 06:06 新建；sway 日志 `WLR_BACKENDS: headless`
  ⇒ 这个 `:0` 是**无头 profile 的 Xwayland**，不是用户桌面。夹具仍按兜底判 `DISPLAY=:0` = 宿主桌面 ⇒ `REFUSE`，一次都没跑。
- 真桌面在 gdm greeter 上其实是 `:1024` / `:1025`。

**机制**

- 两套「谁说 `:0`」的假设不一致：`vscreen` 给无头 Xwayland 分 display 号时可能落到 `:0`；`atl-run.sh` 则把 `:0`
  当成宿主桌面写死为兜底 ⇒ 两种含义撞车。**误伤**（真无头屏被拒）与**误放行**（真桌面恰是 `:0` 时兜底失效）都可能发生。

**判据 / 处置**

- 判据：闸打 `REFUSE: DISPLAY=:0 …` 时，先看 `/tmp/.X11-unix/X0` 的属主与 `vscreen` profile 的 sway 日志
  （`WLR_BACKENDS: headless` = 无头屏，不是用户桌面）。
- 处置（当前可用）：显式 `ATL_HOST_DISPLAY=:1024 scripts/atl-run.sh …`（传真桌面的 display 号）。
- 正解（待改）：`vscreen` 只分配 `:1` 以上的号，或夹具改成「按 `X0` 的属主 + 是否有 gdm/oem 会话」判宿主桌面；
  改哪一边都要同时补一条阴性对照（真桌面 display 仍被拒）。

**指针**：`reports/atl-forge-r96-20261213.md` §7 SKIP③（原始读数）· `scripts/atl-run.sh`（`ATL_HOST_DISPLAY` 兜底与 `REFUSE` 分支）·
`archive/20261219-reports-old/t105-atl-p1-20261204.md`（显示隔离事故与纠正，本条是它的第二个边界）
