# T98 上机实验：foot 里收起 OSK 后再点输入区不回（机制定论）

> 轮次：2026-12-03T00:5x–01:0xZ（本机 08:5x–09:0x CST）。父代理直接上机，未改任何设备文件。
> 前置：设备桌面在跑（session `c21` seat0 tty7 = greeter 类，`phoc` 26994 / `phosh` 27067 / `phosh-osk-stevia`），`foot` 窗口在；`device-ctl lock-state` = `state=no`。

## 1. 判据本体（唯一真源）

`sm.puri.OSK0` 的 `Visible` 属性（`busctl --machine=xuqianhui1001@.host --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible`）。
注意：**`Visible` 不可写**，隐藏/显示必须调方法 `SetVisible b false|true`（直接 `set-property` 报 `Property "Visible" is not writable`）。

## 2. 实验序列与原始读数

| 步 | 动作 | `Visible` |
|---|---|---|
| 0 | 基线（foot 聚焦、键盘可见） | `b true`（`grim` 截图为证：foot + OSK 同屏） |
| 1 | `call … SetVisible b false`（= 用户下滑手势最终走的同一条 `set_visible(FALSE)` 路径） | `b false` |
| 2 | `device-ctl tap 950 900`（foot 的终端输入区，真实 touch 注入）→ 等 2 s | **`b false`（不回）** |
| 3 | `device-ctl tap 952 2985`（home bar）→ 等 2 s | `b false`（未产生焦点变化，窗口列表仍只有 `foot: foot`） |
| 4 | `device-ctl key 125`（KEY_LEFTMETA）→ phosh overview 打开（截图：foot 缩略图 + 应用网格，OSK 不在） | `b false` |
| 5 | 在 overview 里点 foot 缩略图（`tap 950 400`）= **真实焦点变化** | **`b true`（回来了）** |

## 3. 结论（机制定论，不再是候选）

1. **现象可机判复现**：隐藏后点击输入区，`Visible` 保持 `false` ⇒ 用户报的「点输入框不回」= 事实，不是手感/时序问题。
2. **T98.md 的机制候选 ①/② 成立、③ 不成立**：foot 的焦点没有变化 ⇒ 不再发 `text_input_v3.enable`；未发生焦点变化时 phoc 没有可中继的 activate 请求；一旦真发生焦点变化（overview → 点窗口），键盘立刻回来 ⇒ **phoc 只是中继**这条判据成立。
3. 因此修法方向确定 = **让「隐藏」这件事本身产生一次可中继的 `deactivate`**（T98.md 修法候选 ①，stevia 侧），使客户端状态机回到未激活、下次点击输入区必然重发 `enable`。修法 ②（foot 侧 pointer press 重发 enable）作为上游候选并存，修法 ③（菜单呼出键）只作兜底。

## 4. 边界（诚实缺口）

- 本轮「隐藏」是用 DBus `SetVisible false` 触发的，**没有**复现真手指下滑的 stevia GTK 手势本体（`PITFALLS #753` 同源：layer-shell 上的手势注入复现不了）。但 T87 已用用户真手指验收过「下滑 ⇒ `Visible=false`」，两条路径终点同为 `pos_input_surface_set_visible(FALSE)`，对客户端可见的差异不在这条链上。
- 步 3 的 home bar 点击没有换来焦点变化（属注入落点问题，不影响结论，步 5 已用 overview 拿到干净的焦点变化）。

## 5. 复跑命令（父代理已跑）

```
GET='busctl --machine=xuqianhui1001@.host --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible'
scripts/device-ctl ssh "busctl --machine=xuqianhui1001@.host --user call sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 SetVisible b false; sleep 1; $GET"   # ⇒ b false
scripts/device-ctl tap 950 900 ; scripts/device-ctl ssh "$GET"                                                                                                  # ⇒ b false（缺陷）
scripts/device-ctl key 125 ; scripts/device-ctl tap 950 400 ; scripts/device-ctl ssh "$GET"                                                                     # ⇒ b true（焦点变化后回）
```
