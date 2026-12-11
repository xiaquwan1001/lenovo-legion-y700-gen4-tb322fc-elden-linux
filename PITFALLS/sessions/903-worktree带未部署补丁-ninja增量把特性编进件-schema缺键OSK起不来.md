# #903 worktree 里躺着未部署的补丁时 `ninja` 增量重编会把它编进件（schema 缺键 ⇒ OSK 起不来）

- **症状**：为了给 OSK 的「下滑收起」加鼠标支持，只改了一行 `"touch-only", TRUE → FALSE` 后在现成
  worktree 里 `ninja` 重编并上机；**结果虚拟键盘彻底唤不醒**（tapping 输入框无反应），
  `busctl --user get-property sm.puri.OSK0 …` 报 `The name sm.puri.OSK0 was not provided by any .service files`，
  但 `ps` 里 `phoc`/`phosh` 都正常、会话不崩（所以第一眼像「输入法链坏了」而不是「二进制坏了」）。
- **成因**：那棵 worktree（`~/elden-cache/wt/stevia-rebase-20261202`）里除了已部署的 T116/T117，
  还躺着**从未部署**的 T118(4b) 补丁（`candidate-bar-only`：新增 1 个 gsettings 键 + 用它）。
  增量 `ninja` 把工作树**当前状态**编进去 ⇒ 件开始 `g_settings_get … "candidate-bar-only"`，
  而设备上的 `/usr/share/glib-2.0/schemas/mobi.phosh.osk.gschema.xml` 还是 11-14 的旧版，没有这个键：
  ```
  GLib-GIO-ERROR **: Settings schema 'mobi.phosh.osk' does not contain a key named 'candidate-bar-only'
  ```
  进程在 `main()` 早期就 abort ⇒ DBus 名永不出现 ⇒ phosh 的 osk-manager 找不到 OSK。
  件大小 2 279 576 B 与「T118 自己的出件 `db19015f…`」**完全相同**（2278216 + 1360 B），是最好认的指纹。
- **判据（怎么在 2 分钟内认出）**：
  ```sh
  # ① 件大小是否等于某个「只出件未部署」的产物
  stat -c%s /usr/bin/phosh-osk-stevia      # 期望 = 在役件的值，不是别的 out/ 产物的值
  # ② 拿会话用户手动起一次，看 main() 的报错（root + 空 HOME 只会多出 GVFS 警告，不影响判断）
  setpriv --reuid=1001 --regid=1001 --init-groups env XDG_RUNTIME_DIR=/run/user/1001 \
    WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus \
    timeout 8 /usr/bin/phosh-osk-stevia
  # ③ 二进制要的键是否在设备 schema 里
  grep -c '<key name="candidate-bar-only"' /usr/share/glib-2.0/schemas/mobi.phosh.osk.gschema.xml
  ```
- **修法（两个方向，本仓选前一个）**：
  1. **把未部署的补丁从构建树里撤掉再编**：`git apply -R <未部署补丁>` → `ninja` → 与在役件比对。
     本轮做了**逐字节回归**：撤掉 T118 两枚后重编得到 `733828df…`（= 上一个在役件，2 278 216 B），
     证明「树状态 = 在役件」，此后再加上自己那一行改动重编（`dd0e9ac3…`，同尺寸）才上机。
  2. 如果确实要上那枚特性：**schema 与二进制必须同批装**（`install data/*.gschema.xml
     → glib-compile-schemas /usr/share/glib-2.0/schemas`），否则就是本条。
- **纪律**：动别人 lane 的源树之前先 `git status` + 问一句「这些改动部署过没有」；
  上机判据里加一条 **「件 sha/尺寸 = 预期那一版」**，别只看 `dpkg -V` 空（它不是 dpkg 管的件，永远空）。
