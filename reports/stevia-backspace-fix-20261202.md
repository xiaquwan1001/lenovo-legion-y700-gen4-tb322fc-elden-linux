# stevia OSK「退格键完全没反应」回归：定位、修法、落盘与上机（2026-12-02 16:2x CST）

> 输入 = 子代理只读分析 `reports/artifacts/stevia-backspace-20261202/analysis.md`（原文，含源码行号与逐条路径推演）。
> 本轮 = 父代理独立复核 → 把草案拆成两枚正式补丁 → 交叉重编 → 上机 → 设备侧核到「新 inode 在跑」。
> 设备：TB322FC/elden，内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`，OSK = `/usr/local/bin/phosh-osk-stevia`（overlay 件）。

## 0. 结论（数字先）

| 项 | 读数 |
|---|---|
| 根因 | 本机补丁 `layout/0006` 把 `pos_input_surface_handle_backsapce()` 从「发真 `KEY_BACKSPACE` 键事件」改成 `delete_surrounding_text(1,0)`；配合 `rime/0006`（pipe completer 恒 active）⇒ 已提交文本上的退格走 IM 编辑，客户端当空操作 ⇒ **无键事件、无编辑、界面零反应** |
| 上游 bug？ | **不是**。本次现象 100% 由本机 `layout/0006` 造成；分析另找出 3 条可投递的上游素材（keypad 字面量已投 #127/!344、`delete_surrounding_text` 缺 UTF-8 助手、pipe 空 stdout 越界读） |
| 修法 | 默认回上游语义（真键事件）+ IM 路径退为 `POS_BACKSPACE_VIA_IM=delete-surrounding` 开关（给 droidloom 留）+ 开关打开时按「末个 UTF-8 字符」删 + keypad 退格走共用 `submit_symbol()` + pipe 空 stdout 健壮性修 |
| 落盘 | `patches-userland/stevia-059-20261129/layout/0007-backspace-via-real-key.patch`、`…/rime/0007-pipe-empty-stdout.patch`；lane 内提交 `533a9b3` |
| 门禁 | 两枚 `git apply --check` rc=0（对 `build/sync-stevia-20261129` 现树，即 0006 之后）；`ninja -C _b-059` **6/6 步、0 warning、rc=0** |
| 上机 | payload 重打（`meson install --destdir`，`diff -rq` 证「只有 `/usr/local/bin/phosh-osk-stevia` 变」）→ `deploy.sh --apply`；设备文件 sha256 `26d864f7…`，新进程 pid **179187**、`/proc/179187/exe` 指向新件、`strings` 命中 `POS_BACKSPACE_VIA_IM` |
| 未验 | **真触点**（我没法按键）：需用户弹键盘在 native 客户端 + pipe preedit 空/非空两种状态各按一次退格确认 |

## 1. 为什么上一版会「一点动静都没有」（复核结论）

分析里给的路径逐条复核成立，关键三跳：

1. `rime/0006` 让 `completer_composes_by_itself()` 认 `"pipe"` ⇒ `is_completion_mode()` 恒真 ⇒ **每个键先喂 completer**；
2. `pos-completer-pipe.c` 在 preedit 非空时改自己 preedit 并返回 TRUE ⇒ 调用方 `return`（宿主不动，属设计）；
3. preedit 为空时落到 `handle_backsapce()`，而 `layout/0006` 让它发 `delete_surrounding_text(1,0)`：长度单位是字节、语义相对客户端上报的 surrounding text ⇒ 终端类客户端不用该通路、其余客户端此时常见空操作 ⇒ **既无键事件也无编辑**。

⇒ 「pipe 吞退格」是设计（分析里已排除「双删」假设），真正坏的是第 3 跳。`layout/0006` 原本要解决的是 0.46 时代 droidloom「按事件码转发、不认私有 keymap」的问题（`PITFALLS #774`）。

## 2. 落地的两枚补丁（拆分理由）

草案是一枚合并补丁；落地拆成两枚，因为二者可独立取舍：

- `layout/0007-backspace-via-real-key.patch`：`pos_input_surface_handle_backsapce()` 恢复 `pos_vk_driver_key_down/up("KEY_BACKSPACE")`；IM 编辑仅在 `POS_BACKSPACE_VIA_IM=delete-surrounding` 时使用，且用新增 `pos_input_surface_last_char_len()` 删整个 UTF-8 字符；`on_keypad_symbol_pressed()` 的退格改走 `pos_input_surface_submit_symbol()`（= 上游 MR !344 v2 形状，顺带消掉 0.59 现存 bug「IM 活跃时 keypad 退格提交字面量 `KEY_BACKSPACE`」）。
- `rime/0007-pipe-empty-stdout.patch`：`on_communicate_finish()` 对空 stdout 不再读 `stdout_buf[-1]`（preedit 被删空时必现）。

**行为变化如实记账**：droidloom 侧若依赖旧行为，需在 OSK 的 user 环境里置 `POS_BACKSPACE_VIA_IM=delete-surrounding`（`systemctl --user set-environment` 后重启 OSK）。默认（不设）走 0.59 上游语义。

## 3. 门禁与上机原始读数

```
# 落盘前
git apply --check …/layout/0007-backspace-via-real-key.patch   → rc=0
git apply --check …/rime/0007-pipe-empty-stdout.patch          → rc=0
# 交叉重编（build-slot take y700-elden:stevia-0007 --jobs 12 → drop）
[1/6] Compiling C object …/pos-completer-pipe.c.o … [6/6] Linking target src/phosh-osk-stevia   rc=0
# payload 只差一枚文件
diff -rq /tmp/stevia-old /tmp/stevia-destdir
  文件 stevia-old/usr/local/bin/phosh-osk-stevia 和 /tmp/stevia-destdir/usr/local/bin/phosh-osk-stevia 不同
# 上机
deploy.sh --apply root@192.168.7.1 → sha256sum /usr/local/bin/phosh-osk-stevia = 26d864f7…edc0b1
readlink -f /proc/179187/exe = /usr/local/bin/phosh-osk-stevia；strings -a … | grep -c POS_BACKSPACE_VIA_IM = 1
systemctl --user show-environment | grep BACKSPACE → (未设置 = 默认真键事件)
```

## 4. 顺带修掉的一个部署脚本缺陷（PITFALLS 级）

`deploy.sh` 原来用 `pkill -x phosh-osk-stub / phosh-osk-stevia` 重启 OSK。**`comm` 截断到 15 字符 ⇒ 进程名实为 `phosh-osk-stevi`，`pkill -x` 永不命中**：本轮实测第一次 `--apply` 后文件已换、进程仍是旧 pid 93917（旧 inode），「部署成功」是假绿。
已把 apply / rollback 两处都改为 `pkill -f "[p]hosh-osk-stevi"`（字符组避免自匹配，同项目既有设备侧写法），并重新按 pid 杀掉旧进程验证 phosh 拉起了新件（pid 179187）。

## 5. 未做 / 待用户

1. **真触点未验**：需在设备上弹键盘，分别测 ① native 客户端（如 gnome-text-editor）退格 ② 中文 pipe preedit 非空时退格（应只删 preedit）③ preedit 删空后再退格（应删宿主文本）——前两版就是这样坏的，只有按键才能定论。
2. **未投上游**：本机补丁形状（env 开关 + 本地 keymap 依赖）不适合直接投；可投的是分析里列的 3 条独立素材，需按外发策略先出 `send-approval.sh --request` 摘要给用户。
3. **`scripts/ime-single-stack.sh` 的 schema 改名（`sm.puri.phosh.osk`→`mobi.phosh.osk`）仍是 11-29 就登记的同批待办**，与本轮无关，未动。
