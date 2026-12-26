# popup-probe — 最小 IM 客户端探针（TESTPLAN T2/T3/T5 用）

`zwp_input_method_v2` 侧最小 Wayland 客户端：bind `zwp_input_method_manager_v2` →
`get_input_method(seat)` →（activate 语境下）`get_input_popup_surface(wl_surface)` →
attach 棋盘 buffer（320×96，品红/绿）→ commit。收到 SIGTERM 干净退出。

## 构建

```sh
./build.sh    # wayland-scanner 生成协议代码（XML 来自
              # /opt/elden/arm64-sid/build-phoc-mr-20261128/protocols/input-method-unstable-v2.xml，
              # 本机 /usr/share 只有 v1）+ aarch64-linux-gnu-gcc --sysroot=out/sysroot-trixie-arm64
              # 链接目标 = 设备系统 libwayland-client 1.23.1（无 RPATH/RUNPATH，NEEDED 仅
              # libwayland-client.so.0 + libc）
```

构建前 `build-slot take armlinux-phosh:popup-probe --jobs 2`，退出时按槽位 id `drop`。

## 上机命令（设备 root@192.168.7.1）

```sh
scripts/device-lock.sh -w 900 bash -c '
scp patches-userland/phoc-ime-popup-20261129/probe/popup-probe root@192.168.7.1:/tmp/
ssh root@192.168.7.1 "chmod +x /tmp/popup-probe
  # IM 座位可能被 phosh-osk-stevia 占用（gnome-session 秒级 respawn）：
  # 探针遇 im.unavailable 每 300ms 重试（最多 40 次）；必要时先 kill stevia 抢窗口
  XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 setsid /tmp/popup-probe --popup \
    > /tmp/t2.log 2>&1 &
  sleep 2
  su xuqianhui1001 -c \"XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 foot --working-directory=/tmp &\"
  sleep 10
  kill -TERM \$(cat /tmp/probe.pid)'
```

## 模式

| 参数 | 行为 | 对应用例 |
|---|---|---|
| `--popup`（默认） | activate 后建 popup + commit buffer | T2 |
| `--no-popup` | 完整 activate 流程但不建 popup | T2 阴性对照 |
| `--forbid-popup` | 只 bind manager + get_input_method | T1 级阴性 |
| `--teardown-after N` | N 秒后 destroy popup + IM 对象 | T5 |
| `--grab` | 附加 grab_keyboard（默认关，避免抢 foot 按键） | — |

## 证据行（grep 友好）

- `PROBE:` 生命周期（bind / get_input_method / activate / deactivate / retry / clean exit）
- `T2-EVIDENCE: popup requested (get_input_popup_surface) + buffer attached + committed`
- `T3-EVIDENCE: popup.text_input_rectangle x=… y=… w=… h=…`
- `T5-EVIDENCE: destroying popup surface` / `shutting down`

协议级客观证据一律以 `WAYLAND_DEBUG=1` 输出为准（探针日志与 DEBUG 行同流）。

## 已知事实（2026-11-29 上机实测）

- `zwp_input_popup_surface_v2` 在本协议版本（v1）**没有 configure 事件**，只有
  `text_input_rectangle` + `destroy`；TESTPLAN T2 所写「configure 序列」应按
  「popup surface 创建成功 + mapped（grim 可见像素）」理解。
- phoc 侧 activate 链（在役二进制反汇编确认）：`handle_text_input_enable` =
  relay->input_method 非空 && text_input focused_surface 非空 ⇒ `activate_osk`
  （**无 text_input_v3 version≥2 门**，与 build/phoc-mr-20261128 工作树源码不同）。
- IM 座位同一时刻只允许一个 input_method；后来者收 `unavailable`（phoc
  input-method-relay.c relay_handle_new_input_method）。stevia 由 gnome-session
  秒级 respawn，杀掉后会立即重占。
