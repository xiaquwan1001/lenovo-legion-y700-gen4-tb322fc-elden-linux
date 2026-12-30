# PR #143 · close 追问（仅供本人核对、复跑和改写，未外发）

针对 [Dylan 的追问](https://codeberg.org/DylanVanAssche/libssc/pulls/143#issuecomment-30848483)，仅在原线程答一次，不自动 resolve，不同步发 #141。依据：[验证记录和复跑方法](../../reports/libssc-pr143-close-followup-20261228.md)。旧稿的 “measurements continued” 与真机日志不符，不要沿用。

> Yes, `close()` should report a failed disable. It already propagates QMI errors. On the Y700, all 21 disable requests returned success with SSC status 0, and no 130 arrived during the 1.5 s observation windows.
>
> A 130 has no request ID. In the mock it can arrive after `close()` returns. The mock also showed a separate gap: `close()` ignores a nonzero [SSC response status](https://github.com/qualcomm/sensinghub/blob/32d44975332769f62cd6ce068a4a3add66f324e3/session/1.0/inc/ISession.h#L64-L76). Would you prefer a separate patch for that?
>
> Correction: the samples were **before** the extra 514 request. In three repeats, 514 was followed by two 130s and no samples in the next 3 s, versus 75 samples each time without 514.

AI 辅助分析、mock 和设备测试；未代用户作亲测声明。按维护者要求由本人复核、亲测、措辞；若日后外发，按仓内要求如实披露并二次确认。
