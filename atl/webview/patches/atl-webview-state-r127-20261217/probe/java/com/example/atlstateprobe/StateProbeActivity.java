package com.example.atlstateprobe;

import android.app.Activity;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.webkit.WebView;
import android.webkit.WebViewClient;

/**
 * WebView 状态访问器（getUrl / getOriginalUrl / getTitle / getProgress）判据探针
 * （第 127 轮 lane B 的判据载体）。
 *
 * 建一个 android.webkit.WebView、加载带 <title> 的静态 HTML，在 onPageFinished 与 2 s 后的
 * 一次延迟读里把四个访问器的返回值打成 "PROBE " 行；「这些访问器在不在、返回对不对」由外部夹具
 * 按行解析（本类不自己判分）。访问器缺失（未修前缀）抛 NoSuchMethodError ⇒ 每项各打一条
 * `state_<name> error=<异常类名>`，不会被吞掉。
 *
 * 同一份源码编出两种变体，差别只有 ProbeData.DO_STATE：
 *   DO_STATE=true  = 加载页面并读四个访问器（probe 臂）
 *   DO_STATE=false = 只建 WebView，不加载页面也不读访问器（blank 臂 = 阴性对照：必须没有任何
 *                    state 标记，否则说明判据能被非访问器路径满足 ⇒ 判据没有牙）
 *
 * 标记（外部夹具按行解析，前缀固定 "PROBE "）：
 *   PROBE onCreate do_state=...
 *   PROBE content_view_set
 *   PROBE page_finished url=...
 *   PROBE state_url value=<url> | error=<Throwable class>
 *   PROBE state_original_url value=<url> | error=<Throwable class>
 *   PROBE state_title value=<title> | error=<Throwable class>
 *   PROBE state_progress value=<0..100> | error=<Throwable class>
 *   PROBE state_skipped (negative control)
 */
public class StateProbeActivity extends Activity {

	static final String HTML = "<html><head><title>ATL-R127-TITLE</title></head>"
			+ "<body style=\"background:#ffffff;\"><h1>ATL STATE PROBE</h1></body></html>";

	private static void p(String s) {
		System.out.println("PROBE " + s);
		System.out.flush();
	}

	private void reportState(WebView wv) {
		try {
			p("state_url value=" + wv.getUrl());
		} catch (Throwable t) {
			p("state_url error=" + t.getClass().getName());
		}
		try {
			p("state_original_url value=" + wv.getOriginalUrl());
		} catch (Throwable t) {
			p("state_original_url error=" + t.getClass().getName());
		}
		try {
			p("state_title value=" + wv.getTitle());
		} catch (Throwable t) {
			p("state_title error=" + t.getClass().getName());
		}
		try {
			p("state_progress value=" + wv.getProgress());
		} catch (Throwable t) {
			p("state_progress error=" + t.getClass().getName());
		}
	}

	@Override
	protected void onCreate(Bundle savedInstanceState) {
		super.onCreate(savedInstanceState);
		p("onCreate do_state=" + ProbeData.DO_STATE);
		final WebView wv = new WebView(this);
		wv.setWebViewClient(new WebViewClient() {
			@Override
			public void onPageFinished(WebView view, String url) {
				p("page_finished url=" + url);
				reportState(view);
				// progress/title 信号可能晚于 load-finished 到达；2 s 后再读一次（判据取最后一条）
				new Handler(Looper.getMainLooper()).postDelayed(new Runnable() {
					@Override
					public void run() {
						reportState(wv);
					}
				}, 2000);
			}
		});
		setContentView(wv);
		p("content_view_set");
		if (!ProbeData.DO_STATE) {
			p("state_skipped (negative control)");
			return;
		}
		wv.loadDataWithBaseURL("about:blank", HTML, "text/html", "utf-8", "about:blank");
	}
}
