# 人工待办裁定与文档漂移倒查（2026-12-20 晚，用户窗内）

> 来源：用户 2026-12-20 晚逐条指示。范围 = 记录裁定 + 倒查两处「疑似过时」的人工项为何未更新 + 落实修正。
> 未外发、未上机写、未碰 peer 未提交文件。

## §0 数字结论

| 项 | 用户裁定 / 倒查结果 | 落地 |
|---|---|---|
| **phosh #1378** | 用户**已撤回追加评论**（note `2972012`）；口径 = **走正路**（按 guidog，开 p-m-s 的 gcc-panels / 方案①），**不再回帖、不关 issue**；**重开条件 = 正路实证不通**（预计不会发生） | `reports/upstream-guidog-feedback-20261220.md` §2.3/§4.2、`TASKS/next/T138.md` |
| **wayland-protocols #343** | 用户判断**我们很可能没有 MR 权限**（fork 被 fd.o `projects_limit=0` 挡）⇒ **不开 Draft MR**，维持「issue 评论 + 最小 draft patch 附件」路线，等 agx/维护者 | `reports/upstream-guidog-feedback-20261220.md` §4.4、`TASKS/UPSTREAM.md` #343 行 |
| **stevia #131（已收口）** | 用户选 **①（回帖接受并关闭）**：issue 已由 guidog **自关**（`closed_at=11:40:02Z`）；我方回帖 **note `2972063`**（12:50:35Z，`POST` 201、回读 strip 相等）接受口径，不再投 pipe 草稿补丁 | `~/projects/armlinux-ime/patches-userland/zh-ime-pipe-selection-20261220/SENT.md`、`reports/upstream-guidog-feedback-20261220.md` §2.2 |
| **phoc #436（已办，用户 2026-12-20 令「关闭」时发现已关）** | **已于 2026-12-11 办结**：用户裁「可以关」⇒ 我方回帖 note `2963638`（11:03:47Z）+ `state=closed`（11:03:54Z，`closed_by=xuqianhui1001`）；本次未再动（不重关、不加噪）。**漂移源 = ledger B24 漏改 state**，已订正 done | `TASKS/HUMAN.md` H43、`out/gitlab-r79/SENT.md`、`reports/d10-monitor-r78-20261211.md` §4（已加漂移更正） |
| **phosh!2005（方案 B 已执行）** | 用户选 **B（不回退、回帖说明）** ⇒ 已实发回帖 **note `2972021`**（12:34:21Z，`POST` 201、回读 strip 相等）；只发这一条，未改 MR/未再 push；保持 head `80d0a9aa`，等 guidog 重评 | `patches-userland/phosh-2005-review-20261218/SENT-reply-20261220.md`、`reports/upstream-guidog-feedback-20261220.md` §2.1、`patches-userland/upstream/review-log.md` |
| **传感器取证窗（过时）** | **确认过时**：取证通道已于 **2026-12-19 建成**（串口 logger + pstore/blk + kdump；`forensic-channel.sh --check` rc=0；12-20 15:27 `--arm sensorspd-r1` token 命中）。未更新原因见 §1；现只剩人工门 = 用户裁决重开 D22 + 在场 + 清 overlay | `TASKS/dim/D22.md` 顶行、`reports/progress-consolidated-20261220.md` §4.6 |
| **主机半成品 3.0G（过时）** | **确认已不存在**：`/opt/elden/mobian-rootfs-20261219` 12-20 11:59Z `ls -ld` = No such file；`reports/mobian-phosh-rebuild-r140-20261219.md` §3 起跑前亦已确认。未更新原因见 §2 | `reports/incident-20261219-mobian-rootfs-mistake.md` §2 追记、`reports/progress-consolidated-20261220.md` §4.6、`TASKS/README.md`、幂等脚本 `scripts/clean-mobian-rootfs-20261219.sh` |

## §1 传感器取证窗为什么没更新（倒查）

- **事实链**：
  - `TASKS/dim/D22.md` 顶行写于 **2026-12-08**：「⛔ 挂起（…；前置取证通道**已关**…）」。
  - **2026-12-19** `reports/forensic-channel-serial-ramoops-20261219.md`：三条通道（串口 logger / pstore-blk / kdump）全部落地，`scripts/forensic-channel.sh --check` = PASS。**「前置取证通道已关」在此已作废**。
  - **2026-12-20** `reports/sensorspd-safety-state-recheck-20261219.md`、`reports/route-plan-20261220-hw.md`、`reports/hw-route3-exec-20261220.md` 均记「取证通道 PASS、`--arm` token 命中」，并把剩余前置改为「用户裁决 + 在场 + 清 overlay」。
- **未更新的原因**：12-19/12-20 的取证通道结论只落进 `reports/` 与 `TASKS/sessions/`，**没有任何一轮回头改 `TASKS/dim/D22.md` 的顶行状态**；`TASKS/HUMAN.md` 里也没有 D22 行（传感器项只活在 `progress-consolidated` §4.6 与路线报告里）。于是「需取证窗」这个 11-26 时代的旧前置被逐轮复制下来。
- **修正**：D22 顶行改为「取证通道已建并 PASS（12-19）；旧口径作废；现只剩人工门（重开裁决 + 在场 + 清 overlay）」。

## §2 主机半成品 3.0G 为什么没更新（倒查）

- **事实链**：
  - `reports/incident-20261219-mobian-rootfs-mistake.md`（写于 12-19 **17:53**）记「留半成品 `/opt/elden/mobian-rootfs-20261219`（root:root 3.0 G）待清」。
  - 同晚 `reports/mobian-phosh-rebuild-r140-20261219.md` §3（正确的重建路线）**起跑前已确认该目录不存在**（「现在确认不存在，旧基线在 `/opt/elden/mobian-rootfs`」）。
  - **2026-12-20 11:59Z 复核**：`ls -ld /opt/elden/mobian-rootfs-20261219` = No such file；`/opt/elden/` 现存 5 个 rootfs 目录（arm64-sid / arm64-trixie / denial-rootfs / minbase-rootfs / mobian-rootfs），无 `*-20261219`。
- **未更新的原因**：12-20 的 `progress-consolidated` 从 12-19 的 incident（17:53 版本）汇拢「待办」，**没有对该路径做一次 live 复核**；随后 `android-line-history-followup` 等报告继续照抄「待清」。
- **处置**：incident §2 加追记标作废；`progress-consolidated` §4.6 与 `TASKS/README.md` 同步；仍保留幂等脚本 `scripts/clean-mobian-rootfs-20261219.sh`（目标不存在时打印 OK 并 rc=0），供用户一条命令执行/兜底。

## §3 给用户的命令

```sh
# 半成品已不在；以下命令幂等（现在会打印 OK: ... 不存在，无需清理）
sudo bash /home/xuqianhui/y700-elden/scripts/clean-mobian-rootfs-20261219.sh
# 先看不删：加 --dry-run
sudo bash /home/xuqianhui/y700-elden/scripts/clean-mobian-rootfs-20261219.sh --dry-run
```

## §4 指针

- `TASKS/dim/D22.md`、`reports/forensic-channel-serial-ramoops-20261219.md`、`reports/sensorspd-safety-state-recheck-20261219.md`、`reports/route-plan-20261220-hw.md`、`reports/hw-route3-exec-20261220.md`
- `reports/incident-20261219-mobian-rootfs-mistake.md`、`reports/mobian-phosh-rebuild-r140-20261219.md`
- `reports/upstream-guidog-feedback-20261220.md`、`TASKS/next/T138.md`、`TASKS/UPSTREAM.md`
