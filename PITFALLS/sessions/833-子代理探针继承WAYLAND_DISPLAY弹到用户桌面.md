# #833 子代理的探针脚本继承用户会话 `WAYLAND_DISPLAY` ⇒ 测试窗口直接弹到用户 `:0` 桌面

**日期**：2026-12-04（T105 P1 / ATL 真实 APK 验证，第九轮 lane C 侦察阶段）
**类别**：自动化建窗 / 虚拟屏纪律（全局规则 16 的机检化）

## 事实

同一小时内用户先发现桌面反复出现陌生窗口（物理模拟类游戏、多点触控测试、纯演示窗口），我方查进程抓到现行：

```
$ ps -eo pid,args | grep -E 'bin/android-translation-layer'
2489022 timeout -k 5 40 /home/xuqianhui/.local/atl-20261204/bin/android-translation-layer \
        …/out/atl-20261204/src/atl_test_apks/gles3jni.apk -l com/android/gles3jni/GLES3JNIActivity
2489425 … sample_sdl2_app.apk -l org/libsdl/app/SDLActivity
2489883 … ndk_sample_endless_tunnel.apk -l android/app/NativeActivity
```

来源 = 子代理的**侦察探针**（不是交付夹具）`/tmp/atl-recon/probe.sh`、`probe2.sh`：脚本里只写了
`LD_LIBRARY_PATH`/`ANDROID_DATA`/`ANDROID_APP_DATA_DIR`，**没有** `unset WAYLAND_DISPLAY`、没有 `vscreen`：

```sh
timeout -k 5 "$TMO" "$P/bin/android-translation-layer" "$APK"
```

而同一条链上的 shell env 是（pi 本身跑在用户图形会话里）：

```
WAYLAND_DISPLAY=wayland-0  DISPLAY=:0  XDG_SESSION_TYPE=wayland
```

⇒ ATL 是 GTK4，拿 `wayland-0` 建窗 = 用户桌面；日志里 `onWindowFocusChanged - yay! hasFocus: true` 还表示**抢了焦点**。
用户观察到的三类窗口正好对应探针清单：`org.happysanta.gd_29`（Gravity Defied，物理模拟摩托）、
`com.leocardz.multitouch.test_19`（触点测试）、`demo_app`/`compose_demo_app`（纯窗口演示）。

## 为什么（不是"忘了"，是纪律没做成机检）

- **纪律只写在派单文字里**（"严禁在 `:0` 建可见窗口"），子代理把它理解成"交付夹具要用 vscreen"，
   侦察探针不算交付物 ⇒ 裸跑。
- **env 继承是隐式的**：`pi` 会话本身属于用户图形会话，任何 `bash` 工具调用都自带
   `WAYLAND_DISPLAY`/`DISPLAY`；这正是 #105（会话级自启）同族问题 —— 缺省继承，而不是缺省隔离。
- **窗口是"成功"的副作用**：ATL 走完 `onResume` 就说明跑起来了，脚本只要 `head -12` 输出，
   根本不等窗口收尸 ⇒ 弹窗时间短（40 s 超时）但会反复出现，用户只能看到"总是有"。

## 判据（可机检，含阴性控制）

- **跑前断言**（应写进任何建窗脚本）：

  ```sh
  [ -z "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] || [ -n "${VSCREEN_PROFILE:-}" ] || {
      echo "REFUSE: 未隔离图形会话（WAYLAND_DISPLAY=$WAYLAND_DISPLAY DISPLAY=$DISPLAY）"; exit 2; }
  ```

- **事后取证**：`ps -eo pid,args | grep -E '[b]in/android-translation-layer'` 命中即泄漏；
  阳性对照 = `vscreen list` 有 profile 且 `swaymsg -t get_tree` 在**该 profile** 里能看到 app_id。
- 阴性控制：把断言里的 `unset` 去掉再跑一次，必须出现窗口（否则断言恒绿、等于没装门）。

## 修法

- 建窗命令一律 `exec vscreen exec <profile> -- <cmd>`；临时/侦察脚本也必须同样处理，
  **不许**因为"只是探一下"就裸跑（`unset` 只算最低要求，不等于有虚拟屏）。
- 探针读数与交付夹具读数**同一隔离口径**：已泄漏的读数只能当近似，需在 vscreen 里复跑复核。
- 报告里必须贴 `vscreen list` 的一行与 `env -u` 证据，让复核方能查。

## 教训

"禁止在用户会话建窗"只有变成**脚本内断言**才拦得住；子代理/侦察探针与交付夹具共享同一隔离要求。
与 #105、全局规则 16（唯一入口 `vscreen`）成对。
