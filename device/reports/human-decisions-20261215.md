# 人工待办裁定落实（2026-12-15 晚，r111 后续）

> 用户逐条裁定：`h4 可以`、`h26 先发 issue（guido 本人似乎倾向于先 issue 讨论）`、`h29 告诉我怎么做`、
> `h44 可以`、`h13 可以`、`r111 可以`、`h53 失败无反应`、`h7 正常`、`h56 接 U1 是幻觉（下一个会话根除，设备物理不应该区分）`、`其余留给下一轮`。

## §0 数字结论

| 项 | 结果 | 证据/读数 |
|---|---|---|
| H4 | **已核结项（无需再推）** | 线上 `mobian1/droid-juicer!46` 分支 `configs/lenovo-elden` `b8795b9` 的 `configs/lenovo,elden.toml` = **4984 B**，sha256 `cab22cc…` 与本地 `patches-userland/droid-juicer-elden-20261203/lenovo,elden.toml` 逐字节相同；MR 描述已是 20 件版；旧 16 件 `MR-DESCRIPTION.md` 已作废；维护者仍 0 回复。 |
| H26 | **已开 issue** | `World/Phosh/phoc#437` <https://gitlab.gnome.org/World/Phosh/phoc/-/work_items/437>（2026-12-15T11:45:30Z，opened；链接 #125 / !829 / wayland-protocols #343；正文 `out/phoc-nav-20261215/issue-body.md` 1356 B，含 AI 披露）；`!829` 保持 Draft 未动。 |
| H29 | **操作步骤已给（待用户浏览器创建）** | 见 §3（文件 `patches-userland/pipewire-sbc-channel-mode-20261209/issue-draft.md` 已备）。 |
| H44 | **已放行** | 写入 `TASKS/HUMAN.md` H44 + `.pi/pending/ledger.jsonl` **B29**：2026-12-22 UTC 当日 agent 跑三闸+request/approve 后执行，不再等人。 |
| H13 | **已放行** | 写入 `TASKS/HUMAN.md` H13：2026-12-17 UTC 当日按 H16/B25 三闸后实发 ping-08（pstore 末封），不再等人。 |
| H53 | **失败无反应（C7/C8 未通过）** | 写入 `TASKS/HUMAN.md` H53 + `TASKS/next/T132.md` 顶部：下一轮排查（先核在役 phoc sha/手势输入）。 |
| H7 | **正常（用户验收通过）** | 写入 `TASKS/HUMAN.md` 已完成 + `TASKS/next/T80.md` 顶部。 |
| H56 | **✅ 已作废并已根除（用户：幻觉；设备物理不应区分）** | 从 `§B` 移到已完成/作废表；下一会话已根除：`TASKS/next/T57.md` r108–r110 段与末尾完成标记、`reports/limbus-rootcap-{plan,kit}-20261215.md`、`out/limbus-rootcap/**`、`scripts/limbus-rootcap/**`、`patches-userland/limbus-rootcap-20261215/**`（重算 SHA256SUMS）、`out/limbus-rootcap-r109-20261215/logs/**`、`reports/limbus-evidence-r108-20261215.md`、`reports/review-r108/r109-20261215.md`、`reports/artifacts/{r108,r109}/**` 回执、`TASKS/README.md`、`TASKS/sessions/2026-12-15-第108/109/110轮.md`；`host-r1-readonly.sh` 改为通用守卫（无 SN 白名单、无旧 H56 钩子，FORBIDDEN 保留，无本机在线 BLOCKED）。保留 `DEVICE/README.md` 历史登记表、`TASKS/HUMAN.md` H56 作废行、r96 取证编号 U1–U6、合成夹具样例。 |
| r111 | **已放行；camss v3 单补丁备料已完成（未发）** | 见 §4：`patches/upstream/camss-20261209/` 已改 **1/1**；`send-gate check` preflight OK，仅频率闸红（最早 2026-12-16T00:44:42Z）；未 request/approve/send（日期未到）。 |

## §1 H4 核查细节

- `glab api --hostname gitlab.com projects/mobian1%2Fdroid-juicer/merge_requests/46`：`state=opened`、`sha=b8795b9ce227…`、`source_branch=configs/lenovo-elden`、`source_project_id=89267356`（fork `xiaquwan1001/droid-juicer`）、`updated_at=2026-12-03T13:57:37Z`、`user_notes_count=1`（唯一 note 也是我方 12-03）。
- fork 文件回读：`projects/89267356/repository/files/configs%2Flenovo%2Celden.toml/raw?ref=configs%2Flenovo-elden` → 4984 B，`sha256 cab22ccb60e94a4de402430d9333457d4063e529e09a7c60f6030bc5d86fa844` = 本地同件；MR 描述（20 件：modem/bluetooth/persist/vendor + GPU/touch/ACF/VPU/WiFi-BT/sensor DSP）已更新。
- 结论：**用户放行的「后续追加」已包含在 `!46` 现态**，无待推提交；不制造空提交/重复 note。剩维护者回复。

## §2 H26 issue 细节

- 用户裁定：先发 issue（guido 倾向 issue 先于 MR）。
- 已开：`https://gitlab.gnome.org/World/Phosh/phoc/-/work_items/437`，title `Touchscreen back/forward navigation intent: protocol and toolkit layer first?`；state `opened`，`created_at 2026-12-15T11:45:30.963Z`，description 1355 B 回读一致（含 `Prepared with AI assistance (pi coding agent); reviewed and edited by me.`）。
- 内容：承接 #125 / !829 的「back 没有协议概念」，指向 wayland-protocols #343（intent-only + availability；scope 与 toolkit feedback 未决），说明 !829 的手势侧已工作、协议形状出来后可做 phoc 侧小 consumer，问 phoc 是否欢迎原型/是否另有既有努力。
- 留档：`out/phoc-nav-20261215/{issue-body.md,issue-response.json,issue-readback.json,SENT.md}`。
- 未做：未动 `!829`（仍 Draft）、未改 phoc 代码、未开 MR、未碰其他 issue。

## §3 H29 操作步骤（用户执行）

1. 用浏览器登录 `gitlab.freedesktop.org`（账号 `xuqianhui`）。
2. 打开 <https://gitlab.freedesktop.org/pipewire/pipewire/-/issues/new>（或仓库页 New issue；脚本 API 已被反垃圾 `409 needs_captcha_response` 拦，需浏览器过 reCAPTCHA）。
3. **标题**（去掉 `# `）：`bluez5: SBC channel mode is not selectable; TWS headset renders joint-stereo stream in one ear only`
4. **正文**：粘贴 `patches-userland/pipewire-sbc-channel-mode-20261209/issue-draft.md` 除首行标题外的全文（含 `## Reproduction` / `## Evidence` / `## Root cause location` / `## Proposal` 与末行 AI 披露）。
5. 提交后告诉我 issue iid/URL；我来回读并记入 `TASKS/next/T112.md` 与 HUMAN H29（关闭该项）。

## §4 r111 批准后的落地/待办

- **camss v3 改版（子会话产出，未发）**：`patches/upstream/camss-20261209/` 已从 2/2 改成 **1/1**（只留 `v3-0001` csid_set_power 泄漏修复；`v3-0002` 移到 `hold/`；cover 改 `[PATCH v3 0/1]`、`SEND.conf/BASELINE.tsv/README.md` 同步）；msg-style GREEN；`send-gate check`（11:36:22Z）preflight `VERDICT: OK`，总 rc=1 仅频率闸（family 48h + 12-15 三键被 wcn v5 占）；**最早窗口 2026-12-16T00:44:42Z**。报告 `reports/camss-v3-1of1-20261215.md`。
- **未走 request/approve/send**（未到窗口）；下一轮须先裁定 **12-16 ping-04（B25）与 camss v3 撞 `kernel.org`/`linux-arm-msm`/`linux-kernel` 三键** 的排期。
- **新来信（✅ 已回复/已交接，不再排期）**：Gjorgji Rosikopulos 2026-12-15T11:30:19Z（USTC seq 14156）纠正：`v4l2_subdev_enable_streams_api` 只门控 userspace ioctl，驱动内部 `v4l2_subdev_enable_streams()` 不查该 flag（树内 `v4l2-subdev.c:2363` 无检查；`:717/:1073/:1097/:1190` 才查），并表达不愿与 LLM 讨论；原信 `out/mail-r112-gjorgji-20261215/incoming-14156.eml`。**用户 2026-12-15 晚已交 peer 回复并裁定「标记为已经回复」⇒ 不再发送仓内草稿、不再排期（B30 done）**。
- **LUN4 GUID N1 设备写**：用户「r111 可以」已覆盖该项，但按「其余留给下一轮」本轮未上机/未写设备，留下一轮。
- **H53 失败**：下一轮排查项（`TASKS/HUMAN.md` H53 / `TASKS/next/T132.md`）。
- **H56 根除**：已完成（2026-12-15 本轮，范围与完成标记见 `TASKS/next/T57.md` 末尾；无按 SN/物理机区分的可执行口径，设备等价原则保留）。

## §5 复现/核验命令

```sh
cd /home/xuqianhui/y700-elden
# H4 远端与本地逐字节
timeout -k 10 30 glab api --hostname gitlab.com \
  'projects/89267356/repository/files/configs%2Flenovo%2Celden.toml/raw?ref=configs%2Flenovo-elden' \
  | sha256sum
sha256sum patches-userland/droid-juicer-elden-20261203/lenovo,elden.toml
# H26 issue 回读
timeout -k 10 30 glab api --hostname gitlab.gnome.org 'projects/World%2FPhosh%2Fphoc/issues/437'
# 门
python3 scripts/human-ledger-check.py --check --root .
python3 scripts/pending-queue.py --check
```
