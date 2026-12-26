# SENT — stevia MR !350 guido 评审回帖（2026-12-15，r112）

- MR：https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350
- 当前 head：`d9e43aa63c94f8cf2a282e2030a08ea2b8d5e85c`（未推新代码）
- 本轮只回帖（3 条，HTTP 201，回读 author=xuqianhui1001）：
  | 回复 | discussion | note id | 时间（UTC） |
  |---|---|---|---|
  | 设计/目标总回复 | `85a3932e0c8fde3e1827434a52de970396bff526` | **2967009** | 2026-12-15T14:22:56Z |
  | inline「regular wide layouts with spring factor」 | `7ad7f78b87181bfc99da199510aa735918dbab12` | **2967008** | 2026-12-15T14:22:56Z |
  | inline「Where is that the case? (NULL symbol)」 | `b1f27fdebd8d4f9d39378d9cb2946e98ebd24b1e` | **2967010** | 2026-12-15T14:22:57Z |
- 回复全文：`REPLY-design.md` / `REPLY-spring-inline.md` / `REPLY-null-symbol-inline.md`
- 网络口径：gitlab.gnome.org 走 HTTP 代理 TLS 连接失败（`unexpected eof`），本轮用 `env -u https_proxy -u HTTPS_PROXY -u http_proxy -u HTTP_PROXY -u ALL_PROXY -u all_proxy glab api` 直连成功（200）。

## r112 补发：完整设计提案（2026-12-16T04:05:35Z）

- 回应 guido 15:45Z「A `PosOskSplitWidget` might still be useful … pin down the full design first」。
- 发在讨论 `85a3932e0c8fde3e1827434a52de970396bff526`（原设计总评线程），note id **2967915**，HTTP 201。
- 正文：`REPLY-design-full.md`（目标 / 普通布局+spring 表示 / 几何 / 派生类立场（先 plain+spring，必要时再加派生类，未定）/ 配置选择 / 布局集 / 提供时机 / 清理）；回读 `reply-design-full.json`。
- 当前无代码改动（head 仍 `d9e43aa`）；等 guido 对设计一句确认后再重写分支。
