# 边缘侧滑返回：手势跟随屏幕方向（transform 90/180/270）

- **日期**：2026-11-30（主机侧实现 + 自测；**真机验证未做**，见 §7）
- **触发**：用户真机反馈——屏幕转到 landscape（phoc transform 90/270）后侧滑返回不对：
  ① 眼里的「侧边」变成面板物理短边（T/B），脚本仍硬绑 `L`/`R`；
  ② 同一「向内滑」在面板坐标里被整体旋转 90°，落到 lisgd 的**另一个 45° 档**。
- **状态**：**已上机（真手指验收「这回正常了」，2026-11-30 08:3x）**；⚠️ 首版有个静默失效的字段序 bug，见 §10（含更正与教训）。
  `--selftest` = 35 项断言（含 `-g` 字段序回归 + 阴性对照）。

## 0. 一句话结论

`lisgd-edge-swipe` 现在把「用户视觉方向」当唯一真源：一张表按 transform（`wlr-randr` 的
`Transform:`，可被 `ELDEN_TRANSFORM` 覆盖）算出**物理边 + lisgd 方向档**，transform 变化时
（轮询 2 s）用新 `-g` **重启 lisgd 子进程**（`kill` + `wait` 后才起新的，不会两个实例并存），
TERM/INT 干净收尾；`--selftest` 用「视觉轨迹 → 面板仿射 → lisgd 分类器 → `-g` 表」的仿真
断言四 transform 下「视觉左右边内滑必触发、视觉顶底边内滑必不触发」。

## 1. 根因（三条独立事实叠起来才成立）

1. **lisgd 只看面板物理坐标**：它自己 `open()` evdev（`PITFALLS #720` 也是这条路），用
   `libinput_event_touch_get_x_transformed(ev, screenwidth)` 把原始 ABS 值线性映射到 `-w/-h`。
   面板 native = **1904×3040（恒竖）**，与 phoc transform 无关。旧脚本把 DRM modes 的
   1904×3040 传进去 —— 值本身没错，但**手势表是按竖屏写死的**。
2. **边与方向都得转**：landscape 下用户视觉左/右边缘 = 面板 `B`/`T`（不是 `L`/`R`），
   而「视觉向右」在面板坐标里是 `DU`（0°）而不是 `LR`（90°）。只换边号 ⇒ 方向仍错 90°。
3. **不能"顺便"把 `-w/-h` 换成视觉尺寸**：若在 landscape 传 3040×1904，但原始 ABS 仍是
   1904×3040 的分布，`get_x_transformed` 会把 x 轴放大 1.596×、y 轴压缩 0.626×，
   角度被各向异性压扁 ⇒ 45° 档边界整体错位。**因此 `-w/-h` 永远保持物理面板尺寸，只旋转换档表。**
   （这是对派工单「用新的 -w/-h」的一处有意偏离，理由如上；重启时参数仍会整体重算。）

### 旋转符号的权威依据（三方交叉验证，因为错一个方向就全废）

| 来源 | 内容 | 结论 |
|---|---|---|
| `wayland.xml` `wl_output.transform` 枚举 | 值 1=`90` = **把画面内容逆时针转 90°** 再上屏 | 合成器对 transform=90 的语义 |
| wlroots `util/transform.c` / `types/wlr_output.c` | `transform` 只作用于输出合成，**不改变 evdev 原始坐标** | lisgd 的输入空间恒为面板物理坐标 |
| lisgd 自身 `-o` 实现（`swipereorient`/`edgereorient`，设备上 `lisgd 0.3.7-1+b1` 支持 `-o`） | `orientation = transform`，且 **1↔3 互换**；per turn：`L→T, R→B, T→R, B→L`；`LR→UD, UD→RL, RL→DU, DU→LR` | 与本脚本推导逐条一致（见 §3 表） |

推导（以 transform=90 为例）：画面逆时针转 90° 上屏 ⇒ 用户视觉「上」= 面板 −x（物理左）
⇒ 视觉右(90°) 落到面板 `DU`(0°) ⇒ `物理度数 = 视觉度数 + 270`。
transform=270 时 `物理度数 = 视觉度数 + 90`；180 时 +180；normal 时 +0。

## 2. 方向来源与退化

| 顺序 | 来源 | 处理 |
|---|---|---|
| 1 | `ELDEN_TRANSFORM` | 接受 `normal/90/180/270` 与 wl_output 数字 `0/1/2/3`。**写得下解析不了 ⇒ 直接报错退出**（不猜，避免静默套错映射） |
| 2 | `wlr-randr` 的 `Transform:` 行 | 主来源。优先 `Enabled: yes` 的输出；无 enabled 则取任一有 `Transform` 的输出 |
| 3 | 读不到 | 启动时：**退化 transform=normal**（= 2026-11-28 旧行为）+ 一行 stderr warn；轮询中：**保持上次已知值** + 只 warn 一次（否则灭屏每次轮询都刷日志） |
| — | flipped 变体（`flipped`/`flipped-90/180/270`） | **显式不支持**（镜像无法用「换边+换档」表达），warn 一次后按 normal 处理；phoc 本机型自动旋转不会产生 flipped |

会话发现（systemd user/系统 unit 里没有 `WAYLAND_DISPLAY`）：先看 env，再依次尝试
`$XDG_RUNTIME_DIR`、`/run/user/$(id -u)`、`/run/user/*`、`/run/phosh` 下的 `wayland-*` socket
（与 `scripts/phoc-059-deploy.sh`、`scripts/g1-22-dpms-test.sh` 同类做法），逐个试到能读出 `Transform` 为止；
每次 `wlr-randr` 用 `timeout 3` 兜底。设备实测：root 直连 `/run/user/1001/wayland-0` 可读。

**实测坑（已写进脚本）**：phoc 把输出关掉时（DPMS off / 灭屏）`wlr-randr` **完全不打印
`Transform` 行**（本机 2026-11-30 实测：`Enabled: no` 后直接接 `Modes:`，`--json` 里也没有
`transform` 字段）⇒ 运行期必须「保持上次已知值」，否则每次灭屏都会白重启 lisgd 并换错边。

## 3. 映射表（四 transform × 视觉边 × lisgd 方向档）

物理面板 1904×3040；`k` 满足 `物理度数 = (视觉度数 + k) % 360`。
「视觉L边」= 用户眼里的左侧边缘；档位 = lisgd 的 45° 档名（`-r 45` 时按 lisgd 内部 if/else 链切分）。

| transform | k | 视觉左边缘 | 视觉右边缘 | 视觉顶边 | 视觉底边 | 视觉L边绑的档（物理） | 视觉R边绑的档（物理） |
|---|---|---|---|---|---|---|---|
| `normal` | 0 | 物理 **L** | 物理 **R** | 物理 T | 物理 B | DU, DLUR, LR, ULDR | DU, UD, URDL, RL, DRUL |
| `90` | 270 | 物理 **B** | 物理 **T** | 物理 L | 物理 R | RL, DRUL, DU, DLUR | RL, LR, ULDR, UD, URDL |
| `180` | 180 | 物理 **R** | 物理 **L** | 物理 B | 物理 T | UD, URDL, RL, DRUL | UD, DU, DLUR, LR, ULDR |
| `270` | 90 | 物理 **T** | 物理 **B** | 物理 R | 物理 L | LR, ULDR, UD, URDL | LR, RL, DRUL, DU, DLUR |

读法（用户视角自检，三种 transform 都应成立）：
- 从**视觉左边缘向右**滑 ⇒ 落在 `视觉L边` 那一行的某个档 ⇒ 触发左马达回调；其余三个视觉边不绑 ⇒ 不触发。
- 每行的「视觉L/R档集合」= 竖屏那两套集合**整体旋转 k**（左：所有非「向左」的档；右：所有非「向右」的档，
  含 0=向上，沿用 2026-11-28 D13 的历史口径，未改默认手感）。

## 4. 运行期行为（supervisor）

- 前台常驻（systemd `Type=simple` / openrc `supervise-daemon` 都不需要改）。`lisgd` 作为子进程，
  transform 变化时 `kill -TERM` + `wait`（**等旧进程真的退出**）再起新的 ⇒ 不存在两实例并存。
- 轮询间隔 `ELDEN_TRANSFORM_POLL_S`（默认 **2 s**，派工单要求 ≤2 s）；只在变化时动作。
- 轮询用「后台 `sleep` + `wait`」而不是前台 `sleep`：dash 的前台外部命令会把 trap 拖到命令结束，
  这样 TERM 能立刻响应。TERM/INT ⇒ 杀掉 sleep 与 lisgd、`exit 0`。
- lisgd 子进程意外退出 ⇒ supervisor 带着同一 rc 退出，交给 `Restart=always`。
- 兼容性：`ELDEN_SWIPE_THRESHOLD=60` / `ELDEN_SWIPE_TIMEOUT_MS=800` / `ELDEN_SWIPE_LENIENCY=45` /
  `ELDEN_SWIPE_EDGES=LR` 默认值**一个都没改**；`ELDEN_TOUCH_NAME/ELDEN_TOUCH_NODE/ELDEN_SCREEN_GEOM/
  ELDEN_BACK_CMD*/ELDEN_BACK_CMD_L/R` 全部保留。新增：`ELDEN_TRANSFORM`、`ELDEN_TRANSFORM_POLL_S`。

## 5. 变更文件

| 文件 | 改动 |
|---|---|
| `packaging/elden-userland/files/usr/local/bin/lisgd-edge-swipe` | 全量重写：§1 映射表（`dir_name`/`dir_edge`/`transform_normalize`/`rot_k`/`gesture_specs`/`emit_gargs`）、§2 `--selftest`、§4 方向来源、§5 supervisor。**最终版** 634 行 / 26 394 B / sha256 `e496f19b…`（首版 593 行 / `a4f87045…` 有 §10 的字段序 bug；原始 4 585 B / `c5561107…`） |
| `archive/20261219-reports-old/edge-swipe-orientation-20261130.md` | 本报告 |
| `reports/artifacts/edge-swipe-orientation-20261130/` | `selftest.log` / `selftest-t90.log` / `gates.log` / `supervisor-smoke.log`（自测与冒烟原始输出） |

⚠️ **未改动但需要父代理补**：`packaging/elden-userland/MANIFEST.tsv` 第 43 行仍是旧 sha/大小
（`c5561107…` / 4585），需同步为 `a4f8704587446b8751b0d856bb9162be6704d2c8d88f0a0462b9c5c5fe65060b` / `24672`
（否则 `packaging/elden-userland/tools/verify.sh` 会报漂移）。本任务白名单不含该文件，故留空。

## 6. 自测（原始输出）

门禁（`reports/artifacts/edge-swipe-orientation-20261130/gates.log`）：

```
sh -n OK
shellcheck rc=0
dash -n OK
bash --posix -n OK
```

`sh lisgd-edge-swipe --selftest`（rc=0）：

```
== transform 归一化 ==
  [ok]   normal   -> normal
  [ok]   0        -> normal
  [ok]   90       -> 90
  [ok]   1        -> 90
  [ok]   180      -> 180
  [ok]   2        -> 180
  [ok]   270      -> 270
  [ok]   3        -> 270
  [ok]   flipped      -> 拒绝(rc=2)
  [ok]   flipped-90   -> 拒绝(rc=2)
  [ok]   4            -> 拒绝(rc=2)
  [ok]   garbage      -> 拒绝(rc=1)
  [ok]   <空>        -> 拒绝(rc=1)

== 映射表（物理边 ↔ 用户视觉边 ↔ lisgd 方向档） ==
transform=normal k=0   | 视觉L=L 视觉R=R 视觉T=T 视觉B=B | 档: L-DU L-DLUR L-LR L-ULDR R-DU R-UD R-URDL R-RL R-DRUL 
transform=90     k=270 | 视觉L=B 视觉R=T 视觉T=L 视觉B=R | 档: B-RL B-DRUL B-DU B-DLUR T-RL T-LR T-ULDR T-UD T-URDL 
transform=180    k=180 | 视觉L=R 视觉R=L 视觉T=B 视觉B=T | 档: R-UD R-URDL R-RL R-DRUL L-UD L-DU L-DLUR L-LR L-ULDR 
transform=270    k=90  | 视觉L=T 视觉R=B 视觉T=R 视觉B=L | 档: T-LR T-ULDR T-UD T-URDL B-LR B-RL B-DRUL B-DU B-DLUR 

== 行为仿真（视觉轨迹 → 面板坐标 → lisgd 分类器 → -g 表） ==
  [ok]   transform=normal 视觉L边 向内滑(向右)           面板(4,1520)->(304,1520) 边=L 档=LR dist=300 -> 命中(/usr/local/bin/elden-swipe-back-left)
  [ok]   transform=normal 视觉R边 向内滑(向左)           面板(1900,1520)->(1600,1520) 边=R 档=RL dist=300 -> 命中(/usr/local/bin/elden-swipe-back-right)
  [ok]   transform=normal 视觉T边 向内滑(向下)           面板(952,4)->(952,304) 边=T 档=UD dist=300 -> 未命中
  [ok]   transform=normal 视觉B边 向内滑(向上)           面板(952,3036)->(952,2736) 边=B 档=DU dist=300 -> 未命中
  [ok]   transform=90     视觉L边 向内滑(向右)           面板(952,3036)->(952,2736) 边=B 档=DU dist=300 -> 命中(/usr/local/bin/elden-swipe-back-left)
  [ok]   transform=90     视觉R边 向内滑(向左)           面板(952,4)->(952,304) 边=T 档=UD dist=300 -> 命中(/usr/local/bin/elden-swipe-back-right)
  [ok]   transform=90     视觉T边 向内滑(向下)           面板(4,1520)->(304,1520) 边=L 档=LR dist=300 -> 未命中
  [ok]   transform=90     视觉B边 向内滑(向上)           面板(1900,1520)->(1600,1520) 边=R 档=RL dist=300 -> 未命中
  [ok]   transform=180    视觉L边 向内滑(向右)           面板(1900,1520)->(1600,1520) 边=R 档=RL dist=300 -> 命中(/usr/local/bin/elden-swipe-back-left)
  [ok]   transform=180    视觉R边 向内滑(向左)           面板(4,1520)->(304,1520) 边=L 档=LR dist=300 -> 命中(/usr/local/bin/elden-swipe-back-right)
  [ok]   transform=180    视觉T边 向内滑(向下)           面板(952,3036)->(952,2736) 边=B 档=DU dist=300 -> 未命中
  [ok]   transform=180    视觉B边 向内滑(向上)           面板(952,4)->(952,304) 边=T 档=UD dist=300 -> 未命中
  [ok]   transform=270    视觉L边 向内滑(向右)           面板(952,4)->(952,304) 边=T 档=UD dist=300 -> 命中(/usr/local/bin/elden-swipe-back-left)
  [ok]   transform=270    视觉R边 向内滑(向左)           面板(952,3036)->(952,2736) 边=B 档=DU dist=300 -> 命中(/usr/local/bin/elden-swipe-back-right)
  [ok]   transform=270    视觉T边 向内滑(向下)           面板(1900,1520)->(1600,1520) 边=R 档=RL dist=300 -> 未命中
  [ok]   transform=270    视觉B边 向内滑(向上)           面板(4,1520)->(304,1520) 边=L 档=LR dist=300 -> 未命中

== 回归（默认参数 / 表规模） ==
  [ok]   ELDEN_SWIPE_EDGES=LR 时 -g 条数 = 9（左 1*4 + 右 1*5）
  [ok]   ELDEN_SWIPE_EDGES=LR（默认 LR，向后兼容）

SELFTEST: PASS
```

`ELDEN_TRANSFORM=90 sh lisgd-edge-swipe --selftest`（rc=0，尾部）：

```

== ELDEN_TRANSFORM=90 的解析结果 ==
  [ok]   -> transform=90 k=270，运行期手势表：
         -g 1,B,RL,*,R,/usr/local/bin/elden-swipe-back-left
         -g 1,B,DRUL,*,R,/usr/local/bin/elden-swipe-back-left
         -g 1,B,DU,*,R,/usr/local/bin/elden-swipe-back-left
         -g 1,B,DLUR,*,R,/usr/local/bin/elden-swipe-back-left
         -g 1,T,RL,*,R,/usr/local/bin/elden-swipe-back-right
         -g 1,T,LR,*,R,/usr/local/bin/elden-swipe-back-right
         -g 1,T,ULDR,*,R,/usr/local/bin/elden-swipe-back-right
         -g 1,T,UD,*,R,/usr/local/bin/elden-swipe-back-right
         -g 1,T,URDL,*,R,/usr/local/bin/elden-swipe-back-right

SELFTEST: PASS
```

主机侧 supervisor 冒烟（假 `lisgd` + 假 `wlr-randr`，`ELDEN_SCREEN_GEOM=1904x3040`、`ELDEN_TOUCH_NODE=/dev/null`；
原始日志 `reports/artifacts/edge-swipe-orientation-20261130/supervisor-smoke.log`）：

```
transform=normal(src=wlr-randr) 启动 → 手势表 -g 1,L,…/R,…
写 /tmp/fake-t 由 normal 改 180 后 ≤2 s：
  屏幕方向变化 normal -> 180（src=wlr-randr），重启 lisgd
  → 手势表变成 -g 1,R,UD/URDL/RL/DRUL（视觉左=物理 R）+ -g 1,L,UD/DU/DLUR/LR/ULDR（视觉右=物理 L）
  同时存活的 lisgd 子进程始终 = 1（kill+wait 后才起新的）
把假 wlr-randr 改成 `Enabled: no`（灭屏形态）：
  本次轮询读不到 transform（灭屏/输出 disabled？），保持上次已知 transform=180  ← 只 warn 一次，不重启
kill -TERM → “收到终止信号，已停止 lisgd”，子进程 0 残留（pgrep 复查为空）
```

## 7. 真机验证命令（父代理执行；本任务**未**跑，只读 + 主机侧）

前提：`/dev/uinput` 可用、目标前台窗口（如 `foot`）、`tools/uinput-touch` 已部署。
注入器坐标 = **面板物理像素**（`VS_W/VS_H` 默认 1904x3042，脚本内部归一到 65535，lisgd 再映射回同一像素）。

```sh
# ① 读真值：当前 transform（灭屏时没有 Transform 行，先亮屏）
su -s /bin/sh xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 wlr-randr' \
  | grep -E 'Enabled|Transform'
# 物理模式（应恒为 1904x3040）+ 触摸节点
head -1 /sys/class/drm/card*-DSI-1/modes; grep -A6 'N: Name="NVTCapacitiveTouchScreen"' /proc/bus/input/devices

# ② 取脚本自己为某个 transform 生成的手势表（自校验过的同一份）
TR=90
G=$(ELDEN_TRANSFORM=$TR sh /usr/local/bin/lisgd-edge-swipe --selftest \
     | sed -n 's/^ *\(-g 1,[^ ]*\)$/\1/p' | tr '\n' ' ')
echo "$G"        # transform=90 时应含 -g 1,B,DU,…（左）与 -g 1,T,UD,…（右）

# ③ 虚拟触屏常驻 25 s，窗口内起第二个 lisgd（-v 打印 degrees/edge，不碰面板）
/usr/local/bin/uinput-touch hold-swipe 952 3036 952 2736 25000 16 &   # 例 A：T=90 的“视觉左边缘向内滑”
NODE=$(awk '/N: Name="elden-virtual-touch"/{hit=1;next} hit&&/H: Handlers=/{for(i=1;i<=NF;i++) if($i~/^event/){print "/dev/input/"$i; exit}}' /proc/bus/input/devices)
sleep 1
lisgd -v -d "$NODE" -w 1904 -h 3040 -r 45 -t 60 -m 800 $G 2>/tmp/lisgd-t$TR.log &
sleep 1; echo "前台 foot 顶层数: $(runuser -u xuqianhui1001 -- wlrctl toplevel list | grep -c '^foot:')"
wait; grep -E 'degrees|Execute' /tmp/lisgd-t$TR.log
```

逐例（坐标 = 面板物理坐标；注入器参数 `<X1> <Y1> <X2> <Y2>`）：

| transform | 例 | 注入（hold-swipe 参数） | 期望 |
|---|---|---|---|
| 90 | 视觉左边缘向内滑 | `952 3036 952 2736` | `degrees≈0`（DU）、edge=B ⇒ **Execute 左回调，窗口关闭** |
| 90 | 视觉顶边向内滑 | `4 1520 304 1520` | `degrees≈90`（LR）、edge=L ⇒ **无 Execute** |
| 270 | 视觉左边缘向内滑 | `952 4 952 304` | `degrees≈180`（UD）、edge=T ⇒ **Execute 左回调** |
| 270 | 视觉底边向内滑 | `1900 1520 1600 1520` | `degrees≈270`（RL）、edge=R ⇒ **无 Execute** |
| 180 | 视觉左边缘向内滑 | `1900 1520 1600 1520` | `degrees≈270`（RL）、edge=R ⇒ **Execute 左回调** |
| 180 | 视觉顶边向内滑 | `952 3036 952 2736` | `degrees≈0`（DU）、edge=B ⇒ **无 Execute** |
| normal | 视觉左边缘向内滑（回归） | `4 1520 304 1520` | `degrees≈90`（LR）、edge=L ⇒ **Execute 左回调** |
| normal | 视觉底边向内滑（回归） | `952 3036 952 2736` | `degrees≈0`、edge=B ⇒ **无 Execute** |

> 上表坐标就是 `--selftest` 仿真里打印的同一组「面板(...)->(...)」值，两边不会漂。
> 端到端（不手搓 lisgd）也可：`ELDEN_TOUCH_NAME=elden-virtual-touch ELDEN_TRANSFORM=$TR
> /usr/local/bin/lisgd-edge-swipe`（先用 `hold-swipe ... 30000` 把设备顶住，脚本自己能按名字找节点）。
> **不要** `systemctl restart lisgd-edge-swipe` 来做这一步（真 lisgd 仍绑物理屏，会和注入器抢同一手势表观察面）。

## 8. 未覆盖边界（诚实清单）

1. **真机未验证**：本文所有方向映射来自规范 + wlroots 源码 + lisgd `-o` 三方差分推导与坐标仿真，
   **没有**在旋转后的真机上用手/注入器确认「转过来就顺手」。§7 的命令未跑。
2. **`wlr-randr` 在灭屏时无 `Transform`**：轮询期只能沿用上次值。若设备**在灭屏状态下被旋转**
   （典型：装兜里转一圈再亮屏），亮屏后第一次轮询才能纠正（≤2 s），此前的手势按旧方向。
3. **flipped 变体不支持**：本机型 phoc 自动旋转不用 flipped；一旦出现只 warn 一次并按 normal 走
   （= 完全错位，但会留日志）。要支持得引入镜像语义（左/右互换），没有真机手段验证，故意不做。
4. **角区交叉触发**：lisgd 会把同时贴两条边的起手判成 corner（`TL/TR/BL/BR`），而 corner 既匹配
   「水平边」也匹配「竖直边」的绑定 ⇒ 从**视觉底边靠左角**斜向内滑，在 transform=90/270 下可能
   触发返回。这是 2026-11-28 之前就有的固有行为，本轮未改（`--selftest` 只测中点，避开 corner）。
5. **重启盲区**：transform 变化时 `kill` + `wait` + 重新 `exec` 之间约几十毫秒没有 lisgd，
   这期间的手势丢失（可接受，但要知道）。
6. **只覆盖 `-g` 的边/档，不改 lisgd 本身**：`-t/-m/-r` 语义、`edge` 带宽度（lisgd 内建 20 px，
   与 `-w/-h` 无关的常量）均未动；也未启用 lisgd 的 `-o`（用我们自己的表，便于 `--selftest` 断言，
   且避免与 `-w/-h` 的边界尺寸计算纠缠）。
7. **`ELDEN_SWIPE_EDGES=L`（或 `R`）时**，`--selftest` 只断言被启用那一侧（另一侧按「必须不触发」判定），
   这是有意的：断言随配置走，不是放松判据。
8. `MANIFEST.tsv` 未同步（§5）——父代理提交前必须补，否则 userland 校验门会红。

---

## 9. ★父代理上机验证（2026-11-30 06:20，真机）—— ⚠️ **第 3–4 步已被 §10 更正/作废，勿引用**

| 步骤 | 动作 | 读数 |
|---|---|---|
| 1 | 部署（`/usr/local/bin/lisgd-edge-swipe`，sha256 `a4f87045…`，先备份 `/root/lisgd-edge-swipe.bak-20261130`）后 `systemctl restart lisgd-edge-swipe` | `systemctl is-active` = **active** |
| 2 | 读服务日志 | `lisgd-edge-swipe: node=/dev/input/event4 geom=1904x3040 transform=90(src=wlr-randr) threshold=60 timeout=800ms leniency=45 edges=LR` + `手势表 transform=90: -g 1,B,RL,… -g 1,B,DU,…L / -g 1,T,…R`（**边 B/T、方向档整套旋转**，与 §3 表逐字一致） |
| 3 | 旋转符号独立复核（父代理自己的实验，不看 lane 报告） | 锁屏上用注入器在**横屏（transform=90）**下从物理 x 递减方向拖动 ⇒ 屏幕解锁（= 视觉「向上」）⇒ 视觉 up = 物理 `RL`(270°) ⇒ §1「物理度数 = 视觉度数 + 270」成立 |
| 4 | ~~真机端到端（第二个 lisgd 实例盯虚拟触屏…）~~ **❌ 作废（2026-11-30 08:1x 更正）**：当时的手势串字段序写反 ⇒ lisgd 根本没匹配，窗口消失是**合成器自己的边缘手势**；真因与修复见 **§10** | — |

**仍待人手的只有手感**：真人横向持机时左/右边缘弧形内滑一次（本机注入器只能造直线轨迹，且真触摸屏节点不可注入）。

---

## 10. ★★ 事故与更正（2026-11-30 08:1x，用户报「侧边栏滑动无效」→ 修复 → 用户复验「这回正常了」）

### 10.1 结论先说

**本文件 §9 第 4 步的「真机端到端 PASS」是假阳性，作废。**当时用的手势串字段序是错的（见 10.2），
lisgd 根本没匹配；窗口消失是合成器自己的边缘手势造成的，被当成了我们的回调生效。
**真因 = `-g` 字段序写反**：lisgd 的格式是 `nfingers,swipe,edge,distance,actmode,command`（**方向档在前、边在后**），
而重写后的脚本拼成了 `-g 1,<边>,<方向档>,…`。lisgd 对取值不校验 ⇒ 第 2 段 `"L"/"R"`/第 3 段 `"DU"` 全不中，
结构体字段留未初始化值 ⇒ 实际生效 ≈「任意边 + 方向 DU」⇒ **横向侧滑永远不匹配，且零报错零日志**。

### 10.2 定因判据（可复跑）

```
lisgd -v -d <node> -w 1904 -h 3040 -r 45 -t 60 -m 800 -g 1,LR,L,*,R,/bin/true   # 正确字段序
```
- 修前（错误字段序）：9 行 `Cfg(f=1/s=0/e=0/d=0) <=> Evt(…)`，**没有 `Execute`**；
- 修后：`Cfg(f=1/s=4/e=2/d=0) <=> Evt(f=1/s=4/e=2/d=1)` 紧跟 **`Execute /usr/local/bin/elden-swipe-back-left`**；
  父代理用虚拟触屏注 `左边缘 + 向右滑`（物理 L 边、`DU` 档）实测 **hit-a=1 / hit-b=0**（左回调命中，右回调未动）。

### 10.3 两个伴生坑（本文件 §1.4 需要修正的认知）

1. **`-r 45` 下「档」不是标称角**：`gesturecalculateswipe()` 的 if/else 链按 DU(0)→DLUR(45)→LR(90)→… 顺序**先命中者赢**，
   每档 ±45° ⇒ 度数 90° 的纯水平滑动被判成 **DLUR(4)**，不是 LR(2)（实测 `Evt s=4`）。
   本文 §1.4/§3 表里的「档名」是按标称角写的，**绑定集合本身没错**（左边缘含 DLUR），但不能据此推断「LR 才能触发」。
2. **lisgd 会自动旋转表**：`WAYLAND_DISPLAY` 存在时它自己读 output `transform` 并旋转整张 `-g` 表；我们在表里已旋过
   ⇒ 现已显式加 **`-o 0`** 钉死（服务里没有 display 所以以前没暴露，手工在会话里跑会双重旋转）。

### 10.4 修复内容（`packaging/elden-userland/files/usr/local/bin/lisgd-edge-swipe`，sha256 `e496f19b…`，634 行 / 26 394 B）

- 抽出**唯一**拼装点 `emit_gargs <transform>`，字段序固定为 `-g 1,<方向档>,<边>,*,R,<cmd>`；
- lisgd 调用加 `-o 0`；
- `--selftest` 新增**回归段**（35 项断言）：每条 `-g` 第 2 段必须 ∈ 方向档集合、第 3 段 ∈ 边集合、组数 > 0；
  并做阴性对照（把字段序改回旧值 ⇒ `SELFTEST: FAIL`，实测 4 项判红）；
- 设备已部署（`/root/lisgd-edge-swipe.bak2-20261130` = 上一版），`systemctl restart lisgd-edge-swipe` 后
  `transform=90` 下日志 = `-g 1,RL,B,…L / 1,DU,B,…L / …T…R`（边 B/T + 档整套旋转，字段序正确）。

### 10.5 用户验收

用户真手指复验：**「这回正常了」**（横向持机、transform=90 时侧边内滑返回生效）。
教训已入 `PITFALLS #785`（`PITFALLS/sessions/617-lisgd-g字段序写反等于静默失效.md`）。
