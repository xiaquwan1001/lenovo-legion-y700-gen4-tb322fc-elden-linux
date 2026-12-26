# m8-mdss-v6-20261202（2 枚、只改 commit message）已被 ../m8-mdss-v6-20261220/ 取代（2026-12-11）

原因：本目录是「diff 零变化、只改 message」的形态，**未投**；而 Konrad 2026-12-11 的评审指出
binding diff 里的 `MDSS core INT2 interrupt controller reset` 本身就是错的、并要求把
`devm_reset_control_array_get()` 合成一行 ⇒ 只改 message 不足以回答。

新件 = `../m8-mdss-v6-20261220/`（4 枚全集 = cover + 1/3..3/3，改 binding 描述 + 合并一行，
3/3 与 v5 逐字节同）。
