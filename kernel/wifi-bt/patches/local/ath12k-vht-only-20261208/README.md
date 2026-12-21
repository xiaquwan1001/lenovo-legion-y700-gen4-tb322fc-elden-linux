# ath12k：STA 按 BSS 实际能力起 vdev（VHT-only 5 GHz 降级）

第六十五轮 lane f 草案。**本地件，不投递**（投递需 §7 放行）。

## 文件

| 文件 | 内容 |
|---|---|
| `0001-ath12k-start-sta-vdev-in-the-mode-the-bss-uses.patch` | 第一枚（`drivers/net/wireless/ath/ath12k/mac.c`，+73 行） |
| `0002-ath12k-pass-the-bss-he-capability-into-the-vdev-start.patch` | r67 修正（在 0001 之上，+23/−18）：内层判据 `cfg.assoc` 换成显式入参 `bss_he_support`；recalc 调用从 `op_vif_cfg_changed` 挪到 `op_bss_info_changed` 的 `BSS_CHANGED_ASSOC` 分支（非 MLD 关联的 `BSS_CHANGED_ASSOC` 走 bss_info 通知，`op_vif_cfg_changed` 对目标场景不可达；见 `reports/ath12k-vht-ab-r67-20261209.md` §1） |

## 宿主树 / 基线

- 取证与 diff 基线：`/tmp/up-pristine-736` = pristine linux-7.3.6，
  commit `41f5cbb1b03b66a9430460e6cedb9b998a722174`（sha256 `8183d475…d45723`，USTC mirror）。
- 工作树：`git -C /tmp/up-pristine-736 worktree add --detach /tmp/r65f-ath12k 41f5cbb1b`，
  改 + 编 + `git diff` 都在 worktree 里做，基线树保持 pristine。
- 补丁文件 index 行：`56578321e..66ee1c8e0`（即上述基线 `mac.c`）。

## apply 判据（2026-12-09 实测）

```
$ git -C /tmp/up-pristine-736 apply --check patches/local/ath12k-vht-only-20261208/0001-*.patch
rc=0
$ git apply --stat patches/local/ath12k-vht-only-20261208/0001-*.patch
 drivers/net/wireless/ath/ath12k/mac.c | 73 +++++++++++++++++++++++++++++++++++
 1 file changed, 73 insertions(+)
$ scripts/checkpatch.pl --strict --no-signoff 0001-*.patch
total: 0 errors, 0 warnings, 0 checks, 103 lines checked
```

`-p1` 适用（补丁带 `diff --git a/… b/…`，从内核树根 apply）。
原始日志：`out/ath12k-vht-only-r65/{apply-check,checkpatch}.log`。

## 理由（为什么这样改，而不是只在 vdev_start 里加一句降级）

1. 现象：STA 连 5 GHz VHT-only BSS（P40 热点，5745 MHz，`HE=0 VHT=1`）时
   assoc + 4-way 都完成，~6 s 后固件报 `WMI_ROAM_REASON_BEACON_MISS`（reason 2）拆链，
   拿不到 DHCP。固件日志里 `vdev start mode 0x1a/0x19/0x18`（EHT80/40/20）。
   证据正本：`archive/topics/WIFI-BMISS-2026-10-06.md` §15.3/§15.4。
2. phymode 唯一的写入点 = `ath12k_mac_vdev_start_restart()`（`mac.c:11399` 按 chandef 带宽选表、
   `mac.c:11401` 调 `ath12k_mac_check_down_grade_phy_mode()`）。后者（`mac.c:11242`）
   只做 EHT→HE，判据是**本机** `eht_cap->has_eht`，从不看对端 BSS。
3. **判据时序**：`link_conf->he_support` 在 vdev_start 时**不可用**——
   STA 的 vdev 在认证阶段就 start（`mac.c:12386`，`assign_vif_chanctx` 里；
   全树 `hw_params->vdev_start_delay` 都是 0，见 `mac.c:12362`），
   而 mac80211 的 `bss_conf->he_support` 只在 assoc 回来后才置位
   （`net/mac80211/mlme.c:6165`，`ieee80211_assoc_config_link()`），
   chanctx assign 发生在 `ieee80211_prep_channel()`（`mlme.c:6831`）→
   `ieee80211_prep_connection()`（`mlme.c:10062`，认证路径）。
   所以「在 vdev_start 里判 `!link_conf->he_support`」会把**所有** 5 GHz STA
   （含 HE AP）降到 VHT —— 是回归。
4. 因此改判据为「时点」：在 `BSS_CHANGED_ASSOC`（`ath12k_mac_op_vif_cfg_changed()`，
   `mac.c:4486` 起，此时 `he_support` 已有效、`arvif->is_up` 仍为 false）先把 vdev
   stop→start 一次，让 `ath12k_mac_vdev_start_restart()` 在 `cfg.assoc == true` 时
   按 BSS 能力选 VHT；判据本身仍是 `link_conf->he_support`，只是移到了它有效的时点。
5. 2.4 GHz 不动（HT-only AP 现在按 HE 跑可用，§14）；MLO 不会走到（MLO 要求 EHT）。

## 被替换的旧草案

2026-12-08 23:19 留在本目录的旧稿（判据 `!link_conf->he_support` 直接放在 vdev_start）已删除：
按上面的时序取证它会把**所有** 5 GHz STA（含 HE AP）降到 VHT，是回归实现。
正文副本留档：`out/ath12k-vht-only-r65/superseded-20261208-2319-draft.patch`；
git 历史里也在同一个 commit（`git show HEAD:patches/local/ath12k-vht-only-20261208/0001-ath12k-sta-start-vdev-in-the-mode-the-bss-uses.patch`）。

## 提交前必做

- `Signed-off-by:` 待填（本地草案刻意留空，`checkpatch --strict` 已按无 sign-off 核过）。
- 上游风格硬线：正文只写直接相关内容，不含平台/产品名（现正文已满足，BSS 侧只用「5 GHz VHT-only BSS」描述）。
- 是否要 `hw_params->vdev_start_delay` 路线（把 vdev_start 推到 peer 建好之后）作为替代实现，
  见报告 §7「待裁」。
