# 门户 Access 缺口根因：`mobi.phosh.Shell.Portal` 回 `UnknownMethod`（phosh 0.59.0-1）— 离线定位与修复草案 2026-12-28

> 任务单 = `t-20261228-3008ab`（`[phosh][host] 门户缺口根因 …`）。
> 来源证据 = `droidloom/reports/droidloom-74-userland-review-20261228.md` §0/§1.2 与
> `droidloom/reports/artifacts/droidloom-74-userland-20261228/logs/{13,14,15,16}-*.txt`。
> **零设备（未连平板）、零外网、零外发、零子代理、零 git commit/push**。状态词只用「已实证 / 未证实 / 未上机 / 未解」。
> 证据快照 = `phosh/reports/artifacts/portal-access-20261228/`。
> host 自检脚本 = `phosh/shell/scripts/portal-access-unknownmethod-selftest.sh`。
> 修复草案 = `phosh/shell/drafts/portal-access-guard-20261228/`（候选 conf + 补丁）。

---

## 0 结论（先数字）

1. **1 个真根因（源码级，已实证）**：phosh 0.59.0 `src/portal-access-manager.c:100-102`——
   `handle_access_dialog()` 里 `if (self->app_auth_prompt != NULL) { return FALSE; }`。
   Access 门户对象是 **gdbus-codegen skeleton**（`PhoshDBusImplPortalAccessSkeleton`），
   handler 返回 `FALSE` 时 skeleton 自己发
   `org.freedesktop.DBus.Error.UnknownMethod: "Method AccessDialog is not implemented on interface
   org.freedesktop.impl.portal.Access"`（`/usr/share/glib-2.0/codegen/codegen.py:3911`）。
   ⇒ **该错误串不是「缺方法 / 缺后端 / 版本缺件 / conf 选错」，而是「已有一个未关闭的授权对话框」被误报成 UnknownMethod**
   （源码本意是 `PORTAL_ACCESS_DIALOG_ALREADY_OPEN = 2`，见同一文件 `:20-22`，但 guard 分支直接 `return FALSE` 而非回 2）。
2. **4 条独立证据互相咬合**（§2）：设备 dbus-monitor 文案逐字一致；phosh 0.59.0 源码 guard 行号；skeleton 生成器文案
   （`codegen.py:3911`）；**本机复现精确命中同一串**（handler FALSE → 同串；TRUE → `(uint32 0, @a{sv} {})`）。
3. **1 个触发条件（已实证，设备日志坐实）**：phosh 名下存在**遗留未关闭的授权请求对象**
   `/org/freedesktop/portal/desktop/request/1_383/droidloom1`（老 sender `:1_383` 的 droidloom-devices 实例，`logs/13`）
   ⇒ 说明更早某次 `AccessDialog` **已越过 guard** 建成 prompt 并导出请求对象，但该 prompt 直到本轮取证时仍未被关闭；
   同窗 `ScreenSaver.GetActive = (true,)`、屏 `dpms=Off`（`logs/14` 尾部），而 prompt 的可见性绑的是
   `visible = !shell.locked`（`portal-access-manager.c:131-134`）⇒ 对话框不可见、无人应答；
   prompt 只在 `closed` 信号里清（`:125-129`、`:71-73`），`PhoshPortalAccessManager` 与 phosh 进程同寿（`shell.c:923`）
   ⇒ **之后所有 `AccessDialog` 调用都命中 guard ⇒ 每次都是 UnknownMethod**（客户端每 3 s 重试，见 `logs/15`）。
4. **2 个次生发现**：
   - `src/portal-request.c:118-123`：`self->exported = TRUE;` 写在 `g_dbus_interface_skeleton_export()` **失败**分支里
     ⇒ 导出成功时标记仍 `FALSE`，`phosh_portal_request_unexport()` 与 `Request.Close` 的处理形同虚设，请求对象残留
     （与第 3 条看到的遗留对象吻合）。
   - 本报告顺带更正 `droidloom-74-userland-review-20261228.md` §1.2 的一条探针口径：`logs/16` 的
     `strings /usr/bin/phosh` 打的是**不存在的路径**（phosh 实际在 `/usr/libexec/phosh`，见 `logs/16` 的 `Exe=`），
     `logs/14` 那两行 `AccessDialog` / `org.freedesktop.impl.portal.Access` 来自被同名 grep 的
     `xdg-desktop-portal-gtk`（host 同版本 1.15.3 实测命中），**不是** phosh 二进制。⇒「phosh 侧无实现线索」是探针路径错。
5. **3 条修复路径**（§4，均带验证命令 / 风险 / 回滚）：A = 把 `Access` 后端切到 `gtk`（派生 conf，最小、不动包）；
   B = 修 phosh 的 guard（回 2 而非 FALSE）+ `portal-request.c` 导出标记（补丁草案，`patch --dry-run` 已验可套，未编译未上机）；
   C = 现场验证法（屏亮+解锁后让首个 prompt 可见并点「允许」，用来把「guard 卡死」与「对话框根本没弹」分开）。
6. **4 项未证实/未上机**（§7）：修复后的端到端相机取流**未上机**；`gtk` 后端 Access 对话框在 phosh 会话/锁屏态下的可交互性
   **未上机**；xdp 授权通过后是否写入 `PermissionStore` `camera` 表**未证实**（本轮不外发/不连设备，未现查）；
   补丁**未编译/未上机**（只做了 `patch --dry-run` 与源码级一致性检查）。

---

## 1 先否掉三条常见误判（逐条对设备读数）

| 误判 | 判据 | 结论 |
|---|---|---|
| 「conf 选错了后端 / 优先级问题」 | 设备 `/usr/share/xdg-desktop-portal/phosh-portals.conf` = `default=phrosh;phosh;gtk;` + `org.freedesktop.impl.portal.Access=phosh-shell;`（`logs/13`）；`/usr/share/xdg-desktop-portal/portals/phosh-shell.portal` = `DBusName=mobi.phosh.Shell.Portal` + `Interfaces=org.freedesktop.impl.portal.Access` + `UseIn=phosh`（`logs/02`）。两份文件都由 **phosh 包**安装（0.59.0 `data/meson.build:130-137` + `debian/phosh.install`），不是 `xdg-desktop-portal-phosh`。 | 选择**正确**：xdp 确实按 conf 打到 `:1.23`（`/usr/libexec/phosh`, pid 1734，`mobi.phosh.Shell.Portal` 属主，`logs/16`） |
| 「方法名/签名对不上 ⇒ UnknownMethod」 | `logs/14` 的 introspection：`org.freedesktop.impl.portal.Access`（interface）`.AccessDialog method osssssa{sv} ua{sv}`，与 `src/dbus/org.freedesktop.impl.portal.xml` 逐 arg 相同；`logs/15` 实抓调用实参 = object path + 5 个 string + `a{sv}`，正是 `osssssa{sv}` | 签名**一致**，不是签名错 |
| 「phosh 没实现 Access，需要另一个后端/包/版本」 | `src/portal-access-manager.c` 在 0.58.0 与 0.59.0 **逐字节相同**，`handle_access_dialog` 在 `iface_init` 里接线（`:140-144`）；phosh 二进制（0.59.0 自编件）含 `AccessDialog` / `org.freedesktop.impl.portal.Access` / `mobi.phosh.Shell.Portal` / `Method %s is not implemented on interface %s`（`selftest-binary-0590.txt`） | **已实现**，且骨架与 handler 都在；报错来自运行期 guard，不是缺件 |

> 补充：xdp **不会**在后端报错时换下一个后端——`logs/15` 里只有向 `:1.23` 的调用与回包，无第二个后端尝试；
> host 1.21.1 二进制里的 `Choosing gtk.portal for org.freedesktop.impl.portal.Access as a last-resort fallback`
> 是 xdp 的 last-resort fallback 文案（`phosh/reports/artifacts/gtk-10837-rootcause-20261227/job-7592520-…-trace.log:3735`，
> 出现在没有 conf 映射的容器里）；设备侧 `phosh-portals.conf` 显式指定了 `phosh-shell`，不走该回退。
> 所以「把 gtk 加进 `Access=` 列表第二位」没用，必须**换掉**首后端（见路径 A）。

---

## 2 根因（为什么 XML 声明了 `AccessDialog` 却回 `UnknownMethod`）

### 2.1 源码（phosh 0.59.0，sha256 见证据快照）

`src/portal-access-manager.c`：

| 行 | 内容 | 作用 |
|---|---|---|
| `20-22` | `GRANTED 0 / DENIED 1 / ALREADY_OPEN 2` | 作者本意：已有对话框时回 **2** |
| `43-48` | `G_DEFINE_TYPE_WITH_CODE(... PHOSH_DBUS_TYPE_IMPL_PORTAL_ACCESS_SKELETON, G_IMPLEMENT_INTERFACE(...))` | 该对象是 **gdbus-codegen skeleton** |
| `100-102` | `if (self->app_auth_prompt != NULL) { return FALSE; }` | **根因行**：已有未关闭 prompt → handler 返回 FALSE |
| `115-123` | `self->app_auth_prompt = PHOSH_APP_AUTH_PROMPT(phosh_app_auth_prompt_new(...))` | prompt 在这里建 |
| `125-129` | `g_signal_connect_object(self->app_auth_prompt, "closed", …)` | prompt **只在 closed 信号**里被清（`:71-73` `g_clear_pointer`） |
| `131-134` | `g_object_bind_property(phosh_shell_get_default(), "locked", self->app_auth_prompt, "visible", SYNC_CREATE \| INVERT_BOOLEAN)` | **锁屏/屏灭时 prompt 不可见**（但对象仍在，仍占 guard） |
| `136-137` | `phosh_portal_request_export(...); return TRUE;` | 只有越过 guard 才会导出请求对象 |

`shell.c:923`：`priv->portal_access_manager = phosh_portal_access_manager_new ();` 一次创建、与 phosh 同寿
⇒ 一旦 prompt 卡住，**直到 phosh 进程重启都不会恢复**。

### 2.2 skeleton 把 handler 的 FALSE 翻成 UnknownMethod（机制证据）

`/usr/share/glib-2.0/codegen/codegen.py:3908-3911`（系统文件；skeleton 模板）：

```c
  g_value_init (&return_value, G_TYPE_BOOLEAN);
  g_signal_emitv (paramv, signal_id, 0, &return_value);
  if (!g_value_get_boolean (&return_value))
    g_dbus_method_invocation_return_error (invocation, G_DBUS_ERROR, G_DBUS_ERROR_UNKNOWN_METHOD,
        "Method %s is not implemented on interface %s", method_name, interface_name);
```

生成代码的注释也写明（`testportal.c:1431`）：「If no signal handler handles the invocation, the
`G_DBUS_ERROR_UNKNOWN_METHOD` error is returned.」⇒ 这就是设备上那句错误串的来源；`libgio` 本身没有这个字面量
（宿主 libgio 2.88 实测：`strings /usr/lib/x86_64-linux-gnu/libgio-2.0.so.0 | grep 'not implemented on interface'` 空），
只可能在 gdbus-codegen 生成的 skeleton 里。

### 2.3 host 可执行复现（精确命中同一串）

`phosh/shell/scripts/portal-access-unknownmethod-selftest.sh`（默认模式）用 phosh 自己的
`org.freedesktop.impl.portal.xml` 生成 skeleton，按 phosh 的方式实现 `handle_access_dialog`，
用 `busy` 布尔模拟 `self->app_auth_prompt != NULL`：

```
busy=TRUE  (phosh: app_auth_prompt != NULL) -> ERROR name=g-dbus-error-quark message=GDBus.Error:org.freedesktop.DBus.Error.UnknownMethod: Method AccessDialog is not implemented on interface org.freedesktop.impl.portal.Access
busy=FALSE (prompt free) -> OK reply=(uint32 0, @a{sv} {})
PASS[repro] ×2，rc=0
```

设备侧原文（`logs/15`）：

```
error … sender=:1.23 -> destination=:1.73 error_name=org.freedesktop.DBus.Error.UnknownMethod reply_serial=1257
   string "Method AccessDialog is not implemented on interface org.freedesktop.impl.portal.Access"
```

逐字一致 ⇒ 设备上的 `UnknownMethod` 就是这条 guard 路径。

---

## 3 触发条件链（设备读数逐条）

1. **遗留请求对象**（`logs/13`，`busctl --user tree mobi.phosh.Shell.Portal`）：
   `/org/freedesktop/portal/desktop/request/1_383/droidloom1`。该对象只在
   `portal-access-manager.c:136`（越过 guard 之后）导出 ⇒ **老 sender `:1_383` 的调用成功建过 prompt**。
2. **prompt 未被关闭**：`logs/14` 尾部 `gdbus call … org.gnome.ScreenSaver.GetActive` → `(true,)`；
   同刻屏态 `dpms=Off / bl_power=4 / fb_blank=4`。按 `:131-134`，locked 时 prompt `visible=FALSE`
   ⇒ 没人在屏上点过「允许/拒绝」，`closed` 永不发，`app_auth_prompt` 永不释放。
3. **旧客户端已死、新客户端仍被 guard 挡**：`logs/15` 现调用方是 `:1.474`（`request/1_474/droidloom28`），
   每次都被 `:1.23` 立刻回 UnknownMethod（0.2 ms，非超时），每 3 s 一轮。
4. **xdp 侧不换后端**：上一节；`droidloom-devices` 得到 `camera access was not granted`
   （`logs/13`/`logs/15` 尾部 journal），与 droidloom-74 报告 §1.2 的 `camera=0→0` 一致。
5. **次生残留**（`portal-request.c:118-123` 的 `exported` 置位写反）：即使 xdp 发 `Request.Close`，
   `handle_close` 里的 `unexport` 也因 `exported==FALSE` 直接跳过 ⇒ 请求对象长期留在树上（与第 1 条吻合）。

> 判读口径：以上第 1-5 条只用到设备既有取证日志与 phosh 0.59.0 源，未新增设备动作。
> 「哪一次调用最早建出 prompt」属未证实（`journalctl` 里只有最近 10 条，`logs/14`）；但不影响根因判定。

---

## 4 修复路径（≥2，均含验证命令 / 风险 / 回滚）

> 共同验证前置（**设备侧动作，本轮未执行，属后续设备窗/用户批准**；host 本轮只跑静态与机制自检）：

```sh
# 0) 现态只读核对（与 droidloom 74 的 logs/13-16 同口径）
U=xuqianhui1001; UE="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
runuser -u $U -- env $UE busctl --user tree mobi.phosh.Shell.Portal           # 看是否已有 request/<sender>/<token> 遗留
runuser -u $U -- env $UE busctl --user introspect mobi.phosh.Shell.Portal /org/freedesktop/portal/desktop
runuser -u $U -- env $UE gdbus call --session --dest org.gnome.ScreenSaver --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.GetActive
cat /usr/share/xdg-desktop-portal/phosh-portals.conf                          # 现态 Access=phosh-shell
# 行 1) 抓调用与回包（期望修复后不再是 UnknownMethod）
runuser -u $U -- env $UE timeout 15 dbus-monitor --session "interface='org.freedesktop.impl.portal.Access'" &
runuser -u $U -- env $UE systemctl --user restart droidloom-devices.service
# 行 2) 权限落库读回（期望首次授权后出现 camera 条目）
runuser -u $U -- env $UE busctl --user call org.freedesktop.impl.portal.PermissionStore \
  /org/freedesktop/impl/portal/PermissionStore org.freedesktop.impl.portal.PermissionStore.Lookup s camera s camera
# 行 3) 相机数（细胞侧）
adb ... shell dumpsys media.camera | grep -i 'Number of camera devices'
```

### 路径 A（最小、可回滚、不动包）：把 `Access` 后端切到 `gtk`

- **原理**：`xdg-desktop-portal-gtk 1.15.3-2+b1`（设备已在跑，pid 2764）**确实实现 AccessDialog**：
  `gtk.portal` 的 `Interfaces=` 含 `org.freedesktop.impl.portal.Access`（`logs/02`）；host 起同版本 1.15.3 的
  `/usr/libexec/xdg-desktop-portal-gtk` 实测 introspection = `org.freedesktop.impl.portal.Access` / `.AccessDialog osssssa{sv} ua{sv}`
  （`selftest-conf-gtk.txt`）。换到 gtk 后端就绕开 phosh 的「已有 prompt → FALSE」陷阱。
- **做法（派生 conf，不动 `/usr/share` 原件）**：把 `phosh` 0.59.0 自带 `phosh-portals.conf` 整份派生为
  **首后端 `gtk`**（候选件：`phosh/shell/drafts/portal-access-guard-20261228/phosh-portals.conf`，
  仅改 `org.freedesktop.impl.portal.Access=gtk;`）。落点二选一（优先级高者在先，见 `portals.conf(5)`）：
  - 单用户：`~/.config/xdg-desktop-portal/phosh-portals.conf`（设备用户 `xuqianhui1001`；**必须整份**，xdp 不做多文件合并）
  - 全用户：`/etc/xdg-desktop-portal/phosh-portals.conf`（设备当前无 `/etc/xdg-desktop-portal/`，`logs/13`）
  - 改后：`systemctl --user restart xdg-desktop-portal`（必须重启前端让它重新选后端）。
- **风险**：
  1. gtk 后端对话框是 GTK 窗口（不是 phosh 的 `PhoshSystemModalDialog`），锁屏/灭屏态下是否会浮在锁屏上、是否可交互
     **未上机**；至少不会再被 phosh 的 guard 卡成 UnknownMethod。
  2. `phosh` 包升级会用包内 `phosh-portals.conf` 覆盖 `/usr/share` 原件（但用户/`/etc` 派生件不受影响）；
     不要在 `/usr/share` 原地改（升级即丢，且属未登记写）。
  3. 其它走 Access 的调用方也一起改到 gtk 后端（同一后端），属预期内的一致性变化。
- **验证**：`bash phosh/shell/scripts/portal-access-unknownmethod-selftest.sh --conf <派生conf> --portals-dir <设备 /usr/share/xdg-desktop-portal/portals>`
  （host 已对候选件 + host portals 跑过 PASS，`selftest-conf-gtk.txt`）+ 共同验证前置行 1/2/3：
  dbus-monitor 里应看到 xdp → `:1.76`/`org.freedesktop.impl.portal.desktop.gtk` 的 `AccessDialog` 调用与 `(uint32 …, a{sv} …)` 回包。
- **回滚**：删派生件（`rm -f ~/.config/xdg-desktop-portal/phosh-portals.conf` 或 `/etc/xdg-desktop-portal/phosh-portals.conf`）+
  `systemctl --user restart xdg-desktop-portal`，读回 `/usr/share` 原件未动（`dpkg -V phosh` 应无输出）。

### 路径 B（上游/自建 phosh 件）：修 guard 应答 + `portal-request` 导出标记

- **原理**：把「已有对话框」按作者本意回 **2**（`PORTAL_ACCESS_DIALOG_ALREADY_OPEN`）而不是 `return FALSE`；
  同时修 `portal-request.c` 的 `exported` 置位（否则 `Close`/`unexport` 永远不生效，残留请求对象）。
- **草案**：`phosh/shell/drafts/portal-access-guard-20261228/0001-portal-access-answer-already-open.patch`
  （2 处 hunk：`src/portal-access-manager.c` guard 分支 `complete_access_dialog(..., ALREADY_OPEN(2), {})` + `return TRUE`；
  `src/portal-request.c` `exported = TRUE` 移到 `else` 分支）。`patch --dry-run -p1 -d <phosh 0.59.0 源>` 已过（rc=0）；
  **未编译、未上机**。
- **注意（此路径单独上不够用）**：回 2 仍是失败应答（xdp 把 2 当 "other" 报给调用方），只是错误从 UnknownMethod 变成
  「already open」；要真正放行，**还必须让卡住的 prompt 消失**：客户端断开时应销毁 prompt（目前没有 sender vanish 清理），
  或由用户解锁后把那个对话框答掉，或重启 phosh 进程。⇒ 路径 B 若要做成上游 MR，应连同「sender 消失 / Request.Close
  时销毁或应答 prompt」一起提（本轮只落最小 guard 草案，不做未批准的更大改动）。
- **构建/部署路线（若批准上机）**：本仓既有入口 `phosh/scripts/build-phosh-arm64.sh`（`VER=0.59.0 PATCH=<草案目录>`，
  走 chroot `arm64-sid`；它会联网取 Debian pool 源，本轮**未跑**）；装设备按 AGENTS：自编件替发行版同名二进制必须
  `dpkg-divert --divert /usr/libexec/phosh.dpkg-dist` + `apt-mark hold`（PITFALLS #654）。
- **验证**：仍用共同验证前置行 1/2/3；期望 dbus-monitor 里第二个并发调用得到 `(uint32 2, …)` 而非 UnknownMethod；
  首个对话框在屏亮+解锁后可见并可点。**均未上机**。
- **回滚**：`dpkg-divert --remove /usr/libexec/phosh` 并放回 `phosh.dpkg-dist` 原件（或 `apt install --reinstall phosh=0.59.0-1+b1`），
  `apt-mark unhold phosh`。

### 路径 C（不改包、不改配置的现场验证法 / 临时绕过）

- **做法**（设备侧）：先 `ScreenSaver.SetActive(false)` 唤醒+解锁（`fixture` 已有此门，见 droidloom-74 报告 §2.3），
  确认 `ScreenSaver.GetActive=false`、`dpms=On`，**再**让 droidloom-devices 发起首次 `AccessDialog`；
  若 phosh 里已有遗留 prompt（`busctl --user tree mobi.phosh.Shell.Portal` 看到 `request/*`），先重启会话/`mobi.phosh.Shell.service`
  或重启设备清掉（读回确认 `request/*` 为空）。
- **用途**：把「guard 卡死（UnknownMethod）」与「对话框根本没弹/不可见」分开；也是 A/B 修好前的临时验证门。
- **风险**：重启 `mobi.phosh.Shell.service` 会重起桌面壳（会话级中断）；属设备写动作，本轮未做、需设备窗与用户批准。
- **回滚**：无持久改动（重启后自动恢复原态）。

> **范围外、待裁决**（droidloom-74 报告 §5 已列为待裁）：预置 `PermissionStore` `camera` 条目（等价绕过用户授权对话框）。
> 本轮不推荐也不实施，只在报告登记；若采用需先确认 xdp 1.22.1 的 Access→PermissionStore 写法与键格式（**未证实**）。

---

## 5 本机自检（host 可执行，已跑，rc=0）

脚本：`phosh/shell/scripts/portal-access-unknownmethod-selftest.sh`（四种模式，零设备零网络）

| 模式 | 命令 | 结果 |
|---|---|---|
| 机制复现 | `bash phosh/shell/scripts/portal-access-unknownmethod-selftest.sh` | **PASS**（2 条断言，rc=0）：busy=TRUE → 逐字命中设备 UnknownMethod 串；busy=FALSE → `(uint32 0, @a{sv} {})` |
| 源树静态判据 | `… --source /opt/elden/arm64-sid/build-phosh-baseline/src` | **PASS**（4 条 + 1 NOTE，rc=0）：`:100-102` guard、`phosh-shell.portal`、`phosh-portals.conf`、XML；NOTE = `portal-request.c` 导出标记写反 |
| 二进制判据 | `… --binary /opt/elden/arm64-sid/build-phosh-baseline/build/src/phosh` | **PASS**（4 条字符串命中，rc=0）：`Method %s is not implemented on interface %s` 等 |
| 候选 conf 判据 | `… --conf phosh/shell/drafts/portal-access-guard-20261228/phosh-portals.conf --portals-dir /usr/share/xdg-desktop-portal/portals` | **PASS**（rc=0）：`Access=gtk;` 首后端 `gtk.portal` 声明 Access |

原始输出：`phosh/reports/artifacts/portal-access-20261228/selftest-{repro,source-0590,binary-0590,conf-gtk}.txt`；
源码摘录与 sha256：`…/phosh-0590-source-excerpts.txt`。

补充 host 旁证（非脚本）：`strings /usr/libexec/xdg-desktop-portal-gtk`（1.15.3）命中 `AccessDialog` + `org.freedesktop.impl.portal.Access`；
`dbus-run-session` 里起 `/usr/libexec/xdg-desktop-portal-gtk` 后 `busctl --user introspect org.freedesktop.impl.portal.desktop.gtk
/org/freedesktop/portal/desktop` 得 `org.freedesktop.impl.portal.Access` / `.AccessDialog osssssa{sv} → ua{sv}`。

---

## 6 对 droidloom-74 报告 §1.2 的一处更正

`droidloom-74-userland-review-20261228.md` §1.2 写「`strings /usr/libexec/xdg-desktop-portal-phosh` 在 phosh 侧无
`AccessDialog` 实现线索」。核对设备脚本 `droidloom/.../device-scripts/probe-access-who.sh` 与 `probe-access-backend2.sh`：

- `probe-access-who.sh` 的 `strings /usr/bin/phosh` —— 该路径**不存在**（`logs/16` 自己给出 `Exe=/usr/libexec/phosh`）⇒ 空输出是路径错；
- `probe-access-backend2.sh` 里 grep 的两个文件是 `xdg-desktop-portal-phosh` 与 `xdg-desktop-portal-gtk`（不含 phosh 本体），
  host 同版本 gtk 1.15.3 实测命中那两行 ⇒ `logs/14` 的 `AccessDialog` 两行来自 **gtk 后端**，不归 phosh。

结论不变（phosh 侧确实「实现存在但运行期回错」），但**举证要换成**：phosh 0.59.0 源码 `portal-access-manager.c` +
gdbus-codegen skeleton 机制 + 本次 host 复现，而不是那两个 strings 探针。

---

## 7 未证实 / 未上机 / 边界

- **未上机**：路径 A（gtk 后端 Access 对话框在 phosh+锁屏/灭屏态的实际交互）、路径 B（补丁未编译未上机）、
  修复后相机 `AccessCamera` → `OpenPipeWireRemote` 取流全链；**均未上机**。
- **未证实**：xdp 1.22.1 在 AccessDialog 返回 0 后是否/如何把授权写进 `PermissionStore` `camera` 表
  （设备现态 `PermissionStore.List camera` 为空数组是结果，不是因果；本轮无设备、无外网，未读 xdp 1.22.1 源）。
- **未证实**：`:1_383` 那次成功调用发生在何时/是否因当时屏灭或锁屏而未答（journal 只留最近 10 条）。
- **未做**：未连设备、未改任何设备文件/配置、未重启服务、未编译 phosh、未外发（邮件/MR/issue/评论）、未 commit/push、未派子代理。
- **边界**：本报告只判 Access 门户这一个接口与 phosh 0.59.0 这一版本；`phrosh`（Rust 门户）与 Access 无关（其 `.portal` 只列
  Account/AppChooser/FileChooser/Wallpaper）。

---

## 8 证据清单

| 路径 | 内容 |
|---|---|
| `phosh/reports/artifacts/portal-access-20261228/selftest-repro.txt` | host 机制复现输出（busy=TRUE→UnknownMethod 逐字同串；FALSE→(0, {})） |
| `…/selftest-source-0590.txt` | phosh 0.59.0 源树 4 条静态判据 + `portal-request.c` NOTE + 5 文件 sha256 |
| `…/selftest-binary-0590.txt` | 0.59.0 `phosh` ELF 的 4 条 strings 命中 + `codegen.py:3911` 出处 |
| `…/selftest-conf-gtk.txt` | 候选 `phosh-portals.conf` 判据 + host gtk 1.15.3 的 Access introspection 旁证 |
| `…/phosh-0590-source-excerpts.txt` | `portal-access-manager.c:20-22,40-48,77-145`、`portal-request.c:110-124`、`phosh-shell.portal`、`phosh-portals.conf`、`data/meson.build:130-137`、Access XML 摘录 |
| `phosh/shell/scripts/portal-access-unknownmethod-selftest.sh` | host 自检脚本（4 模式：机制复现 / 源树 / 二进制 / 候选 conf） |
| `phosh/shell/drafts/portal-access-guard-20261228/phosh-portals.conf` | 路径 A 候选派生 conf（Access=gtk;，整份） |
| `phosh/shell/drafts/portal-access-guard-20261228/0001-portal-access-answer-already-open.patch` | 路径 B 补丁草案（`patch --dry-run` rc=0） |
| `droidloom/reports/artifacts/droidloom-74-userland-20261228/logs/13-access-backend.txt` … `logs/16-access-who.txt` | 设备侧原始证据（只读引用，未改） |
| `droidloom/reports/droidloom-74-userland-review-20261228.md` §0/§1.2 | 来源报告（只读引用；§1.2 的 strings 口径更正见 §6） |
