# `droidloom-cell-net.sh --selftest` 偶发红（P5/P6/R2/R3/R6）—— 根因、修复与复验

> 角色：父会话 + worker 子代理（只改 host 侧脚本，未碰设备/未 sudo/未 commit at time of edit）。
> 证据目录：`reports/artifacts/selftest-flake-20261219/`（`single-*.log`、`polluted-single.log`、`par-*.log`）。

## 0. 结论（数字先行）

1. **根因（已复现）**：`phosh/scripts/deploy-desktop-shell.sh` §26 调用 selftest 时传了
   `DL_WAIT_EGRESS=1 DL_EGRESS_POLL=1`，而 `selftest()` 未做环境隔离 ⇒ 未显式设预算的用例
   （P5/P6/R2/R3/R6 等）继承 **1 s** 的 EGRESS 预算。宿主高负载下，`wait_cell_egress`
   第 1 轮就把 1 s 耗尽（`call_limit` 归零 ⇒ 跳过 adb ⇒ 判定等满 1 s）⇒ 走 `skip_boot`
   ⇒ 到不了 resolver / 默认模式断言 ⇒ 同一套夹具**随机红**。
   父会话 8 并发 + `DL_WAIT_EGRESS=1` 稳定复现 R3 红（2/8 失败）；单跑（默认 300 s）5/5 全绿 ⇒ 与机器负载相关的环境泄漏。
2. **次生根因（同一次修复发现）**：R1/R1b 直接函数调用 `detect_resolver` 时用的是
   `DL_RESOLVECTL=/DL_RESOLV_CONF=` 前缀，但进程内函数读的是 shell 变量 `$RESOLVECTL/$RESOLV_CONF`
   ⇒ 被宿主机真实 `resolvectl status` 影响（本机首项 202.38.64.56），也会随机红。
3. **修复**：
   - `scripts/droidloom-cell-net.sh` 的 `selftest()` 开头做 hermetic 隔离：`unset` 调用方所有
     `DL_*` 控制变量并把进程内已派生 shell 变量复位到生产默认；夹具默认预算
     `DL_WAIT_EGRESS=30 DL_EGRESS_POLL=1`（用例内显式 `DL_*=…` 前缀仍覆盖，**不改生产默认值、不删断言**）。
   - R1/R1b 改为 `RESOLVECTL=… RESOLV_CONF=…` 前缀钉夹具；T1b（`DL_SELFTEST_FULL=1`）显式补
     `DL_WAIT_EGRESS=300` 保住「等满 300s」断言。
   - `phosh/scripts/deploy-desktop-shell.sh` §26 去掉 `DL_WAIT_EGRESS=1 DL_EGRESS_POLL=1` 前缀污染，裸调
     `timeout -k 5 240 "$CN_SRC" --selftest`（注释同步说明 hermetic）。
4. **复验（父会话独立重跑）**：
   - 单跑：3/3 PASS（106 通过 / 0 失败）。
   - 强污染环境单跑（`DL_WAIT_EGRESS=1` + 各类假 `DL_*`）：PASS（106/0）。
   - **8 并发强污染**（`DL_WAIT_EGRESS=1 DL_EGRESS_POLL=1` + 假 DL_*）：**8/8 PASS**。
   - **8 并发正常环境**：**8/8 PASS**。
   - `bash -n scripts/droidloom-cell-net.sh`、`bash -n phosh/scripts/deploy-desktop-shell.sh` → OK。
   - 上机侧：`bash phosh/scripts/deploy-desktop-shell.sh --check` 的 §26 输出
     `ok 脚本 --selftest 绿（106 通过 / 0 失败）`，整脚本 **rc=0 / MISS=0 / WARN=1**（WARN=sensorspd disabled 安全态）。
5. **对上一轮留账的回应**：上一轮记「`--selftest` 在本机 host resolver 夹具下偶发红（P5/R2/R3）导致
   `--check` 偶发 MISS=1」已关闭；设备侧判据与 WARN 归因不变。

## 1. 复现与定位证据

- 复现命令（修复前，父会话）：
  `DL_WAIT_EGRESS=1 DL_EGRESS_POLL=1` 下 8 并发 `scripts/droidloom-cell-net.sh --selftest`
  → 2/8 rc=1，失败均为 R3（`nftstate` 不存在、日志 `等出网 0s/1s：cell adb 端点未就绪`）。
- 失败形态与上一轮 4 次 MISS 记录吻合：
  - R6「变形副本没写未验证目标」/ P5「未探测到 resolver」/ P6「未命中 默认不建 DNS 重定向表」
    / R2「未命中 没有任何已验证可达的 resolver」——全是 `wait_cell_egress` 提前 `skip_boot`
    后，用例期待的后续输出没出现。
- 修复前单跑 5 次（默认预算 300 s）5/5 PASS ⇒ 只有继承 1 s 预算（deploy §26 调用）才偶发。

## 2. 改动清单

| 文件 | 改动 |
|---|---|
| `scripts/droidloom-cell-net.sh` | selftest 开头 hermetic 隔离块（unset DL_* + 复位 shell 默认 + 夹具默认预算 30s/1s）；R1/R1b 用 `RESOLVECTL/RESOLV_CONF` 前缀；T1b 显式 `DL_WAIT_EGRESS=300`；头部用法注释补一句 |
| `phosh/scripts/deploy-desktop-shell.sh` | §26 selftest 调用去掉 `DL_WAIT_EGRESS=1 DL_EGRESS_POLL=1`；注释改为 hermetic 说明 |
| `reports/artifacts/selftest-flake-20261219/*.log` | 单跑 ×3、强污染单跑、8 并发强污染 ×8、8 并发正常 ×8 的原始输出 |

未改：任何生产默认值（`EGRESS_WAIT=300` 等）、任何断言语义、设备侧文件。

## 3. 边界

- 本轮只在宿主侧验证；未改设备上的 `/usr/local/sbin/droidloom-cell-net.sh`（本次修改的是离线 selftest 与 deploy 门调用，不涉及设备侧 `apply/check` 语义；下次部署照旧 `device-ctl put` 可选）。
- 并发验证为 8 并发 ×2 组；未做长时间压力测试。
