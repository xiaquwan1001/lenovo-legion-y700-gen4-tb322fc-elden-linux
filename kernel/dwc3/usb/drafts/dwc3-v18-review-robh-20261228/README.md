# dwc3 v18 1/3 · Rob Herring 评审回复备料（2026-12-28/29）

- 原信：Rob Herring `<20261228160900.GA437253-robh@kernel.org>`（2026-12-28T16:09Z，收件箱序号 17432，全文见同目录 `robh.eml`）。
- 回复草稿：`reply.txt`（已发 2026-12-29T00:14:34Z，MID `<179850327448.277783.9274545052695610851@mail.ustc.edu.cn>`，见 `SENT.md`）。
- 关联系列：`kernel/dwc3/usb/drafts/dwc3-v18-20261216/`（v18 已发；下一版 = v19 需按本评审改 binding + driver）。

## 1. Rob 的五条（原文要点）与处置

| # | Rob 原话要点 | 性质 | 处置 |
|---|---|---|---|
| 1 | "What h/w is there that's a mux and not part of some other device or doesn't have power supplies? Please point to specific h/w." | 事实反问（阻塞评审） | 回信直接答：Y700 Gen4 (SM8750) 两 Type-C 共用单 DWC3 的 HS D+/D-，TLMM GPIO 29 控 2:1 开关，无 Linux 侧供电控制；GPIO 29 随 receptacle 翻转、两口 host role 均枚举 |
| 2 | `usb-controller` "should be a port instead … you insert a mux in the middle" | binding 结构 | v19 删 `usb-controller`，改为 mux 上游 port 接控制器 HS endpoint、下游两 port 接两 connector（HC 与 connector 节点保持无 mux 时形状） |
| 3 | "Don't define a new property similar to existing one (mux-states). … not put properties in endpoint nodes (other than … link)." | binding 属性 | 删 `mux-state`，改用现成 `mux-states`（`Documentation/devicetree/bindings/mux/mux-consumer.yaml`）；endpoint 只留 `remote-endpoint` 等链路属性 |
| 4 | `usb-role-switch` "Already has a type." | binding 类型 | 删本地 `$ref: …/flag`，改用既有 `usb-role-switch` 定义（`Documentation/devicetree/bindings/usb/usb-drd.yaml`），并移出 endpoint |
| 5 | "You've duplicated everything from 'port@0'." | binding 重复 | 两个 port 共用一份 port schema（`patternProperties` 或共享 `$ref`） |

同侧旁证：sashiko 1/3（收件箱 17247）的 Medium「custom usb-controller phandle instead of OF graph port」、Low「`mux-state` → 标准 `mux-states` / port reg」、Low「端口重复」与 Rob 同向——v19 一次改齐可同时消掉。

## 2. v19 要连带改的面（回信未展开，备料备忘）

- `v18-0003` `drivers/usb/roles/usb-hs-mux.c`：probe 目前读 `usb-controller` phandle（`fwnode_find_reference`）与 endpoint 的 `mux-state`/`usb-role-switch`；binding 一变这三处都要改成按 port/endpoint 遍历，mux state 映射改为读 `mux-states` 或 port 约定。
- `v18-0002` `class.c` 的 endpoint 级 role-switch 查找：取决于新形状里 role switch 注册在哪个 fwnode（port 还是 endpoint），`usb_role_switch_at_endpoint()` 可能仍需保留或改写。
- 板 D 树（hold 中，未上游）：`usb-hs-mux` 节点 + 两个 `usb-c-connector` 的 graph 端口同步改。
- sashiko 3/3（收件箱 17249）另有 8 条（Medium 4：set_role 吞错、cleanup 不回 NONE、probe fwnode 泄漏 ×2；Low 4：`select MULTIPLEXER`、disabled controller 永久 defer、`%d` 格式、死代码）——v19 前逐条清账。
- 风险：Rob 第 1 问可能引向「这节点不该独立存在」；若他要求把 mux 并进 `gpio-mux`/connector，需回到「Thinh 要求 mux + 2 connector 独立 driver」的约束再对齐（不要拿 Thinh 当挡箭牌，先给硬件事实）。

## 3. 门禁读数（2026-12-29 草稿本目录实测）

```sh
S=kernel/upstream/scripts; D=kernel/dwc3/usb/drafts/dwc3-v18-review-robh-20261228
python3 $S/msg-style-check.py --reply $D/reply.txt        # 自有正文 12 行 / 引用 10 行 → OK, rc=0
python3 $S/mail-style-audit.py --thread $D/robh.eml $D/reply.txt
# 自有正文 12 行 / 锚点 强3 弱0 / 附和辞 0 / 感谢 0 / 过程表态 0 → OK, rc=0
```

- 发送前硬线：用户二次核对 + 逐条复核引用原文；发送用带 `To/Cc/Subject/In-Reply-To/References` 头的 `reply-*.txt`（同 aw88461 回信形态），发后记 `send-log.tsv`（source=manual）与 lore 回读。
