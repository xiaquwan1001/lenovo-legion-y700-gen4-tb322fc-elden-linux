## #866 `gitlab.gnome.org` 经 IPv4 代理出口一律 **406**（Fastly varnish），换 CERNET **IPv6 直连** 即 200

- **何时** 2026-12-08 第五十四轮 H20 实发（phosh `#1165` 回帖）。按默认代理 env（`http(s)_proxy=http://127.0.0.1:7890`）调 API，**任何路径都 406**。
- **现象** `curl -D- .../api/v4/...` 返回 `HTTP/2 406`、`content-length: 0`、`via: 1.1 varnish`、`x-served-by: cache-qpg1256-QPG`；
  **连网页 GET**（`/-/issues/1165`）也 406；换 UA（浏览器/`glab`）、加 `Accept: application/json`、**`--noproxy '*'` 的 IPv4 直连** 全部 406
  ⇒ 不是 token/权限问题（那会是 401/403），是**出口 IP 被前置 CDN 拦**。
- **判据（三条，可复现）**
  1. `curl -sS -o /dev/null -w '%{http_code}\n' https://gitlab.gnome.org/World/Phosh/phosh/-/issues/1165` ⇒ **406**；
  2. `curl -6 -sS --noproxy '*' -o /dev/null -w '%{http_code}\n' <同一 URL>` ⇒ **200**；
  3. `curl -6 --noproxy '*' -H "PRIVATE-TOKEN: $TOK" .../api/v4/version` ⇒ **401**（无 token 时）⇒ 说明 IPv6 路径**通、且认证照常生效**。
- **处置** 只把**出口**换成 IPv6（本机 `eno1` 有 `2001:da8:d800:...` CERNET v6）：`curl -6 --noproxy '*' ...`。
  **这不是绕过认证**：token 照带、权限照判；也不能拿来「直连境外 IPv4」（那条确实是黑洞）。
- **别做** 别为此改 `/etc/hosts`、别关代理全局、别猜 token 过期（406 与 401/403 语义不同；`content-length: 0` + `via: varnish` 就是 CDN 拦）。
- **教训** 同一个域名要分「**出口面**」与「**认证面**」两件事查：`401/403` 先查 token，`406 + varnish` 先换出口（本机现成两条：代理 IPv4 / CERNET IPv6）。
