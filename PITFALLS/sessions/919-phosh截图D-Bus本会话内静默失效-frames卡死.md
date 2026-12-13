# #919 phosh 的 `org.gnome.Shell.Screenshot` 会在同一会话内**静默失效**（`(false,'')`、无日志），`grim` 正常

**现象（2026-12-13 r93，16:2x 现查）**：设备上对 `org.gnome.Shell.Screenshot` 的 5 次调用
（`Screenshot false false /tmp/x.png`、`Screenshot true false …`、`ScreenshotArea 100 100 400 400 …`，
分别在 `/tmp`、`~/Pictures/Screenshots`）**全部**返回 `(false, '')` 且不产出文件；
同一时刻 `grim /tmp/x.png` 成功（515722 B PNG），`wf-recorder` 区域/全屏录制也正常。
r92（`reports/t132-device-land-r92-20261213.md` §C3，12:16:31）同一条命令是 `(true, '/tmp/r92-shot-121631.png')`。

**判读（phosh 0.59 源码级）**：`src/screenshot-manager.c`
- `handle_screenshot()` → `phosh_screenshot_manager_do_screenshot()` 失败即 `complete(FALSE, "")`（**无日志、无错误串**）。
- `do_screenshot()` 只有两个静默失败分支：`self->wl_scm == NULL`（无 screencopy 支持）与 **`self->frames != NULL`（上一张还没完成）**。
- 判别依据：`wl_scm == NULL` 时 `phosh_screenshot_manager_take_screenshot()`（QS 磁贴走的入口）会在
  `self->frames->copy_to_clipboard = …` **空指针崩 phosh**；本会话 `phosh` pid 1976 自 11:08:35 未重启 ⇒ 不是这支。
  ⇒ **`self->frames` 卡死**：某次截图起了 screencopy 请求但帧没回齐，且 phosh 没有失败清理路径（上游缺陷）。
- `journalctl --user` 里 `screencopy failed! 0x…`（11:18:42）来自 `toplevel-thumbnail.c:89`（应用缩略图），**与截图无关**，别拿它当证据。

**纪律**：
- **①** 机判用**截图一律走 `grim` / `slurp`**（本机稳），不要把 `org.gnome.Shell.Screenshot` 当作可复现的取证通道；
   依赖它的 QS 磁贴（C1）与键盘截图键（C4）在**卡死后会静默无效**——判 C1/C4 前先做一次 D-Bus 自检。
- **②** 自检命令（每条 <1 s，看是否 `(true, …)`）：
   `su -l xuqianhui1001 -c "XDG_RUNTIME_DIR=/run/user/1001 gdbus call --session --dest org.gnome.Shell.Screenshot --object-path /org/gnome/Shell/Screenshot --method org.gnome.Shell.Screenshot.Screenshot false false /tmp/sc.png"`
- **③** 解除 = **重启会话**（phosh 进程内状态），并带 `G_MESSAGES_DEBUG=all` 复现一次以定位是哪个 screencopy 请求没回
   （候选：录屏 `wf-recorder` 与 phosh 截图同时占 screencopy；待下一轮用「录屏中按截图」做 A/B 判）。
- **④** 上游价值：`do_screenshot()` 的分支无日志 + 失败不清理 `self->frames` ⇒ 可提 phosh MR（加 `g_warning` + 失败清 frames）。


## 2026-12-13 r94 订正（设备窗实测，同会话重启后）

- **可复现的真机制 = 目标文件已存在**：同一路径第二次调用 ⇒ `(false, '<path>')`（**第二参是路径，不是空串**），
  且**只有 `G_MESSAGES_DEBUG=all` 才有日志**：`Failed to create screenshot …: 打开文件…出错：文件已存在`。
  换新文件名 ⇒ **`(true, '<path>')`**，**录屏中（wf-recorder/screencopy 占用中）也照样成功**（`/tmp/r94B2.png` 93678 B）。
- ⇒ 原文「`self->frames` 卡死」**降级为未证实**：r93 的 5 次连续调用很可能撞了已存在的目标路径（第一次 `/tmp/x.png` 就未必是新的），
  `(false,'')` 里的空串也无法在 r94 复现。**「重启会话解除」这一步可能是把文件名问题一起带走了**（本次重启后新路径全绿）。
- **纪律更新**：机判走 `grim` 不变；但判 QS 磁贴/键盘键前，先确认**目标路径不存在**（磁贴用的是时间戳名，天然不撞）。
- 上面「解除 = 重启会话」的结论保留但降级为「若确有空串形态再按此处理」。
