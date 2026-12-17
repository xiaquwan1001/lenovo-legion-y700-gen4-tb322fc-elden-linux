# r122 lane F · ANIM-LATENCY-AB 回执（2026-12-17）

## 1. 结论

**PASS（A/B 各 11 次旋转有效读数、配对差值明确、设备安全收尾、零越界）**

- 全程设备访问在 `scripts/device-lock.sh -w 1800` 内（外命令 `timeout -k`）；结束时锁 `free`；不碰内核/槽位/P40/vivo/并发 peer；
  未写 `TASKS/**`、`INDEX.md`、既有 phoc 补丁目录、其他 lane 报告；未 `git commit`/push。
- **① 只读核对**：现役 `/usr/bin/phoc` = r119 `cc4052b782ef6a6e5c9ef3a62fe97bf05b30e8f1f404ea73ba7e86de2cba5117`；
  回滚件 `/root/phoc-r113-freeze` = `8e8b72197b32d3ac…`、`/root/phoc-r117-v2` = `2533c1f225b33b52…`、`/root/phoc-r119-anim` = `cc4052b7…`
  均在位且 sha 与 r119 报告一致；安装器 `/root/phoc-install-r119.sh` = `894a87a5…`；divert `elden-phoc-059-override` + `apt-mark hold phoc` 在位。
  另备份 `/root/r122-backup-phoc-r119`（`cc4052b7…`）。初始 Transform 遗留为 `90`，A 前归位 `normal`。
- **测量方法**：设备上现编 wlr-screencopy 持久探针（`wlr-cap-timeline.c`，~65 帧/s，记录每帧 CLOCK_MONOTONIC 请求/接收/呈现时间戳
  + 64×48 亮度指纹）＋ Python 驱动发同一 11 次旋转序列（`normal→90→270→normal→90→normal→180→normal→270→90→180→normal`，
  每次 `wlr-randr --output DSI-1 --transform`，间隔 3.5 s）；t_commit 取 journal `Modesetting with …` 行时间戳换算到 CLOCK_MONOTONIC。
  亮色测试壁纸（`bright-r122.png`）+ 每次切件后 greetd 重启 12 s；收尾 gsettings 还原、图片删除。
- **② A（r119 动画档，默认 350 ms）**：请求→新帧完全可见 中位 **553.3 ms**（均值 534.5，353.5–765.9）；事务/冻结段（commit→首个新帧）
  中位 193.5 ms（2.5–390.7）；**淡出段中位 333.4 ms**（313.1–343.1，每次 14–17 过渡帧）；11 次全部 `rc=0`。
- **③ B（r113 freeze-only 档）**：同口径总耗时 中位 **217.1 ms**（26.3–464.4）；冻结段中位 173.6 ms（6.1–424.2）；
  **淡出段 0.0 ms（全部 11 次）、过渡帧 0**。
- **④ 对比（配对 A−B，n=11）**：总耗时 delta 中位 **+321.4 ms**、均值 +324.9（257.9–394.9）；淡出 delta 中位 +333.4 ms；
  冻结/事务 delta 中位 **−5.0 ms**、均值 −6.2（−82.6…+75.2，事务抖动）⇒ **动画不拉长 layout transaction，但串行叠加在事务之后，
  给「请求→新帧可见」稳定加约 0.33 s**（r119 `output.c:768-778`：`modeset_freeze` 期间 animation 直接返回，事务结束才起 phase 2 淡出）。
  冻结段本身按逻辑尺寸是否变化二分：竖↔横（normal/180↔90/270、90↔180）170–424 ms；90↔270、180→normal 仅 2.5–15 ms（A/B 同型）。
- **黑屏**：22 次旋转窗口内所有已提交帧 **0 黑帧**（亮壁纸下最小 mean 208.22、黑占比 0.0000）；screencopy 在无 commit 的冻结窗口取不到帧，
  该段屏幕为冻结旧帧（代码路径 + r113/r117/r119 既有证据；§6 诚实记录）。
- **稳定性/收尾**：A 阶段 `hc=0 rec=0 gres=0 to=0 asrt=0 cores=2`、`ab` 314→314；B 阶段同、`ab` 364→364（+50 为 greetd 重启启动爆发，非旋转新增）；
  收尾已恢复 `/usr/bin/phoc` = **`cc4052b782ef6a6e5c9ef3a62fe97bf05b30e8f1f404ea73ba7e86de2cba5117`**（r119）、`greetd=active`、
  `phoc=1 phosh=1`、`systemctl --failed` 空、`dmesg recover_worker=0`、`hangcheck=0`、`Assertion=0`、`Transform: normal`、
  gsettings 三项还原 emerald、bright 图片已删、divert+hold 在位；末态 grim 为 emerald 深色锁屏（mean 1.81）。
- 回滚命令：先 `/root/phoc-install-r119.sh --install /root/phoc-r117-v2`，仍异常 `--install /root/phoc-r113-freeze`（或 `/root/phoc-current-r96`），
  各跟 `systemctl stop greetd; sleep 3; systemctl start greetd`。

## 2. 产物路径

| 类 | 路径 |
|---|---|
| 报告 | `reports/t136-latency-ab-r122-20261217.md` |
| 探针/驱动/分析源码 | `out/t136-latency-ab-r122-20261217/probe/{wlr-cap-timeline.c, wlr-screencopy-protocol.c, wlr-screencopy-client.h, wlr-screencopy-unstable-v1.xml, device_run_phase.py, analyze_ab.py}` |
| 原始数据（A/B） | `out/t136-latency-ab-r122-20261217/data/{A,B}/{driver.log, frames.log, frames.fp, journal-phoc-window.txt, dmesg-tail.txt}` |
| 汇总表 / 末态截图 / 测试图 | `out/t136-latency-ab-r122-20261217/data/{summary.csv, summary.json, final-restored.ppm}`、`backup/bright-r122.png` |
| 归档 | `reports/artifacts/t136-r122-latency-20261217/`（probe/、data/A、data/B、summary.csv/json、bright-r122.png、final-restored.ppm） |
| 设备侧留存 | `/tmp/r122-bin/`、`/tmp/r122-data/{A,B}/`、`/tmp/r122-test/`、`/root/r122-backup-phoc-r119` |
| 本回执 | `reports/artifacts/r122/ANIM-LATENCY-AB/receipt.md` |

## 3. 关键数字

- 探针：`wlr-cap-timeline.c` sha256 `5015d7ad77d74299…`；驱动 `device_run_phase.py` `531b53bdb6c2c083…`；分析 `analyze_ab.py` `fcc2310bb0dead13…`；
  帧数 A 2437 / B 2897（复核 P2 订正）；帧率 ~65 Hz；`ready_ts` 与 CLOCK_MONOTONIC 对齐（首帧 req→ready_ts 0.4 ms）。
- A 统计（n=11）：commit_ms 21.2/31.7/30.2/36.7（min/中位/均值/max）；freeze_ms 2.5/193.5/172.1/390.7；
  fade_ms 313.1/**333.4**/332.1/343.1；total_ms 353.5/**553.3**/534.5/765.9；过渡帧 14–17/次。
- B 统计（n=11）：commit_ms 19.1/34.3/31.4/43.5；freeze_ms 6.1/173.6/178.3/424.2；fade_ms 0；total_ms 26.3/**217.1**/209.6/464.4。
- 配对 A−B：Δ总 257.9/**+321.4**（中位）/+324.9（均值）/394.9；Δ冻结 −82.6/−5.0/−6.2/+75.2；Δ淡出 313.1/**+333.4**/332.1/343.1。
- 黑屏：A/B 全部窗口 `black_frames=0`，min mean 208.22（A）/224.14（B），max blackfrac 0.0000（亮壁纸）。
- 稳定性：A `hc=0 rec=0 gres=0 to=0 asrt=0 cores=2 ab=314→314`；B 同、`ab=364→364`；收尾 `sha=cc4052b7…`、`greetd=active`、
  `phoc=1 phosh=1 failed=0`、`hc=0 rec=0 gres=0 asrt=0 to=0 cores=2`、`Transform: normal`、lock `free`。
- 旋转次数：A 11 + B 11 = 22，全部 `rc=0`；设备驱动时间 13:10:25–13:11:08（A）、13:14:35–13:15:18（B）CST。

## 4. 复现命令

```bash
cd /home/xuqianhui/y700-elden
# 0) 编译探针（设备；scripts/device-lock.sh -w 1800 持锁；外命令 timeout -k）
scp out/t136-latency-ab-r122-20261217/probe/{wlr-cap-timeline.c,wlr-screencopy-client.h,wlr-screencopy-protocol.c,device_run_phase.py} \
    root@192.168.7.1:/tmp/r122-bin/
ssh root@192.168.7.1 'cd /tmp/r122-bin && gcc -O2 -Wall -o wlr-cap-timeline \
    wlr-cap-timeline.c wlr-screencopy-protocol.c -lwayland-client && chmod 755 wlr-cap-timeline'

# 1) A 阶段（r119）：亮色壁纸 + transform normal + greetd 重启，然后采集
ssh root@192.168.7.1 'python3 /tmp/r122-bin/device_run_phase.py --tag A --outdir /tmp/r122-data/A'
# 2) 切 B（freeze-only）并采集
ssh root@192.168.7.1 'sh /root/phoc-install-r119.sh --install /root/phoc-r113-freeze; \
    systemctl stop greetd; sleep 3; systemctl start greetd; sleep 12'
ssh root@192.168.7.1 'python3 /tmp/r122-bin/device_run_phase.py --tag B --outdir /tmp/r122-data/B'
# 3) 恢复 r119 + gsettings（emerald）+ 删 /home/xuqianhui1001/bright-r122.png + greetd 重启
ssh root@192.168.7.1 'sh /root/phoc-install-r119.sh --install /root/phoc-r119-anim; \
    systemctl stop greetd; sleep 3; systemctl start greetd; sleep 12'
# 4) 主机分析（配对表 + 汇总）
cd out/t136-latency-ab-r122-20261217 && python3 probe/analyze_ab.py data
```
