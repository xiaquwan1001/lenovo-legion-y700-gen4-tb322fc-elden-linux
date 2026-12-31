# ZUXOS 启动验收范围与误派追溯（2026-12-31）

**项目主线是 Linux。Android 开机向导没有独立立项。** 用户撤销人工批次 5 及其机检替代项；两单均为 `cancelled`，不是测试通过，也不再等待授权、设备窗口或人工操作。不得为了补测向导而重置系统、改 provision 状态、写 BCB 或切槽。保留双系统切换与必要的 Android 启动诊断。

## 区分两个阶段

- **卡 ZUXOS 动画**：查系统初始化是否失败或反复重启，看 `init.svc.zygote`、`system_server`、`sys.boot_completed`、崩溃日志和槽位。[12-25 复现 §3.1](../android-aslot-redeploy-20261225.md) 中 adb 已通，但 zygote 反复重启、没有 `system_server`。只看到 adb 不足以判定启动成功。
- **开机向导**：系统起来之后的 UI。向导或桌面可用来区分启动阶段；必要时通过向导打开调试通道，不等于要测试向导本身。[12-25 §3.5](../android-aslot-redeploy-20261225.md) 与 [12-31 复核](android-zuxos-firstboot-fixture-device-20261231-a2-blocked.md) 已记录 `_a`、`sys.boot_completed=1` 和桌面。没有欢迎页不是初始化故障。

## 任务从何而来（北京时间）

| 时间 | 来源 | 范围变化 |
|---|---|---|
| 12-20 | `9e6560be4c`，[路线 6 §3.6、§3.10](route-plan-20261220-zuxos.md) | 目视区分卡动画、向导、桌面等现象；在撤掉 debug 补丁的条件下，必要时过向导以打开 adb。没有逐屏验收要求。 |
| 12-26 15:39–15:52 | 父会话 `18349603-8ca9-4051-a904-128f32354009`；子代理 `01a2b150-a6d9-7552-9133-de86a4f26b96` | 用户要求梳理各路线待办、拆上机批次。父会话读取上述路线后，15:46 在派给子代理的范围中明确列入“Android ZUXOS 首启界面/开机向导操作”。子代理创建 `t-20261226-1fedf7`（事件 2675）。`9ec0be0735` 的人工批次 §5 把“无逐项留档”当成缺项，但仍写了“若已过向导则改为验证桌面”。 |
| 12-26 17:54–19:52 | `71b07c62…`、`d19e6884-8032-4a9c-ade2-80ee4ac0137a`；`52cdaf2ee0`、`5420a9b987` | 用户沿用上一轮列出的批次询问 Linux 侧通用夹具方案，后要求按方案搭建工具。方案把批次 5 列作逐屏测试；机检脚本的 `run_scene` 依次跑欢迎、网络、协议、登录、完成，再到桌面，丢失“已过则改验桌面”的分支。`d19e6884…` 创建 `t-20261226-81570a`（事件 2768）。这不能推出需要把正常系统恢复成未初始化状态。 |
| 12-27、12-31 | `2bda796a…` / `388c9d7734`；`eca97156…` / `df39d646e3` | 12-27 人工单取消，机检单接替。12-31 后者被派发两轮，因桌面上没有向导而提出恢复首启态。`eca97156…` 是派发方，不是最初提出者。另见[首轮记录](android-zuxos-firstboot-fixture-device-20261231-blocked.md)及[回 Linux 的独立读回误报](../../device/pitfalls/sessions/956-slot-switch-readback.md)。 |

核查历史用 `git show 9ec0be0735:device/reports/human-device-batches-20261226.md` 和 `git show 5420a9b987:Android/scripts/fixture/android-firstboot-scene.tsv`；任务创建者与事件见两单的 `taskboard show`。撤下的夹具只留 Git 历史，不从旧方案或缺失的逐屏记录再生成待办。
