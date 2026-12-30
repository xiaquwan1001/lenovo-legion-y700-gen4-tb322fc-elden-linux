package com.example.atlsdkintprobe;

import android.app.Activity;
import android.os.Build;
import android.os.Bundle;
import android.widget.TextView;
import java.lang.reflect.Field;

/**
 * Build.VERSION 读数探针（r139 `--sdk-int` 分支修复的判据载体）。
 *
 * 只把两个值按固定前缀打到 stdout，由外部夹具（atl-sdk-int-probe.sh）解析判分：
 *   PROBE sdk_int=<n>
 *   PROBE resources_sdk_int=<n>
 *
 * RESOURCES_SDK_INT 不在 Android SDK 的 android.jar 公共存根里（ATL api-impl 有该 public 字段），
 * 所以用反射读；SDK_INT 直接读。
 *
 * 预期（guarded 0002，minSdk=14 / targetSdk=29）：
 *   default       => SDK_INT=14, RESOURCES_SDK_INT=29
 *   --sdk-int 20  => SDK_INT=20, RESOURCES_SDK_INT=20（原 0002 会得 20/9 撕裂）
 *   --sdk-int 9   => SDK_INT=9,  RESOURCES_SDK_INT=9
 */
public class SdkIntProbeActivity extends Activity {

	private static void p(String s) {
		System.out.println("PROBE " + s);
		System.out.flush();
	}

	@Override
	protected void onCreate(Bundle savedInstanceState) {
		super.onCreate(savedInstanceState);
		p("sdk_int=" + Build.VERSION.SDK_INT);
		int resourcesSdkInt;
		try {
			Field f = Build.VERSION.class.getField("RESOURCES_SDK_INT");
			resourcesSdkInt = f.getInt(null);
		} catch (Throwable t) {
			resourcesSdkInt = -1;
		}
		p("resources_sdk_int=" + resourcesSdkInt);
		setContentView(new TextView(this));
	}
}
