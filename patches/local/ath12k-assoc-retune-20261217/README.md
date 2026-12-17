# ath12k：STA authorized 后由驱动做一次短离频→返回工作信道的调谐（B20 驱动内修复候选）

第一百二十六轮 lane A。**本地件，不投递**（投递需 `TASKS/README.md` §7 逐次放行）；不改固件、不改
mac80211 公共语义、不硬编码 SSID/频段。

## 文件

| 文件 | 内容 |
|---|---|
| `0001-ath12k-retune-channel-after-station-authorization.patch` | 唯一一枚：`drivers/net/wireless/ath/ath12k/mac.c`（+73）与 `core.h`（+1），共 74 行 |

## 宿主树 / 基线

- 基线 = **vk212**（在机内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`）源码树
  `~/elden-cache/trees/active/ath12k-vht-p40-r118` @ `0c176e8fd5eb`（**不带** 0003 的 vdev phymode 降级：
  `reports/ath12k-vht-p40-20261216.md` §2 已证伪 phymode 假设，0003 不作为修复保留）。
- 构建 worktree：`out/ath12k-assoc-retune-20261217/wt`（`git worktree add --detach … 0c176e8fd5eb`）。
- 补丁 index 行：`core.h 4d859b41d..bfe37fb3e`、`mac.c 7872e7cb3..284e350af`。

## apply 判据（2026-12-17 实测）

```
$ perl out/ath12k-assoc-retune-20261217/wt/scripts/checkpatch.pl --strict --no-signoff \
      patches/local/ath12k-assoc-retune-20261217/0001-*.patch
total: 0 errors, 0 warnings, 0 checks, 110 lines checked
rc=0
```

`-p1` 适用（`diff --git a/… b/…`，从内核树根 apply）；`git apply --check -R` 在已改 worktree 上 rc=0。

## 理由（为什么这样改）

1. **现象**（`reports/ath12k-vht-p40-20261216.md` §6–§10）：STA 关联 5 GHz VHT-only BSS（P40 热点，5745 MHz，
   `HE=0`）后 4-way 完成、`authorized: yes`，但 `beacon rx` 停在 1；~6.4 s 后固件自报
   `WMI_ROAM_REASON_BEACON_MISS`（reason 2）拆链、无 DHCP。固件逐帧取证（§10 B）证明 assoc 后只有 1 条
   `len 289 ftype 00 stype 80` 上送，之后零 beacon ⇒ **固件侧**没打开已关联 vdev 的 beacon 接收/上送路径。
2. **有效自变量**（§6 触发面矩阵 + §10 A）：只有「**一次真离频→返回工作信道**的调谐」有效，且与时长
   （100 ms 够）、频段（2.4 GHz 单信道也行）、扫描/纯 ROC（`iw offchannel` 纯离频即够）、触发时点
   （assoc 后 ≤5 s）无关。同信道 scan（`f5745`/`rep5745`，6 s）与同信道 vdev stop→start（0003）都无效。
3. **改法**：在 `ath12k_mac_handle_link_sta_state()` 的 `IEEE80211_STA_ASSOC → AUTHORIZED` 分支
   （`ath12k_mac_station_authorize()` 成功之后）为**非 ML 的 STA vif** 排一个 `wiphy_work`
   （`arvif->assoc_retune_wk`，与既有 `bcn_tx_work` 同生命周期：`ath12k_mac_init_arvif()` 初始化、
   `ath12k_mac_remove_link_interface()` 取消）。work 里：
   - 取 `link_conf->chanctx_conf->def.chan` 作当前工作信道，在**同一 band** 的 `wiphy->bands[band]->channels`
     里选第一个 `center_freq` 不同、非 `DISABLED`/非 `RADAR` 的信道（不硬编码频点；5 GHz 5745 时选到 5180，
     2.4 GHz 时选到相邻非当前信道）；
   - 调本驱动的 `ath12k_mac_op_remain_on_channel(hw, vif, chan, 200 ms, NORMAL)`——**与用户态
     `iw dev wlan0 offchannel <freq> 200` 走的是同一个函数、同一份 WMI scan 参数**
     （`chan_list[0]=retune_chan`、`scan_f_passive=1`、`burst_duration=duration`），因此是已上机验证过的
     触发路径，只是发起方从用户态换成驱动自己。
4. **为什么用 ROC 而不是直接调 mac80211**：驱动不能调 `ieee80211_remain_on_channel()`（无导出）；而
   ath12k 的 ROC 实现只发 WMI 扫描请求并在 `ar->scan.timeout` 后 `ath12k_scan_abort()` → 固件自行回到工作
   信道。它不经过 mac80211 的 `roc_list`/`local->scanning`，所以**不改 mac80211 公共语义**：
   `is_roc` 为真时 `__ath12k_mac_scan_finish()` 不调 `ieee80211_scan_completed()`；即使固件在
   `WMI_SCAN_EVENT_STARTED` 里回 `ieee80211_ready_on_channel()`、`roc_notify` 回
   `ieee80211_remain_on_channel_expired()`，mac80211 的 `hw_roc_start`/`hw_roc_done` 在 `roc_list` 为空时
   是空循环（`net/mac80211/offchannel.c:261-290, 194-223`），无副作用。
5. **并发/冲突面**：若那一刻 `ar->scan.state != IDLE`（例如 NM/常驻扫描正在跑），ROC op 返回 `-EBUSY`，
   work 只打一条 debug 日志并放弃 —— 不重试、不阻塞、不改变扫描状态机；若此时有用户态 ROC，行为同上。
   该 work 在 `wiphy` 工作队列上下文执行（`wiphy` 锁已持有），与 mac80211 自己发起 ROC 的上下文
   （`ieee80211_hw_roc_start`）一致；`ath12k_start_scan()` 等待 `scan.started`、`on_channel` 完成量的
   投递方（WMI 事件路径）不取 `wiphy` 锁，无死锁面。
6. **范围**：只对 `NL80211_IFTYPE_STATION` 且非 MLD；AP/MESH/ADHOC/MLD 不变；同一关联只排一次
   （authorized 状态迁移来一次）。`arvif->is_up` 为假（已 disassoc）时直接返回。

## 判据（上机 A/B，详见 `reports/ath12k-assoc-retune-20261217.md`）

- 阴性对照 = 现役 vk212（无补丁），临时停 `wifi-scan-refresh` 与 `wifi-assoc-scan-rescue` ⇒
  `nmcli con up "HUAWEI P40 Pro"` 必须失败（无 IPv4）。
- 阳性 = 同一条件下候选核（`fastboot boot` 零写盘投放）⇒ `nmcli_rc=0` + `beacon rx` 增长 + IPv4
  `192.168.43.x` + 无 `reason 2` + 长窗口 ≥150 s 零掉线 + dmesg 见 `assoc retune: off-channel <freq> MHz for 200 ms`。

## 回退

- 设备：候选核用 `fastboot boot` 投放，**零写盘**（boot_b 未改）；`fastboot reboot`/重启即回持久 vk212。
  另已只读备份现役 boot_b 到 `out/ath12k-assoc-retune-20261217/rollback/boot_b-vk212-orig.img`
  （sha 见 `reports/artifacts/r126/ATH12K-DRV-RETUNE/pre-state.log`）。
- 树/补丁：删 worktree（`git -C ~/elden-cache/trees/active/ath12k-vht-p40-r118 worktree remove out/ath12k-assoc-retune-20261217/wt`）
  与本目录即可；未改基线树、未改 `patches/local/ath12k-vht-only-20261208/`。
- UTS 与 vk212 逐字相同（`LOCALVERSION` 固定为 `-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`、关闭
  `LOCALVERSION_AUTO`），因此**零模块部署**、无模块树污染（ath12k 为 built-in `CONFIG_ATH12K=y`）。

## 提交前必做（若将来投递）

- `Signed-off-by:` 待填（本地草案按无 sign-off 核过）。
- 上游风格硬线：正文/注释只用「associated station vdev / firmware」描述，不出现产品/平台名（现已满足）。
- 需要上游复现材料：WCN7850 stock 固件版本、VHT-only BSS 关联后 `beacon rx` 停滞 + reason 2 的固件日志
  （`reports/ath12k-vht-p40-20261216.md` §10 B）。
