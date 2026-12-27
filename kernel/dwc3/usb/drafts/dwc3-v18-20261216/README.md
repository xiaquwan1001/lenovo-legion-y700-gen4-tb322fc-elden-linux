# dwc3 v18 正式邮件备料（2026-12-18）—— 状态：**已发送（2026-12-27T02:00:47Z，4/4 Result 250，详见 SENT.md）**

> 发送前整理：重构后 0001 dt-binding 曾被拆到 `kernel/dwc3/dts/drafts/dwc3-v18-20261216/`，已复制回本系列目录以凑齐 4 件（2026-12-27）。

- 回复对象：Thinh Nguyen 2026-12-16 后的回信（“Post v18 to the list, Cc the appropriate
  maintainers for the new driver and binding, and make sure it's tested in both host and
  device roles. … review your replies yourself.”）。
- 本目录 = 正式投递件：cover + 3 枚 patch + SEND.conf + SEND.sh shim + BASELINE.tsv。
- **上机前置缺口（发 v18 前必须补）**：host role 尚未实测（现有 run4 证据只有 device role）。
  cover 里第 3 段末尾有标记 `@@HOST_ROLE_TEST@@`，做两个连接器的 host role 实测后替换成
  实际结果，再删掉这行标记；未测试前不得发送。

## 1. 文件与内容

| 件 | 说明 |
|---|---|
| `v18-0000-cover-letter.patch` | 短 cover（14 行正文）：系列形状 + v17→v18 改动 + 测试状态；含 `base-commit: ed33571be2468`；`@@HOST_ROLE_TEST@@` 待填 |
| `v18-0001-…patch` | dt-bindings: usb: add USB HS connector mux binding（新 `usb-hs-mux.yaml`，独立 `usb-hs-mux` 节点） |
| `v18-0002-…patch` | usb: roles: look up role switches attached to a graph endpoint（`class.c` 复用 v17 2/3） |
| `v18-0003-…patch` | usb: roles: add USB High Speed connector multiplexer driver（`drivers/usb/roles/usb-hs-mux.c`） |
| `SEND.conf` | To=Thinh；Cc=Greg/各列表/DT maintainers/Felipe Balbi/Heikki Krogerus；`PATCH_VERSION=18` |
| `BASELINE.tsv` | 基线 = gregkh/usb usb-testing `ed33571be2468` |

## 2. 相对 v17 的修改（对应 Thinh 四点）

1. dwc3 不再处理 receptacle mux：新 driver `drivers/usb/roles/usb-hs-mux.c`（0003）管 mux +
   两个 connector role switch；dwc3 core/core.h/drd/debugfs 相对 usb-testing 零改动。
2. mux 独立节点：binding 新增 `usb-hs-mux.yaml`（0001），不在 `&usb` 下。
3. 同 role 换口不再 reinit controller：只切 mux；kprobe 实测：gadget/host exit/init、
   set_prtcap、core_soft_reset、event_buffers 全 0 命中（device role 场景）。
4. 两口切换已做 device role 硬件测试（run4）；**host role 待补**。
5. 基座已 rebase 到 usb-testing `ed33571be2468`。

## 3. 已修的出件问题

- 三枚 commit message 去掉逐行多空行；补 `Signed-off-by`；每枚 tearline 下补 AI 披露。
- cover 压到 14 行正文（v17 cover 23 KB 是 Thinh “LLM wall of text” 的直接触发面）。
- 文件名/Subject 版本号统一 `v18`。

## 4. 发信前检查（不发送）

```sh
# 基线干净树（临时）
git -C wt/dwc3-v18-usb-testing worktree add --detach /tmp/dwc3-v18-base ed33571be
bash scripts/send-gate.sh check --series patches/upstream/dwc3-v18-20261216 \
  --tree /tmp/dwc3-v18-base --base ed33571be
bash scripts/send-gate.sh request --series patches/upstream/dwc3-v18-20261216
```

- 发信前把 cover 中 `@@HOST_ROLE_TEST@@` 替换为实测结果并重算指纹。
- 不发送任何单独回信；v18 系列本身即回复。
