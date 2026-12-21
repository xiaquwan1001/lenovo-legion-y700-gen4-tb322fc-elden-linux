# T74 余项 — `wp_navigation_intent_v1` interface XML RFC 定稿（2026-12-08）

- lane = M；本轮**只写文件，零外发**（未评论、未发信、未建 MR、未 push），未碰设备。
- 产物：`patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml`（新件，v1 未覆盖）、
  同目录 `email-draft.txt`（59 行）、`REVIEW-CHECKLIST.md`（8 项）、本文件。
- 上游惯例依据 = `wayland-protocols` main 快照的 `README.md` / `GOVERNANCE.md`（本轮现取，落 `/tmp/wpsrc`）
  + 本机 `staging/*.xml` 逐文件取证（`/usr/share/wayland-protocols`，`wayland-scanner 1.24.0`）。
- 前序件：`xdg-nav-v1.xml`（11-29，本目录）、`archive/20261219-reports-old/wayland-nav-protocol-draft-20261203.md` 与
  `patches-userland/wayland-protocols-nav-20261203/wp-navigation-intent-v1.xml`（12-03 中间稿）、
  `archive/20261219-reports-old/gesture-protocol-references-20261201.md`（三阶段先例/keysym 否决）。

## 0. 一句话结论

v2 把 11-29 的 `xdg_nav_v1`（绑 `xdg_surface`、带 `phase`/`serial`、`xdg_` 命名）收紧成
**两接口 / 4 请求 / 1 事件 / 3 枚举**（`error`/`direction`/`availability`；v1 的 `phase` 已删） 的 `wp_navigation_intent_v1`：命名空间、消息集、生命周期与错误语义
全部落到上游条文可逐句对应的位置；`wayland-scanner --strict` 五模式 + DTD + `gcc -Werror` 全绿。
裁定建议 = **新协议成立，不并进既有协议**；若被拒，退路阶梯见 §6。

## 1. 改了什么，每处一句理由（先例点名）

对 `xdg-nav-v1.xml` 的实质改动 12 处（按影响排序）：

| # | v1 | v2 | 理由（先例） |
|---|---|---|---|
| 1 | 事件 `navigation_intent(kind, phase, serial)`，`phase ∈ {begin,update,end,cancelled}` | `intent(direction)` 单事件 | #343 note_3818251（agx）裁定「gesture 本身不进协议」；且最常见路径下 `wl_touch.cancel` 已认领序列，客户端手里没有可比对的输入 serial ⇒ `serial` 只会诱导错误关联。`wp_pointer_gesture_swipe_v1.end` 带 `serial`/`cancelled` 的前提是它有自己的 begin→update→end 周期，本协议没有周期 |
| 2 | 锚 `xdg_surface`（依赖 xdg-shell） | 锚 `wl_surface` | 上游 #343 note_3817974「不该绑 xdg-shell」+ note_3819264 质疑；per-surface 附加对象形状照 `wp_content_type_v1` / `wp_tearing_control_v1` / `wp_fractional_scale_v1`（三者都是 `wl_surface` 级附加对象、global 建、`*_exists` 错误、surface 亡则 inert） |
| 3 | `xdg_nav_v1` + `xdg_navigation_v1`（词干不一致） | `wp_navigation_intent_manager_v1` + `wp_navigation_intent_v1` | README「Interface naming convention」要求接口同词干 + `_v1`；GOVERNANCE §2.1.3/§2.1.4 把 `xdg_` 限定为「客户端配置 surface 当窗口、影响其管理」，本协议不配置任何窗口属性 ⇒ `wp_`（plumbing）。同形先例 `wp_content_type_manager_v1` / `wp_cursor_shape_manager_v1` |
| 4 | 错误名 `already_constructed`（歧义：wlr-layer-shell 里此名指「已 attach buffer」） | `navigation_intent_exists`，并明写「抛在 manager 对象上」 | `wp_content_type_v1.error.already_constructed`、`wp_tearing_control_v1.error.tearing_control_exists`、`wp_fractional_scale_v1.error.fractional_scale_exists` —— 现代 per-surface 附加协议一律 `<stem>_exists`；错误归属（哪一侧对象收错）v1 完全没写，属真缺口 |
| 5 | `destroy` 只写「destroy the navigation object」 | 补「此后不再发 intent，合成器必须不再依赖已上报的可用性；不影响其它对象；不占/不释放任何输入」 | 客户端在 surface 拆除时销毁对象，若旧可用性仍影响 shell fallback 就是隐式状态泄漏；措辞照 `wp_tearing_control_v1` 的 destroy 描述 |
| 6 | 无 `since` 制式说明，且顶层 description 自述「experimental and transitional … eventually integrated into xdg-shell」 | 顶层改为 README 逐字 RFC 2119 段 + `staging/*` 通用免责段 | 与「不绑 xdg-shell」的结论自相矛盾（那是 old 稿的过期判断）；README「Use of RFC 2119 keywords」给了必须逐字引用的句子，v1 用的是自造句 |
| 7 | 每个 `<arg>` 无 `summary` | 全部补齐 `summary` | `staging/` 全部件都带（`wp_fractional_scale_v1`、`pointer-gestures` 逐条有），生成文档与 `--strict` 之外的人读面 |
| 8 | 枚举无 `<description>` | `direction`/`availability`/`error` 各加一句人话说明 | `wp_cursor_shape_device_v1.shape`、`ext-workspace-v1.state` 均带 enum description；且 `error` 需要说明「抛在哪个对象」 |
| 9 | `kind ∈ {back, forward}` 无来由 | 改名 `direction`，并写明「命名取 Linux 输入栈既有词汇 `BTN_BACK`/`BTN_FORWARD`、`XF86Back`/`XF86Forward`；两个方向都不是强制，没有 forward 历史的视图报 unavailable」 | 直接回答「枚举是否硬编码了某平台语义」：映射到的是 evdev/keysym 的跨桌面词汇，不是 Android 的 `OnBackInvokedCallback`（该比喻已从 XML 移入 MR/邮件文本 —— 通用协议文本里不塞平台 API 名） |
| 10 | `set_availability` 描述「compositor may use it to … shape gesture feedback」 | 删掉「shape gesture feedback」等手势面措辞，保留「决定本次输入归谁 / fallback 由合成器定」 | 手势反馈属被移出范围的第 2 类（#343 二分法）；协议文本里出现手势会诱导评审要求补几何 |
| 11 | 版权「the y700-elden authors」 | 「Copyright © 2026 Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>」 | 上游每件都写真人；且 `y700-elden` 是机型仓名，按项目风格硬线（通用代码/通用文本不出现产品与仓名）不得进上游文本 |
| 12 | 跨多 surface 的可用性冲突无规定 | 明写「视图跨多 surface 时应报同一份状态；对象间不一致时合成器行为 unspecified」+「客户端只可发枚举内定义值」 | 退让的代价必须写在条文里，不能留给「合成器自己猜」；`unspecified` 是上游处理边界情形的常规写法（`wp_fractional_scale_v1` 对 subsurface 取整即「not defined」） |

**刻意不改的 3 处（记录判据，防下轮重做）**：
① 不加 `invalid_*` 错误给 `set_availability` —— 先例 `wp_content_type_v1` / `wp_tearing_control_v1` 对枚举参数也不加错误，改为条文写「只可发枚举内定义值」；
② 不加 `since="1"` —— `staging/*` 只在 v2+ 新增消息上带 `since`（`color-management-v1.xml`）；
③ 不加 `time`/`progress`/`cancelled:int` —— `cancelled:int` 当布尔正是 `pointer-gestures` 的旧形状，上游口味是两值枚举。

## 2. 机检（命令 + 真实输出）

```bash
cd ~/y700-elden && W=patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml
wayland-scanner --strict client-header  $W /tmp/nav2/nav-client-header.h
wayland-scanner --strict server-header  $W /tmp/nav2/nav-server-header.h
wayland-scanner --strict private-code   $W /tmp/nav2/nav-private-code.c
wayland-scanner --strict public-code    $W /tmp/nav2/nav-public-code.c
wayland-scanner --strict enum-header    $W /tmp/nav2/nav-enum-header.h
```

实测（`wayland-scanner 1.24.0`，`--strict` = DTD 校验不过即非零退出）：

```
client-header -> rc=0  stderr_bytes=0  out=14750
server-header -> rc=0  stderr_bytes=0  out=13703
private-code  -> rc=0  stderr_bytes=0  out=2735
public-code   -> rc=0  stderr_bytes=0  out=2461
enum-header   -> rc=0  stderr_bytes=0  out=2197
plain client-header rc=0            # 非 --strict 对照
```

格式/结构常识检查（本机**无 `xmllint`**，用等价物，命令可复现）：

```bash
python3 -c "from lxml import etree;d=etree.DTD('/usr/share/wayland/wayland.dtd');\
doc=etree.parse('$W');print('DTD validate:',d.validate(doc))"   # -> DTD validate: True, errors: []
grep -cP '\t' $W        # -> 0   tabs
grep -cP ' +$' $W       # -> 0   trailing whitespace
awk 'length>80' $W      # -> 空  行长 ≤ 80（唯一非 ASCII = 版权行的 ©）
gcc -std=c99 -Wall -Wextra -Werror -pedantic -I/tmp/nav2 -c /tmp/nav2/nav-private-code.c   # -> rc=0
gcc -std=c99 -Wall -Wextra -Werror -pedantic -I/tmp/nav2 -c /tmp/nav2/t.c                 # -> rc=0（两个 header 一起 include）
```

`xmllint --noout` 若要跑：`apt install libxml2-utils`（本轮未装，用 DTD 校验等价替代）。

## 3. 与 v1 的 diff 摘要

结构（`xml.etree` 直读）：

| | v1 | v2 |
|---|---|---|
| protocol 名 | `xdg_nav_v1` | `navigation_intent_v1` |
| 接口 | `xdg_nav_v1`, `xdg_navigation_v1` | `wp_navigation_intent_manager_v1`, `wp_navigation_intent_v1` |
| 请求 | 4（两对象各 2） | 4（名字：`destroy`,`get_navigation_intent` / `destroy`,`set_availability`） |
| 事件 | 1（带 `kind`,`phase`,`serial`） | 1（`intent`，带 `direction`） |
| 枚举 | 4（`error`,`kind`,`phase{4}`,`availability`） | 4（`error`,`direction`,`availability`；`phase` 删除） |
| 依赖 | `xdg-shell.xml`（`xdg_surface`） | 无（`wl_surface`） |

文本量：v1 156 行 / 7164 B → v2 186 行 / 8834 B，`diff -u` 变动 228 行（几乎整文件重写，因为 1/2/6 三处是结构级）。

## 4. 裁定建议：新协议 vs「复用现有协议 + 一个 event」

只做这一次判断，不重复论证。

**正（新协议）**：本议题需要**两条方向相反的消息** —— 意图（合成器→客户端，只有合成器知道用户做了什么）与可用性（客户端→合成器，只有客户端知道有没有历史）。「复用 + 一个 event」只能满足前一半：**event 天生没有回程**，而可用性恰恰是 agx 在 #343 note_3818255 提这个议题的原始动机（「so it could close the app when back is unavailable」）。没有回程，合成器在吞手势之前仍只能猜，等于没解决。新协议还能让本议题独立于 xdg-shell 版本、可单独实验期迭代、可按件移除。

**反（复用 + 一个 event）** —— 逐个候选都查过：
- 加 `xdg_toplevel.navigation_intent`：合法（向后兼容加事件只需 minor 版本），但 (a) 仍缺回程，得同时加一条 `set_availability`，等于在**稳定协议**里做一次大改，代价高于新协议；(b) popup / IME surface 拿不到（它们没有 xdg_toplevel）；(c) 与 #343 已收敛的「不绑 xdg-shell」相反。
- 挂 `wp_pointer_gesture_swipe_v1`：该协议按定义是 touchpad 间接设备，且报几何；要装 back 语义得删几何再加状态，得到的就是新协议换个文件名。
- 挂 `!526`（`ext_input_trigger_*`）：投递对象是订阅方、与手指下 surface 无关，且没有「现在有没有用」的状态；该 MR 本身还是 open/未合，等于把议题押在别人未定的稿上（判据保持：它若长出锚定+状态，我们就降级成它的一个 action 名）。

**结论：新协议**。reviewer 会先问的两点及本稿的答法：
1. 「为什么不是 `xdg_toplevel` 上的一条事件？」→ §4 反 (a)(b)(c) 三条，写在 email-draft 的 `xdg-shell:` 与末段「One question」里。
2. 「为什么不按焦点投给客户端？」（RAOF 路线）→ 状态必须与投递同地址；一旦按焦点投递，「这份可用性属于谁」不可判定。已在 `archive/20261219-reports-old/wayland-343-raof-challenge-20261203.md` 论证过，本轮不重开。

## 5. 降级方案（若被拒，逐级退，不重写）

1. **只嫌命名/单位**：把 `set_availability` 挪到 `xdg_toplevel`（`xdg_` 前缀 + `stable/xdg-shell` 依赖），`intent` 留在 surface 对象上。XML 改动 = 一个接口搬家 + meson deps 一行，形状不变。
2. **嫌 `wp_` 入池门槛（3 ACK + 3 实现，GOVERNANCE §2.2.2/4）太高**：走 `experimental/`（`xx_navigation_intent_*`）。GOVERNANCE §2.2.1 只要「合法 XML + 提案 MR + 明确标注 experimental」，两周即可合入；XML 改动 = 前缀 `xx_` + 免责段一句话（12-03 已在 `patches-userland/.../experimental/` 备好这份机改变体）。
3. **只认「一个 event」的极简派**：先只把 `intent` 作为 xdg-shell 的事件投出去，可用性留作后续协议；代价明说 —— 关窗 fallback 退化为合成器本地策略，本议题一半目标不达成。
4. **整体被拒**：本机落成 phoc/phosh 私有协议（同 `phoc_layer_surface_effects_v1` 的命运），台账记「缺口」而不是「已解决」，等任一工具包明确要。
5. **地板**：keysym（`XF86Back`）仅作本机过渡，**不作提案**（`archive/20261219-reports-old/gesture-protocol-references-20261201.md` §2 四条否决判据仍然有效）。

## 6. 下一步（谁去发）

- **投递人 = 用户（Qianhui Xu）本人**，agent 不代发（`AGENTS.md` 外发口径 + `scripts/send-approval.sh --request` 闸）。渠道优先级：
  1. **fd.o 网页登录态**在 #343 增量发一条（贴 XML 链接 + email-draft 的「One question」段）。**不要走 PAT API** —— T74 实测恒 400 `recognized as spam`（Akismet 新账号判定），网页路径 2026-11-30 已成功一次（note 3818229）。
  2. 同步 wayland-devel 回原线程（`In-Reply-To` = 线程最新 MID），正文用 `email-draft.txt`（59 行，含 AI 披露）。
  3. 只有在 #343 拿到「形状可以」的答复后才开 MR（`staging/navigation-intent/` + `meson.build` 一行 + `README` 带 Maintainers）。
- **发之前必须补的两件**（本轮做不到，属缺证）：① #343 最新 notes（`user_notes_count=15`、`updated_at=2026-12-04`，**匿名 API 401**，需登录态读；`updated_at` 晚于我方末条 note 3821089「12-01」，说明 12-01 之后有人发言，内容未知）；② 上游完整测试门（需 `wayland-scanner ≥ 1.25.0`，本机 1.24.0）。

## 7. 缺证 / 未解决（不粉饰）

1. **#343 12-04 之后的 notes 内容未知**（匿名 401、网页被 Anubis 挡）—— 因此「agx 是否已 ack 形状」仍无证据；`email-draft.txt` 的「One question」正是为这个缺口准备的：只问一个决定，不夹带论证。
2. **命名空间归属未裁决**（`wp_` plumbing vs `xdg_` 窗口管理）—— 按 GOVERNANCE §2.1.3/4 的字面读法选了 `wp_`，维护者可能按「可用性影响窗口管理」判成 `xdg_`；改动机械（前缀 + deps）。
3. **实现配额**：`wp_`/`xdg_` 需 3 个开源实现（1C+2S 或 2C+1S）；现有 = phoc 原型（1 server）+ 待写 toy GTK client（1 client），**缺 1 server 或 1 client**。
4. **`!526` 是否同一条线**仍缺证（维护者未表态）。
5. 本机 `wayland-scanner` 1.24.0，上游完整 `meson -Dtests=true` 门未跑（需 1.25.0）。
