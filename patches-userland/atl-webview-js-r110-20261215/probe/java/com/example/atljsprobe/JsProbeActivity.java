package com.example.atljsprobe;

import android.app.Activity;
import android.os.Bundle;
import android.webkit.ValueCallback;
import android.webkit.WebView;
import android.webkit.WebViewClient;

/**
 * WebView JavaScript 接口判据探针（第 110 轮 lane C 的判据载体）。
 *
 * 它只建一个 android.webkit.WebView、加载一段静态 HTML，在 onPageFinished 里按订单调用
 * WebView.evaluateJavascript / loadUrl("javascript:...") 并把回调值打成 "PROBE " 行；
 * 「这些能力在不在」由外部夹具按行解析（本类不自己判分）。
 *
 * 同一份源码编出两种变体，差别只有 ProbeData.DO_JS：
 *   DO_JS=true  = 真调三段 JS 接口（probe 臂）
 *   DO_JS=false = 只建 WebView、一次 JS 接口都不调（blank 臂 = 阴性对照：必须没有任何
 *                 eval 回调标记，否则说明判据能被非 JS 路径满足 ⇒ 判据没有牙）
 *
 * 三段（顺序串联，前一段回调里发下一段）：
 *   ① evaluateJavascript("21 * 2")           → 回调必须是 "42"（数值 = JSON 原样）
 *   ② evaluateJavascript("'ATL-R110-JS-' + (40 + 2)") → 回调必须是 "\"ATL-R110-JS-42\""（Android 约定 JSON 序列化，字符串带引号）
 *   ③ loadUrl("javascript:window.__atl_probe = 'ATL-R110-LOADURL'") 之后
 *      evaluateJavascript("String(window.__atl_probe)") → 回调必须是 "\"ATL-R110-LOADURL\""
 *      （证明 loadUrl 的 javascript: 分支真的执行了脚本、而不是只打印一句 not implemented）
 *
 * 标记（外部夹具按行解析，前缀固定 "PROBE "）：
 *   PROBE onCreate do_js=...
 *   PROBE content_view_set
 *   PROBE page_finished url=...
 *   PROBE eval_called stage=page_finished
 *   PROBE eval_number value=<json>
 *   PROBE eval_string value=<json>
 *   PROBE eval_loadurl value=<json>
 *   PROBE js_skipped (negative control)
 */
public class JsProbeActivity extends Activity {

	static final String HTML = "<html><body style=\"background:#ffffff;\">"
			+ "<h1>ATL JS PROBE</h1></body></html>";

	private static void p(String s) {
		System.out.println("PROBE " + s);
		System.out.flush();
	}

	@Override
	protected void onCreate(Bundle savedInstanceState) {
		super.onCreate(savedInstanceState);
		p("onCreate do_js=" + ProbeData.DO_JS);
		WebView wv = new WebView(this);
		wv.setWebViewClient(new WebViewClient() {
			@Override
			public void onPageFinished(final WebView view, String url) {
				p("page_finished url=" + url);
				if (!ProbeData.DO_JS)
					return;
				p("eval_called stage=page_finished");
				view.evaluateJavascript("21 * 2", new ValueCallback<String>() {
					public void onReceiveValue(String value) {
						p("eval_number value=" + value);
						view.evaluateJavascript("'ATL-R110-JS-' + (40 + 2)", new ValueCallback<String>() {
							public void onReceiveValue(String value2) {
								p("eval_string value=" + value2);
								view.loadUrl("javascript:window.__atl_probe = 'ATL-R110-LOADURL'");
								view.evaluateJavascript("String(window.__atl_probe)", new ValueCallback<String>() {
									public void onReceiveValue(String value3) {
										p("eval_loadurl value=" + value3);
									}
								});
							}
						});
					}
				});
			}
		});
		setContentView(wv);
		p("content_view_set");
		if (!ProbeData.DO_JS) {
			p("js_skipped (negative control)");
			return;
		}
		wv.loadDataWithBaseURL("about:blank", HTML, "text/html", "utf-8", "about:blank");
	}
}
