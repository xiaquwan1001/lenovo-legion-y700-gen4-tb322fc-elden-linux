# AT-SPI 语义点选工具（`scripts/atspi-probe.*`）— 建置与实测

- 日期：2026-11-30
- 工单：F（新建 `scripts/atspi-probe.py`、`scripts/atspi-probe.sh`）
- 设备：`root@192.168.7.1`，Debian 13，phosh 0.59，user 会话 uid 1001，
  `XDG_RUNTIME_DIR=/run/user/1001`，a11y bus = `unix:path=/run/user/1001/at-spi/bus`
- 本轮设备侧动作：**只有只读枚举**（+ 文末「事故」一节记录的一次意外真发，见 §5）

## 1. 结论（一句话）

把「按坐标盲点」的三段式（猜坐标 → 注入 → grim 比对）换成 **按名字读树 + 按名字点动作**：
设备上 AT-SPI 树 **816 个节点 / 2 s 内遍历完**，其中 **211 个节点带动作**、**209 个是 phosh 的「点击」**
（面板、锁屏、OSK、app grid），而 **GTK4 列表行依旧 `GetActions=[]`** —— 与 `PITFALLS #799`
的判据完全一致：语义点选能救 GTK3/St 与 phosh 自有 UI，救不了 GTK4 行（那是 GTK4 自己的 a11y 缺口）。

## 2. 工具用法

### 2.1 `scripts/atspi-probe.py`（**设备侧**运行，python3 + Gio/gi）

```
atspi-probe.py [--bus ADDR] [--timeout-ms N] [--max-depth N] list [--grep NAME] [--actions-only] [--app APP] [--json]
atspi-probe.py [--bus ADDR] [--timeout-ms N] [--max-depth N] action --name NAME [--app APP] [--apply] [--json]
```

- `list`（默认）：每节点一行 `depth|app|role|name|actions|extents`
  - `actions` = `Action.GetActions()` 的动作名逗号串，无动作为 `-`
  - `extents` = `Component.GetExtents(SCREEN)` 的 `x,y,w,h`，取不到为 `-`
  - `name` 里的 `|` 与换行被替换，保证一行一条可被 `cut/awk` 吃
- `--grep NAME`：节点 `Name` 的**大小写不敏感子串**过滤（`--app` 同理）
- `--actions-only`：只列有动作的节点（就是「哪些东西能按名字点」的清单）
- `--json`：机器可读（`depth/app/role/name/actions/extents/bus/path`）
- `--max-depth`：默认 8（OSK 数字键在 depth 6，深度不足会漏）
- bus 解析顺序：`--bus` → `$ATSPI_BUS` → `$XDG_RUNTIME_DIR/at-spi/bus` → `/run/user/*/at-spi/bus` 首个
  （root 不在用户会话里，最后这条是常态路径）
- 接口用**方法**取，不用属性猜：`Accessible.GetRoleName` / `GetChildren`，属性只取 `Name`
  （历史报告 §13「Role 属性不可用」是**属性**不可用，方法可用；`Name` 属性可用）

`action` 语义：找**首个**名字匹配的节点 → 打印节点与动作 → **默认 dry-run（不发）**，`--apply` 才发 `DoAction 0`。

### 2.2 `scripts/atspi-probe.sh`（**宿主侧**包装）

```
scripts/atspi-probe.sh [--list] [--grep NAME] [--actions-only] [--app APP] [--max-depth N] [--json]
scripts/atspi-probe.sh --grep NAME --apply [--app APP]    # 真发（白名单）
scripts/atspi-probe.sh --name NAME                        # action 模式 dry-run
```

- 把 `.py` `scp` 到设备 **/tmp/atspi-probe.py** 再跑（设备侧只写 /tmp）；跑完即用即弃
- 设备访问全程套 `scripts/device-lock.sh`（独占设备），外层 `timeout -k 5 120`、设备侧
  `timeout -k 5 60`（`DEV_TIMEOUT` / `LOCAL_TIMEOUT` 可覆盖）
- 每次运行落盘 `out/atspi-probe/<YYYYmmdd-HHMMSS>/{result.txt,stderr.txt,lock.log,meta.txt,rc}`
- stdout = 纯结果（便于 `| head -20`、`| wc -l`），诊断行（`[atspi-probe] out=… rc=…`）走 stderr
- 退出码 = `.py` 的退出码原样透传

### 2.3 退出码与**安全白名单**

| rc | 含义 |
|----|------|
| 0 | 正常 |
| 2 | 用法错 |
| 3 | **被动作白名单拒绝**（非 phosh / 非点击类 / 关窗退出类） |
| 4 | `--name/--grep` 无匹配 |
| 5 | a11y bus / registry 不可达 |
| 6 | 命中了节点但它 `GetActions=[]`（GTK4 行，`PITFALLS #799`） |

`--apply` 三闸（任一不过 ⇒ rc 3 + 说明，**不发送**）：

1. `app` 必须严格等于 `phosh`（`gnome-control-center` 之类一律拒）；
2. 节点名**和**动作名都不得含 `关闭 / close / 退出 / quit`；
3. 动作名必须含 `点击 / click / press`。

> 闸 2 同时查**节点名**是实测逼出来的：phosh 自带的关闭按钮节点名是「关闭」而动作名只是「点击」，
> 只查动作名时 `--grep 关闭 --apply` 会**放行**（本轮真的放行过一次，见 §5）。

## 3. 实测输出（原样）

### 3.1 `bash scripts/atspi-probe.sh --list --grep 设置 | head -20`

```
1|gnome-control-center|window|设置|window.close,window.minimize,win.show-help-overlay,window.toggle-maximized,default.activate|0,0,1013,587
7|gnome-control-center|group|设置|-|0,0,253,587
```

只 2 行：cc 的 `设置` 窗口在，但**行级子节点没有生成**（cc 只暴露 window + 一个 group），
所以按工单要求补贴树头 20 行：

```
0|phosh|application|phosh|-|-
1|phosh|frame|phosh panel|-|0,0,1013,634
1|phosh|frame||-|0,0,1013,634
1|phosh|frame||-|0,0,1013,602
1|phosh|frame||-|0,0,1013,634
1|phosh|frame||-|0,0,1013,634
1|phosh|frame|phosh lockscreen|-|0,0,1013,651
2|phosh|panel||-|0,0,1013,651
3|phosh|panel||-|0,0,1013,651
3|phosh|filler||-|-2147483648,-2147483648,1,1
4|phosh|label|输入密码|-|-2147483648,-2147483648,1,1
4|phosh|password text||激活|-2147483648,-2147483648,1,1
4|phosh|panel||-|-2147483648,-2147483648,1,1
4|phosh|filler||-|-2147483648,-2147483648,1,1
5|phosh|button|解锁|点击|-2147483648,-2147483648,1,1
5|phosh|dial||-|-2147483648,-2147483648,1,1
6|phosh|button||点击|-2147483648,-2147483648,1,1
6|phosh|button||点击|-2147483648,-2147483648,1,1
6|phosh|button|9|点击|-2147483648,-2147483648,1,1
6|phosh|button|8|点击|-2147483648,-2147483648,1,1
```

### 3.2 `bash scripts/atspi-probe.sh --actions-only` → 行数

```
行数 = 211
```

按 app 分：

```
    209 phosh
      2 gnome-control-center
```

动作名词表：

```
    208 点击
      1 激活
      1 window.toggle-maximized
      1 window.minimize
      1 window.close
      1 win.show-help-overlay
      1 navigation.pop
      1 default.activate
```

**判读**：phosh 侧 209 个可点节点（远超「≥5」的预期），全部是 GTK3/St 的「点击」；
cc（GTK4）只有 **窗口级**通用动作（`window.close/minimize/toggle-maximized`）与一个
`navigation.pop`，**列表行仍然零动作** —— 与 `archive/20261219-reports-old/device-automation-inventory-20261130.md` §5/§13
及 `PITFALLS #799` 一致。全树遍历耗时 **~2 s**（含 ssh 往返）。

### 3.3 语法/编译门禁

```
$ bash -n scripts/atspi-probe.sh ; echo rc=$?
rc=0
$ python3 -m py_compile scripts/atspi-probe.py ; echo rc=$?      # 本地编（设备侧同样 python3.13 可编）
rc=0
```

### 3.4 dry-run / 白名单实测

正向 dry-run（phosh 可点节点，**不发**）：

```
$ bash scripts/atspi-probe.sh --name 解锁
node: app=phosh role=button name=解锁 bus=:1.62 path=/org/a11y/atspi/accessible/1148 extents=-2147483648,-2147483648,1,1
actions: 点击
chosen: 点击 (index 0)
whitelist: allowed — click-like action '点击' on phosh
dry-run: nothing sent (add --apply to fire DoAction 0)
rc=0
```

工单第 4 条的 `--grep 声音 --apply` —— 实测**没有**叫「声音」的节点（cc 本轮只暴露 window+group，
`声音` 行不存在），所以这是 rc=4（无匹配），不是 rc=3：

```
$ bash scripts/atspi-probe.sh --grep 声音 --apply
[atspi-probe] out=.../20261130-162544 rc=4
rc=4
```

白名单拒绝路径用**真实存在的匹配**另测两例（都是 rc=3、零发送）：

```
$ bash scripts/atspi-probe.sh --grep 关闭 --apply
node: app=phosh role=button name=关闭 bus=:1.62 path=/org/a11y/atspi/accessible/1032 extents=-2147483648,-2147483648,26,26
actions: 点击
chosen: 点击 (index 0)
whitelist: REFUSED — '关闭' names a window-closing/quitting verb ('关闭')
rc=3

$ bash scripts/atspi-probe.sh --grep 设置 --apply
node: app=gnome-control-center role=window name=设置 bus=:1.77 path=/org/gnome/Settings/a11y/b576d4d3_7db0_4d07_9cb0_c5e5cf250604 extents=0,0,1013,587
actions: window.close, window.minimize, win.show-help-overlay, window.toggle-maximized, default.activate
chosen: window.close (index 0)
whitelist: REFUSED — app='gnome-control-center' is not 'phosh'
rc=3
```

（`--grep 设置 --apply` 这一例还顺带说明闸 2 的必要性：cc 窗口的**首个**动作就是 `window.close`，
若只看 app 不看动作名，工具会先关窗。）

## 4. 哪些 UI 现在能按语义点（对比 #799 的坐标死路）

| UI 面 | AT-SPI 现态（本轮实测） | 语义点选 | 坐标注入（`uinput-touch`，#799） |
|---|---|---|---|
| phosh 面板 / 下拉快速设置 | `button` 带 `点击` | ✅ | ✅（能点，但要点对坐标） |
| 锁屏（解锁键 / OSK 数字键） | `button 解锁|点击`、digit `button|点击`（depth 6） | ✅ | ✅ |
| app grid / 收藏 / 卸载 / 隐藏应用 | 209 个 `点击`（含 `添加到收藏夹(F)` 等带加速键名的按钮） | ✅ | 半（要坐标 + grim 比对） |
| OSK（phosh-osk-stevia） | 暴露 1 节点 | ❌ 不能按名字（grep 文本输入应改走 `wtype`/IME，见 inventory §7a） | ✅ |
| cc（GTK4）窗口开关 | `window.close/minimize/toggle-maximized` 有动作 | ⚠️ 仅窗口级，且 `close` 被白名单禁止 | ✅ |
| **cc（GTK4）列表行**（`声音`/`移动网络`…） | `GetActions=[]` | ❌ **不存在**（rc=6） | ❌ 已证死路（字节不变的 grim、列表行不激活） |
| GTK4 行的子 label | 只有 `default.activate`/剪贴板类动作 | ❌ 不等于「激活该行」 | ❌ |

**结论**：AT-SPI 把「盲点」变成「点名」，但**行的激活**（GTK4）不是工具问题而是 GTK4 a11y 缺口；
这一面继续走 `PITFALLS #799` 的替代判据（键盘导航 + 焦点/标题断言），不要拿坐标注入当验收。

## 5. 事故记录（诚实披露，已修）

首次实现只对**动作名**做「关闭/退出」检查。`--grep 关闭 --apply` 命中的是 phosh 自身的关闭按钮：
节点名 `关闭`、动作名 `点击` ⇒ 判定 `allowed`，**真发了一次 `DoAction(0)`，返回 `true`**。
无可见副作用（该节点 `extents=(INT_MIN,INT_MIN,26,26)`，是隐藏/离屏层的按钮；cc 窗口仍在、
`wlrctl toplevel list` 仍显示 `org.gnome.Settings: 设置`，cc pid 950819 存活）。

修法：闸 2 改为**节点名 + 动作名**都查禁止词，复测 `--grep 关闭 --apply` ⇒ rc=3（§3.4 原文）。
本工单要求的「一次可选的无害 DoAction」因此视作**已用掉**，其后未再真发；
`DoAction` 能落地（返回 true）这一条也有证据了。

## 6. 数据可信度 / 坑（后续用这个工具前必读）

1. **`extents` 大多不可用**：211 个带动作节点里只有 **3 个**是真的矩形，其余
   `-2147483648,-2147483648,w,h`。⇒ 不能拿 `GetExtents` 反推注入坐标（与 inventory §13「坐标系可疑」一致）；
   它只能当「这个节点此刻是否布局过」的弱信号。
2. **`DoAction` 返回 `true` 不等于「可见地生效」**：离屏/隐藏节点照样返回 true（§5 的实例）。
   断言必须配 `grim` 字节/`wlrctl toplevel list`/`GetState`，不能只看返回值。
3. **同名字节点很多**（如 `关闭` 5 个、`添加到收藏夹(F)` 35 个）：多个 window/frame 的子树都被登记，
   `--name` 只取**首个** DFS 命中。需要指明目标时用 `--app` + 更精确的名字，别靠「唯一名字」。
4. **严重怀疑「树里在 = 屏上在」**：先在宿主用 `wlrctl toplevel list` 对一下再点。
5. 设备侧 **不写盘**（只 `/tmp/atspi-probe.py`），工具本身不做任何持久化。
6. `python3-gi` 是前提；缺失时 rc=5 并明说（不会伪装成「没找到节点」）。

## 7. 下一步

1. **接入 `device-ctl`**（`archive/20261219-reports-old/device-automation-inventory-20261130.md` §8 的 `a11y-dump` / `a11y-act` 两行）：
   `a11y-dump` → `atspi-probe.sh --json`，`a11y-act --app phosh --name <按钮>` → `atspi-probe.sh --name … --apply`；
   白名单与退出码直接复用本文件的 3/4/5/6。
2. **回归脚本**：把「锁屏 → 点 `解锁` → 出现 OSK → 点 digit → `password text` 值变化」写成一条
   QEMU/真机双跑的冒烟（判据用 AT-SPI 读值 + `grim` 双证，避免 §6.2 的假阳性）。
3. **GTK4 行替代路径**（#799 的正面解法）：cc 行虽无 `Action`，但可读 `Name`；因此
   「`Focus` 到行 + 键盘 `Return/space`」这条链路值得单独验证（`Action` 缺口 ≠ 不可聚焦），
   判据 = 内容页标题文本变化（AT-SPI `GetName` 或 grim 差异）。
4. 给 `--name` 加 `--nth N`（多命中时选第几个），前提是先用 §6.3 的重复现象验证 DFS 顺序稳定。

## 8. 复现

```
bash scripts/atspi-probe.sh                      # 全树（816 行，~2 s）
bash scripts/atspi-probe.sh --actions-only       # 211 行：能按名字点的清单
bash scripts/atspi-probe.sh --list --grep 设置   # 名字过滤
bash scripts/atspi-probe.sh --name 解锁          # action dry-run（不发）
bash scripts/atspi-probe.sh --grep 关闭 --apply   # rc=3 白名单拒绝（示例）
bash scripts/atspi-probe.sh --list --json --max-depth 3
```

产物目录：`out/atspi-probe/<ts>/`（`result.txt` = 结果，`stderr.txt` = 设备侧 stderr，
`lock.log` = 设备锁日志，`meta.txt` = 实际设备命令 + rc）。
