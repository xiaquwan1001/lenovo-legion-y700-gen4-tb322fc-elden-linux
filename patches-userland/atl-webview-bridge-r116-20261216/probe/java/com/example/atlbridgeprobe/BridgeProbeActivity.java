package com.example.atlbridgeprobe;

import android.app.Activity;
import android.os.Bundle;
import android.webkit.JavascriptInterface;
import android.webkit.ValueCallback;
import android.webkit.WebView;
import android.webkit.WebViewClient;

/**
 * WebView JavaScript bridge (addJavascriptInterface) 判据探针（第 116 轮 lane A 的判据载体）。
 *
 * 它只建一个 android.webkit.WebView、注册一个桥对象、加载一段静态 HTML；页面脚本在文档解析期调用
 * 桥对象上三个方法，其中两个带 @JavascriptInterface（echo / add）、一个不带（notExposed）。
 * 桥方法把收到的参数打成 "PROBE " 行；onPageFinished 里再用 evaluateJavascript 读
 * typeof window.ATLAndroid 记一行。「这些能力在不在」由外部夹具按行解析（本类不自己判分）。
 *
 * 同一份源码编出两种变体，差别只有 ProbeData.DO_BRIDGE：
 *   DO_BRIDGE=true  = 真调 addJavascriptInterface 并加载页面（probe 臂）
 *   DO_BRIDGE=false = 只建 WebView、一次桥都不注册也不加载页面（blank 臂 = 阴性对照：必须没有任何
 *                     bridge 标记，否则说明判据能被非桥路径满足 ⇒ 判据没有牙）
 *
 * 标记（外部夹具按行解析，前缀固定 "PROBE "）：
 *   PROBE onCreate do_bridge=...
 *   PROBE content_view_set
 *   PROBE bridge_added name=ATLAndroid
 *   PROBE page_finished url=...
 *   PROBE bridge_typeof value=<json>                  （"object" / "undefined"）
 *   PROBE bridge_called method=echo arg=ATL-R116-BRIDGE
 *   PROBE bridge_called method=add arg=40+2
 *   PROBE bridge_called method=notExposed msg=BAD     （未注解方法被调 ⇒ 判红；绝不期望出现）
 *   PROBE bridge_skipped (negative control)
 */
public class BridgeProbeActivity extends Activity {

	static final String HTML = "<html><body style=\"background:#ffffff;\">"
			+ "<h1>ATL BRIDGE PROBE</h1><script>\n"
			+ "try { window.ATLAndroid.echo('ATL-R116-BRIDGE'); } catch (e) {}\n"
			+ "try { window.ATLAndroid.add(40, 2); } catch (e) {}\n"
			+ "try { window.ATLAndroid.notExposed(); } catch (e) {}\n"
			+ "</script></body></html>";

	public static class Bridge {
		@JavascriptInterface
		public void echo(String value) {
			p("bridge_called method=echo arg=" + value);
		}

		@JavascriptInterface
		public void add(int a, int b) {
			p("bridge_called method=add arg=" + a + "+" + b);
		}

		// 没有 @JavascriptInterface：不应被注入/派发（Android 4.2+ 语义）
		public void notExposed() {
			p("bridge_called method=notExposed msg=BAD");
		}
	}

	private static void p(String s) {
		System.out.println("PROBE " + s);
		System.out.flush();
	}

	@Override
	protected void onCreate(Bundle savedInstanceState) {
		super.onCreate(savedInstanceState);
		p("onCreate do_bridge=" + ProbeData.DO_BRIDGE);
		WebView wv = new WebView(this);
		wv.setWebViewClient(new WebViewClient() {
			@Override
			public void onPageFinished(final WebView view, String url) {
				p("page_finished url=" + url);
				view.evaluateJavascript("typeof window.ATLAndroid", new ValueCallback<String>() {
					public void onReceiveValue(String value) {
						p("bridge_typeof value=" + value);
					}
				});
			}
		});
		setContentView(wv);
		p("content_view_set");
		if (!ProbeData.DO_BRIDGE) {
			p("bridge_skipped (negative control)");
			return;
		}
		wv.addJavascriptInterface(new Bridge(), "ATLAndroid");
		p("bridge_added name=ATLAndroid");
		wv.loadDataWithBaseURL("about:blank", HTML, "text/html", "utf-8", "about:blank");
	}
}
