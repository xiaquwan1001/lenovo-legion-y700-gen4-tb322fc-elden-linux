# atl-webview-20261215 — WebView 双档判据探针（r106 lane B）

T105 §2 决策⑤ 的兑现场：WebView「默认 stub 不算过」——关档记「WebView 不可用」归因，开档至少一个页面能渲染。

- 判据脚本：`scripts/atl-webview.sh`（`--build/--run/--all/--self-test`；本目录只是探针源码）。
- 探针源码：`probe/AndroidManifest.xml` + `probe/java/com/example/atlwebviewprobe/WebViewProbeActivity.java`
  （同一份源码按 `ProbeData.LOAD_PAGE` 编 page / blank 两枚 APK）。
- 产物落 `out/atl-webview-<date>/`（APK、三臂原始日志、像素抓取、summary.tsv）。
- **不写系统路径、不改 ATL 前缀/源码、不碰设备**；回退 = 删 `out/atl-webview-<date>/` 即可。
- 报告：`reports/atl-func-r106-20261215.md`。
