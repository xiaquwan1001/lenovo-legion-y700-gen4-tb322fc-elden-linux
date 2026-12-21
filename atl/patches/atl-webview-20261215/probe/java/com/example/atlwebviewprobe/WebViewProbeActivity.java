package com.example.atlwebviewprobe;

import android.app.Activity;
import android.os.Bundle;
import android.webkit.WebView;
import android.webkit.WebViewClient;

/**
 * WebView 双档判据探针（T105 决策⑤ 的判据载体）。
 *
 * 它只做一件事：建一个 android.webkit.WebView 当 content view，加载一段纯红底的静态 HTML，
 * 由 WebViewClient 回调打标记；「页面是否真的渲染」由外部抓窗口像素判（本类只打标记，不自己下结论）。
 *
 * 同一份源码编出两种变体，差别只有 ProbeData.LOAD_PAGE：
 *   LOAD_PAGE=true  = 真加载 HTML（page 臂）
 *   LOAD_PAGE=false = 只建 WebView、不调用 load*（blank 臂 = 阴性对照：即使 ATL_UGLY_ENABLE_WEBVIEW=1
 *                     也必须「没有 page_finished + 窗口无红像素」，否则判据没有牙）
 *
 * 双档变量由夹具给：ATL 未设 ATL_UGLY_ENABLE_WEBVIEW 时 WebView 是普通 View 桩（决策⑤「默认 stub 不算过」），
 * 设了才走 WebKitGTK 真实现（src/api-impl-jni/widgets/android_webkit_WebView.c:65/81/90）。
 *
 * 标记（外部夹具按行解析，前缀固定 "PROBE "）：
 *   PROBE onCreate load_page=...
 *   PROBE content_view_set
 *   PROBE load_called bytes=N
 *   PROBE page_started url=...
 *   PROBE page_finished url=...
 *   PROBE load_skipped (negative control)
 */
public class WebViewProbeActivity extends Activity {

	private static void p(String s) {
		System.out.println("PROBE " + s);
		System.out.flush();
	}

	@Override
	protected void onCreate(Bundle savedInstanceState) {
		super.onCreate(savedInstanceState);
		p("onCreate load_page=" + ProbeData.LOAD_PAGE);
		WebView wv = new WebView(this);
		wv.setWebViewClient(new WebViewClient() {
			// 注：API 35 的 android.jar 只有 3 参 onPageStarted(WebView,String,Bitmap)，
			// 而 ATL 的 WebViewClient 是 2 参 ⇒ 这里不写 @Override，运行时按 2 参覆盖 ATL 的虚方法。
			public void onPageStarted(WebView view, String url) {
				p("page_started url=" + url);
			}

			@Override
			public void onPageFinished(WebView view, String url) {
				p("page_finished url=" + url);
			}
		});
		setContentView(wv);
		p("content_view_set");
		if (!ProbeData.LOAD_PAGE) {
			p("load_skipped (negative control)");
			return;
		}
		String html = "<html><head><style>html,body{margin:0;padding:0;background:#ff0000;}</style></head>"
				+ "<body><h1 style=\"color:#ffffff;font-size:64px;\">ATL WEBVIEW PROBE</h1></body></html>";
		p("load_called bytes=" + html.length());
		wv.loadDataWithBaseURL("about:blank", html, "text/html", "utf-8", "about:blank");
	}
}
