# dwc3 v17 投递记录（2026-11-30T09:26 CST / 01:26Z）

- 放行依据：用户 2026-11-30「可以投递」（AGENTS.md 外发策略默认允许 + 同轮报备三前提：AI 披露 / 可复现证据 / 逐条回应）。
- 发送：`bash SEND.sh --yes`（脚本内先跑 8 步静态检查 + `git send-email --dry-run`，通过才发）。
  - dry-run 日志 = `logs/dry-run-20261130-092601.txt`；实发日志 = `logs/sent-20261130-0926xx.txt`（同目录，时间戳现查）。
  - **4 封全 `Result: 250`**。
- 收件人：`To: Thinh.Nguyen@synopsys.com`；`Cc: gregkh@linuxfoundation.org, linux-usb@vger.kernel.org, robh@kernel.org, krzk+dt@kernel.org, conor+dt@kernel.org, devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org`（沿用 v16 口径，含 Greg 2026-11-24 要求的 linux-usb）。
- **cover MID = `<20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn>`**（新线程，无 In-Reply-To/References；实际发送 serial `189458`，与 dry-run 的 `189273` 不同属正常）。
- 静态门（脚本内现场复算）：三枚 patch-id 与 v16 **完全一致**（`4aa77681f9b6` / `5688adec43ea` / `60721b9fb7fb`），1/3、2/3 的 diff 段与 v16 **逐字节相同**，只有 3/3 的 6 行元数据差异；cover 与每枚补丁的 AI 披露 / changelog 均在 tearline 之下；4/4 `git mailinfo` 解析 OK。

## lore 归档复核（按 MID 取 raw，2026-11-30T01:4xZ，PoW 由 `lore-query.py` 过）

| 列表 | -1(cover) | -2(1/3) | -3(2/3) | -4(3/3) |
|---|---|---|---|---|
| `linux-usb` | ✅ | ✅ | ✅ | ✅ |
| `linux-devicetree` | ✅ | ✅ | ✅ | ✅ |
| `linux-arm-msm` | ✅ | ✅ | ✅ | ✅ |

判据 = `https://lore.kernel.org/<list>/<MID>/raw` 返回 `From mboxrd@z` 的完整报文（12/12 命中）。patchwork 摄取滞后不作第一判据。

## 后续

- 盯 Thinh Nguyen / Greg KH / sashiko 回信（常设 D10 每轮顺带）。
- 被要求「先有板 DTS」时口径不变：elden 板 DTS v10 已投（2026-11-25T09:13Z）。
- **上机项仍未做**：rc5 基座镜像尚未上板，cover 已如实写 `planned before merge`；下一次 `fastboot boot` 窗口按 v16 探针清单复跑（role-switch ×2 / `muxchip0` / UDC 枚举 / device-link 计数 / Type-C 双口）。
