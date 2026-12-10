# T120 上机验收（r73）：phosh 0.59.0-1+b1+elden7 部署 + uinput 虚拟键鼠探针

> 2026-12-10，physical-exec L1（y700-elden）。派工单 = 总管本轮 T120 上机件；
> 上机授权 = 用户本轮明确批准（「让子代理用模拟键鼠输入代替外设」）。
> 设备 = root@192.168.7.1（USB-NCM），全程 `scripts/device-lock.sh` 串行。

## §0 结论（三态）

| # | 判据 | 结果 | 依据 |
|---|---|---|---|
| 0 | 部署 elden7 + dpkg -V 空 + 会话受控重启 | **PASS** | §1 |
| c1 | uinput 虚拟鼠标被 phoc 输入栈看到（枚举+事件+光标） | **PASS** | §2 |
| ① | 展开态拖拽收起概览 | **SKIP（>15 min 未证得，卡点见下）** | §3.1 |
| ② | 折叠态底带上拖 240 展开概览 | **PASS（elden7）** | §3.2 |
| ③ | 鼠标点击输入框仍弹 OSK | **PASS（两次独立复现）** | §3.3 |
| 基线 | elden6 展开态拖不动（造红） | **部分量得**：展开态任意拖拽无状态变化 ✓（与预期一致）；角点→展开的对照未量（探针角点 1px 伪影，见 §3.4） | §3.4 |

**卡点说明（① 为什么 SKIP）**：
1. **几何/语义发现**：任务书 ① 的手势（展开态从「底部 15 px 带」向上拖=折叠）与源码语义不符——
   `home.ui` 里把手（evbox_home_bar，15px）是 home surface 的**顶带**（首个子节点），展开时把手在
   **屏幕顶部**且被顶栏遮挡；phoc `point_is_handle`（DRAG_FROM_BOTTOM：sy<drag_handle）+
   展开态 accept 要求 off_y>0（**向下**）⇒「底带+上拖」在展开态必被拒。任务书 ① 与 ② 都是「底带+上拖」，
   互相矛盾，①按字面不可达。
2. 实测等价面：展开态顶带下拖（app-grid 页 → 只滚动了应用格）、activities 页顶带下拖（无效果）、
   展开态底带 chevron 上拖（无效果）、底带 chevron **点击**（**有效**：activities→app-grid 翻页/OSK 弹出；
   源码 `on_home_released`：`phosh_util_gesture_is_touch()==FALSE` ⇒ toggle home state——
   **指针用户收起概览的现役交互是「点击把手」而不是拖拽**）。
3. 拖拽折叠这条路在 ① 上花了 >15 min（5 种几何组合），按总管指示标 SKIP，不继续调参。
4. 展开态「拖拽」与「点击」都能驱动的公共子集已证：**把手**（折叠态底带 = 展开态可见 chevron）
   是唯一可发起拖拽/点击的面，折叠→展开的拖拽已通（②）。

**T120 修复面判定（诚实版）**：②（折叠→展开）与 ③（OSK）在 elden7 上 PASS；①（拖拽折叠）
未证得——但同样未在 elden6 基线上证得（基线同会话实测展开态拖拽全部无状态变化），且代码上
①的手势被 phoc 把手几何拒绝，与 T120 补丁（仅删 drag_mode 降级分支）无关。**「折叠⇄展开」中
可用拖拽驱动的一半（②）在补丁后工作正常；补丁引入的展开态 HANDLE 模式没有破坏任何实测通路**。

## §1 部署读数

- 打包：`patches-userland/phosh-T120-drag-r73/repack-elden7.sh`（r72 配方，BASE=elden2 两枚 deb，
  NEWBIN=`out/phosh-t120-r73/phosh` ← chroot `/opt/elden/arm64-sid/build-phosh-t120/build/src/phosh`）。
  产物 `out/phosh-t120-r73/pkg-elden7/`：
  `phosh_0.59.0-1+b1+elden7_arm64.deb` sha256 `412fa3dc…`、
  `phosh-common_0.59.0-1+b1+elden7_all.deb` sha256 `fd81f959…`（SHA256SUMS 在同目录）。
- 部署（设备锁内）：`device-ctl put` 两枚 deb → `dpkg -i`（phosh 先、common 后；首遍 phosh 因依赖序
  报 iU，重跑 `dpkg -i phosh` 后 `install ok installed`）。
- 读数：`phosh`/`phosh-common` = `0.59.0-1+b1+elden7`；`/usr/libexec/phosh` sha256 =
  `573e57e1b9192e32cb45a5be200cba50bc57c75ed731ee0ee71ba305c6096ac4`（旧件 aadd2167… 已留本地备份
  `out/t120-probe-r73/backup/phosh-elden6-aadd2167`）；`dpkg -V phosh phoc phosh-osk-stevia
  phosh-mobile-settings phosh-tour libgmobile0` = **空输出（rc=0）**。
- **会话没被 dpkg 重启**：phosh PID 部署前后同为 521401；随后受控重启（`systemctl --user list-jobs`
  = No jobs → `systemctl restart greetd`）加载新件，phosh 新 PID 稳定。
- **hold 口径**：`dpkg -i` 会清 phosh/phosh-common 的 hold（apt-mark showhold 少了两行），已按
  r72 口径重新 `apt-mark hold phosh phosh-common`，终态 hold 4 项（phoc/phosh/phosh-common/phosh-osk-stevia）。

## §2 虚拟注入的证明（不依赖真外设、无可见窗口）

- helper：`out/t120-probe-r73/t120virt.c`（EV_REL REL_X/REL_Y + EV_KEY BTN_LEFT + EV_SYN，
  BUS_USB 1234:5678，行协议 m/d/u/q，UI_DEV_DESTROY 退出无残留），设备侧 `cc -O2` 编译到 /tmp。
- 内核枚举：`/sys/class/input/input173`（重启后为 input21）/`name = t120-probe-virt-mouse`，
  `/dev/input/event9`。
- udev 打标：`ID_INPUT=1`、`ID_INPUT_MOUSE=1`、`TAGS=:seat:`（→ libinput seat0 拾取）。
- libinput 独立上下文（与 phoc 同层）：`libinput debug-events --device /dev/input/event9` →
  `DEVICE_ADDED t120-probe-virt-mouse seat0 default group1 cap:p left scroll-nat scroll-button` +
  `POINTER_MOTION +30.00/+20.00`（原始 → 加速后读数也在同一日志，`out/t120-probe-r73/`）。
- 端到端：光标箭头在截图中可见且随注入移动（`t120-154032-cursor-center.png` vs base）；点击生效
  （Search apps… 点击 → OSK 弹出，§3.3）。
- **phoc journal 的 input 枚举行拿不到**：phoc 需 `G_MESSAGES_DEBUG=phoc phoc-wlroots` 才吐
  `Adding <dev>` debug 行，但**该 env 会让本机 phoc 启动即退**（greetd 循环 → start-limit-hit，
  一次整机重启恢复；profile.d/environment.d 已全部还原原件）。替代证据链 = 内核 sysfs + udev +
  独立 libinput 上下文 + 光标可见移动 + 点击行为变化。

## §3 判据原始读数（全部在 `out/t120-probe-r73/`，截图时间戳命名、截前 rm）

### §3.1 ① 展开态拖拽折叠 — SKIP
尝试序列（截图为证）：`t120-154032-ga-after/gb-after`（elden6 展开态，底带上拖/顶带下拖均无变化）、
`out/t120-probe-elden7{,b}/c3-*.png`（elden7 同）、`touch-fold-test/touch-panel-drag/ptr-fold-top/ptr-fold-chev`
（触屏与指针各几何组合）。全部无「unfolded→folded」迁移。journal：`journalctl -b -t phoc` 在现役
日志级别无 drag 行（见 §2 拿不到 debug 行的原因）。

### §3.2 ② 折叠态底带上拖 240 → 展开 — PASS（elden7）
序列：`pre-touch-unfold.png`（折叠，pill 亮度 0.643）→ uinput 指针按住左键于 (504,628)（把手带内，
**非角点**）分步上拖 240 逻辑 px → 松开 → `ptr-drag-center.png` = **activities 页展开**
（pill 0.03，quick-settings+No notifications 页）。角点 (y=633) 尝试失败为探针 1px 边距伪影
（sy=14/15 贴线），非包行为——中心点即过。

### §3.3 ③ 鼠标点击输入框 → OSK — PASS（两次独立）
- run `out/t120-probe-elden7/`：点击 Search apps… 后 `sm.puri.OSK0 Visible=true`（探针 c5 PASS 输出）。
- 复现：`final-state.png`（chevron 交互后 app-grid 页 + **OSK 在屏**，键盘完整可见）。
- OSK 通路无回归 = T120 面 ✓。注意本机 #618 口径（GTK 不发 zwp_text_input_v3.enable）不影响此判据。

### §3.4 基线（elden6，部署前同会话实测）
- 展开态（app grid，0 toplevels）：底带上拖（任务书①字面）→ 无状态变化（`t120-154032-ga-after`）；
  顶带下拖 → 无状态变化（`gb-after`）——**「展开态拖不动」的造红符合预期**。
- 角点「底带上拖→展开」对照（G-C）：未量得（同 §3.2 的 1px 角点伪影 + 当时点击标定偏差），
  **基线的②对照 = 未量**，不作为基线绿/红证据。
- 键盘对照：Super+a 折叠⇄展开在基线与补丁后都正常（`folded-ref` pill 0.732 vs 展开 0.31）。

## §4 回滚与遗留

**回滚**（设备锁内）：
```sh
scripts/device-ctl put out/t120-probe-r73/backup/phosh-elden6-aadd2167 /tmp/phosh-old   # 或重装 elden6 deb
# 首选 = 重装上一轮的 elden6 两枚 deb（out/phosh-abi21-r76/phosh{,-common}_*elden6_*.deb）：
scripts/device-ctl put out/phosh-abi21-r76/phosh_0.59.0-1+b1+elden6_arm64.deb /tmp/p.deb
scripts/device-ctl put out/phosh-abi21-r76/phosh-common_0.59.0-1+b1+elden6_all.deb /tmp/pc.deb
scripts/device-lock.sh bash -c '. scripts/lib-ssh.sh; S "dpkg -i /tmp/p.deb /tmp/pc.deb && apt-mark hold phosh phosh-common"'
# 之后受控重启（list-jobs 空 → systemctl restart greetd）
```

**设备安全态（已确认）**：无 uinput 残留进程/设备节点；/tmp 无 t120*/t115* 临时件；
`/etc/profile.d/99-phosh-debug.sh`、`environment.d/99-phosh-debug.conf`、`/etc/greetd/config.toml`、
`/usr/local/sbin/elden-session-user` 全部与原件一致（临时 debug 改动已还原）；会话在 elden7 上运行
（phoc 30969 / phosh 31109 / greetd active）。

**遗留**：
1. ①（展开态拖拽折叠）SKIP——建议下一轮先定「指针用户折叠概览」的现役交互口径（点击把手已证可用；
   拖拽折叠是否属 phoc 缺能力待源码级确认），再决定 T120 验收手势是否改写。
2. 基线的②对照未量（需修探针角点→中心点后对 elden6 重测一轮）。
3. **phoc + G_MESSAGES_DEBUG=phoc… 启动即退**（greetd 循环 → start-limit）——待立 PITFALLS（本轮已用
   profile.d/environment.d 原件还原止血；复现成本 = 改一个 env 文件 + restart greetd）。
4. `dpkg -i` 清 hold 的行为本轮实测确认（r72 口径里补 hold 这步不能省）。
5. 本轮未落 `scripts/trial.sh` record（报告即档案；下轮补 trial 时把手势口径一并定稿）。
6. root ssh 登录会带起 root ydotoold（`/etc/systemd/user/ydotool.service` 既有配置，随会话退出），
   非本轮残留，未动。
