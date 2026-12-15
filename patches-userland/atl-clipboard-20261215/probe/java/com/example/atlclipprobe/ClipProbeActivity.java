package com.example.atlclipprobe;

import android.app.Activity;
import android.content.ClipData;
import android.content.ClipDescription;
import android.content.ClipboardManager;
import android.content.Context;
import android.os.Bundle;
import android.widget.TextView;

/**
 * 剪贴板读路径判据探针（第 109 轮 lane A 的判据载体）。
 *
 * 它只做两段「写→读」回环，由外部夹具按行解析 "PROBE " 标记下结论（本类不自己判分）：
 *   ① 现代 API：setPrimaryClip(newPlainText) → hasPrimaryClip / getPrimaryClip().getItemAt(0).getText()
 *      / getPrimaryClipDescription().getMimeType(0)
 *   ② 弃用 API：setText() → hasText / getText()
 *
 * 同一份源码编出两种变体，差别只有 ProbeData.DO_CLIP：
 *   DO_CLIP=true  = 真做上面两段回环（probe 臂）
 *   DO_CLIP=false = 只建窗口、一次剪贴板 API 都不调（blank 臂 = 阴性对照：必须读不到任何标记，
 *                   否则说明判据能被非剪贴板路径满足 ⇒ 判据没有牙）
 *
 * 顺序有讲究：先现代 API、后弃用 API（setText 最后写），所以跑完后宿主 wayland 剪贴板的内容
 * 在未修前缀上是 TOKEN_PRIMARY（setText 是空函数），在已修前缀上是 TOKEN_DEPRECATED —— 外部
 * wl-paste 轮询可作旁证（不进判据）。
 *
 * 标记（外部夹具按行解析，前缀固定 "PROBE "）：
 *   PROBE onCreate do_clip=...
 *   PROBE clip_set_primary token=...
 *   PROBE clip_has_primary=...
 *   PROBE clip_get_primary_count=<n|-1>
 *   PROBE clip_get_primary value=<文本|&lt;null&gt;>
 *   PROBE clip_desc_mimes=<n:type|&lt;null&gt;>
 *   PROBE clip_set_text token=...
 *   PROBE clip_has_text=...
 *   PROBE clip_get_text value=<文本|&lt;null&gt;>
 *   PROBE clip_skipped (negative control)
 */
public class ClipProbeActivity extends Activity {

	static final String TOKEN_DEPRECATED = "ATL-R109-CLIP-DEPRECATED";
	static final String TOKEN_PRIMARY = "ATL-R109-CLIP-PRIMARY";

	private static void p(String s) {
		System.out.println("PROBE " + s);
		System.out.flush();
	}

	@Override
	protected void onCreate(Bundle savedInstanceState) {
		super.onCreate(savedInstanceState);
		p("onCreate do_clip=" + ProbeData.DO_CLIP);
		setContentView(new TextView(this));
		if (!ProbeData.DO_CLIP) {
			p("clip_skipped (negative control)");
			return;
		}

		ClipboardManager cm = (ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE);

		cm.setPrimaryClip(ClipData.newPlainText("atl-r109", TOKEN_PRIMARY));
		p("clip_set_primary token=" + TOKEN_PRIMARY);
		p("clip_has_primary=" + cm.hasPrimaryClip());
		ClipData clip = cm.getPrimaryClip();
		p("clip_get_primary_count=" + (clip == null ? -1 : clip.getItemCount()));
		String gotPrimary = "<null>";
		if (clip != null && clip.getItemCount() > 0) {
			ClipData.Item item = clip.getItemAt(0);
			CharSequence t = item == null ? null : item.getText();
			if (t != null) {
				gotPrimary = t.toString();
			}
		}
		p("clip_get_primary value=" + gotPrimary);
		ClipDescription desc = cm.getPrimaryClipDescription();
		p("clip_desc_mimes=" + (desc == null ? "<null>" : desc.getMimeTypeCount() + ":" + desc.getMimeType(0)));

		cm.setText(TOKEN_DEPRECATED);
		p("clip_set_text token=" + TOKEN_DEPRECATED);
		p("clip_has_text=" + cm.hasText());
		CharSequence gotText = cm.getText();
		p("clip_get_text value=" + (gotText == null ? "<null>" : gotText.toString()));
	}
}
