# SENT — droidloom issue #121（传感器通道缺 HAL / broker 端点）

| 项 | 值 |
|---|---|
| 日期（UTC） | `2026-12-12T10:40:32Z` |
| 仓库 / issue | `denialwm/droidloom` → **#121** https://github.com/denialwm/droidloom/issues/121 |
| 标题 | Sensors never reach the cell: no sensors HAL in the image, and no `sensors` endpoint in the device broker |
| 形态 | **新 issue（提问型）**：问上游是否愿意收「sensors 端点 + AIDL ISensors HAL（喂 iio-sensor-proxy）」这条线，以及想要「一个 PR 还是拆两步」 |
| 账号 | `xiaquwan1001` |
| 正文 sha256（本地原件，带尾换行） | `a29062…be4bc7`（23 行 / 2078 B） |
| 服务端回读 | `gh api …/issues/121 --jq .body` 与本地原件 **仅差一个尾部空行**（`diff` = `24d23`），无实质差异 |
| 发前查重 | `gh search issues -R denialwm/droidloom 'sensor'` = **0 结果**；`'gyroscope'` = **0 结果** |
| AI 披露 | 正文末行在位：`Note: I investigated this with AI assistance; the readings above are mine and reproducible.` |
| 硬线自查 | 正文与标题**不含**本机路径 `/home/xuqianhui`、机型串 `TB322FC`、`Lenovo`/`Legion`/`elden`（脚本断言 leaks=[]） |
| 关联 | #119（相机枚举）已在同日投评论 `7649240748`；本 issue 是同一「宿主数据面 → cell」家族的第二块，明确写了「endpoint 可独立测」以降低上游接受成本 |

## 我方立场（写在这里，避免下游把我方承诺读大）

- **愿意做**：endpoint 部分（broker 端点 + 协议 kind + socket unit + supervisor 白名单 + 契约文本），无镜像改动即可测（宿主没传感器时端点报空）。
- **镜像面（AIDL ISensors HAL 进 `vendor.raw.img`）**：目前只有「解包比对」没有「本地重打」链 ⇒ **需上游或另开镜像 fork**，不在本次承诺内。
- **诚实边界**：宿主 `iio-sensor-proxy` 只有 accel / ALS / prox；**陀螺无数据源**、compass 未验 ⇒ 镜像里那 5 条 `android.hardware.sensor.*` feature 最多兑现 3 条。

## 复跑/回读命令

```sh
timeout -k 20 120 gh issue view 121 -R denialwm/droidloom --json number,state,title,createdAt,comments
timeout -k 20 120 gh api repos/denialwm/droidloom/issues/121 --jq .body | diff - /tmp/dl-sensors-issue-body.txt
```
