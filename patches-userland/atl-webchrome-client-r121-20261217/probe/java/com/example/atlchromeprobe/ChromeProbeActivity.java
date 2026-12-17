package com.example.atlchromeprobe;

import android.app.Activity;
import android.os.Bundle;
import android.webkit.ConsoleMessage;
import android.webkit.WebChromeClient;
import android.webkit.WebView;
import android.webkit.WebViewClient;

/**
 * WebView WebChromeClient 回调（onConsoleMessage / onProgressChanged / onReceivedTitle）判据探针
 * （第 121 轮 lane A 的判据载体）。
 *
 * 它只建一个 android.webkit.WebView、设一个 WebChromeClient、加载一段带 <title> 与 console.log/
 * console.error 的静态 HTML；三个回调把收到的值打成 "PROBE " 行。「这些回调在不在」由外部夹具按行
 * 解析（本类不自己判分）。
 *
 * 同一份源码编出两种变体，差别只有 ProbeData.DO_CHROME：
 *   DO_CHROME=true  = 设 WebChromeClient 并加载页面（probe 臂）
 *   DO_CHROME=false = 只建 WebView、不设 client 也不加载页面（blank 臂 = 阴性对照：必须没有任何
 *                     chrome 标记，否则说明判据能被非回调路径满足 ⇒ 判据没有牙）
 *
 * 标记（外部夹具按行解析，前缀固定 "PROBE "）：
 *   PROBE onCreate do_chrome=...
 *   PROBE content_view_set
 *   PROBE chrome_client_set
 *   PROBE page_finished url=...
 *   PROBE chrome_title value=ATL-R121-TITLE
 *   PROBE chrome_console msg=ATL-R121-CONSOLE level=LOG line=<n> source=<url>
 *   PROBE chrome_console msg=ATL-R121-ERROR level=ERROR line=<n> source=<url>
 *   PROBE chrome_progress value=<0..100>              （多次，最后一条必须是 100）
 *   PROBE chrome_skipped (negative control)
 */
public class ChromeProbeActivity extends Activity {

	static final String HTML = "<html><head><title>ATL-R121-TITLE</title></head>"
			+ "<body style=\"background:#ffffff;\"><h1>ATL CHROME PROBE</h1><script>\n"
			+ "console.log('ATL-R121-CONSOLE');\n"
			+ "console.error('ATL-R121-ERROR');\n"
			+ "</script></body></html>";

	private static void p(String s) {
		System.out.println("PROBE " + s);
		System.out.flush();
	}

	@Override
	protected void onCreate(Bundle savedInstanceState) {
		super.onCreate(savedInstanceState);
		p("onCreate do_chrome=" + ProbeData.DO_CHROME);
		WebView wv = new WebView(this);
		wv.setWebViewClient(new WebViewClient() {
			@Override
			public void onPageFinished(WebView view, String url) {
				p("page_finished url=" + url);
			}
		});
		setContentView(wv);
		p("content_view_set");
		if (!ProbeData.DO_CHROME) {
			p("chrome_skipped (negative control)");
			return;
		}
		wv.setWebChromeClient(new WebChromeClient() {
			@Override
			public boolean onConsoleMessage(ConsoleMessage consoleMessage) {
				p("chrome_console msg=" + consoleMessage.message()
						+ " level=" + consoleMessage.messageLevel()
						+ " line=" + consoleMessage.lineNumber()
						+ " source=" + consoleMessage.sourceId());
				return true;
			}

			@Override
			public void onProgressChanged(WebView view, int newProgress) {
				p("chrome_progress value=" + newProgress);
			}

			@Override
			public void onReceivedTitle(WebView view, String title) {
				p("chrome_title value=" + title);
			}
		});
		p("chrome_client_set");
		wv.loadDataWithBaseURL("about:blank", HTML, "text/html", "utf-8", "about:blank");
	}
}
