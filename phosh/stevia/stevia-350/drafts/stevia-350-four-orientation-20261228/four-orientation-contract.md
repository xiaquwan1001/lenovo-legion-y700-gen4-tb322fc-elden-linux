# Stevia !350：四朝向测试更新草案

**T1 17/17，T2 58/58，T3 93 通过、2 跳过，T4 79/79。** 未外发。替代[原描述](../stevia-350-rework-20261226/MR-DESCRIPTION.md)中过时的测试范围，尤其是 “cross-key/spacer drags cancel” 和 “Untested: portrait, … long-press, key-drag”。推荐单条评论；若替换描述则对完整描述重新计字，不重复评论。

```text
Tested the opt-in English (US) (Split) layout in all four orientations on a Y700 using injected touch input, not physical thumbs. Geometry passed 17/17 and key hit tests 58/58. Long-press popups had 93 passes and two skipped observations: holding the central spacer logged 20 POS_IS_OSK_KEY assertions across the four orientations, and the AT-SPI probe triggered separate assertions. The spacer problem remains on the tested build.

With key drag enabled, crossing onto another key commits the one just left: q to w produces qw, not w. Entering a spacer cancels only the current key. With key drag disabled, crossing keys cancels. The original expectation was wrong; the same keyboard build passed 79/79 checks when the drag test was rerun against this contract.

Assisted-by: pi coding agent (LLM)
```

## 内部核对

- [12-27 四朝向报告](../../../reports/stevia-350-fixture-device-20261227.md)：被测件 `42acc13b`，注入件 `57f30078`，T0 标定 18/18；每朝向 35 键、4 行、双 2u 空格。T3 两项观察不等于零断言：中央空档每朝向 5 条，另有 AT-SPI 遍历 1228 条。主机日志级别为 CRITICAL；设备原始 PRIORITY 未证实，不能因无 critical 字样而忽略。
- [12-28 T4 重跑](../../reports/stevia-350-t4-a2-keydrag-20261228.md)：同 boot、同二进制，仅重跑 T4。旧契约 47 PASS / 12 FAIL；[A2 判据](../../../reports/stevia-350-adjudication-options-20261227.md)改的是[夹具](../fixture-draft-20261226.md)，不是 DUT。第一轮因 OSK 重启回默认布局失败，重选 split 后四朝向各 19 项 + 3 全局项通过，T4 窗口无断言。`q→spring` 得 `qwer`，`y→edge spacer` 得 `yuik`，`t→spring` 无输入。未验证多指、触摸取消、上下越界拖动和真手指手感。
- [长按空档](../../../reports/stevia-350-long-press-spacer-20261227.md)和[边界查找](../../../reports/stevia-350-locate-key-bounds-20261227.md)两项补丁仅主机验证，未上机、未部署，不算入 !350。请维护者确认逐键提交语义以及是否另拆后续；自动横屏切换不在本次验证范围。
