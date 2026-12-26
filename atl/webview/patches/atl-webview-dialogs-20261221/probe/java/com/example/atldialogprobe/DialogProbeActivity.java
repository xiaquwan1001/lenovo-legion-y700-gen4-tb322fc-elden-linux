package com.example.atldialogprobe;

import android.app.Activity;
import android.os.Bundle;
import android.webkit.JsPromptResult;
import android.webkit.JsResult;
import android.webkit.WebChromeClient;
import android.webkit.WebView;
import android.webkit.WebViewClient;

/**
 * WebChromeClient JS 对话框回调（onJsAlert / onJsConfirm / onJsPrompt）判据探针
 * （第 132 轮）。
 *
 * 建一个 android.webkit.WebView、装上带三个回调覆写的 WebChromeClient，加载一段内联 JS：
 * alert / confirm(确认) / confirm(取消) / prompt(确认) / prompt(取消)，脚本把返回值写进一个自定义 scheme
 * 的 location，由 WebViewClient.shouldOverrideUrlLoading 拦下并打成 `PROBE js_result url=...`。
 * 「回调在不在、默认值传没传、返回值有没有回到 JS」全由外部夹具按行解析（本类不判分）。
 *
 * 未修前缀上 WebView 没有 script-dialog 通路，WebKit 走它自己的默认对话框（无头环境里会阻塞
 * 首个对话框），因此 PROBE 里只有 onCreate/content_view_set，没有任何 js_* 行。
 *
 * 同一份源码编出四种变体，差别在 ProbeData.DO_DIALOG / ProbeData.HAS_CLIENT / ProbeData.RETURN_FALSE：
 *   probe       (true, true, false)  = 装 WebChromeClient（回调确认/取消并返回 true）+ 加载带对话框的页面
 *   blank       (false, true, false) = 只建 WebView 不加载（阴性对照：必须没有任何 js_* 标记，
 *                     否则说明判据能被非回调路径满足 ⇒ 判据没有牙）
 *   unhandled   (true, false, false) = 不装 WebChromeClient 但加载页面（无 client 分支：
 *                     页面不得阻塞、无任何 js_* 回调日志、alert 被关闭 / confirm 与 prompt 按取消/null）
 *   falseclient (true, true, true)   = 装 WebChromeClient、覆写三个回调但返回 false（client 返回 false 分支：
 *                     回调日志照出 + js_return return=false ×5，页面不阻塞、结果同取消/null）
 *
 * 标记（外部夹具按行解析，前缀固定 "PROBE "）：
 *   PROBE onCreate do_dialog=...
 *   PROBE content_view_set
 *   PROBE page_started url=...
 *   PROBE page_finished url=...
 *   PROBE js_alert msg=... url=...
 *   PROBE js_confirm msg=... action=confirm|cancel url=...
 *   PROBE js_prompt msg=... default=... action=confirm|cancel url=...
 *   PROBE js_return type=alert|confirm|prompt return=false
 *   PROBE js_result url=atlprobe://dialog?...
 *   PROBE dialog_skipped (negative control)
 */
public class DialogProbeActivity extends Activity {

	static final String REPLY = "ATL-R132-REPLY";
	static final String HTML = "<html><head><title>ATL-R132-TITLE</title></head>"
			+ "<body><h1>ATL DIALOG PROBE</h1><script>"
			+ "var a = 1;"
			+ "alert('ATL-R132-ALERT');"
			+ "var cy = confirm('ATL-R132-CONFIRM-YES');"
			+ "var cn = confirm('ATL-R132-CONFIRM-NO');"
			+ "var p = prompt('ATL-R132-PROMPT','ATL-R132-DEFAULT');"
			+ "var p2 = prompt('ATL-R132-PROMPT-CANCEL','ATL-R132-DEFAULT2');"
			+ "document.location='atlprobe://dialog?'"
			+ "+'yes='+(cy?'true':'false')"
			+ "+'&no='+(cn?'true':'false')"
			+ "+'&prompt='+encodeURIComponent(String(p))"
			+ "+'&prompt_cancel_null='+(p2===null?'true':'false');"
			+ "</script></body></html>";

	private static void p(String s) {
		System.out.println("PROBE " + s);
		System.out.flush();
	}

	@Override
	protected void onCreate(Bundle savedInstanceState) {
		super.onCreate(savedInstanceState);
		p("onCreate do_dialog=" + ProbeData.DO_DIALOG);
		final WebView wv = new WebView(this);
		if (ProbeData.DO_DIALOG && ProbeData.HAS_CLIENT) {
			wv.setWebChromeClient(new WebChromeClient() {
				@Override
				public boolean onJsAlert(WebView view, String url, String message, JsResult result) {
					p("js_alert msg=" + message + " url=" + url);
					if (ProbeData.RETURN_FALSE) {
						p("js_return type=alert return=false");
						return false;
					}
					result.confirm();
					return true;
				}

				@Override
				public boolean onJsConfirm(WebView view, String url, String message, JsResult result) {
					boolean yes = message != null && message.endsWith("-YES");
					p("js_confirm msg=" + message + " action=" + (yes ? "confirm" : "cancel") + " url=" + url);
					if (ProbeData.RETURN_FALSE) {
						p("js_return type=confirm return=false");
						return false;
					}
					if (yes)
						result.confirm();
					else
						result.cancel();
					return true;
				}

				@Override
				public boolean onJsPrompt(WebView view, String url, String message, String defaultValue, JsPromptResult result) {
					boolean cancel = message != null && message.endsWith("-CANCEL");
					p("js_prompt msg=" + message + " default=" + defaultValue + " action=" + (cancel ? "cancel" : "confirm") + " url=" + url);
					if (ProbeData.RETURN_FALSE) {
						p("js_return type=prompt return=false");
						return false;
					}
					if (cancel)
						result.cancel();
					else
						result.confirm(REPLY);
					return true;
				}
			});
		}
		wv.setWebViewClient(new WebViewClient() {
			@Override
			public void onPageStarted(WebView view, String url, android.graphics.Bitmap favicon) {
				p("page_started url=" + url);
			}

			@Override
			public void onPageFinished(WebView view, String url) {
				p("page_finished url=" + url);
			}

			@Override
			public boolean shouldOverrideUrlLoading(WebView view, String url) {
				if (url != null && url.startsWith("atlprobe://")) {
					p("js_result url=" + url);
					return true;
				}
				return false;
			}
		});
		setContentView(wv);
		p("content_view_set");
		if (!ProbeData.DO_DIALOG) {
			p("dialog_skipped (negative control)");
			return;
		}
		wv.loadDataWithBaseURL("about:blank", HTML, "text/html", "utf-8", "about:blank");
	}
}
