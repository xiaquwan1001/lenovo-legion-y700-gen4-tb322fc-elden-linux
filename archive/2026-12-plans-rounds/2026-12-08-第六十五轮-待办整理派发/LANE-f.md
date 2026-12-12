# LANE f — ath12k VHT-only BSS 降级缺失（第六十五轮）

**状态：DEADLINE HANDOFF（23:2x CST 收到 runner 截停指令，未跑 gate/未出补丁）**

## 1. 代码取证（已完成）

树：`/tmp/up-pristine-736`（pristine linux-7.3.6，`41f5cbb1b`，sha256 8183d475…d45723，USTC mirror）

| 位置 | 内容 |
|---|---|
| `drivers/net/wireless/ath/ath12k/mac.c:197` | `static const int ath12k_phymodes[NUM_NL80211_BANDS][ATH12K_CHAN_WIDTH_NUM]`（arch 里写作 `ath12k_phymodes[]`；2 GHz 全表 `MODE_11BE_EHT20_2G` 等，即默认起点恒 EHT） |
| `mac.c:11242` | `ath12k_mac_check_down_grade_phy_mode(struct ath12k *ar, enum wmi_phy_mode mode, enum nl80211_band band, enum nl80211_iftype type)` 定义 |
| `mac.c:11254` | `if (mode < MODE_11BE_EHT20) return mode;` —— **VHT/HE 模式直接原样返回，函数只处理 EHT 起点** |
| `mac.c:11256-11265` | 唯一判据：遍历 `ar->mac.iftype[band]` 的 `ieee80211_sband_iftype_data`，取 `eht_cap->has_eht`（即**本机（STA）自身是否支持 EHT**），不看对端 BSS |
| `mac.c:11269+` | `switch (mode) { case MODE_11BE_EHT20: down_mode = MODE_11AX_HE20; ...}` —— 降级目标只到 **HE**，无 `MODE_11AC_VHT*` 分支 |
| `mac.c:11400` | `arg.mode = ath12k_phymodes[chandef->chan->band][chandef->width];` —— 由 chandef 带宽决定，与 BSS 能力无关 |
| `mac.c:11401-11403` | `arg.mode = ath12k_mac_check_down_grade_phy_mode(ar, arg.mode, chandef->chan->band, ahvif->vif->type);` —— vdev_start 前唯一一次改写 |

结论：**STA 侧 `arg.mode` 起点恒 EHT（按 chandef 带宽选 EHT20/40/80），降级依据只有「本机 eht_cap->has_eht」，与关联 BSS 是否 VHT-only / 是否带 HE Operation 完全无关**。与 §15.3 固件日志 `mode 0x1a/0x19/0x18`（EHT80/40/20）对上，是 VHT-only BSS 被要求以 EHT 跑的直接机制解释。

## 2. 时序结论（vdev_start 时 he_support 是否可用）

**未定，明天查。** 需要看 `ath12k_mac_vdev_start`/`ath12k_mac_assign_vif_chanctx` 的 bss_conf 来源：`link_conf->he_support/eht_support` 在 `assign_vif_chanctx`（assoc 之后）是否已 set，或只能从 beacon 解析（`ath12k_mac_setup_bcn_tmpl` 面）。这是补丁判据选型的关键，截停前未取证。

## 3. 上游现状

**未查（截停）。** 计划命令：`git -C /tmp/up-pristine-736 log --oneline --grep='down.grade' -- drivers/net/wireless/ath/ath12k` + lore 关键词 `ath12k VHT-only`。结论句式待填：**上游已 …（待补）**。
已知事实：7.3.6 pristine 里函数仍是「只 EHT→HE」，说明**至少到 7.3.6 上游未按 BSS 能力降级到 VHT**（这是可直接引用的「上游未修」证据，基于本树 `grep -n check_down_grade_phy_mode`）。

## 4. 补丁与读数

**SKIP:** 补丁草案未产出。`patches/local/ath12k-vht-only-20261208/` 未创建，无 `git apply --stat/--check` 输出。

## 5. A/B 上机判据（需上机）

- A（现状）：P40 5 GHz(5745, VHT-only) 连接 → 预期 `vdev start mode 0x1x(EHT)` + `+6.3 s reason 2`。
- B（补丁后）：同一命令下预期 `vdev start mode 0x0b/0x0c/0x0d`（MODE_11AC_VHT20/40/80）且 `beacon rx` 持续增长、DHCP 拿到地址。
- 旁路对照：5 GHz HE AP 与 2.4 GHz HT AP 行为不得回归。

## 6. 旁路验证（需人）

另一台客户端（vivo/笔记本）连同一 P40 5 GHz 热点稳定在线 ⇒ 排除 AP 侧（§15.5 方向 3，10 秒可做）。未做。

## 7. 明天续做清单

1. 读 `ath12k_mac_vdev_start` 调用链，确定 `link_conf->he_support` 在 chanctx assign 时是否可用（§2）。
2. 查上游：`git log --grep` on ath12k + lore `ath12k VHT-only` / `MODE_11AC` down grade；给「上游已…」结论。
3. 写 `patches/local/ath12k-vht-only-20261208/0001-ath12k-mac-down-grade-phy-mode-to-vht.patch` + README（宿主树、commit、apply 判据、理由），跑 `git apply --stat`/`--check`。
4. 写 `reports/ath12k-vht-only-r65-20261208.md`（§0-§7）。
5. `bash .pi/plans/2026-12-08-第六十五轮-待办整理派发/gate.sh --lane f`。
