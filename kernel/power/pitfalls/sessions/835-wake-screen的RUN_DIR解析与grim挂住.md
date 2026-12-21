## #835 `wake-screen.sh` 从 root 的 SSH 会话跑会把 `RUN_DIR` 解析成 `/run/user/0` ⇒ 恒 rc=3 假阴性；屏 DPMS=Off 时 `grim` 会**挂住**（无 timeout ⇒ ssh 一起卡死）

- 现象（2026-12-04 19:3x，D5 台账「设备只读回归 screenshot/topbar-color 两项红」复盘）：
  设备 `dpms=Off`、`bl_power=4`、`phoc`=1、`LockedHint=no`；`--quick` 里 `screenshot: grab rc=1 bytes=0` 与 `topbar-color` 红。
  `sh /usr/local/bin/elden-wake` 在设备上直接跑 → 恒 **rc=3「唤醒后仍不出帧 ⇒ 不是 idle 熄屏」**，与 #827 记录的「脚本治不了这一档」一致。
- 真因两条，都跟「判据自身」有关，不是 DPU/合成器：
  1. **`RUN_DIR` 继承错**：旧写法 `RUN_DIR=${XDG_RUNTIME_DIR:-/run/user/$UID_TARGET}`，而 root 的 ssh 会话里
     `XDG_RUNTIME_DIR=/run/user/0` ⇒ `as_user` 把 `YDOTOOL_SOCKET` 与 `WAYLAND_DISPLAY` 指到 root 的目录：
     注入因 socket 不存在静默失败、`grim` 连不到 `wayland-0` ⇒ 判定「不出帧」⇒ rc=3（判据假阴性）。
  2. **`grim` 在 `dpms=Off` 时挂住**：实测两个残留进程 `etime` = 4 min / 2 min 不返回，调用方 ssh 一起超时（rc=124）。
     脚本对 `grim` 没有 `timeout` ⇒ 一个「唤醒助手」自己能把联调卡死。
  对照证据：同一时刻手工 `setpriv --reuid=1001 … ydotool mousemove -- 520 520` **rc=0 且 dpms 立刻变 On**（注入本身没问题），
  `device-ctl key 116`（电源键）同样能点亮 ⇒ 屏与合成器都是好的。
- 修法（2026-12-04 落在 `scripts/wake-screen.sh`，设备部署件 `/usr/local/bin/elden-wake` 同步，sha `0fb5012b…`）：
  1. `RUN_DIR` 只认「显式 `RUN_DIR`」或「继承值恰好 = `/run/user/<UID_TARGET>`」，否则固定 `/run/user/<UID_TARGET>`；
  2. 每次抓帧套 `timeout -k 2 $GRAB_TIMEOUT`（默认 8 s），超时按「不出帧」处理；
  3. `ydotool` socket 不存在时**直接明说**并 rc=3（不再把环境问题说成「不是 idle 熄屏」）；
  4. `dpms == Off` 时**跳过首帧探针**先注入（省掉 8 s 白等）。
  实测：Off → 唤醒 **0.67 s** rc=0；On → 「屏已亮，无需唤醒」；`--selftest` 两断言绿。
- 判据（三态，别把二态当结论）：
  ① `dpms=On` 且 `grim` ≥ 60000 B ⇒ 屏亮；
  ② `dpms=Off`（同刻 `wlr-randr` 必为 `Enabled: no`，见 #827）⇒ 注入或 `wlr-randr --output DSI-1 --on` 后再判；
  ③ 注入后 `dpms` 仍 Off ⇒ 才按 DPU/会话那一类查。
- 一般化：**任何从 root ssh 调「以桌面用户身份」做的注入/抓帧，都必须显式钉 `XDG_RUNTIME_DIR=/run/user/<uid>`**；
  且 `grim`/`wlr-screencopy` 一类阻塞调用在熄屏态可能永不返回，一律套 `timeout`。
