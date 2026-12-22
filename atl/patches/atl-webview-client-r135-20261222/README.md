# atl-webview-client-r135-20261222 — WebViewClient API 35 对齐（P2）

- 基线：r127 + 0001（不含 0002；`patch -p1 --dry-run` rc=0）。
- 内容：`WebViewClient.onPageStarted(WebView,String,Bitmap)` 3 参、`shouldOverrideUrlLoading(WebView,WebResourceRequest)`
  （`NavigationRequest` 实现）、`WebView.canGoBack()/goBack()`；`decide_policy` 跳过 back/forward 导航并传 redirect/gesture；
  `programmaticLoadUrl` 防 `loadUrl()/loadDataWithBaseURL()` 自身导航递归进 `shouldOverrideUrlLoading`。
- 状态：**未投上游**（同仓每轮 ≤1 条；`!379` 仍 Draft）。缺独立真实 APK after 判据，投前需补（`!359` 合并后可能需 rebase）。
