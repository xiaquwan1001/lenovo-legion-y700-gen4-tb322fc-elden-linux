# 00 — 只读分析：ath12k 关联/authorized 后驱动内「短离频→返回」最小可行实现（r126 lane A）

输入读数：`reports/ath12k-vht-p40-20261216.md` §6–§10、`patches/local/ath12k-vht-only-20261208/README.md`、
`~/elden-cache/trees/active/ath12k-vht-p40-r118`（HEAD `0c176e8fd5eb` = 在机 vk212 树；工作区仅带 0003）。

## 1. 已证事实（不改写，只引用）

| 事实 | 出处 |
|---|---|
| 关联后 `authorized: yes` 但 `beacon rx` 恒 1、~6.4 s 固件报 `reason 2` 拆链 | 报告 §0 A 轮 |
| 修正 phymode 降级（0003）后仍恒 1 ⇒ phymode 不是根因 | 报告 §0 B 轮 |
| 失败轮 assoc→reason2 之间只有 1 条 mgmt rx beacon（len 289）⇒ 固件没上送，非 host 丢帧 | 报告 §10 B |
| 任一「异信道」扫描（含 2.4 GHz 单信道）救活；同信道 scan（1 s / 6 s）无效 | 报告 §6 |
| 纯 `iw offchannel 5180 {100,1000}`（不扫描）即救活，100 ms 够 | 报告 §10 A |
| 同信道 vdev stop→start 无效；未授权前触发会撞 4-way | 报告 §6（`s2412 delay=3` 仍 PASS，rescue 等 authorized） |

## 2. 驱动侧可选实现面（ath12k 里逐点核过）

| 面 | 代码位置 | 结论 |
|---|---|---|
| `ath12k_mac_op_remain_on_channel` | `mac.c:14066`（在机树） | **正是用户态 `iw offchannel` 走的那条路**：`ath12k_mac_select_scan_device()` → 复用已有 arvif（`create=false`）→ `ar->scan.is_roc=true` + `roc_freq=freq` → `ath12k_start_scan()` 发 WMI scan（`chan_list[0]=freq`、`scan_f_passive=1`、`burst_duration=duration`）→ `ar->scan.timeout`（duration ms）到期 → `ath12k_scan_abort()` → `ath12k_scan_stop()` → 固件回工作信道 |
| 完成/结束回调 | `__ath12k_mac_scan_finish()` `mac.c:5279` | `is_roc=true` 时不调 `ieee80211_scan_completed()`；`vdev_clean_wk` 对 `is_started` 的 STA arvif 只清 `scan.arvif`（`mac.c:5430`） |
| 对 mac80211 的副作用 | `net/mac80211/offchannel.c:194-290` | `ieee80211_ready_on_channel()` / `ieee80211_remain_on_channel_expired()` 在 `roc_list` 为空时都是空操作（列表空循环 / `run_deferred_scan` 无 deferred scan 即返回）⇒ 不改 mac80211 语义 |
| 触发点 | `ath12k_mac_handle_link_sta_state()` 的 `ASSOC→AUTHORIZED` 分支（`mac.c:7439`） | 与用户态 rescue「等 authorized」同相位；此时 `ath12k_mac_station_authorize()` 已发 `WMI_PEER_AUTHORIZE`；`arvif->is_up` 在 `BSS_CHANGED_ASSOC`（`ath12k_bss_assoc`）已置 true |
| 工作队列上下文 | 既有 `bcn_tx_work` 模式（`core.h:348` / `mac.c:4207,4245,4285`） | `wiphy_work`  handler 持 wiphy 锁，与 mac80211 `ieee80211_hw_roc_start` 调 `drv_remain_on_channel` 的上下文一致；`ath12k_start_scan()` 等 `scan.started` 与 `on_channel` 的完成量由 WMI 事件线程投递（不取 wiphy 锁）⇒ 无死锁 |
| 冲突面 | `ar->scan.state != IDLE` | op 返 `-EBUSY`（`mac.c:14144`）→ 我们只打一条 debug 并放弃，不动扫描状态机 |

## 3. 选定最小实现（= 0001 补丁）

1. `core.h`：`struct ath12k_link_vif` 加 `struct wiphy_work assoc_retune_wk;`（+1 行）。
2. `mac.c`：
   - `ath12k_mac_init_arvif()` / `ath12k_mac_remove_link_interface()` 各加一行 init/cancel（与 `bcn_tx_work` 同址）；
   - `AUTHORIZED` 分支尾部：`if (vif->type == NL80211_IFTYPE_STATION && !ieee80211_vif_is_mld(vif)) wiphy_work_queue(hw->wiphy, &arvif->assoc_retune_wk);`
   - `ath12k_mac_assoc_retune_work()`：取 `link_conf->chanctx_conf->def.chan` 作工作信道 → 在同 band
     `wiphy->bands[band]->channels` 里选第一个**异频、非 DISABLED、非 RADAR** 信道 → 调
     `ath12k_mac_op_remain_on_channel(hw, vif, retune_chan, 200 ms, IEEE80211_ROC_TYPE_NORMAL)`；
     前置 guard：`ar` 非空、`vdev_type == STA`、`is_up`、非 MLD。
3. 不硬编码：频点从 wiphy 信道表按当前 band + 当前信道动态选（5745 → 5180；2.4 GHz → 其相邻信道）；SSID 完全不看。
4. 不改固件 / 不改 mac80211 / 不动 AP·MESH·MLD 路径；每次关联只排一次（状态迁移只来一次）。

## 4. 风险与边界

- 200 ms 离频窗口与 DHCP 首包/数据可能重叠（与用户态 rescue 的 `RESCUE_DELAY=0` 同相位）⇒ 依赖 DHCP 重传；
  上机 A/B 直接验证（`nmcli_rc=0` + IPv4 + `beacon rx` 增长）。
- 若 assoc 后紧邻一次用户态/NM 扫描且正与我们的 200 ms 重叠：一方 `-EBUSY`，不破坏状态机。
- UTS 保持 vk212 逐字相同（`LOCALVERSION` 固定 + 关闭 `LOCALVERSION_AUTO`）⇒ 零模块部署，ath12k 为
  `CONFIG_ATH12K=y` built-in；候选核用 `fastboot boot` 零写盘投放，boot_b 不动。
