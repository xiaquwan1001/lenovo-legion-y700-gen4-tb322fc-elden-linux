# stevia 正式中文输入法协议与设计草案（2026-12-21；2026-12-22 已在 #57 增量发言）

> 性质：设计草案全文与 XML 仍未外发；2026-12-22 按用户裁决 **D2=只在开放的 `#57` 增量发言**，
> 已在 `World/Phosh/stevia#57` 投递一条 12 行/737 字符短评（note **`2973691`**）；
> **未碰已关闭的 #131、未开新 issue/MR、未 push、未碰设备、未运行 stevia**。
> 归属：本目录只放「设计/规格」文档，不含 stevia 源码补丁。按本仓 `README.md` 边界，
> stevia 源码补丁与上游 MR 台账归 `armlinux-phosh`；中文输入法语义与需求规格归本仓。
> 触发：`World/Phosh/stevia` issue #131 被维护者以「pipe completer 仅供实验，真需求要更完整协议，见 #57」关闭
> （2026-12-20，`closed_by=guidog`，note `2972009`）；2026-12-20 我方已有一条接受口径并收尾的回帖
> （note `2972063`，见 `patches-userland/zh-ime-pipe-selection-20261220/SENT.md`）。
> 本目录替代此前被否定的 pipe completer 选词协议实验路线（`patches-userland/zh-ime-pipe-selection-20261220/` 留档不投）。

## 文件

| 文件 | 内容 | 状态 |
|---|---|---|
| `DESIGN.md` | 问题定义、职责边界、生命周期、与既有协议/issue 的关系、可用性/安全/隐私、分阶段落地、未证项 | 未发出 |
| `PROTOCOL.md` | 协议草案正文（接口、请求/事件、状态机、错误、最小参数面、why this shape） | 未发出 |
| `mobi.phosh.osk.Completer1.xml` | 最小 D-Bus introspection XML（**服务名/注册名均为占位，待上游定**） | 未发出 |
| `ISSUE-REPLY-DRAFT.md` | ≤12 行回帖草案（回应 #131 被关；**注意已有 note 2972063**，见 NEXT-STEPS 裁决项） | 未发出（用户裁不碰 #131） |
| `ISSUE-57-COMMENT.md` | 在 `#57` 的正式短评（含披露行、落点/形状问题、XML/DESIGN 可选提供）与发后回读记录 | **已发：note `2973691`** |
| `NEXT-STEPS.md` | 投前门禁、查重、用户裁决与 2026-12-22 执行记录 | 已更新 |

## 外发记录（2026-12-22T01:18:37Z）

- 落点：`World/Phosh/stevia#57`（open，`helpwanted`，发前 0 条人工评论、2 条系统 mention note；不要发 #131）。
- 评论：`note 2973691` <https://gitlab.gnome.org/World/Phosh/stevia/-/issues/57#note_2973691>；
  12 行 / 737 字符（含 `Assisted-by` 披露行）；POST 201；API 两次回读与草稿**逐字相等**。
- 门禁：`upstream-gate check --kind reply` ⇒ rc=0，FAIL=0 WARN=1 SKIP=1（发前 receipt
  `reports/artifacts/stevia-formal-ime-20261222/receipt-stevia-57-reply.json`；发后带 `--posted-body` 回读
  receipt `receipt-stevia-57-reply-readback.json`，U22 PASS，FAIL=0 WARN=1 SKIP=1）；`record` 已记。
- 查重最终数（2026-12-22 现查，9 组同义词、state=all、全历史、issue+MR+分支）：stevia 去重 **97** 命中
  （issue 47=20 open/27 closed；MR 50=3 open/43 merged/4 closed）；邻仓 phoc 85 / phosh 291 /
  wayland-protocols 176（命中相关 12/22/28）；目标帖 `#57` 贴入（`attach:`）。
- 源码核对：`stevia` main 仍为 `2160702a0e47d7f1a2090071061ba2475e5bc297`（与草案基线一致）；
  29 处 `file:line` 引用全部命中，无行为漂移。
- 离线自检：`scripts/stevia-formal-ime-proto-selftest.sh`（等价 mock，非真机/非 stevia C 代码）：
  `--selftest` REQ **6/6** + ROB **6/6** + IDEMPOTENT PASS（rc=0）；`--bad-injection` 6/6 判红（rc=1，如期）；
  `--idempotent` 两次结果一致 6/6；`--all` rc=0。
- 设备/真机：`device-ctl` 不在当前环境，**未上机**；真机延迟（U1）仍需设备窗。

## 依据（只读）

- 本仓：`reports/ime-pipe-selection-protocol-20261220.md`、`reports/route-plan-20261220-ime-osk.md`、
  `patches-userland/zh-ime-pipe-selection-20261220/{README.md,SENT.md,issue-draft.md}`。
- 邻仓（只读）：`armlinux-phosh/patches-userland/external-drafts-20261220/SENT-20261220.md` §8。
- 上游只读（2026-12-20/21 现查，`main` = `2160702a`）：`stevia` issue #131 / #57 / #108 / #109 / #113 / #119 / #32 / #28 / #29 / #23；
  `src/completers/pos-completer-pipe.c`、`src/pos-completer{,-base}.{c,h}`、`src/pos-completer-manager.c`、
  `src/pos-input-surface.c`、`src/pos-input-method.c`、`protocol/input-method-unstable-v2.xml`、
  `data/mobi.phosh.osk.gschema.xml`、`doc/phosh-osk-stevia.rst`、`CONTRIBUTING.md`。
- 2026-12-22 复核与发后证据：`reports/artifacts/stevia-formal-ime-20261222/`；
  报告 `reports/stevia-formal-ime-57-comment-20261222.md`。
