# OSK 复现诚实复盘（r73）— 干净基线（发行版原件）vs T98 vs T114 — **现状：面 A 矩阵未完成（SKIP），设备已交还总管接手**

撰写：2026-12-10 17:41 CST，lane `524e5a11`（physical-exec 子代理）。
**本报告自包含**：新会话不需要读任何对话，所有事实、读数、卡点、恢复命令都在下面。

---

## §0 结论（三行式 + 诚实标注）

1. **上游原件（面 A）能否复现「拖拽滚动时 OSK 反复弹起」：本轮无法给出可信结论（SKIP）。**
   面A 上 s1 主场景跑了两次，`sm.puri.OSK0 Visible` 全程 `false`（含拖拽期 0.15 s 稠密采样 30 拍无一 true），
   **但正向对照（tap 聚焦文本区 → OSK 必须弹起）没有通过** —— 两次运行时屏幕上盖着一个 phosh 快速设置
   popover，tap 落在浮层上，注入事件没有到达编辑器 ⇒ 这两次 false 是**输入未达**，不是行为阴性，
   **不可当「干净基线不复现」的证据引用**。
2. **我们上报现象的真实来源（预期 = T98）：未验证（SKIP）。** 面B 未跑。
3. **「点击请不出 OSK」缺口（面 A 阴性实测 s1b）：未跑（SKIP）。**

**已经能锁死的硬事实（可引用）**：本轮把设备真正切到了发行版原件并核实了字节级一致 ——
面 A 运行中的 phoc = **`0f2b6bd8f46276631332b63a9c587f29c5004ef83365a0f98ba165651b6ec882`** =
Debian forky `phoc_0.59.0-1_arm64.deb` 包内 `/usr/bin/phoc`（宿主 `dpkg-deb -x` 与设备侧
`/usr/bin/phoc.dpkg-divert 备份位` 双源 sha 一致）。**该二进制里没有我们 T98/T114 的任何一行**
（T98=按下即 activate、T114=tap-only activate，都是自编件）。配套 `phosh 0.59.0-1+b1`
（`/usr/libexec/phosh` sha `8f6dc44b…`）与 `phosh-common 0.59.0-1`、`phosh-osk-stevia 0.59.0-1`，
四包 `dpkg -V` 全空。**上游拿这一条就能确认我们测试机已可交付发行版原件基线。**

---

## §1 环境基线读数（全部实测，非转抄）

### 1.1 包版号 + 二进制 sha + 运行进程（面 A 现态）

| 包 | 版本（dpkg） | 安装件 sha256（前 16 位） | `dpkg -V` |
|---|---|---|---|
| phoc | 0.59.0-1 | `/usr/bin/phoc` = `0f2b6bd8f4627663`（= deb 包内件，见 §1.2） | 空 |
| phosh | 0.59.0-1+b1 | `/usr/libexec/phosh` = `8f6dc44b86c049c9` | 空 |
| phosh-common | 0.59.0-1 | —（arch-all，无独立二进制；`phosh.session` 1487B 在位） | 空 |
| phosh-osk-stevia | 0.59.0-1 | `/usr/bin/phosh-osk-stevia` = `733828df4cc3be3d` | 空 |

- `apt-cache policy`（17:24 设备侧现查）：四包已安装 = 候选 = forky 仓库版本（USTC 镜像）；
  phoc 候选 `0.59.0-1`、phosh 候选 `0.59.0-1+b1`。原文快照：`out/osk-repro-r73/faceA/env-dpkg.txt`。
- **divert/hold 现态（有变更，见 §5）**：`dpkg-divert --list | grep phoc` =
  `通过 elden-phoc-059-override 从 /usr/bin/phoc 到 /usr/bin/phoc.dpkg-dist 的转移`（保留未动）；
  `apt-mark showhold` 在 16:35 前含 `phoc phosh phosh-common phosh-osk-stevia`（+ mesa 等），
  **我方 `dpkg -i --force-downgrade` 操作把 `phosh`/`phosh-common` 的 hold 弄丢了**（check-doctor 查实），
  按 17:35 总管批复：hold/divert 的收尾恢复由总管统一做，lane 不再碰。
- 会话进程（面 A，17:20:55 起的会话）：`phoc` pid 109824（sha=0f2b6bd8）、`phosh` 109958、
  stevia 由 `mobi.phosh.OSK.service` 拉起。会话重启台账 = `out/osk-repro-r73/session-restarts.log`
  （RESTART#1 16:41 失败→修复、RESTART#2 16:45 成功、RESTART#3 17:19 总管诊断性重启）。

### 1.2 「发行版原件」的双重来源核对（不信任 divert 备份 —— 判对了一条关键陷阱）

- 来源①：宿主 `curl deb.debian.org/debian/pool/main/p/phoc/phoc_0.59.0-1_arm64.deb`
  sha(deb)=`b60d9d8a…`，`dpkg-deb -x` 取 `/usr/bin/phoc` = **`0f2b6bd8…`**。
- 来源②：设备 `/usr/bin/phoc.dpkg-dist`（divert 目标位，即 apt 会写入发行版件的位置）= **`0f2b6bd8…`**，两者一致。
- ⚠️ **陷阱坐实**：r72 留下的「备份」`/root/bak-ux-r72/phoc-82c0c595-20261203` 的 sha `82c0c595…`
  **不是发行版件，是 T98 自编件本身**（= `out/phoc-t98-20261203/phoc`）。若直接信备份就会把 T98 当原件测，全盘皆错。

### 1.3 屏幕几何（注入坐标的物理基础）

- 面板 native 1904×3040，`wlr-randr`：`Transform: 270`，`Scale: 3.000000`，
  **实际渲染缓冲（grim）= 3040×1902 ⇒ 视觉逻辑 = 1013×634（横屏）**，不是任务书预估的 634×1013。
- 触摸 native 轴与视觉轴互换。映射候选「a：nat=(3·ly, 3·lx)」有两个独立阳性实证：
  总管 native(100,60) 拉开左上快速设置抽屉、native(952,2950) 关抽屉，只有 a 自洽；
  我方 native(900,2700) 命中抽屉内亮度行也只与 a 兼容（在抽屉近全屏时）。候选 d 有反例。
  **注意总管 17:35 备忘倾向把映射写成 `lg2ph/ph2lg` 成对函数 + 左上角 tap 自证，接手时请按这条重标定一次再跑**。

### 1.4 装过的工具（登记，按总管要求）

- `imagemagick 8:7.1.2.35+dfsg1-2+b1`：**发现时已装**（`apt-get install` 回报 0 新装；`/usr/bin/identify` 在位）。
  本轮没有新增安装任何包。设备上另有宿主侧判据（PIL 13.0.0）作为交叉备份。

---

## §2 注入器与证据

- **脚本**：`scripts/osk-retrigger-probe.sh`（提交前 sha256 `见 git diff`；`--selftest` 在本机 PASS：
  造红1 drag 期 true→判红、造绿1 恒 false→不复发、造红2 稠密采样翻红→判红，三态 + `--check`）。
  结构：uinput 虚拟单点触摸屏（MT 协议 B：`ABS_MT_SLOT/TRACKING_ID/POSITION_X/Y` + `BTN_TOUCH`，
  native 0..1903/0..3039），fifo 命令协议 `d/m/u/s/q`，动作库 `tap/drag(N 步×16ms)/long_press`，
  每步 `grim` 截图（先 rm）+ `busctl get-property sm.puri.OSK0 …Visible` + `journalctl -b -t phoc -t phosh` 片段，
  拖拽期设备侧 0.15s 稠密采样 Visible。`--check` 判据可被造红（selftest 证明）。
- **helper 自证**：uinput 设备被内核枚举（udev `ID_INPUT_TOUCHSCREEN=1`），phoc fd ↔ 当前 inputN 同 inode
  （phoc 109824 `fd46 → /dev/input/event9 inode=7276` = 当前 input55，总管核）。
- **本轮踩坑清单（每条都花了真时间，接手必读）**：
  1. **dash 的 `local a=$1 b="…$a…"` 展开序**：`local` 的所有参数先展开再赋值 ⇒ 文件名变量空 ⇒ 截图全落 `shot-.png`。拆成两行。
  2. **`pkill -f '模式'` 自杀**：模式出现在 `sh -c` 自己的 cmdline ⇒ 远端 shell 被自己杀掉，后续命令静默不执行。改 `S --stdin`（`sh -s`，cmdline 无模式）。
  3. **fifo 权限**：root 经 S 建 `/tmp/oskr73-fifo` = 0644 ⇒ 会话用户 EACCES，tap/drag 全空操作（总管 17:15 记录）。start_helper 已补 `chmod 666`。
  4. **helper 多实例争 fifo**：每次跑矩阵都新起一个 virt ⇒ d/m/u 流被随机守护进程瓜分 ⇒ 手势断裂 + 残留按下态。start_helper 已改幂等（KEEP 不动，FRESH 必须跟 greetd 重启）。
  5. **phoc 抱死 inode**：helper 重建复用 event9 ⇒ 在跑 phoc 的 fd 指向已销毁 inode ⇒ 输入通路断。顺序必须「先起 helper → 再 restart greetd」（总管 RESTART#3 实证并修好）。
  6. **旋转屏坐标**：见 §1.3；任务书的 1904×3040 scale3 ⇒ 634×1013 在本机是错的（实际 1013×634）。
  7. **「0.2281 = 锁屏」判据错**：`loginctl LockedHint=no`，会话从未锁过；0.2281 是默认青绿壁纸（曾带 spinner = 应用启动中）。亮度阈值不能当解锁闸 —— probe 已改为 `LockedHint` + Visible 可读 + 截图仅记录。
  8. **phosh.session 打包漂移**：elden7 把 `phosh.session` 从 phosh 挪进 phosh-common；对 stock 一次性 downgrade 会撞 overwrite ⇒ stock phosh 解包失败 ⇒ 会话起不来（`Failed to fill session`）。修法 = `dpkg -i --force-downgrade --force-overwrite` 两枚 stock deb 一起重打。

## §3 复现矩阵逐场景（诚实记账）

| 场景 | 客户端 | 面A 状态 | 证据 |
|---|---|---|---|
| s1 主（聚焦→收起→拖3屏） | gnome-text-editor | **跑了两次，判据无效 → SKIP**：Visible 全 false（readings.log 16 行）但正向对照未过（tap 被 popover 吃掉，截图 `faceA2/shots/shot-1730*-s1-focus*.png` 可见浮层盖住编辑器） | `out/osk-repro-r73/faceA{,2}/readings.log`、`vis-s1.log`（30 拍 0 true）、截图 9 张 |
| s1b 阴性（收起后再 tap 能否请出） | 同上 | **未跑 → SKIP** | — |
| s2 对照（未聚焦拖拽） | 同上 | **未跑 → SKIP** | — |
| s3 对照（收起后 60s 拖） | 同上 | **未跑 → SKIP** | — |
| s4 对照（firefox，可选） | firefox | **未跑 → SKIP**（设备有 firefox） | — |
| 面B（发行版+T98 `82c0c595…`） | — | **未跑 → SKIP**（T98 件在 `out/phoc-t98-20261203/phoc`，免构建） | — |
| 面C（发行版+T114 `345d1e64…`） | — | **未跑 → SKIP**（T114 件在 `out/phoc-t114-tap-r72/phoc`） | — |

**给接手者的操作序（总管 17:35 批复 + 本轮修正）**：
① `start_helper`（幂等，确保 `chmod 666 /tmp/oskr73-fifo`）→ ② fd↔inputN 同 inode 核对 →
③（只在换了 helper 时）`systemctl restart greetd` → ④ 关掉快速设置抽屉（试 `osk_tap 952 2950`，截图确认无浮层）→
⑤ **正向对照**：tap 编辑器文本区（视觉 506,300 → nat 900,1518）必须 `Visible=true`，不过就别往下跑 →
⑥ 跑 `scripts/osk-retrigger-probe.sh --face A`（Escape 收起后再拖拽；坐标已改视觉→nat 映射）→ ⑦ B/C 面：换 phoc 件（各自路径见上表）→ restart greetd → 同矩阵。

## §4 对照（自编件 vs 原件）

无有效对照读数（SKIP，理由同 §3）。

## §5 收尾安全态与回滚（当前设备真实状态 + 命令）

**当前设备状态（17:41）**：phoc=`/usr/bin/phoc`=发行版件 `0f2b6bd8…`（divert 保留，`phoc.dpkg-dist`=同件）；
phosh/phosh-common=**stock `0.59.0-1+b1`/`0.59.0-1`（elden7 未恢复）**；stevia=stock `0.59.0-1`；
`phosh`/`phosh-common` 的 **apt-mark hold 已丢失**；运行中会话 = 17:20:55 起的面 A 会话（phoc 109824）。
uinput helper（`/tmp/oskr73-virt` pid、fifo 0666）**故意保留在跑**（输入通路已打通，接手者直接用；
`/tmp/oskr73-drv.sh`、`/tmp/oskr73-2026…/` 截图与读数同留）。

**总管已声明收尾统一做**（17:35 批复：lane 不再碰 hold/divert）。为完整起见，回滚命令（供总管核对）：

```sh
# 1) 恢复 elden7（deb 在 out/phosh-t120-r73/pkg-elden7/，已推到设备 /tmp/elden7-*.deb 可重推）
dpkg -i --force-downgrade --force-overwrite /tmp/phosh-elden7.deb /tmp/phoshc-elden7.deb   # 触发器会自动跑
# 2) 恢复 T114 phoc（现役件）
cp -a /usr/bin/phoc.dpkg-dist /tmp/keep-distro-phoc   # 保发行版件在 divert 位
cp out/phoc-t114-tap-r72/phoc /usr/bin/phoc           # sha 须 = 345d1e643a7aebeb…
dpkg-divert --list | grep phoc   # 应仍是 elden-phoc-059-override → phoc.dpkg-dist
apt-mark hold phosh phosh-common phoc phosh-osk-stevia
apt-mark showhold | grep -E '^phosh'   # 两行
# 3) 重启一次会话使 T114 生效（先起 helper 再 restart greetd，见 §3 操作序）
# 4) 验证：dpkg -V 四包（phoc 除 divert 位外本就空）；sha /usr/bin/phoc=345d1e64…、/usr/libexec/phosh=573e57e1…（elden7 原值）
```

## §6 给上游的可引用原始证据清单（当前可用 = 有限，不凑数）

- **可引用**：§1.1/§1.2 的发行版原件 sha 链（deb ↔ divert 位 ↔ 运行进程三源一致）+ `dpkg -V` 全空 +
  `session-restarts.log` 的重启台账 —— 即「我们在发行版原件上测」的环境声明本身。
- **不可引用（本轮不提供）**：任何「拖拽期间 Visible 序列」的结论 —— 正向对照未过，见 §0。
- 全部原始件：`out/osk-repro-r73/{faceA,faceA2}/`（readings.log、vis-s1.log、shots/*.png、journal-s1.log、env-*.txt）、
  `out/osk-repro-r73/debs/`（四枚 stock deb + 解包件）、`out/osk-repro-r73/session-restarts.log`、
  `scripts/osk-retrigger-probe.sh`（`--selftest` 三态可复跑）。
