# y700-elden 工作区轮值：收验、派发、整合一批

这是定时协调任务，不是新的上机或对外授权。只在启动目录做一轮，不另开协调会话、不改定时器或全局配置。

1. 读仓根 AGENTS.md、.agents/skills/elden-decision-review/SKILL.md 与 device/reports/experiments-review-20261224.md。核 Git 状态、最近提交、taskboard inbox --cwd "$PWD"、本仓所有非终态卡（包括 new、blocked、在途和待测登记）及队列检查。先收上轮：逐卡核报告、产物、恢复与反例，再确认回执；不按退出码签收，不抢现有写者，不重派失败或结果不明的任务。
2. 按当前证据挑已授权、前置齐备的 Linux 待办与待测。给每单划定不重叠的路径、预算、首个检查点、验收和停止条件；最多两路，可同时派出真机任务。逐张 show、check，按需 promote，先限定本仓、数量和 headless 通道 dry-run，核对全部候选 ID 再派，回读实际 worker。不要开自动补槽。没有 ready 卡也要核草稿和可补前置，不制造空活。
3. 优先选能取得真机证据的任务，可直接派待测卡。核同包 QEMU、device:y700、预算和恢复条件。实际接触设备时由执行者取得 dev-lease 和桥锁，先 device-ctl who；无人值守边界见 device/reports/unattended-device-decision-20261231.md。首错停，不越权、不自动重试。无对应许可不做高风险操作、部署、外发或代签。
4. 整合新证据到专题正文、索引和项目进度，回填原待测卡，保护无关改动。只提交本轮核实的变更；无增量不刷时间戳。在途按卡跟踪，未收回不得记完成。汇报卡号、实测分母、缺项和下一步后结束，不循环空等。
