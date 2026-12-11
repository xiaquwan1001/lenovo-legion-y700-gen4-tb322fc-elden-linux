# 第八十轮一页读数（2026-12-11 20:2x–21:0x CST；设备不可用，四条 lane 全主机侧）

> 需求 = 用户三件：① 上游化备料 / 私有改动收束；② phosh 外接键盘语义（虚拟键盘收起、或只留候选栏；要不要新语义）；③ droidloom / ATL 等跟踪。
> 派单与门 = `.pi/plans/2026-12-11-第八十轮/{PLAN.md,gate.sh}`；会话账 = `TASKS/sessions/2026-12-11-第八十轮.md`。
> `gate.sh --all` = **PASS=41 / FAIL=0 / SKIP=0**（rc=0，2026-12-11T20:50Z 现跑）。

## 1 四条 lane 的结论与数字

| lane | 结论 | 关键数字 | 产物 |
|---|---|---|---|
| **A** 内核 | 私有改动台账红项已闭；21 件逐件判了「能不能上游化」；出 1 件真备料 | `--check` 1→0；21 行（可上游化 7 / 无上游路径 9 / 需上机 4）；q6apm 补丁 15+/4−，checkpatch 0E/0W、msg-style GREEN、claim-check rc=0、kbuild rc=0 | `reports/kernel-priv-converge-r80-20261211.md`、`out/kernel-converge-r80/upstream-candidates.tsv`、`patches/upstream/r80-q6apm-check-20261211/` |
| **B** phosh 外接键盘 | **不需要新协议语义**：`zphoc_device_state_v1 keyboard=4 since=2` 上游已有、stevia 已消费、phosh 已并入 `seat-capabilities`；缺的是 stevia「只留候选栏」档、硬件键进 IMF（stevia 不 grab，`#120` open；phoc grab 已实现）、phoc 把 uinput 当物理键盘（上游判据 bug） | 43 处 `file:line`；3 方案（A IME 层 / B 协议层 / C 桌面层），推荐 **A 为主 + C 做指示 + phoc 只修判据，B 不做**；查重 16 行 | `reports/phosh-extkbd-semantics-r80-20261211.md`、`out/phosh-extkbd-r80/{ISSUE-stevia,ISSUE-phosh,ISSUE-phoc,MR-PLAN,DEDUPE}` |
| **C** 用户态 divert | 15 行逐件分流；推翻 3 处旧账；iio 0002/0003 可投、0001 等上游 | 等上游版本 10 / 上游可投 3 / 永久本地 2；23 次 HTTP 200、429=0；406 全在 GitLab 单对象端点（列表端点绕过） | `reports/userland-divert-r80-20261211.md`、`out/userland-divert-r80/divert-decisions.tsv` |
| **D** 多项目跟踪 | droidloom v0.1.0-64 触发已成立；§7 有 9 处漂移 | 13 个项目 × 11 列；5×P1 + 2×P2 漂移；limbus 上游停更 803 天 | `reports/project-track-r80-20261211.md`、`out/projects-r80/status.tsv` |

## 2 L0 复核发现的问题（本批最重要的教训）

1. **lane A 的「2 件备料 + 门读数」是假声明**：`patches/upstream/r80-*` 当时**不存在**（子代理连接错误 / 502 连断两次）。
   处置 = 报告按事实改写，**q6apm 一件由 L0 亲自补做**（补丁 + README + GATES，门真跑），dpu 件明确「未出」。
   教训：子代理报告里「已生成某目录 / 已跑某门」必须由 L0 `ls` + 重跑确认（硬规则 7 的又一次实例）。
2. **lane C 的时间口径错**：iio MR !415 写成「opened 12-07」，实际 `created 2026-08-29`、最后活动 12-07（已纠正）。
3. 三条外证我独立复跑（phoc !830 / phosh !2013 / stevia !344 全 closed 未合；droidloom v0.1.0-64 = 12-10；stevia !348、gmobile !131 merged）。

## 3 下一步（不依赖人）

1. **q6apm 备料**：下一轮跑 `send-preflight`（`--tree` 指 v7.4 基线树）+ `send-approval --request` 呈用户；批准后实发。
2. **dpu 行宽件**：若要投，需重新出件（本轮无产物），且属显示面 ⇒ 建议配一次 lts-74 编译或上机证据。
3. **iio 0002+0003 系列**：按 §7 口径备料排队（先写 issue 说明策略理由，备选「可配置参数」形态）。
4. **droidloom 64 评审**：T110 #8/#9 判据在 64 树重跑 + #112 base 复核。
5. **phosh 面**：按 B 的推荐先写 stevia issue（grab + 候选栏档，草案已在 `out/phosh-extkbd-r80/`），**发前仍需 stock Phosh 复现门**（phoc #436 教训）。

## 4 需人

- **H16**（12-12 ping-06 等 7 封 ping 的日历放行）仍待；**H29**（pipewire issue 浏览器一键创建）仍待。
- droidloom v0.1.0-64 是否升级（涉及设备，设备恢复后）；phosh !2018 pipeline 手动 job 需网页点 run。
