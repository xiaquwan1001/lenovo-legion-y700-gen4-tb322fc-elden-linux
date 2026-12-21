# phoc extkbd 补丁的隔离验证（第七十七轮 lane C 的前置门，2026-12-11）

> 目标：在不进桌面会话的前提下，判定 `patches-userland/phoc-extkbd-virtual-kbd-20261211/` 是否还会触发
> `backend/libinput/keyboard.c:10: device_from_keyboard: Assertion 'kb->impl == &libinput_keyboard_impl' failed`
> （`PITFALLS #904` 的上机事故）。结论：**当前源码编出的件通过**；**16:00 那枚“已修”件其实是旧逻辑**（成因见 §4）。
> 本报告只覆盖“断言不再触发”这一面；`uinput` 假键盘判定的真机效果仍需上机（§5）。

## 1 配方（在设备上跑，机器本身不进会话）

```sh
# 设备侧：headless 合成器 + 一个 zwp_virtual_keyboard 客户端（wtype）
mkdir -p /tmp/xdgrun && chmod 700 /tmp/xdgrun
printf '[core]\n' > /tmp/phoc-hl.ini
XDG_RUNTIME_DIR=/tmp/xdgrun WLR_BACKENDS=headless WLR_RENDERER=pixman \
  <phoc-binary> -C /tmp/phoc-hl.ini --socket x-wl &   # 3 s 内起好
XDG_RUNTIME_DIR=/tmp/xdgrun WAYLAND_DISPLAY=x-wl timeout 10 wtype hello   # 触发虚拟键盘
# 判据 = phoc 进程仍活着（kill -0）+ 日志无 Assertion
```

- 主机侧入口：`scripts/device-lock.sh ssh root@192.168.7.1 'sh /tmp/iso-all.sh'`（脚本在下一节，逐行可复跑）。
- 为什么这条路等价：崩溃点在 `phoc_seat_has_hw_keyboard()` 遍历 `self->keyboards`，而该列表里**只有**非 libinput
  的 `zwp_virtual_keyboard` 时就已经能走到 `wlr_libinput_get_device_handle()`（`PITFALLS #904` 事故栈）。
  headless 下没有 libinput 设备，列表里恰好只剩这一个虚拟键盘 ⇒ 阴性/阳性都能复现。

## 2 三件套读数（2026-12-11 16:50 CST，全部实测）

| # | 二进制 | sha256（前 12） | 来源 | wtype | 进程存活 | 断言 |
|---|---|---|---|---|---|---|
| ① 阴性对照 | `/usr/bin/phoc`（在役） | `acfd3d9e75d4` | T125 指针补丁，无 extkbd | rc=0 | **活** | 无 |
| ② 阳性对照 | `out/…/phoc-extkbd` | `109518b45606` | 16:00 建（README 标“已改”） | rc=0 | **死** | `device_from_keyboard` |
| ③ 候选件 | `out/…/phoc-extkbd-v2` | `a9ea1617fbbe` | 当前工作树（16:49 重编，839 824 B） | rc=0 | **活** | 无 |

断言原文（②）：`phoc-extkbd: backend/libinput/keyboard.c:10: device_from_keyboard: ??? "kb->impl == &libinput_keyboard_impl" ???`

## 3 机制（已用 instrumented 件取证，不再是推断）

在 ③ 的源上临时插 `g_debug` 打出判据值（临时改动已回退，工作树 sha 复原 `f2d5d87f…`）：

```
DBGX hw_keyboard: name=wlr_virtual_keyboard_v1 is_libinput=0
DBGX hw_keyboard: is_keyboard=0
phoc-keyboard-DEBUG: Virtual keyboard in use, not switching layout
```

- `wlr_virtual_keyboard_v1` 是**非 libinput** 设备 ⇒ `is_keyboard()` 第一关返回 FALSE ⇒ 新版补丁直接 `return FALSE`，
  **永远走不到** `libinput_device_get_udev_device()`。这就是 ③ 不崩的原因。
- ② 崩在 `is_hw_keyboard → is_uinput → wlr_libinput_get_device_handle → device_from_keyboard`，说明这枚件里
  `is_uinput()` 仍在 `is_keyboard()` **之前**被调用 ⇒ 它是**旧逻辑**，不是 README 声称的修复版。
- 树内证据：坏件 mtime `16:00:55`，而「先判 is_keyboard」的提交 `e685087a47` 时间 `16:09:29`
  ⇒ **件比修复早 9 分钟**，即“改完没有重编”。

## 4 坏件成因（#903 的兄弟坑，新增判据）

`PITFALLS #903` 讲的是“工作树里躺未部署补丁被编进件”；这次方向相反：
**README 写了“已改、已重编”，但出件时间早于源码修复时间，件里是没有修复的旧逻辑。**
判据（可机检，已加进本轮 `gate.sh`）：

```sh
[ "$(stat -c %Y out/phoc-pointer-drag-r77/phoc-extkbd-v2)" -gt "$(stat -c %Y src/input-device.c)" ]
```

⇒ 以后凡“改了补丁再出件”，必须同时记 **件 mtime + 件 sha + 源文件 mtime**，并比较 mtime。

## 5 未验面（只能上机）

| 面 | 为什么隔离面判不了 | 上机判据 |
|---|---|---|
| `ydotoold` 的 uinput 键盘被判为 **非**物理键盘 | 需要真 libinput 设备；headless 后端不建 libinput | 上机后 `zphoc_device_state_v1` capabilities 的 KEYBOARD 位在 ydotool 活动的输入法下应为 **0** |
| 真 USB/蓝牙键盘仍**算**物理键盘 | 同上 | 插 USB 键盘 ⇒ KEYBOARD 位 1；拔掉 ⇒ 0 |
| 会话健康 | 隔离实例不进会话 | 1×phoc + 1×phosh + 1×OSK、`dpkg -V` 空、greetd active |

上机步骤（必须按此顺序，回滚面 = `acfd3d9e…`）：

```sh
scripts/device-lock.sh bash -c 'ssh root@192.168.7.1 "
  cp -a /usr/bin/phoc /root/bak-ux-r77/phoc-acfd3d9e-20261211.$(date +%s)
  cp -a /tmp/phoc-extkbd-v2 /usr/bin/phoc.new && mv -f /usr/bin/phoc.new /usr/bin/phoc
  systemctl reset-failed greetd && systemctl restart greetd"'
# 回滚：cp -a /root/bak-ux-r77/phoc-acfd3d9e-20261211 /usr/bin/phoc; systemctl reset-failed greetd; systemctl restart greetd
```

## 6 复跑命令（30 秒）

```sh
cd /home/xuqianhui/y700-elden
timeout -k 5 60 scp -q /tmp/xt/iso.sh /tmp/xt/iso-all.sh root@192.168.7.1:/tmp/
timeout -k 5 60 scp -q out/phoc-pointer-drag-r77/phoc-extkbd-v2 root@192.168.7.1:/tmp/
timeout -k 5 180 scripts/device-lock.sh ssh root@192.168.7.1 'sh /tmp/iso-all.sh'
```

`/tmp/xt/iso.sh` 的完整内容（`<bin> <label>` 两参数，`kill -0 $pid` 判活）：

```sh
mkdir -p /tmp/xdgrun; chmod 700 /tmp/xdgrun
XDG_RUNTIME_DIR=/tmp/xdgrun WLR_BACKENDS=headless WLR_RENDERER=pixman \
  "$1" -C /tmp/phoc-hl.ini --socket wl-$2 >/tmp/iso-$2.log 2>&1 &
pid=$!; sleep 3
XDG_RUNTIME_DIR=/tmp/xdgrun WAYLAND_DISPLAY=wl-$2 timeout 10 wtype hello >/dev/null 2>&1
sleep 1; kill -0 $pid 2>/dev/null && echo alive || echo DEAD
grep -E 'device_from_keyboard' /tmp/iso-$2.log
kill $pid 2>/dev/null
```

## 7 关联

- `PITFALLS #904`（事故与回滚纪律）、`#903`（件与源不一致的另一形态）、`#348`（ydotoold uinput 假键盘）。
- `patches-userland/phoc-extkbd-virtual-kbd-20261211/README.md`（已同步：候选件 = `a9ea1617…`；`109518b4…` 标废）。
- lane C 上机（`TASKS/next/T126.md` §2 第 3 条）⇒ 需要用户物理插拔一次外接键盘（`TASKS/HUMAN.md` H42 待建）。
