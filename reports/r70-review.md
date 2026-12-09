# r70 复核账（reviewer 独立复核 + L0 处置）— 2026-12-09

- 复核员 = `reviewer`（独立会话，只读；设备命令走 `device-lock`）
- 复核对象 = T113 lane a：`reports/t113-egress-r70-20261209.md` + `out/t113-r70/**` + `scripts/cell-egress-proxy.sh`
- 复核全文 = `out/t113-r70/review-report.204f9713.md`（原始 verdict `REJECT`，两条 P1）
- 本文件 = **处置后**的最终判读

## 0. 最终判读

**ACCEPT（带更正）**。四条判据的**事实不变**：cell→droidguard 443 通（TLS 1.3）、SPIC 回 `deviceRecognitionVerdict: []`、
环境读数（2026-12-09 / release 61 / sdk 37 / GMS 26.15.32）、回滚核实（net-selfheal rc=0 / 139 包 / gms 0 / nft 6 原表）。
原始 REJECT 的两条 P1：**一条被证据推翻**（版本源取错 + ssh 双层引号折叠导致的假「找不到」），**一条已补齐造件**（阴性对照）。

## 1. 逐条

| # | 复核意见 | 复核证据 | 处置 | 结论 |
|---|---|---|---|---|
| P1-a | `release 61` 不可复现（复核读 `/etc/droidloom/package-state.json` = 54，判「全盘无 61」） | 版本源实为 `/usr/share/droidloom/package.json`（70 B，mtime 12-04 20:08），现查 `{"architecture":"aarch64","release":61,"version":"0.1.0"}`；`package-state.json` 是 12-02 的陈旧状态件。复核 grep 失败成因 = ssh 双层引号里 `\"release\"` 被折叠 | 判据 3 证据列写明版本源；**不改设备** | **推翻**（读数口径问题，不是设备问题） |
| P1-b | 阴性对照不可回查（`logs/10` 无目标 IP / 无字节数 / rc 被管道吞 / 无 driver） | 复核成立 | 新增 `out/t113-r70/neg-chello-driver.sh` → `logs/40-negative-chello-rerun.txt`：2026-12-09T10:27:32Z，cell 内 `nc` 到域名与字面 IP `172.217.112.4` **均 `rc=1 / bytes=0 / nc: Timeout`**；同刻 `7893/7874` 监听 0、`28.0.0.0/8` 路由 0 | **已补**，旧件标注「不可回查」 |
| P2-a | ui8/ui10 指针错位 | 复核成立（`spic-ui8.xml` 无 raw JSON；`spic-ui10.xml` 才是） | 报告引用全改 `spic-ui10.xml`（raw JSON 全文），ui8 仅作 nonce 文本旁证 | 已改 |
| P2-b | `logs/35` 在 adb 掉线期打出假 `gms=0` | 复核成立（`grep -c` 空输入 = 假 0） | 报告判据 4 证据列注明「首个 gms=0 作废；有效读数 = 掉线后重连段 + L0 现查」 | 已改 |
| P2-c | `logs/31` 是一次失败记录，措辞易误读为两次成功 | 复核成立 | 报告改为「31 = 首次失败（无文件/DNS 拒连），32 = 重跑成功」 | 已改 |
| P2-d | 脚本 `do_revert` 成功分支日志说反话 | 复核成立 | 改为：`check` 仍绿 ⇒ `return 1` + 残留提示；`check` 红 ⇒ 「已拆干净（预期）」；`--selftest` 复跑全绿 | 已改 |
| 旁证 | `modprobe nft_redir` → `FATAL: Module nft_redir not found`；`inet droidloom_u1001` 有 `iifname "dlh1001" drop`；cell netns 表为空 | 复核独立实测 | 采纳（两条硬约束被独立证实） | — |

## 2. 本轮 L0 自己重跑过的（不依赖子代理自报）

1. `gate.sh --lane a` = 11 PASS / 0 FAIL；`--lane e` = 6 PASS / 0 FAIL。
2. 设备锁内只读：`release 61`（`package.json`）、包数 139、gms 0、`Android is ready`、`net-selfheal --check` rc=0、nft 6 原表、无 28/8 路由、`/data/local/tmp/mihomo-t113` 不存在、`/etc/mihomo/config.yaml` sha `d13be0a5…96403`。
3. 亲眼看屏证 `out/t113-r70/spic-json.png`：`deviceIntegrity.deviceRecognitionVerdict: []`、`timestamp 9:53:16 AM GMT`、nonce 与 `spic-ui10.xml` 一致。
4. 新造阴性对照（见 P1-b）与 `cell-egress-proxy.sh --selftest`。

## 3. 教训（可入 PITFALLS 的候选）

1. **ssh / docker 双层引号里的 `\"key\"` 会被折叠** ⇒ `grep '"key": <n>'` 假「找不到」；跨层 grep 用 `grep -F` 或把模式落文件再传。
2. **`release` 有两个文件**：`/usr/share/droidloom/package.json`（版本源）vs `/etc/droidloom/package-state.json`（陈旧状态件）——判版本只认前者。
3. **阴性对照必须自带三件**：目标（IP 或域名）、字节数、rc（且 rc 不能被管道吞）；否则「有据」也回查不了。
4. `grep -c` 在空输入上恒 0 ⇒ 拿它当「计数=0」的判据前要先确认输入非空（`logs/35` 的假 gms=0）。
