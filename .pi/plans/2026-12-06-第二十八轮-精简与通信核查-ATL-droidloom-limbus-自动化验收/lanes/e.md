# lane e — limbus 反作弊单变量矩阵（2026-12-06 10:35–10:55 CST）
## 结论
1. **属性面 API 全表枚举否证**：bionic 属性面 7 入口全打上，7.79 s 窗内 `foreach`=0 / `find_nth`=0 / `read`=0（全系统与 app 家族均 0）；
   `read_callback`=118（app 17）但其 `prop_info*` 只来自 `find` ⇒ 键集不扩大。
2. **Thread-3 读取集复现（方法有牙）**：两代 `Thread-3-529527`(+0.236 s) / `Thread-3-529869`(+3.460 s，Δ3.22 s≈SIGALRM 3.13 s)
   各读 fingerprint×2 / build.product×2 / incremental×1 / **bootimage.build.fingerprint×2**。
3. **下一件单键已判决 = `ro.bootimage.build.fingerprint` 存在性**（本机空，零售机 = ro.build.fingerprint），但**本轮未执行**（见「构建」）。
## 命令（全部 `timeout -k` + `device-lock.sh -w 300`，5 笔锁窗）
```sh
scripts/device-lock.sh -w 300 bash out/limbus-r28-20261206/10-explore.sh
scripts/device-lock.sh -w 300 bash out/limbus-r28-20261206/11-symbols.sh
scripts/device-lock.sh -w 300 bash out/limbus-r28-20261206/22-trace-run2.sh   # 主取证
scripts/device-lock.sh -w 300 bash out/limbus-r28-20261206/30-cleanup-inventory.sh
scripts/device-lock.sh -w 300 bash out/limbus-r28-20261206/40-final-read.sh
python3 out/limbus-r28-20261206/analyze-r28.py        # 无设备依赖，可复跑
```
## 原始读数
- 基线（launch task=175）：`Root_Detection=1` / `ErrCode=20059` / `hackTime=82 ms` / `Kill Process` 3 条（均 [20059]）/ t+70 pidof 空；`.hkr`=`2026-12-06AM024220.hkr`。
- 入口计数（全系统/app）：find 2730/292、get 742/177、readcb 118/17、read 0/0、foreach 0/0、find_nth 0/0、serial 81238/11130。
- trace：93 279 条、`entries-in-buffer/entries-written` 93 279/93 279（无覆盖）、buffer 2 048 KB/CPU。
- 在役件改前=改后：supervisor `0f175d5c…` 3 164 608 B、droidloomd `2f44f1b0…`（逐字节未变）。
- **构建不可复现**：当前树重建 `a5eaf0ad…`（2 422 440 B）、还原残留后 `7674b461…`（2 422 600 B）；差在 symtab（10 053 vs 4 784）与 `.rodata`，`.text` 仅差 0.09%。
- **树残留（已还原）**：`app_properties.rs` 里 r22 的 `ro.build.version.incremental=2026120500` 硬编码。
## 判据
- 判据未吞：历史 23/23 同向（Root_Detection=1 / 20059 / hackTime 47–90 ms 带内，本轮 82）。
- `TRACE_CLEANED`：`tracing_on=0`、`uprobe_events` 0 B、`kprobe_events` 0 B、`r28` 残留 0（`e33-trace-cleanup-final.txt`）。
- 设备收尾：`Android is ready` + `resolve-activity` 可解析 + sha 双件不变（`e40-final-readback.txt`）。
- 矩阵：`out/limbus-r28-20261206/matrix.tsv` 16 行（≥5）。gate：`bash <本轮>/gate.sh --lane e`。
## 回滚
本轮**零 supervisor 写** ⇒ 回滚面 = tracefs（已清，顺序 `echo 0 > events/uprobes/enable` → `echo > uprobe_events` → `echo > trace`）+ `/tmp` 临时件；
源码树 `app_properties.rs` 已 `git checkout --` 回 HEAD（7 M + 2 ?? 与开工同）。若后续部署实验件：
`systemctl --user stop droidloom.service` → `install -m755 <0f175d5c 备份> /usr/bin/droidloom-supervisor` → `sha256sum` 核对 → `start` → `Android is ready` → `resolve-activity`。
## 产物
`reports/limbus-singlekey-r28-20261206.md`；`out/limbus-r28-20261206/`（30 件：matrix.tsv / e26 trace.gz / e32 分析 / e28-e29 判据 / e33-e40 收尾 / e35-e36 构建与残留）。
